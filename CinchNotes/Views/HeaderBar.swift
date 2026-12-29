import SwiftUI

struct HeaderBar<Leading: View, Trailing: View>: View {
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 12) {
            leading
            Spacer()
            trailing
        }
        .buttonStyle(.borderless)
        .padding(.horizontal, 16)
        .frame(height: 44)
    }
}

struct NewNoteButton: View {
    @Environment(NoteStore.self) private var store

    var body: some View {
        Button("New Note", systemImage: "square.and.pencil", action: store.createNote)
            .labelStyle(.iconOnly)
            .keyboardShortcut("n")
            .help("New Note (⌘N)")
    }
}
