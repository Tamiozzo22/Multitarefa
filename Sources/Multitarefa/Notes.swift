import Foundation
import SwiftUI

// MARK: - Modelos

struct NoteFolder: Identifiable, Codable, Equatable, Hashable {
    var id: UUID = UUID()
    var name: String
    var parentID: UUID? = nil
    var createdAt: Date = Date()
}

struct Note: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var body: String
    var folderID: UUID? = nil
    var tagIDs: [UUID] = []
    var pinned: Bool = false
    var linkedTaskIDs: [UUID] = []
    var createdAt: Date = Date()
    var updatedAt: Date = Date()
    var deletedAt: Date? = nil

    init(body: String, folderID: UUID? = nil) {
        self.body = body
        self.folderID = folderID
    }

    /// Título: primeira linha com conteúdo, sem marcações de Markdown.
    var title: String {
        for line in body.split(separator: "\n", omittingEmptySubsequences: true) {
            let clean = Note.stripMarkdown(String(line))
            if !clean.isEmpty { return String(clean.prefix(80)) }
        }
        return "Nova nota"
    }

    /// Prévia: texto depois do título, sem marcações.
    var preview: String {
        var lines = body.split(separator: "\n", omittingEmptySubsequences: true).map(String.init)
        if !lines.isEmpty { lines.removeFirst() }
        let text = lines.map { Note.stripMarkdown($0) }.filter { !$0.isEmpty }.joined(separator: " ")
        return String(text.prefix(140))
    }

    var wordCount: Int {
        body.split { $0.isWhitespace || $0.isNewline }.count
    }

    static func stripMarkdown(_ line: String) -> String {
        var s = line.trimmingCharacters(in: .whitespaces)
        for prefix in ["- [ ] ", "- [x] ", "- [X] ", "### ", "## ", "# ", "> ", "- ", "* "] {
            if s.hasPrefix(prefix) { s.removeFirst(prefix.count); break }
        }
        for token in ["**", "==", "~~", "`", "[[", "]]"] {
            s = s.replacingOccurrences(of: token, with: "")
        }
        return s.trimmingCharacters(in: .whitespaces)
    }
}

struct NotesState: Codable {
    var notes: [Note]
    var folders: [NoteFolder]
    var trash: [Note]

    init(notes: [Note], folders: [NoteFolder], trash: [Note]) {
        self.notes = notes
        self.folders = folders
        self.trash = trash
    }

    private enum CodingKeys: String, CodingKey { case notes, folders, trash }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        notes = try c.decodeIfPresent([Note].self, forKey: .notes) ?? []
        folders = try c.decodeIfPresent([NoteFolder].self, forKey: .folders) ?? []
        trash = try c.decodeIfPresent([Note].self, forKey: .trash) ?? []
    }
}

enum NoteFilter: Hashable {
    case all
    case pinned
    case folder(UUID)
    case tag(UUID)
    case trash
}

enum NoteTemplate: String, CaseIterable, Identifiable {
    case blank, client, meeting, checklist
    var id: String { rawValue }

    var label: String {
        switch self {
        case .blank: return "Nota em branco"
        case .client: return "Ficha de cliente"
        case .meeting: return "Ata de reunião"
        case .checklist: return "Checklist"
        }
    }

    var icon: String {
        switch self {
        case .blank: return "doc"
        case .client: return "person.crop.rectangle"
        case .meeting: return "person.2"
        case .checklist: return "checklist"
        }
    }

    var body: String {
        let today = Format.date(Date())
        switch self {
        case .blank:
            return ""
        case .client:
            return """
            # Nome do cliente

            ## Contato
            - Responsável: 
            - Telefone: 
            - E-mail: 

            ## Acessos
            - 

            ## Serviços contratados
            - 

            ## Pendências
            - [ ] 

            ## Histórico
            - \(today): 
            """
        case .meeting:
            return """
            # Reunião – \(today)

            **Participantes:** 

            ## Pauta
            - 

            ## Decisões
            - 

            ## Próximos passos
            - [ ] 
            """
        case .checklist:
            return """
            # Checklist

            - [ ] 
            """
        }
    }
}

// MARK: - Armazenamento

final class NotesStore: ObservableObject {
    static let trashDays = 5

    @Published var notes: [Note] = []
    @Published var folders: [NoteFolder] = []
    @Published var trash: [Note] = []

    @Published var filter: NoteFilter = .all
    @Published var selectedID: UUID?
    @Published var search = ""

    private var pendingSave: DispatchWorkItem?

    static var fileURL: URL {
        Persistence.fileURL.deletingLastPathComponent().appendingPathComponent("notes.json")
    }

    init() {
        if let data = try? Data(contentsOf: Self.fileURL) {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            if let state = try? decoder.decode(NotesState.self, from: data) {
                notes = state.notes
                folders = state.folders
                trash = state.trash
            }
        }
        purgeTrash()
    }

    // MARK: Leitura

    func note(_ id: UUID) -> Note? {
        notes.first { $0.id == id } ?? trash.first { $0.id == id }
    }

    var selected: Note? { selectedID.flatMap { note($0) } }

    func isInTrash(_ id: UUID) -> Bool { trash.contains { $0.id == id } }

    func folder(_ id: UUID?) -> NoteFolder? {
        guard let id = id else { return nil }
        return folders.first { $0.id == id }
    }

    /// Pastas em árvore (pasta, profundidade), em ordem alfabética.
    var folderTree: [(folder: NoteFolder, depth: Int)] {
        var result: [(NoteFolder, Int)] = []
        func walk(_ parent: UUID?, _ depth: Int) {
            let children = folders.filter { $0.parentID == parent }
                .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            for f in children {
                result.append((f, depth))
                walk(f.id, depth + 1)
            }
        }
        walk(nil, 0)
        return result.map { (folder: $0.0, depth: $0.1) }
    }

    /// Ids da pasta e de todas as subpastas.
    func folderAndDescendants(_ id: UUID) -> Set<UUID> {
        var ids: Set<UUID> = [id]
        var changed = true
        while changed {
            changed = false
            for f in folders where f.parentID.map({ ids.contains($0) }) == true && !ids.contains(f.id) {
                ids.insert(f.id)
                changed = true
            }
        }
        return ids
    }

    func count(_ f: NoteFilter) -> Int { notes(for: f, search: "").count }

    func notes(for f: NoteFilter, search: String) -> [Note] {
        var list: [Note]
        switch f {
        case .all: list = notes
        case .pinned: list = notes.filter { $0.pinned }
        case .folder(let id):
            let ids = folderAndDescendants(id)
            list = notes.filter { $0.folderID.map { ids.contains($0) } ?? false }
        case .tag(let id): list = notes.filter { $0.tagIDs.contains(id) }
        case .trash: list = trash
        }
        let q = search.trimmingCharacters(in: .whitespaces).lowercased()
        if !q.isEmpty {
            list = list.filter { $0.body.lowercased().contains(q) }
        }
        if f == .trash {
            return list.sorted { ($0.deletedAt ?? .distantPast) > ($1.deletedAt ?? .distantPast) }
        }
        return list.sorted {
            if $0.pinned != $1.pinned { return $0.pinned && !$1.pinned }
            return $0.updatedAt > $1.updatedAt
        }
    }

    func note(titled title: String) -> Note? {
        let t = title.trimmingCharacters(in: .whitespaces).lowercased()
        return notes.first { $0.title.lowercased() == t }
    }

    /// Notas que mencionam esta com [[título]].
    func backlinks(to note: Note) -> [Note] {
        let token = "[[\(note.title.lowercased())]]"
        return notes.filter { $0.id != note.id && $0.body.lowercased().contains(token) }
    }

    func notes(linkedTo taskID: UUID) -> [Note] {
        notes.filter { $0.linkedTaskIDs.contains(taskID) }
    }

    // MARK: Notas

    @discardableResult
    func create(template: NoteTemplate = .blank, body: String? = nil, linkedTask: UUID? = nil) -> Note {
        var folderID: UUID? = nil
        var tagIDs: [UUID] = []
        switch filter {
        case .folder(let id): folderID = id
        case .tag(let id): tagIDs = [id]
        default: break
        }
        var n = Note(body: body ?? template.body, folderID: folderID)
        n.tagIDs = tagIDs
        if filter == .pinned { n.pinned = true }
        if let t = linkedTask { n.linkedTaskIDs = [t] }
        notes.insert(n, at: 0)
        if filter == .trash { filter = .all }
        search = ""
        selectedID = n.id
        saveNow()
        return n
    }

    /// Abre a nota com esse título ou cria uma nova.
    func openOrCreate(title: String) {
        if let n = note(titled: title) {
            select(n.id)
        } else {
            let previous = filter
            filter = .all
            create(body: "# \(title)\n\n")
            if case .folder = previous { filter = previous }
        }
    }

    func select(_ id: UUID) {
        if isInTrash(id) {
            filter = .trash
        } else if filter == .trash {
            filter = .all
        }
        selectedID = id
    }

    private func mutate(_ id: UUID, touch: Bool = true, _ change: (inout Note) -> Void) {
        if let i = notes.firstIndex(where: { $0.id == id }) {
            change(&notes[i])
            if touch { notes[i].updatedAt = Date() }
        }
    }

    func updateBody(_ id: UUID, _ text: String) {
        guard let i = notes.firstIndex(where: { $0.id == id }), notes[i].body != text else { return }
        notes[i].body = text
        notes[i].updatedAt = Date()
        saveSoon()
    }

    func togglePin(_ id: UUID) {
        mutate(id, touch: false) { $0.pinned.toggle() }
        saveNow()
    }

    func move(_ id: UUID, to folderID: UUID?) {
        mutate(id, touch: false) { $0.folderID = folderID }
        saveNow()
    }

    func toggleTag(_ id: UUID, _ tagID: UUID) {
        mutate(id, touch: false) { n in
            if n.tagIDs.contains(tagID) { n.tagIDs.removeAll { $0 == tagID } } else { n.tagIDs.append(tagID) }
        }
        saveNow()
    }

    func toggleTaskLink(_ id: UUID, _ taskID: UUID) {
        mutate(id, touch: false) { n in
            if n.linkedTaskIDs.contains(taskID) {
                n.linkedTaskIDs.removeAll { $0 == taskID }
            } else {
                n.linkedTaskIDs.append(taskID)
            }
        }
        saveNow()
    }

    // MARK: Lixeira

    func moveToTrash(_ id: UUID) {
        guard let i = notes.firstIndex(where: { $0.id == id }) else { return }
        var n = notes.remove(at: i)
        n.deletedAt = Date()
        trash.insert(n, at: 0)
        if selectedID == id { selectedID = nil }
        saveNow()
    }

    func restore(_ id: UUID) {
        guard let i = trash.firstIndex(where: { $0.id == id }) else { return }
        var n = trash.remove(at: i)
        n.deletedAt = nil
        if folder(n.folderID) == nil { n.folderID = nil }
        notes.insert(n, at: 0)
        filter = .all
        selectedID = n.id
        saveNow()
    }

    func deleteForever(_ id: UUID) {
        trash.removeAll { $0.id == id }
        if selectedID == id { selectedID = nil }
        saveNow()
    }

    func emptyTrash() {
        trash.removeAll()
        if filter == .trash { selectedID = nil }
        saveNow()
    }

    func daysLeft(_ n: Note) -> Int {
        guard let d = n.deletedAt else { return Self.trashDays }
        let left = d.addingTimeInterval(Double(Self.trashDays) * 86_400).timeIntervalSinceNow / 86_400
        return max(0, Int(left.rounded(.up)))
    }

    func purgeTrash() {
        let cutoff = Date().addingTimeInterval(-Double(Self.trashDays) * 86_400)
        let before = trash.count
        trash.removeAll { ($0.deletedAt ?? Date()) < cutoff }
        if trash.count != before { saveNow() }
    }

    // MARK: Pastas

    @discardableResult
    func createFolder(_ name: String, parent: UUID? = nil) -> NoteFolder? {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return nil }
        let f = NoteFolder(name: clean, parentID: parent)
        folders.append(f)
        saveNow()
        return f
    }

    func renameFolder(_ id: UUID, _ name: String) {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, let i = folders.firstIndex(where: { $0.id == id }) else { return }
        folders[i].name = clean
        saveNow()
    }

    /// Exclui a pasta. Notas e subpastas sobem para a pasta de cima.
    func deleteFolder(_ id: UUID) {
        guard let f = folder(id) else { return }
        for i in notes.indices where notes[i].folderID == id { notes[i].folderID = f.parentID }
        for i in folders.indices where folders[i].parentID == id { folders[i].parentID = f.parentID }
        folders.removeAll { $0.id == id }
        if filter == .folder(id) { filter = .all }
        saveNow()
    }

    func moveFolder(_ id: UUID, into parent: UUID?) {
        guard id != parent, let i = folders.firstIndex(where: { $0.id == id }) else { return }
        if let p = parent, folderAndDescendants(id).contains(p) { return }
        folders[i].parentID = parent
        saveNow()
    }

    // MARK: Disco

    private func saveSoon() {
        pendingSave?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.saveNow() }
        pendingSave = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: work)
    }

    func saveNow() {
        pendingSave?.cancel()
        pendingSave = nil
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted]
        guard let data = try? encoder.encode(NotesState(notes: notes, folders: folders, trash: trash)) else { return }
        let dir = Self.fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try? data.write(to: Self.fileURL, options: .atomic)
    }
}
