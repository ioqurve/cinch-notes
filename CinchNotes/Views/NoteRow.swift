import SwiftUI

struct NoteRow: View {
    let note: Note
    let today: Date

    var body: some View {
        let summary = note.summary
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline) {
                Text(summary.title)
                    .fontWeight(.medium)
                Spacer()
                // Plain text: SwiftUI's self-updating date styles would wake the CPU on a timer.
                Text(note.modifiedAt.listLabel(today: today))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .layoutPriority(1)
            }
            Text(summary.preview)
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .padding(.vertical, 4)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

extension Date {
    /// The time for today, "Yesterday" for the day before, and the date for anything else.
    func listLabel(today: Date, calendar: Calendar = .current) -> String {
        let day = calendar.startOfDay(for: self)
        if day >= today {
            return formatted(date: .omitted, time: .shortened)
        }
        if day == calendar.date(byAdding: .day, value: -1, to: today) {
            return String(localized: "Yesterday")
        }
        return formatted(date: .numeric, time: .omitted)
    }
}
