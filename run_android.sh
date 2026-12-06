#!/bin/bash
set -e
export PATH="$HOME/Library/Android/sdk/platform-tools:/opt/homebrew/bin:/usr/local/bin:$PATH"
cd "$(dirname "$0")"
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
