import AppKit
import SwiftUI

/// Owns the two top-center HUD windows and drives the launch state sequence.
@MainActor
final class HUDController {
    let model = HUDModel()
    private var companionPanel: OverlayPanel?
    private var capsulePanel: OverlayPanel?
    private var timers: [Timer] = []
    private var hasShown = false
    private var visible = false

    func show() {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let visible = screen.frame  // full screen frame including menu bar

        let companionFrame = NSRect(
            x: visible.midX - Theme.companionSize.width / 2,
            y: visible.maxY - Theme.companionTopInset - Theme.companionSize.height,
            width: Theme.companionSize.width,
            height: Theme.companionSize.height
        )
        let capsuleFrame = NSRect(
            x: visible.midX - Theme.capsuleSize.width / 2,
            y: visible.maxY - Theme.capsuleSize.height,
            width: Theme.capsuleSize.width,
            height: Theme.capsuleSize.height
        )

        // The companion panel accepts mouse events so the orb's hover controls work.
        let companion = OverlayPanel(frame: companionFrame, ignoresMouseEvents: false)
        companion.contentView = NSHostingView(
            rootView: CompanionHUDView().environmentObject(model)
        )
        companion.orderFrontRegardless()

        let capsule = OverlayPanel(frame: capsuleFrame)
        capsule.contentView = NSHostingView(
            rootView: CapsuleHUDView().environmentObject(model)
        )
        capsule.orderFrontRegardless()

        companionPanel = companion
        capsulePanel = capsule
        hasShown = true
        self.visible = true

        // The agent cursor rests at the centre of the blossom orb.
        /// Orb centre in top-left global coordinates.
        let orbCenter = CGPoint(
            x: visible.midX,
            y: Theme.companionTopInset + Theme.orbTopInset + Theme.orbSize / 2
        )
        AgentCursor.shared.home = orbCenter
        AgentCursor.shared.show(at: orbCenter)

        runLaunchSequence()
    }

    /// Shows or hides both HUD windows (and the agent cursor with them).
    /// The launcher field and the orb+capsule are alternate states in Skydive:
    /// the HUD is hidden while the launcher is open.
    func setVisible(_ visible: Bool) {
        guard hasShown else { return }
        self.visible = visible
        companionPanel?.ignoresMouseEvents = false
        if visible {
            companionPanel?.orderFrontRegardless()
            capsulePanel?.orderFrontRegardless()
            AgentCursor.shared.show(at: AgentCursor.shared.home)
        } else {
            companionPanel?.orderOut(nil)
            capsulePanel?.orderOut(nil)
            AgentCursor.shared.hide()
        }
    }

    /// While the launcher field is open, Skydive shows the orb behind the glass
    /// field (the cloud peeks above the bar and its glow shows through the glass)
    /// with the drop cursor centred on the field — the status pill is hidden.
    func setLauncherMode(_ on: Bool) {
        guard hasShown else { return }
        if on {
            cancelTimers()
            visible = true
            companionPanel?.ignoresMouseEvents = true
            companionPanel?.orderFrontRegardless()
            capsulePanel?.orderOut(nil)
            AgentCursor.shared.show(at: AgentCursor.shared.home)
        } else {
            setVisible(true)
        }
    }

    /// Task submitted: spinner + "Working…" while the model thinks.
    func showWorking() {
        showStatus("Working…", spinner: true)
    }

    /// Generic status shown in the capsule (e.g. "Clicking…", "Working…").
    func showStatus(_ text: String, spinner: Bool) {
        guard hasShown else { return }
        cancelTimers()
        model.status = text
        model.showsSpinner = spinner
        model.showsStopDot = !spinner
        setVisible(true)
    }

    /// A short reply from the model (or an error) shown in the capsule.
    func showReply(_ text: String) {
        guard hasShown else { return }
        cancelTimers()
        model.status = text
        model.showsSpinner = false
        model.showsStopDot = false
        setVisible(true)
    }

    private func cancelTimers() {
        timers.forEach { $0.invalidate() }
        timers.removeAll()
    }

    /// Mirrors Skydive's observed launch sequence:
    /// "Starting voice…" + spinner -> "Connecting…" + stop dot -> "Listening".
    private func runLaunchSequence() {
        cancelTimers()
        let t1 = Timer.scheduledTimer(withTimeInterval: Theme.startingVoiceDuration, repeats: false) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.model.status = "Connecting…"
                self.model.showsSpinner = false
                self.model.showsStopDot = true
            }
        }
        timers.append(t1)

        let t2 = Timer.scheduledTimer(withTimeInterval: Theme.startingVoiceDuration + Theme.connectingDuration, repeats: false) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.model.status = "Listening"
                self.model.showsSpinner = false
                self.model.showsStopDot = true
            }
        }
        timers.append(t2)
    }
}
