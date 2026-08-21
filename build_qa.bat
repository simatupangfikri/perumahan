@echo off

setlocal enabledelayedexpansion

echo Building APK for qa...
flutter build apk --release --flavor qa -t lib/main.dart --dart-define=FLAVOR=qa

echo Builds completed successfully!
pause
