#!/bin/bash
#===============================================================================
# Quick Health Check for Laptop Purchase Evaluation
# Fast validation of key components and battery health
#===============================================================================

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

echo -e "${CYAN}"
echo "╔══════════════════════════════════════════════════════════════════╗"
echo "║      Quick Health Check - Laptop Purchase Evaluation             ║"
echo "╚══════════════════════════════════════════════════════════════════╝"
echo -e "${NC}"

PASS_COUNT=0
WARN_COUNT=0
FAIL_COUNT=0

check_pass() {
    echo -e "${GREEN}✅ PASS${NC}: $1"
    ((PASS_COUNT++))
}

check_warn() {
    echo -e "${YELLOW}⚠️  WARN${NC}: $1"
    ((WARN_COUNT++))
}

check_fail() {
    echo -e "${RED}❌ FAIL${NC}: $1"
    ((FAIL_COUNT++))
}

echo -e "${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${BOLD}1. CPU CHECK${NC}"
echo -e "${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

CPU_MODEL=$(lscpu | grep "Model name" | cut -d: -f2 | xargs)
CPU_CORES=$(nproc)
echo "   Model: ${CPU_MODEL}"
echo "   Cores: ${CPU_CORES}"

if [ "$CPU_CORES" -ge 8 ]; then
    check_pass "CPU has ${CPU_CORES} cores (gaming laptop spec)"
else
    check_warn "CPU has ${CPU_CORES} cores (expected 8+ for gaming)"
fi

# Check CPU temperature
if command -v sensors &> /dev/null; then
    CPU_TEMP=$(sensors 2>/dev/null | grep -i "tctl\|package id 0\|core 0" | head -1 | grep -oP '\+\K[0-9.]+' | head -1 || echo "0")
    if [ -n "$CPU_TEMP" ] && [ "$CPU_TEMP" != "0" ]; then
        echo "   Temperature: ${CPU_TEMP}°C"
        if (( $(echo "$CPU_TEMP < 60" | bc -l) )); then
            check_pass "CPU temperature normal (${CPU_TEMP}°C at idle)"
        elif (( $(echo "$CPU_TEMP < 80" | bc -l) )); then
            check_warn "CPU temperature slightly elevated (${CPU_TEMP}°C)"
        else
            check_fail "CPU temperature high (${CPU_TEMP}°C) - check cooling"
        fi
    fi
fi

echo ""
echo -e "${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${BOLD}2. GPU CHECK${NC}"
echo -e "${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

if command -v nvidia-smi &> /dev/null; then
    GPU_NAME=$(nvidia-smi --query-gpu=name --format=csv,noheader 2>/dev/null || echo "Unknown")
    GPU_VRAM=$(nvidia-smi --query-gpu=memory.total --format=csv,noheader 2>/dev/null || echo "Unknown")
    GPU_TEMP=$(nvidia-smi --query-gpu=temperature.gpu --format=csv,noheader,nounits 2>/dev/null || echo "0")
    GPU_DRIVER=$(nvidia-smi --query-gpu=driver_version --format=csv,noheader 2>/dev/null || echo "Unknown")

    echo "   Model: ${GPU_NAME}"
    echo "   VRAM: ${GPU_VRAM}"
    echo "   Driver: ${GPU_DRIVER}"
    echo "   Temperature: ${GPU_TEMP}°C"

    if [[ "${GPU_NAME}" == *"4070"* ]]; then
        check_pass "RTX 4070 GPU confirmed"
    elif [[ "${GPU_NAME}" == *"4060"* ]] || [[ "${GPU_NAME}" == *"4080"* ]] || [[ "${GPU_NAME}" == *"4090"* ]]; then
        check_warn "GPU is ${GPU_NAME} (not RTX 4070)"
    else
        check_fail "Expected RTX 4070, found: ${GPU_NAME}"
    fi

    if [ "$GPU_TEMP" -lt 50 ]; then
        check_pass "GPU temperature normal (${GPU_TEMP}°C at idle)"
    elif [ "$GPU_TEMP" -lt 70 ]; then
        check_warn "GPU temperature slightly elevated (${GPU_TEMP}°C)"
    else
        check_fail "GPU temperature high (${GPU_TEMP}°C)"
    fi
else
    check_fail "NVIDIA driver not installed - cannot verify GPU"
    echo "   Run: sudo apt install nvidia-driver-XXX"
fi

echo ""
echo -e "${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${BOLD}3. MEMORY CHECK${NC}"
echo -e "${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

TOTAL_RAM_KB=$(grep MemTotal /proc/meminfo | awk '{print $2}')
TOTAL_RAM_GB=$((TOTAL_RAM_KB / 1024 / 1024))
AVAIL_RAM_KB=$(grep MemAvailable /proc/meminfo | awk '{print $2}')
AVAIL_RAM_GB=$((AVAIL_RAM_KB / 1024 / 1024))

echo "   Total RAM: ${TOTAL_RAM_GB}GB"
echo "   Available: ${AVAIL_RAM_GB}GB"

if [ "$TOTAL_RAM_GB" -ge 32 ]; then
    check_pass "RAM is excellent (${TOTAL_RAM_GB}GB)"
elif [ "$TOTAL_RAM_GB" -ge 16 ]; then
    check_pass "RAM is good (${TOTAL_RAM_GB}GB)"
elif [ "$TOTAL_RAM_GB" -ge 8 ]; then
    check_warn "RAM is minimal for gaming (${TOTAL_RAM_GB}GB)"
else
    check_fail "RAM insufficient (${TOTAL_RAM_GB}GB)"
fi

echo ""
echo -e "${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${BOLD}4. STORAGE CHECK${NC}"
echo -e "${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

# Check for NVMe
NVME_COUNT=$(ls /sys/class/nvme/ 2>/dev/null | wc -l)
if [ "$NVME_COUNT" -gt 0 ]; then
    for nvme in /sys/class/nvme/nvme*; do
        if [ -f "${nvme}/model" ]; then
            MODEL=$(cat "${nvme}/model" | xargs)
            echo "   NVMe: ${MODEL}"
        fi
    done
    check_pass "NVMe SSD detected (${NVME_COUNT} drive(s))"
else
    check_warn "No NVMe drive detected"
fi

# Check disk space
ROOT_TOTAL=$(df -BG / | awk 'NR==2 {print $2}' | tr -d 'G')
ROOT_AVAIL=$(df -BG / | awk 'NR==2 {print $4}' | tr -d 'G')
echo "   Root partition: ${ROOT_AVAIL}GB free of ${ROOT_TOTAL}GB"

if [ "$ROOT_TOTAL" -ge 500 ]; then
    check_pass "Storage capacity good (${ROOT_TOTAL}GB)"
elif [ "$ROOT_TOTAL" -ge 256 ]; then
    check_warn "Storage capacity moderate (${ROOT_TOTAL}GB)"
else
    check_fail "Storage capacity low (${ROOT_TOTAL}GB)"
fi

echo ""
echo -e "${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${BOLD}5. BATTERY CHECK (CRITICAL FOR PURCHASE)${NC}"
echo -e "${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

BAT_PATH=""
if [ -d /sys/class/power_supply/BAT0 ]; then
    BAT_PATH="/sys/class/power_supply/BAT0"
elif [ -d /sys/class/power_supply/BAT1 ]; then
    BAT_PATH="/sys/class/power_supply/BAT1"
fi

if [ -n "$BAT_PATH" ]; then
    # Current charge
    if [ -f "${BAT_PATH}/capacity" ]; then
        CAPACITY=$(cat ${BAT_PATH}/capacity)
        echo "   Current Charge: ${CAPACITY}%"
    fi

    # Status
    if [ -f "${BAT_PATH}/status" ]; then
        STATUS=$(cat ${BAT_PATH}/status)
        echo "   Status: ${STATUS}"
    fi

    # Battery health calculation
    HEALTH=""
    if [ -f "${BAT_PATH}/energy_full_design" ] && [ -f "${BAT_PATH}/energy_full" ]; then
        DESIGN=$(cat ${BAT_PATH}/energy_full_design)
        FULL=$(cat ${BAT_PATH}/energy_full)
        HEALTH=$(echo "scale=1; ($FULL * 100) / $DESIGN" | bc)
        DESIGN_WH=$(echo "scale=1; $DESIGN / 1000000" | bc)
        FULL_WH=$(echo "scale=1; $FULL / 1000000" | bc)

        echo "   Design Capacity: ${DESIGN_WH}Wh"
        echo "   Current Capacity: ${FULL_WH}Wh"
        echo "   Battery Health: ${HEALTH}%"
    elif [ -f "${BAT_PATH}/charge_full_design" ] && [ -f "${BAT_PATH}/charge_full" ]; then
        DESIGN=$(cat ${BAT_PATH}/charge_full_design)
        FULL=$(cat ${BAT_PATH}/charge_full)
        HEALTH=$(echo "scale=1; ($FULL * 100) / $DESIGN" | bc)

        echo "   Battery Health: ${HEALTH}%"
    fi

    # Cycle count
    if [ -f "${BAT_PATH}/cycle_count" ]; then
        CYCLES=$(cat ${BAT_PATH}/cycle_count)
        echo "   Charge Cycles: ${CYCLES}"

        if [ "$CYCLES" -lt 20 ]; then
            check_pass "Battery nearly new (${CYCLES} cycles)"
        elif [ "$CYCLES" -lt 100 ]; then
            check_pass "Battery lightly used (${CYCLES} cycles)"
        elif [ "$CYCLES" -lt 300 ]; then
            check_warn "Battery moderately used (${CYCLES} cycles)"
        else
            check_fail "Battery heavily used (${CYCLES} cycles)"
        fi
    fi

    # Health evaluation
    if [ -n "$HEALTH" ]; then
        if (( $(echo "$HEALTH > 95" | bc -l) )); then
            check_pass "Battery health excellent (${HEALTH}%)"
        elif (( $(echo "$HEALTH > 85" | bc -l) )); then
            check_pass "Battery health good (${HEALTH}%)"
        elif (( $(echo "$HEALTH > 70" | bc -l) )); then
            check_warn "Battery health fair (${HEALTH}%) - some degradation"
        else
            check_fail "Battery health poor (${HEALTH}%) - NEGOTIATE PRICE"
        fi
    fi
else
    check_fail "No battery detected"
fi

echo ""
echo -e "${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${BOLD}6. DISPLAY CHECK${NC}"
echo -e "${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

if command -v xrandr &> /dev/null && [ -n "$DISPLAY" ]; then
    RESOLUTION=$(xrandr 2>/dev/null | grep '*' | head -1 | awk '{print $1}')
    REFRESH=$(xrandr 2>/dev/null | grep '*' | head -1 | grep -oP '\d+\.\d+(?=\*)' | head -1)

    if [ -n "$RESOLUTION" ]; then
        echo "   Resolution: ${RESOLUTION}"
        echo "   Refresh Rate: ${REFRESH}Hz"

        # Check for high refresh rate (TUF typically has 144Hz+)
        if (( $(echo "$REFRESH >= 144" | bc -l 2>/dev/null) )); then
            check_pass "High refresh rate display (${REFRESH}Hz)"
        elif (( $(echo "$REFRESH >= 120" | bc -l 2>/dev/null) )); then
            check_pass "Gaming refresh rate display (${REFRESH}Hz)"
        else
            check_warn "Standard refresh rate (${REFRESH}Hz) - TUF usually has 144Hz+"
        fi
    else
        check_warn "Could not determine display specs"
    fi
else
    echo "   (Run in graphical session to check display)"
fi

echo ""
echo -e "${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${BOLD}7. NETWORK CHECK${NC}"
echo -e "${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

# Check WiFi
WIFI_ADAPTER=$(ls /sys/class/net/ | grep -E "wl|wifi" | head -1)
if [ -n "$WIFI_ADAPTER" ]; then
    echo "   WiFi Adapter: ${WIFI_ADAPTER}"

    if command -v iwconfig &> /dev/null; then
        WIFI_SPEED=$(iwconfig "$WIFI_ADAPTER" 2>/dev/null | grep "Bit Rate" | awk -F'=' '{print $2}' | awk '{print $1,$2}')
        if [ -n "$WIFI_SPEED" ]; then
            echo "   WiFi Speed: ${WIFI_SPEED}"
        fi
    fi

    check_pass "WiFi adapter detected"
else
    check_fail "No WiFi adapter detected"
fi

# Check Ethernet
ETH_ADAPTER=$(ls /sys/class/net/ | grep -E "eth|enp" | head -1)
if [ -n "$ETH_ADAPTER" ]; then
    ETH_SPEED=$(cat /sys/class/net/$ETH_ADAPTER/speed 2>/dev/null || echo "N/A")
    echo "   Ethernet: ${ETH_ADAPTER} (${ETH_SPEED} Mbps)"
    check_pass "Ethernet adapter detected"
fi

# Check Bluetooth
if [ -d /sys/class/bluetooth ]; then
    BT_ADAPTER=$(ls /sys/class/bluetooth/ 2>/dev/null | head -1)
    if [ -n "$BT_ADAPTER" ]; then
        echo "   Bluetooth: ${BT_ADAPTER}"
        check_pass "Bluetooth adapter detected"
    fi
fi

echo ""
echo -e "${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${BOLD}8. ASUS TUF SPECIFIC${NC}"
echo -e "${BOLD}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

if [ -d /sys/devices/platform/asus-nb-wmi ]; then
    check_pass "ASUS WMI interface detected"

    if [ -f /sys/devices/platform/asus-nb-wmi/throttle_thermal_policy ]; then
        policy=$(cat /sys/devices/platform/asus-nb-wmi/throttle_thermal_policy)
        case $policy in
            0) mode="Performance" ;;
            1) mode="Balanced" ;;
            2) mode="Silent" ;;
            *) mode="Custom ($policy)" ;;
        esac
        echo "   Thermal Mode: ${mode}"
    fi
else
    check_warn "ASUS WMI not detected (may need kernel module)"
fi

# DMI check for ASUS TUF
if [ -f /sys/class/dmi/id/product_name ]; then
    PRODUCT=$(cat /sys/class/dmi/id/product_name)
    echo "   Product: ${PRODUCT}"

    if [[ "$PRODUCT" == *"TUF"* ]]; then
        check_pass "Confirmed ASUS TUF series"
    else
        check_warn "Not detected as TUF series: ${PRODUCT}"
    fi
fi

echo ""
echo -e "${BOLD}══════════════════════════════════════════════════════════════════${NC}"
echo -e "${BOLD}                    HEALTH CHECK SUMMARY                          ${NC}"
echo -e "${BOLD}══════════════════════════════════════════════════════════════════${NC}"
echo ""
echo -e "   ${GREEN}✅ PASSED: ${PASS_COUNT}${NC}"
echo -e "   ${YELLOW}⚠️  WARNINGS: ${WARN_COUNT}${NC}"
echo -e "   ${RED}❌ FAILED: ${FAIL_COUNT}${NC}"
echo ""

TOTAL=$((PASS_COUNT + WARN_COUNT + FAIL_COUNT))
if [ $TOTAL -gt 0 ]; then
    SCORE=$((PASS_COUNT * 100 / TOTAL))
    echo -e "   ${BOLD}Overall Score: ${SCORE}%${NC}"
    echo ""

    if [ $FAIL_COUNT -eq 0 ] && [ $WARN_COUNT -le 2 ]; then
        echo -e "   ${GREEN}${BOLD}RECOMMENDATION: GOOD TO BUY ✅${NC}"
    elif [ $FAIL_COUNT -le 1 ] && [ $WARN_COUNT -le 3 ]; then
        echo -e "   ${YELLOW}${BOLD}RECOMMENDATION: NEGOTIATE PRICE ⚠️${NC}"
        echo -e "   ${YELLOW}Address warnings before purchasing${NC}"
    else
        echo -e "   ${RED}${BOLD}RECOMMENDATION: CONSIDER ALTERNATIVES ❌${NC}"
        echo -e "   ${RED}Multiple issues detected${NC}"
    fi
fi

echo ""
echo -e "${BOLD}══════════════════════════════════════════════════════════════════${NC}"
echo ""
echo "Run full battery test:  ./battery-test.sh"
echo "Run system info:        ./system-info.sh"
echo ""
