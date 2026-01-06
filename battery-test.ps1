#===============================================================================
# ASUS TUF F15 (RTX 4070) Battery Test Suite for Windows
# Comprehensive battery drain testing with CPU, GPU stress
#===============================================================================

param(
    [ValidateSet("quick", "medium", "full", "monitor", "info")]
    [string]$Mode = "quick",

    [int]$Duration = 0,  # Auto-set based on mode
    [int]$SampleInterval = 10,
    [int]$MinBattery = 10,
    [switch]$SkipGPU,
    [switch]$SkipCPU
)

# Configuration based on mode
switch ($Mode) {
    "quick"   { if ($Duration -eq 0) { $Duration = 300 }  }  # 5 minutes
    "medium"  { if ($Duration -eq 0) { $Duration = 1800 } }  # 30 minutes
    "full"    { if ($Duration -eq 0) { $Duration = 7200 } }  # 2 hours
    "monitor" { $Duration = 999999 }  # Continuous
    "info"    { $Duration = 0 }  # Just show info
}

# Create directories
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$LogDir = Join-Path $ScriptDir "logs"
$ReportDir = Join-Path $ScriptDir "reports"
$Timestamp = Get-Date -Format "yyyyMMdd_HHmmss"

New-Item -ItemType Directory -Force -Path $LogDir | Out-Null
New-Item -ItemType Directory -Force -Path $ReportDir | Out-Null

$LogFile = Join-Path $LogDir "battery_test_$Timestamp.log"
$CsvFile = Join-Path $LogDir "battery_data_$Timestamp.csv"
$ReportFile = Join-Path $ReportDir "report_$Timestamp.md"

#===============================================================================
# Utility Functions
#===============================================================================

function Write-Log {
    param([string]$Level, [string]$Message)
    $ts = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    "$ts [$Level] $Message" | Tee-Object -FilePath $LogFile -Append
}

function Show-Header {
    Write-Host ""
    Write-Host "╔══════════════════════════════════════════════════════════════════╗" -ForegroundColor Cyan
    Write-Host "║      ASUS TUF F15 (RTX 4070) Battery Test Suite - Windows        ║" -ForegroundColor Cyan
    Write-Host "║      Comprehensive Battery Drain Analysis                         ║" -ForegroundColor Cyan
    Write-Host "╚══════════════════════════════════════════════════════════════════╝" -ForegroundColor Cyan
    Write-Host ""
}

#===============================================================================
# Battery Information Functions
#===============================================================================

function Get-BatteryInfo {
    $battery = Get-WmiObject -Class Win32_Battery -ErrorAction SilentlyContinue

    if (-not $battery) {
        return @{
            Present = $false
            Percentage = 0
            Status = "No Battery"
            PluggedIn = $true
        }
    }

    $status = switch ($battery.BatteryStatus) {
        1 { "Discharging" }
        2 { "AC Power" }
        3 { "Fully Charged" }
        4 { "Low" }
        5 { "Critical" }
        6 { "Charging" }
        7 { "Charging High" }
        8 { "Charging Low" }
        9 { "Charging Critical" }
        default { "Unknown" }
    }

    return @{
        Present = $true
        Percentage = $battery.EstimatedChargeRemaining
        Status = $status
        PluggedIn = ($battery.BatteryStatus -eq 2 -or $battery.BatteryStatus -eq 6)
        RunTime = $battery.EstimatedRunTime
        DesignCapacity = $battery.DesignCapacity
        FullChargeCapacity = $battery.FullChargeCapacity
    }
}

function Get-DetailedBatteryReport {
    # Generate Windows battery report
    $reportPath = Join-Path $env:TEMP "battery-report.xml"
    try {
        powercfg /batteryreport /xml /output $reportPath 2>$null

        if (Test-Path $reportPath) {
            [xml]$report = Get-Content $reportPath
            $battery = $report.BatteryReport.Batteries.Battery

            return @{
                DesignCapacity = [int]$battery.DesignCapacity
                FullChargeCapacity = [int]$battery.FullChargeCapacity
                CycleCount = [int]$battery.CycleCount
                Health = [math]::Round(([int]$battery.FullChargeCapacity / [int]$battery.DesignCapacity) * 100, 1)
            }
        }
    } catch {
        return $null
    }
    return $null
}

#===============================================================================
# System Information Functions
#===============================================================================

function Get-CPUInfo {
    $cpu = Get-WmiObject -Class Win32_Processor | Select-Object -First 1
    $temp = 0

    # Try to get CPU temperature
    try {
        $thermal = Get-WmiObject -Namespace "root/wmi" -Class MSAcpi_ThermalZoneTemperature -ErrorAction SilentlyContinue
        if ($thermal) {
            $temp = [math]::Round(($thermal.CurrentTemperature - 2732) / 10, 1)
        }
    } catch {}

    return @{
        Name = $cpu.Name
        Cores = $cpu.NumberOfCores
        Threads = $cpu.NumberOfLogicalProcessors
        MaxSpeed = $cpu.MaxClockSpeed
        CurrentSpeed = $cpu.CurrentClockSpeed
        Load = $cpu.LoadPercentage
        Temperature = $temp
    }
}

function Get-GPUInfo {
    $gpu = @{
        Name = "Unknown"
        DriverVersion = "Unknown"
        VRAM = 0
        Temperature = 0
        Load = 0
        Power = 0
    }

    # Try nvidia-smi first
    $nvidiaSmi = "C:\Windows\System32\nvidia-smi.exe"
    if (Test-Path $nvidiaSmi) {
        try {
            $gpuName = & $nvidiaSmi --query-gpu=name --format=csv,noheader 2>$null
            $gpuTemp = & $nvidiaSmi --query-gpu=temperature.gpu --format=csv,noheader,nounits 2>$null
            $gpuLoad = & $nvidiaSmi --query-gpu=utilization.gpu --format=csv,noheader,nounits 2>$null
            $gpuPower = & $nvidiaSmi --query-gpu=power.draw --format=csv,noheader,nounits 2>$null
            $gpuVram = & $nvidiaSmi --query-gpu=memory.total --format=csv,noheader 2>$null
            $gpuDriver = & $nvidiaSmi --query-gpu=driver_version --format=csv,noheader 2>$null

            $gpu.Name = $gpuName.Trim()
            $gpu.Temperature = [int]$gpuTemp
            $gpu.Load = [int]$gpuLoad
            $gpu.Power = [float]$gpuPower
            $gpu.VRAM = $gpuVram.Trim()
            $gpu.DriverVersion = $gpuDriver.Trim()
        } catch {}
    } else {
        # Fallback to WMI
        $wmiGpu = Get-WmiObject -Class Win32_VideoController | Where-Object { $_.Name -like "*NVIDIA*" -or $_.Name -like "*RTX*" } | Select-Object -First 1
        if ($wmiGpu) {
            $gpu.Name = $wmiGpu.Name
            $gpu.DriverVersion = $wmiGpu.DriverVersion
            $gpu.VRAM = "$([math]::Round($wmiGpu.AdapterRAM / 1GB, 1)) GB"
        }
    }

    return $gpu
}

function Get-MemoryInfo {
    $os = Get-WmiObject -Class Win32_OperatingSystem
    $total = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
    $free = [math]::Round($os.FreePhysicalMemory / 1MB, 1)
    $used = $total - $free
    $usagePercent = [math]::Round(($used / $total) * 100, 1)

    return @{
        TotalGB = $total
        UsedGB = $used
        FreeGB = $free
        UsagePercent = $usagePercent
    }
}

function Get-DiskInfo {
    $disks = Get-WmiObject -Class Win32_DiskDrive | ForEach-Object {
        @{
            Model = $_.Model
            Size = "$([math]::Round($_.Size / 1GB, 0)) GB"
            MediaType = $_.MediaType
        }
    }
    return $disks
}

#===============================================================================
# Stress Test Functions
#===============================================================================

$StressJobs = @()

function Start-CPUStress {
    param([int]$Threads = 8)

    Write-Log "INFO" "Starting CPU stress test with $Threads threads..."

    $script:CPUStressJobs = 1..$Threads | ForEach-Object {
        Start-Job -ScriptBlock {
            while ($true) {
                $result = 1
                for ($i = 1; $i -lt 10000; $i++) {
                    $result = $result * $i / ($i + 1) + [Math]::Sqrt($i)
                }
            }
        }
    }

    Write-Host "  CPU stress started ($Threads threads)" -ForegroundColor Green
}

function Start-GPUStress {
    Write-Log "INFO" "Starting GPU stress test..."

    # Check for FurMark or use built-in DirectX stress
    $furmark = "C:\Program Files\Geeks3D\FurMark\FurMark.exe"
    $furmarkAlt = "C:\Program Files (x86)\Geeks3D\FurMark\FurMark.exe"

    if (Test-Path $furmark) {
        Start-Process $furmark -ArgumentList "/nogui /msaa=0 /width=1920 /height=1080 /run_mode=1" -WindowStyle Minimized
        Write-Host "  GPU stress started (FurMark)" -ForegroundColor Green
    } elseif (Test-Path $furmarkAlt) {
        Start-Process $furmarkAlt -ArgumentList "/nogui /msaa=0 /width=1920 /height=1080 /run_mode=1" -WindowStyle Minimized
        Write-Host "  GPU stress started (FurMark)" -ForegroundColor Green
    } else {
        # Fallback: Use PowerShell + DirectX rendering loop
        $script:GPUStressJob = Start-Job -ScriptBlock {
            Add-Type -AssemblyName System.Windows.Forms
            Add-Type -AssemblyName System.Drawing

            $form = New-Object System.Windows.Forms.Form
            $form.Text = "GPU Stress Test"
            $form.Width = 800
            $form.Height = 600
            $form.WindowState = [System.Windows.Forms.FormWindowState]::Minimized
            $form.ShowInTaskbar = $false

            $timer = New-Object System.Windows.Forms.Timer
            $timer.Interval = 1

            $frame = 0
            $timer.Add_Tick({
                $g = $form.CreateGraphics()
                for ($i = 0; $i -lt 100; $i++) {
                    $brush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb((Get-Random -Max 256), (Get-Random -Max 256), (Get-Random -Max 256)))
                    $g.FillRectangle($brush, (Get-Random -Max 800), (Get-Random -Max 600), 50, 50)
                }
                $script:frame++
            })

            $timer.Start()
            $form.ShowDialog()
        }

        Write-Host "  GPU stress started (DirectX fallback - consider installing FurMark for better stress)" -ForegroundColor Yellow
    }
}

function Stop-AllStress {
    Write-Log "INFO" "Stopping stress tests..."

    # Stop CPU jobs
    if ($script:CPUStressJobs) {
        $script:CPUStressJobs | Stop-Job -PassThru | Remove-Job -Force
        $script:CPUStressJobs = @()
    }

    # Stop FurMark
    Get-Process -Name "FurMark*" -ErrorAction SilentlyContinue | Stop-Process -Force

    # Stop GPU job
    if ($script:GPUStressJob) {
        $script:GPUStressJob | Stop-Job -PassThru | Remove-Job -Force
        $script:GPUStressJob = $null
    }

    Write-Host "  Stress tests stopped" -ForegroundColor Green
}

#===============================================================================
# Data Collection
#===============================================================================

function Initialize-CSV {
    "timestamp,elapsed_sec,battery_pct,battery_status,cpu_temp,cpu_load,gpu_temp,gpu_load,gpu_power,mem_usage" | Out-File -FilePath $CsvFile -Encoding UTF8
}

function Collect-Sample {
    param([int]$Elapsed)

    $ts = Get-Date -Format "yyyy-MM-dd HH:mm:ss"

    $battery = Get-BatteryInfo
    $cpu = Get-CPUInfo
    $gpu = Get-GPUInfo
    $mem = Get-MemoryInfo

    # Log to CSV
    "$ts,$Elapsed,$($battery.Percentage),$($battery.Status),$($cpu.Temperature),$($cpu.Load),$($gpu.Temperature),$($gpu.Load),$($gpu.Power),$($mem.UsagePercent)" | Out-File -FilePath $CsvFile -Append -Encoding UTF8

    # Display
    $statusColor = if ($battery.PluggedIn) { "Yellow" } else { "Green" }
    Write-Host "[${Elapsed}s] " -NoNewline -ForegroundColor DarkGray
    Write-Host "Battery: $($battery.Percentage)% " -NoNewline -ForegroundColor $statusColor
    Write-Host "| CPU: $($cpu.Temperature)°C/$($cpu.Load)% " -NoNewline -ForegroundColor Cyan
    Write-Host "| GPU: $($gpu.Temperature)°C/$($gpu.Load)%/$($gpu.Power)W " -NoNewline -ForegroundColor Magenta
    Write-Host "| RAM: $($mem.UsagePercent)%" -ForegroundColor Blue

    return $battery.Percentage
}

#===============================================================================
# Reporting
#===============================================================================

function Generate-Report {
    param(
        [int]$StartBattery,
        [int]$EndBattery,
        [int]$TotalTime
    )

    $drain = $StartBattery - $EndBattery
    $drainRate = if ($TotalTime -gt 0) { [math]::Round($drain / ($TotalTime / 3600), 2) } else { 0 }
    $estimatedLife = if ($drainRate -gt 0) { [math]::Round(100 / $drainRate, 1) } else { "N/A" }

    $cpu = Get-CPUInfo
    $gpu = Get-GPUInfo
    $batteryDetail = Get-DetailedBatteryReport

    # Calculate averages from CSV if available
    $avgPower = 0
    $avgCpuTemp = 0
    $avgGpuTemp = 0
    if (Test-Path $CsvFile) {
        $data = Import-Csv $CsvFile
        if ($data.Count -gt 0) {
            $avgPower = [math]::Round(($data.gpu_power | Where-Object { $_ } | Measure-Object -Average).Average, 1)
            $avgCpuTemp = [math]::Round(($data.cpu_temp | Where-Object { $_ } | Measure-Object -Average).Average, 1)
            $avgGpuTemp = [math]::Round(($data.gpu_temp | Where-Object { $_ } | Measure-Object -Average).Average, 1)
        }
    }

    $timeFormatted = "{0:D2}:{1:D2}:{2:D2}" -f [int]($TotalTime / 3600), [int](($TotalTime % 3600) / 60), [int]($TotalTime % 60)

    $report = @"
# Battery Test Report - ASUS TUF F15 (RTX 4070)

**Test Date:** $(Get-Date -Format "yyyy-MM-dd HH:mm:ss")
**Test Duration:** $timeFormatted
**Test Mode:** $Mode

## System Information

| Component | Details |
|-----------|---------|
| CPU | $($cpu.Name) |
| GPU | $($gpu.Name) |
| GPU VRAM | $($gpu.VRAM) |
| GPU Driver | $($gpu.DriverVersion) |
| OS | $(Get-WmiObject -Class Win32_OperatingSystem | Select-Object -ExpandProperty Caption) |

## Battery Results

| Metric | Value |
|--------|-------|
| Starting Battery | $StartBattery% |
| Ending Battery | $EndBattery% |
| Battery Drained | $drain% |
| Drain Rate | $drainRate%/hour |
| Estimated Battery Life | $estimatedLife hours |

## Battery Health

| Metric | Value |
|--------|-------|
| Design Capacity | $($batteryDetail.DesignCapacity) mWh |
| Full Charge Capacity | $($batteryDetail.FullChargeCapacity) mWh |
| Battery Health | $($batteryDetail.Health)% |
| Charge Cycles | $($batteryDetail.CycleCount) |

## Thermal Performance

| Component | Average |
|-----------|---------|
| CPU Temperature | $avgCpuTemp°C |
| GPU Temperature | $avgGpuTemp°C |
| Avg GPU Power | $avgPower W |

## Purchase Evaluation

$(if ($batteryDetail.Health -gt 95) {
"✅ **Battery Health: EXCELLENT** - This is a new or lightly used battery"
} elseif ($batteryDetail.Health -gt 85) {
"✅ **Battery Health: GOOD** - Battery is in good condition"
} elseif ($batteryDetail.Health -gt 70) {
"⚠️ **Battery Health: FAIR** - Some degradation, consider negotiating price"
} else {
"❌ **Battery Health: POOR** - Significant degradation, negotiate heavily or pass"
})

$(if ($batteryDetail.CycleCount -lt 50) {
"✅ **Charge Cycles: LOW** - Battery has minimal use"
} elseif ($batteryDetail.CycleCount -lt 200) {
"✅ **Charge Cycles: NORMAL** - Expected for a used laptop"
} else {
"⚠️ **Charge Cycles: HIGH** - Battery has significant use"
})

$(if ($gpu.Name -like "*4070*") {
"✅ **GPU Verified: RTX 4070 confirmed**"
} else {
"⚠️ **GPU: $($gpu.Name)** - Verify this matches advertised specs"
})

## Data Files

- **Log:** $LogFile
- **CSV Data:** $CsvFile

---
*Generated by ASUS TUF F15 Battery Test Suite*
"@

    $report | Out-File -FilePath $ReportFile -Encoding UTF8
    Write-Log "INFO" "Report saved to: $ReportFile"
    Write-Host "`nReport generated: $ReportFile" -ForegroundColor Green
}

#===============================================================================
# Main Test
#===============================================================================

function Show-SystemInfo {
    Show-Header

    Write-Host "SYSTEM INFORMATION" -ForegroundColor Yellow
    Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor DarkGray

    $cpu = Get-CPUInfo
    Write-Host "`n[CPU]" -ForegroundColor Cyan
    Write-Host "  Model: $($cpu.Name)"
    Write-Host "  Cores/Threads: $($cpu.Cores)/$($cpu.Threads)"
    Write-Host "  Max Speed: $($cpu.MaxSpeed) MHz"

    $gpu = Get-GPUInfo
    Write-Host "`n[GPU]" -ForegroundColor Magenta
    Write-Host "  Model: $($gpu.Name)"
    Write-Host "  VRAM: $($gpu.VRAM)"
    Write-Host "  Driver: $($gpu.DriverVersion)"
    if ($gpu.Name -like "*4070*") {
        Write-Host "  ✅ RTX 4070 CONFIRMED" -ForegroundColor Green
    } else {
        Write-Host "  ⚠️ Expected RTX 4070" -ForegroundColor Yellow
    }

    $mem = Get-MemoryInfo
    Write-Host "`n[MEMORY]" -ForegroundColor Blue
    Write-Host "  Total: $($mem.TotalGB) GB"
    Write-Host "  Used: $($mem.UsedGB) GB ($($mem.UsagePercent)%)"

    $battery = Get-BatteryInfo
    $batteryDetail = Get-DetailedBatteryReport
    Write-Host "`n[BATTERY]" -ForegroundColor Yellow
    Write-Host "  Current Charge: $($battery.Percentage)%"
    Write-Host "  Status: $($battery.Status)"
    if ($batteryDetail) {
        Write-Host "  Design Capacity: $($batteryDetail.DesignCapacity) mWh"
        Write-Host "  Full Charge Capacity: $($batteryDetail.FullChargeCapacity) mWh"
        Write-Host "  Health: $($batteryDetail.Health)%" -NoNewline
        if ($batteryDetail.Health -gt 90) {
            Write-Host " ✅ EXCELLENT" -ForegroundColor Green
        } elseif ($batteryDetail.Health -gt 75) {
            Write-Host " ✅ GOOD" -ForegroundColor Green
        } else {
            Write-Host " ⚠️ DEGRADED" -ForegroundColor Yellow
        }
        Write-Host "  Charge Cycles: $($batteryDetail.CycleCount)"
    }

    $disks = Get-DiskInfo
    Write-Host "`n[STORAGE]" -ForegroundColor DarkYellow
    foreach ($disk in $disks) {
        Write-Host "  $($disk.Model) - $($disk.Size)"
    }

    Write-Host "`n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor DarkGray
}

function Run-BatteryTest {
    Show-Header

    # Check battery
    $battery = Get-BatteryInfo
    if (-not $battery.Present) {
        Write-Host "ERROR: No battery detected!" -ForegroundColor Red
        return
    }

    if ($battery.PluggedIn) {
        Write-Host "WARNING: AC adapter is connected!" -ForegroundColor Yellow
        Write-Host "For accurate testing, please unplug the charger." -ForegroundColor Yellow
        $confirm = Read-Host "Continue anyway? (y/n)"
        if ($confirm -ne 'y') { return }
    }

    # Initialize
    Initialize-CSV
    Write-Log "INFO" "Battery test started - Mode: $Mode, Duration: $Duration seconds"

    $startBattery = $battery.Percentage
    Write-Host "Starting Battery: $startBattery%" -ForegroundColor Green
    Write-Host "Test Duration: $([math]::Round($Duration / 60)) minutes" -ForegroundColor Green
    Write-Host ""

    # Start stress tests
    if (-not $SkipCPU) {
        Start-CPUStress -Threads ([Environment]::ProcessorCount)
    }

    if (-not $SkipGPU) {
        Start-GPUStress
    }

    Write-Host "`nTest running... Press Ctrl+C to stop early.`n" -ForegroundColor Cyan
    Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor DarkGray

    # Main loop
    $elapsed = 0
    $currentBattery = $startBattery

    try {
        while ($elapsed -lt $Duration) {
            $currentBattery = Collect-Sample -Elapsed $elapsed

            if ($currentBattery -le $MinBattery) {
                Write-Log "WARN" "Battery at $currentBattery%, stopping to protect battery"
                Write-Host "`nStopping: Battery at minimum level ($MinBattery%)" -ForegroundColor Yellow
                break
            }

            Start-Sleep -Seconds $SampleInterval
            $elapsed += $SampleInterval
        }
    }
    finally {
        Stop-AllStress
    }

    Write-Host "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" -ForegroundColor DarkGray

    # Final stats
    $endBattery = (Get-BatteryInfo).Percentage
    $drain = $startBattery - $endBattery

    Write-Host "`n════════════════════════════════════════════════════════════════" -ForegroundColor Green
    Write-Host "  Test Complete!" -ForegroundColor Green
    Write-Host "  Battery: $startBattery% -> $endBattery% (-$drain%)" -ForegroundColor Green
    $timeFormatted = "{0:D2}:{1:D2}:{2:D2}" -f [int]($elapsed / 3600), [int](($elapsed % 3600) / 60), [int]($elapsed % 60)
    Write-Host "  Duration: $timeFormatted" -ForegroundColor Green
    Write-Host "════════════════════════════════════════════════════════════════" -ForegroundColor Green

    Generate-Report -StartBattery $startBattery -EndBattery $endBattery -TotalTime $elapsed
}

#===============================================================================
# Entry Point
#===============================================================================

# Require admin for some features
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "TIP: Run as Administrator for full battery details" -ForegroundColor Yellow
}

switch ($Mode) {
    "info"    { Show-SystemInfo }
    "monitor" { Run-BatteryTest }
    default   { Run-BatteryTest }
}
