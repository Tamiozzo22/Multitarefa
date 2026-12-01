import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Tela de Notas: pastas e tags, lista de notas e editor.
struct NotesView: View {
    @EnvironmentObject var notes: NotesStore
    @EnvironmentObject var store: TaskStore

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            NotesSidebar()
                .frame(width: 220)
            NoteListPane()
                .frame(width: 270)
            NoteEditorPane()
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 22)
    }
}

// MARK: - Barra lateral

struct NotesSidebar: View {
    @EnvironmentObject var notes: NotesStore
    @EnvironmentObject var store: TaskStore
    @State private var folderPrompt: FolderPrompt?
    @State private var folderName = ""
    @State private var dropTarget: UUID?

    struct FolderPrompt: Identifiable {
        let id = UUID()
        let parent: UUID?
        let renaming: NoteFolder?
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textMuted)
                TextField("Buscar nas notas", text: $notes.search)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .foregroundStyle(Color.white)
                if !notes.search.isEmpty {
                    Button {
                        notes.search = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(Theme.textMuted)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .glassCard(cornerRadius: 12)

            Menu {
                ForEach(NoteTemplate.allCases) { t in
                    Button {
                        notes.create(template: t)
                    } label: {
                        Label(t.label, systemImage: t.icon)
                    }
                }
            } label: {
                Label("Nova nota", systemImage: "square.and.pencil")
                    .font(.system(size: 13, weight: .semibold))
            } primaryAction: {
                notes.create()
            }
            .menuStyle(.button)
            .glassButton(prominent: true)
            .fixedSize()
            .help("Clique para criar uma nota em branco ou abra o menu para escolher um modelo")

            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    row(.all, "Todas as notas", "tray.full", Color.white)
                    row(.pinned, "Fixadas", "pin", Theme.yellow)

                    sectionHeader("PASTAS") {
                        folderName = ""
                        folderPrompt = FolderPrompt(parent: nil, renaming: nil)
                    }
                    if notes.folders.isEmpty {
                        hint("Crie pastas para organizar as notas por cliente ou assunto.")
                    }
                    ForEach(notes.folderTree, id: \.folder.id) { item in
                        folderRow(item.folder, depth: item.depth)
                    }

                    sectionHeader("TAGS", action: nil)
                    if store.tags.isEmpty {
                        hint("As tags são compartilhadas com as tarefas. Crie-as pelo menu de etiqueta de uma nota.")
                    }
                    ForEach(store.tags) { tag in
                        row(.tag(tag.id), tag.name, "circle.fill", Theme.tagColor(tag.color), small: true)
                    }

                    Divider().overlay(Theme.hairline).padding(.vertical, 8)
                    row(.trash, "Lixeira", "trash", Theme.textSecondary)
                }
            }
            .scrollIndicators(.visible)
        }
        .padding(14)
        .glassCard(cornerRadius: 22)
        .alert(folderPrompt?.renaming == nil ? "Nova pasta" : "Renomear pasta",
               isPresented: Binding(get: { folderPrompt != nil }, set: { if !$0 { folderPrompt = nil } })) {
            TextField("Nome da pasta", text: $folderName)
            Button(folderPrompt?.renaming == nil ? "Criar" : "Salvar") {
                if let p = folderPrompt {
                    if let r = p.renaming {
                        notes.renameFolder(r.id, folderName)
                    } else if let f = notes.createFolder(folderName, parent: p.parent) {
                        notes.filter = .folder(f.id)
                    }
                }
                folderPrompt = nil
            }
            Button("Cancelar", role: .cancel) { folderPrompt = nil }
        }
    }

    private func sectionHeader(_ title: String, action: (() -> Void)?) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 10, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(Theme.textMuted)
            Spacer()
            if let action = action {
                Button(action: action) {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Theme.textSecondary)
                        .frame(width: 22, height: 22)
                        .background(Color.white.opacity(0.06), in: Circle())
                }
                .buttonStyle(.plain)
                .help("Nova pasta")
            }
        }
        .padding(.top, 14)
        .padding(.bottom, 4)
        .padding(.horizontal, 8)
    }

    private func hint(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11))
            .foregroundStyle(Theme.textMuted)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 8)
            .padding(.bottom, 4)
    }

    private func row(_ f: NoteFilter, _ label: String, _ icon: String, _ color: Color, small: Bool = false) -> some View {
        let selected = notes.filter == f
        return Button {
            withAnimation(.spring(response: 0.25)) {
                notes.filter = f
                notes.selectedID = notes.notes(for: f, search: notes.search).first?.id
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: small ? 8 : 12, weight: .semibold))
                    .foregroundStyle(color)
                    .frame(width: 16)
                Text(label)
                    .font(.system(size: 13, weight: selected ? .semibold : .regular))
                    .foregroundStyle(Color.white)
                    .lineLimit(1)
                Spacer()
                Text("\(notes.count(f))")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Theme.textMuted)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .background(selected ? Theme.yellow.opacity(0.16) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(selected ? Theme.yellow.opacity(0.4) : Color.clear, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func folderRow(_ folder: NoteFolder, depth: Int) -> some View {
        row(.folder(folder.id), folder.name, notes.filter == .folder(folder.id) ? "folder.fill" : "folder", Theme.yellow)
            .padding(.leading, CGFloat(depth) * 14)
            .background(dropTarget == folder.id ? Theme.yellow.opacity(0.2) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .dropDestination(for: String.self) { items, _ in
                for raw in items {
                    guard let id = UUID(uuidString: raw) else { continue }
                    if notes.note(id) != nil {
                        notes.move(id, to: folder.id)
                    } else if notes.folder(id) != nil {
                        notes.moveFolder(id, into: folder.id)
                    }
                }
                return true
            } isTargeted: { over in
                dropTarget = over ? folder.id : (dropTarget == folder.id ? nil : dropTarget)
            }
            .draggable(folder.id.uuidString)
            .contextMenu {
                Button("Nova nota nesta pasta") {
                    notes.filter = .folder(folder.id)
                    notes.create()
                }
                Button("Nova subpasta…") {
                    folderName = ""
                    folderPrompt = FolderPrompt(parent: folder.id, renaming: nil)
                }
                Button("Renomear…") {
                    folderName = folder.name
                    folderPrompt = FolderPrompt(parent: folder.parentID, renaming: folder)
                }
                if folder.parentID != nil {
                    Button("Mover para o nível principal") { notes.moveFolder(folder.id, into: nil) }
                }
                Divider()
                Button("Excluir pasta", role: .destructive) { notes.deleteFolder(folder.id) }
            }
    }
}

// MARK: - Lista de notas

struct NoteListPane: View {
    @EnvironmentObject var notes: NotesStore
    @EnvironmentObject var store: TaskStore
    @State private var confirmEmpty = false

    private var title: String {
        switch notes.filter {
        case .all: return "Todas as notas"
        case .pinned: return "Fixadas"
        case .folder(let id): return notes.folder(id)?.name ?? "Pasta"
        case .tag(let id): return store.tag(id)?.name ?? "Tag"
        case .trash: return "Lixeira"
        }
    }

    var body: some View {
        let list = notes.notes(for: notes.filter, search: notes.search)
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(Color.white)
                        .lineLimit(1)
                    Text(notes.search.isEmpty ? "\(list.count) nota\(list.count == 1 ? "" : "s")"
                                              : "\(list.count) resultado\(list.count == 1 ? "" : "s")")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.textMuted)
                }
                Spacer()
                if notes.filter == .trash && !notes.trash.isEmpty {
                    Button("Esvaziar") { confirmEmpty = true }
                        .glassButton()
                        .controlSize(.small)
                }
            }
            .padding(.horizontal, 6)

            if notes.filter == .trash {
                Text("As notas permanecem na lixeira por \(NotesStore.trashDays) dias e depois são excluídas definitivamente.")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 6)
            }

            ScrollView {
                LazyVStack(spacing: 6) {
                    if list.isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: notes.filter == .trash ? "trash" : "note.text")
                                .font(.system(size: 24, weight: .light))
                                .foregroundStyle(Theme.yellow.opacity(0.8))
                            Text(notes.search.isEmpty ? "Nenhuma nota aqui." : "Nenhum resultado para \"\(notes.search)\".")
                                .font(.system(size: 12))
                                .foregroundStyle(Theme.textSecondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 40)
                    }
                    ForEach(list) { note in
                        NoteRow(note: note)
                    }
                }
            }
            .scrollIndicators(.visible)
        }
        .padding(12)
        .glassCard(cornerRadius: 22)
        .confirmationDialog("Excluir definitivamente todas as notas da lixeira?", isPresented: $confirmEmpty) {
            Button("Excluir tudo", role: .destructive) { notes.emptyTrash() }
            Button("Cancelar", role: .cancel) {}
        }
    }
}

struct NoteRow: View {
    @EnvironmentObject var notes: NotesStore
    @EnvironmentObject var store: TaskStore
    let note: Note

    private var selected: Bool { notes.selectedID == note.id }

    var body: some View {
        Button {
            notes.selectedID = note.id
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    if note.pinned {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(Theme.yellow)
                    }
                    Text(note.title)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(Color.white)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                Text(note.preview.isEmpty ? "Sem conteúdo adicional" : note.preview)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 6) {
                    Text(relative(note))
                        .font(.system(size: 10.5))
                        .foregroundStyle(Theme.textMuted)
                    if let f = notes.folder(note.folderID) {
                        Label(f.name, systemImage: "folder")
                            .font(.system(size: 10.5))
                            .foregroundStyle(Theme.textMuted)
                            .lineLimit(1)
                    }
                    ForEach(note.tagIDs.compactMap { store.tag($0) }) { tag in
                        Circle().fill(Theme.tagColor(tag.color)).frame(width: 6, height: 6)
                    }
                    if !note.linkedTaskIDs.isEmpty {
                        Image(systemName: "link")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(Theme.textMuted)
                    }
                }
            }
            .padding(10)
            .background(selected ? Theme.yellow.opacity(0.14) : Color.white.opacity(0.03),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(selected ? Theme.yellow.opacity(0.45) : Color.white.opacity(0.05), lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .draggable(note.id.uuidString)
        .contextMenu {
            if notes.isInTrash(note.id) {
                Button("Recuperar") { notes.restore(note.id) }
                Button("Excluir definitivamente", role: .destructive) { notes.deleteForever(note.id) }
            } else {
                Button(note.pinned ? "Desafixar" : "Fixar no topo") { notes.togglePin(note.id) }
                Menu("Mover para") {
                    Button("Sem pasta") { notes.move(note.id, to: nil) }
                    ForEach(notes.folderTree, id: \.folder.id) { item in
                        Button(String(repeating: "   ", count: item.depth) + item.folder.name) {
                            notes.move(note.id, to: item.folder.id)
                        }
                    }
                }
                Divider()
                Button("Mover para a lixeira", role: .destructive) { notes.moveToTrash(note.id) }
            }
        }
    }

    private func relative(_ n: Note) -> String {
        if let d = n.deletedAt {
            let days = notes.daysLeft(n)
            return "Exclusão em \(days) dia\(days == 1 ? "" : "s") · \(Format.date(d))"
        }
        return Format.date(n.updatedAt)
    }
}

// MARK: - Editor

struct NoteEditorPane: View {
    @EnvironmentObject var notes: NotesStore
    @EnvironmentObject var store: TaskStore
    @StateObject private var controller = EditorController()

    var body: some View {
        Group {
            if let note = notes.selected {
                let inTrash = notes.isInTrash(note.id)
                VStack(alignment: .leading, spacing: 0) {
                    NoteHeader(note: note, inTrash: inTrash)
                        .padding(.horizontal, 16)
                        .padding(.top, 14)
                        .padding(.bottom, 10)

                    if inTrash {
                        HStack(spacing: 8) {
                            Image(systemName: "trash")
                                .foregroundStyle(Theme.danger)
                            Text("Esta nota está na lixeira e não pode ser editada.")
                                .font(.system(size: 12))
                                .foregroundStyle(Theme.textSecondary)
                            Spacer()
                            Button("Recuperar") { notes.restore(note.id) }
                                .glassButton(prominent: true)
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 10)
                    } else {
                        FormatToolbar(controller: controller)
                            .padding(.horizontal, 12)
                            .padding(.bottom, 6)
                    }

                    Divider().overlay(Theme.hairline)

                    MarkdownEditor(noteID: note.id, text: note.body, editable: !inTrash,
                                   controller: controller,
                                   onChange: { notes.updateBody(note.id, $0) },
                                   onOpenNote: { notes.openOrCreate(title: $0) })

                    NoteFooter(note: note)
                }
            } else {
                VStack(spacing: 14) {
                    Image(systemName: "note.text")
                        .font(.system(size: 38, weight: .ultraLight))
                        .foregroundStyle(Theme.yellow.opacity(0.85))
                    Text("Selecione uma nota ou crie uma nova")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.white)
                    Text("Use **negrito**, # títulos, - listas, - [ ] checklists e [[links]] entre notas.")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                    GlassGroup(spacing: 8) {
                        HStack(spacing: 8) {
                            ForEach(NoteTemplate.allCases) { t in
                                Button {
                                    notes.create(template: t)
                                } label: {
                                    Label(t.label, systemImage: t.icon)
                                        .font(.system(size: 12, weight: .semibold))
                                }
                                .glassButton(prominent: t == .blank)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(24)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .glassCard(cornerRadius: 22)
    }
}

struct NoteHeader: View {
    @EnvironmentObject var notes: NotesStore
    @EnvironmentObject var store: TaskStore
    let note: Note
    let inTrash: Bool

    private var linkedTasks: [TaskItem] {
        note.linkedTaskIDs.compactMap { store.task($0) }.filter { $0.deletedAt == nil }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Menu {
                    Button("Sem pasta") { notes.move(note.id, to: nil) }
                    ForEach(notes.folderTree, id: \.folder.id) { item in
                        Button(String(repeating: "   ", count: item.depth) + item.folder.name) {
                            notes.move(note.id, to: item.folder.id)
                        }
                    }
                } label: {
                    Label(notes.folder(note.folderID)?.name ?? "Sem pasta", systemImage: "folder")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.textSecondary)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .disabled(inTrash)

                ForEach(note.tagIDs.compactMap { store.tag($0) }) { tag in
                    TagChip(tag: tag, small: true)
                }

                Spacer()

                if !inTrash {
                    GlassGroup(spacing: 6) {
                        HStack(spacing: 6) {
                            NoteTagMenu(note: note)
                            NoteTaskMenu(note: note)
                            Button {
                                notes.togglePin(note.id)
                            } label: {
                                Image(systemName: note.pinned ? "pin.fill" : "pin")
                                    .frame(width: 16, height: 16)
                            }
                            .glassButton(prominent: note.pinned)
                            .help(note.pinned ? "Desafixar" : "Fixar no topo")

                            Menu {
                                Button("Exportar como Markdown…") { export(note) }
                                Button("Copiar texto") {
                                    NSPasteboard.general.clearContents()
                                    NSPasteboard.general.setString(note.body, forType: .string)
                                }
                                Divider()
                                Button("Mover para a lixeira", role: .destructive) { notes.moveToTrash(note.id) }
                            } label: {
                                Image(systemName: "ellipsis")
                                    .frame(width: 16, height: 16)
                            }
                            .menuStyle(.button)
                            .menuIndicator(.hidden)
                            .glassButton()
                            .fixedSize()
                        }
                    }
                }
            }

            if !linkedTasks.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "link")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Theme.textMuted)
                    ForEach(linkedTasks) { task in
                        Button {
                            store.edit(task.id)
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: icon(for: task))
                                    .font(.system(size: 10))
                                Text(task.title)
                                    .font(.system(size: 11, weight: .semibold))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(Theme.yellow)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Theme.yellow.opacity(0.1), in: Capsule())
                            .overlay(Capsule().strokeBorder(Theme.yellow.opacity(0.3), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .help("Abrir a tarefa")
                    }
                }
            }
        }
    }

    private func icon(for task: TaskItem) -> String {
        switch store.origin(of: task.id) {
        case .queue: return "list.bullet"
        case .scheduled: return "calendar"
        case .archived: return "archivebox"
        case .completed: return "checkmark.circle"
        case .none: return "circle"
        }
    }

    private func export(_ note: Note) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "\(note.title).md"
        if let md = UTType(filenameExtension: "md") { panel.allowedContentTypes = [md] }
        panel.canCreateDirectories = true
        if panel.runModal() == .OK, let url = panel.url {
            try? note.body.write(to: url, atomically: true, encoding: .utf8)
        }
    }
}

struct NoteTagMenu: View {
    @EnvironmentObject var notes: NotesStore
    @EnvironmentObject var store: TaskStore
    let note: Note
    @State private var creating = false
    @State private var newName = ""

    var body: some View {
        Menu {
            ForEach(store.tags) { tag in
                Button {
                    notes.toggleTag(note.id, tag.id)
                } label: {
                    if note.tagIDs.contains(tag.id) {
                        Label(tag.name, systemImage: "checkmark")
                    } else {
                        Text(tag.name)
                    }
                }
            }
            if !store.tags.isEmpty { Divider() }
            Button("Nova tag…") {
                newName = ""
                creating = true
            }
        } label: {
            Image(systemName: "tag")
                .frame(width: 16, height: 16)
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .glassButton()
        .fixedSize()
        .help("Tags")
        .alert("Nova tag", isPresented: $creating) {
            TextField("Nome da tag", text: $newName)
            Button("Criar") {
                if let t = store.createTag(newName), !note.tagIDs.contains(t.id) {
                    notes.toggleTag(note.id, t.id)
                }
            }
            Button("Cancelar", role: .cancel) {}
        }
    }
}

struct NoteTaskMenu: View {
    @EnvironmentObject var notes: NotesStore
    @EnvironmentObject var store: TaskStore
    let note: Note

    var body: some View {
        Menu {
            section("Fila", store.queue)
            section("Agendadas", store.scheduled)
            section("Arquivadas", store.archived)
            section("Concluídas", Array(store.completed.prefix(30)))
        } label: {
            Image(systemName: "link")
                .frame(width: 16, height: 16)
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .glassButton(prominent: !note.linkedTaskIDs.isEmpty)
        .fixedSize()
        .help("Vincular a tarefas")
    }

    @ViewBuilder
    private func section(_ title: String, _ tasks: [TaskItem]) -> some View {
        if !tasks.isEmpty {
            Section(title) {
                ForEach(tasks) { task in
                    Button {
                        notes.toggleTaskLink(note.id, task.id)
                    } label: {
                        if note.linkedTaskIDs.contains(task.id) {
                            Label(task.title, systemImage: "checkmark")
                        } else {
                            Text(task.title)
                        }
                    }
                }
            }
        }
    }
}

struct FormatToolbar: View {
    @ObservedObject var controller: EditorController

    private struct Item: Identifiable {
        let id = UUID()
        let icon: String
        let help: String
        let action: (EditorController) -> Void
    }

    private var groups: [[Item]] {
        [
            [
                Item(icon: "textformat.size.larger", help: "Título") { $0.toggleLinePrefix("# ") },
                Item(icon: "textformat.size", help: "Subtítulo") { $0.toggleLinePrefix("## ") },
            ],
            [
                Item(icon: "bold", help: "Negrito (⌘B)") { $0.wrap("**", "**") },
                Item(icon: "italic", help: "Itálico (⌘I)") { $0.wrap("*", "*") },
                Item(icon: "strikethrough", help: "Tachado") { $0.wrap("~~", "~~") },
                Item(icon: "highlighter", help: "Destacar") { $0.wrap("==", "==") },
                Item(icon: "chevron.left.forwardslash.chevron.right", help: "Código") { $0.wrap("`", "`") },
            ],
            [
                Item(icon: "list.bullet", help: "Lista") { $0.toggleLinePrefix("- ") },
                Item(icon: "list.number", help: "Lista numerada") { $0.toggleLinePrefix("1. ") },
                Item(icon: "checklist", help: "Checklist") { $0.toggleLinePrefix("- [ ] ") },
                Item(icon: "text.quote", help: "Citação") { $0.toggleLinePrefix("> ") },
            ],
            [
                Item(icon: "link", help: "Link para outra nota ([[Nome da nota]])") { $0.wrap("[[", "]]") },
                Item(icon: "minus", help: "Linha divisória") { $0.insert("\n---\n") },
            ],
        ]
    }

    var body: some View {
        ScrollView(.horizontal) {
            GlassGroup(spacing: 4) {
                HStack(spacing: 10) {
                    ForEach(Array(groups.enumerated()), id: \.offset) { _, group in
                        HStack(spacing: 2) {
                            ForEach(group) { item in
                                ToolbarIconButton(icon: item.icon, help: item.help) { item.action(controller) }
                            }
                        }
                        .padding(3)
                        .glassCard(cornerRadius: 12)
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .scrollIndicators(.never)
        .background {
            // Atalhos de teclado da formatação.
            Group {
                Button("") { controller.wrap("**", "**") }.keyboardShortcut("b", modifiers: .command)
                Button("") { controller.wrap("*", "*") }.keyboardShortcut("i", modifiers: .command)
                Button("") { controller.wrap("[[", "]]") }.keyboardShortcut("k", modifiers: .command)
                Button("") { controller.toggleLinePrefix("- [ ] ") }.keyboardShortcut("l", modifiers: [.command, .shift])
            }
            .opacity(0)
            .allowsHitTesting(false)
        }
    }
}

struct ToolbarIconButton: View {
    let icon: String
    let help: String
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(hover ? Theme.yellow : Color.white.opacity(0.8))
                .frame(width: 28, height: 26)
                .background(Color.white.opacity(hover ? 0.1 : 0), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
        .help(help)
    }
}

struct NoteFooter: View {
    @EnvironmentObject var notes: NotesStore
    let note: Note

    var body: some View {
        let backlinks = notes.backlinks(to: note)
        VStack(alignment: .leading, spacing: 8) {
            Divider().overlay(Theme.hairline)
            if !backlinks.isEmpty {
                HStack(spacing: 6) {
                    Text("MENCIONADA EM")
                        .font(.system(size: 9.5, weight: .bold))
                        .tracking(1)
                        .foregroundStyle(Theme.textMuted)
                    ScrollView(.horizontal) {
                        HStack(spacing: 6) {
                            ForEach(backlinks) { b in
                                Button {
                                    notes.select(b.id)
                                } label: {
                                    Label(b.title, systemImage: "arrow.turn.down.left")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(Theme.yellow)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(Theme.yellow.opacity(0.1), in: Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .scrollIndicators(.never)
                }
            }
            HStack {
                Text("\(note.wordCount) palavra\(note.wordCount == 1 ? "" : "s")")
                Text("·")
                Text("Editada em \(Format.date(note.updatedAt))")
                Spacer()
                Text("Criada em \(Format.date(note.createdAt))")
            }
            .font(.system(size: 10.5))
            .foregroundStyle(Theme.textMuted)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 10)
    }
}
