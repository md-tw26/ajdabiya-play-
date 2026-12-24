#!/bin/bash
# Builds AjdabiyaPlay.apk for Android phones, in this folder.
# Needs Flutter and the Android SDK (it comes with Android Studio).
#   ./build_apk.sh                          a copy for trying on the same Wi-Fi
#   ./build_apk.sh https://api.example.ly   a copy tied to your live server
set -e
cd "$(dirname "$0")/app"
command -v flutter >/dev/null || { echo "Flutter was not found: https://docs.flutter.dev/get-started/install"; exit 1; }
echo "Building the app. The first time takes several minutes..."
flutter pub get
if [ -n "$1" ]; then
  flutter build apk --release --target-platform android-arm,android-arm64 "--dart-define=API_URL=$1"
  cp build/app/outputs/flutter-apk/app-release.apk ../AjdabiyaPlay.apk
else
  flutter build apk --release --android-project-arg=trial=true --target-platform android-arm,android-arm64
  cp build/app/outputs/flutter-apk/app-release.apk ../AjdabiyaPlay.apk
fi
echo
echo "Ready: AjdabiyaPlay.apk in the project folder. Send it to the phone and open it there."
