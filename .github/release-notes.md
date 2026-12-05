**时幕 · Apple Silicon · macOS 14+**

下载本页的 DMG 和 `SHA256SUMS.txt`，在两者所在目录运行 `shasum -a 256 -c SHA256SUMS.txt`，确认显示 `OK`。双击 DMG，将 `Shimu.app` 拖到窗口中的「Applications」（应用程序）文件夹。复制完成后推出镜像，从「应用程序」打开时幕。覆盖更新前请先退出旧版。

此版本采用 Ad-hoc 签名，未经 Apple 公证。首次打开若提示无法验证开发者，请前往「系统设置 → 隐私与安全性 → 仍要打开」。若提示「已损坏」，先核对上面的校验和，再运行 `codesign --verify --deep --strict /Applications/Shimu.app`。两项都通过且确认来自本 Release 时，可运行 `xattr -cr /Applications/Shimu.app` 清除下载隔离等扩展属性，然后重新打开。

更新后签名哈希会变化。如果外观控制或连按三下 Esc 失效，请在「隐私与安全性」重新授权「自动化 → 时幕 → 系统事件」或「输入监控」。输入监控可移除旧条目后重新添加，也可运行 `tccutil reset ListenEvent com.alcolife.shimu`，再打开时幕授权。

**English · Apple Silicon · macOS 14+**

Download the DMG and `SHA256SUMS.txt` into the same folder. Run `shasum -a 256 -c SHA256SUMS.txt` there and check for `OK`. Double-click the DMG and drag `Shimu.app` onto the Applications folder in the window. When the copy finishes, eject the image and open Shimu from Applications. Quit the old version before replacing it.

This build is ad-hoc signed and has no Apple notarization. If macOS cannot verify the developer, try opening the app once, then use **System Settings → Privacy & Security → Open Anyway**. For an “app is damaged” alert, verify the checksum and run `codesign --verify --deep --strict /Applications/Shimu.app`. If both checks pass and you trust this release, run `xattr -cr /Applications/Shimu.app` to clear downloaded extended attributes, then reopen it.

An update changes the signature hash. If appearance control or triple-Esc stops working, reauthorize Automation (Shimu → System Events) or Input Monitoring in Privacy & Security. Remove and re-add the Input Monitoring entry, or run `tccutil reset ListenEvent com.alcolife.shimu`, then reopen Shimu and grant access.
