@echo off

setlocal enabledelayedexpansion

echo Building APK for prod...
if /i not "%API_BASE_URL:~0,8%"=="https://" (
    echo Tetapkan API_BASE_URL HTTPS hingga /api/v1 untuk build release.
    exit /b 1
)
call flutter build apk --release --flavor prod -t lib/main.dart --dart-define=FLAVOR=prod "--dart-define=API_BASE_URL=%API_BASE_URL%"
if errorlevel 1 exit /b 1



echo Builds completed successfully!
pause
