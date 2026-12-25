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

    /// Visible capsule height (measured ~30 pt).
    static let pillHeight: CGFloat = 30
    /// Distance from the top edge of the capsule window to the top of the visible pill.
    static let pillTopInset: CGFloat = 45
    static let pillHorizontalPadding: CGFloat = 14
    static let pillSpacing: CGFloat = 10
    static let pillFontSize: CGFloat = 13

    /// Dark charcoal capsule fill (sampled from screenshots).
    static let pillBackground = Color(hex: 0x1C1C1E)
    /// Light gray status text.
    static let pillText = Color(hex: 0xB9B9BF)
    /// Hairline highlight on the capsule rim.
    static let pillRim = Color.white.opacity(0.08)

    // MARK: - Blossom ("cloud") orb

    static let orbSize: CGFloat = 60
    /// Distance from the top of the companion window to the top of the orb.
    static let orbTopInset: CGFloat = 19

    static let blossomLight = Color(hex: 0x7FAEE6)
    static let blossomMid = Color(hex: 0x4F86D0)
    static let blossomDeep = Color(hex: 0x33619F)
    static let blossomDrop = Color(hex: 0x1A2742)

    // MARK: - Stop dot

    static let stopDotSize: CGFloat = 14
    static let stopDotGlyph = Color(hex: 0x151517)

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
