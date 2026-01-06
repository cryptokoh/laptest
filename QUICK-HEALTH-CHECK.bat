@echo off
title ASUS TUF F15 - Quick Health Check for Purchase
color 0E

echo.
echo  ╔══════════════════════════════════════════════════════════════════╗
echo  ║      QUICK HEALTH CHECK - Laptop Purchase Evaluation             ║
echo  ║      Run this FIRST when evaluating a laptop to buy!             ║
echo  ╚══════════════════════════════════════════════════════════════════╝
echo.

powershell -ExecutionPolicy Bypass -NoProfile -Command ^
"& {" ^
"Write-Host '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━' -ForegroundColor DarkGray;" ^
"Write-Host '1. CPU CHECK' -ForegroundColor Yellow;" ^
"Write-Host '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━' -ForegroundColor DarkGray;" ^
"$cpu = Get-WmiObject Win32_Processor | Select -First 1;" ^
"Write-Host ('   Model: ' + $cpu.Name);" ^
"Write-Host ('   Cores: ' + $cpu.NumberOfCores + ' / Threads: ' + $cpu.NumberOfLogicalProcessors);" ^
"if ($cpu.NumberOfCores -ge 8) { Write-Host '   [PASS] High-performance CPU' -ForegroundColor Green } else { Write-Host '   [WARN] Check CPU specs' -ForegroundColor Yellow };" ^
"Write-Host '';" ^
"Write-Host '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━' -ForegroundColor DarkGray;" ^
"Write-Host '2. GPU CHECK (RTX 4070 Expected)' -ForegroundColor Yellow;" ^
"Write-Host '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━' -ForegroundColor DarkGray;" ^
"$nvidiaSmi = 'C:\Windows\System32\nvidia-smi.exe';" ^
"if (Test-Path $nvidiaSmi) {" ^
"  $gpuName = (& $nvidiaSmi --query-gpu=name --format=csv,noheader 2>$null).Trim();" ^
"  $gpuVram = (& $nvidiaSmi --query-gpu=memory.total --format=csv,noheader 2>$null).Trim();" ^
"  $gpuDriver = (& $nvidiaSmi --query-gpu=driver_version --format=csv,noheader 2>$null).Trim();" ^
"  Write-Host ('   Model: ' + $gpuName);" ^
"  Write-Host ('   VRAM: ' + $gpuVram);" ^
"  Write-Host ('   Driver: ' + $gpuDriver);" ^
"  if ($gpuName -like '*4070*') { Write-Host '   [PASS] RTX 4070 CONFIRMED!' -ForegroundColor Green } else { Write-Host ('   [WARN] Expected RTX 4070, found: ' + $gpuName) -ForegroundColor Yellow }" ^
"} else {" ^
"  $wmiGpu = Get-WmiObject Win32_VideoController | Where { $_.Name -like '*NVIDIA*' -or $_.Name -like '*RTX*' } | Select -First 1;" ^
"  if ($wmiGpu) { Write-Host ('   Model: ' + $wmiGpu.Name); if ($wmiGpu.Name -like '*4070*') { Write-Host '   [PASS] RTX 4070 detected' -ForegroundColor Green } else { Write-Host '   [WARN] Verify GPU model' -ForegroundColor Yellow } }" ^
"  else { Write-Host '   [FAIL] No NVIDIA GPU detected!' -ForegroundColor Red }" ^
"};" ^
"Write-Host '';" ^
"Write-Host '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━' -ForegroundColor DarkGray;" ^
"Write-Host '3. MEMORY CHECK' -ForegroundColor Yellow;" ^
"Write-Host '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━' -ForegroundColor DarkGray;" ^
"$os = Get-WmiObject Win32_OperatingSystem;" ^
"$totalRam = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1);" ^
"Write-Host ('   Total RAM: ' + $totalRam + ' GB');" ^
"if ($totalRam -ge 16) { Write-Host '   [PASS] Good RAM for gaming' -ForegroundColor Green } else { Write-Host '   [WARN] Low RAM' -ForegroundColor Yellow };" ^
"Write-Host '';" ^
"Write-Host '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━' -ForegroundColor DarkGray;" ^
"Write-Host '4. BATTERY HEALTH (CRITICAL!)' -ForegroundColor Yellow;" ^
"Write-Host '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━' -ForegroundColor DarkGray;" ^
"$bat = Get-WmiObject Win32_Battery;" ^
"if ($bat) {" ^
"  Write-Host ('   Current Charge: ' + $bat.EstimatedChargeRemaining + '%%');" ^
"  $reportPath = Join-Path $env:TEMP 'battery-report.xml';" ^
"  powercfg /batteryreport /xml /output $reportPath 2>$null;" ^
"  if (Test-Path $reportPath) {" ^
"    [xml]$report = Get-Content $reportPath;" ^
"    $b = $report.BatteryReport.Batteries.Battery;" ^
"    $design = [int]$b.DesignCapacity;" ^
"    $full = [int]$b.FullChargeCapacity;" ^
"    $cycles = [int]$b.CycleCount;" ^
"    $health = [math]::Round(($full / $design) * 100, 1);" ^
"    Write-Host ('   Design Capacity: ' + $design + ' mWh');" ^
"    Write-Host ('   Current Capacity: ' + $full + ' mWh');" ^
"    Write-Host ('   Battery Health: ' + $health + '%%');" ^
"    Write-Host ('   Charge Cycles: ' + $cycles);" ^
"    Write-Host '';" ^
"    if ($health -gt 95) { Write-Host '   [PASS] Battery is EXCELLENT - like new!' -ForegroundColor Green }" ^
"    elseif ($health -gt 85) { Write-Host '   [PASS] Battery is GOOD' -ForegroundColor Green }" ^
"    elseif ($health -gt 70) { Write-Host '   [WARN] Battery has SOME WEAR - negotiate price!' -ForegroundColor Yellow }" ^
"    else { Write-Host '   [FAIL] Battery is DEGRADED - major price reduction!' -ForegroundColor Red };" ^
"    if ($cycles -lt 50) { Write-Host '   [PASS] Low cycle count - minimal use' -ForegroundColor Green }" ^
"    elseif ($cycles -lt 200) { Write-Host '   [OK] Normal cycle count' -ForegroundColor Cyan }" ^
"    else { Write-Host '   [WARN] High cycle count - heavy use' -ForegroundColor Yellow }" ^
"  }" ^
"} else { Write-Host '   [ERROR] No battery detected' -ForegroundColor Red };" ^
"Write-Host '';" ^
"Write-Host '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━' -ForegroundColor DarkGray;" ^
"Write-Host '5. STORAGE CHECK' -ForegroundColor Yellow;" ^
"Write-Host '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━' -ForegroundColor DarkGray;" ^
"Get-WmiObject Win32_DiskDrive | ForEach { Write-Host ('   ' + $_.Model + ' - ' + [math]::Round($_.Size/1GB) + ' GB') };" ^
"Write-Host '';" ^
"Write-Host '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━' -ForegroundColor DarkGray;" ^
"Write-Host '6. DISPLAY CHECK' -ForegroundColor Yellow;" ^
"Write-Host '━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━' -ForegroundColor DarkGray;" ^
"Add-Type -AssemblyName System.Windows.Forms;" ^
"$screen = [System.Windows.Forms.Screen]::PrimaryScreen;" ^
"Write-Host ('   Resolution: ' + $screen.Bounds.Width + 'x' + $screen.Bounds.Height);" ^
"Write-Host '';" ^
"Write-Host '══════════════════════════════════════════════════════════════' -ForegroundColor Green;" ^
"Write-Host '                    PURCHASE RECOMMENDATION                   ' -ForegroundColor Green;" ^
"Write-Host '══════════════════════════════════════════════════════════════' -ForegroundColor Green;" ^
"Write-Host '';" ^
"Write-Host '  Run RUN-QUICK-TEST.bat for a 5-minute stress test' -ForegroundColor Cyan;" ^
"Write-Host '  to verify thermal performance and battery drain rate.' -ForegroundColor Cyan;" ^
"Write-Host '';" ^
"}"

echo.
pause
