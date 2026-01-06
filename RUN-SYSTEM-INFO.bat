@echo off
title ASUS TUF F15 - System Information
color 0B

echo.
echo  ╔══════════════════════════════════════════════════════════════════╗
echo  ║      ASUS TUF F15 - System Info ^& Battery Health                ║
echo  ╚══════════════════════════════════════════════════════════════════╝
echo.
echo  Gathering system information...
echo.

powershell -ExecutionPolicy Bypass -File "%~dp0battery-test.ps1" -Mode info

echo.
pause
