<p align="center"><img src="docs/images/icon.png" width="128" alt="Stickitty 圖示"></p>

<h1 align="center">Stickitty</h1>

<p align="center"><b>每一張便簽，都有一隻貓趴在上面。</b><br>
做完一件事打個勾，牠會對你眨眼。<br>點一下牠的頭，便簽就收起來，只剩一顆小貓頭在螢幕上等你。</p>

<p align="center">
  <a href="../../releases/latest"><b>下載 Mac／Windows 版</b></a> · 免費<br>
  <sub>Mac：macOS 26 以上、Apple 晶片，1 MB · Windows：10 或 11，一個小檔案，測試版</sub>
</p>

<p align="center"><a href="README.md">English</a> · Traditional Chinese · <a href="README.zh-CN.md">Simplified Chinese</a> · <a href="README.ja.md">Japanese</a></p>

<p align="center"><img src="docs/images/zh-TW/demo.gif" width="820" alt="一張趴著橘貓的便簽。打了三件待辦，勾掉兩件，每勾一次貓就眨一下眼。點貓頭，便簽收成一顆小貓頭，滑鼠移上去說還有 1 件；再點一下又打開，接著另外五隻貓輪流出場"></p>

<p align="center"><sub>便簽是 App 裡真的畫面，後面的桌面和游標是畫的。</sub></p>

## 六隻貓，都閒著

白貓、橘貓、三花、灰貓、黑貓、暹羅。每開一張新便簽就換一隻來，紙的顏色、項圈的顏色都跟著牠。有特別喜歡的，到設定裡指定，以後每次都是牠。

![六張便簽，六隻不同的貓：今天的藉口、超市、要回的信、下週再說、今晚、買給貓的](docs/images/zh-TW/cats.png)

- **你做完事，牠比你還高興。** 每打一個勾，貓就眨一下眼。為了看牠眨眼，你可能會開始把已經做完的事也寫上去。
- **收起來，位子還在。** 點貓頭，便簽不見了，貓留在原地。滑鼠移過去，牠會告訴你這張寫什麼、還有幾件。
- **叫了就來。** 在哪個 App 裡都行，按 **⌃⌥N**，滑鼠旁邊就多一隻貓，馬上可以打字。寫完按 **Esc**，回去做原本的事。
- **也懂得躲。** 要分享螢幕了，按 **⌃⌥H** 全部躲起來，再按一次全部回來。

## 透明度不用拉，用踩的

便簽可以調透明，看得到後面的字。這裡沒有滑桿，只有一排貓腳印：腳印越多越清楚，少踩幾步，貓就淡到背景裡。腳印的顏色跟著項圈走，打勾的顏色也是。

![同一張便簽放在文件上：15 個腳印完全清楚，8 個半透明，2 個很淡](docs/images/zh-TW/paws.png)

## 拿掉貓，也是一張好用的便簽

- **待辦很順手。** 按 **⇧⌘L**，這一行前面就多一個圓圈；按 Return 接著寫下一件。做完的會變淡、畫掉。
- **邊打邊存。** 結束也好，重開機也好，明天再打開，便簽還在原來的位置，收著的還是收著。
- **刪錯了不怕。** 刪掉的便簽會在「最近刪除的」放 30 天，點一下就救回來。
- **可以打扮。** 白底或毛色、素面或虛線、大小隨你拉，要不要一直浮在最上面也由你決定。
- **四種語言。** 正體中文、簡體中文、英文、日文，平常跟著系統，設定裡可以換。

## 走路很輕

- **小小一隻。** Mac 版約 1 MB，Windows 版是一個 0.2 MB 的檔案。你不碰它的時候，它什麼都不做。
- **不出門。** 不用註冊，沒有廣告，不連網路。Mac 版連上網的權限都沒有。
- **便簽是你的。** 一張一個小文字檔，只放在你自己的電腦上，[格式很簡單](shared/note-format.md)。Mac 和 Windows 用同一種，搬過去就能看。

## 它會留下什麼、留多久

便簽和設定都在同一個地方：Mac 是 `~/Library/Containers/app.stickitty.Stickitty`，Windows 是 `%APPDATA%\Stickitty`。沒有使用紀錄，也不會另外留一份副本。

便簽會一直留著，到你刪掉為止。刪掉的先在「最近刪除的」放 30 天，時間到就真的刪除，App 一直開著也一樣。想馬上清掉，按「清空…」就好。你自己做的備份（例如時光機）裡，會有它自己的一份。

要完全移除，先關掉「登入時打開」，再刪掉 App 和上面那個資料夾。

## 快速鍵

| | Mac | Windows |
|---|---|---|
| 新增便簽 | ⌃⌥N | Ctrl+Alt+N |
| 全部隱藏／顯示 | ⌃⌥H | Ctrl+Alt+H |
| 這一行變成待辦 | ⇧⌘L | Ctrl+Shift+L |
| 打勾 | 點圓圈，或 ⇧⌘U | 點圓圈，或 Ctrl+Shift+U |
| 收起來／打開 | 點貓頭，或 ⌘W | 點貓頭，或 Ctrl+W |
| 寫完了 | Esc | Esc |

前兩組可以在設定裡換。其他的都在便簽右上角的「…」裡。

## 安裝

**Mac。** 到 [Releases](../../releases/latest) 下載 `Stickitty-mac.zip`，解壓縮後把 Stickitty 拖到「應用程式」。App 沒有經過 Apple 公證，第一次打開會被擋下來，到「系統設定 › 隱私權與安全性」按「強制打開」就好。[Apple 的說明在這裡。](https://support.apple.com/zh-tw/102445)

**Windows。** 下載 `Stickitty.exe`，放在喜歡的地方，直接打開，不用安裝。檔案沒有買簽章，Windows 可能會跳出警告，按「其他資訊」，再按「仍要執行」。需要 Windows 10（1903 以後）或 Windows 11。

想要重開機後貓自己回來，到設定裡打開「登入時打開」。

## 先說清楚

- **Windows 版還在測試。** 待辦、打字、存檔都通過和 Mac 版一樣的測試，但那是在 Mac 上的 Windows 環境裡跑的，還沒在真的 Windows 電腦上試過，中文和日文輸入法也還沒試。遇到問題請[告訴我](../../issues)。
- 只放文字和待辦。沒有圖片、提醒、同步，也沒有手機版。

## 名字

**Stickitty** 是 *sticky*（黏黏的）加 *kitty*（小貓）。反正貓本來就愛坐在你正在忙的東西上，不如順便幫你拿著便簽。

家裡還有另一隻貓：[Caterpret](https://github.com/nanallente57-rgb/Caterpret)，會讀公式、翻譯螢幕上的字，還會幫電影配字幕。

## 自己編譯

```bash
zsh mac/build.sh --install
```

只要 Xcode Command Line Tools，不用裝 Xcode。Windows 版怎麼編、怎麼測試、這一頁的圖怎麼做，寫在 [docs/building.md](docs/building.md)（英文）。

## 授權

[MIT](LICENSE)
