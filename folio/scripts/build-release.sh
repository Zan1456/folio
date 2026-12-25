#!/usr/bin/env bash
# Builds the sideload release APKs for arm64-v8a and armeabi-v7a only.
# Needs `flutter` on PATH (pinned version is in ../../.fvmrc).
set -euo pipefail
cd "$(dirname "$0")/.."
flutter build apk --release --split-per-abi \
  --target-platform android-arm,android-arm64
echo
echo "APKs:"
ls -la build/app/outputs/flutter-apk/app-*-release.apk
