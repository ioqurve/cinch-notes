import SwiftUI

/// Appears under the content only when there is something to act on.
struct StatusBar: View {
    @Environment(NoteStore.self) private var store
    @Environment(LoginItem.self) private var loginItem

    var body: some View {
        if store.saveFailed {
            bar("Couldn’t save your changes.", actionTitle: "Try Again", action: store.save)
        } else if store.canUndoDelete {
            bar("Note deleted", actionTitle: "Undo", action: store.undoDelete)
        } else if loginItem.changeFailed {
            bar(
                "Couldn’t change launch at login.", actionTitle: "Open Settings",
                action: loginItem.openSystemSettings)
        }
    }

    private func bar(
        _ message: LocalizedStringKey, actionTitle: LocalizedStringKey, action: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 0) {
            Divider()
            HStack {
                Text(message)
                    .foregroundStyle(.secondary)
                Spacer()
                Button(actionTitle, action: action)
                    .buttonStyle(.link)
            }
            .font(.callout)
            .padding(.horizontal, 16)
            .frame(height: 36)
        }
    }
}
