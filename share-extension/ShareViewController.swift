import AppKit
import os

private let log = Logger(subsystem: "com.local.markdown-converter.share", category: "share")

/// 分享菜单入口：收到文件后交给主应用（走和“拖到图标上”相同的 open 事件），然后立刻结束。
/// 扩展运行在沙盒里，只负责转交；真正的转换由未沙盒的主应用完成。
@objc(ShareViewController)
final class ShareViewController: NSViewController {
    private var started = false
    private var label: NSTextField?

    /// 与主应用 FileItem.supportedExtensions / Info.plist 的 CFBundleDocumentTypes 保持一致。
    /// 主应用没有声明的类型（如 .png、.md），沙盒扩展用 NSWorkspace.open 交给它会被系统拒绝
    /// （NSCocoaErrorDomain 256 / “无法打开指定的文件或 URL”），所以在这里先过滤掉。
    private static let supportedExtensions: Set<String> = [
        "pdf", "docx", "pptx", "xlsx", "xls", "html", "csv", "txt", "epub",
    ]

    private static func isSupported(_ url: URL) -> Bool {
        if (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true { return true }
        return supportedExtensions.contains(url.pathExtension.lowercased())
    }

    override func loadView() {
        let v = NSView(frame: NSRect(x: 0, y: 0, width: 320, height: 90))
        let label = NSTextField(labelWithString: NSLocalizedString("Sending to Markdown Converter…", comment: ""))
        self.label = label
        label.translatesAutoresizingMaskIntoConstraints = false
        v.addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: v.centerXAnchor),
            label.centerYAnchor.constraint(equalTo: v.centerYAnchor),
        ])
        view = v
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        DispatchQueue.main.async { [weak self] in self?.start() }
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        start()
    }

    private func start() {
        guard !started else { return }
        started = true
        collectFileURLs { [weak self] urls in
            self?.forward(urls)
        }
    }

    private func collectFileURLs(completion: @escaping ([URL]) -> Void) {
        let items = (extensionContext?.inputItems as? [NSExtensionItem]) ?? []
        let providers = items.flatMap { $0.attachments ?? [] }
        let typeID = "public.file-url"

        let group = DispatchGroup()
        let lock = NSLock()
        var urls: [URL] = []

        for provider in providers where provider.hasItemConformingToTypeIdentifier(typeID) {
            group.enter()
            provider.loadItem(forTypeIdentifier: typeID, options: nil) { item, _ in
                var url: URL?
                if let u = item as? URL {
                    url = u
                } else if let d = item as? Data {
                    url = URL(dataRepresentation: d, relativeTo: nil)
                }
                if let u = url, u.isFileURL {
                    lock.lock()
                    urls.append(u)
                    lock.unlock()
                }
                group.leave()
            }
        }
        group.notify(queue: .main) { completion(urls) }
    }

    /// .../Markdown 转换器.app/Contents/PlugIns/xxx.appex  →  .../Markdown 转换器.app
    private func hostAppURL() -> URL {
        Bundle.main.bundleURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private func forward(_ urls: [URL]) {
        guard !urls.isEmpty else {
            finish()
            return
        }
        let supported = urls.filter { Self.isSupported($0) }
        let skipped = urls.count - supported.count
        if skipped > 0 {
            log.info("skipping \(skipped, privacy: .public) unsupported file(s)")
        }
        guard !supported.isEmpty else {
            showSkippedThenFinish(skipped)
            return
        }
        let urls = supported
        // 沙盒扩展对分享面板给的 URL 要先声明访问再交给 open（对非 security-scoped 的 URL 是无害的空操作）
        let scoped = urls.filter { $0.startAccessingSecurityScopedResource() }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        let host = hostAppURL()
        log.info("handing \(urls.count, privacy: .public) file(s) to \(host.path, privacy: .public)")
        NSWorkspace.shared.open(urls, withApplicationAt: host, configuration: config) { [weak self] app, error in
            scoped.forEach { $0.stopAccessingSecurityScopedResource() }
            if let error = error {
                // 例如 LaunchServices 记录过期（kLSApplicationNotFoundErr）：系统只会弹一个含糊的提示，这里留下日志
                log.error("hand-off failed: \(error.localizedDescription, privacy: .public) (\((error as NSError).domain, privacy: .public) \((error as NSError).code, privacy: .public))")
                for u in urls {
                    log.error("  file: \(u.path, privacy: .public) exists: \(FileManager.default.fileExists(atPath: u.path), privacy: .public)")
                }
            } else {
                log.info("hand-off ok, app launched: \(app != nil, privacy: .public)")
            }
            DispatchQueue.main.async {
                if skipped > 0 { self?.showSkippedThenFinish(skipped) } else { self?.finish() }
            }
        }
    }

    /// 有文件因为格式不支持被跳过：在分享面板里提示一下，约 2 秒后关闭
    private func showSkippedThenFinish(_ skipped: Int) {
        label?.stringValue = String(format: NSLocalizedString("%d file(s) skipped: unsupported type", comment: ""), skipped)
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in self?.finish() }
    }

    private func finish() {
        extensionContext?.completeRequest(returningItems: nil, completionHandler: nil)
    }
}
