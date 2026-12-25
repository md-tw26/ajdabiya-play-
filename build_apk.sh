#!/bin/bash
# Builds AjdabiyaPlay.apk for Android phones, in this folder.
# Needs Flutter and the Android SDK (it comes with Android Studio).
# With an address in app/live_server.txt the copy is tied to that server.
# Without one it is for trying: it looks for the server on the same Wi-Fi.
set -e
cd "$(dirname "$0")/app"
command -v flutter >/dev/null || { echo "Flutter was not found: https://docs.flutter.dev/get-started/install"; exit 1; }
server="${1:-$(grep -v '^#' live_server.txt | tr -d '[:space:]')}"
echo "Building the app. The first time takes several minutes..."
flutter pub get
if [ -n "$server" ]; then
  flutter build apk --release --target-platform android-arm,android-arm64 "--dart-define=API_URL=$server"
  cp build/app/outputs/flutter-apk/app-release.apk ../AjdabiyaPlay.apk
else
  flutter build apk --release --android-project-arg=trial=true --target-platform android-arm,android-arm64
  cp build/app/outputs/flutter-apk/app-release.apk ../AjdabiyaPlay.apk
fi
echo
echo "Ready: AjdabiyaPlay.apk in the project folder. Send it to the phone and open it there."
