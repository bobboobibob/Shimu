<p align="center">
  <img src="Docs/images/shimu-icon.png" width="84" height="84" alt="时幕 Shimu 应用图标" />
</p>

<h1 align="center">时幕 Shimu</h1>

<p align="center">
  <strong>简体中文</strong> · <a href="README_EN.md">English</a>
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue" alt="GPL-3.0" /></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-black" alt="macOS 14+" />
  <a href="https://github.com/bobboobibob/Shimu/actions/workflows/ci.yml"><img src="https://github.com/bobboobibob/Shimu/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI" /></a>
</p>

时幕是一个原生 macOS 菜单栏工具。你可以从本地图库换壁纸，让壁纸与系统深浅色同步，也可以在长时间运行本地 AI 任务时调暗屏幕、保持桌面会话可用。

![时幕的浅色与深色主面板并排展示，左侧选中原创晨光壁纸，右侧选中极光壁纸](Docs/images/showcase.png)

<details><summary>查看浅色与深色设置窗口</summary>

![时幕浅色与深色设置窗口，定时切换已开启，按北京时间在 08:00 切换浅色、21:30 切换深色](Docs/images/settings.png)

</details>

## 从菜单栏开始

| 功能 | 使用方式 |
| --- | --- |
| 本地壁纸库 | 选择文件夹，以双列 16:9 缩略图浏览其顶层的 JPEG、PNG、HEIC 图片。拖拽或用右键菜单调整顺序。也可以选择单张图片直接应用到当前各显示器。设置中可开启登录时启动。 |
| 壁纸与外观联动 | 右键图片，勾选浅色或深色；每组都可以放多张。开启联动后，点选仅归属一种外观的壁纸会切换系统外观。系统或菜单栏按钮改变外观时，时幕会应用相应分组的壁纸。 |
| 多桌面空间 | 可在进入另一个 Space 时同步当前壁纸，也可以开启「换壁纸时应用到所有桌面空间」，换图时一次更新所有空间。后者会写入系统壁纸记录，恢复方法见下文。 |
| 定时切换 | 为浅色、深色两组选择壁纸并开启定时后，各组按图库顺序轮换。默认每天 08:00 切换浅色、21:30 切换深色。两个时间均可自定义，时区可跟随系统，也可搜索全球时区。值守期间暂缓切换，唤醒或结束值守后核对当前时段并补切。 |
| AI 值守 | 阻止系统与显示器因空闲休眠，保持桌面解锁。「断开外接屏」调暗内建屏并断开外屏。「全部调暗」保留屏幕布局，将内建屏亮度调到零，并对支持的外屏使用 DDC/CI 降背光、通过 ColorSync 压暗画面。调暗作用于显示输出，桌面仍可供 AI 截屏。 |

值守期间连按三下 **Esc**（相邻两次间隔不超过 0.75 秒），或点击「结束值守」即可退出。「断开外接屏」遇到合盖、睡眠或锁屏会尝试恢复，唤醒或解锁后重试尚未接回的显示器。「全部调暗」会在开合盖后重新调暗可用屏幕。异常退出时，下次启动会尝试从本地快照恢复。DDC/CI 背光调节需要 Apple Silicon、兼容显示器和连接链路；Intel 源码构建会跳过此项。

## 安装与首次打开

发布包适用于 **Apple Silicon（M 系列）和 macOS 14.0 或更高版本**。时幕使用免费的 Ad-hoc 签名，未经 Apple Developer ID 签名或公证。应用界面目前为简体中文。

1. 从 [GitHub Releases](https://github.com/bobboobibob/Shimu/releases/latest) 下载名称以 `macOS-arm64.dmg` 结尾的磁盘镜像，以及同一版本的 `SHA256SUMS.txt`。在终端进入下载目录，运行 `shasum -a 256 -c SHA256SUMS.txt`，确认 DMG 的结果为 `OK`。
2. 双击 DMG，将窗口中的 `Shimu.app` 拖到旁边的「Applications」（应用程序）文件夹。复制完成后推出「Shimu」磁盘镜像，从「应用程序」打开时幕。启动后可以在菜单栏找到它。
3. 若 macOS 提示「无法验证开发者」，先关闭提示，再到「系统设置 → 隐私与安全性」底部找到时幕，点击「仍要打开」并确认。[Apple 首次打开说明](https://support.apple.com/zh-cn/102445)
4. 若 Apple Silicon Mac 提示「已损坏，无法打开」，也可能是浏览器添加的隔离属性影响了未公证应用。先确认第 1 步校验成功，并运行下列第一条命令验证应用签名。若验签失败，请重新下载。若通过且确认来自本项目 Release，可运行第二条命令清除此应用的扩展属性，再次打开。

```bash
codesign --verify --deep --strict /Applications/Shimu.app
xattr -cr /Applications/Shimu.app
```

**覆盖更新**时先退出时幕，再用新版替换旧版。Ad-hoc 签名的代码哈希（`cdhash`）随构建变化。若授权开关仍开着，但切换外观或三连按 Esc 失效，可在「隐私与安全性 → 自动化」重新允许时幕控制「系统事件」，在「输入监控」移除旧条目、重新添加时幕并勾选。也可执行 `tccutil reset ListenEvent com.alcolife.shimu` 重置时幕的输入监控授权，再打开应用按提示授权。

## 权限、隐私与系统壁纸恢复

时幕在本机运行，无账号、网络请求、遥测或数据收集。「自动化」用于通过「系统事件」切换系统外观。「输入监控」仅用于值守期间识别三连按 Esc，按键照常传给前台应用，时幕不会记录输入内容。屏幕截图由你使用的其他工具获取。

为支持全空间写入，时幕关闭了 App Sandbox。全空间功能首次写入前会备份 `~/Library/Application Support/com.apple.wallpaper/Store/Index.plist`，随后写回桌面空间记录并重启 WallpaperAgent。要回到**首次写入前**的壁纸配置，请先退出时幕，再执行以下命令。这会覆盖备份之后的壁纸设置。

```bash
support="$HOME/Library/Application Support"
cp "$support/Shimu/Backups/wallpaper-store-original/Index.plist" \
   "$support/com.apple.wallpaper/Store/Index.plist" && killall -KILL WallpaperAgent
```

壁纸记录格式及值守使用的部分显示接口（`DisplayServices`、`SLSConfigureDisplayEnabled`、`IOAVService`）属于 macOS 私有实现。系统大版本升级后可能需要适配。[真机验收清单](Docs/ManualMacAcceptance.md)

## 从源码运行

安装 Xcode 26 或更高版本，打开 `Shimu.xcodeproj`，选择 **Shimu → My Mac**，按 ⌘R。项目使用 Swift 6.2 的 `@concurrent`，Xcode 工程格式为 `objectVersion = 77`，无第三方运行时依赖。命令行构建和测试见[贡献指南](CONTRIBUTING.md)。

Copyright © 2026 bobboobibob，按 [GNU General Public License v3.0](LICENSE) 分发。
