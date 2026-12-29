import OSLog
import SwiftData
import SwiftUI

/// The menu bar window. Its content is built on the first click, so launching the app opens no database.
struct PopoverView: View {
    @State private var store: NoteStore?
    @State private var loginItem: LoginItem?
    @State private var today = Calendar.current.startOfDay(for: .now)

    var body: some View {
        Group {
            if let store, let loginItem {
                content(store, loginItem)
            } else {
                unavailable
            }
        }
        .frame(width: 320, height: 420)
        .onAppear(perform: popoverOpened)
        .onDisappear(perform: popoverClosed)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
            store?.closeNote()
        }
    }

    private func content(_ store: NoteStore, _ loginItem: LoginItem) -> some View {
        VStack(spacing: 0) {
            if let note = store.openNote {
                NoteEditorView(note: note)
                    .id(ObjectIdentifier(note))
            } else {
                NoteListView(today: today)
            }
            StatusBar()
        }
        .environment(store)
        .environment(loginItem)
        .modelContainer(store.container)
    }

    private var unavailable: some View {
        ContentUnavailableView {
            Label("Can’t Open Your Notes", systemImage: "exclamationmark.triangle")
        } description: {
            Text("Close this window and open it to try again.")
        } actions: {
            Button("Quit Cinch Notes") { NSApplication.shared.terminate(nil) }
        }
    }

    private func popoverOpened() {
        today = Calendar.current.startOfDay(for: .now)
        if let loginItem {
            loginItem.refresh()
        } else {
            loginItem = LoginItem()
        }
        if store == nil {
            do {
                store = try NoteStore()
            } catch {
                Logger.notes.fault("Opening the store failed: \(error)")
            }
        }
    }

    private func popoverClosed() {
        store?.save()
        store?.forgetDeleted()
    }
}
