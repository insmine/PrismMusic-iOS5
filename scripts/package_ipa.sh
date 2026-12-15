#!/usr/bin/env bash
set -euo pipefail

APP_DIR=".theos/obj/PrismMusic.app"
if [ ! -d "$APP_DIR" ]; then
    APP_DIR=".theos/obj/debug/PrismMusic.app"
fi

if [ ! -d "$APP_DIR" ]; then
    echo "Error: Compiled PrismMusic.app not found!"
    find .theos -maxdepth 4 2>/dev/null || true
    exit 1
fi

mkdir -p dist/Payload
rm -rf dist/Payload/PrismMusic.app dist/PrismMusic-iOS5-armv7.ipa
cp -R "$APP_DIR" dist/Payload/PrismMusic.app

# Copy Info.plist and App Icons into bundle
cp Resources/Info.plist dist/Payload/PrismMusic.app/Info.plist
cp Resources/Icon*.png dist/Payload/PrismMusic.app/

# Pseudo-sign with ldid so jailbroken iOS 5-10 with AppSync Unified installs cleanly
if command -v ldid >/dev/null 2>&1; then
    ldid -S dist/Payload/PrismMusic.app/PrismMusic
elif [ -x "${THEOS:-$HOME/theos}/toolchain/linux/iphone/bin/ldid" ]; then
    "${THEOS:-$HOME/theos}/toolchain/linux/iphone/bin/ldid" -S dist/Payload/PrismMusic.app/PrismMusic
else
    echo "Warning: ldid not found; AppSync Unified will still accept unsigned binary, or sign with ldid -S."
fi

(cd dist && zip -qr PrismMusic-iOS5-armv7.ipa Payload)
echo "Built IPA: dist/PrismMusic-iOS5-armv7.ipa"
ls -lh dist/PrismMusic-iOS5-armv7.ipa
