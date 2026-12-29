import SwiftData
import SwiftUI

struct NoteListView: View {
    let today: Date

    @Environment(NoteStore.self) private var store
    @Query(sort: \Note.modifiedAt, order: .reverse) private var notes: [Note]
    @State private var selection: Note?
    @FocusState private var isListFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            header
            if notes.isEmpty {
                emptyState
            } else {
                list
            }
        }
    }

    private var header: some View {
        HeaderBar {
            Text("Notes")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
        } trailing: {
            SettingsMenu()
            NewNoteButton()
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("No Notes", systemImage: "note.text")
        } description: {
            Text("Press ⌘N to write one.")
        }
        .frame(maxHeight: .infinity)
    }

    private var list: some View {
        List(notes, id: \.self, selection: $selection) { note in
            Button {
                store.open(note)
            } label: {
                NoteRow(note: note, today: today)
            }
            .buttonStyle(.plain)
            .contextMenu { deleteButton(for: note) }
            .swipeActions { deleteButton(for: note) }
        }
        .scrollContentBackground(.hidden)
        .focused($isListFocused)
        .task {
            // A clicked button lets go of the focus only after the view it opened has appeared.
            await Task.yield()
            isListFocused = true
        }
        .onKeyPress(.return) {
            guard let selection else { return .ignored }
            store.open(selection)
            return .handled
        }
        .onDeleteCommand {
            guard let selection else { return }
            store.delete(selection)
        }
    }

    private func deleteButton(for note: Note) -> some View {
        Button("Delete", systemImage: "trash", role: .destructive) {
            store.delete(note)
        }
    }
}
