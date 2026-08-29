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
- entitlement 包含 App Sandbox、用户选择只读文件、App-scoped bookmark 和 Apple Events Automation。
- Apple Events 临时例外只包含 `com.apple.systemevents`，`LSUIElement` 为 `true`。
- 没有同时运行相同 bundle identifier 的旧 App；当前进程必须来自本轮正常签名 build。

本机 ad-hoc 签名 build 只可证明本机运行能力，不等于 Developer ID、公证、Gatekeeper 或公开分发已经通过。

## 本轮验证状态（2026-08-28）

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
- 弹窗按“顶部品牌与系统外观、反馈、页签、当前内容、底栏”排列；同一时间只显示“壁纸库”或“我的组合”。
- 底栏左侧齿轮能够打开时幕设置，右侧退出按钮能够结束时幕；底栏中间不显示版本号，退出后菜单栏图标消失，系统中不再存在时幕进程。
- Release 启动不会出现“时幕 UI 测试”窗口或测试数据。

## 壁纸文件夹与图片

- 选择包含 JPEG、PNG、HEIC 的文件夹后，只展示第一层支持图片。
- 壁纸库稳定显示两列 16:9 缩略图；当前壁纸在界面上使用强调色描边和勾选图标，“当前壁纸”仅作为无障碍值保留。
- 页签栏右侧“壁纸来源”Menu 在两个页签下都可用，可以选择文件夹或单张图片。
- 鼠标停留在普通壁纸区域时不显示文件名气泡。
- 鼠标悬停对应壁纸时只显示无矩形底的“存为组合”图标，位置靠近卡片右上角；键盘聚焦时同样显示并可操作，其他壁纸不显示该入口。
- 鼠标停留在“存为组合”图标时，帮助文字只显示“存为组合”，不包含图片文件名。
- 按住任意壁纸左键并移动时显示原生拖动预览；被拖卡片在网格中保留 16:9 透明空位，其他卡片随预计插入位置实时让位。
- 放到目标上半区插入目标之前，放到下半区插入目标之后；在透明空位或卡片间隙放开时提交最后显示的位置。
- 拖动中按 Escape、把指针移出整个网格或切换文件夹时，预览顺序恢复，不留透明卡片或高亮。
- 能将末尾壁纸移动到第一位，也能将第一张移动到最后一位；普通单击仍只切换壁纸，拖动不会先触发壁纸切换或遮挡“存为组合”。
- 右键菜单可以执行移到最前、向前移动、向后移动和移到最后；首尾不可执行项正确禁用。
- 调整顺序后切换页签或重启 App，顺序仍保持；新图片追加到末尾，删除或改名图片不会打乱其他项，不同文件夹的顺序互不覆盖。
- 退出并重新打开 App 后，文件夹授权和图库恢复。
- 更换文件夹后旧授权释放，新图库正确加载。
- 删除、移动、损坏图片时只影响对应卡片或组合。
- 单显示器和多显示器均应用同一图片；失败时检查是否恢复原壁纸。

## 进入桌面 Space 时自动同步

- 准备两块物理显示器，在主屏创建至少 3 个普通桌面 Space，在外接屏创建至少 2 个普通桌面 Space。
- 从时幕底栏齿轮打开设置，确认“进入桌面空间时自动同步壁纸”默认开启，且页面不再引导开启 macOS 的“在所有空间中显示”。
- 从时幕成功切换一张新壁纸，确认两块显示器的当前桌面立即更新为同一张图片。
- 手动逐个进入主屏和外接屏的普通桌面 Space；每次进入后确认自动变成最后一次在时幕中成功选择的壁纸。
- Mission Control 中尚未进入的 Space 缩略图可以暂时保留旧图；公开 API 不能枚举或立即修改全部未访问 Space，不把该现象判为失败。
- 从“我的组合”应用另一张壁纸和浅色或深色外观，重复多 Space 检查，并确认系统外观正确切换。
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

## 场景组合

- “我的组合”使用纵向列表，每行默认显示缩略图、组合名和外观说明；悬停或键盘聚焦时显示应用入口和操作 Menu。
- 没有组合时显示原生空状态；“前往壁纸库”能够切回壁纸页签。
- 创建“工作／浅色”和“夜晚／深色”，单击后壁纸与外观都正确。
- 编辑名称和外观后保留同一组合身份。
- 删除组合不会删除原图，也不会改变当前桌面。
- 更换当前图库后旧组合仍可用。
- 删除组合原图后显示“图片不可用”，仍可编辑或删除，不能误报应用成功。
- 制造系统失败后核对是否完整恢复；若提示部分恢复失败，检查壁纸与外观实际状态。

## 辅助功能

- VoiceOver 按逻辑顺序读取顶部品牌与外观、反馈、页签、当前内容和底栏。
- VoiceOver 能听到壁纸文件名、场景名、浅色／深色、当前／不可用状态。
- VoiceOver 能听到壁纸的当前位置和总数，并能使用与右键菜单一致的四个排序动作。
- Voice Control“显示名称”覆盖所有按钮；“轻点浅色”“轻点深色”“轻点存为组合”可执行。
- 同名“组合操作”可通过场景名区分。
- Full Keyboard Access 使用 Tab／Shift-Tab 遍历，Space／Return 激活，Escape 关闭 Sheet／Dialog。
- 最大文字尺寸下所有操作仍可通过滚动访问，没有重叠或无出口裁切。
- Dark + Increase Contrast、Reduce Motion、Reduce Transparency、Grayscale 下不丢状态语义。
- Reduce Motion 开启时拖拽排序仍可用，但网格卡片不播放位移动画。

## 稳定性与资源

- 使用至少 30 张大图的真实文件夹，打开弹窗和滚动无明显长时间冻结。
- 快速点击多张壁纸，最终状态与最后一次有效选择一致。
- 连续应用几十次壁纸和组合，不出现缩略图串位、持续内存增长或系统状态交错。
- 反复打开／关闭弹窗后，CPU 不持续异常占用。

## 公证分发

- 在另一台未安装 Xcode 的 Mac 上解压 stapled ZIP。
- Gatekeeper 首次启动通过。
- 文件夹和 Automation 权限能正常出现并持久化。
- Console 中不出现完整用户路径、书签二进制、场景名或 AppleScript 源码日志。
