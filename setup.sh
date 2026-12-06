#!/bin/bash
set -e
cd "$(dirname "$0")"
command -v flutter >/dev/null 2>&1 || { echo "Chưa tìm thấy Flutter. Cài Flutter trước: https://docs.flutter.dev/get-started/install/macos"; exit 1; }
if [ ! -d android ] || [ ! -d ios ]; then
  echo "Tạo native Android/iOS folders bằng Flutter..."
  flutter create --platforms=android,ios --org com.aianalyzer behavioral_tmp
  if [ ! -d android ]; then cp -R behavioral_tmp/android ./android; fi
  if [ ! -d ios ]; then cp -R behavioral_tmp/ios ./ios; fi
  rm -rf behavioral_tmp
fi
python3 - <<'PYFIX'
from pathlib import Path
manifest = Path('android/app/src/main/AndroidManifest.xml')
if manifest.exists():
    s = manifest.read_text()
    for permission in ['android.permission.CAMERA', 'android.permission.RECORD_AUDIO', 'android.permission.INTERNET']:
        if permission not in s:
            s = s.replace('<application', f'<uses-permission android:name="{permission}" />\n    <application', 1)
    if 'android:usesCleartextTraffic' not in s:
        s = s.replace('<application', '<application android:usesCleartextTraffic="true"', 1)
    manifest.write_text(s)
plist = Path('ios/Runner/Info.plist')
if plist.exists():
    s = plist.read_text()
    additions = "\t<key>NSCameraUsageDescription</key>\n\t<string>Camera is used for local recording and visual research.</string>\n\t<key>NSMicrophoneUsageDescription</key>\n\t<string>Microphone is used to record audio for analysis.</string>\n\t<key>NSLocalNetworkUsageDescription</key>\n\t<string>Connect to the local analysis backend running on your Mac.</string>\n\t<key>NSAppTransportSecurity</key>\n\t<dict><key>NSAllowsArbitraryLoads</key><true/></dict>\n"
    if 'NSCameraUsageDescription' not in s:
        s = s.replace('</dict>', additions + '</dict>', 1)
    plist.write_text(s)
PYFIX
flutter pub get
echo "Setup hoàn tất. Xem README_VI.md."
