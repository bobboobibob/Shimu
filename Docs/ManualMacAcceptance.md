# 时幕真实 Mac 人工验收

本文只记录无法由静态检查、单元测试或 Debug-only XCUITest 证明的真实系统行为。时幕是 macOS 应用，不能安装到 iPhone。

## 验收构建前置检查

不得使用带 `CODE_SIGNING_ALLOWED=NO` 生成的 App 做真实系统能力验收。先使用独立 DerivedData 正常构建：

```bash
rtk xcodebuild -project Shimu.xcodeproj -scheme Shimu -configuration Debug -destination 'platform=macOS,arch=arm64' -derivedDataPath /tmp/ShimuRuntimeSigned build
rtk codesign -dv --verbose=4 /tmp/ShimuRuntimeSigned/Build/Products/Debug/Shimu.app
rtk codesign -d --entitlements :- /tmp/ShimuRuntimeSigned/Build/Products/Debug/Shimu.app
rtk codesign --verify --deep --strict --verbose=2 /tmp/ShimuRuntimeSigned/Build/Products/Debug/Shimu.app
rtk plutil -p /tmp/ShimuRuntimeSigned/Build/Products/Debug/Shimu.app/Contents/Info.plist
```

开始人工验收前必须全部满足：

- 签名 Identifier 为 `com.alcolife.shimu`，Info.plist 已绑定，严格签名验证成功。
- 自 2026-11-23 起不再启用 App Sandbox（需要读写系统壁纸记录并重启 WallpaperAgent）。entitlement 只包含 Apple Events Automation，`LSUIElement` 为 `true`。
- 首次启动无沙盒版本时，旧沙盒容器中的偏好会一次性迁移到 `~/Library/Preferences/com.alcolife.shimu.plist`（标记键 `sandboxPreferencesMigrated.v1`）。
- 没有同时运行相同 bundle identifier 的旧 App；当前进程必须来自本轮正常签名 build。

本机 ad-hoc 签名 build 只可证明本机运行能力，不等于 Developer ID、公证、Gatekeeper 或公开分发已经通过。

## 当前状态：壁纸随系统外观切换（2026-11-18）

S1–S7 已实现。时幕可以为当前图库中的图片分别绑定浅色和深色，随系统外观变化应用对应图片，并在启动恢复图库后核对一次。菜单栏外观按钮主动执行同样的壁纸应用。自动跟随默认开启，可在时幕设置关闭。

- S7 最终源码的 152 项单元测试和 12 项 UI 测试（6 项无障碍审计、6 项关键流程）通过，均为 0 失败、0 跳过。结果包已回读：`/tmp/ShimuFollow-S7/Unit-Labeled.xcresult`、`/tmp/ShimuFollow-S7/UI-Labeled.xcresult`。
- S4 签名真机探针收到 Boo 手动切换产生的浅色和深色回调，同一外观各收到两次。调试打印已从源码移除；日志保留在 `/tmp/ShimuFollow-S4Probe/appearance.log`。S5/S6 单测覆盖重复通知、当前壁纸已匹配和菜单栏主动应用的单次写入。
- 在本机 macOS 27.2，签名 UI 探针点击时幕设置按钮，验证系统设置从「通用」进入「外观」；设置窗口宽 420 点，说明在内容范围内，开关暴露名称与值。结果包：`/tmp/ShimuFollow-S7Probe/Settings-Labeled.xcresult`。这是界面布局、可访问树与跳转检查；实际 VoiceOver 播报、键盘顺序和桌面壁纸效果仍需人工验收。
- 最终 Debug 和 Release 编译已完成。无签名 Release 位于 `/tmp/ShimuFollow-Release/Build/Products/Release/Shimu.app`；本机签名验收入口为 `/tmp/ShimuFollow-RuntimeSigned/Build/Products/Debug/Shimu.app`。按 Boo 最新要求，停止自动化测试；S8 未启动独立的单元或 UI 全量复跑。
- 验收版签名 Identifier 为 `com.alcolife.shimu`，通过严格验签；`LSUIElement=true`。签名权限与变更前的同类 Debug 构建逐项一致，包含 Xcode 原有的 `get-task-allow`；项目权限文件未变，Apple Events 例外仍只有 `com.apple.systemevents`。
- 尚未由用户确认：真实图库双绑定与角标、系统切换后实际换壁纸、启动对账、按钮是否有二次闪动、跟随开关在真实桌面的效果、Space 同步、系统自动时段以及 VoiceOver／Tab。未做公证、安装替换或发布。

新增 10 个文件：

- 数据与存储：`Shimu/Features/Wallpaper/Models/WallpaperAppearanceBinding.swift`、`Shimu/Features/Wallpaper/Models/WallpaperAppearanceFollowPreference.swift`、`Shimu/Features/Wallpaper/Services/WallpaperAppearanceBindingStoring.swift`、`Shimu/Features/Wallpaper/Services/WallpaperAppearanceBindingStore.swift`、`Shimu/Features/Wallpaper/Services/WallpaperAppearanceBindingStoringSpyingStub.swift`。
- 观察服务：`Shimu/Features/Appearance/Services/SystemAppearanceObserving.swift`、`Shimu/Features/Appearance/Services/LiveSystemAppearanceObserver.swift`、`Shimu/Features/Appearance/Services/SystemAppearanceObservingSpyingStub.swift`。
- 单元测试：`ShimuTests/WallpaperAppearanceBindingStoreTests.swift`、`ShimuTests/LiveSystemAppearanceObserverTests.swift`。

## 壁纸绑定与外观跟随人工验收

- [ ] 在壁纸库右键两张不同图片，分别绑定浅色和深色。鼠标移到这两张卡上时右上角才出现太阳、月亮，移开后消失；同一张图同时绑定时显示半圆，且不遮挡左下选中角标。未绑定的卡悬停时不出现角标。再次右键可取消绑定。
- [ ] 在「系统设置 → 外观」手动切到深色，等待 1～2 秒，看到绑定的深色壁纸；切回浅色，壁纸切回对应图片。
- [ ] 点时幕菜单栏的外观按钮一次；外观与壁纸一起更换，桌面不发生第二次闪动。
- [ ] 完全退出时幕，改变系统外观，再启动时幕；不开菜单栏面板也能恢复为对应的壁纸。
- [ ] 在时幕设置关闭「壁纸与深浅色外观联动」，改变系统外观时壁纸不动；重新开启后，下一次系统外观变化恢复跟随。
- [ ] 用时幕换壁纸后，不打开系统壁纸设置，也不碰「在所有空间中显示」，直接切换到另一个普通桌面 Space。记录该桌面进入后是否换成同一张壁纸。**结论：待 Boo 验收。** 若未跟随，作为原有 Space 同步问题另行记录。
- [ ] 将 macOS 外观设为「自动」，在下一轮浅／深切换时确认无需打开时幕或手动换壁纸。
- [ ] 开启 macOS 键盘导航，使用 Tab 遍历设置的开关和按钮。VoiceOver 能读出绑定状态、使用与右键一致的绑定和取消操作，并在目标无可用绑定时不读出「应用对应壁纸」。

绑定仅适用于已授权壁纸文件夹内的图片；临时选单张图片不会建立绑定。图库不可用或绑定图片已移走时后台静默跳过。系统「自动」须由用户开启。系统外观与壁纸是两次写入，中间可见短暂过渡；一键验收看的是壁纸是否只更换一次。Space 同步在进入其他 Space 时执行。

### 每种外观多张壁纸（2026-11 新增）

- [ ] 右键三张不同图片都勾选「用于深色外观」，再右键两张勾选「用于浅色外观」。菜单项显示对勾，鼠标移到这些卡片上时右上角出现对应角标；取消其中一张的勾选后，悬停这一张不再出现角标。
- [ ] 浅色模式下手动点选一张浅色壁纸 L2；切到深色，桌面换成深色壁纸中上次用过的那张（首次使用时为网格中最靠前的深色壁纸）。
- [ ] 深色模式下手动点选另一张深色壁纸 D3；切回浅色，桌面回到 L2；再切到深色，桌面回到 D3。
- [ ] 一张图同时勾选浅色和深色并设为当前壁纸，切换外观时桌面不动、不闪。
- [ ] 菜单栏外观按钮的悬停提示：当前壁纸已勾选目标外观时只显示「切换为X模式」，会换壁纸时显示「切换为X模式并应用对应壁纸」。
- [ ] 升级前已绑定单张浅色／深色的文件夹，升级后悬停两张图时角标正确，切换行为与升级前一致。

### 点选壁纸联动外观（2026-11 新增）

- [ ] 系统为浅色时，点选一张只勾选「用于深色外观」的壁纸：桌面换成这张，随后系统切到深色；整个过程桌面只换一次，不出现第二张壁纸闪过。
- [ ] 系统为深色时，点选一张只勾选「用于浅色外观」的壁纸：系统切回浅色，桌面停留在这张。
- [ ] 点选两种外观都勾选的壁纸、未勾选外观的壁纸，或所属外观与当前一致的壁纸：只换壁纸，系统外观不动。
- [ ] 在时幕设置关闭「壁纸与深浅色外观联动」，点选只勾选深色的壁纸：系统外观不动；重新开启后恢复联动。
- [ ] 如果从未授权过时幕控制 System Events：第一次联动先出现时幕的授权说明，点继续后出现 macOS 授权；拒绝授权时显示外观错误提示，已换上的壁纸保留。
- [ ] macOS 外观设为「自动」时点选深色壁纸：记录系统设置里的外观是否仍为「自动」，以及下一个日出或日落时系统是否切回。该行为与点菜单栏外观按钮一致，只记录结论，不在本方案内修改。
- [ ] 开启 VoiceOver，聚焦一张会触发联动的卡片，听到「设为桌面壁纸，并将系统切换为深色外观」（或浅色）；聚焦其他卡片听到「设为桌面壁纸」。

### 按北京时间定时切换外观与壁纸（2026-11 新增）

- [ ] 首次升级后打开时幕设置 →「定时切换」，确认开关默认关闭。手动换图、切外观、重启时的壁纸跟随均按原有设置工作。
- [ ] 在尚未执行过的时段开启开关。北京时间 08:00 起应立即应用浅色外观和浅色组壁纸，21:30 起应应用深色外观和深色组壁纸。
- [ ] 自动切换后手动选择同组另一张壁纸。在同一时段唤醒 Mac 或重启时幕，确认仍显示手选图。
- [ ] 自动切换后直接退出并重启时幕，确认桌面与图库选中标记都指向刚才自动选用的图片。
- [ ] 跨过 21:30 和次日 08:00，或让 Mac 睡眠过点再唤醒。确认按当前时段在对应分组轮换，开启「换壁纸时应用到所有桌面空间」时各空间同步。
- [ ] 将当前分组设为只有一张图，确认各在线屏幕均已显示它且外观匹配。定时触发时桌面应保持稳定，并可从日志确认时幕未重启 WallpaperAgent。
- [ ] 在切换时间前进入值守并跨过时间点。分别检查断开外接屏和全部调暗两种模式。值守期间应暂缓切换，结束后应在恢复的屏幕上补切一次。
- [ ] 在尚未执行的时段取消对应分组的所有勾选，再开启定时。设置区应出现带图标的分组提示。右键一张图片勾选对应外观后，应自动补切并清除提示。
- [ ] 使用键盘和 VoiceOver 操作设置页。确认开关能获得焦点，名称和状态可读，出现错误时提示文本也可读。
- [ ] 若 macOS 外观设为「自动」，观察日出或日落时系统改变外观后，时幕是否按原有外观跟随设置换图。

## 换壁纸时应用到所有桌面空间（2026-11-23 新增）

机制：`NSWorkspace` 只记录每块屏幕当前可见的空间。开启后，时幕在换壁纸约 1 秒后把最新记录复制到 `~/Library/Application Support/com.apple.wallpaper/Store/Index.plist` 中的每个空间，再结束 WallpaperAgent 让 launchd 重新拉起并读取，最后回读确认。首次写入前，原文件备份在 `~/Library/Application Support/Shimu/Backups/wallpaper-store-original/Index.plist`。结果写入系统日志，子系统 `com.alcolife.shimu`、类别 `AllSpaces`。

- [ ] 升级后首次打开：壁纸库、排序、深浅色归属与外观跟随设置都保留，不需要重新选择文件夹。
- [ ] 时幕设置 →「桌面空间同步」，打开「换壁纸时应用到所有桌面空间」。在时幕换一张壁纸，约 2 秒后打开调度中心，所有桌面缩略图都已是新壁纸；切到任一桌面时不再出现旧图闪过。
- [ ] 连续快速点选三张壁纸：只发生一次桌面闪动，所有桌面最终都是最后一张。
- [ ] 系统外观自动切换、或点菜单栏外观按钮带动换壁纸时，所有桌面同样跟上。
- [ ] 关闭该开关后换壁纸：只有当前可见的桌面立即变化，其他桌面在进入时同步，与之前一致。
- [ ] 记录「系统设置 → 墙纸」里「在所有空间中显示」的显示状态（仅记录，不影响效果）。
- [ ] 如需回滚系统壁纸记录：退出时幕，把备份文件复制回原位置后执行 `killall -KILL WallpaperAgent`。

## AI 值守模式（2026-11-23 新增，同日改为单一模式加 Esc 退出）

机制：值守用 `ProcessInfo.beginActivity` 同时阻止系统和显示器空闲睡眠，所以不会熄屏、不会锁屏；通过私有 `DisplayServices` 关闭内建屏自动调节亮度并调到 0，通过私有 `SLSConfigureDisplayEnabled` 断开外接显示器。值守期间用只读的键盘事件监听识别连按三下 Esc（单次间隔不超过 0.75 秒），触发后与「结束值守」一样恢复；Esc 照常传给前台 App，值守结束即停止监听。改动前的原状态写在偏好键 `standbySnapshot.v1`，退出时恢复，崩溃后下次启动恢复一次。值守期间暂停「换壁纸时应用到所有桌面空间」。原有的熄屏值守会立即锁屏、使 AI 无法截屏和点按，已删除。真机预检结果见 `本地真机预检记录`。

验收前先在 Amphetamine 里停止当前会话、并结束所有 `caffeinate` 进程，否则无法证明防睡眠来自时幕。

- [ ] 首次点菜单栏面板底部的值守按钮（`sun.min`）并选「断开外接屏」：未授权时弹出「允许时幕识别 Esc」，点「去授权」打开「输入监控」设置；打开时幕的开关（按系统提示重新打开时幕）后再点值守，改为弹出说明。
- [ ] 确认开始：外接显示器断开，窗口移到内建屏幕，内建屏幕调到亮度 0，菜单栏图标变为 `sun.min`，「系统设置 → 显示器」里自动调节亮度已关闭。记录亮度 0 时屏幕是否仍隐约可见。
- [ ] 值守中连按三下 Esc：外接显示器亮回，亮度与自动调节亮度恢复到进入前，菜单栏图标恢复；前台 App 照常收到 Esc。
- [ ] 值守中慢速按三下 Esc（每次间隔超过 1 秒）或按住 Esc 不放：不结束值守。
- [ ] 放置超过显示器睡眠时间和锁屏时间：屏幕不熄灭、不锁屏；用平时让 AI 操作电脑的工具截一次屏，截图内容正常。
- [ ] 点「结束值守」：与连按三下 Esc 的恢复结果相同。
- [ ] 值守中点「退出时幕」：退出前亮度和外接显示器已恢复。
- [ ] 不授权「输入监控」时点「仍然开始」：照常值守，并提示「连按三下 Esc 暂时不能退出」；按亮度键调亮后可点「结束值守」。
- [ ] 值守中执行 `pkill -9 -x Shimu`：记录外屏是否仍黑屏；重新打开时幕后外接显示器、内建屏亮度与自动亮度均恢复。
- [ ] 打开「换壁纸时应用到所有桌面空间」后进入值守，在时幕换一张壁纸：前后两次 `pgrep -x WallpaperAgent` 的 PID 相同。
- [ ] 结束全部验收后，`plutil -p ~/Library/Preferences/com.alcolife.shimu.plist | grep standbySnapshot` 无输出。

### 全部调暗（2026-11-24 新增）

值守按钮改为菜单：「断开外接屏」即上面的模式；「全部调暗」不断开任何显示器，内建屏经 `DisplayServices` 调到 0，外接显示器经 DDC/CI（VCP 0x10）把背光调到 0，再用 `CGSetDisplayTransferByTable` 把画面颜色压到 15%（与 MonitorControl 最暗档的做法和幅度相同）；每 2 秒检查一次，被 macOS 或 MonitorControl 重置就重新压暗；屏幕变化后立刻压暗，并在 3 秒内每 0.1 秒复查内建屏亮度和外接屏颜色（DDC 仍只在变化后 1 秒写一次）。颜色压暗只作用于显示输出，截图不受影响，时幕退出或崩溃后由系统自动恢复。值守期间监听 `NSApplication.didChangeScreenParametersNotification`，开盖后内建屏一出现就记下原亮度并压暗，值守继续；已记下的屏只重新压暗，不重读原亮度。结束时不在线的屏（合盖、拔线）的原亮度留在 `standbySnapshot.v1`，等它亮起再恢复。真机预检：27D1U 经 DDC 读到 19/100，写 0 后读回 0，恢复后读回 19；颜色表压到 0.15 时外接屏截图平均亮度与压暗前相同（232），进程退出后颜色表自动回到 1.0。

合盖后外接屏变亮（即使没开值守）来自 MonitorControl：它在屏幕重新配置时先调用 `CGDisplayRestoreColorSyncSettings()` 清掉自己的软件压暗，1 秒后按「显示器名+厂商+型号@显示器 ID」存的偏好恢复；合盖后外接屏 ID 可能变化，读到的是另一组偏好，于是不再压暗。时幕在没有值守时不写任何显示设置。

- [ ] 开盖、接外接屏时点值守按钮：菜单有「断开外接屏」「全部调暗」两项，均可点。
- [ ] 合盖、接电源、只用外接屏时点值守按钮：「断开外接屏（合盖时不可用）」为灰色。
- [ ] 合盖时选「全部调暗」：首次弹出说明；确认后外接显示器背光降到最低、画面颜色同时压暗，不断开。对比 MonitorControl 拉到最暗时的暗度，应当相同。
- [ ] 合盖值守中放置超过锁屏时间：不睡眠、不锁屏；让 AI 截一次屏，截图亮度正常（背光和颜色压暗都不影响截图）。
- [ ] 合盖值守中打开盖子：内建屏亮起后零点几秒内调到最暗，自动调节亮度关闭，值守仍在进行，菜单栏图标仍为 `sun.min`。
- [ ] 接上一条，开盖状态下连按三下 Esc：外接显示器亮度、内建屏亮度和自动调节亮度都回到值守前。
- [ ] 合盖值守中连按三下 Esc：外接显示器亮度恢复；之后打开盖子，约 1 秒内内建屏恢复到值守前的亮度和自动调节亮度。
- [ ] 开盖时选「全部调暗」：两块屏同时调暗、都不断开；结束后两块屏恢复。
- [ ] MonitorControl 运行时进入全部调暗，拔插一次外接屏连接线或开合一次盖子：外接屏只闪亮零点几秒（MonitorControl 当下和 1 秒后各重置一次，可能闪两下）就被压暗。
- [ ] 全部调暗中开合一次盖子，再结束值守：约 1 秒后把 MonitorControl 拉到最亮，外接屏是真正的最亮，不用重启 MonitorControl。
  原因：MonitorControl 每次屏幕重新配置约 1 秒后重新取样「正常颜色」，那时颜色已被时幕压到 15%，它会把 15% 当成满亮度。时幕结束全部调暗或崩溃后恢复时广播 `com.apple.ColorSync.DisplayProfileNotification`，MonitorControl 收到后清掉自身压暗并在 1 秒后按正常颜色重新取样（2026-11-25 实测：错误状态下颜色表峰值 0.15，广播后 0.1 秒回到 1.0）。
- [ ] 结束全部调暗后，外接屏颜色恢复正常，MonitorControl 的亮度滑块照常可用。
- [ ] 全部调暗中执行 `pkill -9 -x Shimu`：重新打开时幕后外接显示器亮度恢复（合盖时内建屏等开盖后恢复）。

### 断开外接屏合盖唤醒重连与开启值守自动收起面板（2026-11-28 新增）

「断开外接屏」在合盖、锁屏或系统睡眠时尝试恢复。若显示链路尚未就绪，唤醒或解锁后的重试间隔依次为 1、2、4 秒。完全恢复后清除 `standbySnapshot.v1`。连续的唤醒、解锁与屏幕通知共用同一轮重试。新快照记录外屏硬件身份，系统重新分配显示器编号时可据此匹配。

本轮最终单元测试 292 项通过，0 失败、0 跳过，构建警告 0。结果包为 `/tmp/ShimuStandbyFix-Final/Unit.xcresult`。UI 测试目标已通过 build-for-testing，仅编译。Debug 和 Release 均以当前安装版的 Apple Development 身份构建并通过严格验签。Debug 验收包位于 `/tmp/ShimuStandbyFix-Signed/Build/Products/Debug/Shimu.app`，Release 安装源位于 `/tmp/ShimuStandbyFix-Release/Build/Products/Release/Shimu.app`。

以下为待真机确认的交互与硬件表现。

- [ ] 选「断开外接屏」并开始值守后面板自行收起，菜单栏图标变为太阳且选中高亮解除。
- [ ] 选「全部调暗」并开始值守，面板同样自行收起。
- [ ] 未授输入监控权限时点「仍然开始」，确认能读完提示。点「好」后面板收起，值守继续。
- [ ] 值守中再点菜单栏图标，面板保持打开，能看到「值守中」并点「结束值守」。
- [ ] 开启「断开外接屏」，锁屏、合盖直到睡眠，再开盖解锁。等待自动恢复或本轮重试结束，确认无需拔线，外屏点亮，内建屏亮度和自动亮度恢复，菜单栏图标恢复为原来的照片图标，偏好中已清除值守快照。
- [ ] 开启「断开外接屏」，单独锁屏后解锁，确认值守结束且外接屏恢复。
- [ ] 接电源开启「全部调暗」并合盖，确认外屏保持调暗，开盖后仍在值守。
- [ ] 先打开时幕设置窗口，再从菜单栏开启值守，确认设置窗口继续显示。

## 历史记录：组合移除 S2 完成（2026-10-26）

组合运行代码已完整移除：删除 26 个组合模型／服务文件、4 个专属测试文件及 AppModel 的组合状态、注入和方法。保留现有全局忙状态、快速选择合并、授权、排序、独立外观及 Space 同步；共享服务、配置、Info.plist 和 entitlements 与规划基线无差异。旧 desktop-scenes.json 不再被读取或写入，没有新增清理或迁移代码；未对真实用户旧文件做前后校验。

验证结果：

- 全量剩余单元测试 118 项通过，0 失败／跳过：`/tmp/Shimu-RemoveScenes-S2-Unit.xcresult`。已逐项回读计划指定的 7 个关键 AppModel 用例为 Passed。
- UI 首轮 8 项通过、2 项失败：`/tmp/Shimu-RemoveScenes-S2-UI.xcresult`。失败是鼠标停留触发的 macOS HelpTag 无描述，日志显示两次均为同一位置的 HelpTag，非组合数据或界面标签缺失。
- 新增主动悬停外观按钮的回归用例，修复前实测失败于相同问题：`/tmp/Shimu-RemoveScenes-S2-Hover-Red.xcresult`。
- 审计前把鼠标移到静态“壁纸库”标题并等待 HelpTag 消失，不增加审计豁免。修正后完整 UI 套件 11 项通过（5 项无障碍＋6 项关键流程），0 失败／跳过：`/tmp/Shimu-RemoveScenes-S2-UI-R2.xcresult`。结果包已由 xcresulttool 回读。
- Debug 测试构建及 Release 构建通过；Release DerivedData：`/tmp/Shimu-RemoveScenes-S2-Release`。生产源码无组合符号或文案，Release 可执行文件未检出组合类型／文件名或 Debug fixture 字符串。
- SwiftUI Pro 完成审计并复审这轮优化：`ShimuUITests/ShimuAccessibilityUITests.swift` 原先直接审计、依赖上个用例遗留的鼠标位置；现在建立无提示气泡的明确前置状态，并用正向气泡出现断言和完整审计覆盖回归。全仓库仅一个 performAccessibilityAudit 入口，所有场景均通过该入口。本步范围内无剩余阻断项。
- 未执行模拟器目视、真实 Mac 人工验收、安装替换、公证或发布。无签名 Release 产物仅用于编译验证。

## 组合移除 S1 阶段记录（2026-10-26）

组合入口、页签、列表和编辑界面已移除，直接展示壁纸库。组合后端暂时保留且无生产 UI 调用，S2 将清理；已有组合文件不删除。下方 2026-08-28 内容仅是历史证据，当前验收以“首次启动与菜单栏”之后的检查项为准。

Debug 与 Release 构建通过（Xcode 27.0，DerivedData：`/tmp/Shimu-RemoveScenes-S1-Debug`、`/tmp/Shimu-RemoveScenes-S1-Release`）。10 项 UI 测试通过，其中 4 项无障碍审计、6 项关键流程；`xcresulttool get test-results summary` 回读为 Passed、0 失败、0 跳过，结果：`/tmp/Shimu-RemoveScenes-S1-UI.xcresult`。Xcode 输出 debugger version 查询警告，但测试实际执行完成，结果包无 runtime warning。

SwiftUI Pro 审计：本步范围内未发现阻断项。已核对删除的选择／悬停／焦点状态、错误 alert 的 Binding、壁纸 Button 与缩略图 task、排序辅助动作、静态标题语义和共享服务边界；组合专属审计豁免已移除，未扩大过滤。外观测试改用 `appearance.toggle` 及真实浅深色值，并等待异步状态。

真实 Mac 的文件授权、桌面切换、多屏／Space、辅助技术和安装后外观效果留待人工检查；全部模拟器目视检查跳过。

## 历史验证状态（2026-08-28，保留原始记录）

已获得的证据：

- Boo 已在步骤 1 的正确签名 App 中确认：壁纸文件夹可以读取，macOS 全局浅色／深色可以切换。
- 容器内已存在持久壁纸文件夹书签和 Automation 说明状态；未读取或记录书签二进制内容。
- 全量单元测试 60 项、参数化运行 63 次通过：`/tmp/Shimu-Final-Step3-Unit.xcresult`。
- 全部 UI 测试 8 项通过：6 个状态执行完整无障碍审计，2 个关键流程覆盖场景操作和首次外观说明的显示、取消、继续及后续直接切换；结果为 `/tmp/Shimu-Final-Step3-UI.xcresult`。
- 正常签名 Debug 与 Release build、entitlement 回读、Info.plist 核对和严格签名验证通过；Release 不包含 Debug-only UI 测试场景或 fixture 字符串。
- 本轮菜单栏 UI 重构后，全量单元测试仍为 60 项、参数化运行 63 次、0 失败：`/tmp/Shimu-MenuBar-Step3-Unit.xcresult`。
- 本轮全部 UI 测试为 11 项、0 失败：6 个状态执行完整无障碍审计，5 个关键流程覆盖外观说明、组合完整流程、壁纸／组合页签、空组合返回壁纸库和退出进程；结果为 `/tmp/Shimu-MenuBar-Step3-UI-Final.xcresult`。SwiftUI Pro 调整组合菜单 Voice Control input label 后，6 个无障碍场景再次全部通过：`/tmp/Shimu-MenuBar-Step3-Accessibility-Final.xcresult`。
- 本轮正常构建的 Debug 与 Release App 分别位于 `/tmp/Shimu-MenuBar-Step3-Debug/Build/Products/Debug/Shimu.app` 和 `/tmp/Shimu-MenuBar-Step3-Release/Build/Products/Release/Shimu.app`。Release 严格签名校验通过，Info.plist 为 `com.alcolife.shimu`、版本 `0.1.0`、最低 macOS 14、`LSUIElement=true`，且未包含 Debug-only UI 测试场景、测试窗口标题或测试壁纸 fixture 字符串。

按 Boo 要求，本轮不再通过屏幕点击执行下列真实 Mac 验收，安装后仍需人工完成：

- 退出并重新启动后确认图库授权、缩略图和系统外观状态恢复。
- 创建“工作／浅色”和“夜晚／深色”两个真实组合并分别应用。
- 在系统设置中拒绝、撤销、恢复 Automation 权限，并验证错误与重试。
- 单显示器／多显示器壁纸、快速连续切换和长时间资源稳定性。
- VoiceOver、Voice Control、Full Keyboard Access、最大文字尺寸和各显示辅助设置。
- Developer ID、公证、Gatekeeper 和另一台未安装 Xcode 的 Mac。

本机产物是 ad-hoc 签名，不是可公开分发版本；当前没有 `Developer ID Application` 身份。

## 首次启动与菜单栏

- 菜单栏显示“时幕”图标。
- Dock 和 Command-Tab 不显示多余 App 图标。
- 弹窗可反复打开和关闭，不生成普通窗口。
- 弹窗按“顶部品牌与系统外观、反馈、壁纸库标题与操作、图库、底栏”排列；直接显示壁纸库，没有分段页签。
- 底栏左侧齿轮能够打开时幕设置，右侧退出按钮能够结束时幕；底栏中间不显示版本号，退出后菜单栏图标消失，系统中不再存在时幕进程。
- Release 启动不会出现“时幕 UI 测试”窗口或测试数据。

## 壁纸文件夹与图片

- 选择包含 JPEG、PNG、HEIC 的文件夹后，只展示第一层支持图片。
- 壁纸库稳定显示两列 16:9 缩略图；当前壁纸在界面上使用强调色描边和勾选图标，“当前壁纸”仅作为无障碍值保留。
- “壁纸库”为静态标题，右侧“壁纸来源”Menu 和刷新按钮可用；来源菜单可以选择文件夹或单张图片。
- 鼠标停留在普通壁纸区域时不显示文件名气泡。
- 鼠标悬停或键盘聚焦壁纸时不出现组合图标；右上角没有透明按钮截获点击。
- 按住任意壁纸左键并移动时显示原生拖动预览；被拖卡片在网格中保留 16:9 透明空位，其他卡片随预计插入位置实时让位。
- 放到目标上半区插入目标之前，放到下半区插入目标之后；在透明空位或卡片间隙放开时提交最后显示的位置。
- 拖动中按 Escape、把指针移出整个网格或切换文件夹时，预览顺序恢复，不留透明卡片或高亮。
- 能将末尾壁纸移动到第一位，也能将第一张移动到最后一位；普通单击仍只切换壁纸，拖动不会先触发壁纸切换。
- 右键菜单可以执行移到最前、向前移动、向后移动和移到最后；首尾不可执行项正确禁用。
- 调整顺序后关闭重开菜单栏弹窗或重启 App，顺序仍保持；新图片追加到末尾，删除或改名图片不会打乱其他项，不同文件夹的顺序互不覆盖。
- 退出并重新打开 App 后，文件夹授权和图库恢复。
- 更换文件夹后旧授权释放，新图库正确加载。
- 删除、移动、损坏图片时只影响对应卡片。
- 单显示器和多显示器均应用同一图片；失败时检查是否恢复原壁纸。

## 进入桌面 Space 时自动同步

- 准备两块物理显示器，在主屏创建至少 3 个普通桌面 Space，在外接屏创建至少 2 个普通桌面 Space。
- 从时幕底栏齿轮打开设置，确认“进入桌面空间时自动同步壁纸”默认开启，且页面不再引导开启 macOS 的“在所有空间中显示”。
- 从时幕成功切换一张新壁纸，确认两块显示器的当前桌面立即更新为同一张图片。
- 手动逐个进入主屏和外接屏的普通桌面 Space；每次进入后确认自动变成最后一次在时幕中成功选择的壁纸。
- Mission Control 中尚未进入的 Space 缩略图可以暂时保留旧图；公开 API 不能枚举或立即修改全部未访问 Space，不把该现象判为失败。
- 直接选择另一张壁纸，并独立切换浅色或深色外观；重复多 Space 检查，确认壁纸同步与外观切换各自有效。
- 退出并重新启动时幕后切换 Space，确认持久书签仍能补写最后一次成功壁纸。
- 关闭自动同步开关，在系统设置中给另一个 Space 手动设置不同壁纸；切换 Space 时确认时幕不覆盖。重新开启后，下一次 Space 变化应恢复同步。
- 快速连续切换多个 Space，确认无持续高 CPU、无重复弹窗、无桌面状态交错。
- 移动、删除当前原图或断开原图所在外接磁盘后切换 Space，不应循环弹错或持续占用 CPU；下一次从时幕成功选择壁纸后应恢复同步。
- 在其中一块显示器暂时不可用或系统拒绝写入时，确认其他已修改显示器恢复原壁纸；若恢复也失败，应显示部分恢复失败，而不是误报成功。
- 全屏 App Space 和 Split View Space 的内容由 macOS 管理，不把全屏 App 内容本身当作桌面壁纸验收对象。
- 完成人工检查前，不得声称时幕已经在真实双屏环境验证全部普通桌面 Space。

## 系统外观与 Automation

- 首次选择浅色或深色时，先出现时幕解释，再出现 macOS Automation 授权。
- 允许后浅色、深色均真实改变 macOS 全局外观。
- 拒绝、在系统设置撤销、重新允许和重试路径均有明确反馈。
- 外观权限失败时，壁纸图库仍可浏览和切换。

## 辅助功能

- VoiceOver 按逻辑顺序读取顶部品牌与外观、反馈、壁纸库标题与操作、图库和底栏；没有组合残余焦点。
- VoiceOver 能听到壁纸文件名、浅色／深色、当前／不可用状态。
- VoiceOver 能听到壁纸的当前位置和总数，并能使用与右键菜单一致的四个排序动作。
- Voice Control“显示名称”覆盖所有现有按钮；“切换系统外观”“壁纸来源”“刷新壁纸文件夹”可执行。
- Full Keyboard Access 使用 Tab／Shift-Tab 遍历，Space／Return 激活，Escape 关闭 Sheet／Dialog。
- 最大文字尺寸下所有操作仍可通过滚动访问，没有重叠或无出口裁切。
- Dark + Increase Contrast、Reduce Motion、Reduce Transparency、Grayscale 下不丢状态语义。
- Reduce Motion 开启时拖拽排序仍可用，但网格卡片不播放位移动画。

## 稳定性与资源

- 使用至少 30 张大图的真实文件夹，打开弹窗和滚动无明显长时间冻结。
- 快速点击多张壁纸，最终状态与最后一次有效选择一致。
- 连续切换几十次壁纸与系统外观，不出现缩略图串位、持续内存增长或系统状态交错。
- 反复打开／关闭弹窗后，CPU 不持续异常占用。

## 公证分发

- 在另一台未安装 Xcode 的 Mac 上解压 stapled ZIP。
- Gatekeeper 首次启动通过。
- 文件夹和 Automation 权限能正常出现并持久化。
- Console 中不出现完整用户路径、书签二进制或 AppleScript 源码日志。
