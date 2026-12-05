@echo off
cd /d "%~dp0core"
set PY=python
if exist "%~dp0python\python.exe" set PY="%~dp0python\python.exe"
%PY% kia_core.py --uninstall
taskkill /f /im sing-box.exe >nul 2>&1
del "%USERPROFILE%\Desktop\Chrome - Kia VPN.lnk" >nul 2>&1
echo Removed. You can delete this folder.
pause
