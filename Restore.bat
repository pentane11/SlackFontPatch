@echo off
REM Roll back Slack font patch by double-clicking this file.
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Restore-SlackFonts.ps1"
echo.
echo Press any key to close.
pause >NUL
