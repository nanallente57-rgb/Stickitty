<img src="docs/images/icon.png" width="96" alt="">

# Stickitty

[English](README.md) | Traditional Chinese | [Simplified Chinese](README.zh-CN.md) | [Japanese](README.ja.md)

貼在螢幕上的便簽 App，Mac 和 Windows 都有。每張便簽的左上角有一隻貓，做完一件待辦打個勾，牠會眨一下眼。

![一張橘貓便簽：打三件待辦、勾掉兩件，點貓頭收成一顆頭，再點一下打開，接著換成其他五種貓](docs/images/zh-TW/demo.gif)

圖是 Mac 版拍的。便簽是 App 真正的畫面，後面的桌面和游標是畫的。

Mac 版需要 macOS 26 以上和 Apple 晶片，下載 0.6 MB。Windows 版需要 Windows 10（1903 以後）或 11，是一個 0.2 MB 的檔案。都是免費的。

這裡只放文字和待辦，沒有圖片、提醒和同步，也沒有手機版。

## 安裝

### Mac

下載[最新版](../../releases/latest)的 `Stickitty-mac.zip`，解壓縮後把 Stickitty 拖到「應用程式」。第一次打開會被 macOS 擋下來，到「系統設定 › 隱私權與安全性」按「強制打開」就可以了（[蘋果的說明](https://support.apple.com/zh-tw/102445)）。

### Windows

下載[最新版](../../releases/latest)的 `Stickitty.exe`，放在哪裡都可以，直接打開，不用安裝。Windows 如果跳出警告，按「其他資訊」，再按「仍要執行」。

## 使用

| | Mac | Windows |
|---|---|---|
| 新增便簽 | ⌃⌥N | Ctrl+Alt+N |
| 全部隱藏／顯示 | ⌃⌥H | Ctrl+Alt+H |
| 這一行變成待辦 | ⇧⌘L | Ctrl+Shift+L |
| 打勾 | 點圓圈，或 ⇧⌘U | 點圓圈，或 Ctrl+Shift+U |
| 收起來／打開 | 點貓頭，或 ⌘W | 點貓頭，或 Ctrl+W |
| 寫完，回到原本的 App | Esc | Esc |

前兩組在哪個 App 裡都能按，也可以在設定裡換。新便簽會出現在滑鼠旁邊，馬上可以打字。

設定、最近刪除的和結束都在貓圖示裡。Mac 的圖示在上面的選單列，Windows 的在工作列右邊；看不到的話，按那裡的箭頭展開。

想讓便簽在重開機後自己回來，到設定裡打開「登入時打開」。

介面有正體中文、簡體中文、英文和日文，預設跟著系統。

### 待辦

按 Return 會接著下一件。做完的會變淡、畫掉，右上角寫著還有幾件。

### 收起來

點貓頭，便簽會收成一顆頭，再點一次就打開。收著的時候把滑鼠移上去，會看到標題和還有幾件。

### 貓和紙

貓有六種：白貓、橘貓、三花、灰貓、黑貓、暹羅。每張新便簽會換一種，也可以在設定裡固定用一種。紙可以選白底或貓的毛色，也可以加虛線。大小直接拉邊緣。

![六張便簽，六種貓](docs/images/zh-TW/cats.png)

### 透明度

點右上角的「…」，裡面有一排貓腳印，腳印越多越清楚。要不要一直浮在最上面也在這裡調。

![同一張便簽放在文件上，由左到右越來越淡](docs/images/zh-TW/paws.png)

### 刪掉的便簽

點貓圖示，「最近刪除的」裡會留 30 天，點一下就拿回來。

## 隱私

Stickitty 不連網路，也不寫使用紀錄。Mac 版在沙盒裡執行，沒有網路權限。

打字的時候會自動存檔，一張便簽存成一個小文字檔，和設定放在同一個資料夾：Mac 在 `~/Library/Containers/app.stickitty.Stickitty`，Windows 在 `%APPDATA%\Stickitty`。兩邊的[檔案格式](shared/note-format.md)一樣，搬過去就能看。

刪掉的便簽滿 30 天會真的刪除。想馬上清掉，按「清空…」。時光機這類備份裡可能還留著一份。

不想用了，先關掉「登入時打開」，再把 App 和上面那個資料夾刪掉。

## 還沒測完的

Windows 版只在 GitHub 的 Windows 電腦（Windows Server 2022 和 2025）上測過，待辦、打字、存檔、收起來和重開都正常。還沒有在一般的 Windows 10 或 11 電腦上跑過，Windows 上的中文、日文輸入法和毛玻璃選單也還沒試。多個螢幕兩邊都沒試過。碰到問題請開 [issue](../../issues)。

## 編譯

```bash
zsh mac/build.sh
```

需要 Xcode Command Line Tools。Windows 版的編譯、測試和檔案說明在 [docs/building.md](docs/building.md)（英文）。

## 授權

[MIT](LICENSE)

---

我還做了 [Caterpret](https://github.com/nanallente57-rgb/Caterpret)，它會讀公式，也會翻譯螢幕上的文字。
