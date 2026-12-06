#!/bin/bash
set -e

export PATH="$HOME/Library/Android/sdk/platform-tools:/opt/homebrew/bin:/usr/local/bin:$PATH"

echo "=== AI BEHAVIORAL ANALYZER · ENVIRONMENT CHECK (MAC M2) ==="
for cmd in flutter dart python3 adb ffmpeg brew; do
  if command -v "$cmd" >/dev/null 2>&1; then
    echo "[OK] $cmd: $(command -v "$cmd")"
  else
    echo "[INFO / MISSING] $cmd: chưa có trong PATH"
  fi
done

echo ""
if command -v flutter >/dev/null 2>&1; then
  flutter doctor -v
else
  echo "Cài Flutter stable: https://docs.flutter.dev/get-started/install/macos"
fi

if command -v xcodebuild >/dev/null 2>&1; then
  xcodebuild -version
else
  echo "[INFO] Xcode chưa cài đầy đủ (chỉ cần nếu muốn build/chạy iOS)."
fi
