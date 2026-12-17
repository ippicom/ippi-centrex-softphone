#!/bin/zsh
# App Store visuals (FR + EN) with made-up data — see docs/app-store/README.md
# Writes docs/app-store/{fr,en}/: screenshots (6.9, 6.5 and 6.3), header image, header and search videos.
# Usage: scripts/app-store/screenshots.sh [simulator UDID of an iPhone 17 Pro Max]
# Needs: Xcode, ffmpeg, python3 with Pillow.
set -e
cd "$(dirname $0)/../.."
SIM=${1:-$(xcrun simctl list devices available | grep "iPhone 17 Pro Max" | head -1 | grep -oE "[0-9A-F-]{36}")}
OUT=docs/app-store
WORK=$(mktemp -d)

xcrun simctl boot "$SIM" 2>/dev/null || true
xcrun simctl bootstatus "$SIM" >/dev/null
xcodebuild -project "ippi Centrex Softphone.xcodeproj" -scheme "ippi Centrex Softphone" -configuration Debug \
  -destination "id=$SIM" -derivedDataPath "$WORK/dd" build -quiet
xcrun simctl install "$SIM" "$WORK/dd/Build/Products/Debug-iphonesimulator/ippi Centrex Softphone.app"
for p in contacts microphone; do xcrun simctl privacy "$SIM" grant $p com.ippi.centrex; done
xcrun simctl status_bar "$SIM" override --time "9:41" --batteryState charged --batteryLevel 100 \
  --cellularBars 4 --wifiBars 3 --dataNetwork wifi

launch() { # lang locale scene
  xcrun simctl terminate "$SIM" com.ippi.centrex 2>/dev/null || true
  xcrun simctl launch "$SIM" com.ippi.centrex -screenshotDemo YES -screenshotScene $3 \
    -pushNotificationsEnabled YES -AppleLanguages "($1)" -AppleLocale $2 >/dev/null
}

for lang loc in fr fr_FR en en_US; do
  mkdir -p "$OUT/$lang/6.9" "$OUT/$lang/6.5" "$OUT/$lang/6.3"
  i=0
  for scene in dialer call transfer recents contacts voicemail settings; do
    i=$((i + 1))
    launch $lang $loc $scene
    sleep 6
    xcrun simctl io "$SIM" screenshot "$OUT/$lang/6.9/$i-$scene.png" >/dev/null 2>&1
    # 6.5": 1242 wide, then 5 px cropped at the top and bottom
    ffmpeg -v error -y -i "$OUT/$lang/6.9/$i-$scene.png" -vf "scale=1242:-1:flags=lanczos,crop=1242:2688" \
      "$OUT/$lang/6.5/$i-$scene.png"
    # 6.3": 2622 high, then 1 px cropped on the sides
    ffmpeg -v error -y -i "$OUT/$lang/6.9/$i-$scene.png" -vf "scale=-1:2622:flags=lanczos,crop=1206:2622" \
      "$OUT/$lang/6.3/$i-$scene.png"
  done

  # Raw video of the automatic tour (the app starts on the keypad, the 2.5 first seconds are cut)
  launch $lang $loc dialer; sleep 3; xcrun simctl terminate "$SIM" com.ippi.centrex
  xcrun simctl io "$SIM" recordVideo --codec=h264 --force "$WORK/raw-$lang.mp4" >/dev/null 2>&1 &
  REC=$!
  sleep 1.5
  launch $lang $loc tour
  sleep 24
  kill -INT $REC; wait $REC || true
done

xcrun simctl terminate "$SIM" com.ippi.centrex 2>/dev/null || true
xcrun simctl status_bar "$SIM" clear

python3 scripts/app-store/header.py
RAW_VIDEOS="$WORK" python3 scripts/app-store/video.py
echo "Done: $OUT/{fr,en}"
