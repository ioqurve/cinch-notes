import Foundation
import Testing

@testable import CinchNotes

struct NoteTests {
    @Test(arguments: [
        ("", "New Note", "No additional text"),
        ("  \n\n ", "New Note", "No additional text"),
        ("Groceries", "Groceries", "No additional text"),
        ("Groceries\nMilk\nEggs", "Groceries", "Milk"),
        ("\n\n  Groceries  \n\n\t\n  Milk", "Groceries", "Milk"),
        ("Groceries\r\nMilk", "Groceries", "Milk"),
        ("# Groceries\n- [ ] **Oat** milk", "Groceries", "Oat milk"),
        ("## \n  - [x] Milk\n- Eggs", "Milk", "Eggs"),
        ("#tag\n2 ** 3 - 1", "#tag", "2 ** 3 - 1"),
    ])
    func summaryUsesFirstTwoNonBlankLines(text: String, title: String, preview: String) {
        #expect(Note(text: text).summary == Note.Summary(title: title, preview: preview))
    }

    @Test func summaryReadsOnlyTheStartOfLongText() {
        let note = Note(text: String(repeating: "a", count: 1_000_000))
        #expect(note.summary.title.count == 300)
    }

    @Test func listLabelDependsOnTheDay() throws {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let yesterday = try #require(calendar.date(byAdding: .day, value: -1, to: today))
        let lastWeek = try #require(calendar.date(byAdding: .day, value: -7, to: today))

        #expect(today.listLabel(today: today) == today.formatted(date: .omitted, time: .shortened))
        #expect(yesterday.listLabel(today: today) == "Yesterday")
        #expect(lastWeek.listLabel(today: today) == lastWeek.formatted(date: .numeric, time: .omitted))
    }
}
