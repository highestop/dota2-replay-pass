#!/bin/bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PROJECT_DIR"

NAME="$(python3 -c 'import json; print(json.load(open("app-version.json"))["name"])')"
BUNDLE_ID="$(python3 -c 'import json; print(json.load(open("app-version.json"))["bundleId"])')"
VERSION="$(python3 -c 'import json; print(json.load(open("app-version.json"))["version"])')"
BUILD_NUM="$(python3 -c 'import json; print(json.load(open("app-version.json"))["build"])')"

STAGE_DIR="$PROJECT_DIR/work/artifacts.noindex/release"
STAGE_APP="$STAGE_DIR/$NAME.app"
INSTALL_DIR="$HOME/Applications"
INSTALL_APP="$INSTALL_DIR/$NAME.app"
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"

mkdir -p "$STAGE_DIR" "$INSTALL_DIR"

# 1. Compile the Icon Composer app icon (Assets.car plus an .icns fallback for older macOS)
ICONS_DIR="$PROJECT_DIR/work/artifacts.noindex/icons"
rm -rf "$ICONS_DIR"
mkdir -p "$ICONS_DIR"
xcrun actool "$PROJECT_DIR/Support/AppIcon.icon" --compile "$ICONS_DIR" \
    --platform macosx --minimum-deployment-target 14.0 --app-icon AppIcon \
    --output-partial-info-plist "$ICONS_DIR/AppIcon-Info.plist" \
    --output-format human-readable-text --warnings --errors >/dev/null

# 2. Build Release binary
swift build -c release --product Dota2ReplayPass
BIN_DIR="$(swift build -c release --show-bin-path)"
BIN_PATH="$BIN_DIR/Dota2ReplayPass"

# 3. Assemble staging .app bundle
if [ -d "$STAGE_APP" ]; then
    "$LSREGISTER" -u "$STAGE_APP" 2>/dev/null || true
    rm -rf "$STAGE_APP"
fi

mkdir -p "$STAGE_APP/Contents/MacOS" "$STAGE_APP/Contents/Resources"
cp "$BIN_PATH" "$STAGE_APP/Contents/MacOS/Dota2ReplayPass"
xcrun strip -S -x "$STAGE_APP/Contents/MacOS/Dota2ReplayPass"

cp "$ICONS_DIR/AppIcon.icns" "$STAGE_APP/Contents/Resources/AppIcon.icns"
cp "$ICONS_DIR/Assets.car" "$STAGE_APP/Contents/Resources/Assets.car"

# Copy translations
cp -R "$PROJECT_DIR"/Support/*.lproj "$STAGE_APP/Contents/Resources/"

# Copy fonts, icons, offline hero portraits, item icons, and catalog.json
cp -R "$PROJECT_DIR/Sources/Dota2ReplayPass/Resources" "$STAGE_APP/Contents/Resources/Resources"

python3 - "$STAGE_APP" "$NAME" "$BUNDLE_ID" "$VERSION" "$BUILD_NUM" <<'PY'
import plistlib, sys
from pathlib import Path

app, name, bundle_id, version, build_num = sys.argv[1:]
plist = {
    "CFBundleExecutable": "Dota2ReplayPass",
    "CFBundleIdentifier": bundle_id,
    "CFBundleName": name,
    "CFBundleDisplayName": name,
    "CFBundleIconFile": "AppIcon.icns",
    "CFBundleIconName": "AppIcon",
    "CFBundlePackageType": "APPL",
    "CFBundleShortVersionString": version,
    "CFBundleVersion": build_num,
    "CFBundleDevelopmentRegion": "en",
    "CFBundleLocalizations": ["en", "zh-Hans"],
    "LSMinimumSystemVersion": "14.0",
    "LSUIElement": True,
    "NSHighResolutionCapable": True,
    "NSPrincipalClass": "NSApplication",
    "NSHumanReadableCopyright": "Copyright © 2026 highestop",
}
(Path(app) / "Contents/Info.plist").write_bytes(plistlib.dumps(plist))
PY

plutil -lint -s "$STAGE_APP/Contents/Info.plist"
codesign --force --sign - --identifier "$BUNDLE_ID" "$STAGE_APP"

# 4. Quit any running instance cleanly
if pgrep -f "$INSTALL_APP/Contents/MacOS/Dota2ReplayPass" >/dev/null 2>&1; then
    osascript -e "tell application id \"$BUNDLE_ID\" to quit" 2>/dev/null || true
    for _ in 1 2 3 4 5 6; do
        pgrep -f "$INSTALL_APP/Contents/MacOS/Dota2ReplayPass" >/dev/null 2>&1 || break
        sleep 0.3
    done
    pkill -f "$INSTALL_APP/Contents/MacOS/Dota2ReplayPass" 2>/dev/null || true
fi

# 5. Unregister temporary staging bundle before installing to ~/Applications
"$LSREGISTER" -u "$STAGE_APP" 2>/dev/null || true

rm -rf "$INSTALL_APP"
cp -R "$STAGE_APP" "$INSTALL_APP"
rm -rf "$STAGE_APP"

# Register only the final installed Release bundle
"$LSREGISTER" -f "$INSTALL_APP"

echo "Installed: $INSTALL_APP (v$VERSION build $BUILD_NUM)"
