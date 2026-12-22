#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p .build
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-$PWD/.build/ModuleCache}"
flags=(-swift-version 6 -target "$(uname -m)-apple-macos14.0" -module-cache-path "$CLANG_MODULE_CACHE_PATH")

mode=${1:-build}
case "$mode" in
    test)
        xcrun swiftc "${flags[@]}" Sources/{Space,NameStore,StatusLabel}.swift Tests/Tests.swift -o .build/tests
        .build/tests
        exit 0
        ;;
    test-ui)
        xcrun swiftc "${flags[@]}" -D UI_TESTS Sources/*.swift Tests/UITests.swift -o .build/ui-tests
        .build/ui-tests
        exit 0
        ;;
    build|universal) ;;
    notarize)
        : "${SIGN_IDENTITY:?Set SIGN_IDENTITY to a Developer ID Application identity}"
        : "${NOTARY_PROFILE:?Set NOTARY_PROFILE to a notarytool keychain profile name}"
        if [[ "$SIGN_IDENTITY" != "Developer ID Application: "* ]]; then
            echo "Expected the full Developer ID Application identity name" >&2
            exit 2
        fi
        ;;
    *) echo "Usage: $0 [build|universal|notarize|test|test-ui]" >&2; exit 2 ;;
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
binary="$bundle/Contents/MacOS/SpaceName"
if [[ "$mode" == build ]]; then
    xcrun swiftc "${flags[@]}" -O Sources/*.swift -o "$binary"
else
    for arch in arm64 x86_64; do
        xcrun swiftc -swift-version 6 -target "$arch-apple-macos14.0" \
            -module-cache-path "$CLANG_MODULE_CACHE_PATH" -O Sources/*.swift -o "$stage/$arch"
    done
    xcrun lipo -create "$stage/arm64" "$stage/x86_64" -output "$binary"
    xcrun lipo "$binary" -verify_arch arm64
    xcrun lipo "$binary" -verify_arch x86_64
fi
xcrun swiftc "${flags[@]}" Tools/Icon.swift -o "$stage/icon"
"$stage/icon" "$icons"
iconutil -c icns "$icons" -o "$bundle/Contents/Resources/AppIcon.icns"
if [[ "$mode" == notarize ]]; then
    codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$bundle"
    codesign --verify --strict --all-architectures "$bundle"
    ditto -c -k --keepParent "$bundle" "$stage/submission.zip"
    xcrun notarytool submit "$stage/submission.zip" --keychain-profile "$NOTARY_PROFILE" \
        --wait --output-format plist > "$stage/result.plist"
    plutil -p "$stage/result.plist"
    [[ $(plutil -extract status raw "$stage/result.plist") == Accepted ]] || exit 1
    xcrun stapler staple "$bundle"
    xcrun stapler validate "$bundle"
    spctl --assess --type execute --verbose "$bundle"
else
    codesign --force --sign - --timestamp=none "$bundle"
fi
codesign --verify --strict --all-architectures --verbose=2 "$bundle"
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
