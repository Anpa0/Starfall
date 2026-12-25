import AppKit

/// Borderless floating panel that never becomes key/main and never steals focus.
final class OverlayPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    init(frame: NSRect, ignoresMouseEvents: Bool = true) {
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
        self.ignoresMouseEvents = ignoresMouseEvents
        isReleasedWhenClosed = false
    }
}
