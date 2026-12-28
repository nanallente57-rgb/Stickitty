<img src="docs/images/icon.png" width="96" alt="">

# Stickitty

[English](README.md) | [Traditional Chinese](README.zh-TW.md) | Simplified Chinese | [Japanese](README.ja.md)

贴在屏幕上的便签软件，Mac 和 Windows 都有。每张便签的左上角有一只猫，做完一件待办打个勾，它会眨一下眼。

![一张橘猫便签：打三件待办、勾掉两件，点猫头收成一颗头，再点一下打开，接着换成其他五种猫](docs/images/zh-CN/demo.gif)

图是 Mac 版拍的。便签是软件真正的画面，后面的桌面和鼠标指针是画的。

Mac 版需要 macOS 26 以上和 Apple 芯片，下载 0.6 MB。Windows 版需要 Windows 10（1903 以后）或 11，是一个 0.2 MB 的文件。都是免费的。

这里只放文字和待办，没有图片、提醒和同步，也没有手机版。

## 安装

### Mac

下载[最新版](../../releases/latest)的 `Stickitty-mac.zip`，解压后把 Stickitty 拖到“应用程序”。第一次打开会被 macOS 拦下来，到“系统设置 › 隐私与安全性”点“仍要打开”就行（[苹果的说明](https://support.apple.com/zh-cn/102445)）。

### Windows

下载[最新版](../../releases/latest)的 `Stickitty.exe`，放在哪里都行，直接打开，不用安装。Windows 如果弹出警告，点“更多信息”，再点“仍要运行”。

## 使用

| | Mac | Windows |
|---|---|---|
| 新建便签 | ⌃⌥N | Ctrl+Alt+N |
| 全部隐藏／显示 | ⌃⌥H | Ctrl+Alt+H |
| 这一行变成待办 | ⇧⌘L | Ctrl+Shift+L |
| 打勾 | 点圆圈，或 ⇧⌘U | 点圆圈，或 Ctrl+Shift+U |
| 收起来／打开 | 点猫头，或 ⌘W | 点猫头，或 Ctrl+W |
| 写完，回到原来的软件 | Esc | Esc |

前两组在哪个软件里都能按，也可以在设置里换。新便签会出现在鼠标旁边，马上可以打字。

设置、最近删除和退出都在猫图标里。Mac 的图标在上面的菜单栏，Windows 的在任务栏右边；看不到的话，点那里的箭头展开。

想让便签在重启后自己回来，到设置里打开“登录时打开”。

界面有简体中文、繁体中文、英文和日文，默认跟随系统。

### 待办

按 Return 会接着下一件。做完的会变淡、划掉，右上角写着还有几件。

### 收起来

点猫头，便签会收成一颗头，再点一次就打开。收着的时候把鼠标移上去，会看到标题和还有几件。

### 猫和纸

猫有六种：白猫、橘猫、三花、灰猫、黑猫、暹罗。每张新便签会换一种，也可以在设置里固定用一种。纸可以选白底或猫的毛色，也可以加虚线。大小直接拉边缘。

![六张便签，六种猫](docs/images/zh-CN/cats.png)

### 透明度

点右上角的“…”，里面有一排猫脚印，脚印越多越清楚。要不要一直浮在最上面也在这里调。

![同一张便签放在文档上，从左到右越来越淡](docs/images/zh-CN/paws.png)

### 删掉的便签

点猫图标，“最近删除”里会留 30 天，点一下就拿回来。

## 隐私

Stickitty 不连网络，也不写使用记录。Mac 版在沙盒里运行，没有网络权限。

打字的时候会自动保存，一张便签存成一个小文本文件，和设置放在同一个文件夹：Mac 在 `~/Library/Containers/app.stickitty.Stickitty`，Windows 在 `%APPDATA%\Stickitty`。两边的[文件格式](shared/note-format.md)一样，搬过去就能看。

删掉的便签满 30 天会真的删除。想马上清掉，点“清空…”。时间机器这类备份里可能还留着一份。

不想用了，先关掉“登录时打开”，再把软件和上面那个文件夹删掉。

## 还没测完的

Windows 版只在 GitHub 的 Windows 电脑（Windows Server 2022 和 2025）上测过，待办、打字、保存、收起来和重新打开都正常。还没有在一般的 Windows 10 或 11 电脑上跑过，Windows 上的中文、日文输入法和毛玻璃菜单也还没试。多个屏幕两边都没试过。遇到问题请提 [issue](../../issues)。

## 编译

```bash
zsh mac/build.sh
```

需要 Xcode Command Line Tools。Windows 版的编译、测试和文件说明在 [docs/building.md](docs/building.md)（英文）。

## 许可证

[MIT](LICENSE)

---

我还做了 [Caterpret](https://github.com/nanallente57-rgb/Caterpret)，它能识别公式，也能翻译屏幕上的文字。
