<img src="docs/images/icon.png" width="96" alt="">

# Stickitty

English | [Traditional Chinese](README.zh-TW.md) | [Simplified Chinese](README.zh-CN.md) | [Japanese](README.ja.md)

Sticky notes for the Mac and Windows desktop. Each note has a cat in the top left corner, and it winks when you check off a to-do.

![An orange cat note: three to-dos are typed, two are checked, the note collapses to the cat's head and opens again, and then the other five cats appear](docs/images/en/demo.gif)

The pictures were taken with the Mac version. The notes are real; the desktop behind them and the pointer are drawn.

The Mac version requires macOS 26 or later and Apple silicon, and is a 0.6 MB download. The Windows version requires Windows 10 (1903 or later) or 11, and is a single 0.2 MB file. Both are free.

It holds text and to-dos. There are no pictures, reminders or sync, and there is no phone version.

## Install

### Mac

Download `Stickitty-mac.zip` from the [latest release](../../releases/latest), unzip it and move Stickitty to Applications. macOS will block it the first time. Go to System Settings › Privacy & Security and click Open Anyway ([Apple's instructions](https://support.apple.com/102445)).

### Windows

Download `Stickitty.exe` from the [latest release](../../releases/latest), put it anywhere and open it. There is nothing to install. If Windows shows a warning, click More info, then Run anyway.

## Usage

| | Mac | Windows |
|---|---|---|
| New note | ⌃⌥N | Ctrl+Alt+N |
| Hide or show all notes | ⌃⌥H | Ctrl+Alt+H |
| Turn the line into a to-do | ⇧⌘L | Ctrl+Shift+L |
| Check it off | Click the circle, or ⇧⌘U | Click the circle, or Ctrl+Shift+U |
| Collapse or open a note | Click the cat's head, or ⌘W | Click the cat's head, or Ctrl+W |
| Finish and go back to the app you were in | Esc | Esc |

The first two work in any app, and you can change them in Settings. A new note appears next to the pointer, ready for typing.

Settings, Recently Deleted and Quit are under the cat icon. On a Mac it's in the menu bar. On Windows it's at the right end of the taskbar; if you don't see it, click the arrow there.

To have your notes come back after a restart, turn on Open at login in Settings.

The interface is in English, Traditional Chinese, Simplified Chinese and Japanese, and follows your system language unless you change it.

### To-dos

Return starts the next one. Finished ones fade and get crossed out, and the top right corner shows how many are left.

### Collapsing

Click the cat's head to collapse the note to just the head, and click it again to open it. While it's collapsed, hover to see the title and how many to-dos are left.

### Cats and paper

There are six cats: white, orange, calico, gray, black and Siamese. Each new note gets a different one, or you can pick one in Settings to use every time. The paper can be white or the color of the cat's fur, with or without dashed lines. Drag an edge to resize a note.

![Six notes with six different cats](docs/images/en/cats.png)

### Opacity

Click … at the top right for a row of paw prints. The more prints, the more solid the note. The option to keep a note on top of other windows is in the same menu.

![The same note over a document, fainter from left to right](docs/images/en/paws.png)

### Deleted notes

Click the cat icon to find them in Recently Deleted, where they stay for 30 days. Click one to get it back.

## Privacy

Stickitty doesn't connect to the internet or keep a usage log. The Mac version is sandboxed and has no network permission.

Notes are saved as you type. Each one is a small text file, kept in the same folder as your settings: `~/Library/Containers/app.stickitty.Stickitty` on a Mac, `%APPDATA%\Stickitty` on Windows. Both versions use the same [file format](shared/note-format.md), so you can copy notes from one to the other.

After 30 days, deleted notes are erased for good. Use Empty to erase them right away. Backups such as Time Machine may still have a copy.

To uninstall, turn off Open at login, then delete the app and the folder above.

## Not fully tested

The Windows version has only been tested on GitHub's Windows machines (Windows Server 2022 and 2025), where to-dos, typing, saving, collapsing and reopening all work. It hasn't been run on an ordinary Windows 10 or 11 PC yet, and I haven't tried Chinese and Japanese input methods or the blurred menus on Windows. Multiple displays are untested on both systems. Please open an [issue](../../issues) if something breaks.

## Building

```bash
zsh mac/build.sh
```

You need the Xcode Command Line Tools. Building the Windows version, the tests and a list of the source files are in [docs/building.md](docs/building.md).

## License

[MIT](LICENSE)

---

I also made [Caterpret](https://github.com/nanallente57-rgb/Caterpret), which reads formulas and translates what's on your screen.
