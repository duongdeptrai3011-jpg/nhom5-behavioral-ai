#!/bin/bash
set -e
cd "$(dirname "$0")"
flutter pub get
HOST_IP="$(ipconfig getifaddr en0 2>/dev/null || true)"
if [ -z "$HOST_IP" ]; then HOST_IP=127.0.0.1; fi
echo "Backend URL: http://$HOST_IP:8000"
flutter run --dart-define=API_BASE_URL=http://$HOST_IP:8000
