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
            await runAgentLoop(task: text)
        }
    }

    private static let maxSteps = 8
    private static let stepPauseNanos: UInt64 = 250_000_000

    private func short(_ text: String) -> String {
        text.count > 44 ? String(text.prefix(44)) + "…" : text
    }

    /// The agent loop: screenshot -> model reply (commands) -> execute -> repeat
    /// until the model replies `done` (or the step budget runs out).
    private func runAgentLoop(task: String) async {
        let client = OpenRouterClient(apiKey: config.openRouterAPIKey, model: config.model)
        var history: [String] = []

        if !InputExecutor.isTrusted(prompt: true) {
            print("Starfall: Accessibility permission not granted yet — request prompt shown")
        }

        print("Starfall task: \(task)")

        for step in 1...Self.maxSteps {
            do {
                let shot = try await ScreenCapture.captureMainDisplay()
                print("Starfall step \(step): screenshot \(shot.width)x\(shot.height) \(shot.jpeg.count) bytes")

                let prompt = AgentPrompt.userPrompt(
                    task: task, history: history, width: shot.width, height: shot.height
                )
                let reply = try await client.reply(prompt: prompt, imageJPEG: shot.jpeg)
                let trimmedReply = reply.trimmingCharacters(in: .whitespacesAndNewlines)
                print("Starfall step \(step) reply:\n\(trimmedReply)")

                let commands = CommandDSL.parse(trimmedReply)
                history.append("Step \(step): you replied:\n\(trimmedReply)")

                if commands.isEmpty {
                    // No parsable commands — show the model's words and stop.
                    hud?.showReply(short(trimmedReply))
                    print("Starfall: no commands parsed; stopping")
                    return
                }

                var doneText: String?
                for command in commands {
                    if case .done(let text) = command {
                        doneText = text
                        break
                    }
                    hud?.showStatus(command.statusLabel, spinner: false)
                    do {
                        try await InputExecutor.execute(command, imageWidth: shot.width, imageHeight: shot.height)
                    } catch {
                        print("Starfall command failed (\(command)): \(error.localizedDescription)")
                        if case InputError.accessibilityPermissionRequired = error {
                            hud?.showReply(short("Error: \(error.localizedDescription)"))
                            return
                        }
                    }
                    try? await Task.sleep(nanoseconds: Self.stepPauseNanos)
                }

                if let doneText {
                    hud?.showReply(short(doneText))
                    print("Starfall done: \(doneText)")
                    return
                }
            } catch {
                hud?.showReply(short("Error: \(error.localizedDescription)"))
                print("Starfall error: \(error.localizedDescription)")
                return
            }
        }

        hud?.showReply("Stopped after \(Self.maxSteps) steps")
        print("Starfall: step budget exhausted")
    }
}
