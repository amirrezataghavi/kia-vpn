@echo off
rem Installs OpenVPN (core + virtual network cards) so the OpenVPN and SoftEther tabs of Kia VPN can connect.
rem Run this file once with "Run as administrator".
net session >nul 2>&1
if errorlevel 1 (
  echo Right-click this file and choose "Run as administrator".
  pause
  exit /b 1
)
msiexec /i "%~dp0deps\OpenVPN-2.7.10-I001-amd64.msi" /qn /norestart ADDLOCAL=OpenVPN,Drivers.TAPWindows6,Drivers.OvpnDco
if errorlevel 1 (echo Install failed, code %errorlevel%.) else (echo OpenVPN is installed. You can connect now.)
pause
