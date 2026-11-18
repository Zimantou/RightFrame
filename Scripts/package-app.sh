#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VERSION="$(tr -d '[:space:]' < "$ROOT/VERSION")"
BUNDLE_ID="${BUNDLE_ID:-local.zimantou.rightframe}"

# Assemble and sign in a clean temp directory. The workspace lives on a file
# provider that attaches Finder/provenance metadata, which codesign rejects.
WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/rightframe-package.XXXXXX")"
APP="$WORK_DIR/RightFrame.app"
CONTENTS="$APP/Contents"
trap 'rm -rf "$WORK_DIR"' EXIT

cd "$ROOT"
swift build -c release --product RightFrame ${SWIFT_BUILD_FLAGS:-}

mkdir -p "$CONTENTS/MacOS" "$CONTENTS/Resources"
cp "$ROOT/.build/release/RightFrame" "$CONTENTS/MacOS/RightFrame"
chmod +x "$CONTENTS/MacOS/RightFrame"

cat > "$CONTENTS/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleExecutable</key>
    <string>RightFrame</string>
    <key>CFBundleIdentifier</key>
    <string>$BUNDLE_ID</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>RightFrame</string>
    <key>CFBundleDisplayName</key>
    <string>RightFrame</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleShortVersionString</key>
    <string>$VERSION</string>
    <key>CFBundleVersion</key>
    <string>$VERSION</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSHumanReadableCopyright</key>
    <string>Local build</string>
</dict>
</plist>
PLIST

ICON_SOURCE="$ROOT/Resources/AppIcon.png"
if [[ -f "$ICON_SOURCE" ]]; then
    ICONSET="$WORK_DIR/AppIcon.iconset"
    mkdir -p "$ICONSET"

    icon() {
        sips -z "$1" "$1" "$ICON_SOURCE" --out "$ICONSET/$2" >/dev/null
    }
    icon 16 icon_16x16.png
    icon 32 icon_16x16@2x.png
    icon 32 icon_32x32.png
    icon 64 icon_32x32@2x.png
    icon 128 icon_128x128.png
    icon 256 icon_128x128@2x.png
    icon 256 icon_256x256.png
    icon 512 icon_256x256@2x.png
    icon 512 icon_512x512.png
    icon 1024 icon_512x512@2x.png

    iconutil -c icns "$ICONSET" -o "$CONTENTS/Resources/AppIcon.icns"
fi

# Ad-hoc signature works for local use but TCC treats each rebuild as a new app.
# Set CODESIGN_IDENTITY to a stable identity (e.g. "Apple Development: name (TEAMID)")
# to keep the Accessibility permission across rebuilds.
IDENTITY="${CODESIGN_IDENTITY:--}"
xattr -cr "$APP" 2>/dev/null || true
codesign --force --sign "$IDENTITY" --timestamp=none "$APP" >/dev/null
codesign --verify --deep --strict "$APP"

mkdir -p "$ROOT/dist"
rm -rf "$ROOT/dist/RightFrame.app"
ditto "$APP" "$ROOT/dist/RightFrame.app"

echo "Built $ROOT/dist/RightFrame.app"
echo "Signed with: $IDENTITY"
