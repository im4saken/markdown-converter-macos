import Foundation

enum ConversionEvent {
    case started(Int)
    case succeeded(Int, URL)
    case failed(Int, String)
}

/// 启动一次 convert.py --stream，解析它的协议行。所有回调都在主线程。
final class ConversionRun {
    var onEvent: ((ConversionEvent) -> Void)?
    var onFinish: ((Int32, String) -> Void)?

    private let process = Process()
    private let group = DispatchGroup()
    private let lock = NSLock()
    private var stderrData = Data()

    init(python: String, script: String, files: [URL], outdir: URL?) {
        var args = [script, "--stream"]
        if let o = outdir {
            args += ["--outdir", o.path]
        }
        args.append("--")
        args += files.map { $0.path }

        process.executableURL = URL(fileURLWithPath: python)
        process.arguments = args
        process.standardInput = FileHandle.nullDevice

        var env = ProcessInfo.processInfo.environment
        env["PYTHONUNBUFFERED"] = "1"
        env["PYTHONIOENCODING"] = "utf-8"
        env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:" + (env["PATH"] ?? "/usr/bin:/bin")
        process.environment = env
    }

    func start() throws {
        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe

        // 三件事都结束才算完成：stdout EOF、stderr EOF、进程退出
        group.enter()
        group.enter()
        group.enter()

        var lineBuffer = Data()
        outPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            guard let self = self else { return }
            let chunk = handle.availableData
            if chunk.isEmpty {
                handle.readabilityHandler = nil
                if !lineBuffer.isEmpty {
                    self.parse(line: lineBuffer)
                    lineBuffer.removeAll()
                }
                self.group.leave()
                return
            }
            lineBuffer.append(chunk)
            while let nl = lineBuffer.firstIndex(of: 0x0A) {
                let line = lineBuffer.subdata(in: lineBuffer.startIndex..<nl)
                lineBuffer.removeSubrange(lineBuffer.startIndex...nl)
                self.parse(line: line)
            }
        }

        // stderr 必须有人读，否则管道写满后 Python 会卡死
        errPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            guard let self = self else { return }
            let chunk = handle.availableData
            if chunk.isEmpty {
                handle.readabilityHandler = nil
                self.group.leave()
                return
            }
            self.lock.lock()
            self.stderrData.append(chunk)
            if self.stderrData.count > 65536 {
                self.stderrData = self.stderrData.suffix(32768)
            }
            self.lock.unlock()
        }

        process.terminationHandler = { [weak self] _ in
            self?.group.leave()
        }

        group.notify(queue: .main) { [weak self] in
            guard let self = self else { return }
            self.onFinish?(self.process.terminationStatus, self.stderrTail())
        }

        do {
            try process.run()
        } catch {
            outPipe.fileHandleForReading.readabilityHandler = nil
            errPipe.fileHandleForReading.readabilityHandler = nil
            // 让 group 平衡，避免 notify 悬空；onFinish 不会被调用
            process.terminationHandler = nil
            group.leave()
            group.leave()
            group.leave()
            onFinish = nil
            throw error
        }
    }

    func terminate() {
        if process.isRunning {
            process.terminate()
        }
    }

    private func stderrTail() -> String {
        lock.lock()
        let data = stderrData
        lock.unlock()
        let text = String(decoding: data, as: UTF8.self)
        let lines = text.split(whereSeparator: { $0 == "\n" || $0 == "\r" })
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return lines.last ?? ""
    }

    private func emit(_ event: ConversionEvent) {
        DispatchQueue.main.async { [weak self] in
            self?.onEvent?(event)
        }
    }

    private func parse(line data: Data) {
        var line = String(decoding: data, as: UTF8.self)
        if line.hasSuffix("\r") { line.removeLast() }
        let parts = line.split(separator: "\t", maxSplits: 2, omittingEmptySubsequences: false).map(String.init)
        guard let kind = parts.first else { return }
        switch kind {
        case "start":
            if parts.count >= 2, let idx = Int(parts[1]) {
                emit(.started(idx))
            }
        case "ok":
            if parts.count >= 3, let idx = Int(parts[1]) {
                emit(.succeeded(idx, URL(fileURLWithPath: parts[2])))
            }
        case "fail":
            if parts.count >= 2, let idx = Int(parts[1]) {
                emit(.failed(idx, parts.count >= 3 ? parts[2] : ""))
            }
        default:
            break // 汇总行等，忽略
        }
    }
}
