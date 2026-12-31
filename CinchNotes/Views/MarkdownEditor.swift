import AppKit
import SwiftUI

/// A text editor that styles Markdown in place. It reads `text` only when it appears, and from then on
/// reports every edit to `onChange`.
struct MarkdownEditor: NSViewRepresentable {
    let text: String
    let onChange: (String) -> Void
    let onExit: () -> Void

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = MarkdownTextView.scrollableTextView()
        scrollView.drawsBackground = false
        if let textView = scrollView.documentView as? MarkdownTextView {
            textView.setUp(text: text)
            textView.onChange = onChange
            textView.onExit = onExit
        }
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {}
}

final class MarkdownTextView: NSTextView, NSTextStorageDelegate {
    var onChange: ((String) -> Void)?
    var onExit: (() -> Void)?

    /// What has been edited since the last styling.
    private var editedRange: NSRange?
    /// Its own, so that undo can't reach into a note that has been closed.
    private let ownUndoManager = UndoManager()

    override var undoManager: UndoManager? { ownUndoManager }

    func setUp(text: String) {
        allowsUndo = true
        usesFindBar = true
        isIncrementalSearchingEnabled = true
        drawsBackground = false
        setAccessibilityLabel(String(localized: "Note"))
        string = text
        if let textStorage {
            Markdown.style(textStorage, in: NSRange(location: 0, length: textStorage.length))
            textStorage.delegate = self
        }
        typingAttributes = Markdown.bodyAttributes
        setSelectedRange(NSRange(location: 0, length: 0))
        // Undo and redo change the text without calling `didChangeText`.
        for name in [Notification.Name.NSUndoManagerDidUndoChange, .NSUndoManagerDidRedoChange] {
            NotificationCenter.default.addObserver(
                self, selector: #selector(textChanged), name: name, object: ownUndoManager)
        }
    }

    // MARK: - Styling

    func textStorage(
        _ textStorage: NSTextStorage, didProcessEditing editedMask: NSTextStorageEditActions,
        range: NSRange, changeInLength delta: Int
    ) {
        guard editedMask.contains(.editedCharacters) else { return }
        guard let previous = editedRange else {
            editedRange = range
            return
        }
        let start = min(previous.location, range.location)
        let end = min(max(previous.upperBound + max(delta, 0), range.upperBound), textStorage.length)
        editedRange = NSRange(location: start, length: end - start)
    }

    override func didChangeText() {
        super.didChangeText()
        textChanged()
    }

    @objc private func textChanged() {
        styleEditedLines()
        onChange?(string)
    }

    private func styleEditedLines() {
        // Restyling would remove the underline from text that an input method is still composing.
        guard !hasMarkedText(), let textStorage, let range = editedRange else { return }
        editedRange = nil
        // One character more, because splitting a line also changes the line after the split.
        let end = min(range.upperBound + 1, textStorage.length)
        Markdown.style(textStorage, in: NSRange(location: range.location, length: end - range.location))
        typingAttributes = Markdown.bodyAttributes
    }

    // MARK: - Lists

    /// Continues a list on the next line, or ends it if the current item is empty.
    override func insertNewline(_ sender: Any?) {
        let selection = selectedRange()
        guard let item = Markdown.listItem(at: selection.location, in: string),
            selection.location >= item.marker.upperBound
        else {
            super.insertNewline(sender)
            return
        }
        breakUndoCoalescing()
        if item.isEmpty, selection.length == 0 {
            insertText("", replacementRange: item.marker)
        } else {
            insertText("\n" + item.nextMarker, replacementRange: selection)
        }
        breakUndoCoalescing()
    }

    // MARK: - Checkboxes

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        guard let item = listItem(withCheckboxAt: point) else {
            super.mouseDown(with: event)
            return
        }
        window?.makeFirstResponder(self)
        toggleCheckbox(of: item)
    }

    private func listItem(withCheckboxAt point: NSPoint) -> Markdown.ListItem? {
        let location = characterIndexForInsertion(at: point)
        guard let window, let item = Markdown.listItem(at: location, in: string),
            let checkbox = item.checkbox
        else { return nil }
        let frame = window.convertFromScreen(firstRect(forCharacterRange: checkbox, actualRange: nil))
        return convert(frame, from: nil).contains(point) ? item : nil
    }

    func toggleCheckbox(of item: Markdown.ListItem) {
        guard let checkbox = item.checkbox else { return }
        let mark = NSRange(location: checkbox.location + 1, length: 1)
        let replacement = item.isDone ? " " : "x"
        let selection = selectedRanges
        breakUndoCoalescing()
        guard shouldChangeText(in: mark, replacementString: replacement) else { return }
        textStorage?.replaceCharacters(in: mark, with: replacement)
        didChangeText()
        breakUndoCoalescing()
        selectedRanges = selection
    }

    // MARK: - Undo

    // The Undo and Redo menu items would otherwise reach the window, which only knows its own undo manager.

    @objc func undo(_ sender: Any?) {
        ownUndoManager.undo()
    }

    @objc func redo(_ sender: Any?) {
        ownUndoManager.redo()
    }

    override func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        switch menuItem.action {
        case #selector(undo):
            menuItem.title = ownUndoManager.undoMenuItemTitle
            return ownUndoManager.canUndo
        case #selector(redo):
            menuItem.title = ownUndoManager.redoMenuItemTitle
            return ownUndoManager.canRedo
        default:
            return super.validateMenuItem(menuItem)
        }
    }

    // MARK: - Keyboard

    override func cancelOperation(_ sender: Any?) {
        onExit?()
    }
}
