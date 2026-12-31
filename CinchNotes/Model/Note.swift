import Foundation
import SwiftData

@Model
final class Note {
    var text: String
    var createdAt: Date
    var modifiedAt: Date

    init(text: String = "", createdAt: Date = .now, modifiedAt: Date = .now) {
        self.text = text
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
    }
}

extension Note {
    struct Summary: Equatable {
        var title: String
        var preview: String
    }

    /// The first two non-blank lines, without Markdown symbols. Reads only the start of the text, so long
    /// notes stay cheap to list.
    var summary: Summary {
        let lines =
            text
            .drop(while: \.isWhitespace)
            .prefix(300)
            .split(whereSeparator: \.isNewline)
            .map { Markdown.plainText(of: String($0)).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        return Summary(
            title: lines.first ?? "New Note",
            preview: lines.dropFirst().first ?? "No additional text"
        )
    }

    var isBlank: Bool {
        text.allSatisfy(\.isWhitespace)
    }
}
