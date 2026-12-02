import AppKit
import SwiftUI

// MARK: - Tipos

/// Cor guardada em RGB (0–1).
struct RGB: Codable, Equatable, Hashable {
    var r: Double
    var g: Double
    var b: Double

    init(_ r: Double, _ g: Double, _ b: Double) {
        self.r = r
        self.g = g
        self.b = b
    }

    init(_ color: Color) {
        let ns = NSColor(color).usingColorSpace(.sRGB) ?? NSColor.gray
        r = Double(ns.redComponent)
        g = Double(ns.greenComponent)
        b = Double(ns.blueComponent)
    }

    init(hue: Double, saturation: Double, brightness: Double) {
        let ns = NSColor(hue: hue, saturation: saturation, brightness: brightness, alpha: 1)
            .usingColorSpace(.sRGB) ?? NSColor.gray
        r = Double(ns.redComponent)
        g = Double(ns.greenComponent)
        b = Double(ns.blueComponent)
    }

    var color: Color { Color(red: r, green: g, blue: b) }
    var nsColor: NSColor { NSColor(srgbRed: r, green: g, blue: b, alpha: 1) }
    var luminance: Double { 0.2126 * r + 0.7152 * g + 0.0722 * b }

    func mix(_ other: RGB, _ t: Double) -> RGB {
        RGB(r + (other.r - r) * t, g + (other.g - g) * t, b + (other.b - b) * t)
    }

    static let white = RGB(1, 1, 1)
    static let black = RGB(0, 0, 0)
}

enum BackgroundStyle: String, Codable, CaseIterable, Identifiable {
    case blobs, gradient, mesh, aurora, solid
    var id: String { rawValue }

    var label: String {
        switch self {
        case .blobs: return "Manchas"
        case .gradient: return "Gradiente"
        case .mesh: return "Malha de cores"
        case .aurora: return "Aurora animada"
        case .solid: return "Sólido"
        }
    }

    var icon: String {
        switch self {
        case .blobs: return "circle.hexagongrid"
        case .gradient: return "square.bottomhalf.filled"
        case .mesh: return "square.grid.3x3.fill"
        case .aurora: return "sparkles"
        case .solid: return "square.fill"
        }
    }
}

enum TextureStyle: String, Codable, CaseIterable, Identifiable {
    case none, grain, dots, grid, lines, linen
    var id: String { rawValue }

    var label: String {
        switch self {
        case .none: return "Nenhuma"
        case .grain: return "Granulado"
        case .dots: return "Pontos"
        case .grid: return "Grade"
        case .lines: return "Linhas"
        case .linen: return "Linho"
        }
    }
}

enum GlassStyle: String, Codable, CaseIterable, Identifiable {
    case regular, clear
    var id: String { rawValue }

    var label: String {
        switch self {
        case .regular: return "Fosco"
        case .clear: return "Transparente"
        }
    }
}

enum FontStyle: String, Codable, CaseIterable, Identifiable {
    case standard, rounded, serif, mono
    var id: String { rawValue }

    var label: String {
        switch self {
        case .standard: return "Padrão"
        case .rounded: return "Arredondada"
        case .serif: return "Serifada"
        case .mono: return "Mono"
        }
    }

    var design: Font.Design {
        switch self {
        case .standard: return .default
        case .rounded: return .rounded
        case .serif: return .serif
        case .mono: return .monospaced
        }
    }
}

/// Todas as escolhas visuais.
struct ThemeSettings: Codable, Equatable {
    var name: String?
    var accent: RGB
    var base: RGB
    var background: BackgroundStyle
    var texture: TextureStyle
    var textureIntensity: Double
    var glass: GlassStyle
    var glassTint: Double
    var cornerScale: Double
    var font: FontStyle

    static let standard = ThemeSettings(
        name: "Impera Âmbar",
        accent: RGB(0.851, 0.604, 0.169), base: RGB(0.047, 0.043, 0.04),
        background: .blobs, texture: .none, textureIntensity: 0.4,
        glass: .regular, glassTint: 0, cornerScale: 1, font: .standard)
}

struct ThemePreset: Identifiable {
    let settings: ThemeSettings
    var id: String { settings.name ?? "" }
    var name: String { settings.name ?? "" }

    static func make(_ name: String, accent: RGB, base: RGB, _ bg: BackgroundStyle, _ texture: TextureStyle,
                     intensity: Double = 0.4, glass: GlassStyle = .regular, tint: Double = 0,
                     corners: Double = 1, font: FontStyle = .standard) -> ThemePreset {
        ThemePreset(settings: ThemeSettings(name: name, accent: accent, base: base, background: bg,
                                            texture: texture, textureIntensity: intensity, glass: glass,
                                            glassTint: tint, cornerScale: corners, font: font))
    }

    static let all: [ThemePreset] = [
        ThemePreset(settings: .standard),
        make("Meia-noite", accent: RGB(0.45, 0.62, 1.0), base: RGB(0.03, 0.04, 0.08), .aurora, .grain, intensity: 0.3, tint: 0.06),
        make("Floresta", accent: RGB(0.42, 0.78, 0.5), base: RGB(0.03, 0.06, 0.04), .blobs, .linen, intensity: 0.35, corners: 1.2, font: .rounded),
        make("Rosé", accent: RGB(0.93, 0.55, 0.62), base: RGB(0.07, 0.04, 0.05), .gradient, .grain, intensity: 0.35, tint: 0.08),
        make("Oceano", accent: RGB(0.3, 0.82, 0.85), base: RGB(0.02, 0.06, 0.08), .mesh, .dots, intensity: 0.4, glass: .clear),
        make("Grafite", accent: RGB(0.86, 0.86, 0.9), base: RGB(0.08, 0.08, 0.09), .solid, .grid, intensity: 0.35, corners: 0.7),
        make("Vinho", accent: RGB(0.88, 0.38, 0.42), base: RGB(0.08, 0.02, 0.03), .blobs, .lines, intensity: 0.3, tint: 0.05),
        make("Lavanda", accent: RGB(0.72, 0.62, 1.0), base: RGB(0.05, 0.04, 0.08), .aurora, .none, glass: .clear, tint: 0.08, corners: 1.3, font: .rounded),
        make("Ouro clássico", accent: RGB(0.83, 0.66, 0.33), base: RGB(0.04, 0.04, 0.035), .gradient, .linen, intensity: 0.45, corners: 0.85, font: .serif),
    ]
}

// MARK: - Aparência atual

/// Guarda e aplica a aparência do aplicativo.
final class Appearance: ObservableObject {
    static let shared = Appearance()

    private static let key = "appearance.settings"
    private static let rotateKey = "appearance.autoRotate"
    private static let rotateDayKey = "appearance.lastRotateDay"

    @Published var settings: ThemeSettings {
        didSet {
            guard settings != oldValue else { return }
            save()
            scheduleRefresh()
        }
    }

    /// Aumenta quando a aparência muda: redesenha a janela principal.
    @Published private(set) var revision = 0

    @Published var autoRotate: Bool {
        didSet {
            UserDefaults.standard.set(autoRotate, forKey: Self.rotateKey)
            if autoRotate { rotateIfNeeded() }
        }
    }

    private var refreshWork: DispatchWorkItem?
    private var rotateTimer: Timer?

    private init() {
        if let data = UserDefaults.standard.data(forKey: Self.key),
           let s = try? JSONDecoder().decode(ThemeSettings.self, from: data) {
            settings = s
        } else {
            settings = .standard
        }
        autoRotate = UserDefaults.standard.bool(forKey: Self.rotateKey)
        rotateIfNeeded()
        let t = Timer(timeInterval: 1800, repeats: true) { [weak self] _ in self?.rotateIfNeeded() }
        RunLoop.main.add(t, forMode: .common)
        rotateTimer = t
    }

    // MARK: Cores derivadas

    var accent: Color { settings.accent.color }
    var accentSoft: Color { settings.accent.mix(.white, 0.45).color }
    var base: Color { settings.base.color }
    var onAccent: Color { settings.accent.luminance > 0.55 ? Color.black : Color.white }
    var fontDesign: Font.Design { settings.font.design }

    // MARK: Ações

    func apply(_ preset: ThemePreset) {
        settings = preset.settings
    }

    func resetToDefault() {
        settings = .standard
    }

    /// Altera uma escolha e marca o tema como personalizado.
    func update(_ change: (inout ThemeSettings) -> Void) {
        var s = settings
        change(&s)
        s.name = nil
        settings = s
    }

    /// Monta um tema aleatório harmonioso.
    func surprise() {
        let hue = Double.random(in: 0...1)
        let accent = RGB(hue: hue, saturation: .random(in: 0.45...0.75), brightness: .random(in: 0.82...0.96))
        let baseHue = (hue + .random(in: -0.08...0.08)).truncatingRemainder(dividingBy: 1)
        let base = RGB(hue: baseHue < 0 ? baseHue + 1 : baseHue, saturation: .random(in: 0.3...0.6),
                       brightness: .random(in: 0.04...0.08))
        let fonts: [FontStyle] = [.standard, .standard, .rounded, .serif]
        settings = ThemeSettings(
            name: "Surpresa",
            accent: accent, base: base,
            background: BackgroundStyle.allCases.filter { $0 != .solid }.randomElement() ?? .blobs,
            texture: TextureStyle.allCases.randomElement() ?? .none,
            textureIntensity: .random(in: 0.2...0.5),
            glass: GlassStyle.allCases.randomElement() ?? .regular,
            glassTint: .random(in: 0...0.1),
            cornerScale: .random(in: 0.75...1.3),
            font: fonts.randomElement() ?? .standard)
    }

    /// Troca de tema uma vez por dia, se a opção estiver ligada.
    func rotateIfNeeded() {
        guard autoRotate else { return }
        let today = Calendar.current.startOfDay(for: Date()).timeIntervalSince1970
        let last = UserDefaults.standard.double(forKey: Self.rotateDayKey)
        guard last != today else { return }
        UserDefaults.standard.set(today, forKey: Self.rotateDayKey)
        let options = ThemePreset.all.filter { $0.name != settings.name }
        if let next = options.randomElement() { settings = next.settings }
    }

    // MARK: Disco

    private func save() {
        if let data = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }

    private func scheduleRefresh() {
        refreshWork?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.revision += 1 }
        refreshWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: work)
    }
}

// MARK: - Texturas

private struct SeededRandom {
    var state: UInt64
    mutating func next() -> Double {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Double(state >> 11) / Double(1 << 53)
    }
}

struct TextureOverlay: View {
    let style: TextureStyle
    let intensity: Double

    var body: some View {
        Canvas { ctx, size in
            let a = 0.025 + intensity * 0.11
            switch style {
            case .none:
                break
            case .grain:
                var rng = SeededRandom(state: 42)
                let count = Int(size.width * size.height / 70)
                for _ in 0..<count {
                    let x = rng.next() * size.width
                    let y = rng.next() * size.height
                    let light = rng.next() > 0.5
                    ctx.fill(Path(CGRect(x: x, y: y, width: 1.2, height: 1.2)),
                             with: .color((light ? Color.white : Color.black).opacity(a * 1.8)))
                }
            case .dots:
                var path = Path()
                for x in stride(from: 9.0, to: size.width, by: 18) {
                    for y in stride(from: 9.0, to: size.height, by: 18) {
                        path.addEllipse(in: CGRect(x: x - 1, y: y - 1, width: 2, height: 2))
                    }
                }
                ctx.fill(path, with: .color(.white.opacity(a * 1.2)))
            case .grid:
                var path = Path()
                for x in stride(from: 0.0, to: size.width, by: 32) {
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: size.height))
                }
                for y in stride(from: 0.0, to: size.height, by: 32) {
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: size.width, y: y))
                }
                ctx.stroke(path, with: .color(.white.opacity(a * 0.9)), lineWidth: 0.5)
            case .lines:
                var path = Path()
                for x in stride(from: 0.0, to: size.width + size.height, by: 12) {
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x - size.height, y: size.height))
                }
                ctx.stroke(path, with: .color(.white.opacity(a * 0.7)), lineWidth: 0.6)
            case .linen:
                var rng = SeededRandom(state: 7)
                for y in stride(from: 0.0, to: size.height, by: 3) {
                    let alpha = a * (0.3 + rng.next() * 0.9)
                    ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 0.6)), with: .color(.white.opacity(alpha * 0.6)))
                }
                for x in stride(from: 0.0, to: size.width, by: 3) {
                    let alpha = a * (0.3 + rng.next() * 0.9)
                    ctx.fill(Path(CGRect(x: x, y: 0, width: 0.6, height: size.height)), with: .color(.black.opacity(alpha * 0.8)))
                }
            }
        }
        .allowsHitTesting(false)
    }
}
