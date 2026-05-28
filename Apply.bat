@echo off
REM Apply Slack font patch by double-clicking this file.
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Apply-SlackFonts.ps1"
echo.
echo Press any key to close.
pause >NUL
