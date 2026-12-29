import Foundation
import OSLog
import Observation
import SwiftData

/// Owns the open note and is the only place that changes or saves notes.
@Observable
final class NoteStore {
    private(set) var openNote: Note?
    private(set) var canUndoDelete = false
    private(set) var saveFailed = false

    let container: ModelContainer

    @ObservationIgnored private var lastDeleted: DeletedNote?
    @ObservationIgnored private var pendingSave: Task<Void, Never>?
    @ObservationIgnored private let saveDelay: Duration

    private var context: ModelContext { container.mainContext }

    init(configuration: ModelConfiguration = ModelConfiguration("Notes"), saveDelay: Duration = .seconds(1))
        throws
    {
        container = try ModelContainer(for: Note.self, configurations: configuration)
        self.saveDelay = saveDelay
        // Saves are scheduled here, so SwiftData doesn't need to run its own.
        container.mainContext.autosaveEnabled = false
    }

    // MARK: - Editing

    /// Opens an empty note. It isn't stored until something is typed.
    func createNote() {
        open(Note())
    }

    func open(_ note: Note) {
        closeNote()
        forgetDeleted()
        openNote = note
    }

    func updateText(of note: Note, to text: String) {
        // Text views can write back an unchanged value, which must not count as an edit.
        guard text != note.text else { return }
        if note.modelContext == nil {
            context.insert(note)
        }
        note.text = text
        note.modifiedAt = .now
        scheduleSave()
    }

    /// Returns to the list, discarding the open note if it was left blank.
    func closeNote() {
        guard let note = openNote else { return }
        openNote = nil
        if note.isBlank, note.modelContext != nil {
            context.delete(note)
        }
        save()
    }

    // MARK: - Deleting

    func delete(_ note: Note) {
        if openNote === note {
            openNote = nil
        }
        guard note.modelContext != nil else { return }
        if !note.isBlank {
            lastDeleted = DeletedNote(note)
            canUndoDelete = true
        }
        context.delete(note)
        save()
    }

    func undoDelete() {
        guard let lastDeleted else { return }
        context.insert(lastDeleted.restored())
        forgetDeleted()
        save()
    }

    func forgetDeleted() {
        lastDeleted = nil
        canUndoDelete = false
    }

    // MARK: - Saving

    /// Writes pending changes now. After a failure they stay in memory and the next save retries them.
    func save() {
        pendingSave?.cancel()
        pendingSave = nil
        guard context.hasChanges else { return }
        do {
            try context.save()
            saveFailed = false
        } catch {
            saveFailed = true
            Logger.notes.error("Saving failed: \(error)")
        }
    }

    /// Groups edits into at most one write per `saveDelay`. Nothing is scheduled unless there is an edit.
    private func scheduleSave() {
        guard pendingSave == nil else { return }
        pendingSave = Task { [weak self, saveDelay] in
            try? await Task.sleep(for: saveDelay, tolerance: saveDelay / 4)
            guard !Task.isCancelled else { return }
            self?.save()
        }
    }
}

/// A copy of a deleted note's values, because a deleted model can't be inserted again.
private struct DeletedNote {
    let text: String
    let createdAt: Date
    let modifiedAt: Date

    init(_ note: Note) {
        text = note.text
        createdAt = note.createdAt
        modifiedAt = note.modifiedAt
    }

    func restored() -> Note {
        Note(text: text, createdAt: createdAt, modifiedAt: modifiedAt)
    }
}
