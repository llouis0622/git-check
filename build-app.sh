#!/bin/bash
set -euo pipefail
export PATH="/usr/bin:/bin:/usr/sbin:/sbin"
cd "$(dirname "$0")"

APP="GitCheck.app"
VERSION="$(tr -d '[:space:]' < VERSION)"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

if [[ "${UNIVERSAL:-0}" == "1" ]]; then
    BINS=()
    for ARCH in arm64 x86_64; do
        FLAGS=(-c release --build-system native --triple "$ARCH-apple-macosx14.0")
        swift build "${FLAGS[@]}"
        BINS+=("$(swift build "${FLAGS[@]}" --show-bin-path)")
    done
    lipo -create "${BINS[0]}/GitCheck" "${BINS[1]}/GitCheck" -output "$APP/Contents/MacOS/GitCheck"
else
    FLAGS=(-c release --build-system native)
    swift build "${FLAGS[@]}"
    cp "$(swift build "${FLAGS[@]}" --show-bin-path)/GitCheck" "$APP/Contents/MacOS/GitCheck"
fi

strip -x "$APP/Contents/MacOS/GitCheck"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
PLIST="$APP/Contents/Info.plist"
cp Resources/Info.plist "$PLIST"
plutil -replace CFBundleShortVersionString -string "$VERSION" "$PLIST"
plutil -replace CFBundleVersion -string "$VERSION" "$PLIST"
codesign --force --options runtime --sign - "$APP"
echo "built $APP ($VERSION)"

if [[ "${1:-}" == "--install" ]]; then
    pkill -x GitCheck 2>/dev/null || true
    rm -rf "/Applications/$APP"
    cp -R "$APP" /Applications/
    open "/Applications/$APP"
    echo "installed /Applications/$APP"
fi
