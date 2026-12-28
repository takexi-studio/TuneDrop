#!/bin/zsh
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="TuneDrop"
BUNDLE_ID="com.tunedrop.app"
VERSION="3.0.0"
BUILD_DIR="$PROJECT_DIR/build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
ICONSET_DIR="$BUILD_DIR/AppIcon.iconset"
ICNS_FILE="$BUILD_DIR/AppIcon.icns"
BUNDLED_BIN_SRC="$PROJECT_DIR/Resources/bin"
DMG_OUT="$BUILD_DIR/${APP_NAME}-${VERSION}-Universal.dmg"

DO_INSTALL=false
DO_DMG=false
DO_UNIVERSAL=false
for arg in "$@"; do
    case "$arg" in
        --install) DO_INSTALL=true ;;
        --dmg) DO_DMG=true ;;
        --universal) DO_UNIVERSAL=true ;;
    esac
done

cd "$PROJECT_DIR"
if $DO_UNIVERSAL; then
    echo "==> Building $APP_NAME Universal2 (arm64 + x86_64 release)..."
    swift build -c release --arch arm64 --arch x86_64
    BIN_PATH="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/$APP_NAME"
else
    echo "==> Building $APP_NAME (release)..."
    swift build -c release
    BIN_PATH="$(swift build -c release --show-bin-path)/$APP_NAME"
fi

if [[ ! -x "$BIN_PATH" ]]; then
    echo "Error: Built executable not found at $BIN_PATH" >&2
    exit 1
fi

echo "==> Binary architectures:"
file "$BIN_PATH"

echo "==> Generating macOS Floating Turntable App Icon..."
rm -rf "$ICONSET_DIR" "$ICNS_FILE"
mkdir -p "$BUILD_DIR"
swift "$PROJECT_DIR/Scripts/generate_icon.swift" "$ICONSET_DIR"
iconutil -c icns "$ICONSET_DIR" -o "$ICNS_FILE"

echo "==> Assembling $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"

cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
cp "$ICNS_FILE" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"

# Bundle self-contained Universal2 onedir yt-dlp + static ffmpeg + ffprobe inside .app
if [[ -d "$BUNDLED_BIN_SRC" ]]; then
    echo "==> Bundling Universal2 engines (yt-dlp onedir, ffmpeg, ffprobe)..."
    mkdir -p "$APP_BUNDLE/Contents/Resources/bin"
    if [[ -d "$BUNDLED_BIN_SRC/yt-dlp-dir" ]]; then
        cp -R "$BUNDLED_BIN_SRC/yt-dlp-dir" "$APP_BUNDLE/Contents/Resources/bin/yt-dlp-dir"
        chmod +x "$APP_BUNDLE/Contents/Resources/bin/yt-dlp-dir/yt-dlp_macos"
    elif [[ -f "$BUNDLED_BIN_SRC/yt-dlp" ]]; then
        cp "$BUNDLED_BIN_SRC/yt-dlp" "$APP_BUNDLE/Contents/Resources/bin/yt-dlp"
        chmod +x "$APP_BUNDLE/Contents/Resources/bin/yt-dlp"
    fi
    for tool in ffmpeg ffprobe; do
        if [[ -f "$BUNDLED_BIN_SRC/$tool" ]]; then
            cp "$BUNDLED_BIN_SRC/$tool" "$APP_BUNDLE/Contents/Resources/bin/$tool"
            chmod +x "$APP_BUNDLE/Contents/Resources/bin/$tool"
        fi
    done
    ls -lh "$APP_BUNDLE/Contents/Resources/bin"
fi

cat > "$APP_BUNDLE/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleDisplayName</key>
    <string>$APP_NAME</string>
    <key>CFBundleExecutable</key>
    <string>$APP_NAME</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>$BUNDLE_ID</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>$APP_NAME</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>$VERSION</string>
    <key>CFBundleVersion</key>
    <string>300</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.music</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>NSSupportsAutomaticGraphicsSwitching</key>
    <true/>
</dict>
</plist>
EOF

echo "==> Code signing $APP_BUNDLE (ad-hoc)..."
codesign --force --deep --sign - "$APP_BUNDLE"

if $DO_INSTALL; then
    TARGET_APP="/Applications/$APP_NAME.app"
    echo "==> Installing to $TARGET_APP..."
    rm -rf "$TARGET_APP"
    cp -R "$APP_BUNDLE" "$TARGET_APP"
    touch "$TARGET_APP"
    echo "Installed: $TARGET_APP"
fi

if $DO_DMG; then
    echo "==> Creating compressed drag-to-Applications DMG: $DMG_OUT..."
    DMG_STAGE="$BUILD_DIR/dmg_staging"
    rm -rf "$DMG_STAGE" "$DMG_OUT"
    mkdir -p "$DMG_STAGE"
    cp -R "$APP_BUNDLE" "$DMG_STAGE/$APP_NAME.app"
    ln -s /Applications "$DMG_STAGE/Applications"
    hdiutil create -volname "$APP_NAME $VERSION" -srcfolder "$DMG_STAGE" -ov -format UDZO -imagekey zlib-level=9 "$DMG_OUT"
    rm -rf "$DMG_STAGE"
    ls -lh "$DMG_OUT"
fi

echo "==> Done! App bundle ready at: $APP_BUNDLE"
