import Foundation
import Testing
@testable import NotchNotes

@Suite struct NotesStoreTests {
    private let folder = TemporaryFolder()
    private var directory: URL { folder.url }
    private var file: URL { directory.appending(path: "notes.json") }

    private func storeWithNotes(_ texts: String...) -> NotesStore {
        let store = NotesStore(directory: directory)
        for note in store.notes { store.delete(note.id) }
        for text in texts.reversed() { store.setText(text, for: store.add().id) }
        return store
    }

    @Test func notesSurviveARelaunch() throws {
        let store = storeWithNotes("Milk", "Call Sam 🎄\nbefore six")
        store.setColor(.pink, for: store.notes[1].id)
        store.saveNow()

        let relaunched = NotesStore(directory: directory)
        #expect(relaunched.notes == store.notes)
        #expect(relaunched.notes.map(\.text) == ["Milk", "Call Sam 🎄\nbefore six"])
        #expect(relaunched.notes[1].color == .pink)
        #expect(!relaunched.isFirstLaunch)
    }

    @Test func typingIsSavedWithoutAskingForIt() async throws {
        let store = storeWithNotes("Draft")
        store.setText("Draft, longer", for: store.notes[0].id)
        try await Task.sleep(for: .milliseconds(700))
        #expect(NotesStore(directory: directory).notes.map(\.text) == ["Draft, longer"])
    }

    @Test func firstLaunchShowsAWelcomeNote() {
        let store = NotesStore(directory: directory)
        #expect(store.isFirstLaunch)
        #expect(store.notes.count == 1)
        #expect(!store.notes[0].isBlank)
    }

    @Test func blankNotesAreReusedAndNeverSaved() {
        let store = storeWithNotes("Keep")
        #expect(store.add().id == store.add().id)
        #expect(store.notes.count == 2)
        store.saveNow()
        #expect(NotesStore(directory: directory).notes.map(\.text) == ["Keep"])
        store.discardBlankNotes()
        #expect(store.notes.map(\.text) == ["Keep"])
    }

    @Test func undoPutsADeletedNoteBackWhereItWas() {
        let store = storeWithNotes("One", "Two", "Three")
        let before = store.notes
        store.delete(before[1].id)
        #expect(store.notes.map(\.text) == ["One", "Three"])
        store.undoDelete()
        #expect(store.notes == before)
        #expect(store.lastDeleted == nil)
    }

    @Test func deletingTheLastNoteLeavesABlankOne() {
        let store = storeWithNotes("Only")
        store.delete(store.notes[0].id)
        #expect(store.notes.count == 1)
        #expect(store.notes[0].isBlank)
        store.undoDelete()
        #expect(store.notes.map(\.text) == ["Only"])
    }

    @Test func anUnreadableFileIsKeptNotOverwritten() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data("not json, but maybe precious".utf8).write(to: file)

        let store = NotesStore(directory: directory)
        #expect(store.notes.isEmpty)
        store.saveNow()

        let copies = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix("notes-unreadable-") }
        #expect(copies.count == 1)
        #expect(try String(contentsOf: copies[0], encoding: .utf8) == "not json, but maybe precious")
    }

    @Test func anUnknownColorDoesNotLoseTheNote() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data(#"[{"id":"\#(UUID().uuidString)","text":"Hi","color":"teal"}]"#.utf8).write(to: file)
        let notes = NotesStore(directory: directory).notes
        #expect(notes.map(\.text) == ["Hi"])
        #expect(notes[0].color == .yellow)
    }

    @Test func aFailedSaveIsReportedAndClearsOnceItWorks() throws {
        // A file where the folder should be makes saving impossible.
        try Data().write(to: directory)
        let store = NotesStore(directory: directory)
        store.saveNow()
        #expect(store.saveError != nil)

        try FileManager.default.removeItem(at: directory)
        store.saveNow()
        #expect(store.saveError == nil)
    }
}
