#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p .build
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-$PWD/.build/ModuleCache}"
flags=(-swift-version 6 -target "$(uname -m)-apple-macos14.0" -module-cache-path "$CLANG_MODULE_CACHE_PATH")

case "${1:-build}" in
    test)
        xcrun swiftc "${flags[@]}" Sources/{Space,NameStore,StatusLabel}.swift Tests/Tests.swift -o .build/tests
        .build/tests
        exit 0
        ;;
    build) ;;
    *) echo "Usage: $0 [build|test]" >&2; exit 2 ;;
esac

# Build in isolation. Nothing in dist changes until both artifacts pass validation.
stage=$(mktemp -d "$PWD/.build/package.XXXXXX")
bundle="$stage/SpaceName.app"
archive="$stage/SpaceName.zip"
icons="$stage/AppIcon.iconset"
cleanup() {
    # If publishing failed, keep the previous bundle until it has been restored.
    if [[ -d "$stage/previous.app" && -f "$archive" ]]; then
        if [[ -d dist/SpaceName.app ]]; then
            mv dist/SpaceName.app "$stage/rejected.app"
        fi
        mv "$stage/previous.app" dist/SpaceName.app
    fi
    rm -rf "$stage"
}
trap cleanup EXIT

mkdir -p "$bundle/Contents/"{MacOS,Resources} "$icons"
plutil -lint Resources/Info.plist
cp Resources/Info.plist "$bundle/Contents/"
cp LICENSE "$bundle/Contents/Resources/"
xcrun swiftc "${flags[@]}" -O Sources/*.swift -o "$bundle/Contents/MacOS/SpaceName"
xcrun swiftc "${flags[@]}" Tools/Icon.swift -o "$stage/icon"
"$stage/icon" "$icons"
iconutil -c icns "$icons" -o "$bundle/Contents/Resources/AppIcon.icns"
codesign --force --sign - --timestamp=none "$bundle"
codesign --verify --strict --verbose=2 "$bundle"
ditto -c -k --keepParent "$bundle" "$archive"
unzip -tq "$archive"

mkdir -p dist
if [[ -d dist/SpaceName.zip ]]; then
    echo "Expected a file at dist/SpaceName.zip" >&2
    exit 1
fi
if [[ -d dist/SpaceName.app ]]; then
    mv dist/SpaceName.app "$stage/previous.app"
fi
mv "$bundle" dist/SpaceName.app
mv -f "$archive" dist/SpaceName.zip
echo "$PWD/dist/SpaceName.app"
