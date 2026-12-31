import AppKit

/// The small part of Markdown that notes understand: headings, bold, lists and checkboxes.
///
/// Notes stay plain text. This only finds the symbols, so that the editor can style them in place and the
/// list can leave them out.
nonisolated enum Markdown {
    // Built on first use, so launching the app doesn't pay for them.
    private static let heading = pattern(#"^(#{1,3} )(.*)$"#)
    private static let listItem = pattern(#"^([ \t]*)(- )(?:(\[[ xX]\]) )?(.*)$"#)
    // The length limit keeps a very long line with many unclosed symbols quick to search.
    private static let bold = pattern(#"(\*\*)(?=[^\s*])(.{1,1000}?)(?<=[^\s*])(\*\*)"#)

    private static func pattern(_ pattern: String) -> NSRegularExpression {
        do {
            return try NSRegularExpression(pattern: pattern, options: .anchorsMatchLines)
        } catch {
            preconditionFailure("Invalid pattern: \(error)")
        }
    }
}

// MARK: - Reading

nonisolated extension Markdown {
    struct ListItem: Equatable {
        /// The indentation and symbols before the item's text, such as `- [ ] `.
        var marker: NSRange
        /// The `[ ]` or `[x]`, if the item has one.
        var checkbox: NSRange?
        var isDone: Bool
        var isEmpty: Bool
        /// What the next item in the same list starts with.
        var nextMarker: String
    }

    /// The list item on the line that contains `location`, or nil if that line isn't one.
    static func listItem(at location: Int, in text: String) -> ListItem? {
        let string = text as NSString
        let line = string.lineRange(for: NSRange(location: location, length: 0))
        guard let match = listItem.firstMatch(in: text, range: line) else { return nil }
        return ListItem(match, in: string)
    }

    /// One line of text without its symbols.
    static func plainText(of line: String) -> String {
        // Most lines have no symbols, so check for them before using the patterns.
        guard line.contains("**") || line.contains("# ") || line.contains("- ") else { return line }
        var result = line
        for (pattern, template) in [(heading, "$2"), (listItem, "$4"), (bold, "$2")] {
            result = pattern.stringByReplacingMatches(
                in: result, range: NSRange(location: 0, length: result.utf16.count), withTemplate: template)
        }
        return result
    }
}

nonisolated extension Markdown.ListItem {
    fileprivate init(_ match: NSTextCheckingResult, in string: NSString) {
        let content = match.range(at: 4)
        let box = match.range(at: 3)
        marker = NSRange(location: match.range.location, length: content.location - match.range.location)
        checkbox = box.location == NSNotFound ? nil : box
        isDone = checkbox.map { string.substring(with: $0) != "[ ]" } ?? false
        isEmpty = string.substring(with: content).allSatisfy(\.isWhitespace)
        nextMarker = string.substring(with: match.range(at: 1)) + (checkbox == nil ? "- " : "- [ ] ")
    }
}

// MARK: - Styling

@MainActor
extension Markdown {
    static let bodyAttributes: [NSAttributedString.Key: Any] = [
        .font: bodyFont,
        .foregroundColor: NSColor.textColor,
    ]

    private static let bodyFont = NSFont.preferredFont(forTextStyle: .body)
    private static let boldFont = NSFont.boldSystemFont(ofSize: bodyFont.pointSize)
    // Fixed width, so ticking a checkbox doesn't move the text after it.
    private static let checkboxFont = NSFont.monospacedSystemFont(ofSize: bodyFont.pointSize, weight: .medium)
    private static let headingFonts = [NSFont.TextStyle.title2, .title3, .headline].map {
        NSFont.boldSystemFont(ofSize: NSFont.preferredFont(forTextStyle: $0).pointSize)
    }

    /// Styles the lines that `range` touches. Changes only how the text looks, never the text.
    static func style(_ storage: NSTextStorage, in range: NSRange) {
        let text = storage.string
        let lines = (text as NSString).lineRange(for: range)
        storage.beginEditing()
        defer { storage.endEditing() }
        storage.setAttributes(bodyAttributes, range: lines)

        bold.enumerateMatches(in: text, range: lines) { match, _, _ in
            guard let match else { return }
            storage.addAttribute(.font, value: boldFont, range: match.range(at: 2))
            fade(match.range(at: 1), in: storage)
            fade(match.range(at: 3), in: storage)
        }
        heading.enumerateMatches(in: text, range: lines) { match, _, _ in
            guard let match else { return }
            let symbols = match.range(at: 1)
            // The symbols are one # per level and a space.
            storage.addAttribute(.font, value: headingFonts[symbols.length - 2], range: match.range)
            fade(symbols, in: storage)
        }
        listItem.enumerateMatches(in: text, range: lines) { match, _, _ in
            guard let match else { return }
            let item = ListItem(match, in: text as NSString)
            if item.isDone {
                storage.addAttribute(
                    .foregroundColor, value: NSColor.secondaryLabelColor, range: match.range)
            }
            fade(match.range(at: 2), in: storage)
            if let checkbox = item.checkbox {
                storage.addAttributes(
                    [
                        .font: checkboxFont,
                        .foregroundColor: item.isDone ? NSColor.secondaryLabelColor : .controlAccentColor,
                        .cursor: NSCursor.pointingHand,
                    ], range: checkbox)
            }
        }
    }

    private static func fade(_ range: NSRange, in storage: NSTextStorage) {
        storage.addAttribute(.foregroundColor, value: NSColor.tertiaryLabelColor, range: range)
    }
}
