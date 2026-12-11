<p align="center">
  <img src="Docs/images/shimu-icon.png" width="84" height="84" alt="Shimu app icon" />
</p>

<h1 align="center">Shimu 时幕</h1>

<p align="center">
  <a href="README.md">简体中文</a> · <strong>English</strong>
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-blue" alt="GPL-3.0" /></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-black" alt="macOS 14+" />
  <a href="https://github.com/bobboobibob/Shimu/actions/workflows/ci.yml"><img src="https://github.com/bobboobibob/Shimu/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI" /></a>
</p>

Shimu is a native macOS menu bar app for your local wallpaper library. Match wallpapers to Light and Dark appearances, rotate them on a schedule, or dim your displays while a local AI task needs an awake, unlocked desktop. The app interface is in Simplified Chinese.

![Shimu’s light and dark menu bar panels with a sunrise wallpaper selected on the left and an aurora on the right](Docs/images/showcase.png)

<details><summary>View light and dark Settings windows</summary>

![Shimu Settings in both appearances, with scheduled switching enabled for 08:00 and 21:30 in Beijing time](Docs/images/settings.png)

</details>

## Using Shimu

| Feature | How it works |
| --- | --- |
| Local library | Choose a folder to browse its top-level JPEG, PNG and HEIC files in a two-column grid of 16:9 thumbnails. Reorder by dragging or using the context menu. Choose a single image to apply it directly across attached displays. Launch at login is available in Settings. |
| Appearance matching | Assign multiple images to Light or Dark using the context menu. With matching enabled, choosing a wallpaper exclusive to one group also changes the system appearance. Changing appearance in macOS or from the menu bar applies a wallpaper from the matching group. |
| Desktop Spaces | Sync the current wallpaper when entering another Space, or enable the all-Spaces option to update every desktop at once when changing wallpapers. The latter writes the system wallpaper store. See the restore procedure below. |
| Scheduled rotation | Assign wallpapers to the Light and Dark groups and enable scheduling. Light starts at 08:00 and Dark at 21:30 by default. You can change both times, follow the system time zone, or search for a time zone anywhere in the world. Each group cycles in library order. Shimu defers changes during standby and checks the current period after standby or wake. |
| AI standby | Keep the system and displays awake so the desktop can stay unlocked. **Disconnect external displays** dims the built-in panel and disconnects external screens. **Dim all displays** preserves their layout, sets built-in brightness to zero, lowers compatible external backlights via DDC/CI and darkens display output using ColorSync. The desktop remains available to screenshot tools. |

Press **Esc three times** (up to 0.75 seconds between presses) or choose End Standby. Disconnect mode attempts restoration on lid closure, sleep or lock and retries pending connections after wake or unlock. Dim-all mode reapplies dimming when the lid or display layout changes. After a crash, Shimu attempts restoration from its snapshot on the next launch. External DDC/CI backlight control requires Apple Silicon and a compatible monitor and connection. Intel source builds skip this operation.

## Install and open

The release DMG requires **Apple Silicon and macOS 14.0 or later**. The app uses an ad-hoc signature and has no Apple Developer ID certificate or notarization.

1. Download the disk image ending in `macOS-arm64.dmg` and `SHA256SUMS.txt` from the same [GitHub Release](https://github.com/bobboobibob/Shimu/releases/latest). In their download directory, run `shasum -a 256 -c SHA256SUMS.txt` and check that the DMG reports `OK`.
2. Double-click the DMG and drag `Shimu.app` onto the Applications folder in the window. When the copy finishes, eject the Shimu disk image and open Shimu from Applications. Look for it in the menu bar.
3. If macOS cannot verify the developer, dismiss the alert. Go to **System Settings → Privacy & Security**, scroll to Shimu, click **Open Anyway**, and confirm. [Apple’s first-open instructions](https://support.apple.com/en-us/102445)
4. An “app is damaged” message on Apple Silicon can occur when a browser attaches quarantine attributes to an unnotarized app. Verify the DMG as above and run the first command below. If verification fails, download a fresh copy. If it passes and you trust the release, the second command clears extended attributes on this app. Open it again.

```bash
codesign --verify --deep --strict /Applications/Shimu.app
xattr -cr /Applications/Shimu.app
```

**Updating** — Quit Shimu before replacing it in Applications. Each ad-hoc build has a different code directory hash (`cdhash`), so an enabled privacy setting can stop matching the updated app. If appearance switching fails, reauthorize Shimu → System Events under Privacy & Security → Automation. If triple-Esc stops working, remove the old Input Monitoring entry, add Shimu again and enable it. Alternatively, run `tccutil reset ListenEvent com.alcolife.shimu`, then reopen Shimu and grant access again.

## Privacy, permissions and restoring wallpapers

Shimu runs locally with no accounts, network requests, telemetry or data collection. Automation access lets System Events switch the macOS appearance. Input Monitoring identifies triple-Esc only during standby. Key events pass through to the foreground app and Shimu does not record what you type. Other tools handle their own screenshots.

App Sandbox is disabled to allow all-Spaces wallpaper updates. Before the first write, Shimu backs up `~/Library/Application Support/com.apple.wallpaper/Store/Index.plist`. It then writes the desktop records and restarts WallpaperAgent. To restore the wallpaper configuration from **before that first write**, quit Shimu and run the commands below. This replaces any wallpaper configuration changes made since the backup.

```bash
support="$HOME/Library/Application Support"
cp "$support/Shimu/Backups/wallpaper-store-original/Index.plist" \
   "$support/com.apple.wallpaper/Store/Index.plist" && killall -KILL WallpaperAgent
```

The wallpaper store format and some display interfaces (`DisplayServices`, `SLSConfigureDisplayEnabled`, `IOAVService`) are private macOS implementations. Major OS upgrades can require changes. [Hardware acceptance checklist](Docs/ManualMacAcceptance.md)

## Build from source

Open `Shimu.xcodeproj` in Xcode 26 or later, select **Shimu → My Mac** and press ⌘R. The project uses Swift 6.2’s `@concurrent` and Xcode project `objectVersion = 77`. There are no third-party runtime dependencies. For command-line builds and tests, see [Contributing](CONTRIBUTING.md).

Copyright © 2026 bobboobibob. Distributed under the [GNU General Public License v3.0](LICENSE).
