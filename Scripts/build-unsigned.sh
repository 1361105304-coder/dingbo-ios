#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
: "${DINGBO_ID:=com.example.dingbo}"
root="$PWD/build"
mkdir -p "$root/out"
xcodebuild \
  -project DingBo.xcodeproj \
  -scheme DingBo \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath "$root/DerivedData" \
  "DINGBO_ID=$DINGBO_ID" \
  CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO CODE_SIGN_IDENTITY="" \
  COMPILER_INDEX_STORE_ENABLE=NO \
  build 2>&1 | tee "$root/xcodebuild.log"

app="$root/DerivedData/Build/Products/Release-iphoneos/DingBo.app"
test -x "$app/DingBo"
test -x "$app/PlugIns/DingBoBroadcast.appex/DingBoBroadcast"
xcrun lipo "$app/DingBo" -verify_arch arm64
xcrun lipo "$app/PlugIns/DingBoBroadcast.appex/DingBoBroadcast" -verify_arch arm64
python3 Scripts/package_app.py "$app" "$root/out" "$DINGBO_ID"
