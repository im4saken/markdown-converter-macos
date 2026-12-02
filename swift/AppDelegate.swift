import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var controller: MainWindowController?
    private var launched = false
    private var pendingOpen: [URL] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        let c = MainWindowController()
        controller = c
        buildMenu(target: c)
        c.window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        launched = true
        if !pendingOpen.isEmpty {
            c.add(urls: pendingOpen, autoStart: true)
            pendingOpen.removeAll()
        }
    }

    /// 拖到图标上 / 「打开方式」：加入列表并自动开始（保持原来“拖上去就转”的体验）
    func application(_ application: NSApplication, open urls: [URL]) {
        if launched, let c = controller {
            c.window.makeKeyAndOrderFront(nil)
            c.add(urls: urls, autoStart: true)
        } else {
            pendingOpen.append(contentsOf: urls)
        }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let c = controller, c.isRunning else { return .terminateNow }
        // 不能用阻塞的 runModal：退出请求来自 AppleScript / 后台时，对话框可能藏在别的窗口后面，
        // 应用就一直卡在“等待回答”。改成非阻塞确认，并在转换提前结束时自动放行。
        c.confirmQuit { shouldQuit in
            NSApp.reply(toApplicationShouldTerminate: shouldQuit)
        }
        return .terminateLater
    }

    /// 自己指定名称和说明文字，这样「关于」面板一定跟随界面语言
    @objc private func showAbout() {
        let credits = NSAttributedString(
            string: S.aboutCredits,
            attributes: [
                .font: NSFont.systemFont(ofSize: 11),
                .foregroundColor: NSColor.labelColor,
            ]
        )
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationName: S.appName,
            .credits: credits,
        ])
        NSApp.activate(ignoringOtherApps: true)
    }

    private func buildMenu(target c: MainWindowController) {
        let mainMenu = NSMenu()

        let appItem = NSMenuItem()
        mainMenu.addItem(appItem)
        let appMenu = NSMenu()
        appItem.submenu = appMenu
        let about = appMenu.addItem(withTitle: S.menuAbout,
                                    action: #selector(showAbout),
                                    keyEquivalent: "")
        about.target = self
        appMenu.addItem(.separator())
        let settings = appMenu.addItem(withTitle: S.menuSettings,
                                       action: #selector(SettingsWindowController.show),
                                       keyEquivalent: ",")
        settings.target = SettingsWindowController.shared
        let py = appMenu.addItem(withTitle: S.menuChoosePython,
                                 action: #selector(MainWindowController.choosePythonAction),
                                 keyEquivalent: "")
        py.target = c
        let recheck = appMenu.addItem(withTitle: S.menuCheckPython,
                                      action: #selector(MainWindowController.checkPythonAction),
                                      keyEquivalent: "")
        recheck.target = c
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: S.menuQuit,
                        action: #selector(NSApplication.terminate(_:)),
                        keyEquivalent: "q")

        let fileItem = NSMenuItem()
        mainMenu.addItem(fileItem)
        let fileMenu = NSMenu(title: S.menuFile)
        fileItem.submenu = fileMenu
        let add = fileMenu.addItem(withTitle: S.addFiles,
                                   action: #selector(MainWindowController.addFiles),
                                   keyEquivalent: "o")
        add.target = c

        let windowItem = NSMenuItem()
        mainMenu.addItem(windowItem)
        let windowMenu = NSMenu(title: S.menuWindow)
        windowItem.submenu = windowMenu
        windowMenu.addItem(withTitle: S.menuMinimize,
                           action: #selector(NSWindow.performMiniaturize(_:)),
                           keyEquivalent: "m")
        windowMenu.addItem(withTitle: S.menuClose,
                           action: #selector(NSWindow.performClose(_:)),
                           keyEquivalent: "w")
        NSApp.windowsMenu = windowMenu

        NSApp.mainMenu = mainMenu
    }
}
