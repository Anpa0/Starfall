import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var hud: HUDController?
    private var statusItem: NSStatusItem?
    private var launcherPanel: LauncherPanel?
    private var hotKeyManager: HotKeyManager?
    private var escapeMonitor: Any?
    private var escapeGlobalMonitor: Any?
    private var lastEscapeTime: TimeInterval = 0
    private var taskHandle: Task<Void, Never>?
    private var voice: PushToTalkTranscriber?
    private let config = StarfallConfig.load()

    func applicationDidFinishLaunching(_ notification: Notification) {
        let controller = HUDController()
        controller.model.onStop = { [weak self] in
            self?.stopCurrentTask()
        }
        controller.model.onClose = { [weak self] in
            self?.hud?.setVisible(false)
        }
        hud = controller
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
        if let i = args.firstIndex(of: "--voice-say"), i + 1 < args.count {
            let spoken = args[i + 1]
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
                self?.runVoiceSayTest(spoken)
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        taskHandle?.cancel()
        hotKeyManager?.unregister()
        if let escapeMonitor {
            NSEvent.removeMonitor(escapeMonitor)
            self.escapeMonitor = nil
        }
        if let escapeGlobalMonitor {
            NSEvent.removeMonitor(escapeGlobalMonitor)
            self.escapeGlobalMonitor = nil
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

    // MARK: - Launcher & voice

    private func setupLauncher() {
        launcherPanel = LauncherPanel(
            onSubmit: { [weak self] text in
                self?.launcherSubmitted(text)
            },
            onMic: { [weak self] in
                self?.toggleVoice()
            }
        )

        setupVoice()

        hotKeyManager = HotKeyManager(
            onHotKey: { [weak self] in
                self?.hotKeyPressed()
            },
            onHotKeyReleased: { [weak self] in
                self?.hotKeyReleased()
            }
        )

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

        // Global monitor: Esc twice within one second stops the running task
        // (Skydive's safety gesture). Needs Accessibility, which tasks require anyway.
        escapeGlobalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard event.keyCode == 53 else { return }
            Task { @MainActor in
                self?.handleGlobalEscape()
            }
        }
    }

    private func setupVoice() {
        let transcriber = PushToTalkTranscriber(
            onPartial: { [weak self] text in
                guard let self else { return }
                self.launcherPanel?.model.isListening = true
                self.launcherPanel?.model.text = text
            },
            onFinal: { [weak self] text in
                guard let self else { return }
                self.launcherPanel?.model.isListening = false
                let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { return }
                self.launcherPanel?.model.text = trimmed
                self.launcherSubmitted(trimmed)
            },
            onError: { [weak self] error in
                self?.launcherPanel?.model.isListening = false
                print("Starfall voice error: \(error.localizedDescription)")
            }
        )
        voice = transcriber
        Task { @MainActor in
            do {
                try await transcriber.prepare()
            } catch {
                print("Starfall voice prepare failed: \(error.localizedDescription)")
            }
        }
    }

    private func hotKeyPressed() {
        if launcherPanel?.isVisible != true {
            showLauncher()
        }
        startVoice()
    }

    private func hotKeyReleased() {
        stopVoice()
    }

    private func toggleVoice() {
        if voice?.isRunning == true {
            stopVoice()
        } else {
            if launcherPanel?.isVisible != true {
                showLauncher()
            }
            startVoice()
        }
    }

    private func startVoice() {
        guard let voice else { return }
        launcherPanel?.model.isListening = true
        Task { @MainActor in
            do {
                try await voice.start()
            } catch {
                self.launcherPanel?.model.isListening = false
                print("Starfall voice start failed: \(error.localizedDescription)")
            }
        }
    }

    private func stopVoice() {
        guard let voice, voice.isRunning else { return }
        Task { @MainActor in
            do {
                try await voice.stop()
            } catch {
                self.launcherPanel?.model.isListening = false
                print("Starfall voice stop failed: \(error.localizedDescription)")
            }
        }
    }

    /// Debug hook: open the launcher, start listening, play `say` through the
    /// speakers, then stop listening — exercises mic capture + STT + the agent.
    private func runVoiceSayTest(_ text: String) {
        Task { @MainActor in
            showLauncher()
            startVoice()
            try? await Task.sleep(nanoseconds: 900_000_000)
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/say")
            process.arguments = [text]
            try? process.run()
            process.waitUntilExit()
            try? await Task.sleep(nanoseconds: 900_000_000)
            stopVoice()
        }
    }

    private func handleGlobalEscape() {
        let now = ProcessInfo.processInfo.systemUptime
        if now - lastEscapeTime < 1.0 {
            lastEscapeTime = 0
            if taskHandle != nil {
                stopCurrentTask()
            }
        } else {
            lastEscapeTime = now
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
        // Orb stays visible behind the glass field; the launcher is ordered on
        // top of it (the drop cursor sits on a higher window level).
        hud?.setLauncherMode(true)
        // The .nonactivatingPanel style lets the panel become key without
        // activating Starfall, so the current app stays active and focused.
        launcherPanel.makeKeyAndOrderFront(nil)
        launcherPanel.model.openCount += 1
    }

    private func hideLauncher() {
        if let voice, voice.isRunning {
            launcherPanel?.model.isListening = false
            Task { @MainActor in await voice.cancel() }
        }
        launcherPanel?.orderOut(nil)
        hud?.setLauncherMode(false)
    }

    // MARK: - Request pipeline

    private func stopCurrentTask() {
        guard taskHandle != nil else { return }
        taskHandle?.cancel()
        taskHandle = nil
        hud?.showReply("Stopped")
        print("Starfall: task stopped by user")
        Task { @MainActor in
            await AgentCursor.shared.goHome()
        }
    }

    private func launcherSubmitted(_ text: String) {
        if let voice, voice.isRunning {
            launcherPanel?.model.isListening = false
            Task { @MainActor in await voice.cancel() }
        }
        launcherPanel?.orderOut(nil)
        // Show the HUD immediately; its own windows are excluded from the screenshot.
        hud?.showWorking()
        taskHandle?.cancel()
        taskHandle = Task { @MainActor in
            await AgentCursor.shared.goHome(animated: false)
            await runAgentLoop(task: text)
            taskHandle = nil
        }
    }

    private static let maxSteps = 8
    private static let stepPauseNanos: UInt64 = 250_000_000

    private func short(_ text: String) -> String {
        text.count > 44 ? String(text.prefix(44)) + "…" : text
    }

    /// The agent loop: screenshot -> model reply (commands) -> execute -> repeat
    /// until the model replies `done` (or the step budget runs out, or the user stops it).
    private func runAgentLoop(task: String) async {
        let client = OpenRouterClient(apiKey: config.openRouterAPIKey, model: config.model)
        var history: [String] = []

        if !InputExecutor.isTrusted(prompt: true) {
            print("Starfall: Accessibility permission not granted yet — request prompt shown")
        }

        print("Starfall task: \(task)")

        for step in 1...Self.maxSteps {
            if Task.isCancelled { return }
            do {
                let shot = try await ScreenCapture.captureMainDisplay()
                print("Starfall step \(step): screenshot \(shot.width)x\(shot.height) \(shot.jpeg.count) bytes")

                let prompt = AgentPrompt.userPrompt(task: task, history: history)
                let reply = try await client.reply(prompt: prompt, imageJPEG: shot.jpeg)
                let trimmedReply = reply.trimmingCharacters(in: .whitespacesAndNewlines)
                print("Starfall step \(step) reply:\n\(trimmedReply)")

                if Task.isCancelled { return }
                let parsed = CommandDSL.parse(trimmedReply)
                history.append("Step \(step): you replied:\n\(trimmedReply)")

                // Enforce the loop contract in code rather than trusting the model's prompt adherence:
                //  - at most two action commands per turn, then a fresh screenshot is taken;
                //  - `done` is only accepted when it is the sole command in the reply, so the
                //    model must actually see the result of its last action before finishing.
                let actionCommands = parsed.filter { command in
                    if case .done = command { return false }
                    return true
                }
                let doneCommand = parsed.first { command in
                    if case .done = command { return true }
                    return false
                }

                var commands: [StarfallCommand]
                if actionCommands.isEmpty {
                    if let doneCommand {
                        commands = [doneCommand]
                    } else {
                        commands = []
                    }
                } else {
                    commands = Array(actionCommands.prefix(2))
                    if doneCommand != nil {
                        print("Starfall: ignoring done in the same reply as actions; verifying next turn")
                    }
                }

                if commands.isEmpty {
                    // No parsable commands — show the model's words and stop.
                    hud?.showReply(short(trimmedReply))
                    print("Starfall: no commands parsed; stopping")
                    await AgentCursor.shared.goHome()
                    return
                }

                var doneText: String?
                for command in commands {
                    if Task.isCancelled { return }
                    if case .done(let text) = command {
                        doneText = text
                        break
                    }
                    hud?.showStatus(command.statusLabel, spinner: false)
                    do {
                        try await InputExecutor.execute(command)
                    } catch {
                        print("Starfall command failed (\(command)): \(error.localizedDescription)")
                        if case InputError.accessibilityPermissionRequired = error {
                            hud?.showReply(short("Error: \(error.localizedDescription)"))
                            return
                        }
                    }
                    try? await Task.sleep(nanoseconds: Self.stepPauseNanos)
                }

                if Task.isCancelled { return }
                if let doneText {
                    await AgentCursor.shared.goHome()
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

        await AgentCursor.shared.goHome()
        hud?.showReply("Stopped after \(Self.maxSteps) steps")
        print("Starfall: step budget exhausted")
    }
}
