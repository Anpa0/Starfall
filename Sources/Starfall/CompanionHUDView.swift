import SwiftUI

/// The 509 x 150 window at top center: hosts the blossom ("cloud") orb.
/// The status capsule window floats on top of the lower part of this window.
struct CompanionHUDView: View {
    @EnvironmentObject var model: HUDModel

    var body: some View {
        VStack(spacing: 0) {
            Spacer().frame(height: Theme.orbTopInset)
            if model.showsOrb {
                BlossomView()
                    .frame(width: Theme.orbSize, height: Theme.orbSize)
            }
            Spacer(minLength: 0)
        }
        .frame(width: Theme.companionSize.width, height: Theme.companionSize.height, alignment: .top)
        .allowsHitTesting(false)
    }
}

/// Placeholder blossom: five soft blue lobes around a lighter centre with a
/// dark navy drop glyph. Refined against the reference screenshots later.
struct BlossomView: View {
    private let lobeRadius: CGFloat = 13
    private let lobeDistance: CGFloat = 15

    var body: some View {
        ZStack {
            ForEach(0..<5, id: \.self) { i in
                let angle = Double(i) * (360.0 / 5.0) - 90.0
                let rad = angle * .pi / 180.0
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Theme.blossomLight, Theme.blossomMid],
                            center: .topLeading,
                            startRadius: 2,
                            endRadius: 30
                        )
                    )
                    .frame(width: lobeRadius * 2, height: lobeRadius * 2)
                    .offset(
                        x: CGFloat(cos(rad)) * lobeDistance,
                        y: CGFloat(sin(rad)) * lobeDistance
                    )
            }

            Circle()
                .fill(
                    RadialGradient(
                        colors: [Theme.blossomLight, Theme.blossomMid, Theme.blossomDeep],
                        center: .center,
                        startRadius: 4,
                        endRadius: 24
                    )
                )
                .frame(width: 36, height: 36)

            DropGlyph()
                .fill(Theme.blossomDrop)
                .frame(width: 14, height: 16)
                .offset(y: 1)
        }
        .frame(width: Theme.orbSize, height: Theme.orbSize)
        .shadow(color: Theme.blossomMid.opacity(0.35), radius: 10, x: 0, y: 0)
    }
}

/// Teardrop (point down) shape used as the dark drop glyph in the orb's centre.
struct DropGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        path.move(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addCurve(
            to: CGPoint(x: rect.minX, y: rect.midY + h * 0.05),
            control1: CGPoint(x: rect.midX - w * 0.30, y: rect.maxY - h * 0.35),
            control2: CGPoint(x: rect.minX, y: rect.maxY - h * 0.45)
        )
        path.addArc(
            center: CGPoint(x: rect.midX, y: rect.midY),
            radius: w / 2,
            startAngle: .degrees(180),
            endAngle: .degrees(0),
            clockwise: false
        )
        path.addCurve(
            to: CGPoint(x: rect.midX, y: rect.maxY),
            control1: CGPoint(x: rect.maxX, y: rect.maxY - h * 0.45),
            control2: CGPoint(x: rect.midX + w * 0.30, y: rect.maxY - h * 0.35)
        )
        path.closeSubpath()
        return path
    }
}
