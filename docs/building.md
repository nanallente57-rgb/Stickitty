# Building Stickitty

Two native apps that share their rules, their cats and their words. Nothing is downloaded.

## Mac

```bash
zsh mac/build.sh
```

The app ends up in `mac/build.noindex`. Add `--install` to put it in `/Applications`; quit Stickitty first. You need the Xcode Command Line Tools. The build is signed with a local certificate if there is one, and ad hoc if not.

## Windows

On Windows, in PowerShell, with Visual Studio or its Build Tools and the .NET Framework 4.8 targeting pack:

```powershell
./windows/build.ps1
```

This writes `windows/build/Stickitty.exe`. The fonts in `windows/fonts` go into the program as they are; nothing is installed on the PC. The file people download is made this way, on GitHub's Windows machines, by `.github/workflows/windows.yml`. The same run tests it.

While working on a Mac, `zsh windows/build.sh` makes a quick build with the C# compiler that comes with CrossOver. Use it only for testing: the .NET files in CrossOver are arranged a little differently, so a program built with them may not start on a real PC. The first run creates a CrossOver bottle called `stickitty-test` (about 300 MB). You can delete it at any time; the next build makes a new one.

## Cats and words

- The cats are drawn in `mac/Sources/Cat.swift` and the pins in `mac/Sources/Pins.swift`. After changing them, run `zsh shared/export.sh`, so the Windows version gets the same shapes.
- The interface text is in `shared/words.json`: Traditional Chinese, Simplified Chinese, English, Japanese, in this order. To check that nothing is missing, run `python3 tests/words.py`.

## Tests

- `zsh tests/run.sh`: the Mac app. It needs the keyboard, so it waits until you have not typed for 8 seconds, and starts over if you do.
- `zsh tests/run.sh ime`: typing with the real Pinyin input method, which is switched on for a few seconds.
- `zsh tests/windows.sh`: the Windows app, in the CrossOver bottle, without showing anything, together with a few thousand saves to see that nothing keeps growing. Add `show` to save pictures of every language to `windows/build/看`. The bottle cannot show crossed-out text or paste pictures, and has no Chinese or Japanese input method.
- `tests/windows.ps1`: the Windows app on real Windows. It uses the mouse and the keyboard and clears the notes, so it only runs on GitHub's machines.

Every push that touches more than documents, pictures or the Mac app is built and tested on Windows Server 2022 and 2025. When a tag such as `v1.1` is pushed and both pass, the `Stickitty.exe` they tested is added to the draft release with that name.

## The pictures in the README

The test build works its own notes outside the screen and takes a picture every 0.08 seconds. One run for each language:

```bash
SELFTEST=1 zsh mac/build.sh
```

```bash
open -g -n -W --env STEP=film mac/build.test.noindex/Stickitty.app --args -lang en
```

The frames are saved in `~/Library/Containers/app.stickitty.Stickitty.test/Data/tmp/pics`. In the folder above `pics`, `docs/tools/gif.py en demo.gif` turns them into the GIF. It needs Python with Pillow.

## Folders

| | |
|---|---|
| `mac/Sources` | Swift. `Sheet` is a note, `Page` the text in it, `Pens` the bar for bold and highlighters, `Fonts` the fonts, `Photo` the pictures, `Lines` the groups of cat heads, `Options` its menu, `StatusPanel` the panel in the menu bar, `Rules` the to-dos, styles, sizes, pictures and snapping, `Store` the files, `Cat` the cats |
| `windows` | C#, with the same names, except that `Teams` is `Lines` and `Faces` is `Fonts`. `Flyout` has the menus and the panel, `Native` whatever has to be asked of Windows directly |
| `shared` | The 134 rule cases, the shapes of the cats, the words, the note format |
| `icon` | The icon. `zsh icon/make.sh` draws it and makes both formats |
| `tests` | Tests, and the code that makes the README pictures |
