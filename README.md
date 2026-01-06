# ASUS TUF F15 (RTX 4070) Laptop Test Suite

Quick and comprehensive testing tools for evaluating an ASUS TUF F15 gaming laptop before purchase.

---

## ⚡ ONE-LINER: Clone & Run

**Open CMD or PowerShell on the laptop and paste:**

```cmd
git clone https://github.com/cryptokoh/laptest.git && cd laptest && QUICK-HEALTH-CHECK.bat
```

**Or step by step:**
```cmd
git clone https://github.com/cryptokoh/laptest.git
cd laptest
QUICK-HEALTH-CHECK.bat
```

---

## 🚀 Quick Start (Windows)

After cloning, simply **double-click** one of these files:

| File | Purpose | Duration |
|------|---------|----------|
| `QUICK-HEALTH-CHECK.bat` | **START HERE!** Instant system & battery health report | ~10 seconds |
| `RUN-QUICK-TEST.bat` | Stress test with battery drain measurement | 5 minutes |
| `RUN-SYSTEM-INFO.bat` | Detailed system information | ~10 seconds |

## 📋 What Gets Tested

### Quick Health Check (Run First!)
- ✅ **CPU verification** - Model, cores, threads
- ✅ **GPU verification** - Confirms RTX 4070
- ✅ **RAM check** - Total memory
- ✅ **Battery health** - Critical for used laptops!
  - Design vs current capacity
  - Charge cycle count
  - Health percentage
- ✅ **Storage** - SSD/NVMe detection
- ✅ **Display** - Resolution check

### Battery Stress Test
- 🔥 CPU stress (all cores)
- 🔥 GPU stress (via FurMark if installed)
- 📊 Real-time monitoring
- 📈 Drain rate calculation
- 🌡️ Temperature tracking
- 📝 Detailed report generation

## 🔍 Purchase Evaluation Guide

### Battery Health Interpretation

| Health % | Cycles | Verdict |
|----------|--------|---------|
| >95% | <50 | ✅ **Excellent** - Like new! |
| 85-95% | 50-150 | ✅ **Good** - Normal condition |
| 70-85% | 150-300 | ⚠️ **Fair** - Negotiate 10-15% off |
| <70% | >300 | ❌ **Poor** - Negotiate 20%+ or pass |

### GPU Verification
The script automatically verifies:
- RTX 4070 model name
- VRAM (should be 8GB)
- Driver version

### Red Flags to Watch For
- 🚩 Battery health below 80%
- 🚩 Charge cycles over 200
- 🚩 GPU not matching advertised specs
- 🚩 High idle temperatures (>60°C)
- 🚩 Less than 16GB RAM

## 📁 Output Files

After running tests, find results in:
```
laptest/
├── logs/           # Raw test data (CSV)
│   └── battery_data_YYYYMMDD_HHMMSS.csv
└── reports/        # Human-readable reports
    └── report_YYYYMMDD_HHMMSS.md
```

## 💻 Manual PowerShell Usage

```powershell
# Quick 5-minute test
.\battery-test.ps1 -Mode quick

# Show system info only
.\battery-test.ps1 -Mode info

# 30-minute medium test
.\battery-test.ps1 -Mode medium

# 2-hour full test
.\battery-test.ps1 -Mode full

# Monitor only (no stress)
.\battery-test.ps1 -Mode monitor

# Skip GPU stress (CPU only)
.\battery-test.ps1 -Mode quick -SkipGPU

# Custom duration (in seconds)
.\battery-test.ps1 -Duration 600
```

## 🛠️ Optional: Enhanced GPU Stress

For more accurate GPU testing, install [FurMark](https://geeks3d.com/furmark/):
1. Download from https://geeks3d.com/furmark/
2. Install to default location
3. The script will automatically detect and use it

## 📊 Sample Output

```
[0s]   Battery: 100% | CPU: 45°C/5%  | GPU: 42°C/0%/15W   | RAM: 35%
[10s]  Battery: 100% | CPU: 78°C/95% | GPU: 72°C/98%/120W | RAM: 42%
[20s]  Battery: 99%  | CPU: 82°C/98% | GPU: 75°C/99%/125W | RAM: 42%
...

════════════════════════════════════════════════════════════════
  Test Complete!
  Battery: 100% -> 95% (-5%)
  Duration: 00:05:00
════════════════════════════════════════════════════════════════
```

## 🐧 Linux Support

For Linux users, the repository also includes:
- `battery-test.sh` - Bash-based battery test
- `system-info.sh` - System information collector
- `quick-health-check.sh` - Quick health assessment

## ⚠️ Important Notes

1. **Unplug the charger** before running battery tests for accurate results
2. **Run as Administrator** for full battery details (right-click → Run as administrator)
3. **Close other apps** during stress tests for accurate measurements
4. Tests will automatically stop if battery drops below 10%

## 📜 License

MIT License - Use freely for laptop evaluation!

---

Made for evaluating ASUS TUF F15 RTX 4070 gaming laptops 🎮
