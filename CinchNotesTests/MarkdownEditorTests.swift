import AppKit
import Testing

@testable import CinchNotes

/// Drives the real text view in a window that is never shown.
@MainActor
final class MarkdownEditorTests {
    private let window = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 298, height: 376), styleMask: .borderless, backing: .buffered,
        defer: false)
    private var reported: [String] = []

    private func makeEditor(_ text: String, cursor: Int? = nil) throws -> MarkdownTextView {
        let scrollView = MarkdownTextView.scrollableTextView()
        let editor = try #require(scrollView.documentView as? MarkdownTextView)
        editor.setUp(text: text)
        editor.onChange = { [weak self] in self?.reported.append($0) }
        window.isReleasedWhenClosed = false
        window.contentView = scrollView
        scrollView.layoutSubtreeIfNeeded()
        editor.setSelectedRange(NSRange(location: cursor ?? text.utf16.count, length: 0))
        return editor
    }

    private func type(_ text: String, in editor: MarkdownTextView) {
        for character in text {
            editor.insertText(String(character), replacementRange: editor.selectedRange())
        }
    }

    /// In the app, an undo step ends with each pass of the run loop. A test runs in a single pass.
    private func startNewUndoStep(in editor: MarkdownTextView) {
        editor.undoManager?.endUndoGrouping()
        editor.undoManager?.beginUndoGrouping()
    }

    private func font(of text: String, in editor: MarkdownTextView) throws -> NSFont {
        let range = (editor.string as NSString).range(of: text)
        try #require(range.location != NSNotFound)
        return try #require(
            editor.textStorage?.attribute(.font, at: range.location, effectiveRange: nil) as? NSFont)
    }

    private func color(of text: String, in editor: MarkdownTextView) throws -> NSColor {
        let range = (editor.string as NSString).range(of: text)
        try #require(range.location != NSNotFound)
        return try #require(
            editor.textStorage?.attribute(.foregroundColor, at: range.location, effectiveRange: nil)
                as? NSColor)
    }

    private func isBold(_ font: NSFont) -> Bool {
        font.fontDescriptor.symbolicTraits.contains(.bold)
    }

    // MARK: - Styling

    @Test func openingANoteStylesIt() throws {
        let editor = try makeEditor("# Title\nBuy **milk** today")
        #expect(try font(of: "Title", in: editor).pointSize > font(of: "Buy", in: editor).pointSize)
        #expect(try isBold(font(of: "milk", in: editor)))
        #expect(try !isBold(font(of: "today", in: editor)))
        #expect(try color(of: "**", in: editor) == .tertiaryLabelColor)
        #expect(reported.isEmpty)
    }

    @Test func typingStylesTheLineAndKeepsTheText() throws {
        let editor = try makeEditor("")
        type("Buy **milk** today", in: editor)
        #expect(try isBold(font(of: "milk", in: editor)))
        #expect(try !isBold(font(of: "today", in: editor)))
        #expect(reported.last == "Buy **milk** today")
    }

    @Test func removingASymbolRemovesTheStyle() throws {
        let editor = try makeEditor("# Title", cursor: 1)
        editor.deleteBackward(nil)
        #expect(editor.string == " Title")
        #expect(try !isBold(font(of: "Title", in: editor)))
    }

    @Test func splittingAHeadingRestylesBothLines() throws {
        let editor = try makeEditor("# One two", cursor: 6)
        editor.insertNewline(nil)
        #expect(editor.string == "# One \ntwo")
        #expect(try isBold(font(of: "One", in: editor)))
        #expect(try !isBold(font(of: "two", in: editor)))
    }

    @Test(arguments: ["#tag", "#### Four", "2 ** 3 ** 4", "** a **", "****", "-5 degrees"])
    func otherTextStaysPlain(text: String) throws {
        let storage = try #require(makeEditor(text).textStorage)
        var range = NSRange()
        let font = storage.attribute(.font, at: 0, effectiveRange: &range) as? NSFont
        #expect(font == Markdown.bodyAttributes[.font] as? NSFont)
        #expect(range.length == storage.length)
    }

    // MARK: - Lists

    @Test(arguments: [
        ("- Milk", "- Milk\n- "),
        ("  - Milk", "  - Milk\n  - "),
        ("- [ ] Milk", "- [ ] Milk\n- [ ] "),
        ("- [x] Milk", "- [x] Milk\n- [ ] "),
        ("Milk", "Milk\n"),
        ("- Milk\n- ", "- Milk\n"),
        ("- [ ] Milk\n- [ ] ", "- [ ] Milk\n"),
    ])
    func returnContinuesOrEndsAList(text: String, expected: String) throws {
        let editor = try makeEditor(text)
        editor.insertNewline(nil)
        #expect(editor.string == expected)
        #expect(editor.selectedRange() == NSRange(location: expected.utf16.count, length: 0))
        #expect(reported.last == expected)
    }

    @Test func returnBeforeAnItemOnlyMovesItDown() throws {
        let editor = try makeEditor("- Milk", cursor: 0)
        editor.insertNewline(nil)
        #expect(editor.string == "\n- Milk")
    }

    @Test func undoRemovesOnlyTheContinuedItem() throws {
        let editor = try makeEditor("")
        type("- Milk", in: editor)
        startNewUndoStep(in: editor)
        editor.insertNewline(nil)
        editor.undoManager?.undo()
        #expect(editor.string == "- Milk")
        #expect(reported.last == "- Milk")
    }

    // MARK: - Checkboxes

    private func click(_ text: String, in editor: MarkdownTextView) throws {
        let range = (editor.string as NSString).range(of: text)
        let frame = window.convertFromScreen(editor.firstRect(forCharacterRange: range, actualRange: nil))
        let event = try #require(
            NSEvent.mouseEvent(
                with: .leftMouseDown, location: NSPoint(x: frame.midX, y: frame.midY), modifierFlags: [],
                timestamp: 0, windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1,
                pressure: 1))
        editor.mouseDown(with: event)
    }

    @Test func clickingACheckboxTogglesIt() throws {
        let editor = try makeEditor("Shop\n- [ ] Milk\n- [ ] Eggs", cursor: 2)
        try click("[ ]", in: editor)
        #expect(editor.string == "Shop\n- [x] Milk\n- [ ] Eggs")
        #expect(reported.last == editor.string)
        #expect(editor.selectedRange() == NSRange(location: 2, length: 0))
        #expect(try color(of: "Milk", in: editor) == .secondaryLabelColor)
        #expect(try color(of: "Eggs", in: editor) == .textColor)

        try click("[x]", in: editor)
        #expect(editor.string == "Shop\n- [ ] Milk\n- [ ] Eggs")
        #expect(try color(of: "Milk", in: editor) == .textColor)
    }

    @Test func undoUnticksACheckbox() throws {
        let editor = try makeEditor("- [ ] Milk")
        try click("[ ]", in: editor)
        #expect(editor.string == "- [x] Milk")
        editor.undoManager?.undo()
        #expect(editor.string == "- [ ] Milk")
        #expect(reported.last == "- [ ] Milk")
        #expect(try color(of: "Milk", in: editor) == .textColor)

        editor.undoManager?.redo()
        #expect(reported.last == "- [x] Milk")
        #expect(try color(of: "Milk", in: editor) == .secondaryLabelColor)
    }

    @Test func menuItemsUndoAndRedo() throws {
        let editor = try makeEditor("- [ ] Milk")
        window.makeFirstResponder(editor)
        let undo = NSMenuItem(title: "", action: Selector(("undo:")), keyEquivalent: "")
        let redo = NSMenuItem(title: "", action: Selector(("redo:")), keyEquivalent: "")
        #expect(!editor.validateMenuItem(undo))

        try click("[ ]", in: editor)
        #expect(editor.validateMenuItem(undo))
        #expect(!editor.validateMenuItem(redo))
        // How a menu item reaches the window's contents.
        window.firstResponder?.tryToPerform(try #require(undo.action), with: undo)
        #expect(editor.string == "- [ ] Milk")
        #expect(editor.validateMenuItem(redo))
        window.firstResponder?.tryToPerform(try #require(redo.action), with: redo)
        #expect(editor.string == "- [x] Milk")
    }

    @Test func escapeLeavesTheNote() throws {
        let editor = try makeEditor("Hello")
        var exits = 0
        editor.onExit = { exits += 1 }
        editor.doCommand(by: #selector(NSResponder.cancelOperation(_:)))
        #expect(exits == 1)
    }
}
