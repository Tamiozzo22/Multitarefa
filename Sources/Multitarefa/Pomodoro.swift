import Foundation
import SwiftUI

// MARK: - Modelo

enum PomodoroPhase: String, Codable, CaseIterable, Identifiable {
    case focus, shortBreak, longBreak
    var id: String { rawValue }

    var label: String {
        switch self {
        case .focus: return "Foco"
        case .shortBreak: return "Pausa curta"
        case .longBreak: return "Pausa longa"
        }
    }

    var icon: String {
        switch self {
        case .focus: return "brain.head.profile"
        case .shortBreak: return "cup.and.saucer"
        case .longBreak: return "figure.walk"
        }
    }
}

struct PomodoroSettings: Codable, Equatable {
    var focusMinutes = 25
    var shortBreakMinutes = 5
    var longBreakMinutes = 15
    var cyclesBeforeLongBreak = 4
    var autoStart = false
    var sound = true

    init() {}

    private enum CodingKeys: String, CodingKey {
        case focusMinutes, shortBreakMinutes, longBreakMinutes, cyclesBeforeLongBreak, autoStart, sound
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        focusMinutes = try c.decodeIfPresent(Int.self, forKey: .focusMinutes) ?? 25
        shortBreakMinutes = try c.decodeIfPresent(Int.self, forKey: .shortBreakMinutes) ?? 5
        longBreakMinutes = try c.decodeIfPresent(Int.self, forKey: .longBreakMinutes) ?? 15
        cyclesBeforeLongBreak = try c.decodeIfPresent(Int.self, forKey: .cyclesBeforeLongBreak) ?? 4
        autoStart = try c.decodeIfPresent(Bool.self, forKey: .autoStart) ?? false
        sound = try c.decodeIfPresent(Bool.self, forKey: .sound) ?? true
    }

    func seconds(for phase: PomodoroPhase) -> Int {
        switch phase {
        case .focus: return focusMinutes * 60
        case .shortBreak: return shortBreakMinutes * 60
        case .longBreak: return longBreakMinutes * 60
        }
    }
}

/// Resultado de um dia: pomodoros de foco concluídos e segundos de foco.
struct PomodoroDay: Codable, Equatable {
    var completed: Int = 0
    var focusSeconds: Int = 0
}

// MARK: - Lógica

/// Pomodoro independente das tarefas.
final class PomodoroStore: ObservableObject {
    private static let settingsKey = "pomodoro.settings"
    private static let statsKey = "pomodoro.stats"

    @Published var settings: PomodoroSettings {
        didSet {
            guard settings != oldValue else { return }
            saveSettings()
            if !isRunning { remaining = settings.seconds(for: phase) }
        }
    }
    @Published private(set) var phase: PomodoroPhase = .focus
    @Published private(set) var remaining: Int
    @Published private(set) var isRunning = false
    /// Pomodoros de foco concluídos no ciclo atual (até a pausa longa).
    @Published private(set) var cycleCount = 0
    @Published private(set) var stats: [String: PomodoroDay] = [:]
    @Published var intention = ""

    private var endDate: Date?
    private var lastTick = Date()
    private var timer: Timer?

    init() {
        let s: PomodoroSettings
        if let data = UserDefaults.standard.data(forKey: Self.settingsKey),
           let decoded = try? JSONDecoder().decode(PomodoroSettings.self, from: data) {
            s = decoded
        } else {
            s = PomodoroSettings()
        }
        settings = s
        remaining = s.seconds(for: .focus)
        if let data = UserDefaults.standard.data(forKey: Self.statsKey),
           let decoded = try? JSONDecoder().decode([String: PomodoroDay].self, from: data) {
            stats = decoded
        }
        let t = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    // MARK: Leitura

    var duration: Int { settings.seconds(for: phase) }

    var progress: Double {
        guard duration > 0 else { return 0 }
        return Double(remaining) / Double(duration)
    }

    var menuBarText: String { Format.clock(remaining) }

    static func dayKey(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04ld-%02ld-%02ld", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    var today: PomodoroDay { stats[Self.dayKey(Date())] ?? PomodoroDay() }

    /// Últimos 7 dias, do mais antigo ao mais recente.
    var lastSevenDays: [(date: Date, day: PomodoroDay)] {
        let cal = Calendar.current
        let start = cal.startOfDay(for: Date())
        return (0..<7).reversed().compactMap { offset in
            guard let d = cal.date(byAdding: .day, value: -offset, to: start) else { return nil }
            return (date: d, day: stats[Self.dayKey(d)] ?? PomodoroDay())
        }
    }

    var totalCompleted: Int { stats.values.reduce(0) { $0 + $1.completed } }

    // MARK: Controle

    func start() {
        guard remaining > 0 else { return }
        endDate = Date().addingTimeInterval(Double(remaining))
        lastTick = Date()
        isRunning = true
    }

    func pause() {
        isRunning = false
        endDate = nil
        saveStats()
    }

    func toggle() {
        isRunning ? pause() : start()
    }

    /// Volta a fase atual ao início.
    func restartPhase() {
        pause()
        remaining = duration
    }

    /// Escolhe uma fase manualmente.
    func select(_ p: PomodoroPhase) {
        pause()
        phase = p
        remaining = duration
    }

    /// Encerra a fase atual sem contabilizá-la e passa para a próxima.
    func skip() {
        let wasRunning = isRunning
        pause()
        advance(countFocus: false)
        if wasRunning || settings.autoStart { start() }
    }

    /// Zera a contagem de ciclos (até a pausa longa).
    func resetCycle() {
        pause()
        cycleCount = 0
        phase = .focus
        remaining = duration
    }

    func clearStats() {
        stats = [:]
        saveStats()
    }

    private func tick() {
        guard isRunning, let end = endDate else { return }
        let now = Date()
        let newRemaining = max(0, Int(end.timeIntervalSince(now).rounded(.up)))
        if phase == .focus {
            let elapsed = Int(now.timeIntervalSince(lastTick))
            if elapsed >= 1 {
                addFocus(seconds: min(elapsed, max(0, remaining - newRemaining + 1)))
                lastTick = lastTick.addingTimeInterval(Double(elapsed))
            }
        } else {
            lastTick = now
        }
        if newRemaining != remaining { remaining = newRemaining }
        if newRemaining <= 0 { finishPhase() }
    }

    private func finishPhase() {
        let finished = phase
        pause()
        advance(countFocus: true)
        if settings.sound { Sound.phaseEnd() }
        switch finished {
        case .focus:
            Notifier.send(title: "Pomodoro concluído",
                          body: phase == .longBreak ? "Hora da pausa longa." : "Hora de uma pausa curta.")
        case .shortBreak, .longBreak:
            Notifier.send(title: "Pausa encerrada", body: "Hora de voltar ao foco.")
        }
        if settings.autoStart { start() }
    }

    private func advance(countFocus: Bool) {
        switch phase {
        case .focus:
            if countFocus {
                cycleCount += 1
                var d = today
                d.completed += 1
                stats[Self.dayKey(Date())] = d
                saveStats()
            }
            if cycleCount >= settings.cyclesBeforeLongBreak {
                phase = .longBreak
            } else {
                phase = .shortBreak
            }
        case .shortBreak:
            phase = .focus
        case .longBreak:
            cycleCount = 0
            phase = .focus
        }
        remaining = duration
    }

    private func addFocus(seconds: Int) {
        guard seconds > 0 else { return }
        var d = today
        d.focusSeconds += seconds
        stats[Self.dayKey(Date())] = d
        if d.focusSeconds % 30 == 0 { saveStats() }
    }

    // MARK: Disco

    private func saveSettings() {
        if let data = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(data, forKey: Self.settingsKey)
        }
    }

    func saveStats() {
        if let data = try? JSONEncoder().encode(stats) {
            UserDefaults.standard.set(data, forKey: Self.statsKey)
        }
    }
}

// MARK: - Tela

struct PomodoroView: View {
    @EnvironmentObject var pomodoro: PomodoroStore

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            ScrollView {
                PomodoroTimerCard()
                    .padding(.bottom, 4)
            }
            .scrollIndicators(.visible)

            ScrollView {
                VStack(spacing: 16) {
                    PomodoroStatsCard()
                    PomodoroSettingsCard()
                }
                .padding(.bottom, 4)
            }
            .scrollIndicators(.visible)
            .frame(width: 320)
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 22)
    }
}

private func phaseColor(_ p: PomodoroPhase) -> Color {
    switch p {
    case .focus: return Theme.yellow
    case .shortBreak: return Color(red: 0.42, green: 0.8, blue: 0.6)
    case .longBreak: return Color(red: 0.45, green: 0.68, blue: 1.0)
    }
}

struct PomodoroTimerCard: View {
    @EnvironmentObject var pomodoro: PomodoroStore

    var body: some View {
        let color = phaseColor(pomodoro.phase)
        VStack(spacing: 22) {
            HStack(spacing: 2) {
                ForEach(PomodoroPhase.allCases) { p in
                    Button {
                        withAnimation(.spring(response: 0.35)) { pomodoro.select(p) }
                    } label: {
                        Label(p.label, systemImage: p.icon)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(pomodoro.phase == p ? Theme.onAccent : Color.white.opacity(0.8))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background {
                                if pomodoro.phase == p {
                                    Capsule().fill(phaseColor(p))
                                }
                            }
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .glassCard(cornerRadius: 20)

            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.07), lineWidth: 16)
                Circle()
                    .trim(from: 0, to: max(0.0001, pomodoro.progress))
                    .stroke(color, style: StrokeStyle(lineWidth: 16, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: color.opacity(0.3), radius: 6)
                    .animation(.linear(duration: 0.5), value: pomodoro.progress)
                VStack(spacing: 6) {
                    Text(pomodoro.phase.label.uppercased())
                        .font(.system(size: 12, weight: .bold))
                        .tracking(2)
                        .foregroundStyle(color)
                    Text(Format.clock(pomodoro.remaining))
                        .font(.system(size: 64, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Color.white)
                    Text(pomodoro.isRunning ? "em andamento" : "pausado")
                        .font(.system(size: 11, weight: .medium))
                        .textCase(.uppercase)
                        .tracking(1)
                        .foregroundStyle(Theme.textMuted)
                }
            }
            .frame(width: 280, height: 280)
            .padding(.vertical, 4)

            HStack(spacing: 8) {
                ForEach(0..<pomodoro.settings.cyclesBeforeLongBreak, id: \.self) { i in
                    Circle()
                        .fill(i < pomodoro.cycleCount ? Theme.yellow : Color.white.opacity(0.12))
                        .frame(width: 10, height: 10)
                }
                Text("Ciclo \(min(pomodoro.cycleCount + 1, pomodoro.settings.cyclesBeforeLongBreak)) de \(pomodoro.settings.cyclesBeforeLongBreak)")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.leading, 4)
            }

            TextField("No que você vai focar agora? (opcional)", text: $pomodoro.intention)
                .textFieldStyle(.plain)
                .multilineTextAlignment(.center)
                .font(.system(size: 14))
                .foregroundStyle(Color.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .frame(maxWidth: 420)
                .glassCard(cornerRadius: 14)

            GlassGroup(spacing: 8) {
                HStack(spacing: 10) {
                    Button {
                        pomodoro.restartPhase()
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 15, weight: .semibold))
                            .frame(width: 22, height: 22)
                    }
                    .glassButton()
                    .help("Reiniciar a fase")

                    Button {
                        pomodoro.toggle()
                    } label: {
                        Label(pomodoro.isRunning ? "Pausar" : "Iniciar",
                              systemImage: pomodoro.isRunning ? "pause.fill" : "play.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .padding(.horizontal, 18)
                            .padding(.vertical, 3)
                    }
                    .glassButton(prominent: true)
                    .keyboardShortcut(.space, modifiers: [.command, .shift])

                    Button {
                        pomodoro.skip()
                    } label: {
                        Image(systemName: "forward.end.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .frame(width: 22, height: 22)
                    }
                    .glassButton()
                    .help("Pular para a próxima fase")
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .padding(.horizontal, 20)
        .glassCard(cornerRadius: 28)
    }
}

struct PomodoroStatsCard: View {
    @EnvironmentObject var pomodoro: PomodoroStore
    @State private var confirmClear = false

    private let weekday: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "EEEEE"
        return f
    }()

    var body: some View {
        let days = pomodoro.lastSevenDays
        let maxCount = max(1, days.map { $0.day.completed }.max() ?? 1)
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                Image(systemName: "chart.bar")
                    .foregroundStyle(Theme.yellow)
                Text("Hoje")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.white)
            }
            HStack(spacing: 10) {
                StatTile(value: "\(pomodoro.today.completed)", label: "pomodoros")
                StatTile(value: Format.duration(pomodoro.today.focusSeconds), label: "de foco")
            }

            Text("ÚLTIMOS 7 DIAS")
                .font(.system(size: 10.5, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(Theme.textMuted)
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(days, id: \.date) { item in
                    VStack(spacing: 4) {
                        Text("\(item.day.completed)")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(item.day.completed > 0 ? Theme.textSecondary : Theme.textMuted)
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(Calendar.current.isDateInToday(item.date) ? Theme.yellow : Theme.yellow.opacity(0.45))
                            .frame(height: max(4, 70 * CGFloat(item.day.completed) / CGFloat(maxCount)))
                        Text(weekday.string(from: item.date).uppercased())
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(Theme.textMuted)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 110, alignment: .bottom)

            HStack {
                Text("Total: \(pomodoro.totalCompleted) pomodoros")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textMuted)
                Spacer()
                Button("Zerar estatísticas") { confirmClear = true }
                    .glassButton()
                    .controlSize(.small)
            }
        }
        .padding(18)
        .glassCard(cornerRadius: 20)
        .confirmationDialog("Zerar todas as estatísticas do Pomodoro?", isPresented: $confirmClear) {
            Button("Zerar", role: .destructive) { pomodoro.clearStats() }
            Button("Cancelar", role: .cancel) {}
        }
    }
}

struct PomodoroSettingsCard: View {
    @EnvironmentObject var pomodoro: PomodoroStore

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "slider.horizontal.3")
                    .foregroundStyle(Theme.yellow)
                Text("Configurações")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.white)
            }
            stepper("Foco", value: $pomodoro.settings.focusMinutes, range: 1...120, unit: "min")
            stepper("Pausa curta", value: $pomodoro.settings.shortBreakMinutes, range: 1...60, unit: "min")
            stepper("Pausa longa", value: $pomodoro.settings.longBreakMinutes, range: 1...90, unit: "min")
            stepper("Pausa longa a cada", value: $pomodoro.settings.cyclesBeforeLongBreak, range: 2...8, unit: "ciclos")

            Divider().overlay(Theme.hairline)

            Toggle("Iniciar a próxima fase automaticamente", isOn: $pomodoro.settings.autoStart)
                .toggleStyle(.switch)
                .controlSize(.small)
            Toggle("Tocar som ao fim de cada fase", isOn: $pomodoro.settings.sound)
                .toggleStyle(.switch)
                .controlSize(.small)

            HStack {
                Button("Zerar ciclo") { pomodoro.resetCycle() }
                    .glassButton()
                    .controlSize(.small)
                Spacer()
                Button("Restaurar padrão (25/5/15)") { pomodoro.settings = PomodoroSettings() }
                    .glassButton()
                    .controlSize(.small)
            }
            Text("O Pomodoro é independente das tarefas: os dois cronômetros podem funcionar ao mesmo tempo.")
                .font(.system(size: 11))
                .foregroundStyle(Theme.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: 13))
        .foregroundStyle(Theme.textSecondary)
        .padding(18)
        .glassCard(cornerRadius: 20)
    }

    private func stepper(_ title: String, value: Binding<Int>, range: ClosedRange<Int>, unit: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Stepper(value: value, in: range) {
                Text("\(value.wrappedValue) \(unit)")
                    .font(.system(size: 13, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Color.white)
            }
        }
    }
}
