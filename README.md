<p align="center"><img src="docs/images/icon.png" width="128" alt="Stickitty icon"></p>

<h1 align="center">Stickitty</h1>

<p align="center"><b>Sticky notes with a cat on top.</b><br>
Tick something off, and it winks at you.<br>Click its head, and the note folds away until only the cat is left, waiting on your screen.</p>

<p align="center">
  <a href="../../releases/latest"><b>Download for Mac or Windows</b></a> · Free<br>
  <sub>Mac: macOS 26 or later, Apple silicon, 1 MB · Windows: 10 or 11, one small file, beta</sub>
</p>

<p align="center">English · <a href="README.zh-TW.md">Traditional Chinese</a> · <a href="README.zh-CN.md">Simplified Chinese</a> · <a href="README.ja.md">Japanese</a></p>

<p align="center"><img src="docs/images/en/demo.gif" width="820" alt="A note with an orange cat on it. Three to-dos are typed, two are ticked off and the cat winks each time. A click on its head folds the note into a small cat head, which says there is 1 left. Another click opens it again, and then five other cats take turns"></p>

<p align="center"><sub>The notes are the app itself. The desk and the pointer around them are drawn.</sub></p>

## Six cats, looking for something to do

White, orange tabby, calico, gray, black and Siamese. Each new note brings a different one, with its own paper and its own collar. If you have a favorite, pick it in the settings and it will come every time.

![Six notes, each with a different cat: an excuse, groceries, emails, something for next week, a bedtime and a shopping list for the cat](docs/images/en/cats.png)

- **It is happy for you.** Every time you finish something, the cat winks. It is a very small celebration, and you will start writing down things you have already done just to see it.
- **It keeps your place.** Click its head and the note is gone, but the cat stays exactly where it was. Point at it, and it tells you what is on the note and how much is left.
- **It comes when you call.** Press **⌃⌥N** in any app and a new cat turns up next to the pointer, ready to be written on. **Esc**, and you are back where you were.
- **It knows how to hide.** **⌃⌥H** puts all of them out of sight before you share your screen, and brings them back afterward.

## Paw prints, not a slider

You can make a note see-through, to read what is behind it. You do it by walking: more paws, easier to see. Fewer paws, and the cat fades into the background. The prints are the color of the cat's collar, and so are the ticks.

![The same note three times over a document: clear with all 15 paw prints, half see-through with 8, and faint with 2](docs/images/en/paws.png)

## Underneath the cat, a good sticky note

- **To-dos without fuss.** Press **⇧⌘L** and the line gets a circle. Return starts the next one. Finished ones fade and are crossed out.
- **It saves as you type.** Quit, restart, come back tomorrow: your notes are where you left them, folded or open.
- **Nothing is lost by accident.** Deleted notes wait in Recently Deleted for 30 days. One click brings one back.
- **Dress it up.** White paper or the color of the fur, plain or lined, any size, always on top or not.
- **Four languages.** English, Traditional Chinese, Simplified Chinese and Japanese. It follows your system, and you can change it in the settings.

## Light on its paws

- **Tiny.** About 1 MB on a Mac, and a single file of 0.2 MB on Windows. While you are not using it, it does nothing at all.
- **It keeps to itself.** No account, no ads, no internet. On the Mac it does not even have permission to go online.
- **Your notes are yours.** They are small text files on your own computer, one for each note, [in a simple format](shared/note-format.md). Mac and Windows use the same one, so you can carry them across.

## What it keeps, and for how long

Your notes and settings are in one place: `~/Library/Containers/app.stickitty.Stickitty` on a Mac, `%APPDATA%\Stickitty` on Windows. There are no logs and no second copies.

A note stays until you delete it. After that it waits in Recently Deleted for 30 days and is then erased for good, even if you never close the app. If you want it gone now, empty Recently Deleted. Backups you make yourself, with Time Machine for example, keep their own copies.

To remove Stickitty completely, turn off **Open at login**, then delete the app and that folder.

## Shortcuts

| | Mac | Windows |
|---|---|---|
| New note | ⌃⌥N | Ctrl+Alt+N |
| Hide or show all | ⌃⌥H | Ctrl+Alt+H |
| Turn the line into a to-do | ⇧⌘L | Ctrl+Shift+L |
| Tick it off | click the circle, or ⇧⌘U | click the circle, or Ctrl+Shift+U |
| Fold and open | click the cat, or ⌘W | click the cat, or Ctrl+W |
| Done writing | Esc | Esc |

You can change the first two in the settings. Everything else is under the **•••** on each note.

## Install

**Mac.** Download `Stickitty-mac.zip` from [Releases](../../releases/latest), unzip it, and drag Stickitty to Applications. macOS will stop it the first time, because the app is not notarized by Apple. Go to **System Settings › Privacy & Security** and click **Open Anyway**. [Apple explains this here.](https://support.apple.com/en-us/102445)

**Windows.** Download `Stickitty.exe`, put it wherever you like, and open it. There is nothing to install. Windows may warn you, because the file is not signed: click **More info**, then **Run anyway**. You need Windows 10 version 1903 or later, or Windows 11.

To have your cats back after a restart, turn on **Open at login** in the settings.

## Good to know

- **The Windows version is a beta.** Its rules, typing and saving pass the same tests as on the Mac, but they ran in a Windows environment on a Mac and not on a real PC. Typing Chinese and Japanese is still untested there. If something is off, please [open an issue](../../issues).
- It holds text and to-dos. There are no pictures, no reminders, no sync and no phone version.

## The name

**Stickitty** is *sticky* plus *kitty*. Cats sit down on whatever you are working on anyway. These ones at least hold your notes.

There is another cat in the family: [Caterpret](https://github.com/nanallente57-rgb/Caterpret) reads formulas, translates your screen and gives films subtitles.

## Build from source

```bash
zsh mac/build.sh --install
```

You need the Xcode Command Line Tools, not Xcode. The Windows version, the tests and the pictures on this page are explained in [docs/building.md](docs/building.md).

## License

[MIT](LICENSE)
