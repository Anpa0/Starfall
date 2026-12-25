import AppKit
import SwiftUI

/// Borderless floating panel that hosts the top-center launcher field.
/// Unlike OverlayPanel it can become key so the text field accepts typing, but
/// the non-activating style mask avoids activating the app when it is shown.
final class LauncherPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    let model = LauncherModel()

    init(
        onSubmit: @escaping (String) -> Void,
        onMic: @escaping () -> Void = {},
        frame: NSRect = NSRect(origin: .zero, size: Theme.launcherPanelSize)
    ) {
        super.init(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = Theme.hudWindowLevel
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        hidesOnDeactivate = false
        isMovable = false
        isMovableByWindowBackground = false
        ignoresMouseEvents = false
        isReleasedWhenClosed = false
        contentView = NSHostingView(
            rootView: LauncherView(model: model, onSubmit: onSubmit, onMic: onMic)
                .environment(\.colorScheme, .dark)
        )
    }
}
