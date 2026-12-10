#!/bin/bash
set -euo pipefail

app=${1:?expected Shimu.app path}
tag=${2:?expected version tag}
[[ -d "$app" && ! -L "$app" ]]
plist="$app/Contents/Info.plist"
[[ "$(plutil -extract CFBundleIdentifier raw "$plist")" == com.alcolife.shimu ]]
[[ "$(plutil -extract CFBundleShortVersionString raw "$plist")" == "${tag#v}" ]]
[[ "$(lipo -archs "$app/Contents/MacOS/Shimu")" == arm64 ]]
cmp LICENSE "$app/Contents/Resources/LICENSE"

icon_file=$(plutil -extract CFBundleIconFile raw "$plist")
[[ -n "$icon_file" ]]
[[ "$icon_file" == *.icns ]] || icon_file="${icon_file}.icns"
[[ -s "$app/Contents/Resources/$icon_file" ]]
[[ -s "$app/Contents/Resources/Assets.car" ]]

codesign --verify --deep --strict --verbose=2 "$app"
codesign -dvv "$app" 2>&1 | grep -Fx 'Signature=adhoc'
expected=$(plutil -convert json -o - Shimu/Resources/Shimu.entitlements | jq -ceS .)
actual=$(codesign -d --entitlements - --xml "$app" | plutil -convert json -o - - | jq -ceS .)
[[ -n "$expected" && "$expected" == "$actual" ]]
