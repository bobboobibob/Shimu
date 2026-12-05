# 安全反馈 / Security reports

如果仓库的 **Security → Report a vulnerability** 入口可用，请通过该入口私下联系维护者。若没有此入口，可在 [Discussions](https://github.com/bobboobibob/Shimu/discussions) 发起仅包含「请求私下联系维护者」的讨论，等维护者提供私密渠道后再发送详情。请在私下报告中附上版本、macOS 版本、影响和最小复现步骤，并遮盖用户名、壁纸路径及屏幕内容。

If **Security → Report a vulnerability** is available, submit a private report there. Otherwise, request a private contact channel in [Discussions](https://github.com/bobboobibob/Shimu/discussions) and share the details privately once the maintainer responds. Include the affected version, operating system, impact and minimal reproduction. Redact usernames, wallpaper paths and screen contents.

## 权限与数据 / Permissions and data

- 时幕在本机处理图片、书签、设置和值守恢复快照。应用没有账号、遥测、网络请求或数据收集。
- Apple Events 用于通过 System Events 切换外观。值守时使用只读事件监听识别三连按 Esc，结束时移除监听；不记录输入内容。
- App Sandbox 已关闭。可选的全空间同步会备份并写入系统壁纸记录、重启 WallpaperAgent。值守会调用私有显示接口，可在退出或下次启动时恢复。具体路径、恢复命令及硬件限制见 [README](README.md)。
- 发布 DMG 内的时幕采用 Ad-hoc 签名。请用同一 Release 的校验和验证 DMG。升级后如权限失效，请重新授权。

Shimu processes images, bookmarks, preferences and restoration snapshots locally. It makes no network requests and collects no user data. Automation switches appearance. Input Monitoring detects triple-Esc during standby without logging typed text. The app runs outside App Sandbox, can update the wallpaper store and uses private display interfaces. See the [English README](README_EN.md) for recovery commands, release verification and permission renewal.
