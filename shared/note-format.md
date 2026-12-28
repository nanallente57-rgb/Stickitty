# Note files

One JSON file per note, named `<id>.json`, UTF-8. The Mac and Windows apps read and write the same format, so you can copy the files from one to the other.

| Field | Meaning |
|---|---|
| `id` | Same as the file name (lowercase UUID) |
| `text` | Plain text, lines separated by `\n`. A line starting with `☐` or `☑` is a to-do, with no space after the mark |
| `cat` | `white` `orange` `calico` `grey` `black` `siamese` |
| `look` | `card` for a white sheet, `fur` for the cat's color all over |
| `lines` | Dashed lines on or off |
| `alpha` | Opacity, 0.3 to 1 |
| `top` | Stay on top of other windows |
| `folded` | Folded into a cat head |
| `x` `y` | Top-left corner, measured from the top-left of the main screen |
| `w` `h` | Size when open, also while folded |
| `made` `changed` | ISO 8601 times, such as `2026-12-28T15:04:05Z` |
| `gone` | When it was deleted. Missing means the note is still up |

Missing fields use their defaults. Files that cannot be read are left alone.

- Mac: `~/Library/Containers/app.stickitty.Stickitty/Data/Library/Application Support/Stickitty/Notes/`
- Windows: `%APPDATA%\Stickitty\Notes\`
