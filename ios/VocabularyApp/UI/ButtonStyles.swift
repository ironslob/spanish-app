import SwiftUI

/// Primary action: white text on a deep blue that keeps its contrast in light and dark appearance.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .background(
                RoundedRectangle(cornerRadius: 12).fill(Color(red: 0.0, green: 0.30, blue: 0.70))
            )
            .opacity(isEnabled ? (configuration.isPressed ? 0.85 : 1) : 0.4)
    }
}

/// Secondary action: primary-coloured text with an outline, so meaning never relies on colour alone.
struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(.primary)
            .padding(.horizontal, 12)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(Color.primary.opacity(0.6), lineWidth: 1.5)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.primary.opacity(configuration.isPressed ? 0.12 : 0))
                    )
            )
            .opacity(isEnabled ? 1 : 0.4)
    }
}
