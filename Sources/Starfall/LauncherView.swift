import SwiftUI

/// Top-center "Control computer" field shown by the global hotkey.
struct LauncherView: View {
    @State private var query: String = ""
    var onMic: () -> Void = {}

    var body: some View {
        VStack(spacing: 0) {
            field
                .padding(.top, Theme.launcherContentTopPadding)

            Text("Weekly limit · 8% left")
                .font(.system(size: Theme.launcherCaptionFontSize, weight: .regular))
                .foregroundStyle(Theme.launcherCaption)
                .padding(.top, Theme.launcherCaptionTopSpacing)
                .fixedSize()

            Spacer(minLength: 0)
        }
        .frame(
            width: Theme.launcherPanelSize.width,
            height: Theme.launcherPanelSize.height,
            alignment: .top
        )
    }

    private var field: some View {
        HStack(spacing: Theme.launcherFieldSpacing) {
            ZStack(alignment: .leading) {
                if query.isEmpty {
                    Text("Control computer")
                        .font(.system(size: Theme.launcherFieldFontSize, weight: .regular))
                        .foregroundStyle(Theme.launcherPlaceholder)
                        .allowsHitTesting(false)
                }

                TextField("", text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: Theme.launcherFieldFontSize, weight: .regular))
                    .foregroundStyle(Theme.launcherText)
                    .tint(Theme.launcherText)
                    .accessibilityLabel("Control computer")
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button(action: onMic) {
                Image(systemName: "mic.fill")
                    .font(.system(size: Theme.launcherMicSize, weight: .medium))
                    .foregroundStyle(Theme.launcherIcon)
                    .frame(width: Theme.launcherMicButtonSize, height: Theme.launcherMicButtonSize)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Voice input")
        }
        .padding(.horizontal, Theme.launcherFieldHorizontalPadding)
        .frame(width: Theme.launcherFieldWidth, height: Theme.launcherFieldHeight)
        .background(
            RoundedRectangle(cornerRadius: Theme.launcherFieldCornerRadius, style: .continuous)
                .fill(Theme.launcherBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.launcherFieldCornerRadius, style: .continuous)
                .strokeBorder(Theme.launcherRim, lineWidth: Theme.launcherRimWidth)
        )
        .shadow(
            color: Theme.launcherShadow,
            radius: Theme.launcherShadowRadius,
            x: Theme.launcherShadowX,
            y: Theme.launcherShadowY
        )
    }
}
