import SwiftUI

/// Shared state driving both HUD windows.
final class HUDModel: ObservableObject {
    @Published var status: String = "Starting voice…"
    @Published var showsSpinner: Bool = true
    @Published var showsStopDot: Bool = true
    @Published var showsOrb: Bool = true

    /// Hover controls on the orb.
    var onStop: (() -> Void)?
    var onClose: (() -> Void)?
}
