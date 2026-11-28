# 时幕 Developer ID 发布检查清单

## 发布边界

- 仅用于 Developer ID 官网直接分发，不用于 Mac App Store。
- 不创建 DMG；首个可分发产物为公证并 stapled 的 `Shimu.app`，外层可使用 ZIP。
- 不在仓库保存 Team ID、Apple ID、证书、私钥、API Key 或公证凭据。
- 未完成真实签名、公证和另一台 Mac 的 Gatekeeper 验证前，不得声称“可公开分发”。

## 1. 干净工作区和自动化

> **无签名产物仅用于自动化验证。** 下列带 `CODE_SIGNING_ALLOWED=NO` 的 build/test 命令只能证明源码可编译或测试可运行。生成的 `.app` 不包含运行时 entitlement，不得启动用于文件夹选择、Security-Scoped Bookmark、Automation、Gatekeeper 或发布验收，也不得作为安装包交付给用户。

```bash
rtk git status --short --branch
rtk xcodebuild -project Shimu.xcodeproj -scheme Shimu -destination 'platform=macOS,arch=arm64' -derivedDataPath /tmp/ShimuFollow-Final CODE_SIGNING_ALLOWED=NO build
rtk xcodebuild -project Shimu.xcodeproj -scheme Shimu -destination 'platform=macOS,arch=arm64' -derivedDataPath /tmp/ShimuFollow-Final -only-testing:ShimuTests -resultBundlePath /tmp/ShimuFollow-Final/Unit.xcresult CODE_SIGNING_ALLOWED=NO test
rtk xcodebuild -project Shimu.xcodeproj -scheme Shimu -destination 'platform=macOS,arch=arm64' -derivedDataPath /tmp/ShimuFollow-Final -only-testing:ShimuUITests -resultBundlePath /tmp/ShimuFollow-Final/UI.xcresult test
rtk xcodebuild -project Shimu.xcodeproj -scheme Shimu -configuration Release -destination 'platform=macOS,arch=arm64' -derivedDataPath /tmp/ShimuFollow-Release CODE_SIGNING_ALLOWED=NO build
```

发布回归时，所有命令必须成功；测试结果必须通过 `rtk xcrun xcresulttool get test-results summary --path <结果包路径>` 回读，不能只根据退出码宣称通过。重复运行时使用新的结果包路径。

`/tmp/ShimuFollow-Final`、`/tmp/ShimuFollow-Release` 及其他 `/tmp` DerivedData 中由上述无签名命令生成的 App 都是临时测试产物。真实 Mac 功能验收必须使用独立的正常签名 build，并先按《时幕真实 Mac 人工验收》的“验收构建前置检查”回读签名和 entitlement。

macOS UI 测试还必须真实运行，只有 `build-for-testing` 成功不等于 XCUITest 通过。如果当前 Xcode 持续报告 `DebuggerVersionStore` 或 `no debugger version`，停止 UI 测试并修复／重装对应 Xcode 或 LLDB 组件后重跑；不得把“UI 测试已编译”写成“无障碍审计已通过”。

### 当前状态：壁纸随系统外观切换（2026-11-18）

- 最终源码最近一次完整回归（S7）：152 项单元测试、12 项 UI 测试通过，均为 0 失败、0 跳过。结果包已由 `xcresulttool` 回读：`/tmp/ShimuFollow-S7/Unit-Labeled.xcresult`、`/tmp/ShimuFollow-S7/UI-Labeled.xcresult`。
- S8 的 Debug 与 Release 构建已通过。按 Boo 最新要求停止自动化，不重复运行 S8 全量单测和 UI 测试。若以后补跑，先跑上方命令中的 `ShimuTests`；`ShimuUITests` 会主动控制鼠标与窗口，留到 Mac 空闲时运行。
- 无签名 Release：`/tmp/ShimuFollow-Release/Build/Products/Release/Shimu.app`。签名 Debug 验收产物：`/tmp/ShimuFollow-RuntimeSigned/Build/Products/Debug/Shimu.app`；严格验签通过，Identifier、`LSUIElement` 和 Debug 权限均与基线一致，只用于本机验收。
- S4 在本机实测收到浅／深系统外观 KVO；签名 UI 探针已验证设置窗口宽度及真实系统外观页跳转。人工清单与 Space 结果见[真实 Mac 人工验收](ManualMacAcceptance.md#壁纸绑定与外观跟随人工验收)；目前 Space 结论待确认。
- Xcode 27.2 构建仍有基线已出现的 AppIntents 元数据提示。UI 会话也记录了无调试器版本的诊断，但实际启动并执行测试；以上通过数取自结果包。未做 Developer ID 签名、公证、Gatekeeper 或分发。
- 2026-11-22，`codex/wallpaper-appearance-follow` 多张外观壁纸（`fe33110`、`3c4003d`、`9e2aeee`）：最终单元测试 169 项通过、0 失败、0 跳过（`/tmp/ShimuMulti-Final/Unit.xcresult`）。UI 测试仅编译。无签名 Release 构建成功，未安装。
- 2026-11-23，`codex/wallpaper-appearance-follow` 点选壁纸联动外观（`61e83cb`、`40c0c4e`、`cdb434b`）。最终单元测试 181 项通过、0 失败、0 跳过（`/tmp/ShimuSync-Final/Unit.xcresult`）。UI 测试仅编译，Release 构建成功，未安装。
- 2026-11-23，`codex/wallpaper-appearance-follow` 换壁纸时应用到所有桌面空间（`64ce211`、`5910b09`、`33ed2bc`、`f737f14`、`615e3f6`）。**自此关闭 App Sandbox**，entitlement 只剩 Apple Events Automation；仍只面向 Developer ID 分发。最终单元测试 205 项通过、0 失败、0 跳过（`/tmp/ShimuSpaces-Final/Unit.xcresult`）。UI 测试仅编译。正常签名 Release（`/tmp/ShimuSpaces-InstallRelease`）严格验签通过、entitlement 与源文件一致，已覆盖安装。机制已在 macOS 27.2 实测；系统壁纸记录为私有格式，大版本更新后需复验。
- 2026-11-23，`codex/ai-standby-mode` AI 值守模式（S1–S5 为 `a8e0b55`、`583ed0c`、`9b5ed31`、`d0ab7b0`、`f4fca2f`）。全量单元测试 227 项通过，0 失败，0 跳过（`/tmp/ShimuStandby-Final/Unit.xcresult`）。UI 测试仅编译，Release 与签名 Debug 验收构建成功，未覆盖安装。S0 已实测系统调用；应用菜单目视检查及九项现场验收均待 Boo 回到 Mac 后执行。暗屏截图尚缺权限。私有亮度与外屏接口用于本机或 Developer ID 直发，macOS 升级后需复验。
- 2026-11-23，`codex/ai-standby-mode` 值守模式改版（`1c987c2`、`e6ad288` 及本条文档提交）：删除会立即锁屏的熄屏值守，只保留调暗内建屏、断开外接屏、不睡眠不锁屏的值守；新增连按三下 Esc 结束值守，需要「输入监控」权限，未授权时开始前引导。全量单元测试 234 项通过，0 失败，0 跳过（`/tmp/ShimuEsc-S3/Unit.xcresult`）。UI 测试仅编译，无签名 Release 构建成功。Esc 退出与授权流程需 Boo 现场验收。
- 2026-11-24，`codex/standby-dim-all` 新增「全部调暗」值守（`204ba95`、`ed31acc`、`c9d032a` 及本条文档提交）：外接显示器经 DDC/CI 调背光，值守中开盖后内建屏同样压暗，离线屏幕的原亮度等其亮起再恢复。全量单元测试 247 项通过，0 失败，0 跳过（`/tmp/ShimuDim-S3.xcresult`）。UI 测试仅编译。DDC 已在 27D1U 实测读写；合盖、开盖、截屏与锁屏表现需 Boo 现场验收。DDC 走私有 IOAVService，macOS 升级后需复验，两台同型号显示器不调节。同日补充颜色压暗（`CGSetDisplayTransferByTable` 缩放到 15%，每 2 秒复查），外接屏最暗档与 MonitorControl 一致；单元测试 250 项通过，0 失败，0 跳过（`/tmp/ShimuDim-Gamma.xcresult`）。随后把屏幕变化后的重新压暗改为立即执行并在 3 秒内每 0.1 秒复查，开合盖的闪亮由一两秒缩到零点几秒（预估，待现场确认）；单元测试 252 项通过，0 失败，0 跳过（`/tmp/ShimuDim-Burst.xcresult`）。2026-11-25 修复与 MonitorControl 的冲突：开合盖后 MonitorControl 把压暗后的颜色当成满亮度，结束值守后拉到最亮仍很暗；改为结束全部调暗和崩溃恢复时广播 ColorSync 显示器配置变化通知，让它重新取样。单元测试 253 项通过，0 失败，0 跳过（`/tmp/ShimuDim-Announce2.xcresult`）。
- 2026-11-27，`codex/beijing-wallpaper-schedule` 完成北京时间定时切换。S1 调度核心 `55927e0`、S2 值守与原有外观联动 `45bce29`、S3 设置页 `23af988`、S4 并发复检修正 `caae80c`。最终回读 `/tmp/ShimuSchedule-Final/Unit.xcresult`，277 项单元测试通过，0 失败，0 跳过。UI 测试仅编译，Release 验证构建通过。未覆盖安装，睡眠或值守后真实多屏补切及 VoiceOver 操作待真机验收，清单见 [人工验收文档](ManualMacAcceptance.md#按北京时间定时切换外观与壁纸2026-11-新增)。

### 历史记录：组合移除 S2 完成（2026-10-26）

组合运行代码已完整移除：删除 26 个组合模型／服务文件、4 个专属测试文件及 AppModel 的组合状态、注入和方法。保留现有全局忙状态、快速选择合并、授权、排序、独立外观及 Space 同步；共享服务、配置、Info.plist 和 entitlements 与规划基线无差异。旧 desktop-scenes.json 不再被读取或写入，没有新增清理或迁移代码；未对真实用户旧文件做前后校验。

验证结果：

- 全量剩余单元测试 118 项通过，0 失败／跳过：`/tmp/Shimu-RemoveScenes-S2-Unit.xcresult`。已逐项回读计划指定的 7 个关键 AppModel 用例为 Passed。
- UI 首轮 8 项通过、2 项失败：`/tmp/Shimu-RemoveScenes-S2-UI.xcresult`。失败是鼠标停留触发的 macOS HelpTag 无描述，日志显示两次均为同一位置的 HelpTag，非组合数据或界面标签缺失。
- 新增主动悬停外观按钮的回归用例，修复前实测失败于相同问题：`/tmp/Shimu-RemoveScenes-S2-Hover-Red.xcresult`。
- 审计前把鼠标移到静态“壁纸库”标题并等待 HelpTag 消失，不增加审计豁免。修正后完整 UI 套件 11 项通过（5 项无障碍＋6 项关键流程），0 失败／跳过：`/tmp/Shimu-RemoveScenes-S2-UI-R2.xcresult`。结果包已由 xcresulttool 回读。
- Debug 测试构建及 Release 构建通过；Release DerivedData：`/tmp/Shimu-RemoveScenes-S2-Release`。生产源码无组合符号或文案，Release 可执行文件未检出组合类型／文件名或 Debug fixture 字符串。
- SwiftUI Pro 完成审计并复审这轮优化：`ShimuUITests/ShimuAccessibilityUITests.swift` 原先直接审计、依赖上个用例遗留的鼠标位置；现在建立无提示气泡的明确前置状态，并用正向气泡出现断言和完整审计覆盖回归。全仓库仅一个 performAccessibilityAudit 入口，所有场景均通过该入口。本步范围内无剩余阻断项。
- 未执行模拟器目视、真实 Mac 人工验收、安装替换、公证或发布。无签名 Release 产物仅用于编译验证。

### 组合移除 S1 阶段记录（2026-10-26）

界面直接展示壁纸库，组合视图和页签模型已删除；内部组合服务暂留至 S2，旧数据不清理。UI 测试已改为当前的外观切换按钮，并删除组合专属审计豁免。

Debug 与 Release 构建通过（Xcode 27.0，DerivedData：`/tmp/Shimu-RemoveScenes-S1-Debug`、`/tmp/Shimu-RemoveScenes-S1-Release`）。10 项 UI 测试通过，其中 4 项无障碍审计、6 项关键流程；`xcresulttool get test-results summary` 回读为 Passed、0 失败、0 跳过，结果：`/tmp/Shimu-RemoveScenes-S1-UI.xcresult`。Xcode 输出 debugger version 查询警告，但测试实际执行完成，结果包无 runtime warning。

SwiftUI Pro 审计：本步范围内未发现阻断项。已核对删除的选择／悬停／焦点状态、错误 alert 的 Binding、壁纸 Button 与缩略图 task、排序辅助动作、静态标题语义和共享服务边界；组合专属审计豁免已移除，未扩大过滤。外观测试改用 `appearance.toggle` 及真实浅深色值，并等待异步状态。

未执行模拟器目视、真实 Mac 人工验收或发布。

### 历史验证记录（以下为 2026-08-28 原始记录）

历史验证记录（2026-08-28）：默认 Xcode 26.6 能完成 UI test build，但在启动前受 `DebuggerVersionStore/no debugger version` 阻塞；同一源码改用本机 Xcode 27 beta 后，5 个状态无障碍审计和 1 个关键流程测试共 6 项全部通过，结果包为 `/tmp/Shimu-Step5-AllUI-Final-3.xcresult`。测试框架另报告 2 条 `[Internal]` QoS priority-inversion runtime warning，未关联到测试失败或应用源码。全量单元测试 60 项、参数化运行 63 次通过，结果包为 `/tmp/Shimu-Step5-Unit-Final-2.xcresult`；无签名 Release build 同轮通过。以上 `/tmp` 路径都是临时证据，不属于发布物。

本轮故障修复验证记录（2026-08-28）：全量单元测试 60 项、参数化运行 63 次通过，结果包为 `/tmp/Shimu-Final-Step3-Unit.xcresult`；Xcode 27 beta 真实运行 6 个状态无障碍审计和 2 个关键流程测试，共 8 项、0 失败，结果包为 `/tmp/Shimu-Final-Step3-UI.xcresult`。UI 测试框架仍报告 2 条 `[Internal]` QoS priority-inversion runtime warning，未关联到失败或具体 App 源码。正常签名的 Debug 与 Release build 均通过，产物分别位于 `/tmp/Shimu-Final-Step3-Debug/Build/Products/Debug/Shimu.app` 和 `/tmp/Shimu-Final-Release-Step3/Build/Products/Release/Shimu.app`；两者签名 Identifier 均为 `com.alcolife.shimu`，完整包含 Sandbox、用户选择只读文件、App-scoped bookmark 和 Apple Events entitlement，严格签名验证通过。Release 未包含 UI 测试场景、测试窗口标题或测试壁纸 fixture 字符串。

本轮菜单栏 UI 重构验证记录（2026-08-28）：全量单元测试 60 项、参数化运行 63 次、0 失败，结果包为 `/tmp/Shimu-MenuBar-Step3-Unit.xcresult`；Xcode 27 beta 真实运行 6 个状态无障碍审计和 5 个关键流程测试，共 11 项、0 失败，结果包为 `/tmp/Shimu-MenuBar-Step3-UI-Final.xcresult`。SwiftUI Pro 调整组合菜单 Voice Control input label 后，6 个无障碍场景再次全部通过，结果包为 `/tmp/Shimu-MenuBar-Step3-Accessibility-Final.xcresult`。关键流程覆盖外观权限说明、组合创建／应用／编辑／删除、壁纸与组合页签、空组合返回壁纸库和退出进程。测试框架仍报告 2 条 `[Internal]` QoS priority-inversion runtime warning，未关联到测试失败或具体 App 源码。正常构建的 Debug 与 Release 产物分别位于 `/tmp/Shimu-MenuBar-Step3-Debug/Build/Products/Debug/Shimu.app` 和 `/tmp/Shimu-MenuBar-Step3-Release/Build/Products/Release/Shimu.app`；Release 严格签名校验通过，Info.plist 为 `com.alcolife.shimu`、版本 `0.1.0`、最低 macOS 14、`LSUIElement=true`。Release 未包含 `SHIMU_UI_TEST_SCENARIO`、`时幕 UI 测试` 或 `wallpaper-1.jpg` 字符串。

本轮 Debug/Release 仅为本机 ad-hoc 签名，`TeamIdentifier` 为空且 Release 仍带开发调试 entitlement，不是公开分发物。Keychain 当前只有 Apple Development 与 Apple Distribution 身份，没有 `Developer ID Application`；Developer ID 签名、公证、staple、Gatekeeper 和另一台 Mac 验证均未执行。Boo 已在正确签名 App 中确认壁纸文件夹可读取、macOS 全局浅色／深色可切换；按 Boo 要求，后续真实屏幕点击验收跳过，场景组合、重启恢复、Automation 拒绝／恢复和辅助技术实机项目仍待安装后人工验收。

UI 审计只过滤精确匹配的框架伪元素：`NSHostingController` 根容器、SwiftUI sheet 容器、模态弹窗背后的不可操作主窗口控件、系统 Touch Bar 镜像，以及已由可读子按钮覆盖的布局容器。菜单和场景操作另外通过实际点击流程验证；这些过滤不能替代 VoiceOver、Voice Control 和 Full Keyboard Access 的真实 Mac 验收。

## 2. 签名前置条件

```bash
rtk security find-identity -v -p codesigning
rtk asc auth status
```

必须同时满足：

- Keychain 中存在有效的 `Developer ID Application` 身份。
- `asc auth status` 正常，或已经通过 `xcrun notarytool store-credentials ShimuNotary` 保存可用凭据。
- Xcode Signing 中选择正确 Team；Team ID 不写入 Git。

任一条件不满足时停止，不生成伪签名发布物。

## 3. Archive 和 Developer ID Export

```bash
rtk xcodebuild -project Shimu.xcodeproj -scheme Shimu -configuration Release -destination 'generic/platform=macOS' -archivePath /tmp/Shimu.xcarchive archive
rtk xcodebuild -exportArchive -archivePath /tmp/Shimu.xcarchive -exportPath /tmp/ShimuExport -exportOptionsPlist Config/DeveloperIDExportOptions.plist
```

核验导出签名：

```bash
rtk codesign -dvvv /tmp/ShimuExport/Shimu.app
rtk codesign --verify --deep --strict --verbose=2 /tmp/ShimuExport/Shimu.app
```

必须看到 Developer ID Application authority、Hardened Runtime 和 secure timestamp。

## 4. ZIP 与公证

```bash
rtk ditto -c -k --keepParent /tmp/ShimuExport/Shimu.app /tmp/Shimu.zip
rtk asc notarization submit --file /tmp/Shimu.zip --wait
```

如果使用现有 `ShimuNotary` keychain profile：

```bash
rtk xcrun notarytool submit /tmp/Shimu.zip --keychain-profile ShimuNotary --wait
```

两种公证方式只选一种。结果必须为 Accepted；失败时读取开发者日志，不反复盲目提交。

## 5. Staple 与 Gatekeeper

```bash
rtk xcrun stapler staple /tmp/ShimuExport/Shimu.app
rtk xcrun stapler validate /tmp/ShimuExport/Shimu.app
rtk spctl --assess --type execute --verbose /tmp/ShimuExport/Shimu.app
```

`spctl` 必须显示 accepted。随后重新压缩 stapled App：

```bash
rtk ditto -c -k --keepParent /tmp/ShimuExport/Shimu.app /tmp/Shimu-stapled.zip
```

## 6. 安装与回滚

### 本机覆盖安装的签名

本机安装必须用 Apple Development 证书签名，不能用临时签名（Sign to Run Locally）。临时签名的指定要求是 cdhash，每次构建都会变；「输入监控」「自动化」等隐私授权按指定要求匹配，换版本后系统设置里开关仍显示打开，实际却判为未授权（2026-11-23 实测：授权记录 cdhash `0c52722e…`，新装版本 `d1a7b2c7…`，`CGPreflightListenEventAccess` 返回 false）。

```bash
rtk xcodebuild -project Shimu.xcodeproj -scheme Shimu -configuration Release \
  -destination 'platform=macOS,arch=arm64' -derivedDataPath /tmp/Shimu-InstallRelease \
  CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM=<YOUR_TEAM_ID> CODE_SIGN_IDENTITY="Apple Development" \
  PROVISIONING_PROFILE_SPECIFIER= CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO build
codesign -dr - /tmp/Shimu-InstallRelease/Build/Products/Release/Shimu.app
```

`designated` 必须是 `identifier "com.alcolife.shimu" and anchor apple generic and certificate leaf[subject.CN] = ...`，出现 `cdhash H"..."` 说明仍是临时签名，不得安装。从临时签名首次切到证书签名时，旧授权记录不再匹配，需要 `tccutil reset ListenEvent com.alcolife.shimu` 后重新授权一次；此后更新不再丢授权。

### 发布验收

- 在另一台未安装 Xcode 的真实 Mac 解压并首次启动。
- 验证 Gatekeeper、文件夹选择、Automation 授权、壁纸、独立外观切换及 Space 同步；确认组合入口已移除。
- 按人工验收文档检查绑定设置和角标、外部切换外观后的壁纸、重启对账、菜单栏单次写入、自动跟随开关，以及进入另一桌面 Space 时的壁纸。记录 Space 是否在未操作系统「在所有空间中显示」的情况下跟随。
- 发现发布阻断时停止分发；保留上一份已验证 ZIP，不覆盖旧发布物。
- 代码回滚使用 `git revert <commit>`，不 reset、rebase 或 force-push。
- Git 回滚不会自动恢复用户当前壁纸、外观或本机 `desktop-scenes.json`。
