#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
python3 tools/prepare_platforms.py
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter build apk --debug
echo "APK: build/app/outputs/flutter-apk/app-debug.apk"
