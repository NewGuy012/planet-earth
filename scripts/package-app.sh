#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

if [ -d /Applications/Xcode.app/Contents/Developer ]; then
    export DEVELOPER_DIR="/Applications/Xcode.app/Contents/Developer"
fi

CREATE_DMG=0
INSTALL_APP=0
for arg in "$@"; do
    case "$arg" in
        --dmg) CREATE_DMG=1 ;;
        --install) INSTALL_APP=1 ;;
        *) echo "Unknown option: $arg" >&2; exit 2 ;;
    esac
done

echo "[package-app] Building PlanetEarth (release)..."
swift build -c release

BIN_PATH="$(swift build -c release --show-bin-path)"
EXECUTABLE="$BIN_PATH/PlanetEarth"
APP_BUNDLE="$ROOT_DIR/build/PlanetEarth.app"
CONTENTS="$APP_BUNDLE/Contents"
MACOS="$CONTENTS/MacOS"
RESOURCES="$CONTENTS/Resources"

rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS" "$RESOURCES"

cp "$EXECUTABLE" "$MACOS/PlanetEarth"
chmod +x "$MACOS/PlanetEarth"

# Copy SwiftPM resource bundles cleanly into Contents/Resources/
for bundle in "$BIN_PATH"/*.bundle; do
    if [ -d "$bundle" ]; then
        DEST="$RESOURCES/$(basename "$bundle")"
        cp -R "$bundle" "$DEST"
        # Classic SwiftPM emits flat resource bundles without Contents/Info.plist; wrap them as valid macOS bundles for codesign.
        if [ ! -f "$DEST/Contents/Info.plist" ]; then
            BUNDLE_NAME="$(basename "$DEST" .bundle)"
            BUNDLE_ID="com.planetearth.atlas.resources.${BUNDLE_NAME//_/-}"
            if [ ! -d "$DEST/Contents/Resources" ]; then
                STAGE="$ROOT_DIR/build/.bundle-stage-$$"
                rm -rf "$STAGE"
                mkdir -p "$STAGE/Contents/Resources"
                mv "$DEST"/* "$STAGE/Contents/Resources/"
                rm -rf "$DEST"
                mv "$STAGE" "$DEST"
            fi
            cat > "$DEST/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${BUNDLE_NAME}</string>
    <key>CFBundlePackageType</key>
    <string>BNDL</string>
    <key>CFBundleSupportedPlatforms</key>
    <array>
        <string>MacOSX</string>
    </array>
    <key>LSMinimumSystemVersion</key>
    <string>15.0</string>
</dict>
</plist>
PLIST
        fi
    fi
done

cp "$ROOT_DIR/Packaging/Info.plist" "$CONTENTS/Info.plist"
if [ -f "$ROOT_DIR/Packaging/AppIcon.icns" ]; then
    cp "$ROOT_DIR/Packaging/AppIcon.icns" "$RESOURCES/AppIcon.icns"
fi

echo "[package-app] Signing with Hardened Runtime + App Sandbox entitlements..."
# Sign embedded bundles first, then the outer app with least-privilege entitlements
for bundle in "$RESOURCES"/*.bundle; do
    if [ -d "$bundle" ]; then
        codesign --force --sign - "$bundle"
    fi
done

codesign --force --options runtime --entitlements "$ROOT_DIR/Packaging/PlanetEarth.entitlements" --sign - "$APP_BUNDLE"

echo "[package-app] Verifying code signature & entitlements..."
codesign --verify --deep --strict --verbose=2 "$APP_BUNDLE"
codesign -d --entitlements - "$APP_BUNDLE" 2>&1

if [ "$CREATE_DMG" -eq 1 ]; then
    DMG_STAGE="$ROOT_DIR/build/dmg-stage"
    DMG_OUT="$ROOT_DIR/build/PlanetEarth.dmg"
    rm -rf "$DMG_STAGE" "$DMG_OUT"
    mkdir -p "$DMG_STAGE"
    cp -R "$APP_BUNDLE" "$DMG_STAGE/"
    ln -s /Applications "$DMG_STAGE/Applications"
    echo "[package-app] Creating drag-to-Applications DMG..."
    diskutil image create from --volumeName "Planet Earth" --format UDZO "$DMG_STAGE" "$DMG_OUT" >/dev/null
    rm -rf "$DMG_STAGE"
    echo "[package-app] Created $DMG_OUT"
fi

if [ "$INSTALL_APP" -eq 1 ]; then
    echo "[package-app] Installing standalone app to /Applications/PlanetEarth.app..."
    rm -rf "/Applications/PlanetEarth.app"
    cp -R "$APP_BUNDLE" "/Applications/PlanetEarth.app"
    codesign --verify --deep --strict "/Applications/PlanetEarth.app"
    echo "[package-app] Installed to /Applications/PlanetEarth.app"
fi

echo "[package-app] Bundle size:"
du -sh "$APP_BUNDLE"
