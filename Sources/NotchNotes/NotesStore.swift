import Foundation
import Observation
import os

/// The notes and the JSON file they live in. Everything stays on this Mac.
@Observable
final class NotesStore {
    struct DeletedNote {
        let note: Note
        let index: Int
    }

    private(set) var notes: [Note]
    /// The last deleted note, kept for a short while so a stray click can be undone.
    private(set) var lastDeleted: DeletedNote?
    /// Why the last save failed, or nil when everything is on disk.
    private(set) var saveError: String?

    /// True when nothing had been saved before, so the app can introduce itself.
    @ObservationIgnored let isFirstLaunch: Bool
    @ObservationIgnored private let file: URL
    @ObservationIgnored private var pendingSave: Task<Void, Never>?
    @ObservationIgnored private var undoExpiry: Task<Void, Never>?

    private static let log = Logger(subsystem: "com.ozzy.notchnotes", category: "storage")
    private static let welcome = "Hover over the notch to see your notes.\n\nClick one to write. Click away when you're done."

    static var defaultDirectory: URL {
        if let override = ProcessInfo.processInfo.environment["NOTCH_NOTES_DIR"] {
            return URL(filePath: override, directoryHint: .isDirectory)
        }
        return .applicationSupportDirectory.appending(path: "Notch Notes", directoryHint: .isDirectory)
    }

    init(directory: URL = NotesStore.defaultDirectory) {
        file = directory.appending(path: "notes.json")
        isFirstLaunch = !FileManager.default.fileExists(atPath: file.path)
        notes = isFirstLaunch ? [Note(text: Self.welcome)] : Self.load(from: file)
    }

    // MARK: Editing

    /// Returns a blank note to write in. An untouched one is reused, so blanks never pile up.
    @discardableResult
    func add() -> Note {
        if let blank = notes.first(where: \.isBlank) { return blank }
        let note = Note()
        notes.insert(note, at: 0)
        return note
    }

    func setText(_ text: String, for id: Note.ID) {
        guard let index = notes.firstIndex(where: { $0.id == id }), notes[index].text != text else { return }
        notes[index].text = text
        scheduleSave()
    }

    func setColor(_ color: NoteColor, for id: Note.ID) {
        guard let index = notes.firstIndex(where: { $0.id == id }), notes[index].color != color else { return }
        notes[index].color = color
        scheduleSave()
    }

    /// Deleting the last note leaves a blank one in its place, so there is always somewhere to write.
    func delete(_ id: Note.ID) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        let note = notes.remove(at: index)
        if notes.isEmpty { add() }
        scheduleSave()

        guard !note.isBlank else { return }
        lastDeleted = DeletedNote(note: note, index: index)
        undoExpiry?.cancel()
        undoExpiry = Task { [weak self] in
            try? await Task.sleep(for: .seconds(15))
            guard !Task.isCancelled else { return }
            self?.lastDeleted = nil
        }
    }

    func undoDelete() {
        guard let deleted = lastDeleted else { return }
        undoExpiry?.cancel()
        lastDeleted = nil
        discardBlankNotes()
        notes.insert(deleted.note, at: min(deleted.index, notes.count))
        scheduleSave()
    }

    /// Drops notes nobody wrote in. Those never reach the disk, so there is nothing to save.
    func discardBlankNotes() {
        guard notes.contains(where: \.isBlank) else { return }
        notes.removeAll(where: \.isBlank)
    }

    // MARK: Storage

    func saveNow() {
        pendingSave?.cancel()
        pendingSave = nil
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(notes.filter { !$0.isBlank }).write(to: file, options: .atomic)
            if saveError != nil { saveError = nil }
        } catch {
            saveError = error.localizedDescription
            Self.log.error("Could not save notes: \(error.localizedDescription)")
        }
    }

    private func scheduleSave() {
        pendingSave?.cancel()
        pendingSave = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    private static func load(from file: URL) -> [Note] {
        do {
            return try JSONDecoder().decode([Note].self, from: Data(contentsOf: file))
        } catch {
            // Set the file aside instead of letting the next save overwrite it.
            let backup = file.deletingLastPathComponent().appending(path: "notes-unreadable-\(UUID().uuidString).json")
            try? FileManager.default.moveItem(at: file, to: backup)
            log.error("Could not read notes, kept a copy at \(backup.path): \(error.localizedDescription)")
            return []
        }
    }
}
