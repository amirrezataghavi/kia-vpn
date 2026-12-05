@echo off
chcp 65001 >nul
cd /d "%~dp0core"
set PY=python
if exist "%~dp0python\python.exe" set PY="%~dp0python\python.exe"
%PY% kia_core.py --install
if errorlevel 1 (echo FAILED - is Python 3.8+ installed? & pause & exit /b 1)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0chrome-shortcut.ps1" -Root "%~dp0."
echo.
echo The folder path is copied. In chrome://extensions turn Developer mode ON, click Load unpacked, press Ctrl+V and Enter.
echo %~dp0dist\chrome| clip
start "" chrome "chrome://extensions"
pause
