# Cinch Notes

Quick notes in the macOS menu bar. Click the icon, type, click away. Everything is saved on your Mac as you write.

<img src="docs/screenshot.png" width="320" alt="The Cinch Notes window, showing a list of notes">

- No Dock icon, no account and no network access
- Saves within about a second of typing, and again when you close the window or quit
- Markdown styled as you type: headings, bold, lists and checkboxes you can click
- Undo for deleted notes, until you open another note or close the window
- Optional launch at login, in the settings menu

## Markdown

| Type | To get |
| --- | --- |
| `# `, `## ` or `### ` | A heading |
| `**text**` | Bold |
| `- ` | A list item |
| `- [ ] ` | A checkbox. Click it to tick it |

The symbols stay visible but faint, and notes are saved as the plain text you typed. In a list, ↩ starts the next item, and ↩ on an empty item ends the list.

## Shortcuts

| Keys | Action |
| --- | --- |
| ⌘N | New note |
| ↑ ↓, then ↩ | Choose and open a note |
| ⌘⌫ | Delete the open note |
| ⌫ | Delete the selected note |
| esc | Back to the list, then close the window |
| ⌘Q | Quit, while the window is open |

## Build

You need macOS 26 or later and Xcode. The project was built with Xcode 27.3 and has no dependencies.

```sh
git clone https://github.com/ioqurve/cinch-notes.git
cd cinch-notes
open CinchNotes.xcodeproj
```

Press ⌘R to run it. The project signs the app to run locally, so you don't need a developer account. Move the app to `/Applications` before you turn on launch at login, because macOS remembers where the app was.

To run the tests or check the formatting:

```sh
xcodebuild test -project CinchNotes.xcodeproj -scheme CinchNotes -destination 'platform=macOS'
xcrun swift-format lint --strict --recursive CinchNotes CinchNotesTests
```

## How it stays light

- **Nothing loads until the first click.** Launching the app adds the icon and nothing else. The database opens with the window.
- **Nothing runs when idle.** There are no timers. A save is scheduled only after an edit, and at most once a second.
- **Only the edited lines are restyled.** A whole note is styled once, when you open it. There is no Markdown library or web view.
- **Dates are plain text.** SwiftUI's self-updating date labels would wake the CPU while the window is open.

Memory, measured with a Release build on macOS 27.2 and Apple silicon:

| State | Memory |
| --- | --- |
| Launched, not opened yet | 16 MB |
| Used and closed, a few notes | 33 MB |
| Used and closed, 2,000 notes | 57 MB |

With the window closed, the app used about 1 ms of CPU time and woke up 2 or 3 times in 20 seconds.

## Code

| Path | Contents |
| --- | --- |
| `CinchNotes/Model` | `Note`, and `NoteStore`, the only place that changes or saves notes |
| `CinchNotes/Views` | The window, list, editor and settings menu |
| `CinchNotes/Support` | Markdown, launch at login and logging |
| `CinchNotesTests` | Tests that save to a real store and read it back |

The app is sandboxed. Notes are stored in `~/Library/Containers/com.ioqurve.cinch-notes`.

## Project logo

`.deck/logo.png` is what Deck, our project dashboard, shows for this project. It is a copy of
the app icon, `CinchNotes/AppIcon.icon`.
When the app icon changes, update `.deck/logo.png` in the same change: export it from Icon Composer as a square PNG, 512 by 512 pixels.

## License

Cinch Notes is free to use, change and share, including at work. You may not sell it, or sell a product or service whose value comes entirely or substantially from it.

The full terms are in [LICENSE](LICENSE): the MIT License with the Commons Clause. That makes it source-available rather than open source.
