import SwiftUI

/// The 509 x 150 window at top center: hosts the blossom ("cloud") orb.
/// The orb is persistent; hovering reveals an X (top-left) to close it and a
/// stop button (bottom-right) to stop the current task.
/// The drop glyph inside the orb is drawn by AgentCursor (home position), not
/// by BlossomView, so the same glyph can leave the orb and glide across the screen.
struct CompanionHUDView: View {
    @EnvironmentObject var model: HUDModel
    @State private var hovering = false

    var body: some View {
        VStack(spacing: 0) {
            Spacer().frame(height: Theme.orbTopInset)
            if model.showsOrb {
                BlossomView()
                    .frame(width: Theme.orbSize, height: Theme.orbSize)
                    .overlay(alignment: .topLeading) {
                        if hovering {
                            closeControl
                                .offset(x: -10, y: -6)
                        }
                    }
                    .overlay(alignment: .bottomTrailing) {
                        if hovering {
                            stopControl
                                .offset(x: 8, y: 8)
                        }
                    }
                    .onHover { inside in
                        hovering = inside
                    }
            }
            Spacer(minLength: 0)
        }
        .frame(width: Theme.companionSize.width, height: Theme.companionSize.height, alignment: .top)
    }

    private var closeControl: some View {
        Button(action: { model.onClose?() }) {
            ZStack {
                Circle()
                    .fill(Theme.hoverControlBackground)
                Image(systemName: "xmark")
                    .font(.system(size: 7.5, weight: .bold))
                    .foregroundStyle(Theme.hoverControlIcon)
            }
            .frame(width: Theme.hoverControlSize, height: Theme.hoverControlSize)
            .overlay(Circle().strokeBorder(Color.white.opacity(0.14), lineWidth: 0.5))
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close Starfall")
    }

    private var stopControl: some View {
        Button(action: { model.onStop?() }) {
            StopDot()
                .frame(width: Theme.hoverControlSize, height: Theme.hoverControlSize)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Stop task")
    }
}

/// The blossom cloud: five soft blue lobes around a lighter centre.
/// (The dark drop glyph is the agent cursor, rendered on top by AgentCursor.)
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
        }
        .frame(width: Theme.orbSize, height: Theme.orbSize)
        .shadow(color: Theme.blossomMid.opacity(0.35), radius: 10, x: 0, y: 0)
    }
}

/// Teardrop (point down) shape used as the dark drop glyph — the agent cursor.
struct DropGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        path.move(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addCurve(
            to: CGPoint(x: rect.minX, y: rect.midY),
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
