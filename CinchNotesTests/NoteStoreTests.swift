import Foundation
import SwiftData
import Testing

@testable import CinchNotes

/// Runs against a real store file and reads it back through a second container, so a passing test means
/// the change reached the disk.
final class NoteStoreTests {
    private let url = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).store")

    deinit {
        for suffix in ["", "-shm", "-wal"] {
            try? FileManager.default.removeItem(atPath: url.path + suffix)
        }
    }

    private func makeStore(saveDelay: Duration = .seconds(60)) throws -> NoteStore {
        try NoteStore(configuration: ModelConfiguration(url: url), saveDelay: saveDelay)
    }

    private func savedNotes() throws -> [Note] {
        let container = try ModelContainer(for: Note.self, configurations: ModelConfiguration(url: url))
        return try ModelContext(container).fetch(FetchDescriptor(sortBy: [SortDescriptor(\Note.modifiedAt)]))
    }

    @discardableResult
    private func addNote(_ text: String, to store: NoteStore) throws -> Note {
        store.createNote()
        let note = try #require(store.openNote)
        store.updateText(of: note, to: text)
        store.closeNote()
        return note
    }

    @Test func closingANoteSavesIt() throws {
        let store = try makeStore()
        try addNote("Hello", to: store)
        #expect(try savedNotes().map(\.text) == ["Hello"])
    }

    @Test func typingSavesWithoutClosing() async throws {
        let store = try makeStore(saveDelay: .milliseconds(20))
        store.createNote()
        let note = try #require(store.openNote)

        store.updateText(of: note, to: "First")
        try await waitUntil { try self.savedNotes().map(\.text) == ["First"] }

        // A second edit proves that saving can be scheduled again after the first write.
        store.updateText(of: note, to: "Second")
        try await waitUntil { try self.savedNotes().map(\.text) == ["Second"] }
    }

    @Test func untouchedNewNoteIsNeverStored() throws {
        let store = try makeStore()
        store.createNote()
        store.closeNote()
        #expect(try savedNotes().isEmpty)
    }

    @Test func clearedNoteIsRemovedOnClose() throws {
        let store = try makeStore()
        let note = try addNote("Hello", to: store)
        store.open(note)
        store.updateText(of: note, to: " \n")
        store.closeNote()
        #expect(try savedNotes().isEmpty)
    }

    @Test func rewritingTheSameTextIsNotAnEdit() throws {
        let store = try makeStore()
        let note = try addNote("Hello", to: store)
        let modifiedAt = note.modifiedAt
        store.updateText(of: note, to: "Hello")
        #expect(note.modifiedAt == modifiedAt)
    }

    @Test func openingAnotherNoteSavesTheCurrentOne() throws {
        let store = try makeStore()
        store.createNote()
        store.updateText(of: try #require(store.openNote), to: "First")
        store.createNote()
        #expect(try savedNotes().map(\.text) == ["First"])
        #expect(store.openNote?.text == "")
    }

    @Test func deletingRemovesOnlyThatNoteAndClosesIt() throws {
        let store = try makeStore()
        try addNote("Keep", to: store)
        let note = try addNote("Remove", to: store)
        store.open(note)
        store.delete(note)
        #expect(store.openNote == nil)
        #expect(try savedNotes().map(\.text) == ["Keep"])
    }

    @Test func undoRestoresTextAndDates() throws {
        let store = try makeStore()
        let note = try addNote("Hello", to: store)
        let (createdAt, modifiedAt) = (note.createdAt, note.modifiedAt)

        store.delete(note)
        #expect(store.canUndoDelete)
        store.undoDelete()

        let restored = try #require(try savedNotes().first)
        #expect(restored.text == "Hello")
        #expect(restored.createdAt == createdAt)
        #expect(restored.modifiedAt == modifiedAt)
        #expect(!store.canUndoDelete)
    }

    @Test func deletingAnUnstoredNoteOffersNoUndo() throws {
        let store = try makeStore()
        store.createNote()
        store.delete(try #require(store.openNote))
        #expect(store.openNote == nil)
        #expect(!store.canUndoDelete)
    }

    private func waitUntil(_ condition: () throws -> Bool) async throws {
        let deadline = ContinuousClock.now + .seconds(5)
        while try !condition() {
            try #require(ContinuousClock.now < deadline, "Timed out")
            try await Task.sleep(for: .milliseconds(10))
        }
    }
}
