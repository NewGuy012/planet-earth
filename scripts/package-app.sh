#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

if [ -z "${DEVELOPER_DIR:-}" ] && [ -d /Applications/Xcode.app/Contents/Developer ]; then
    export DEVELOPER_DIR="/Applications/Xcode.app/Contents/Developer"
fi

TEMP_DIRS=()
cleanup() {
    local status=$?
    for d in "${TEMP_DIRS[@]:-}"; do
        if [ -n "$d" ]; then
            rm -rf "$d"
        fi
    done
    exit "$status"
}
trap cleanup EXIT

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
swift build -c release --product PlanetEarth

BIN_PATH="$(swift build -c release --show-bin-path)"
EXECUTABLE="$BIN_PATH/PlanetEarth"
APP_BUNDLE="$ROOT_DIR/build/PlanetEarth.app"
CONTENTS="$APP_BUNDLE/Contents"
MACOS="$CONTENTS/MacOS"
RESOURCES="$CONTENTS/Resources"

rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS" "$RESOURCES"

cp -p "$EXECUTABLE" "$MACOS/PlanetEarth"
chmod +x "$MACOS/PlanetEarth"
strip -x "$MACOS/PlanetEarth"

# Copy SwiftPM resource bundles cleanly into Contents/Resources/
for bundle in "$BIN_PATH"/*.bundle; do
    if [ -d "$bundle" ]; then
        DEST="$RESOURCES/$(basename "$bundle")"
        cp -pR "$bundle" "$DEST"
        # Classic SwiftPM emits flat resource bundles without Contents/Info.plist; wrap them as valid macOS bundles for codesign.
        if [ ! -f "$DEST/Contents/Info.plist" ]; then
            BUNDLE_NAME="$(basename "$DEST" .bundle)"
            BUNDLE_ID="com.planetearth.atlas.resources.${BUNDLE_NAME//_/-}"
            if [ ! -d "$DEST/Contents/Resources" ]; then
                STAGE="$(mktemp -d "$ROOT_DIR/build/.bundle-stage.XXXXXX")"
                TEMP_DIRS+=("$STAGE")
                mkdir -p "$STAGE/Contents/Resources"
                shopt -s dotglob nullglob
                items=("$DEST"/*)
                shopt -u dotglob nullglob
                if [ "${#items[@]}" -gt 0 ]; then
                    mv "${items[@]}" "$STAGE/Contents/Resources/"
                fi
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

cp -p "$ROOT_DIR/Packaging/Info.plist" "$CONTENTS/Info.plist"
if [ ! -f "$ROOT_DIR/Packaging/AppIcon.icns" ]; then
    echo "[package-app] Missing Packaging/AppIcon.icns" >&2
    exit 1
fi
cp -p "$ROOT_DIR/Packaging/AppIcon.icns" "$RESOURCES/AppIcon.icns"

# Scrub Finder metadata and extended attributes before signing so codesign stays deterministic
find "$APP_BUNDLE" -name '.DS_Store' -delete
xattr -cr "$APP_BUNDLE"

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
codesign -d --entitlements - --xml "$APP_BUNDLE" 2>&1

if [ "$CREATE_DMG" -eq 1 ]; then
    DMG_STAGE="$(mktemp -d "$ROOT_DIR/build/dmg-stage.XXXXXX")"
    DMG_OUT="$ROOT_DIR/build/PlanetEarth.dmg"
    TEMP_DIRS+=("$DMG_STAGE")
    rm -f "$DMG_OUT"
    cp -pR "$APP_BUNDLE" "$DMG_STAGE/"
    ln -s /Applications "$DMG_STAGE/Applications"
    echo "[package-app] Creating drag-to-Applications DMG..."
    hdiutil create -volname "Planet Earth" -srcfolder "$DMG_STAGE" -ov -format UDZO "$DMG_OUT" >/dev/null
    rm -rf "$DMG_STAGE"
    echo "[package-app] Created $DMG_OUT"
fi

if [ "$INSTALL_APP" -eq 1 ]; then
    echo "[package-app] Installing standalone app to /Applications/PlanetEarth.app..."
    INSTALL_STAGE="$(mktemp -d "/Applications/.PlanetEarth.app.staging.XXXXXX")"
    INSTALL_OLD="/Applications/.PlanetEarth.app.old-$$"
    TEMP_DIRS+=("$INSTALL_STAGE" "$INSTALL_OLD")
    rm -rf "$INSTALL_STAGE" "$INSTALL_OLD"
    cp -pR "$APP_BUNDLE" "$INSTALL_STAGE"
    codesign --verify --deep --strict "$INSTALL_STAGE"
    if [ -e "/Applications/PlanetEarth.app" ]; then
        mv "/Applications/PlanetEarth.app" "$INSTALL_OLD"
    fi
    if ! mv "$INSTALL_STAGE" "/Applications/PlanetEarth.app"; then
        [ -e "$INSTALL_OLD" ] && mv "$INSTALL_OLD" "/Applications/PlanetEarth.app"
        exit 1
    fi
    rm -rf "$INSTALL_OLD"
    echo "[package-app] Installed to /Applications/PlanetEarth.app"
fi

echo "[package-app] Bundle size:"
du -sh "$APP_BUNDLE"
