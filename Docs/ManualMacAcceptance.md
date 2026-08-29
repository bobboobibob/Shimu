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
- Release 启动不会出现“时幕 UI 测试”窗口或测试数据。

## 壁纸文件夹与图片

- 选择包含 JPEG、PNG、HEIC 的文件夹后，只展示第一层支持图片。
- 退出并重新打开 App 后，文件夹授权和图库恢复。
- 更换文件夹后旧授权释放，新图库正确加载。
- 删除、移动、损坏图片时只影响对应卡片或组合。
- 单显示器和多显示器均应用同一图片；失败时检查是否恢复原壁纸。

## 系统外观与 Automation

- 首次选择浅色或深色时，先出现时幕解释，再出现 macOS Automation 授权。
- 允许后浅色、深色均真实改变 macOS 全局外观。
- 拒绝、在系统设置撤销、重新允许和重试路径均有明确反馈。
- 外观权限失败时，壁纸图库仍可浏览和切换。

## 场景组合

- 创建“工作／浅色”和“夜晚／深色”，单击后壁纸与外观都正确。
- 编辑名称和外观后保留同一组合身份。
- 删除组合不会删除原图，也不会改变当前桌面。
- 更换当前图库后旧组合仍可用。
- 删除组合原图后显示“图片不可用”，仍可编辑或删除，不能误报应用成功。
- 制造系统失败后核对是否完整恢复；若提示部分恢复失败，检查壁纸与外观实际状态。

## 辅助功能

- VoiceOver 按逻辑顺序读取标题、组合、外观、图库和操作。
- VoiceOver 能听到壁纸文件名、场景名、浅色／深色、当前／不可用状态。
- Voice Control“显示名称”覆盖所有按钮；“轻点浅色”“轻点深色”“轻点存为组合”可执行。
- 同名“组合操作”可通过场景名区分。
- Full Keyboard Access 使用 Tab／Shift-Tab 遍历，Space／Return 激活，Escape 关闭 Sheet／Dialog。
- 最大文字尺寸下所有操作仍可通过滚动访问，没有重叠或无出口裁切。
- Dark + Increase Contrast、Reduce Motion、Reduce Transparency、Grayscale 下不丢状态语义。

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
