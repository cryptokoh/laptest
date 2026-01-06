@echo off
title ASUS TUF F15 Battery Test - Quick (5 min)
color 0A

echo.
echo  ╔══════════════════════════════════════════════════════════════════╗
echo  ║      ASUS TUF F15 Battery Test - QUICK TEST (5 minutes)         ║
echo  ╚══════════════════════════════════════════════════════════════════╝
echo.
echo  This will stress test your laptop for 5 minutes to evaluate:
echo  - Battery drain rate
echo  - CPU/GPU temperatures
echo  - Overall system health
echo.
echo  IMPORTANT: Unplug your charger for accurate results!
echo.
pause

powershell -ExecutionPolicy Bypass -File "%~dp0battery-test.ps1" -Mode quick

echo.
echo  Test complete! Check the 'reports' folder for results.
pause
