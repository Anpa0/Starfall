import SwiftUI

/// The 397 x 169 window at top center: hosts the dark status capsule.
/// The window is much larger than the visible pill, matching the measured
/// Skydive geometry (room for capsule expansion in later states).
struct CapsuleHUDView: View {
    @EnvironmentObject var model: HUDModel

    var body: some View {
        VStack(spacing: 0) {
            Spacer().frame(height: Theme.pillTopInset)

            HStack(spacing: Theme.pillSpacing) {
                Text(model.status)
                    .font(.system(size: Theme.pillFontSize, weight: .medium))
                    .foregroundStyle(Theme.pillText)
                    .lineLimit(1)
                    .fixedSize()

                if model.showsSpinner {
                    AsteriskSpinner()
                } else if model.showsStopDot {
                    StopDot()
                }
            }
            .padding(.horizontal, Theme.pillHorizontalPadding)
            .frame(height: Theme.pillHeight)
            .background(
                Capsule(style: .continuous)
                    .fill(Theme.pillBackground)
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(Theme.pillRim, lineWidth: 0.5)
            )
            .shadow(color: .black.opacity(0.28), radius: 8, x: 0, y: 2)
            .fixedSize()

            Spacer(minLength: 0)
        }
        .frame(width: Theme.capsuleSize.width, height: Theme.capsuleSize.height, alignment: .top)
        .allowsHitTesting(false)
    }
}

/// 8-spoke asterisk spinner, rotating continuously.
struct AsteriskSpinner: View {
    @State private var spinning = false

    var body: some View {
        ZStack {
            ForEach(0..<8, id: \.self) { i in
                Capsule()
                    .fill(Color.white.opacity(0.25 + 0.75 * Double(i) / 7.0))
                    .frame(width: 1.5, height: 4.5)
                    .offset(y: -4.2)
                    .rotationEffect(.degrees(Double(i) * 45))
            }
        }
        .frame(width: 14, height: 14)
        .rotationEffect(.degrees(spinning ? 360 : 0))
        .onAppear {
            withAnimation(.linear(duration: Theme.spinnerPeriod).repeatForever(autoreverses: false)) {
                spinning = true
            }
        }
    }
}

/// White circular stop button with a small dark rounded square inside.
struct StopDot: View {
    var body: some View {
        ZStack {
            Circle()
                .fill(Color.white)
                .frame(width: Theme.stopDotSize, height: Theme.stopDotSize)
            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                .fill(Theme.stopDotGlyph)
                .frame(width: 5, height: 5)
        }
    }
}
