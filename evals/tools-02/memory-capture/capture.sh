#!/bin/sh
# Rebuild the Gallery app and capture the two memory graphs used by the memory task.
# The graphs are not kept here: they record local paths. Usage: capture.sh SIMULATOR_UDID OUTPUT_DIR
set -e
UDID=${1:?simulator UDID (booted)}
OUT=$(mkdir -p "${2:?output folder}" && cd "$2" && pwd)
SOURCE=$(cd "$(dirname "$0")/../input/memory-source" && pwd)
mkdir -p "$OUT/Gallery.app"
(cd "$SOURCE" && xcrun -sdk iphonesimulator swiftc -target arm64-apple-ios17.0-simulator -module-name Gallery \
  -parse-as-library -Onone -swift-version 5 -o "$OUT/Gallery.app/Gallery" $(find . -name '*.swift' | sort))
cp "$SOURCE/App/Info.plist" "$OUT/Gallery.app/Info.plist"
codesign --force --sign - "$OUT/Gallery.app"
xcrun simctl install "$UDID" "$OUT/Gallery.app"
for cycles in 2 10; do
  name=before; [ "$cycles" = 10 ] && name=after
  xcrun simctl terminate "$UDID" com.example.gallery >/dev/null 2>&1 || true
  PID=$(xcrun simctl launch "$UDID" com.example.gallery -cycles "$cycles" | awk '{print $2}')
  sleep $((cycles * 6 + 30))  # let the flow finish and the app settle
  leaks "$PID" --outputGraph="$OUT/$name.memgraph" >/dev/null 2>&1 || true
  ls -l "$OUT/$name.memgraph"
done
xcrun simctl terminate "$UDID" com.example.gallery >/dev/null 2>&1 || true
