import AppKit

// MARK: - Model

struct PythonInfo {
    let path: String
    let pythonVersion: String
    let markitdownVersion: String
}

enum PythonProblem: Error {
    case notFound                       // 自动查找没找到
    case noCustomChosen                 // 选了“自定义”但没指定位置
    case notExecutable(String)          // path
    case tooOld(String, String)         // python version, path
    case noMarkitdown(String)           // path

    var message: String {
        switch self {
        case .notFound: return S.envNotFound
        case .noCustomChosen: return S.envNoCustomChosen
        case .notExecutable(let p): return String(format: S.envNotExecutableFormat, p)
        case .tooOld(let v, let p): return String(format: S.envTooOldFormat, v, p)
        case .noMarkitdown(let p): return String(format: S.envNoMarkitdownFormat, p)
        }
    }
}

enum PythonCheck {
    case ok(PythonInfo)
    case failed(PythonProblem, custom: Bool)
}

// MARK: - Settings (which Python to use)

enum PythonSettings {
    enum Mode: String {
        case auto
        case custom
    }

    private static let modeKey = "PythonMode"
    private static let pathKey = "PythonPath" // 旧版本里“选择 Python…”保存的路径，沿用

    static let didChange = Notification.Name("PythonSettingsDidChange")

    static var customPath: String {
        UserDefaults.standard.string(forKey: pathKey) ?? ""
    }

    static var mode: Mode {
        if let raw = UserDefaults.standard.string(forKey: modeKey), let m = Mode(rawValue: raw) {
            return m
        }
        // 旧版本只保存了路径：有路径就当作自定义
        return customPath.isEmpty ? .auto : .custom
    }

    static func update(mode: Mode, path: String) {
        UserDefaults.standard.set(mode.rawValue, forKey: modeKey)
        UserDefaults.standard.set(path, forKey: pathKey)
        NotificationCenter.default.post(name: didChange, object: nil)
    }
}

// MARK: - Locating and probing Python

enum PythonLocator {
    static let minimumPython = (3, 10)
    private static let lastGoodPathKey = "LastGoodPythonPath"
    private static let lastGoodPyKey = "LastGoodPythonVersion"
    private static let lastGoodMdKey = "LastGoodMarkitdownVersion"

    /// 自动模式下依次尝试的位置
    static func autoCandidates() -> [String] {
        var list: [String] = []
        // 仅本地构建会带 config.json
        if let cfg = Bundle.main.url(forResource: "config", withExtension: "json"),
           let data = try? Data(contentsOf: cfg),
           let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let p = obj["python"] as? String, !p.isEmpty {
            list.append(p)
        }
        let home = NSHomeDirectory()
        list += [
            home + "/.venvs/markitdown/bin/python",
            home + "/.local/pipx/venvs/markitdown/bin/python",
            home + "/Library/Application Support/pipx/venvs/markitdown/bin/python",
            home + "/.local/share/uv/tools/markitdown/bin/python",
            "/opt/homebrew/bin/python3",
            "/usr/local/bin/python3",
        ]
        return list
    }

    // MARK: probing (blocking; never call on the main thread)

    private static func runCapture(_ path: String, args: [String], timeout: TimeInterval) -> (status: Int32, output: String)? {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        p.standardInput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        let pipe = Pipe()
        p.standardOutput = pipe
        do { try p.run() } catch { return nil }

        var data = Data()
        let group = DispatchGroup()
        group.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            data = pipe.fileHandleForReading.readDataToEndOfFile()
            group.leave()
        }
        if group.wait(timeout: .now() + timeout) == .timedOut {
            p.terminate()
            return nil
        }
        p.waitUntilExit()
        return (p.terminationStatus, String(decoding: data, as: UTF8.self))
    }

    private static func parseVersion(_ s: String) -> (Int, Int)? {
        let parts = s.split(separator: ".").compactMap { Int($0) }
        guard parts.count >= 2 else { return nil }
        return (parts[0], parts[1])
    }

    /// 能运行、版本够新、能 import markitdown。
    static func probe(_ path: String) -> Result<PythonInfo, PythonProblem> {
        guard FileManager.default.isExecutableFile(atPath: path) else {
            return .failure(.notExecutable(path))
        }
        // 注意：不用 -I，pip --user 装的包要靠用户 site-packages 才找得到
        let script = """
        import sys
        print("%d.%d.%d" % tuple(sys.version_info[:3]))
        try:
            import markitdown
        except Exception:
            print("NOMD")
        else:
            try:
                from importlib.metadata import version
                print(version("markitdown"))
            except Exception:
                print("?")
        """
        guard let result = runCapture(path, args: ["-c", script], timeout: 30) else {
            return .failure(.notExecutable(path))
        }
        let lines = result.output.split(whereSeparator: { $0 == "\n" || $0 == "\r" }).map(String.init)
        guard let pyVersion = lines.first, let parsed = parseVersion(pyVersion) else {
            return .failure(.notExecutable(path))
        }
        if parsed.0 < minimumPython.0 || (parsed.0 == minimumPython.0 && parsed.1 < minimumPython.1) {
            return .failure(.tooOld(pyVersion, path))
        }
        let md = lines.count > 1 ? lines[1] : "NOMD"
        if md == "NOMD" {
            return .failure(.noMarkitdown(path))
        }
        return .success(PythonInfo(path: path, pythonVersion: pyVersion, markitdownVersion: md))
    }

    /// 完整检查：按当前设置（自动 / 自定义）找一个可用的 Python。会阻塞。
    static func checkFull() -> PythonCheck {
        switch PythonSettings.mode {
        case .custom:
            let path = PythonSettings.customPath
            if path.isEmpty { return .failed(.noCustomChosen, custom: true) }
            switch probe(path) {
            case .success(let info): return .ok(info)
            case .failure(let problem): return .failed(problem, custom: true)
            }
        case .auto:
            var firstProblem: PythonProblem?
            var seen = Set<String>()
            for c in autoCandidates() where seen.insert(c).inserted {
                guard FileManager.default.isExecutableFile(atPath: c) else { continue }
                switch probe(c) {
                case .success(let info):
                    return .ok(info)
                case .failure(let problem):
                    // 记下第一个“找到了 Python 但不能用”的原因，比笼统的“没找到”更有用
                    if firstProblem == nil { firstProblem = problem }
                }
            }
            return .failed(firstProblem ?? .notFound, custom: false)
        }
    }

    // MARK: remembering the last good result (so later launches need no check)

    static func lastGood() -> PythonInfo? {
        let d = UserDefaults.standard
        guard let path = d.string(forKey: lastGoodPathKey),
              FileManager.default.isExecutableFile(atPath: path) else { return nil }
        // 换了设置：自定义模式下必须还是那个路径
        if PythonSettings.mode == .custom && path != PythonSettings.customPath { return nil }
        return PythonInfo(path: path,
                          pythonVersion: d.string(forKey: lastGoodPyKey) ?? "?",
                          markitdownVersion: d.string(forKey: lastGoodMdKey) ?? "?")
    }

    static func remember(_ info: PythonInfo) {
        let d = UserDefaults.standard
        d.set(info.path, forKey: lastGoodPathKey)
        d.set(info.pythonVersion, forKey: lastGoodPyKey)
        d.set(info.markitdownVersion, forKey: lastGoodMdKey)
    }

    static func forget() {
        let d = UserDefaults.standard
        d.removeObject(forKey: lastGoodPathKey)
        d.removeObject(forKey: lastGoodPyKey)
        d.removeObject(forKey: lastGoodMdKey)
    }

    // MARK: turning a user's selection into an interpreter

    /// 用户可以选：python 可执行文件 / 虚拟环境文件夹 / markitdown 命令。返回解释器路径。
    static func interpreter(forSelection url: URL) -> String? {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { return nil }

        if isDir.boolValue {
            for rel in ["bin/python", "bin/python3", "python", "python3"] {
                let p = url.appendingPathComponent(rel).path
                if fm.isExecutableFile(atPath: p) { return p }
            }
            return nil
        }
        if isScript(url) {
            return interpreterFromScript(url)
        }
        return fm.isExecutableFile(atPath: url.path) ? url.path : nil
    }

    private static func firstBytes(of url: URL, count: Int = 2048) -> String? {
        guard let h = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? h.close() }
        let data = h.readData(ofLength: count)
        return String(data: data, encoding: .utf8)
    }

    private static func isScript(_ url: URL) -> Bool {
        (firstBytes(of: url.resolvingSymlinksInPath(), count: 2) ?? "").hasPrefix("#!")
    }

    /// 读 markitdown 命令（pip / pipx 生成的脚本）的 #! 行，找出它用的 Python。
    private static func interpreterFromScript(_ url: URL) -> String? {
        let real = url.resolvingSymlinksInPath() // pipx 的 ~/.local/bin/markitdown 是指向 venv 的符号链接
        guard let head = firstBytes(of: real) else { return nil }
        let lines = head.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        guard let first = lines.first, first.hasPrefix("#!") else { return nil }
        let tokens = first.dropFirst(2).split(separator: " ").map(String.init)
        guard let exe = tokens.first else { return nil }
        let fm = FileManager.default

        if exe.hasSuffix("/sh") || exe.hasSuffix("/bash") {
            // 路径太长时 pip 会生成：#!/bin/sh  然后  '''exec' "/path/to/python" "$0" "$@"
            for line in lines.prefix(8) {
                if let r = line.range(of: #"exec'\s+"([^"]+)""#, options: .regularExpression) {
                    let match = String(line[r])
                    if let q1 = match.firstIndex(of: "\""), let q2 = match.lastIndex(of: "\""), q1 < q2 {
                        let path = String(match[match.index(after: q1)..<q2])
                        if fm.isExecutableFile(atPath: path) { return path }
                    }
                }
            }
            return nil
        }
        if exe.hasSuffix("/env") {
            return nil // #!/usr/bin/env python3：无法确定是哪一个 Python
        }
        return fm.isExecutableFile(atPath: exe) ? exe : nil
    }
}

// MARK: - Shared environment state

/// 当前 Python / markitdown 环境的状态。主窗口和设置面板都观察它。
/// 只在第一次通过检查后记住结果；之后启动不再起 Python 进程，除非检查失败或设置改变。
final class PythonEnvironment {
    static let shared = PythonEnvironment()
    static let didChange = Notification.Name("PythonEnvironmentDidChange")

    enum State {
        case unknown
        case checking
        case ok(PythonInfo)
        case failed(PythonProblem, custom: Bool)
    }

    private(set) var state: State = .unknown
    private var generation = 0

    var info: PythonInfo? {
        if case .ok(let i) = state { return i }
        return nil
    }

    var isOK: Bool { info != nil }

    var isFailed: Bool {
        if case .failed = state { return true }
        return false
    }

    private init() {
        // 用户改了设置（自动 / 自定义 / 路径）：重新完整检查
        NotificationCenter.default.addObserver(forName: PythonSettings.didChange, object: nil, queue: .main) { [weak self] _ in
            self?.check(forceFull: true)
        }
        // 失败状态下用户回到本应用（比如刚在终端里 pipx install 完）：自动再查一次
        NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self = self, self.isFailed else { return }
            self.check(forceFull: true)
        }
    }

    /// 主线程调用。forceFull=false 时优先用上次通过检查的结果（不启动 Python）。
    func check(forceFull: Bool) {
        if !forceFull, let good = PythonLocator.lastGood() {
            generation += 1
            set(.ok(good))
            return
        }
        generation += 1
        let gen = generation
        if !isFailed { set(.checking) } // 失败状态下静默重查，避免提示条闪烁

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = PythonLocator.checkFull()
            DispatchQueue.main.async {
                guard let self = self, gen == self.generation else { return } // 已被更新的检查取代
                switch result {
                case .ok(let info):
                    PythonLocator.remember(info)
                    self.set(.ok(info))
                case .failed(let problem, let custom):
                    PythonLocator.forget()
                    self.set(.failed(problem, custom: custom))
                }
            }
        }
    }

    private func set(_ new: State) {
        state = new
        NotificationCenter.default.post(name: PythonEnvironment.didChange, object: nil)
    }

    /// 给界面显示用的一句话
    var summary: (text: String, kind: Kind) {
        switch state {
        case .unknown, .checking:
            return (S.envChecking, .neutral)
        case .ok(let i):
            return (String(format: S.envOKFormat, i.markitdownVersion, i.pythonVersion, i.path), .good)
        case .failed(let problem, let custom):
            let text = custom ? String(format: S.envCustomPrefixFormat, problem.message) : problem.message
            return (text, .bad)
        }
    }

    enum Kind {
        case neutral, good, bad
    }
}

// MARK: - Choosing a location

enum PythonChooser {
    private enum Failure: Error {
        case noInterpreter
        case problem(PythonProblem)
    }

    /// 弹出选择面板。成功（通过检查）后保存为“自定义位置”，并回调 true。
    static func choose(over window: NSWindow?, completion: ((Bool) -> Void)? = nil) {
        let panel = NSOpenPanel()
        panel.message = S.settingsChoosePrompt
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.showsHiddenFiles = true // venv 常在 ~/.venvs、~/.local 这类隐藏目录里
        panel.directoryURL = URL(fileURLWithPath: NSHomeDirectory())

        let handle: (NSApplication.ModalResponse) -> Void = { resp in
            guard resp == .OK, let url = panel.url else {
                completion?(false)
                return
            }
            validate(url, over: window, completion: completion)
        }
        if let w = window, w.isVisible {
            panel.beginSheetModal(for: w, completionHandler: handle)
        } else {
            handle(panel.runModal())
        }
    }

    private static func validate(_ url: URL, over window: NSWindow?, completion: ((Bool) -> Void)?) {
        DispatchQueue.global(qos: .userInitiated).async {
            let outcome: Result<PythonInfo, Failure>
            if let py = PythonLocator.interpreter(forSelection: url) {
                switch PythonLocator.probe(py) {
                case .success(let info): outcome = .success(info)
                case .failure(let problem): outcome = .failure(.problem(problem))
                }
            } else {
                outcome = .failure(.noInterpreter)
            }
            DispatchQueue.main.async {
                switch outcome {
                case .success(let info):
                    PythonSettings.update(mode: .custom, path: info.path)
                    completion?(true)
                case .failure(let failure):
                    let body: String
                    switch failure {
                    case .noInterpreter: body = String(format: S.chooseNoInterpreterFormat, url.lastPathComponent)
                    case .problem(let p): body = p.message
                    }
                    show(error: body, over: window)
                    completion?(false)
                }
            }
        }
    }

    private static func show(error body: String, over window: NSWindow?) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = S.chooseUnusableTitle
        alert.informativeText = body
        alert.addButton(withTitle: S.ok)
        if let w = window, w.isVisible {
            alert.beginSheetModal(for: w, completionHandler: nil)
        } else {
            alert.runModal()
        }
    }
}
