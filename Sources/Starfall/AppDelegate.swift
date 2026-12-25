import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var hud: HUDController?
    private var statusItem: NSStatusItem?
    private var launcherPanel: LauncherPanel?
    private var hotKeyManager: HotKeyManager?
    private var escapeMonitor: Any?
    private let config = StarfallConfig.load()

    func applicationDidFinishLaunching(_ notification: Notification) {
        hud = HUDController()
        hud?.show()
        setupStatusItem()
        setupLauncher()

        // Debug/testing hooks.
        let args = CommandLine.arguments
        if args.contains("--show-launcher") {
            showLauncher()
        }
        if let i = args.firstIndex(of: "--ask"), i + 1 < args.count {
            let question = args[i + 1]
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
                self?.launcherSubmitted(question)
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        hotKeyManager?.unregister()
        if let escapeMonitor {
            NSEvent.removeMonitor(escapeMonitor)
            self.escapeMonitor = nil
        }
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "cloud.fill", accessibilityDescription: "Starfall")
        }
        let menu = NSMenu()
        let quit = NSMenuItem(title: "Quit Starfall", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        menu.addItem(quit)
        item.menu = menu
        statusItem = item
    }

    // MARK: - Launcher

    private func setupLauncher() {
        launcherPanel = LauncherPanel(onSubmit: { [weak self] text in
            self?.launcherSubmitted(text)
        })

        hotKeyManager = HotKeyManager(onHotKey: { [weak self] in
            self?.toggleLauncher()
        })

        // Local monitor: Esc hides the launcher when it is visible.
        escapeMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard event.keyCode == 53 else { return event } // 53 = Escape
            let handled = MainActor.assumeIsolated {
                guard let self, self.launcherPanel?.isVisible == true else { return false }
                self.hideLauncher()
                return true
            }
            return handled ? nil : event
        }
    }

    private func toggleLauncher() {
        guard let launcherPanel else { return }
        if launcherPanel.isVisible {
            hideLauncher()
        } else {
            showLauncher()
        }
    }

    private func showLauncher() {
        guard let launcherPanel,
              let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let visible = screen.frame // full screen frame including the menu bar
        let size = Theme.launcherPanelSize
        let frame = NSRect(
            x: visible.midX - size.width / 2,
            y: visible.maxY - Theme.launcherTopInset - size.height,
            width: size.width,
            height: size.height
        )
        launcherPanel.setFrame(frame, display: true)
        // The .nonactivatingPanel style lets the panel become key without
        // activating Starfall, so the current app stays active and focused.
        launcherPanel.makeKeyAndOrderFront(nil)
        launcherPanel.model.openCount += 1
        hud?.setVisible(false)
    }

    private func hideLauncher() {
        launcherPanel?.orderOut(nil)
        hud?.setVisible(true)
    }

    // MARK: - Request pipeline

    private func launcherSubmitted(_ text: String) {
        launcherPanel?.orderOut(nil)
        // Show the HUD immediately; its own windows are excluded from the screenshot.
        hud?.showWorking()
        Task { @MainActor in
            await runRequest(text)
        }
    }

    private func runRequest(_ text: String) async {
        do {
            print("Starfall request: \(text)")
            let image = try await ScreenCapture.captureMainDisplayJPEG()
            print("Starfall screenshot: \(image.count) bytes")
            let client = OpenRouterClient(apiKey: config.openRouterAPIKey, model: config.model)
            let reply = try await client.reply(prompt: text, imageJPEG: image)
            let trimmed = reply.trimmingCharacters(in: .whitespacesAndNewlines)
            let short = trimmed.count > 110 ? String(trimmed.prefix(110)) + "…" : trimmed
            hud?.showReply(short)
            print("Starfall reply: \(trimmed)")
        } catch {
            hud?.showReply("Error: \(error.localizedDescription)")
            print("Starfall error: \(error.localizedDescription)")
        }
    }
}
