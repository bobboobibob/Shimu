# 时幕发布清单

## 发布前

- 核对 `MARKETING_VERSION` 与计划标签，检查更新日志。确认 main 的 CI 已通过，单元测试有实际执行、0 失败、0 跳过。[本地测试命令](../CONTRIBUTING.md)
- 在 macOS 和真实显示器上记录与本次版本相关的项目，区分已验、失败和待验。[人工验收清单](ManualMacAcceptance.md)
- 发布前检查 Info.plist 的 bundle ID、最低系统版本、版本号、隐私说明。Release 的授权应与 `Shimu/Resources/Shimu.entitlements` 相符。

## 默认分发 · Ad-hoc

1. 在已测试的 main 提交上创建并推送与应用版本一致的标签，如 `git tag v0.1.0 && git push origin v0.1.0`。如手动启动 Release 工作流，请在运行选择器中选已有版本标签。
2. [Release 工作流](../.github/workflows/release.yml) 在 macOS arm64 上编译，附加项目 entitlements 并 Ad-hoc 签名，严格验签后用 ditto 压缩并生成校验和。此流程无需证书或公证凭据。
3. 打开生成的 Release，确认标签、源码版本、双语首次打开说明、ZIP 和 `SHA256SUMS.txt`。把两份资产下载到同一空目录，执行以下检查。

```bash
shasum -a 256 -c SHA256SUMS.txt
ditto -x -k Shimu-v0.1.0-macOS-arm64.zip .
codesign --verify --deep --strict --verbose=2 Shimu.app
codesign -dvv Shimu.app
codesign -d --entitlements - Shimu.app
lipo -archs Shimu.app/Contents/MacOS/Shimu
```

应看到 Ad-hoc 签名、`com.alcolife.shimu`、Apple Events entitlement 和 `arm64`。在另一台 Mac 上使用浏览器下载验证首次打开、覆盖更新及重新授权。[安装说明](../README.md)

## 可选分发 · Developer ID 与公证

有 Developer ID Application 身份的维护者可选择此路径。先确认钥匙串中的签名身份、团队、Hardened Runtime 及公证配置。将自己的 team 写入忽略提交的 `Config/LocalSigning.xcconfig`，在钥匙串中为 notarytool 配置 `ShimuNotary`。以下命令从仓库根目录运行。

```bash
out="$PWD/DerivedData/distribution"
mkdir -p "$out"
xcodebuild -project Shimu.xcodeproj -scheme Shimu -configuration Release \
  -destination 'generic/platform=macOS' -xcconfig Config/LocalSigning.xcconfig \
  -archivePath "$out/Shimu.xcarchive" archive
xcodebuild -exportArchive -archivePath "$out/Shimu.xcarchive" \
  -exportPath "$out/export" -exportOptionsPlist Config/DeveloperIDExportOptions.plist
app="$out/export/Shimu.app"
codesign --verify --deep --strict --verbose=2 "$app"
codesign -dvvv "$app"
codesign -d --entitlements - "$app"
ditto -c -k --keepParent "$app" "$out/notarization.zip"
xcrun notarytool submit "$out/notarization.zip" --keychain-profile ShimuNotary --wait
```

检查签名的 Developer ID Application、Hardened Runtime、secure timestamp 及 entitlement。公证结果为 Accepted 后，附加公证票据并重新打包。

```bash
xcrun stapler staple "$app"
xcrun stapler validate "$app"
spctl --assess --type execute --verbose "$app"
ditto -c -k --keepParent "$app" "$out/Shimu-notarized.zip"
```

验证 Gatekeeper 接受签名，并对最终 ZIP 重新计算校验和。在 Release 中标出分发方式和架构。
