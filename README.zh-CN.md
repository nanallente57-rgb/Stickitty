<p align="center"><img src="docs/images/icon.png" width="128" alt="Stickitty 图标"></p>

<h1 align="center">Stickitty</h1>

<p align="center"><b>每一张便签，都有一只猫趴在上面。</b><br>
做完一件事打个勾，它会对你眨眼。<br>点一下它的头，便签就收起来，只剩一颗小猫头在屏幕上等你。</p>

<p align="center">
  <a href="../../releases/latest"><b>下载 Mac／Windows 版</b></a> · 免费<br>
  <sub>Mac：macOS 26 以上、Apple 芯片，1 MB · Windows：10 或 11，一个小文件，测试版</sub>
</p>

<p align="center"><a href="README.md">English</a> · <a href="README.zh-TW.md">Traditional Chinese</a> · Simplified Chinese · <a href="README.ja.md">Japanese</a></p>

<p align="center"><img src="docs/images/zh-CN/demo.gif" width="820" alt="一张趴着橘猫的便签。打了三件待办，勾掉两件，每勾一次猫就眨一下眼。点猫头，便签收成一颗小猫头，鼠标移上去说还有 1 件；再点一下又打开，接着另外五只猫轮流出场"></p>

<p align="center"><sub>便签是 App 里真实的画面，后面的桌面和光标是画的。</sub></p>

## 六只猫，都闲着

白猫、橘猫、三花、灰猫、黑猫、暹罗。每开一张新便签就换一只来，纸的颜色、项圈的颜色都跟着它。有特别喜欢的，到设置里指定，以后每次都是它。

![六张便签，六只不同的猫：今天的借口、超市、要回的邮件、下周再说、今晚、买给猫的](docs/images/zh-CN/cats.png)

- **你做完事，它比你还高兴。** 每打一个勾，猫就眨一下眼。为了看它眨眼，你可能会开始把已经做完的事也写上去。
- **收起来，位子还在。** 点猫头，便签不见了，猫留在原地。鼠标移过去，它会告诉你这张写了什么、还有几件。
- **叫了就来。** 在哪个 App 里都行，按 **⌃⌥N**，鼠标旁边就多一只猫，马上可以打字。写完按 **Esc**，回去做原来的事。
- **也懂得躲。** 要共享屏幕了，按 **⌃⌥H** 全部躲起来，再按一次全部回来。

## 透明度不用拉，用踩的

便签可以调透明，看得到后面的字。这里没有滑块，只有一排猫脚印：脚印越多越清楚，少踩几步，猫就淡到背景里。脚印的颜色跟着项圈走，打勾的颜色也是。

![同一张便签放在文档上：15 个脚印完全清楚，8 个半透明，2 个很淡](docs/images/zh-CN/paws.png)

## 拿掉猫，也是一张好用的便签

- **待办很顺手。** 按 **⇧⌘L**，这一行前面就多一个圆圈；按回车接着写下一件。做完的会变淡、划掉。
- **边打边存。** 退出也好，重启也好，明天再打开，便签还在原来的位置，收着的还是收着。
- **删错了不怕。** 删掉的便签会在「最近删除」放 30 天，点一下就找回来。
- **可以打扮。** 白底或毛色、素面或虚线、大小随你拉，要不要一直浮在最上面也由你决定。
- **四种语言。** 简体中文、繁体中文、英文、日文，平时跟随系统，设置里可以换。

## 走路很轻

- **小小一只。** Mac 版约 1 MB，Windows 版是一个 0.2 MB 的文件。你不碰它的时候，它什么都不做。
- **不出门。** 不用注册，没有广告，不连网络。Mac 版连上网的权限都没有。
- **便签是你的。** 一张一个小文本文件，只放在你自己的电脑上，[格式很简单](shared/note-format.md)。Mac 和 Windows 用同一种，搬过去就能看。

## 它会留下什么、留多久

便签和设置都在同一个地方：Mac 是 `~/Library/Containers/app.stickitty.Stickitty`，Windows 是 `%APPDATA%\Stickitty`。没有使用记录，也不会另外留一份副本。

便签会一直留着，到你删掉为止。删掉的先在「最近删除」放 30 天，时间到就真的删除，App 一直开着也一样。想马上清掉，点「清空…」就好。你自己做的备份（例如时间机器）里，会有它自己的一份。

要完全移除，先关掉「登录时打开」，再删掉 App 和上面那个文件夹。

## 快捷键

| | Mac | Windows |
|---|---|---|
| 新建便签 | ⌃⌥N | Ctrl+Alt+N |
| 全部隐藏／显示 | ⌃⌥H | Ctrl+Alt+H |
| 这一行变成待办 | ⇧⌘L | Ctrl+Shift+L |
| 打勾 | 点圆圈，或 ⇧⌘U | 点圆圈，或 Ctrl+Shift+U |
| 收起来／打开 | 点猫头，或 ⌘W | 点猫头，或 Ctrl+W |
| 写完了 | Esc | Esc |

前两组可以在设置里换。其他的都在便签右上角的「…」里。

## 安装

**Mac。** 到 [Releases](../../releases/latest) 下载 `Stickitty-mac.zip`，解压后把 Stickitty 拖到「应用程序」。App 没有经过 Apple 公证，第一次打开会被拦下来，到「系统设置 › 隐私与安全性」点「仍要打开」就好。[Apple 的说明在这里。](https://support.apple.com/zh-cn/102445)

**Windows。** 下载 `Stickitty.exe`，放在喜欢的地方，直接打开，不用安装。文件没有买签名，Windows 可能会弹出警告，点「更多信息」，再点「仍要运行」。需要 Windows 10（1903 以后）或 Windows 11。

想要重启后猫自己回来，到设置里打开「登录时打开」。

## 先说清楚

- **Windows 版还在测试。** 待办、打字、保存都通过和 Mac 版一样的测试，但那是在 Mac 上的 Windows 环境里跑的，还没在真的 Windows 电脑上试过，中文和日文输入法也还没试。遇到问题请[告诉我](../../issues)。
- 只放文字和待办。没有图片、提醒、同步，也没有手机版。

## 名字

**Stickitty** 是 *sticky*（黏黏的）加 *kitty*（小猫）。反正猫本来就爱坐在你正在忙的东西上，不如顺便帮你拿着便签。

家里还有另一只猫：[Caterpret](https://github.com/nanallente57-rgb/Caterpret)，会读公式、翻译屏幕上的字，还会给电影配字幕。

## 自己编译

```bash
zsh mac/build.sh --install
```

只要 Xcode Command Line Tools，不用装 Xcode。Windows 版怎么编译、怎么测试、这一页的图怎么做，写在 [docs/building.md](docs/building.md)（英文）。

## 许可

[MIT](LICENSE)
