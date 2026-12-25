import AppKit
import SwiftUI

/// Skydive-style agent cursor: a small navy drop glyph on its own click-through
/// panel that glides across the screen independently of the system pointer.
/// At rest it sits inside the blossom orb (its "home").
@MainActor
final class AgentCursor {
    static let shared = AgentCursor()

    private var panel: NSPanel?
    private var isVisible = false

    /// Current glyph centre in top-left global screen coordinates (points).
    private(set) var position: CGPoint = .zero
    /// Resting place: the centre of the blossom orb.
    var home: CGPoint = .zero

    private static let padding: CGFloat = 10

    private init() {}

    private func ensurePanel() -> NSPanel {
        if let panel { return panel }
        let size = windowSize
        let p = NSPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.level = NSWindow.Level(rawValue: 105)
        p.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        p.ignoresMouseEvents = true
        p.hidesOnDeactivate = false
        p.isMovable = false
        p.isReleasedWhenClosed = false
        p.contentView = NSHostingView(rootView: AgentCursorView())
        panel = p
        return p
    }

    private var windowSize: CGSize {
        CGSize(
            width: Theme.cursorGlyphSize.width + Self.padding * 2,
            height: Theme.cursorGlyphSize.height + Self.padding * 2
        )
    }

    /// Window origin (bottom-left based) for a glyph centre given in top-left global coords.
    private func windowOrigin(for point: CGPoint) -> CGPoint {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return .zero }
        let x = point.x - Theme.cursorGlyphSize.width / 2 - Self.padding
        let y = screen.frame.maxY - point.y - Theme.cursorGlyphSize.height / 2 - Self.padding
        return CGPoint(x: x, y: y)
    }

    func show(at point: CGPoint? = nil) {
        let p = ensurePanel()
        position = point ?? position
        p.setFrameOrigin(windowOrigin(for: position))
        p.orderFrontRegardless()
        isVisible = true
    }

    func hide() {
        isVisible = false
        panel?.orderOut(nil)
    }

    func jump(to point: CGPoint) {
        position = point
        panel?.setFrameOrigin(windowOrigin(for: point))
    }

    /// Move back to the blossom (its resting place) and wait for the glide.
    func goHome(animated: Bool = true) async {
        guard isVisible else { return }
        if animated {
            await glide(to: home, duration: Theme.cursorGlideFast)
        } else {
            jump(to: home)
        }
    }

    /// Glide the cursor to a point (top-left global coords) and wait until it arrives.
    func glide(to point: CGPoint, duration: Double = Theme.cursorGlideFast) async {
        guard isVisible else { return }
        let p = ensurePanel()
        let target = windowOrigin(for: point)
        await NSAnimationContext.runAnimationGroup { context in
            context.duration = duration
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            p.animator().setFrameOrigin(target)
        }
        position = point
        try? await Task.sleep(nanoseconds: UInt64((duration + 0.04) * 1_000_000_000))
    }
}

/// The cursor glyph itself — Skydive's own mark path (the rounded dark pod /
/// pointer, from SkydiveMark.svg and LauncherCursor.png): dark navy fill with a
/// white outline and a soft blue glow.
struct AgentCursorView: View {
    var body: some View {
        SkydiveGlyphShape()
            .fill(Theme.blossomDrop)
            .overlay(
                SkydiveGlyphShape()
                    .stroke(Theme.blossomDropOutline, lineWidth: 1.4)
            )
            .frame(width: Theme.cursorGlyphSize.width, height: Theme.cursorGlyphSize.height)
            // Glow lives in .background so it never inflates the glyph's layout
            // size (a same-stack 30 pt circle previously made the glyph render ~29 pt).
            .background(
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Theme.blossomGlow.opacity(0.40), Theme.blossomGlow.opacity(0.0)],
                            center: .center,
                            startRadius: 2,
                            endRadius: 15
                        )
                    )
                    .frame(width: 30, height: 30)
                    .blur(radius: 4)
            )
            .shadow(color: .black.opacity(0.30), radius: 2, x: 0, y: 1)
            .frame(
                width: Theme.cursorGlyphSize.width + 20,
                height: Theme.cursorGlyphSize.height + 20
            )
    }
}
