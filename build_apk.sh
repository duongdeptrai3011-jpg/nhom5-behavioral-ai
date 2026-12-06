#!/bin/bash
set -e
export PATH="$HOME/Library/Android/sdk/platform-tools:/opt/homebrew/bin:/usr/local/bin:$PATH"
cd "$(dirname "$0")"
flutter pub get
flutter build apk --release
echo ""
echo "=========================================================="
echo "  BUILD APK RELEASE THÀNH CÔNG!                           "
echo "  Vị trí APK: build/app/outputs/flutter-apk/app-release.apk"
echo "=========================================================="
