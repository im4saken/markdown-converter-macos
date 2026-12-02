import AppKit

/// 用户设置（UserDefaults）。
enum AppSettings {
    static let maxFilesKey = "MaxFilesPerBatch"
    static let defaultMaxFiles = 10
    static let minMaxFiles = 1
    static let maxMaxFiles = 1000
    /// 超过这个数，设置面板里显示“批量太大可能很慢”的提示
    static let largeBatchWarning = 500

    static let didChange = Notification.Name("AppSettingsDidChange")

    /// 同一时间（一轮转换里）最多处理的文件数
    static var maxFiles: Int {
        get {
            let v = UserDefaults.standard.integer(forKey: maxFilesKey)
            if v == 0 { return defaultMaxFiles } // 没设置过
            return min(max(v, minMaxFiles), maxMaxFiles)
        }
        set {
            let v = min(max(newValue, minMaxFiles), maxMaxFiles)
            UserDefaults.standard.set(v, forKey: maxFilesKey)
            NotificationCenter.default.post(name: didChange, object: nil)
        }
    }
}

/// 设置面板（⌘,）：一次最多处理的文件数 + markitdown 所在的 Python
final class SettingsWindowController: NSObject, NSWindowDelegate {
    static let shared = SettingsWindowController()

    static let installCommand = "pipx install \"markitdown[pdf,docx,pptx,xlsx]\""

    let window: NSWindow

    // 文件数上限
    private let field = NSTextField()
    private let stepper = NSStepper()
    private let help = NSTextField(wrappingLabelWithString: S.settingsMaxFilesHelp)
    private let warning = NSTextField(wrappingLabelWithString: S.settingsLargeWarning)

    // Python
    private let autoRadio = NSButton(radioButtonWithTitle: S.settingsPythonAuto, target: nil, action: nil)
    private let customRadio = NSButton(radioButtonWithTitle: S.settingsPythonCustom, target: nil, action: nil)
    private let customPathLabel = NSTextField(labelWithString: "")
    private let chooseButton = NSButton(title: S.chooseEllipsis, target: nil, action: nil)
    private let pythonStatus = NSTextField(wrappingLabelWithString: "")
    private let checkButton = NSButton(title: S.settingsCheckAgain, target: nil, action: nil)
    private let copyButton = NSButton(title: S.settingsCopyInstall, target: nil, action: nil)

    private let contentWidth: CGFloat = 480

    private override init() {
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 400),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        super.init()
        window.title = S.settingsTitle
        window.isReleasedWhenClosed = false
        window.delegate = self
        buildUI()
        window.center()

        let nc = NotificationCenter.default
        nc.addObserver(forName: PythonEnvironment.didChange, object: nil, queue: .main) { [weak self] _ in
            self?.refreshPython()
        }
        nc.addObserver(forName: PythonSettings.didChange, object: nil, queue: .main) { [weak self] _ in
            self?.refreshPython()
        }
    }

    private func buildUI() {
        guard let content = window.contentView else { return }

        // --- 文件数上限
        let label = NSTextField(labelWithString: S.settingsMaxFiles)
        let formatter = NumberFormatter()
        formatter.numberStyle = .none
        formatter.allowsFloats = false
        formatter.minimum = NSNumber(value: AppSettings.minMaxFiles)
        formatter.maximum = NSNumber(value: AppSettings.maxMaxFiles)
        field.formatter = formatter
        field.alignment = .right
        field.target = self
        field.action = #selector(fieldChanged)
        field.translatesAutoresizingMaskIntoConstraints = false
        field.widthAnchor.constraint(equalToConstant: 64).isActive = true

        stepper.minValue = Double(AppSettings.minMaxFiles)
        stepper.maxValue = Double(AppSettings.maxMaxFiles)
        stepper.increment = 10
        stepper.valueWraps = false
        stepper.target = self
        stepper.action = #selector(stepperChanged)

        let limitRow = NSStackView(views: [label, field, stepper])
        limitRow.orientation = .horizontal
        limitRow.spacing = 8

        let small = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
        help.textColor = .secondaryLabelColor
        help.font = small
        warning.textColor = .systemOrange
        warning.font = small
        for l in [help, warning, pythonStatus] {
            l.preferredMaxLayoutWidth = contentWidth
            l.translatesAutoresizingMaskIntoConstraints = false
            l.widthAnchor.constraint(equalToConstant: contentWidth).isActive = true
        }

        // --- Python
        let separator = NSBox()
        separator.boxType = .separator
        separator.translatesAutoresizingMaskIntoConstraints = false
        separator.widthAnchor.constraint(equalToConstant: contentWidth).isActive = true

        let pythonTitle = NSTextField(labelWithString: S.settingsPythonTitle)
        pythonTitle.font = NSFont.boldSystemFont(ofSize: NSFont.systemFontSize)

        autoRadio.target = self
        autoRadio.action = #selector(autoSelected)
        customRadio.target = self
        customRadio.action = #selector(customSelected)
        chooseButton.target = self
        chooseButton.action = #selector(chooseTapped)
        customPathLabel.lineBreakMode = .byTruncatingMiddle
        customPathLabel.textColor = .secondaryLabelColor
        customPathLabel.font = small
        customPathLabel.translatesAutoresizingMaskIntoConstraints = false
        customPathLabel.widthAnchor.constraint(lessThanOrEqualToConstant: 250).isActive = true
        customPathLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let customRow = NSStackView(views: [customRadio, customPathLabel, chooseButton])
        customRow.orientation = .horizontal
        customRow.spacing = 8

        checkButton.target = self
        checkButton.action = #selector(checkTapped)
        copyButton.target = self
        copyButton.action = #selector(copyTapped)
        let buttonRow = NSStackView(views: [checkButton, copyButton])
        buttonRow.orientation = .horizontal
        buttonRow.spacing = 8

        let stack = NSStackView(views: [limitRow, help, warning, separator,
                                        pythonTitle, autoRadio, customRow, pythonStatus, buttonRow])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.setCustomSpacing(16, after: warning)
        stack.setCustomSpacing(16, after: separator)
        stack.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(stack)

        let m: CGFloat = 20
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: m),
            stack.topAnchor.constraint(equalTo: content.topAnchor, constant: m),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -m),
        ])

        apply(AppSettings.maxFiles, notify: false)
        refreshPython()
        content.layoutSubtreeIfNeeded()
        let fitted = stack.fittingSize
        window.setContentSize(NSSize(width: contentWidth + 2 * m, height: fitted.height + 2 * m))
    }

    @objc func show() {
        apply(AppSettings.maxFiles, notify: false)
        refreshPython()
        resizeToFit()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    /// 状态文字长度变化后，窗口高度跟着调整
    private func resizeToFit() {
        guard let content = window.contentView else { return }
        content.layoutSubtreeIfNeeded()
        if let stack = content.subviews.first(where: { $0 is NSStackView }) {
            let h = stack.fittingSize.height + 40
            if abs(window.contentView!.frame.height - h) > 1 {
                window.setContentSize(NSSize(width: window.contentView!.frame.width, height: h))
            }
        }
    }

    // MARK: 文件数上限

    @objc private func fieldChanged() {
        apply(field.integerValue, notify: true)
    }

    @objc private func stepperChanged() {
        apply(stepper.integerValue, notify: true)
    }

    private func apply(_ value: Int, notify: Bool) {
        let v = min(max(value, AppSettings.minMaxFiles), AppSettings.maxMaxFiles)
        if notify { AppSettings.maxFiles = v }
        field.integerValue = v
        stepper.integerValue = v
        warning.isHidden = v <= AppSettings.largeBatchWarning
    }

    // MARK: Python

    private func refreshPython() {
        let custom = PythonSettings.mode == .custom
        autoRadio.state = custom ? .off : .on
        customRadio.state = custom ? .on : .off
        chooseButton.isEnabled = custom
        let path = PythonSettings.customPath
        customPathLabel.stringValue = path.isEmpty ? S.settingsPythonNoneChosen : path
        customPathLabel.toolTip = path.isEmpty ? nil : path

        let summary = PythonEnvironment.shared.summary
        pythonStatus.stringValue = summary.text
        switch summary.kind {
        case .neutral: pythonStatus.textColor = .secondaryLabelColor
        case .good: pythonStatus.textColor = .systemGreen
        case .bad: pythonStatus.textColor = .systemOrange
        }
        resizeToFit()
    }

    @objc private func autoSelected() {
        PythonSettings.update(mode: .auto, path: PythonSettings.customPath)
    }

    @objc private func customSelected() {
        if PythonSettings.customPath.isEmpty {
            // 还没指定过位置：直接让用户选；取消的话单选框要退回去
            PythonChooser.choose(over: window) { [weak self] _ in self?.refreshPython() }
        } else {
            PythonSettings.update(mode: .custom, path: PythonSettings.customPath)
        }
    }

    @objc private func chooseTapped() {
        PythonChooser.choose(over: window) { [weak self] _ in self?.refreshPython() }
    }

    @objc private func checkTapped() {
        PythonEnvironment.shared.check(forceFull: true)
    }

    @objc private func copyTapped() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(SettingsWindowController.installCommand, forType: .string)
        let original = S.settingsCopyInstall
        copyButton.title = S.settingsCopied
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            self?.copyButton.title = original
        }
    }

    func windowWillClose(_ notification: Notification) {
        // 正在输入时直接关窗口，也要把输入的值保存下来
        window.makeFirstResponder(nil)
        fieldChanged()
    }
}
