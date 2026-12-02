import AppKit

/// 分享菜单入口：收到文件后交给主应用（走和“拖到图标上”相同的 open 事件），然后立刻结束。
/// 扩展运行在沙盒里，只负责转交；真正的转换由未沙盒的主应用完成。
@objc(ShareViewController)
final class ShareViewController: NSViewController {
    private var started = false

    override func loadView() {
        let v = NSView(frame: NSRect(x: 0, y: 0, width: 320, height: 90))
        let label = NSTextField(labelWithString: NSLocalizedString("Sending to Markdown Converter…", comment: ""))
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
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.open(urls, withApplicationAt: hostAppURL(), configuration: config) { [weak self] _, _ in
            DispatchQueue.main.async { self?.finish() }
        }
    }

    private func finish() {
        extensionContext?.completeRequest(returningItems: nil, completionHandler: nil)
    }
}
