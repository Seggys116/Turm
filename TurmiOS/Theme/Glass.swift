import SwiftUI

// liquid glass on ios 26, a thin material with a hairline before it
extension View {
    @ViewBuilder
    func chromeGlass<S: InsettableShape>(in shape: S, tint: Color? = nil, interactive: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            glassEffect(Self.glass(tint: tint, interactive: interactive), in: shape)
        } else {
            background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    if let tint { shape.fill(tint.opacity(0.35)) }
                }
            }
            .overlay(shape.strokeBorder(Chrome.chipStroke, lineWidth: 0.5))
        }
    }

    func chromeGlassCapsule(tint: Color? = nil, interactive: Bool = false) -> some View {
        chromeGlass(in: Capsule(), tint: tint, interactive: interactive)
    }

    @ViewBuilder
    func chromeGlassID<ID: Hashable & Sendable>(_ id: ID, in namespace: Namespace.ID) -> some View {
        if #available(iOS 26.0, *) {
            glassEffectID(id, in: namespace)
        } else {
            self
        }
    }

    @available(iOS 26.0, *)
    private static func glass(tint: Color?, interactive: Bool) -> Glass {
        var glass = Glass.regular
        if let tint { glass = glass.tint(tint) }
        if interactive { glass = glass.interactive() }
        return glass
    }
}

struct ChromeGlassGroup<Content: View>: View {
    var spacing: CGFloat = 8
    @ViewBuilder let content: Content

    var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
    }
}

struct GlassButtonStyle: ButtonStyle {
    enum Kind {
        case plain
        case prominent
        case destructive
    }

    var kind = Kind.plain
    var circle = false

    func makeBody(configuration: Configuration) -> some View {
        Label(configuration: configuration, kind: kind, circle: circle)
    }

    private struct Label: View {
        let configuration: Configuration
        let kind: Kind
        let circle: Bool
        @Environment(\.isEnabled) private var enabled

        private var tint: Color? {
            switch kind {
            case .plain: nil
            case .prominent: Chrome.accent
            case .destructive: Chrome.failure.opacity(0.55)
            }
        }

        private var foreground: Color {
            switch kind {
            case .plain: Chrome.text
            case .prominent: Chrome.onAccent
            case .destructive: .white
            }
        }

        var body: some View {
            configuration.label
                .font(Chrome.Typeface.label)
                .foregroundStyle(foreground)
                .padding(.horizontal, circle ? 0 : 14)
                .frame(minWidth: circle ? 38 : nil, minHeight: 38)
                .contentShape(Capsule())
                .chromeGlassCapsule(tint: tint, interactive: true)
                .scaleEffect(configuration.isPressed ? 0.94 : 1)
                .opacity(enabled ? 1 : 0.45)
                .animation(.spring(duration: 0.22, bounce: 0.3), value: configuration.isPressed)
                .chromeHover(cornerRadius: 19)
        }
    }
}
