#!/bin/bash
#===============================================================================
# System Information Collector for Laptop Evaluation
# Collects detailed hardware specs for purchase validation
#===============================================================================

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPORT_DIR="${SCRIPT_DIR}/reports"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
INFO_FILE="${REPORT_DIR}/system_info_${TIMESTAMP}.md"

mkdir -p "${REPORT_DIR}"

echo -e "${CYAN}"
echo "╔══════════════════════════════════════════════════════════════════╗"
echo "║      ASUS TUF F15 System Information Collector                   ║"
echo "║      Hardware Validation for Purchase Evaluation                  ║"
echo "╚══════════════════════════════════════════════════════════════════╝"
echo -e "${NC}"

{
echo "# System Information Report - Laptop Evaluation"
echo ""
echo "**Generated:** $(date '+%Y-%m-%d %H:%M:%S')"
echo ""

# =============================================================================
# System Overview
# =============================================================================
echo "## System Overview"
echo ""
echo "| Property | Value |"
echo "|----------|-------|"

# Hostname
echo "| Hostname | $(hostname) |"

# Kernel
echo "| Kernel | $(uname -r) |"

# OS
if [ -f /etc/os-release ]; then
    OS=$(grep "PRETTY_NAME" /etc/os-release | cut -d= -f2 | tr -d '"')
    echo "| OS | ${OS} |"
fi

# Architecture
echo "| Architecture | $(uname -m) |"

# Uptime
echo "| Uptime | $(uptime -p) |"

echo ""

# =============================================================================
# CPU Information
# =============================================================================
echo "## CPU Information"
echo ""
echo "| Property | Value |"
echo "|----------|-------|"

if command -v lscpu &> /dev/null; then
    CPU_MODEL=$(lscpu | grep "Model name" | cut -d: -f2 | xargs)
    CPU_CORES=$(lscpu | grep "^CPU(s):" | cut -d: -f2 | xargs)
    CPU_THREADS=$(lscpu | grep "Thread(s) per core" | cut -d: -f2 | xargs)
    CPU_MHZ_MAX=$(lscpu | grep "CPU max MHz" | cut -d: -f2 | xargs || echo "N/A")
    CPU_MHZ_MIN=$(lscpu | grep "CPU min MHz" | cut -d: -f2 | xargs || echo "N/A")
    CPU_CACHE=$(lscpu | grep "L3 cache" | cut -d: -f2 | xargs || echo "N/A")

    echo "| Model | ${CPU_MODEL} |"
    echo "| Cores | ${CPU_CORES} |"
    echo "| Threads per Core | ${CPU_THREADS} |"
    echo "| Max Frequency | ${CPU_MHZ_MAX} MHz |"
    echo "| Min Frequency | ${CPU_MHZ_MIN} MHz |"
    echo "| L3 Cache | ${CPU_CACHE} |"
fi

echo ""

# =============================================================================
# GPU Information
# =============================================================================
echo "## GPU Information"
echo ""

# NVIDIA GPU
if command -v nvidia-smi &> /dev/null; then
    echo "### NVIDIA Discrete GPU"
    echo ""
    echo "| Property | Value |"
    echo "|----------|-------|"

    GPU_NAME=$(nvidia-smi --query-gpu=name --format=csv,noheader)
    GPU_DRIVER=$(nvidia-smi --query-gpu=driver_version --format=csv,noheader)
    GPU_VRAM=$(nvidia-smi --query-gpu=memory.total --format=csv,noheader)
    GPU_CUDA=$(nvidia-smi --query-gpu=compute_cap --format=csv,noheader 2>/dev/null || echo "N/A")
    GPU_POWER_LIMIT=$(nvidia-smi --query-gpu=power.limit --format=csv,noheader 2>/dev/null || echo "N/A")
    GPU_PCIE=$(nvidia-smi --query-gpu=pcie.link.gen.current --format=csv,noheader 2>/dev/null || echo "N/A")

    echo "| Model | ${GPU_NAME} |"
    echo "| Driver Version | ${GPU_DRIVER} |"
    echo "| VRAM | ${GPU_VRAM} |"
    echo "| Compute Capability | ${GPU_CUDA} |"
    echo "| Power Limit | ${GPU_POWER_LIMIT} |"
    echo "| PCIe Gen | ${GPU_PCIE} |"
    echo ""

    # Validation for RTX 4070
    if [[ "${GPU_NAME}" == *"4070"* ]]; then
        echo "✅ **RTX 4070 Confirmed**"
    else
        echo "⚠️ **Warning: Expected RTX 4070, found: ${GPU_NAME}**"
    fi
else
    echo "❌ **No NVIDIA GPU detected or drivers not installed**"
fi

echo ""

# Integrated GPU
echo "### Integrated GPU"
echo ""
if [ -d /sys/class/drm ]; then
    for card in /sys/class/drm/card*/device; do
        if [ -f "${card}/vendor" ]; then
            vendor=$(cat "${card}/vendor" 2>/dev/null || echo "Unknown")
            device=$(cat "${card}/device" 2>/dev/null || echo "Unknown")
            echo "- Vendor: ${vendor}, Device: ${device}"
        fi
    done
fi

echo ""

# =============================================================================
# Memory Information
# =============================================================================
echo "## Memory Information"
echo ""
echo "| Property | Value |"
echo "|----------|-------|"

if command -v free &> /dev/null; then
    TOTAL_MEM=$(free -h | awk '/^Mem:/ {print $2}')
    AVAIL_MEM=$(free -h | awk '/^Mem:/ {print $7}')
    SWAP_TOTAL=$(free -h | awk '/^Swap:/ {print $2}')

    echo "| Total RAM | ${TOTAL_MEM} |"
    echo "| Available | ${AVAIL_MEM} |"
    echo "| Swap | ${SWAP_TOTAL} |"
fi

# Detailed memory info
if command -v dmidecode &> /dev/null && [ "$(id -u)" = "0" ]; then
    echo ""
    echo "### Memory Modules (requires root)"
    echo ""
    sudo dmidecode -t memory 2>/dev/null | grep -E "Size:|Speed:|Manufacturer:|Part Number:" | head -20
fi

echo ""

# =============================================================================
# Storage Information
# =============================================================================
echo "## Storage Information"
echo ""
echo "### Disk Layout"
echo ""
lsblk -o NAME,SIZE,TYPE,MOUNTPOINT,MODEL 2>/dev/null || echo "Could not get disk info"

echo ""
echo "### Disk Space"
echo ""
echo '```'
df -h --total 2>/dev/null | grep -E "Filesystem|/dev/|total"
echo '```'

# NVMe specific info
if [ -d /sys/class/nvme ]; then
    echo ""
    echo "### NVMe Drive Details"
    echo ""
    for nvme in /sys/class/nvme/nvme*; do
        if [ -f "${nvme}/model" ]; then
            model=$(cat "${nvme}/model" | xargs)
            serial=$(cat "${nvme}/serial" 2>/dev/null | xargs || echo "N/A")
            fw=$(cat "${nvme}/firmware_rev" 2>/dev/null | xargs || echo "N/A")
            echo "- **Model:** ${model}"
            echo "  - Serial: ${serial}"
            echo "  - Firmware: ${fw}"
        fi
    done
fi

echo ""

# =============================================================================
# Battery Information
# =============================================================================
echo "## Battery Information"
echo ""

BAT_PATH=""
if [ -d /sys/class/power_supply/BAT0 ]; then
    BAT_PATH="/sys/class/power_supply/BAT0"
elif [ -d /sys/class/power_supply/BAT1 ]; then
    BAT_PATH="/sys/class/power_supply/BAT1"
fi

if [ -n "$BAT_PATH" ]; then
    echo "| Property | Value |"
    echo "|----------|-------|"

    # Manufacturer
    if [ -f "${BAT_PATH}/manufacturer" ]; then
        echo "| Manufacturer | $(cat ${BAT_PATH}/manufacturer) |"
    fi

    # Model
    if [ -f "${BAT_PATH}/model_name" ]; then
        echo "| Model | $(cat ${BAT_PATH}/model_name) |"
    fi

    # Technology
    if [ -f "${BAT_PATH}/technology" ]; then
        echo "| Technology | $(cat ${BAT_PATH}/technology) |"
    fi

    # Capacity
    if [ -f "${BAT_PATH}/capacity" ]; then
        echo "| Current Charge | $(cat ${BAT_PATH}/capacity)% |"
    fi

    # Status
    if [ -f "${BAT_PATH}/status" ]; then
        echo "| Status | $(cat ${BAT_PATH}/status) |"
    fi

    # Design capacity vs Full capacity (battery health)
    if [ -f "${BAT_PATH}/energy_full_design" ] && [ -f "${BAT_PATH}/energy_full" ]; then
        DESIGN=$(cat ${BAT_PATH}/energy_full_design)
        FULL=$(cat ${BAT_PATH}/energy_full)
        HEALTH=$(echo "scale=1; ($FULL * 100) / $DESIGN" | bc)
        DESIGN_WH=$(echo "scale=2; $DESIGN / 1000000" | bc)
        FULL_WH=$(echo "scale=2; $FULL / 1000000" | bc)

        echo "| Design Capacity | ${DESIGN_WH} Wh |"
        echo "| Current Capacity | ${FULL_WH} Wh |"
        echo "| Battery Health | ${HEALTH}% |"

        echo ""
        if (( $(echo "$HEALTH > 95" | bc -l) )); then
            echo "✅ **Battery Health: Excellent** (${HEALTH}%)"
        elif (( $(echo "$HEALTH > 80" | bc -l) )); then
            echo "✅ **Battery Health: Good** (${HEALTH}%)"
        elif (( $(echo "$HEALTH > 60" | bc -l) )); then
            echo "⚠️ **Battery Health: Fair** (${HEALTH}%) - Some wear detected"
        else
            echo "❌ **Battery Health: Poor** (${HEALTH}%) - Consider replacement"
        fi
    elif [ -f "${BAT_PATH}/charge_full_design" ] && [ -f "${BAT_PATH}/charge_full" ]; then
        DESIGN=$(cat ${BAT_PATH}/charge_full_design)
        FULL=$(cat ${BAT_PATH}/charge_full)
        HEALTH=$(echo "scale=1; ($FULL * 100) / $DESIGN" | bc)

        echo "| Battery Health | ${HEALTH}% |"
    fi

    # Cycle count
    if [ -f "${BAT_PATH}/cycle_count" ]; then
        CYCLES=$(cat ${BAT_PATH}/cycle_count)
        echo ""
        echo "| Charge Cycles | ${CYCLES} |"

        if [ "$CYCLES" -lt 50 ]; then
            echo ""
            echo "✅ **Low cycle count** - Battery is relatively new"
        elif [ "$CYCLES" -lt 300 ]; then
            echo ""
            echo "✅ **Normal cycle count** - Battery in good condition"
        else
            echo ""
            echo "⚠️ **High cycle count** - Battery has significant use"
        fi
    fi
else
    echo "❌ **No battery detected**"
fi

echo ""

# =============================================================================
# Display Information
# =============================================================================
echo "## Display Information"
echo ""

if command -v xrandr &> /dev/null && [ -n "$DISPLAY" ]; then
    echo "### Connected Displays"
    echo ""
    echo '```'
    xrandr --query 2>/dev/null | grep -E "connected|[0-9]+x[0-9]+" | head -20
    echo '```'
fi

# Check for specific display info
if [ -d /sys/class/drm ]; then
    echo ""
    echo "### Panel Information"
    echo ""
    for conn in /sys/class/drm/card*-*/; do
        if [ -f "${conn}status" ]; then
            status=$(cat "${conn}status")
            name=$(basename "$conn")
            echo "- ${name}: ${status}"
        fi
    done
fi

echo ""

# =============================================================================
# Network Information
# =============================================================================
echo "## Network Interfaces"
echo ""
echo "| Interface | Status | Speed |"
echo "|-----------|--------|-------|"

for iface in /sys/class/net/*; do
    name=$(basename "$iface")
    if [ -f "${iface}/operstate" ]; then
        state=$(cat "${iface}/operstate")
        speed=$(cat "${iface}/speed" 2>/dev/null || echo "N/A")
        echo "| ${name} | ${state} | ${speed} Mbps |"
    fi
done

echo ""

# WiFi details
if command -v iwconfig &> /dev/null; then
    echo "### WiFi Adapter"
    echo ""
    echo '```'
    iwconfig 2>/dev/null | grep -v "no wireless"
    echo '```'
fi

echo ""

# =============================================================================
# USB Devices
# =============================================================================
echo "## USB Devices"
echo ""
if command -v lsusb &> /dev/null; then
    echo '```'
    lsusb
    echo '```'
fi

echo ""

# =============================================================================
# PCI Devices (Key Components)
# =============================================================================
echo "## Key PCI Devices"
echo ""
if command -v lspci &> /dev/null; then
    echo '```'
    lspci | grep -E "VGA|3D|Audio|Network|Ethernet|WiFi|Bluetooth|USB|NVMe|SATA"
    echo '```'
fi

echo ""

# =============================================================================
# Thermal Sensors
# =============================================================================
echo "## Thermal Sensors"
echo ""

if command -v sensors &> /dev/null; then
    echo '```'
    sensors 2>/dev/null
    echo '```'
else
    echo "Install lm-sensors: sudo apt install lm-sensors && sudo sensors-detect"
fi

echo ""

# =============================================================================
# ASUS Specific (if available)
# =============================================================================
if [ -d /sys/devices/platform/asus-nb-wmi ]; then
    echo "## ASUS-Specific Features"
    echo ""

    # Check for armoury crate / asus features
    if [ -f /sys/devices/platform/asus-nb-wmi/throttle_thermal_policy ]; then
        policy=$(cat /sys/devices/platform/asus-nb-wmi/throttle_thermal_policy)
        case $policy in
            0) mode="Performance" ;;
            1) mode="Balanced" ;;
            2) mode="Silent" ;;
            *) mode="Unknown ($policy)" ;;
        esac
        echo "- **Thermal Policy:** ${mode}"
    fi

    if [ -f /sys/devices/platform/asus-nb-wmi/panel_od ]; then
        echo "- **Panel Overdrive:** $(cat /sys/devices/platform/asus-nb-wmi/panel_od)"
    fi

    echo ""
fi

# =============================================================================
# Validation Summary
# =============================================================================
echo "## Purchase Validation Summary"
echo ""

echo "### Expected Specifications (ASUS TUF F15 RTX 4070)"
echo ""
echo "| Component | Expected | Status |"
echo "|-----------|----------|--------|"

# CPU validation
if [[ "${CPU_MODEL}" == *"Intel"* ]] || [[ "${CPU_MODEL}" == *"AMD"* ]]; then
    if [[ "${CPU_MODEL}" == *"i7"* ]] || [[ "${CPU_MODEL}" == *"i9"* ]] || [[ "${CPU_MODEL}" == *"Ryzen 7"* ]] || [[ "${CPU_MODEL}" == *"Ryzen 9"* ]]; then
        echo "| CPU | High-end i7/i9/Ryzen | ✅ ${CPU_MODEL} |"
    else
        echo "| CPU | High-end i7/i9/Ryzen | ⚠️ ${CPU_MODEL} |"
    fi
fi

# GPU validation
if command -v nvidia-smi &> /dev/null; then
    GPU_NAME=$(nvidia-smi --query-gpu=name --format=csv,noheader)
    if [[ "${GPU_NAME}" == *"4070"* ]]; then
        echo "| GPU | RTX 4070 | ✅ Confirmed |"
    else
        echo "| GPU | RTX 4070 | ❌ Found: ${GPU_NAME} |"
    fi
else
    echo "| GPU | RTX 4070 | ⚠️ Cannot verify (install nvidia-smi) |"
fi

# RAM validation (TUF F15 typically has 16GB+)
TOTAL_RAM_GB=$(free -g | awk '/^Mem:/ {print $2}')
if [ "$TOTAL_RAM_GB" -ge 16 ]; then
    echo "| RAM | 16GB+ | ✅ ${TOTAL_MEM} |"
else
    echo "| RAM | 16GB+ | ⚠️ ${TOTAL_MEM} (lower than typical) |"
fi

# Battery health
if [ -n "$HEALTH" ]; then
    if (( $(echo "$HEALTH > 90" | bc -l) )); then
        echo "| Battery | >90% health | ✅ ${HEALTH}% |"
    else
        echo "| Battery | >90% health | ⚠️ ${HEALTH}% |"
    fi
fi

echo ""
echo "---"
echo "*Report generated by ASUS TUF F15 Evaluation Suite*"

} > "${INFO_FILE}"

# Also output to terminal
cat "${INFO_FILE}"

echo ""
echo -e "${GREEN}Report saved to: ${INFO_FILE}${NC}"
