import SwiftUI

@main
struct CinchNotesApp: App {
    var body: some Scene {
        MenuBarExtra("Cinch Notes", systemImage: "note.text") {
            PopoverView()
        }
        .menuBarExtraStyle(.window)
    }
}
