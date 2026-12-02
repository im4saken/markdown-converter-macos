import AppKit

final class MainWindowController: NSObject, NSTableViewDataSource, NSTableViewDelegate, NSWindowDelegate {
    let window: NSWindow

    private var items: [FileItem] = []
    private var itemsByKey = [String: FileItem]()
    private var outputDir: URL?

    private var run: ConversionRun?
    private var runStartedAt: Date?
    private var elapsedTimer: Timer?
    private var runItems: [FileItem] = []
    private var pendingRetryFailed: Bool?   // 等 Python 环境就绪后要开始的一轮（retryFailed 参数）
    private var restartAfterRun = false
    // 拖入时被拒绝的数量：跟着这一轮转换保留下来，最后并进汇总行，避免提示被“转换中…”覆盖后看不到
    private var carriedOverLimit = 0
    private var carriedIgnored = 0
    private var quitAlert: NSAlert?
    private var quitCompletion: ((Bool) -> Void)?

    private let dropZone = DropZoneView()
    private let table = NSTableView()
    private let scroll = NSScrollView()
    private let addButton = NSButton(title: S.addFiles, target: nil, action: nil)
    private let clearButton = NSButton(title: S.clearList, target: nil, action: nil)
    private let startButton = NSButton(title: S.start, target: nil, action: nil)
    private let outputPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let outputLabel = NSTextField(labelWithString: "")
    private let chooseOutputButton = NSButton(title: S.chooseEllipsis, target: nil, action: nil)
    private let statusLabel = NSTextField(labelWithString: S.statusIdle)
    private let countLabel = NSTextField(labelWithString: "")
    private let envLabel = NSTextField(labelWithString: S.envChecking)
    private let envButton = NSButton(title: S.envFixButton, target: nil, action: nil)
    private let settingsButton = NSButton(title: "", target: nil, action: nil)

    var isRunning: Bool { run != nil }

    override init() {
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 548),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        super.init()
        window.title = S.windowTitle
        window.minSize = NSSize(width: 520, height: 450)
        window.isReleasedWhenClosed = false
        window.delegate = self
        buildUI()
        window.center()
        updateButtons()
        NotificationCenter.default.addObserver(forName: AppSettings.didChange, object: nil, queue: .main) { [weak self] _ in
            self?.updateButtons()
        }
        NotificationCenter.default.addObserver(forName: PythonEnvironment.didChange, object: nil, queue: .main) { [weak self] _ in
            self?.environmentChanged()
        }
        updateEnvironmentBar()
        // 只在没有“上次通过检查的结果”时才真的启动 Python 去检查（见 PythonEnvironment）
        PythonEnvironment.shared.check(forceFull: false)
    }

    // MARK: - UI

    private func buildUI() {
        guard let content = window.contentView else { return }

        dropZone.onDrop = { [weak self] urls in self?.add(urls: urls, autoStart: false) }

        addButton.target = self
        addButton.action = #selector(addFiles)
        clearButton.target = self
        clearButton.action = #selector(clearList)
        startButton.target = self
        startButton.action = #selector(startConversion)
        startButton.keyEquivalent = "\r"
        chooseOutputButton.target = self
        chooseOutputButton.action = #selector(chooseOutputFolder)
        chooseOutputButton.isHidden = true

        outputPopup.addItems(withTitles: [S.outputNextToSource, S.outputCustom])
        outputPopup.target = self
        outputPopup.action = #selector(outputModeChanged)

        outputLabel.lineBreakMode = .byTruncatingMiddle
        outputLabel.textColor = .secondaryLabelColor
        outputLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        envLabel.font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
        envLabel.lineBreakMode = .byTruncatingMiddle
        envLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        envButton.controlSize = .small
        envButton.bezelStyle = .rounded
        envButton.target = SettingsWindowController.shared
        envButton.action = #selector(SettingsWindowController.show)
        envButton.isHidden = true

        // 右上角的齿轮：让用户知道有设置面板（⌘,）
        let gear = NSImage(systemSymbolName: "gearshape", accessibilityDescription: S.settingsTitle)
        settingsButton.image = gear
        settingsButton.imagePosition = .imageOnly
        settingsButton.isBordered = false
        settingsButton.toolTip = S.menuSettings + "  ⌘,"
        settingsButton.target = SettingsWindowController.shared
        settingsButton.action = #selector(SettingsWindowController.show)
        countLabel.font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
        countLabel.textColor = .secondaryLabelColor
        statusLabel.lineBreakMode = .byTruncatingTail
        statusLabel.textColor = .secondaryLabelColor
        statusLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let nameCol = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("name"))
        nameCol.title = S.colFile
        nameCol.width = 300
        nameCol.minWidth = 120
        let statusCol = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("status"))
        statusCol.title = S.colStatus
        statusCol.width = 260
        statusCol.minWidth = 120
        table.addTableColumn(nameCol)
        table.addTableColumn(statusCol)
        table.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        table.usesAlternatingRowBackgroundColors = true
        table.allowsMultipleSelection = true
        table.dataSource = self
        table.delegate = self
        table.target = self
        table.doubleAction = #selector(rowDoubleClicked)

        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder

        let all: [NSView] = [dropZone, addButton, clearButton, scroll, outputPopup,
                             outputLabel, chooseOutputButton, statusLabel, startButton, countLabel,
                             envLabel, envButton, settingsButton]
        for v in all {
            v.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(v)
        }

        let m: CGFloat = 16
        NSLayoutConstraint.activate([
            envLabel.topAnchor.constraint(equalTo: content.topAnchor, constant: 12),
            envLabel.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: m),
            envLabel.trailingAnchor.constraint(lessThanOrEqualTo: envButton.leadingAnchor, constant: -8),
            envButton.centerYAnchor.constraint(equalTo: envLabel.centerYAnchor),
            settingsButton.centerYAnchor.constraint(equalTo: envLabel.centerYAnchor),
            settingsButton.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -m),
            settingsButton.widthAnchor.constraint(equalToConstant: 24),
            settingsButton.heightAnchor.constraint(equalToConstant: 24),
            envButton.trailingAnchor.constraint(equalTo: settingsButton.leadingAnchor, constant: -8),

            dropZone.topAnchor.constraint(equalTo: settingsButton.bottomAnchor, constant: 8),
            dropZone.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: m),
            dropZone.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -m),
            dropZone.heightAnchor.constraint(equalToConstant: 110),

            addButton.topAnchor.constraint(equalTo: dropZone.bottomAnchor, constant: 10),
            addButton.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: m),
            countLabel.leadingAnchor.constraint(equalTo: addButton.trailingAnchor, constant: 12),
            countLabel.centerYAnchor.constraint(equalTo: addButton.centerYAnchor),
            countLabel.trailingAnchor.constraint(lessThanOrEqualTo: clearButton.leadingAnchor, constant: -8),
            clearButton.centerYAnchor.constraint(equalTo: addButton.centerYAnchor),
            clearButton.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -m),

            scroll.topAnchor.constraint(equalTo: addButton.bottomAnchor, constant: 10),
            scroll.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: m),
            scroll.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -m),
            scroll.heightAnchor.constraint(greaterThanOrEqualToConstant: 120),

            outputPopup.topAnchor.constraint(equalTo: scroll.bottomAnchor, constant: 10),
            outputPopup.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: m),
            outputLabel.centerYAnchor.constraint(equalTo: outputPopup.centerYAnchor),
            outputLabel.leadingAnchor.constraint(equalTo: outputPopup.trailingAnchor, constant: 8),
            chooseOutputButton.centerYAnchor.constraint(equalTo: outputPopup.centerYAnchor),
            chooseOutputButton.leadingAnchor.constraint(equalTo: outputLabel.trailingAnchor, constant: 8),
            chooseOutputButton.trailingAnchor.constraint(lessThanOrEqualTo: content.trailingAnchor, constant: -m),

            startButton.topAnchor.constraint(equalTo: outputPopup.bottomAnchor, constant: 10),
            startButton.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -m),
            startButton.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -m),
            statusLabel.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: m),
            statusLabel.centerYAnchor.constraint(equalTo: startButton.centerYAnchor),
            statusLabel.trailingAnchor.constraint(lessThanOrEqualTo: startButton.leadingAnchor, constant: -8),
        ])
    }

    private func updateButtons() {
        startButton.isEnabled = !isRunning && PythonEnvironment.shared.isOK && items.contains(where: { $0.needsConversion })
        clearButton.isEnabled = !isRunning && !items.isEmpty

        let limit = AppSettings.maxFiles
        let pending = pendingCount
        countLabel.stringValue = String(format: S.countFormat, pending, limit)
        countLabel.textColor = pending >= limit ? .systemOrange : .secondaryLabelColor
    }

    /// 还没转换完成的文件数（等待 / 转换中 / 失败），这些占用“一次最多处理”的名额
    private var pendingCount: Int {
        items.filter { item in
            if case .done = item.status { return false }
            return true
        }.count
    }

    private func setStatus(_ text: String, warning: Bool = false) {
        statusLabel.stringValue = text
        statusLabel.textColor = warning ? .systemOrange : .secondaryLabelColor
    }

    // MARK: - Adding files

    /// 加入文件/文件夹。autoStart 用于拖到图标上 / 打开方式。
    func add(urls: [URL], autoStart: Bool) {
        let (files, ignored) = FileCollector.collect(urls)
        let limit = AppSettings.maxFiles
        var room = max(0, limit - pendingCount)
        var added = 0
        var duplicates = 0
        var overLimit = 0
        for f in files {
            let item = FileItem(url: f)
            if let existing = itemsByKey[item.key] {
                // 已转换完成或上次失败的文件再次送进来：视为“请再转一次”（比如 .md 被删了）。
                // 正在本轮处理的、还在等待的，仍算重复。
                let inCurrentRun = runItems.contains { $0 === existing }
                if inCurrentRun {
                    duplicates += 1
                } else if isFailed(existing) {
                    existing.status = .waiting // 失败的本来就占着名额
                    added += 1
                } else if isDone(existing) {
                    if room > 0 {
                        existing.status = .waiting
                        room -= 1
                        added += 1
                    } else {
                        overLimit += 1
                    }
                } else {
                    duplicates += 1
                }
            } else if room > 0 {
                itemsByKey[item.key] = item
                items.append(item)
                room -= 1
                added += 1
            } else {
                overLimit += 1
            }
        }
        table.reloadData()
        if !items.isEmpty { table.scrollRowToVisible(items.count - 1) }

        var notes: [String] = []
        if overLimit > 0 { notes.append(String(format: S.overLimitFormat, overLimit, limit)) }
        if ignored > 0 { notes.append(String(format: S.ignoredFormat, ignored)) }
        if duplicates > 0 { notes.append(String(format: S.alreadyListedFormat, duplicates)) }
        // 会触发 / 正在进行转换时，这些提示要留到汇总行里；否则就是立刻显示的一次性提示
        let carry = isRunning || (autoStart && added > 0)
        if carry {
            carriedOverLimit += overLimit
            carriedIgnored += ignored
        }
        if isRunning {
            setStatus(runningStatus().text, warning: carriedOverLimit > 0)
        } else if !notes.isEmpty {
            setStatus(notes.joined(separator: S.noteSeparator), warning: overLimit > 0)
        }
        updateButtons()

        if autoStart, added > 0 {
            if isRunning {
                restartAfterRun = true
            } else {
                beginRun(retryFailed: false)
            }
        }
    }

    @objc func addFiles() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.beginSheetModal(for: window) { [weak self] resp in
            guard resp == .OK else { return }
            self?.add(urls: panel.urls, autoStart: false)
        }
    }

    @objc private func clearList() {
        guard !isRunning else { return }
        items.removeAll()
        itemsByKey.removeAll()
        pendingRetryFailed = nil
        carriedOverLimit = 0
        carriedIgnored = 0
        table.reloadData()
        setStatus(S.statusIdle)
        updateButtons()
    }

    // MARK: - Output location

    @objc private func outputModeChanged() {
        if outputPopup.indexOfSelectedItem == 1 {
            chooseOutputFolder()
        } else {
            outputDir = nil
            outputLabel.stringValue = ""
            chooseOutputButton.isHidden = true
        }
    }

    @objc private func chooseOutputFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.beginSheetModal(for: window) { [weak self] resp in
            guard let self = self else { return }
            if resp == .OK, let url = panel.url {
                self.outputDir = url
                self.outputLabel.stringValue = url.path
                self.chooseOutputButton.isHidden = false
            } else if self.outputDir == nil {
                // 取消且之前没选过：回到默认
                self.outputPopup.selectItem(at: 0)
                self.chooseOutputButton.isHidden = true
            }
        }
    }

    // MARK: - Python environment

    @objc func choosePythonAction() {
        PythonChooser.choose(over: window)
    }

    @objc func checkPythonAction() {
        PythonEnvironment.shared.check(forceFull: true)
    }

    private func updateEnvironmentBar() {
        let env = PythonEnvironment.shared
        let summary = env.summary
        envLabel.stringValue = summary.text
        envLabel.toolTip = summary.text
        switch summary.kind {
        case .neutral: envLabel.textColor = .secondaryLabelColor
        case .good: envLabel.textColor = .secondaryLabelColor // 正常时保持低调，只有出问题才醒目
        case .bad: envLabel.textColor = .systemOrange
        }
        envButton.isHidden = !env.isFailed
    }

    private func environmentChanged() {
        updateEnvironmentBar()
        updateButtons()
        let env = PythonEnvironment.shared
        if env.isOK {
            // 之前有文件在等 Python：现在可以开始了
            if let retry = pendingRetryFailed {
                pendingRetryFailed = nil
                beginRun(retryFailed: retry)
            }
        } else if env.isFailed, pendingRetryFailed != nil {
            setStatus(S.waitingForPython, warning: true)
        }
    }

    private func showInfo(title: String, body: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = body
        alert.addButton(withTitle: S.ok)
        alert.beginSheetModal(for: window, completionHandler: nil)
    }

    // MARK: - Conversion

    @objc func startConversion() {
        beginRun(retryFailed: true)
    }

    /// retryFailed=false：只转换新加入、还没处理过的文件（用于一轮结束后接着处理排队的文件）
    private func beginRun(retryFailed: Bool) {
        guard !isRunning else { return }
        let env = PythonEnvironment.shared

        // 上次检查通过的 Python 被删了 / 移走了？先重新检查
        if let info = env.info, !FileManager.default.isExecutableFile(atPath: info.path) {
            env.check(forceFull: true)
        }
        guard let info = env.info else {
            // 环境还没就绪：先排队，就绪后（environmentChanged）自动开始
            pendingRetryFailed = retryFailed
            if env.isFailed {
                env.check(forceFull: true) // 用户可能刚装好，再查一次
                setStatus(S.waitingForPython, warning: true)
            } else {
                setStatus(S.statusFindingPython)
            }
            return
        }

        let candidates = items.filter { retryFailed ? $0.needsConversion : isWaiting($0) }
        let todo = Array(candidates.prefix(AppSettings.maxFiles))
        guard !todo.isEmpty else { return }
        launch(python: info.path, todo: todo)
    }

    private func launch(python: String, todo: [FileItem]) {
        guard let script = Bundle.main.path(forResource: "convert", ofType: "py") else {
            setStatus(S.statusIdle)
            updateButtons()
            showInfo(title: S.scriptMissing, body: "")
            return
        }

        runItems = todo
        for item in todo { item.status = .waiting }
        table.reloadData()

        runStartedAt = Date()
        let r = ConversionRun(python: python, script: script, files: todo.map { $0.url }, outdir: outputDir)
        r.onEvent = { [weak self] event in self?.handle(event) }
        r.onFinish = { [weak self] code, tail in self?.finished(code: code, stderrTail: tail) }
        do {
            try r.start()
        } catch {
            runItems = []
            setStatus(S.statusIdle)
            updateButtons()
            // 很可能是 Python 路径失效了：让环境重新检查，界面会给出原因
            PythonEnvironment.shared.check(forceFull: true)
            showInfo(title: String(format: S.launchFailedFormat, error.localizedDescription), body: "")
            return
        }
        run = r
        stopElapsedTimer()
        // .common 模式：弹出“退出确认”之类的 sheet 时计时器也不暂停
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            guard let self = self, self.run != nil else { return }
            let st = self.runningStatus()
            self.setStatus(st.text, warning: st.warning)
        }
        RunLoop.main.add(timer, forMode: .common)
        elapsedTimer = timer
        let running = runningStatus()
        setStatus(running.text, warning: running.warning)
        updateButtons()
    }

    private func handle(_ event: ConversionEvent) {
        let idx: Int
        switch event {
        case .started(let i), .succeeded(let i, _), .failed(let i, _): idx = i
        }
        guard runItems.indices.contains(idx) else { return }
        let item = runItems[idx]
        switch event {
        case .started: item.status = .converting
        case .succeeded(_, let out): item.status = .done(out)
        case .failed(_, let msg):
            // convert.py 对“不是文件”返回固定中文，这里转成当前语言
            item.status = .failed(msg == "不是文件" ? S.notAFile : msg)
        }
        reload(item)
    }

    private func runningStatus() -> (text: String, warning: Bool) {
        var base = S.statusRunning
        if let t0 = runStartedAt {
            base += S.noteSeparator + String(format: S.elapsedFormat, Self.formatElapsed(Date().timeIntervalSince(t0)))
        }
        return statusWithCarriedNotes(base)
    }

    private func stopElapsedTimer() {
        elapsedTimer?.invalidate()
        elapsedTimer = nil
    }

    private static func formatElapsed(_ t: TimeInterval) -> String {
        if t < 60 { return String(format: "%.1f s", t) }
        let m = Int(t) / 60, sec = Int(t) % 60
        return String(format: "%d min %02d s", m, sec)
    }

    private func finished(code: Int32, stderrTail: String) {
        run = nil
        stopElapsedTimer()
        // 用户正在确认“退出”的时候转换已经自己结束了：没有可中止的东西，直接退出
        if let alert = quitAlert {
            if window.attachedSheet === alert.window {
                window.endSheet(alert.window, returnCode: .alertFirstButtonReturn)
            } else {
                NSApp.stopModal(withCode: .alertFirstButtonReturn) // 窗口已关闭时的 runModal 分支
            }
        }
        var ok = 0
        var failed = 0
        for item in runItems {
            switch item.status {
            case .waiting, .converting:
                // 进程提前结束，没来得及处理
                let why = stderrTail.isEmpty ? S.interrupted : stderrTail
                item.status = .failed(why)
                failed += 1
            case .done: ok += 1
            case .failed: failed += 1
            }
        }
        runItems = []
        table.reloadData()
        let remaining = items.filter { isWaiting($0) }.count
        var summary = String(format: S.summaryFormat, ok, failed)
        if let t0 = runStartedAt {
            summary += S.noteSeparator + String(format: S.elapsedFormat, Self.formatElapsed(Date().timeIntervalSince(t0)))
            runStartedAt = nil
        }
        if remaining > 0 && !restartAfterRun {
            summary += S.noteSeparator + String(format: S.remainingFormat, remaining)
        }
        let final = statusWithCarriedNotes(summary)
        setStatus(final.text, warning: final.warning || (remaining > 0 && !restartAfterRun))
        if !restartAfterRun {
            // 已经并进汇总行了；接着还要再跑一轮的话先留着，等最后一轮的汇总一起显示
            carriedOverLimit = 0
            carriedIgnored = 0
        }
        updateButtons()

        if restartAfterRun {
            restartAfterRun = false
            beginRun(retryFailed: false)
        }
    }

    /// 在一句状态后面附上“有 N 个文件未加入 / 已忽略”之类被拒绝的提示。
    private func statusWithCarriedNotes(_ base: String) -> (text: String, warning: Bool) {
        var parts = [base]
        if carriedOverLimit > 0 {
            parts.append(String(format: S.overLimitFormat, carriedOverLimit, AppSettings.maxFiles))
        }
        if carriedIgnored > 0 {
            parts.append(String(format: S.ignoredFormat, carriedIgnored))
        }
        return (parts.joined(separator: S.noteSeparator), carriedOverLimit > 0)
    }

    private func isDone(_ item: FileItem) -> Bool {
        if case .done = item.status { return true }
        return false
    }

    private func isFailed(_ item: FileItem) -> Bool {
        if case .failed = item.status { return true }
        return false
    }

    private func isWaiting(_ item: FileItem) -> Bool {
        if case .waiting = item.status { return true }
        return false
    }

    private func reload(_ item: FileItem) {
        guard let row = items.firstIndex(where: { $0 === item }) else { return }
        table.reloadData(forRowIndexes: IndexSet(integer: row), columnIndexes: IndexSet(0..<table.numberOfColumns))
    }

    func terminateRun() {
        run?.terminate()
    }

    /// 转换进行中收到退出请求：把窗口带到前面，用 sheet 非阻塞地确认。
    /// 如果等待期间转换自己结束了，直接放行退出（见 finished）。
    func confirmQuit(completion: @escaping (Bool) -> Void) {
        guard quitCompletion == nil else { return } // 已经在确认中
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = S.quitWhileRunningTitle
        alert.informativeText = S.quitWhileRunningBody
        alert.addButton(withTitle: S.quit)
        alert.addButton(withTitle: S.cancel)
        quitAlert = alert
        quitCompletion = completion

        let finish: (NSApplication.ModalResponse) -> Void = { [weak self] resp in
            guard let self = self, let done = self.quitCompletion else { return }
            self.quitCompletion = nil
            self.quitAlert = nil
            let quit = resp == .alertFirstButtonReturn
            if quit { self.terminateRun() }
            done(quit)
        }

        NSApp.activate(ignoringOtherApps: true)
        if window.isVisible {
            window.makeKeyAndOrderFront(nil)
            alert.beginSheetModal(for: window, completionHandler: finish)
        } else {
            // 窗口已经关了（点关闭按钮触发的退出），没法挂 sheet
            finish(alert.runModal())
        }
    }

    // MARK: - Table

    func numberOfRows(in tableView: NSTableView) -> Int {
        items.count
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard let col = tableColumn, items.indices.contains(row) else { return nil }
        let item = items[row]

        let cell: NSTableCellView
        if let reused = tableView.makeView(withIdentifier: col.identifier, owner: self) as? NSTableCellView {
            cell = reused
        } else {
            cell = NSTableCellView()
            cell.identifier = col.identifier
            let tf = NSTextField(labelWithString: "")
            tf.translatesAutoresizingMaskIntoConstraints = false
            tf.lineBreakMode = .byTruncatingMiddle
            cell.addSubview(tf)
            cell.textField = tf
            NSLayoutConstraint.activate([
                tf.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 4),
                tf.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -4),
                tf.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            ])
        }
        guard let tf = cell.textField else { return cell }

        if col.identifier.rawValue == "name" {
            tf.stringValue = item.url.lastPathComponent
            tf.textColor = .labelColor
            tf.toolTip = item.url.path
        } else {
            switch item.status {
            case .waiting:
                tf.stringValue = S.waiting
                tf.textColor = .secondaryLabelColor
                tf.toolTip = nil
            case .converting:
                tf.stringValue = S.converting
                tf.textColor = .labelColor
                tf.toolTip = nil
            case .done(let out):
                tf.stringValue = String(format: S.doneFormat, out.lastPathComponent)
                tf.textColor = .systemGreen
                tf.toolTip = out.path
            case .failed(let msg):
                tf.stringValue = String(format: S.failedFormat, msg)
                tf.textColor = .systemRed
                tf.toolTip = msg
            }
        }
        return cell
    }

    /// 双击已转换的行：在 Finder 里显示结果文件
    @objc private func rowDoubleClicked() {
        let row = table.clickedRow
        guard items.indices.contains(row), case .done(let out) = items[row].status else { return }
        NSWorkspace.shared.activateFileViewerSelecting([out])
    }
}
