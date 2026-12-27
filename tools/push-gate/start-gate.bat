@echo off
rem Shotsearch push gate launcher for Windows.
rem Double-click this file (or run it from a terminal). Keep the window open.
cd /d "%~dp0"

where cloudflared >nul 2>nul
if errorlevel 1 (
  echo cloudflared was not found on PATH.
  echo Install it with:  winget install -e --id Cloudflare.cloudflared
  echo or put cloudflared.exe next to this file.
  pause
  exit /b 1
)

where py >nul 2>nul
if not errorlevel 1 (
  py -3 gate.py --tunnel
) else (
  python gate.py --tunnel
)

echo.
echo Gate stopped.
pause
