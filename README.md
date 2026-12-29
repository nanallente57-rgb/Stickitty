<img src="docs/images/icon.png" width="96" alt="">

# Stickitty

English | [Traditional Chinese](README.zh-TW.md) | [Simplified Chinese](README.zh-CN.md) | [Japanese](README.ja.md)

Hi, I'm your note cat. I live in Stickitty, a sticky notes app for Mac and Windows.

You'll find me in the top left corner of every note. You can type in it, make to-do lists, highlight words and paste pictures. When you check something off, I wink. Click my head and the whole note collapses to just me.

I don't go online. What you write stays on your computer.

https://github.com/user-attachments/assets/90389123-c642-465b-95d8-da612eb4753d

<sub>48 seconds, with music. Click the speaker to turn on the sound. The video and the pictures below show the Mac version. The notes are real; the desktop behind them, the pointer and the photos are drawn.</sub>

The Mac version requires macOS 26 or later and Apple silicon, and is a 0.8 MB download. The Windows version requires Windows 10 (1903 or later) or 11, and is a single 15 MB file. Both are free.

## Install

### Mac

Download `Stickitty-mac.zip` from the [latest release](../../releases/latest), unzip it and move Stickitty to Applications. macOS will block it the first time. Go to System Settings › Privacy & Security and click Open Anyway ([Apple's instructions](https://support.apple.com/102445)).

### Windows

Download `Stickitty.exe` from the [latest release](../../releases/latest), put it anywhere and open it. There is nothing to install. If Windows shows a warning, click More info, then Run anyway.

## Usage

### Writing a note

Press ⌃⌥N (Ctrl+Alt+N on Windows) and a note appears next to the pointer, ready for typing. It is saved as you type. The cat head at the top right of a note also adds one, right beside it.

The list button at the top right turns the line into a to-do. Return starts the next one, and clicking the circle checks it off. Finished ones fade and get crossed out, the cat winks, and the top right corner shows how many are left.

![An orange cat note: three to-dos are typed, two are checked, the note collapses to the cat's head and opens again, and then the other five cats appear](docs/images/en/demo.gif)

To leave a few lines blank, click the line you want and type there.

### Highlighting and fonts

Select some words with the mouse and a small bar appears, with bold, italic, strikethrough, four highlighters and four underlines. Click the same one again to remove it.

![Some words are selected, with the bar above them; the note beside it uses a handwritten font in a bigger size](docs/images/en/pens.png)

The font and the size are under … at the top right. A bigger paw print means bigger text. Which fonts you can choose depends on the language. To change every note at once, use Settings.

### Pictures

Drag a picture into a note, or copy it and paste. It is pinned under that line of text, and the text below moves down. Drag the bottom right corner to resize it, or double-click to make it as wide as the note.

![A photo held by a cat-shaped paper clip, and a photo with its pushpin off, placed in the middle of the note](docs/images/en/photo.png)

There are seven kinds of pin, and pictures take turns with them: a paw, a fish bone, a pushpin with a bell, a cat-shaped paper clip, a paper clip with a paw, paper tape and a cat’s foot. Click the pin to take it off. The picture can then go anywhere on the note and no longer takes up lines. Click again to pin it back.

The copy button at the top right copies the whole note, text and pictures together.

### Collapsing

Click the cat at the top left to collapse the note to just its head, and click it again to open it. While it's collapsed, hover to see the title and how many to-dos are left.

Drag one head next to another and they snap together, in a row, a column or an L. Dragging any of them moves the whole group. Hold Shift while dragging to take one out.

![A cat's head with a label that says "Groceries, 2 left", and heads in a row, a column and an L](docs/images/en/heads.png)

⌃⌥L, or Ctrl+Alt+L on Windows, collapses every note and lines them all up. Press it again to put everything back where it was. In Settings you can choose a row or a column, or turn the snapping off.

### Cats and paper

There are six cats: white, orange, calico, gray, black and Siamese. Each makes its own face when you move the pointer over the note. Every new note gets a different cat, or you can pick one in Settings to use every time.

The paper can be white or the color of the cat's fur, with or without dashed lines. Both the cat and the paper are under … at the top right. Drag an edge to resize a note.

![Six notes with six different cats](docs/images/en/cats.png)

### Opacity

The long cat under … is a slider. Pull its tail to the right: the longer the cat, the more solid the note. The option to keep a note on top of other windows is in the same menu.

![The same note over a document, fainter from left to right](docs/images/en/paws.png)

### The cat icon

Find a Note, Recently Deleted, Settings and Quit are under the cat icon. On a Mac it's in the menu bar. On Windows it's at the right end of the taskbar; if you don't see it, click the arrow there.

Deleted notes stay in Recently Deleted for 30 days. Click one to get it back.

To have your notes come back after a restart, turn on Open at login in Settings. The interface is in English, Traditional Chinese, Simplified Chinese and Japanese, and follows your system language unless you change it.

### Shortcuts

| | Mac | Windows |
|---|---|---|
| New note | ⌃⌥N | Ctrl+Alt+N |
| Hide or show all notes | ⌃⌥H | Ctrl+Alt+H |
| Collapse all notes and line them up, or put them back | ⌃⌥L | Ctrl+Alt+L |
| Turn the line into a to-do | ⇧⌘L | Ctrl+Shift+L |
| Check it off | ⇧⌘U | Ctrl+Shift+U |
| Collapse or open a note | ⌘W | Ctrl+W |
| Bold, italic, underline | ⌘B, ⌘I, ⌘U | Ctrl+B, Ctrl+I, Ctrl+U |
| Strikethrough, highlight | ⇧⌘X, ⇧⌘H | Ctrl+Shift+X, Ctrl+Shift+H |
| Bigger or smaller text, or back to normal | ⌘+, ⌘−, ⌘0 | Ctrl++, Ctrl+−, Ctrl+0 |
| Finish and go back to the app you were in | Esc | Esc |

The first three work in any app, and you can change them in Settings.

## Privacy

Stickitty doesn't connect to the internet or keep a usage log. The Mac version is sandboxed and has no network permission.

Notes are saved as you type. Each one is a small text file with its pictures next to it, kept in the same folder as your settings: `~/Library/Containers/app.stickitty.Stickitty` on a Mac, `%APPDATA%\Stickitty` on Windows. Both versions use the same [file format](shared/note-format.md), so you can copy notes from one to the other.

For a picture, Stickitty saves its own smaller copy, without the place and time the photo was taken. Your original file is not changed.

After 30 days, deleted notes are erased for good, pictures included. Use Empty to erase them right away. Backups such as Time Machine may still have a copy.

To uninstall, turn off Open at login, then delete the app and the folder above.

## Not fully tested

The Windows version was tested on a Windows 11 PC and on GitHub's Windows Server 2022 and 2025 machines. To-dos, Chinese and Japanese input methods, saving, collapsing and reopening all work. It hasn't been run on Windows 10 yet, and multiple displays are untested on both systems. Please open an [issue](../../issues) if something breaks.

## Building

```bash
zsh mac/build.sh
```

You need the Xcode Command Line Tools. Building the Windows version, the tests and a list of the source files are in [docs/building.md](docs/building.md).

## License

[MIT](LICENSE)

The Windows version includes three fonts, [Huninn](https://github.com/justfont/Huninn), [Iansui](https://github.com/ButTaiwan/iansui) and [ZCOOL KuaiLe](https://github.com/googlefonts/zcool-kuaile), under the SIL Open Font License. The license texts are in [windows/fonts](windows/fonts).

---

I also made [Nyanshot](https://github.com/nanallente57-rgb/Nyanshot), a screenshot and screen recording app for the Mac. Each capture waits in the corner of the screen in a cat-shaped frame.
