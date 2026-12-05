# Contributing to Shimu / 贡献指南

需要 macOS、Xcode 26+ 和 Swift 6.2+。项目没有第三方依赖。打开 `Shimu.xcodeproj`，选择 **Shimu → My Mac** 后按 ⌘R。从 Finder 运行发布版的步骤见 [README](README.md)。

## Build and test

Run from the repository root. Use a fresh result bundle path on each run.

```bash
xcodebuild -project Shimu.xcodeproj -scheme Shimu -configuration Debug \
  -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO build
xcodebuild -project Shimu.xcodeproj -scheme Shimu -configuration Release \
  -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO build
xcodebuild -project Shimu.xcodeproj -scheme Shimu -configuration Debug \
  -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO -parallel-testing-enabled NO \
  -only-testing:ShimuTests -resultBundlePath DerivedData/Unit.xcresult test
xcrun xcresulttool get test-results summary --path DerivedData/Unit.xcresult
```

Run UI tests in a logged-in graphical session with Xcode permitted to control the test runner. Xcode can sign locally on your Mac.

```bash
xcodebuild -project Shimu.xcodeproj -scheme Shimu -configuration Debug \
  -destination 'platform=macOS' -parallel-testing-enabled NO \
  -only-testing:ShimuUITests -resultBundlePath DerivedData/UI.xcresult test
```

本地证书签名可复制 `Config/LocalSigning.xcconfig.example` 为 `Config/LocalSigning.xcconfig`，填写自己的 Team ID，再给构建命令加上 `-xcconfig Config/LocalSigning.xcconfig`。覆盖版隐私授权、显示器恢复、Space 和 VoiceOver 的实机步骤见[人工验收](Docs/ManualMacAcceptance.md)。

## Changes and pull requests

延续同目录 Swift 命名、缩进与 actor 隔离方式。保持改动范围集中；修复行为缺陷时优先用现有测试覆盖回归。PR 请说明用户可观察到的变化、复现方式及验证结果。涉及显示器时附上 macOS 版本、芯片和显示器连接方式。请使用脱敏后的日志或截图。

Use the surrounding Swift conventions and keep each change focused. Explain the user-visible behavior and how you verified it. Report hardware checks separately from automated tests. For private security reports see [SECURITY.md](SECURITY.md).
