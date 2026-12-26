import SwiftUI

/// A borderless icon that gains a filled background on hover and a stronger one while pressed.
struct IconButton: View {
    let icon: GameIcon.Name
    let help: LocalizedStringKey
    var tint: Color = .primary
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            GameIcon(name: icon)
        }
        .buttonStyle(IconButtonStyle(tint: tint))
        .help(help)
        .accessibilityLabel(Text(help))
    }
}

struct IconButtonStyle: ButtonStyle {
    var tint: Color = .primary

    func makeBody(configuration: Configuration) -> some View {
        HoverReader { isHovered in
            let isActive = isHovered || configuration.isPressed
            configuration.label
                .foregroundStyle(isActive ? AnyShapeStyle(tint) : AnyShapeStyle(.secondary))
                .frame(width: 24, height: 24)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(tint.opacity(configuration.isPressed ? 0.2 : isHovered ? 0.1 : 0))
                )
                .contentShape(Rectangle())
        }
    }
}

/// A labeled button with the same hover behavior. Pass a `tint` for the primary action.
struct FilledButtonStyle: ButtonStyle {
    var tint: Color?
    var height: CGFloat = 32

    func makeBody(configuration: Configuration) -> some View {
        HoverReader { isHovered in
            configuration.label
                .font(PassTheme.font(height > 28 ? 15 : 13.5))
                .foregroundStyle(tint == nil ? Color.primary : .white)
                .padding(.horizontal, 12)
                .frame(height: height)
                .background {
                    let shape = RoundedRectangle(cornerRadius: height * 0.24, style: .continuous)
                    shape.fill(tint ?? Color.primary.opacity(0.08))
                    shape.fill((tint == nil ? Color.primary : .black).opacity(configuration.isPressed ? 0.2 : isHovered ? 0.1 : 0))
                }
                .contentShape(Rectangle())
        }
    }
}

private struct HoverReader<Content: View>: View {
    @ViewBuilder let content: (Bool) -> Content

    @State private var isHovered = false

    var body: some View {
        content(isHovered)
            .onHover { isHovered = $0 }
            .animation(.easeOut(duration: 0.1), value: isHovered)
    }
}
