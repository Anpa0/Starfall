import SwiftUI
import AppKit

/// All visual constants for Starfall's HUD live here so colors, sizes and timings
/// can be changed in one place. Geometry was measured from the real Skydive app
/// (see reference/skydive-ui-measured.md); palette values are matched from
/// screenshots in reference/shots/.
enum Theme {

    // MARK: - Window geometry (measured, points)

    /// Companion window (blossom/orb canvas): 509 x 150, top edge y=5, centered.
    static let companionSize = CGSize(width: 509, height: 150)
    static let companionTopInset: CGFloat = 5

    /// Status capsule window: 397 x 169, flush to the top edge, centered.
    static let capsuleSize = CGSize(width: 397, height: 169)

    /// Window level Skydive's HUD windows sit at (CGWindow layer 104).
    static let hudWindowLevel = NSWindow.Level(rawValue: 104)

    // MARK: - Status capsule

    /// Visible capsule height (measured from Skydive's "Connecting…" pill).
    static let pillHeight: CGFloat = 24
    /// Distance from the top edge of the capsule window to the top of the visible pill.
    /// Measured from Skydive's launch frame: the pill sits below the orb and only
    /// touches its bottom edge, so the blossom and its drop cursor stay visible.
    static let pillTopInset: CGFloat = 82
    static let pillHorizontalPadding: CGFloat = 10
    static let pillSpacing: CGFloat = 8
    static let pillFontSize: CGFloat = 12

    /// Dark charcoal capsule fill (sampled from screenshots).
    static let pillBackground = Color(hex: 0x1C1C1E)
    /// Light gray status text.
    static let pillText = Color(hex: 0xB9B9BF)
    /// Hairline highlight on the capsule rim.
    static let pillRim = Color.white.opacity(0.08)

    // MARK: - Blossom ("cloud") orb

    /// Cloud width on screen — measured from the real Skydive crop (~51 pt).
    static let orbSize: CGFloat = 50
    /// Distance from the top of the companion window to the top of the orb
    /// (keeps the cloud top at ~27 pt below the screen edge, as measured).
    static let orbTopInset: CGFloat = 22

    /// Cloud palette sampled from the high-resolution Skydive capture
    /// (reference/shots/skydive-orb/orb-crop-4x.png): soft periwinkle blue,
    /// light top fading to a deeper blue base, with a hazy blue halo.
    static let blossomLight = Color(hex: 0x9DBBF0)
    static let blossomMid = Color(hex: 0x7B9FE4)
    static let blossomDeep = Color(hex: 0x4C73C2)
    static let blossomGlow = Color(hex: 0x6F94DD)
    /// Dark navy teardrop glyph with a white outline.
    static let blossomDrop = Color(hex: 0x0F1D3A)
    static let blossomDropOutline = Color.white.opacity(0.95)

    // MARK: - Agent cursor (Skydive's own pointer, independent of the system pointer)

    /// Size of the visible drop-glyph cursor (nudged up from 16 pt per user feedback).
    static let cursorGlyphSize = CGSize(width: 18, height: 21)
    /// Glide durations: "fast" is the default (Skydive's Fast action pace).
    static let cursorGlideFast: Double = 0.30
    static let cursorGlideStandard: Double = 0.70

    // MARK: - Hover controls on the orb

    static let hoverControlSize: CGFloat = 16
    static let hoverControlBackground = Color(hex: 0x2A2A2E, opacity: 0.92)
    static let hoverControlIcon = Color(hex: 0xE5E5EA)

    // MARK: - Stop dot

    static let stopDotSize: CGFloat = 12
    static let stopDotGlyph = Color(hex: 0x151517)

    // MARK: - Launcher panel

    /// Launcher window: sized for the glass field plus shadow margins.
    /// The Skydive capture's glass bar runs wider than 180 pt (the crop cuts its
    /// text), so the field is wide enough for the full "Control computer" prompt.
    static let launcherPanelSize = CGSize(width: 440, height: 84)
    /// Distance from the screen top (menu bar included) to the top edge of the launcher window.
    /// Skydive's launcher field top was measured at ~45 pt below the screen top.
    static let launcherTopInset: CGFloat = 22
    static let launcherContentTopPadding: CGFloat = 23
    static let launcherFieldWidth: CGFloat = 360
    static let launcherFieldHeight: CGFloat = 28
    static let launcherFieldCornerRadius: CGFloat = 14
    static let launcherFieldHorizontalPadding: CGFloat = 12
    static let launcherFieldSpacing: CGFloat = 6
    static let launcherFieldFontSize: CGFloat = 12.5
    static let launcherMicSize: CGFloat = 13
    static let launcherMicButtonSize: CGFloat = 20
    static let launcherCaptionFontSize: CGFloat = 11
    static let launcherCaptionTopSpacing: CGFloat = 7

    /// Translucent dark glass bar (Skydive's launcher field lets the cloud glow bleed through).
    static let launcherBackground = Color(hex: 0x1B1B1E, opacity: 0.45)
    static let launcherRim = Color.white.opacity(0.16)
    static let launcherRimWidth: CGFloat = 0.5
    static let launcherText = Color(hex: 0xF2F2F5)
    static let launcherPlaceholder = Color(hex: 0x8A8A90)
    static let launcherIcon = Color(hex: 0xB9B9BF)
    /// Accent while listening (mic icon, "Listening…" caption).
    static let launcherListening = Color(hex: 0xFF6B5A)
    static let launcherCaption = Color(hex: 0x77777D)
    static let launcherShadow = Color.black.opacity(0.35)
    static let launcherShadowRadius: CGFloat = 10
    static let launcherShadowX: CGFloat = 0
    static let launcherShadowY: CGFloat = 2

    // MARK: - Motion

    static let spinnerPeriod: Double = 0.9

    // MARK: - Launch timeline (seconds) — matches the measured launch sequence

    /// "Starting voice…" with spinner.
    static let startingVoiceDuration: Double = 2.2
    /// "Connecting…" with stop dot.
    static let connectingDuration: Double = 1.6
}

extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}
