import SwiftUI

/// Shared state driving both HUD windows.
final class HUDModel: ObservableObject {
    @Published var status: String = "Starting voice…"
    @Published var showsSpinner: Bool = true
    @Published var showsStopDot: Bool = true
    @Published var showsOrb: Bool = true
}
