#!/bin/bash
set -e
cd "$(dirname "$0")"
flutter clean
rm -rf backend/.venv
echo "Đã dọn build/cache Flutter và virtualenv backend. Source code và backend/.env được giữ nguyên."
