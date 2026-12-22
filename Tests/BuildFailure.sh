#!/bin/bash
# Run after ./build.sh. Break only a disposable copy of the icon tool.
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d "$PWD/.build/failure-test.XXXXXX")
trap 'rm -rf "$work"' EXIT
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-$PWD/.build/ModuleCache}"
cp -R build.sh Resources Sources Tools LICENSE "$work/"
mkdir "$work/dist"
cp -R dist/SpaceName.app dist/SpaceName.zip "$work/dist/"
if SIGN_IDENTITY="" NOTARY_PROFILE="" "$work/build.sh" notarize > "$work/log" 2>&1 ||
    ! grep -q 'SIGN_IDENTITY' "$work/log"; then
    cat "$work/log" >&2
    exit 1
fi
diff -r dist/SpaceName.app "$work/dist/SpaceName.app"
cmp dist/SpaceName.zip "$work/dist/SpaceName.zip"
echo 'PASS  Missing signing credentials did not replace the app or ZIP'

echo '#error("simulated icon failure")' > "$work/Tools/Icon.swift"

if "$work/build.sh" > "$work/log" 2>&1 || ! grep -q 'simulated icon failure' "$work/log"; then
    cat "$work/log" >&2
    exit 1
fi
diff -r dist/SpaceName.app "$work/dist/SpaceName.app"
cmp dist/SpaceName.zip "$work/dist/SpaceName.zip"
codesign --verify --strict "$work/dist/SpaceName.app"
echo 'PASS  Failed rebuild preserved the signed app and ZIP'
