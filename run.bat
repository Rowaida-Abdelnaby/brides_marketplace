@echo off
rem Double-click to run Bride Guide in Chrome.
cd /d "%~dp0"

where flutter >nul 2>nul
if errorlevel 1 (
  echo Flutter is not installed or not in PATH.
  echo Install it from https://docs.flutter.dev/get-started/install
  pause
  exit /b 1
)

echo Getting packages...
call flutter pub get
if errorlevel 1 (
  echo flutter pub get failed.
  pause
  exit /b 1
)

echo Starting the app in Chrome...
call flutter run -d chrome
pause
