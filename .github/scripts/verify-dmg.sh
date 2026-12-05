#!/bin/bash
set -euo pipefail

dmg=${1:?expected disk image path}
tag=${2:?expected version tag}
hdiutil verify "$dmg"
mountpoint=$(mktemp -d)
attached=false
cleanup() {
  if [[ "$attached" == true ]]; then
    hdiutil detach "$mountpoint" || exit 1
  fi
  if [[ -d "$mountpoint" ]]; then rmdir "$mountpoint"; fi
}
trap cleanup EXIT
trap 'exit 1' HUP INT TERM

hdiutil attach -nobrowse -readonly -mountpoint "$mountpoint" "$dmg"
attached=true
[[ -L "$mountpoint/Applications" && "$(readlink "$mountpoint/Applications")" == /Applications ]]
bash .github/scripts/verify-release-app.sh "$mountpoint/Shimu.app" "$tag"
