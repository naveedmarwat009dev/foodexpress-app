#!/usr/bin/env bash
# FoodExpress - one-time Flutter setup (macOS / Linux)
set -e
cd "$(dirname "$0")"

echo "Generating platform folders..."
flutter create --project-name foodexpress --org com.foodexpress --platforms=android,ios,web,linux,macos .

MANIFEST=android/app/src/main/AndroidManifest.xml
if [ -f "$MANIFEST" ]; then
  grep -q "android.permission.INTERNET" "$MANIFEST" || \
    sed -i.bak 's#<application#<uses-permission android:name="android.permission.INTERNET"/>\n    <application#' "$MANIFEST"
  grep -q "usesCleartextTraffic" "$MANIFEST" || \
    sed -i.bak 's#<application#<application android:usesCleartextTraffic="true"#' "$MANIFEST"
  rm -f "$MANIFEST.bak"
  echo "Patched AndroidManifest.xml"
fi

flutter pub get
echo "Done! Start the backend first, then run: flutter run -d chrome"
