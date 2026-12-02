import AppKit

/// 用户设置（UserDefaults）。
enum AppSettings {
    static let maxFilesKey = "MaxFilesPerBatch"
    static let defaultMaxFiles = 100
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

/// 设置面板（⌘,）
final class SettingsWindowController: NSObject, NSWindowDelegate {
    static let shared = SettingsWindowController()

    let window: NSWindow
    private let field = NSTextField()
    private let stepper = NSStepper()
    private let help = NSTextField(wrappingLabelWithString: S.settingsMaxFilesHelp)
    private let warning = NSTextField(wrappingLabelWithString: S.settingsLargeWarning)

    private override init() {
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 190),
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
    }

    private func buildUI() {
        guard let content = window.contentView else { return }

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

        stepper.minValue = Double(AppSettings.minMaxFiles)
        stepper.maxValue = Double(AppSettings.maxMaxFiles)
        stepper.increment = 10
        stepper.valueWraps = false
        stepper.target = self
        stepper.action = #selector(stepperChanged)

        help.textColor = .secondaryLabelColor
        help.font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
        warning.textColor = .systemOrange
        warning.font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)

        for v in [label, field, stepper, help, warning] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(v)
        }
        let m: CGFloat = 20
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: m),
            label.topAnchor.constraint(equalTo: content.topAnchor, constant: m + 2),
            field.leadingAnchor.constraint(equalTo: label.trailingAnchor, constant: 8),
            field.centerYAnchor.constraint(equalTo: label.centerYAnchor),
            field.widthAnchor.constraint(equalToConstant: 64),
            stepper.leadingAnchor.constraint(equalTo: field.trailingAnchor, constant: 4),
            stepper.centerYAnchor.constraint(equalTo: label.centerYAnchor),

            help.topAnchor.constraint(equalTo: label.bottomAnchor, constant: 14),
            help.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: m),
            help.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -m),
            warning.topAnchor.constraint(equalTo: help.bottomAnchor, constant: 8),
            warning.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: m),
            warning.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -m),
            warning.bottomAnchor.constraint(lessThanOrEqualTo: content.bottomAnchor, constant: -m),
        ])
        apply(AppSettings.maxFiles, notify: false)
    }

    @objc func show() {
        apply(AppSettings.maxFiles, notify: false)
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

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

    func windowWillClose(_ notification: Notification) {
        // 正在输入时直接关窗口，也要把输入的值保存下来
        window.makeFirstResponder(nil)
        fieldChanged()
    }
}
