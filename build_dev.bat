@echo off
setlocal enabledelayedexpansion

echo Building APK for dev...
if /i not "%API_BASE_URL:~0,8%"=="https://" (
    echo Tetapkan API_BASE_URL HTTPS hingga /api/v1 untuk build release.
    exit /b 1
)
call flutter build apk --release --flavor dev -t lib/main.dart --dart-define=FLAVOR=dev "--dart-define=API_BASE_URL=%API_BASE_URL%"
if errorlevel 1 exit /b 1

set BUILD_RESULT=%errorlevel%
echo.
echo *** Flutter build exit code: %BUILD_RESULT%
echo.

if not %BUILD_RESULT% == 0 (
    echo Build failed!
    pause
    exit /b 1
)

echo Proceeding with copy...
REM Format tanggal YYYY-MM-DD
for /f "tokens=*" %%a in ('powershell -NoProfile -Command "[System.DateTime]::Now.ToString('yyyy-MM-dd')"') do set DATE_FOLDER=%%a

REM Buat folder jika belum ada
set OUTPUT_DIR=%USERPROFILE%\OneDrive\Documents\Build Apk\%DATE_FOLDER%
echo Output directory: %OUTPUT_DIR%

if not exist "%OUTPUT_DIR%" (
    echo Creating directory...
    mkdir "%OUTPUT_DIR%"
    if %errorlevel% neq 0 (
        echo Failed to create directory!
        pause
        exit /b 1
    )
)

echo Copying APK to Documents...
copy "build\app\outputs\flutter-apk\app-dev-release.apk" "%OUTPUT_DIR%\Perumahan Dev.apk"

if %errorlevel% == 0 (
    echo.
    echo ============================================
    echo Builds completed successfully!
    echo APK saved to: %OUTPUT_DIR%\Perumahan Dev.apk
    echo ============================================
) else (
    echo.
    echo Failed to copy APK!
    echo Check if source file exists: build\app\outputs\flutter-apk\app-dev-release.apk
    echo Check if destination writable: %OUTPUT_DIR%
)

pause