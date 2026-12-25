import SwiftUI

/// Shared state for the launcher UI.
final class LauncherModel: ObservableObject {
    @Published var text: String = ""
    /// Incremented each time the panel is shown so the text field re-focuses.
    @Published var openCount: Int = 0
    /// True while push-to-talk is capturing / transcribing.
    @Published var isListening: Bool = false
}

/// Top-center "Control computer" field shown by the global hotkey.
struct LauncherView: View {
    @ObservedObject var model: LauncherModel
    let onSubmit: (String) -> Void
    var onMic: () -> Void = {}

    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 0) {
            field
                .padding(.top, Theme.launcherContentTopPadding)

            Text(model.isListening ? "Listening… release to send" : "Weekly limit · 8% left")
                .font(.system(size: Theme.launcherCaptionFontSize, weight: .regular))
                .foregroundStyle(model.isListening ? Theme.launcherListening : Theme.launcherCaption)
                .padding(.top, Theme.launcherCaptionTopSpacing)
                .fixedSize()

            Spacer(minLength: 0)
        }
        .frame(
            width: Theme.launcherPanelSize.width,
            height: Theme.launcherPanelSize.height,
            alignment: .top
        )
        .onAppear { focused = true }
        .onChange(of: model.openCount) { _, _ in
            focused = true
        }
    }

    private var field: some View {
        HStack(spacing: Theme.launcherFieldSpacing) {
            ZStack(alignment: .leading) {
                if model.text.isEmpty {
                    Text(model.isListening ? "Listening…" : "Control computer")
                        .font(.system(size: Theme.launcherFieldFontSize, weight: .regular))
                        .foregroundStyle(Theme.launcherPlaceholder)
                        .allowsHitTesting(false)
                }

                TextField("", text: $model.text)
                    .textFieldStyle(.plain)
                    .font(.system(size: Theme.launcherFieldFontSize, weight: .regular))
                    .foregroundStyle(Theme.launcherText)
                    .tint(Theme.launcherText)
                    .focused($focused)
                    .onSubmit { submit() }
                    .accessibilityLabel("Control computer")
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button(action: onMic) {
                Image(systemName: model.isListening ? "waveform" : "mic.fill")
                    .font(.system(size: Theme.launcherMicSize, weight: .medium))
                    .foregroundStyle(model.isListening ? Theme.launcherListening : Theme.launcherIcon)
                    .frame(width: Theme.launcherMicButtonSize, height: Theme.launcherMicButtonSize)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Voice input")
        }
        .padding(.horizontal, Theme.launcherFieldHorizontalPadding)
        .frame(width: Theme.launcherFieldWidth, height: Theme.launcherFieldHeight)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: Theme.launcherFieldCornerRadius, style: .continuous)
                    .fill(.ultraThinMaterial)
                RoundedRectangle(cornerRadius: Theme.launcherFieldCornerRadius, style: .continuous)
                    .fill(Theme.launcherBackground)
            }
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

    private func submit() {
        let query = model.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        model.text = ""
        focused = false
        onSubmit(query)
    }
}
