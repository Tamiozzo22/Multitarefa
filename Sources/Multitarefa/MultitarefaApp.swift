import AppKit
import SwiftUI
import UserNotifications

final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        if Notifier.available {
            UNUserNotificationCenter.current().delegate = self
            Notifier.requestPermission()
        }
    }

    /// Fechar a janela não fecha o app: o timer continua na barra de menus.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    /// Se tem atualização baixada, instala quando o app fecha.
    func applicationWillTerminate(_ notification: Notification) {
        Updater.shared.installOnQuitIfReady()
    }

    /// Mostra a notificação mesmo com o app em primeiro plano.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list])
    }
}

@main
struct MultitarefaApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store = TaskStore()
    @StateObject private var notes = NotesStore()
    @StateObject private var pomodoro = PomodoroStore()

    var body: some Scene {
        Window("Multitarefa", id: "main") {
            ContentView()
                .environmentObject(store)
                .environmentObject(notes)
                .environmentObject(pomodoro)
                .frame(minWidth: 900, minHeight: 680)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1040, height: 880)
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button("Configurações…") { store.showSettings = true }
                    .keyboardShortcut(",", modifiers: .command)
            }
            CommandGroup(replacing: .newItem) {
                Button("Nova nota") {
                    store.page = .notes
                    notes.create()
                }
                .keyboardShortcut("n", modifiers: .command)
                Button("Nova ficha de cliente") {
                    store.page = .notes
                    notes.create(template: .client)
                }
                .keyboardShortcut("n", modifiers: [.command, .option])
            }
            CommandMenu("Ir") {
                Button("Tarefas") { store.page = .tasks }
                    .keyboardShortcut("1", modifiers: .command)
                Button("Notas") { store.page = .notes }
                    .keyboardShortcut("2", modifiers: .command)
                Button("Tags") { store.page = .tags }
                    .keyboardShortcut("3", modifiers: .command)
                Button("Pomodoro") { store.page = .pomodoro }
                    .keyboardShortcut("4", modifiers: .command)
            }
            CommandMenu("Tarefas") {
                Button("Iniciar ou pausar") { store.toggleRunning() }
                    .keyboardShortcut(.return, modifiers: .command)
                Button("Próxima tarefa") { store.requestNext() }
                    .keyboardShortcut(.rightArrow, modifiers: .command)
                Button("Silenciar alarme") { store.stopAlarm() }
                    .keyboardShortcut(".", modifiers: .command)
                Button("Concluir tarefa atual") { store.completeCurrent() }
                    .keyboardShortcut("d", modifiers: .command)
                Button("Editar tarefa atual") {
                    if let c = store.current { store.edit(c.id) }
                }
                .keyboardShortcut("e", modifiers: .command)
            }
        }

        MenuBarExtra {
            MenuBarContent()
                .environmentObject(store)
                .environmentObject(notes)
                .environmentObject(pomodoro)
        } label: {
            MenuBarLabel(store: store, pomodoro: pomodoro)
        }
    }
}

struct MenuBarLabel: View {
    @ObservedObject var store: TaskStore
    @ObservedObject var pomodoro: PomodoroStore

    var body: some View {
        let icon = store.isTimeUp ? "bell.fill" : (store.isRunning ? "timer" : "pause.circle")
        if store.current == nil && !pomodoro.isRunning {
            Image(systemName: "timer")
        } else if store.current == nil {
            Text("\(Image(systemName: "leaf")) \(pomodoro.menuBarText)")
                .monospacedDigit()
        } else if pomodoro.isRunning {
            Text("\(Image(systemName: icon)) \(store.menuBarText)  \(Image(systemName: "leaf")) \(pomodoro.menuBarText)")
                .monospacedDigit()
        } else {
            Text("\(Image(systemName: icon)) \(store.menuBarText)")
                .monospacedDigit()
        }
    }
}

struct MenuBarContent: View {
    @EnvironmentObject var store: TaskStore
    @EnvironmentObject var pomodoro: PomodoroStore
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        if let c = store.current {
            Text("Agora: \(c.title)")
            Text(c.isTimeUp ? "Tempo esgotado" : "Restam \(Format.clock(c.remaining)) · total \(Format.duration(c.totalSeconds))")
            Divider()
            if c.isTimeUp {
                Button("+5 min") { store.addTime(c.id, seconds: 5 * 60) }
            } else {
                Button(store.isRunning ? "Pausar" : "Iniciar") { store.toggleRunning() }
            }
            Button("Próxima tarefa…") {
                store.page = .tasks
                store.requestNext()
                openMain()
            }
            Button("Concluir tarefa atual") { store.completeCurrent() }
        } else {
            Text("Nenhuma tarefa na fila")
        }
        if store.alarmActive {
            Divider()
            Button("Silenciar alarme") { store.stopAlarm() }
        }
        Divider()
        Text("Pomodoro: \(pomodoro.phase.label) · \(Format.clock(pomodoro.remaining))")
        Button(pomodoro.isRunning ? "Pausar o Pomodoro" : "Iniciar o Pomodoro") { pomodoro.toggle() }
        Button("Pular fase do Pomodoro") { pomodoro.skip() }
        Divider()
        Button("Abrir janela") { openMain() }
        Button("Sair do Multitarefa") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }

    private func openMain() {
        openWindow(id: "main")
        NSApp.activate(ignoringOtherApps: true)
    }
}
