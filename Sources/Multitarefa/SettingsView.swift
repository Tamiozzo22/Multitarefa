import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var store: TaskStore
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var updater = Updater.shared
    @ObservedObject private var appearance = Appearance.shared

    private let accentSwatches: [RGB] = [
        RGB(0.851, 0.604, 0.169), RGB(0.83, 0.66, 0.33), RGB(0.93, 0.45, 0.3), RGB(0.88, 0.38, 0.42),
        RGB(0.93, 0.55, 0.62), RGB(0.72, 0.62, 1.0), RGB(0.45, 0.62, 1.0), RGB(0.3, 0.82, 0.85),
        RGB(0.42, 0.78, 0.5), RGB(0.86, 0.86, 0.9),
    ]

    private let baseSwatches: [RGB] = [
        RGB(0.047, 0.043, 0.04), RGB(0.08, 0.08, 0.09), RGB(0.03, 0.04, 0.08), RGB(0.02, 0.06, 0.08),
        RGB(0.03, 0.06, 0.04), RGB(0.08, 0.02, 0.03), RGB(0.07, 0.04, 0.05), RGB(0.05, 0.04, 0.08),
    ]

    var body: some View {
        ZStack {
            AppBackground()
            VStack(spacing: 0) {
                HStack {
                    Text("Configurações")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(Color.white)
                    Spacer()
                    Button("Fechar") { dismiss() }
                        .glassButton()
                        .keyboardShortcut(.cancelAction)
                }
                .padding(24)

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        appearanceCard
                        updatesCard
                        HStack {
                            BrandLogo(height: 22)
                            Spacer()
                        }
                        .padding(.top, 4)
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(.visible)
            }
        }
        .frame(width: 640, height: 760)
        .fontDesign(appearance.fontDesign)
        .preferredColorScheme(.dark)
    }

    // MARK: Aparência

    private var appearanceCard: some View {
        let s = appearance.settings
        return VStack(alignment: .leading, spacing: 16) {
            cardTitle("paintpalette", "Aparência", subtitle: s.name.map { "Tema atual: \($0)" } ?? "Tema personalizado")

            label("TEMAS PRONTOS")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                ForEach(ThemePreset.all) { preset in
                    presetCard(preset, selected: s.name == preset.name)
                }
            }

            HStack(spacing: 10) {
                Button {
                    withAnimation { appearance.surprise() }
                } label: {
                    Label("Surpreenda-me", systemImage: "dice")
                        .font(.system(size: 13, weight: .semibold))
                }
                .glassButton(prominent: true)

                Toggle("Trocar de tema automaticamente todos os dias", isOn: $appearance.autoRotate)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textSecondary)
            }

            Divider().overlay(Theme.hairline)

            label("COR DE DESTAQUE")
            swatchRow(accentSwatches, selected: s.accent, size: 26) { c in appearance.update { $0.accent = c } } accessory: {
                    ColorPicker("", selection: Binding(
                        get: { appearance.settings.accent.color },
                        set: { c in appearance.update { $0.accent = RGB(c) } }), supportsOpacity: false)
                        .labelsHidden()
                        .help("Escolher qualquer cor")
                }

            label("COR DO FUNDO")
            swatchRow(baseSwatches, selected: s.base, size: 26, bordered: true) { c in appearance.update { $0.base = c } } accessory: {
                    ColorPicker("", selection: Binding(
                        get: { appearance.settings.base.color },
                        set: { c in appearance.update { $0.base = RGB(c) } }), supportsOpacity: false)
                        .labelsHidden()
                        .help("Escolher qualquer cor")
                }

            label("ESTILO DO FUNDO")
            chips(BackgroundStyle.allCases, selected: s.background, title: { $0.label }, icon: { $0.icon }) { v in
                appearance.update { $0.background = v }
            }

            label("TEXTURA")
            chips(TextureStyle.allCases, selected: s.texture, title: { $0.label }, icon: { _ in nil }) { v in
                appearance.update { $0.texture = v }
            }
            if s.texture != .none {
                slider("Intensidade da textura", value: s.textureIntensity, range: 0...1) { v in
                    appearance.update { $0.textureIntensity = v }
                }
            }

            label("VIDRO")
            chips(GlassStyle.allCases, selected: s.glass, title: { $0.label }, icon: { _ in nil }) { v in
                appearance.update { $0.glass = v }
            }
            slider("Cor no vidro", value: s.glassTint, range: 0...0.3) { v in
                appearance.update { $0.glassTint = v }
            }

            label("FORMATO")
            slider("Arredondamento dos cantos", value: s.cornerScale, range: 0.4...1.6) { v in
                appearance.update { $0.cornerScale = v }
            }

            label("FONTE")
            chips(FontStyle.allCases, selected: s.font, title: { $0.label }, icon: { _ in nil }) { v in
                appearance.update { $0.font = v }
            }

            HStack {
                Spacer()
                Button {
                    withAnimation { appearance.resetToDefault() }
                } label: {
                    Label("Restaurar aparência padrão", systemImage: "arrow.counterclockwise")
                        .font(.system(size: 12, weight: .semibold))
                }
                .glassButton()
            }
        }
        .padding(18)
        .glassCard(cornerRadius: 20)
    }

    private func presetCard(_ preset: ThemePreset, selected: Bool) -> some View {
        let p = preset.settings
        return Button {
            withAnimation { appearance.apply(preset) }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                ZStack(alignment: .bottomTrailing) {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(LinearGradient(colors: [p.base.mix(p.accent, 0.3).color, p.base.color],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(height: 54)
                    HStack(spacing: 4) {
                        Circle().fill(p.accent.color).frame(width: 14, height: 14)
                        Capsule().fill(p.accent.color.opacity(0.45)).frame(width: 26, height: 8)
                    }
                    .padding(8)
                }
                Text(preset.name)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.white)
            }
            .padding(8)
            .background(Color.white.opacity(selected ? 0.1 : 0.03), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(selected ? p.accent.color : Color.white.opacity(0.08), lineWidth: selected ? 2 : 1))
        }
        .buttonStyle(.plain)
    }

    private func swatchRow<A: View>(_ colors: [RGB], selected: RGB, size: CGFloat, bordered: Bool = false,
                                    action: @escaping (RGB) -> Void,
                                    @ViewBuilder accessory: () -> A) -> some View {
        HStack(spacing: 8) {
            ForEach(colors, id: \.self) { c in
                Button {
                    action(c)
                } label: {
                    Circle()
                        .fill(c.color)
                        .frame(width: size, height: size)
                        .overlay(Circle().strokeBorder(Color.white.opacity(bordered ? 0.3 : 0), lineWidth: 1))
                        .overlay(Circle().strokeBorder(Color.white, lineWidth: isClose(c, selected) ? 2.5 : 0).padding(-4))
                }
                .buttonStyle(.plain)
            }
            accessory()
        }
        .padding(.leading, 4)
    }

    private func isClose(_ a: RGB, _ b: RGB) -> Bool {
        abs(a.r - b.r) + abs(a.g - b.g) + abs(a.b - b.b) < 0.02
    }

    private func chips<T: Hashable>(_ items: [T], selected: T, title: @escaping (T) -> String,
                                    icon: @escaping (T) -> String?, action: @escaping (T) -> Void) -> some View {
        WrapHStack(spacing: 6) {
            ForEach(items, id: \.self) { item in
                Button {
                    withAnimation(.spring(response: 0.3)) { action(item) }
                } label: {
                    if let i = icon(item) {
                        Label(title(item), systemImage: i)
                            .font(.system(size: 12, weight: .semibold))
                    } else {
                        Text(title(item))
                            .font(.system(size: 12, weight: .semibold))
                    }
                }
                .glassButton(prominent: item == selected)
            }
        }
    }

    private func slider(_ title: String, value: Double, range: ClosedRange<Double>,
                        set: @escaping (Double) -> Void) -> some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.system(size: 12))
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 180, alignment: .leading)
            Slider(value: Binding(get: { value }, set: set), in: range)
                .tint(Theme.yellow)
        }
    }

    private func label(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10.5, weight: .bold))
            .tracking(1.5)
            .foregroundStyle(Theme.textMuted)
    }

    private func cardTitle(_ icon: String, _ title: String, subtitle: String? = nil) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.yellow)
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.white)
                if let subtitle = subtitle {
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.textMuted)
                }
            }
        }
    }

    // MARK: Atualizações

    private var updatesCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            cardTitle("arrow.triangle.2.circlepath", "Atualizações")

            Text("Versão instalada: \(updater.currentVersion)")
                .font(.system(size: 13))
                .foregroundStyle(Theme.textSecondary)

            status

            HStack(spacing: 8) {
                if updater.isReady {
                    Button {
                        updater.installAndRelaunch()
                    } label: {
                        Label("Reiniciar e atualizar", systemImage: "arrow.clockwise")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .glassButton(prominent: true)
                } else {
                    Button {
                        updater.check()
                    } label: {
                        Label("Buscar atualização", systemImage: "arrow.down.circle")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .glassButton(prominent: true)
                    .disabled(updater.isBusy)
                }
            }

            Text("A nova versão é baixada e instalada automaticamente. Caso não reinicie agora, ela será aplicada quando o aplicativo for fechado.")
                .font(.system(size: 11))
                .foregroundStyle(Theme.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 20)
    }

    @ViewBuilder
    private var status: some View {
        switch updater.state {
        case .idle:
            EmptyView()
        case .checking:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Verificando no GitHub…").statusStyle()
            }
        case .upToDate:
            Label("Você já está na versão mais recente.", systemImage: "checkmark.circle.fill")
                .statusStyle(color: Theme.yellow)
        case .downloading(let v):
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Baixando a versão \(v)…").statusStyle()
            }
        case .ready(let v):
            Label("A versão \(v) está pronta. Reinicie o aplicativo para utilizá-la.", systemImage: "sparkles")
                .statusStyle(color: Theme.yellow)
        case .installing:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Instalando e reiniciando…").statusStyle()
            }
        case .failed(let message):
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .statusStyle(color: Theme.danger)
        }
    }
}

private extension View {
    func statusStyle(color: Color = Theme.textSecondary) -> some View {
        self.font(.system(size: 13, weight: .medium))
            .foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
    }
}
