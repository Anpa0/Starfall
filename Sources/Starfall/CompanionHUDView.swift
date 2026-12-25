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

/// The blossom cloud, matched to the high-resolution Skydive capture:
/// three puffy periwinkle-blue lobes (centre-top, left, right) over a wide
/// base, with a soft blue halo. The dark drop glyph is the agent cursor,
/// rendered on top by AgentCursor.
struct BlossomView: View {
    var body: some View {
        ZStack {
            // Hazy blue halo bleeding outward (as in the capture).
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Theme.blossomGlow.opacity(0.55), Theme.blossomGlow.opacity(0.0)],
                        center: .center,
                        startRadius: 6,
                        endRadius: 44
                    )
                )
                .frame(width: 96, height: 96)
                .blur(radius: 7)

            CloudShape()
                .fill(
                    LinearGradient(
                        stops: [
                            .init(color: Theme.blossomLight, location: 0.0),
                            .init(color: Theme.blossomMid, location: 0.38),
                            .init(color: Color(hex: 0x6389D6), location: 0.74),
                            .init(color: Theme.blossomDeep, location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            // Soft sheen on the upper lobes.
            CloudShape()
                .fill(
                    RadialGradient(
                        colors: [Color.white.opacity(0.28), Color.white.opacity(0.0)],
                        center: UnitPoint(x: 0.40, y: 0.26),
                        startRadius: 0,
                        endRadius: 26
                    )
                )
                .blendMode(.screen)
        }
        .frame(width: Theme.orbSize, height: Theme.orbSize)
    }
}

/// Cloud silhouette inside a 60 x 60 design box: centre-top lobe, left and
/// right lobes, and a wide rounded base, all filled as one union.
struct CloudShape: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 60
        let sy = rect.height / 60
        func ellipse(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> CGRect {
            CGRect(
                x: rect.minX + (cx - rx) * sx,
                y: rect.minY + (cy - ry) * sy,
                width: rx * 2 * sx,
                height: ry * 2 * sy
            )
        }
        var p = Path()
        p.addEllipse(in: ellipse(30, 20, 12.5, 12.5))    // centre-top lobe
        p.addEllipse(in: ellipse(15.5, 30, 10.5, 10.5))  // left lobe
        p.addEllipse(in: ellipse(44.5, 30, 10.5, 10.5))  // right lobe
        p.addEllipse(in: ellipse(30, 35, 18, 12))        // lower base
        return p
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
