#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p .build dist
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-$PWD/.build/ModuleCache}"
flags=(-swift-version 6 -target "$(uname -m)-apple-macos14.0" -module-cache-path "$CLANG_MODULE_CACHE_PATH")
if [[ "${1:-}" == test ]]; then
    xcrun swiftc "${flags[@]}" Sources/{Space,NameStore,StatusLabel}.swift Tests/Tests.swift -o .build/tests
    .build/tests
    exit 0
fi

bundle="dist/SpaceName.app"
mkdir -p "$bundle/Contents/"{MacOS,Resources} .build/AppIcon.iconset
plutil -lint Resources/Info.plist
cp Resources/Info.plist "$bundle/Contents/"
xcrun swiftc "${flags[@]}" -O Sources/*.swift -o .build/SpaceName
# Replace the executable atomically, even if the old version is running.
mv -f .build/SpaceName "$bundle/Contents/MacOS/SpaceName"
xcrun swiftc "${flags[@]}" Tools/Icon.swift -o .build/icon
.build/icon .build/AppIcon.iconset
iconutil -c icns .build/AppIcon.iconset -o "$bundle/Contents/Resources/AppIcon.icns"
codesign --force --sign - --timestamp=none "$bundle"
codesign --verify --strict --verbose=2 "$bundle"
ditto -c -k --keepParent "$bundle" dist/SpaceName.zip
echo "$PWD/$bundle"
