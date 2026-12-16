#!/bin/bash
set -euo pipefail
export PATH="/usr/bin:/bin:/usr/sbin:/sbin"

REPO="llouis0622/git-check"
BASE="https://github.com/$REPO/releases/latest/download"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

fetch() {
    curl --fail --silent --show-error --location --proto '=https' --tlsv1.2 --max-filesize 16777216 -o "$WORK/$1" "$BASE/$1"
}

fetch GitCheck.zip
fetch GitCheck.zip.sha256
(cd "$WORK" && shasum -a 256 -c GitCheck.zip.sha256 >/dev/null)
ditto -x -k "$WORK/GitCheck.zip" "$WORK/unpacked"
codesign --verify --strict --deep "$WORK/unpacked/GitCheck.app"
[[ "$(plutil -extract CFBundleIdentifier raw "$WORK/unpacked/GitCheck.app/Contents/Info.plist")" == "io.github.llouis0622.gitcheck" ]]

pkill -x GitCheck 2>/dev/null || true
rm -rf /Applications/GitCheck.app
ditto "$WORK/unpacked/GitCheck.app" /Applications/GitCheck.app
open /Applications/GitCheck.app
echo "Git Check $(plutil -extract CFBundleShortVersionString raw /Applications/GitCheck.app/Contents/Info.plist) installed"
