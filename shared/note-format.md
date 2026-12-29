# Note files

One JSON file per note, named `<id>.json`, UTF-8. Pictures are JPEG or PNG files next to it, named `<id>.1.jpg`, `<id>.2.png` and so on. The Mac and Windows apps read and write the same format, so you can copy the files from one to the other.

| Field | Meaning |
|---|---|
| `id` | Same as the file name (lowercase UUID) |
| `text` | Plain text, lines separated by `\n`. A line starting with `☐` or `☑` is a to-do, with no space after the mark |
| `cat` | `white` `orange` `calico` `grey` `black` `siamese` |
| `look` | `card` for a white sheet, `fur` for the cat's color all over |
| `lines` | Dashed lines on or off |
| `styles` | Bold, italic, strikethrough, highlighter and underline: a list such as `{"at": 0, "len": 4, "as": "bold mark-yellow"}`. `at` and `len` count UTF-16 units in `text`. The words are `bold`, `italic`, `strike`, `mark-yellow` `mark-pink` `mark-green` `mark-blue`, and `line-red` `line-orange` `line-green` `line-blue` |
| `pictures` | A list such as `{"file": "<id>.1.jpg", "w": 200, "h": 125, "under": 1, "x": 0, "y": 0}`. `under` is the line the picture is pinned below, counted from 0. Without it the picture is loose, and `x` `y` say where, measured from the top-left of the text |
| `font` | `round` `note` `pencil` `doll`, or empty for the system font. A computer without that font shows the system one |
| `size` | Text size, 14 unless changed |
| `alpha` | Opacity, 0.3 to 1 |
| `top` | Stay on top of other windows |
| `folded` | Folded into a cat head |
| `x` `y` | Top-left corner, measured from the top-left of the main screen |
| `w` `h` | Size when open, also while folded |
| `line` | The group of cat heads it has snapped to, such as `{"id": "…", "col": 1, "row": 0, "x": 149, "y": 80}`. Heads with the same `id` sit on one grid, `col` counts to the right, `row` counts down, and `x` `y` are the top-left corner of this one. Missing means it stands alone |
| `made` `changed` | ISO 8601 times, such as `2026-12-28T15:04:05Z` |
| `gone` | When it was deleted. Missing means the note is still up |

Missing fields use their defaults. Files that cannot be read are left alone, and so are their pictures. A picture no note uses is deleted after a day.

- Mac: `~/Library/Containers/app.stickitty.Stickitty/Data/Library/Application Support/Stickitty/Notes/`
- Windows: `%APPDATA%\Stickitty\Notes\`
