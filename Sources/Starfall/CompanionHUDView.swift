import SwiftUI

/// The 509 x 150 window at top center: hosts the blossom ("cloud") orb.
/// The orb is persistent; hovering reveals an X (top-left) to close it and a
/// stop button (bottom-right) to stop the current task.
/// The cursor glyph inside the orb is drawn by AgentCursor (home position), not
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

/// The blossom cloud drawn from Skydive's own vector path (SkydiveMark.svg):
/// a scalloped six-lobed flower-cloud with a white rim, glassy light-blue
/// gradient and a soft blue halo — colours come from Theme so they stay themeable.
struct BlossomView: View {
    var body: some View {
        ZStack {
            // Hazy blue halo bleeding outward (as in the real Skydive orb).
            // Same frame as the orb so it never enlarges the ZStack (and the
            // cloud shape) beyond orbSize; the blur bleeds outward on its own.
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Theme.blossomGlow.opacity(0.55), Theme.blossomGlow.opacity(0.0)],
                        center: .center,
                        startRadius: 4,
                        endRadius: Theme.orbSize * 0.5
                    )
                )
                .frame(width: Theme.orbSize, height: Theme.orbSize)
                .blur(radius: 7)

            SkydiveCloudShape()
                .fill(
                    LinearGradient(
                        stops: [
                            .init(color: Color(hex: 0xC2DCFF), location: 0.0),
                            .init(color: Color(hex: 0x8CB4EF), location: 0.35),
                            .init(color: Color(hex: 0x6393E2), location: 0.70),
                            .init(color: Color(hex: 0x4A79CD), location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            // Glassy inner glow around the centre (where the cursor rests).
            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(hex: 0x3F7BEF).opacity(0.50), Color(hex: 0x3F7BEF).opacity(0.0)],
                        center: .center,
                        startRadius: 2,
                        endRadius: Theme.orbSize * 0.42
                    )
                )
                .frame(width: Theme.orbSize * 0.85, height: Theme.orbSize * 0.85)
                .blendMode(.plusLighter)

            // White rim, as in the icon and the HUD capture.
            SkydiveCloudShape()
                .stroke(Color.white.opacity(0.88), lineWidth: 1.0)
        }
        .frame(width: Theme.orbSize, height: Theme.orbSize)
    }
}
