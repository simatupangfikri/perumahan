@echo off

setlocal enabledelayedexpansion

echo Building APK for prod...
flutter build apk --release --flavor prod -t lib/main.dart --dart-define=FLAVOR=prod


echo Builds completed successfully!
pause
