# 时幕发布清单

## 发布前

- 核对 `MARKETING_VERSION` 与计划标签，检查更新日志。确认 main 的 CI 已通过，单元测试有实际执行、0 失败、0 跳过。[本地测试命令](../CONTRIBUTING.md)
- 在 macOS 和真实显示器上记录与本次版本相关的项目，区分已验、失败和待验。[人工验收清单](ManualMacAcceptance.md)
- 发布前检查 Info.plist 的 bundle ID、最低系统版本、版本号、隐私说明。Release 的授权应与 `Shimu/Resources/Shimu.entitlements` 相符。

## 默认分发 · Ad-hoc

1. 在已测试的 main 提交上创建并推送与应用版本一致的标签，如 `git tag v0.1.0 && git push origin v0.1.0`。如手动启动 Release 工作流，请在运行选择器中选已有版本标签。
2. [Release 工作流](../.github/workflows/release.yml) 编译 arm64 应用，写入 GPL 全文并附加项目 entitlements 做 Ad-hoc 签名。工作流用 `hdiutil` 创建名为 Shimu 的压缩只读磁盘镜像（UDZO），只读挂载复验后上传 DMG 和 SHA-256 校验和。两份资产就绪后才发布草稿。
3. 核对 Release 标签、源码版本及双语安装说明。从该 Release 下载 DMG 与 `SHA256SUMS.txt` 到同一空目录。在对应标签的源码根目录运行以下命令，将 `downloads` 改为实际路径。

```bash
tag=v0.1.0
downloads="$HOME/Downloads/Shimu-$tag"
(cd "$downloads" && shasum -a 256 -c SHA256SUMS.txt) &&
  bash .github/scripts/verify-dmg.sh "$downloads/Shimu-$tag-macOS-arm64.dmg" "$tag"
```

应看到校验和 `OK`、磁盘镜像校验通过、应用签名有效、`Signature=adhoc` 和磁盘已推出。脚本只读挂载镜像，检查 `Applications` 链接目标、bundle ID、版本、arm64 架构和 GPL 全文，并将签名中的 XML entitlements 与项目文件逐项比对。最后用另一台 Mac 从浏览器下载，验证拖入「应用程序」、首次打开、覆盖更新及重新授权。[安装说明](../README.md)

## 可选分发 · Developer ID 与公证

有 Developer ID Application 证书的维护者可选择此路径。复制 `Config/LocalSigning.xcconfig.example` 为 `Config/LocalSigning.xcconfig` 并填写团队 ID。在钥匙串中为 notarytool 配置 `ShimuNotary`。以下命令从仓库根目录运行，使用 Bash，并将 `identity` 设为钥匙串中的完整证书名称。

```bash
set -euo pipefail
identity='Developer ID Application: YOUR NAME (YOUR_TEAM_ID)'
out=$(mktemp -d)
tag=v0.1.0
name="Shimu-$tag-macOS-arm64.dmg"
dmg="$out/$name"
xcodebuild -project Shimu.xcodeproj -scheme Shimu -configuration Release \
  -destination 'generic/platform=macOS' -xcconfig Config/LocalSigning.xcconfig \
  -archivePath "$out/Shimu.xcarchive" ARCHS=arm64 archive
xcodebuild -exportArchive -archivePath "$out/Shimu.xcarchive" \
  -exportPath "$out/export" -exportOptionsPlist Config/DeveloperIDExportOptions.plist
mkdir "$out/staging"
app="$out/staging/Shimu.app"
ditto "$out/export/Shimu.app" "$app"
mkdir -p "$app/Contents/Resources"
install -m 644 LICENSE "$app/Contents/Resources/LICENSE"
codesign --force --sign "$identity" --timestamp --options runtime \
  --preserve-metadata=identifier,entitlements "$app"
codesign --verify --deep --strict --verbose=2 "$app"
codesign -dvvv "$app"
codesign -d --entitlements - --xml "$app"
ln -s /Applications "$out/staging/Applications"
hdiutil create -volname Shimu -srcfolder "$out/staging" -format UDZO "$dmg"
codesign --sign "$identity" --timestamp "$dmg"
xcrun notarytool submit "$dmg" --keychain-profile ShimuNotary --wait
```

核对应用签名身份、Hardened Runtime、时间戳及 Apple Events entitlement。公证状态为 `Accepted` 后，为 DMG 附加票据，再验证 Gatekeeper、只读挂载内容与最终校验和。[Apple 磁盘镜像分发指南](https://developer.apple.com/documentation/xcode/packaging-mac-software-for-distribution)

```bash
xcrun stapler staple "$dmg"
xcrun stapler validate "$dmg"
codesign --verify --strict --verbose=2 "$dmg"
spctl --assess --type open --context context:primary-signature --verbose "$dmg"
hdiutil verify "$dmg"
(
  mountpoint=$(mktemp -d)
  hdiutil attach -readonly -nobrowse -mountpoint "$mountpoint" "$dmg"
  trap 'hdiutil detach "$mountpoint"' EXIT
  app="$mountpoint/Shimu.app"
  [[ "$(readlink "$mountpoint/Applications")" == /Applications ]]
  [[ "$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")" == "${tag#v}" ]]
  [[ "$(lipo -archs "$app/Contents/MacOS/Shimu")" == arm64 ]]
  cmp LICENSE "$app/Contents/Resources/LICENSE"
  codesign --verify --deep --strict --verbose=2 "$app"
  codesign -d --entitlements - --xml "$app"
  spctl --assess --type execute --verbose "$app"
)
(cd "$out" && shasum -a 256 "$name" > SHA256SUMS.txt && shasum -a 256 -c SHA256SUMS.txt)
```

发布 `$dmg` 和同目录的 `SHA256SUMS.txt`，在 Release 说明中标明 Developer ID 签名、公证和 arm64 架构。
