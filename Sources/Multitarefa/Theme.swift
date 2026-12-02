import AppKit
import SwiftUI

enum Theme {
    /// Cor de destaque escolhida na Aparência.
    static var yellow: Color { Appearance.shared.accent }
    static var yellowSoft: Color { Appearance.shared.accentSoft }
    static var background: Color { Appearance.shared.base }
    /// Cor do texto sobre a cor de destaque.
    static var onAccent: Color { Appearance.shared.onAccent }
    static var cornerScale: CGFloat { CGFloat(Appearance.shared.settings.cornerScale) }
    static let danger = Color(red: 0.93, green: 0.42, blue: 0.36)
    static let textSecondary = Color.white.opacity(0.62)
    static let textMuted = Color.white.opacity(0.4)
    static let hairline = Color.white.opacity(0.1)
}

/// Fundo escuro com brilhos amarelos suaves (dá profundidade para o vidro).
struct AppBackground: View {
    @ObservedObject private var appearance = Appearance.shared

    var body: some View {
        let s = appearance.settings
        ZStack {
            s.base.color
            switch s.background {
            case .blobs: BlobsBackground(settings: s, animated: false)
            case .aurora: BlobsBackground(settings: s, animated: true)
            case .gradient:
                LinearGradient(colors: [s.base.mix(s.accent, 0.2).color, s.base.color, s.base.mix(.black, 0.5).color],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            case .mesh: MeshBackground(settings: s)
            case .solid: EmptyView()
            }
            TextureOverlay(style: s.texture, intensity: s.textureIntensity)
        }
        .ignoresSafeArea()
    }
}

struct BlobsBackground: View {
    let settings: ThemeSettings
    let animated: Bool

    var body: some View {
        if animated {
            TimelineView(.animation(minimumInterval: 1.0 / 20)) { ctx in
                blobs(t: ctx.date.timeIntervalSinceReferenceDate)
            }
        } else {
            blobs(t: 0)
        }
    }

    private func blobs(t: Double) -> some View {
        let a = settings.accent
        let warm = a.mix(RGB(0.45, 0.3, 0.2), 0.5)
        let cool = a.mix(RGB(0.2, 0.26, 0.4), 0.65)
        let k = animated ? 1.0 : 0.0
        return ZStack {
            Circle()
                .fill(a.color.opacity(animated ? 0.22 : 0.16))
                .frame(width: 520, height: 520)
                .blur(radius: 140)
                .offset(x: -260 + k * 120 * sin(t / 7), y: -300 + k * 90 * cos(t / 9))
            Circle()
                .fill(warm.color.opacity(0.22))
                .frame(width: 460, height: 460)
                .blur(radius: 150)
                .offset(x: 280 + k * 110 * cos(t / 8), y: 320 + k * 100 * sin(t / 11))
            Circle()
                .fill(cool.color.opacity(animated ? 0.26 : 0.18))
                .frame(width: 380, height: 380)
                .blur(radius: 130)
                .offset(x: 260 + k * 140 * sin(t / 10), y: -220 + k * 120 * cos(t / 6))
        }
    }
}

struct MeshBackground: View {
    let settings: ThemeSettings

    var body: some View {
        let b = settings.base
        let a = settings.accent
        if #available(macOS 15.0, *) {
            MeshGradient(
                width: 3, height: 3,
                points: [[0, 0], [0.5, 0], [1, 0], [0, 0.5], [0.62, 0.42], [1, 0.5], [0, 1], [0.45, 1], [1, 1]],
                colors: [
                    b.mix(a, 0.28).color, b.color, b.mix(a, 0.12).color,
                    b.color, b.mix(a, 0.18).color, b.mix(.black, 0.4).color,
                    b.mix(a, 0.1).color, b.mix(.black, 0.3).color, b.mix(a, 0.24).color,
                ])
        } else {
            LinearGradient(colors: [b.mix(a, 0.2).color, b.color], startPoint: .top, endPoint: .bottom)
        }
    }
}

// MARK: - Vidro

extension View {
    /// Cartão de vidro. Usa o Liquid Glass nativo no macOS 26+.
    func glassCard(cornerRadius: CGFloat = 22, tint: Color? = nil, interactive: Bool = false) -> some View {
        modifier(GlassCardModifier(cornerRadius: cornerRadius, tint: tint, interactive: interactive))
    }

    /// Botão de vidro. `prominent` deixa amarelo (ação principal).
    func glassButton(prominent: Bool = false) -> some View {
        modifier(GlassButtonModifier(prominent: prominent))
    }
}

struct GlassCardModifier: ViewModifier {
    let cornerRadius: CGFloat
    let tint: Color?
    let interactive: Bool
    @ObservedObject private var appearance = Appearance.shared

    @ViewBuilder
    func body(content: Content) -> some View {
        let settings = appearance.settings
        let shape = RoundedRectangle(cornerRadius: cornerRadius * CGFloat(settings.cornerScale), style: .continuous)
        let effectiveTint: Color? = tint ?? (settings.glassTint > 0 ? settings.accent.color.opacity(settings.glassTint) : nil)
        if #available(macOS 26.0, *) {
            let kind: Glass = settings.glass == .clear ? Glass.clear : Glass.regular
            let base: Glass = effectiveTint.map { kind.tint($0) } ?? kind
            content.glassEffect(base.interactive(interactive), in: shape)
        } else {
            content
                .background(settings.glass == .clear ? AnyShapeStyle(Material.ultraThinMaterial) : AnyShapeStyle(Material.thinMaterial), in: shape)
                .background((effectiveTint ?? .clear).opacity(0.5), in: shape)
                .overlay(shape.strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
        }
    }
}

struct GlassButtonModifier: ViewModifier {
    let prominent: Bool
    @ObservedObject private var appearance = Appearance.shared

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            if prominent {
                content
                    .buttonStyle(.glassProminent)
                    .tint(Theme.yellow)
                    .foregroundStyle(Theme.onAccent)
            } else {
                content
                    .buttonStyle(.glass)
                    .foregroundStyle(Color.white)
            }
        } else {
            content.buttonStyle(FallbackGlassButtonStyle(prominent: prominent))
        }
    }
}

/// Agrupa elementos de vidro para que se fundam e se transformem juntos (macOS 26+).
struct GlassGroup<Content: View>: View {
    var spacing: CGFloat = 10
    @ViewBuilder var content: () -> Content

    var body: some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content()
            }
        } else {
            content()
        }
    }
}

/// Imitação do vidro para macOS anteriores ao 26.
struct FallbackGlassButtonStyle: ButtonStyle {
    let prominent: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .foregroundStyle(prominent ? Theme.onAccent : Color.white)
            .background {
                if prominent {
                    Capsule().fill(Theme.yellow)
                } else {
                    Capsule().fill(.ultraThinMaterial)
                }
            }
            .overlay(Capsule().strokeBorder(Color.white.opacity(prominent ? 0.3 : 0.15), lineWidth: 1))
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Campo de texto com cara de vidro.
struct GlassField: View {
    let placeholder: String
    @Binding var text: String
    var onSubmit: () -> Void = {}

    var body: some View {
        TextField(placeholder, text: $text)
            .textFieldStyle(.plain)
            .font(.system(size: 14))
            .foregroundStyle(Color.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .glassCard(cornerRadius: 14)
            .onSubmit(onSubmit)
    }
}

// MARK: - Logo

/// Logo da empresa (Resources/logo.png dentro do app). Sem o arquivo, mostra o nome.
struct BrandLogo: View {
    var height: CGFloat = 30

    private static let image: NSImage? = {
        guard let url = Bundle.main.url(forResource: "logo", withExtension: "png") else { return nil }
        return NSImage(contentsOf: url)
    }()

    var body: some View {
        if let img = Self.image {
            Image(nsImage: img)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(height: height)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                Text("IMPERA")
                    .font(.system(size: 16, weight: .heavy))
                    .tracking(3)
                    .foregroundStyle(Theme.yellow)
                Text("SERVICES")
                    .font(.system(size: 9, weight: .semibold))
                    .tracking(4)
                    .foregroundStyle(Theme.textSecondary)
            }
        }
    }
}

// MARK: - Anel do timer

struct TimerRing: View {
    let remaining: Int
    let duration: Int
    let isRunning: Bool

    private var progress: Double {
        guard duration > 0 else { return 0 }
        return Double(remaining) / Double(duration)
    }

    private var color: Color {
        if remaining <= 0 { return Theme.danger }
        if remaining <= TaskStore.warningSeconds { return Color(red: 0.86, green: 0.45, blue: 0.2) }
        return Theme.yellow
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.08), lineWidth: 12)
            Circle()
                .trim(from: 0, to: max(0.0001, progress))
                .stroke(color, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: color.opacity(0.25), radius: 4)
                .animation(.linear(duration: 0.5), value: progress)
            VStack(spacing: 2) {
                Text(Format.clock(remaining))
                    .font(.system(size: 38, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(remaining <= 0 ? Theme.danger : Color.white)
                Text(remaining <= 0 ? "tempo esgotado" : (isRunning ? "em andamento" : "pausado"))
                    .font(.system(size: 11, weight: .medium))
                    .textCase(.uppercase)
                    .tracking(1)
                    .foregroundStyle(Theme.textMuted)
            }
        }
        .frame(width: 168, height: 168)
    }
}

// MARK: - Tags

extension Theme {
    static let tagColors: [Color] = [
        Color(red: 0.851, green: 0.604, blue: 0.169), // âmbar
        Color(red: 0.36, green: 0.78, blue: 0.98),  // azul
        Color(red: 0.42, green: 0.86, blue: 0.55),  // verde
        Color(red: 1.0, green: 0.55, blue: 0.35),   // laranja
        Color(red: 0.98, green: 0.45, blue: 0.62),  // rosa
        Color(red: 0.72, green: 0.58, blue: 1.0),   // roxo
        Color(red: 0.35, green: 0.85, blue: 0.82),  // turquesa
        Color(red: 0.78, green: 0.78, blue: 0.8),   // cinza
    ]

    static let tagColorNames = ["Âmbar", "Azul", "Verde", "Laranja", "Rosa", "Roxo", "Turquesa", "Cinza"]

    static func tagColor(_ index: Int) -> Color {
        tagColors[((index % tagColors.count) + tagColors.count) % tagColors.count]
    }
}

/// Etiqueta colorida de uma tag.
struct TagChip: View {
    let tag: TagDef
    var selected = true
    var small = false

    var body: some View {
        let color = Theme.tagColor(tag.color)
        HStack(spacing: 5) {
            Circle()
                .fill(color)
                .frame(width: small ? 6 : 7, height: small ? 6 : 7)
            Text(tag.name)
                .font(.system(size: small ? 10.5 : 12, weight: .semibold))
                .lineLimit(1)
        }
        .foregroundStyle(selected ? color : Theme.textSecondary)
        .padding(.horizontal, small ? 7 : 10)
        .padding(.vertical, small ? 3 : 5)
        .background(color.opacity(selected ? 0.16 : 0.04), in: Capsule())
        .overlay(Capsule().strokeBorder(color.opacity(selected ? 0.45 : 0.15), lineWidth: 1))
    }
}
