import SwiftUI

struct NoteEditorView: View {
    let note: Note

    @Environment(NoteStore.self) private var store
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HeaderBar {
                Button("Notes", systemImage: "chevron.backward", action: store.closeNote)
                    .help("Back to Notes (esc)")
            } trailing: {
                Button("Delete Note", systemImage: "trash") { store.delete(note) }
                    .labelStyle(.iconOnly)
                    .keyboardShortcut(.delete)
                    .help("Delete Note (⌘⌫)")
                NewNoteButton()
            }
            TextEditor(text: text)
                .font(.body)
                .scrollContentBackground(.hidden)
                .padding(.horizontal, 11)
                .focused($isFocused)
                .accessibilityLabel("Note")
        }
        .task {
            // A clicked button lets go of the focus only after the view it opened has appeared.
            await Task.yield()
            isFocused = true
        }
        .onExitCommand(perform: store.closeNote)
    }

    private var text: Binding<String> {
        Binding {
            note.text
        } set: {
            store.updateText(of: note, to: $0)
        }
    }
}
