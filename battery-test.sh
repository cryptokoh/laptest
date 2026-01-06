#!/bin/bash
#===============================================================================
# ASUS TUF F15 (RTX 4070) Battery Test Suite
# Comprehensive battery drain testing with CPU, GPU, and system stress tests
#===============================================================================

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_DIR="${SCRIPT_DIR}/logs"
REPORT_DIR="${SCRIPT_DIR}/reports"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)
LOG_FILE="${LOG_DIR}/battery_test_${TIMESTAMP}.log"
CSV_FILE="${LOG_DIR}/battery_data_${TIMESTAMP}.csv"
REPORT_FILE="${REPORT_DIR}/report_${TIMESTAMP}.md"

# Test parameters (can be overridden via command line)
TEST_DURATION=${TEST_DURATION:-3600}  # Default 1 hour (in seconds)
SAMPLE_INTERVAL=${SAMPLE_INTERVAL:-30}  # Sample every 30 seconds
MIN_BATTERY=${MIN_BATTERY:-10}  # Stop test at 10% battery

# Stress test parameters
CPU_WORKERS=${CPU_WORKERS:-8}  # Number of CPU stress workers
GPU_ENABLED=${GPU_ENABLED:-true}
DISK_ENABLED=${DISK_ENABLED:-true}
NETWORK_ENABLED=${NETWORK_ENABLED:-false}

#===============================================================================
# Utility Functions
#===============================================================================

log() {
    local level=$1
    shift
    local msg="$*"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    echo -e "${timestamp} [${level}] ${msg}" | tee -a "${LOG_FILE}"
}

print_header() {
    echo -e "${CYAN}"
    echo "╔══════════════════════════════════════════════════════════════════╗"
    echo "║      ASUS TUF F15 (RTX 4070) Battery Test Suite                  ║"
    echo "║      Comprehensive Battery Drain Analysis                         ║"
    echo "╚══════════════════════════════════════════════════════════════════╝"
    echo -e "${NC}"
}

check_dependencies() {
    local deps=("stress-ng" "sensors" "nvidia-smi" "bc" "awk")
    local missing=()

    for dep in "${deps[@]}"; do
        if ! command -v "$dep" &> /dev/null; then
            missing+=("$dep")
        fi
    done

    if [ ${#missing[@]} -gt 0 ]; then
        echo -e "${YELLOW}Missing dependencies: ${missing[*]}${NC}"
        echo "Install with: sudo apt install stress-ng lm-sensors bc"
        echo "For NVIDIA: Install nvidia-driver and nvidia-utils"
        return 1
    fi
    return 0
}

check_battery_present() {
    if [ ! -d /sys/class/power_supply/BAT0 ] && [ ! -d /sys/class/power_supply/BAT1 ]; then
        echo -e "${RED}No battery detected! Make sure you're on a laptop.${NC}"
        return 1
    fi
    return 0
}

check_ac_status() {
    local ac_online=0
    for ac in /sys/class/power_supply/AC* /sys/class/power_supply/ADP*; do
        if [ -f "${ac}/online" ]; then
            ac_online=$(cat "${ac}/online" 2>/dev/null || echo 0)
            break
        fi
    done
    echo "$ac_online"
}

#===============================================================================
# Battery Monitoring Functions
#===============================================================================

get_battery_path() {
    if [ -d /sys/class/power_supply/BAT0 ]; then
        echo "/sys/class/power_supply/BAT0"
    elif [ -d /sys/class/power_supply/BAT1 ]; then
        echo "/sys/class/power_supply/BAT1"
    else
        echo ""
    fi
}

get_battery_percentage() {
    local bat_path=$(get_battery_path)
    if [ -f "${bat_path}/capacity" ]; then
        cat "${bat_path}/capacity"
    else
        echo "0"
    fi
}

get_battery_status() {
    local bat_path=$(get_battery_path)
    if [ -f "${bat_path}/status" ]; then
        cat "${bat_path}/status"
    else
        echo "Unknown"
    fi
}

get_battery_power() {
    local bat_path=$(get_battery_path)
    local power=0

    # Try power_now (in microwatts)
    if [ -f "${bat_path}/power_now" ]; then
        power=$(cat "${bat_path}/power_now")
        echo "scale=2; $power / 1000000" | bc
    # Calculate from current and voltage
    elif [ -f "${bat_path}/current_now" ] && [ -f "${bat_path}/voltage_now" ]; then
        local current=$(cat "${bat_path}/current_now")
        local voltage=$(cat "${bat_path}/voltage_now")
        echo "scale=2; ($current * $voltage) / 1000000000000" | bc
    else
        echo "0"
    fi
}

get_battery_energy() {
    local bat_path=$(get_battery_path)

    if [ -f "${bat_path}/energy_now" ]; then
        local energy=$(cat "${bat_path}/energy_now")
        echo "scale=2; $energy / 1000000" | bc
    elif [ -f "${bat_path}/charge_now" ] && [ -f "${bat_path}/voltage_now" ]; then
        local charge=$(cat "${bat_path}/charge_now")
        local voltage=$(cat "${bat_path}/voltage_now")
        echo "scale=2; ($charge * $voltage) / 1000000000000" | bc
    else
        echo "0"
    fi
}

get_battery_full_energy() {
    local bat_path=$(get_battery_path)

    if [ -f "${bat_path}/energy_full" ]; then
        local energy=$(cat "${bat_path}/energy_full")
        echo "scale=2; $energy / 1000000" | bc
    elif [ -f "${bat_path}/charge_full" ] && [ -f "${bat_path}/voltage_now" ]; then
        local charge=$(cat "${bat_path}/charge_full")
        local voltage=$(cat "${bat_path}/voltage_now")
        echo "scale=2; ($charge * $voltage) / 1000000000000" | bc
    else
        echo "0"
    fi
}

#===============================================================================
# System Monitoring Functions
#===============================================================================

get_cpu_temp() {
    if command -v sensors &> /dev/null; then
        sensors 2>/dev/null | grep -i "tctl\|package id 0\|core 0" | head -1 | awk '{print $2}' | tr -d '+°C' || echo "0"
    else
        # Fallback to thermal zone
        if [ -f /sys/class/thermal/thermal_zone0/temp ]; then
            local temp=$(cat /sys/class/thermal/thermal_zone0/temp)
            echo "scale=1; $temp / 1000" | bc
        else
            echo "0"
        fi
    fi
}

get_gpu_temp() {
    if command -v nvidia-smi &> /dev/null; then
        nvidia-smi --query-gpu=temperature.gpu --format=csv,noheader,nounits 2>/dev/null || echo "0"
    else
        echo "0"
    fi
}

get_gpu_power() {
    if command -v nvidia-smi &> /dev/null; then
        nvidia-smi --query-gpu=power.draw --format=csv,noheader,nounits 2>/dev/null || echo "0"
    else
        echo "0"
    fi
}

get_gpu_utilization() {
    if command -v nvidia-smi &> /dev/null; then
        nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits 2>/dev/null || echo "0"
    else
        echo "0"
    fi
}

get_cpu_usage() {
    # Get CPU usage percentage
    grep 'cpu ' /proc/stat | awk '{usage=($2+$4)*100/($2+$4+$5)} END {printf "%.1f", usage}'
}

get_memory_usage() {
    free | awk '/Mem:/ {printf "%.1f", $3/$2 * 100}'
}

get_fan_speed() {
    if command -v sensors &> /dev/null; then
        sensors 2>/dev/null | grep -i "fan" | head -1 | awk '{print $2}' || echo "0"
    else
        echo "0"
    fi
}

#===============================================================================
# Stress Test Functions
#===============================================================================

start_cpu_stress() {
    log "INFO" "Starting CPU stress test with ${CPU_WORKERS} workers..."
    stress-ng --cpu ${CPU_WORKERS} --cpu-method all --timeout ${TEST_DURATION}s &
    CPU_STRESS_PID=$!
    echo $CPU_STRESS_PID
}

start_gpu_stress() {
    if [ "$GPU_ENABLED" != "true" ]; then
        log "INFO" "GPU stress test disabled"
        return 0
    fi

    log "INFO" "Starting GPU stress test..."

    # Check if glmark2 is available
    if command -v glmark2 &> /dev/null; then
        glmark2 --run-forever &
        GPU_STRESS_PID=$!
        echo $GPU_STRESS_PID
    # Fallback to nvidia-smi based stress (requires cuda-samples)
    elif command -v nvidia-smi &> /dev/null; then
        # Create a simple GPU stress script
        cat > /tmp/gpu_stress.py << 'EOF'
#!/usr/bin/env python3
import subprocess
import time

while True:
    try:
        # Keep GPU busy with repeated queries
        subprocess.run(['nvidia-smi', '-q'], capture_output=True)
        time.sleep(0.1)
    except KeyboardInterrupt:
        break
EOF
        python3 /tmp/gpu_stress.py &
        GPU_STRESS_PID=$!
        echo $GPU_STRESS_PID
    else
        log "WARN" "No GPU stress tool available. Install glmark2: sudo apt install glmark2"
        echo "0"
    fi
}

start_disk_stress() {
    if [ "$DISK_ENABLED" != "true" ]; then
        log "INFO" "Disk stress test disabled"
        return 0
    fi

    log "INFO" "Starting Disk I/O stress test..."
    stress-ng --hdd 2 --hdd-bytes 1G --timeout ${TEST_DURATION}s &
    DISK_STRESS_PID=$!
    echo $DISK_STRESS_PID
}

start_memory_stress() {
    log "INFO" "Starting Memory stress test..."
    stress-ng --vm 2 --vm-bytes 2G --timeout ${TEST_DURATION}s &
    MEM_STRESS_PID=$!
    echo $MEM_STRESS_PID
}

cleanup_stress_tests() {
    log "INFO" "Cleaning up stress test processes..."

    # Kill all stress-ng processes
    pkill -f "stress-ng" 2>/dev/null || true

    # Kill GPU stress
    pkill -f "glmark2" 2>/dev/null || true
    pkill -f "gpu_stress.py" 2>/dev/null || true

    # Clean up temp files
    rm -f /tmp/gpu_stress.py

    log "INFO" "Cleanup complete"
}

#===============================================================================
# Data Collection & Reporting
#===============================================================================

init_csv() {
    echo "timestamp,elapsed_sec,battery_pct,battery_status,power_draw_w,energy_wh,cpu_temp_c,gpu_temp_c,gpu_power_w,gpu_util_pct,cpu_usage_pct,mem_usage_pct,fan_rpm" > "${CSV_FILE}"
}

collect_sample() {
    local elapsed=$1
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')

    local battery_pct=$(get_battery_percentage)
    local battery_status=$(get_battery_status)
    local power_draw=$(get_battery_power)
    local energy=$(get_battery_energy)
    local cpu_temp=$(get_cpu_temp)
    local gpu_temp=$(get_gpu_temp)
    local gpu_power=$(get_gpu_power)
    local gpu_util=$(get_gpu_utilization)
    local cpu_usage=$(get_cpu_usage)
    local mem_usage=$(get_memory_usage)
    local fan_speed=$(get_fan_speed)

    # Log to CSV
    echo "${timestamp},${elapsed},${battery_pct},${battery_status},${power_draw},${energy},${cpu_temp},${gpu_temp},${gpu_power},${gpu_util},${cpu_usage},${mem_usage},${fan_speed}" >> "${CSV_FILE}"

    # Display current stats
    echo -e "${GREEN}[${elapsed}s]${NC} Battery: ${YELLOW}${battery_pct}%${NC} | Power: ${RED}${power_draw}W${NC} | CPU: ${CYAN}${cpu_temp}°C${NC} | GPU: ${CYAN}${gpu_temp}°C / ${gpu_power}W${NC}"

    echo "$battery_pct"
}

generate_report() {
    log "INFO" "Generating test report..."

    local start_battery=$1
    local end_battery=$2
    local total_time=$3

    local battery_drain=$((start_battery - end_battery))
    local drain_rate=$(echo "scale=2; $battery_drain / ($total_time / 3600)" | bc)
    local estimated_life=$(echo "scale=1; 100 / $drain_rate" | bc 2>/dev/null || echo "N/A")

    # Get system info
    local cpu_model=$(lscpu | grep "Model name" | cut -d: -f2 | xargs)
    local gpu_model=$(nvidia-smi --query-gpu=name --format=csv,noheader 2>/dev/null || echo "Unknown")
    local kernel=$(uname -r)
    local os=$(cat /etc/os-release | grep "PRETTY_NAME" | cut -d= -f2 | tr -d '"')

    # Calculate averages from CSV
    local avg_power=$(awk -F',' 'NR>1 {sum+=$5; count++} END {printf "%.2f", sum/count}' "${CSV_FILE}")
    local avg_cpu_temp=$(awk -F',' 'NR>1 {sum+=$7; count++} END {printf "%.1f", sum/count}' "${CSV_FILE}")
    local avg_gpu_temp=$(awk -F',' 'NR>1 {sum+=$8; count++} END {printf "%.1f", sum/count}' "${CSV_FILE}")
    local max_gpu_power=$(awk -F',' 'NR>1 {if($9>max) max=$9} END {printf "%.1f", max}' "${CSV_FILE}")

    cat > "${REPORT_FILE}" << EOF
# Battery Test Report - ASUS TUF F15 (RTX 4070)

**Test Date:** $(date '+%Y-%m-%d %H:%M:%S')
**Test Duration:** $(printf '%02d:%02d:%02d' $((total_time/3600)) $((total_time%3600/60)) $((total_time%60)))

## System Information

| Component | Details |
|-----------|---------|
| CPU | ${cpu_model} |
| GPU | ${gpu_model} |
| Kernel | ${kernel} |
| OS | ${os} |

## Battery Results

| Metric | Value |
|--------|-------|
| Starting Battery | ${start_battery}% |
| Ending Battery | ${end_battery}% |
| Battery Drained | ${battery_drain}% |
| Drain Rate | ${drain_rate}%/hour |
| Estimated Battery Life | ${estimated_life} hours |
| Average Power Draw | ${avg_power}W |

## Thermal Performance

| Component | Average | Notes |
|-----------|---------|-------|
| CPU Temperature | ${avg_cpu_temp}°C | During stress test |
| GPU Temperature | ${avg_gpu_temp}°C | During stress test |
| Max GPU Power | ${max_gpu_power}W | Peak power draw |

## Test Configuration

- **CPU Workers:** ${CPU_WORKERS}
- **GPU Stress:** ${GPU_ENABLED}
- **Disk Stress:** ${DISK_ENABLED}
- **Sample Interval:** ${SAMPLE_INTERVAL}s

## Data Files

- **Log File:** ${LOG_FILE}
- **CSV Data:** ${CSV_FILE}

## Analysis

### Power Efficiency
$(if (( $(echo "$avg_power < 30" | bc -l) )); then
    echo "- Excellent power efficiency under load"
elif (( $(echo "$avg_power < 50" | bc -l) )); then
    echo "- Good power efficiency for a gaming laptop"
else
    echo "- High power consumption typical of gaming workloads"
fi)

### Thermal Management
$(if (( $(echo "$avg_cpu_temp < 80" | bc -l) )); then
    echo "- CPU temperatures within optimal range"
else
    echo "- CPU temperatures elevated - check thermal paste/cooling"
fi)

$(if (( $(echo "$avg_gpu_temp < 85" | bc -l) )); then
    echo "- GPU temperatures within optimal range for RTX 4070"
else
    echo "- GPU temperatures elevated - ensure adequate ventilation"
fi)

### Battery Life Assessment
$(if (( $(echo "$estimated_life > 4" | bc -l 2>/dev/null) )); then
    echo "- Battery life exceeds expectations for gaming workload"
elif (( $(echo "$estimated_life > 2" | bc -l 2>/dev/null) )); then
    echo "- Battery life typical for gaming laptop under stress"
else
    echo "- Battery life limited under heavy load (expected for gaming)"
fi)

---
*Generated by ASUS TUF F15 Battery Test Suite*
EOF

    log "INFO" "Report saved to: ${REPORT_FILE}"
    echo -e "${GREEN}Report generated: ${REPORT_FILE}${NC}"
}

#===============================================================================
# Main Test Execution
#===============================================================================

run_battery_test() {
    print_header

    # Pre-flight checks
    echo -e "${BLUE}Running pre-flight checks...${NC}"

    if ! check_battery_present; then
        exit 1
    fi

    check_dependencies || echo -e "${YELLOW}Some features may be limited${NC}"

    # Check AC status
    local ac_status=$(check_ac_status)
    if [ "$ac_status" == "1" ]; then
        echo -e "${YELLOW}WARNING: AC adapter is connected!${NC}"
        echo -e "${YELLOW}For accurate battery testing, please unplug the charger.${NC}"
        read -p "Continue anyway? (y/n): " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            exit 1
        fi
    fi

    # Create directories
    mkdir -p "${LOG_DIR}" "${REPORT_DIR}"

    # Initialize logging
    init_csv
    log "INFO" "Battery test started"
    log "INFO" "Test duration: ${TEST_DURATION}s, Sample interval: ${SAMPLE_INTERVAL}s"

    # Record starting battery
    local start_battery=$(get_battery_percentage)
    local start_energy=$(get_battery_energy)
    local full_energy=$(get_battery_full_energy)

    echo -e "${GREEN}Starting Battery: ${start_battery}%${NC}"
    echo -e "${GREEN}Battery Capacity: ${full_energy}Wh${NC}"
    echo -e "${GREEN}Current Energy: ${start_energy}Wh${NC}"
    echo ""

    # Start stress tests
    echo -e "${BLUE}Starting stress tests...${NC}"

    local pids=()

    CPU_PID=$(start_cpu_stress)
    [ "$CPU_PID" != "" ] && pids+=($CPU_PID)

    GPU_PID=$(start_gpu_stress)
    [ "$GPU_PID" != "0" ] && [ "$GPU_PID" != "" ] && pids+=($GPU_PID)

    DISK_PID=$(start_disk_stress)
    [ "$DISK_PID" != "" ] && pids+=($DISK_PID)

    MEM_PID=$(start_memory_stress)
    [ "$MEM_PID" != "" ] && pids+=($MEM_PID)

    echo -e "${GREEN}Stress tests running. Press Ctrl+C to stop early.${NC}"
    echo ""

    # Set up cleanup trap
    trap cleanup_stress_tests EXIT INT TERM

    # Main monitoring loop
    local elapsed=0
    local current_battery=$start_battery

    echo -e "${CYAN}Collecting data... (Ctrl+C to stop)${NC}"
    echo "─────────────────────────────────────────────────────────────────"

    while [ $elapsed -lt $TEST_DURATION ]; do
        current_battery=$(collect_sample $elapsed)

        # Check if battery is too low
        if [ "$current_battery" -le "$MIN_BATTERY" ]; then
            log "WARN" "Battery at ${current_battery}%, stopping test to protect battery"
            break
        fi

        # Check if charging started
        local status=$(get_battery_status)
        if [ "$status" == "Charging" ]; then
            log "WARN" "Charging detected, test may be inaccurate"
        fi

        sleep $SAMPLE_INTERVAL
        elapsed=$((elapsed + SAMPLE_INTERVAL))
    done

    echo "─────────────────────────────────────────────────────────────────"

    # Stop stress tests
    cleanup_stress_tests

    # Final readings
    local end_battery=$(get_battery_percentage)
    local end_energy=$(get_battery_energy)

    log "INFO" "Test completed"
    log "INFO" "Battery: ${start_battery}% -> ${end_battery}%"

    # Generate report
    generate_report $start_battery $end_battery $elapsed

    echo ""
    echo -e "${GREEN}════════════════════════════════════════════════════════════════${NC}"
    echo -e "${GREEN}  Test Complete!${NC}"
    echo -e "${GREEN}  Battery: ${start_battery}% -> ${end_battery}% (${YELLOW}-$((start_battery - end_battery))%${GREEN})${NC}"
    echo -e "${GREEN}  Duration: $(printf '%02d:%02d:%02d' $((elapsed/3600)) $((elapsed%3600/60)) $((elapsed%60)))${NC}"
    echo -e "${GREEN}  Report: ${REPORT_FILE}${NC}"
    echo -e "${GREEN}════════════════════════════════════════════════════════════════${NC}"
}

#===============================================================================
# Quick Tests (Shorter duration for validation)
#===============================================================================

run_quick_test() {
    TEST_DURATION=300  # 5 minutes
    SAMPLE_INTERVAL=10
    run_battery_test
}

run_medium_test() {
    TEST_DURATION=1800  # 30 minutes
    SAMPLE_INTERVAL=30
    run_battery_test
}

run_full_test() {
    TEST_DURATION=7200  # 2 hours
    SAMPLE_INTERVAL=60
    run_battery_test
}

#===============================================================================
# Help & Usage
#===============================================================================

show_help() {
    echo "ASUS TUF F15 Battery Test Suite"
    echo ""
    echo "Usage: $0 [command] [options]"
    echo ""
    echo "Commands:"
    echo "  run         Run full battery test (default: 1 hour)"
    echo "  quick       Run quick 5-minute test"
    echo "  medium      Run 30-minute test"
    echo "  full        Run 2-hour comprehensive test"
    echo "  monitor     Monitor battery without stress tests"
    echo "  help        Show this help message"
    echo ""
    echo "Environment Variables:"
    echo "  TEST_DURATION     Test duration in seconds (default: 3600)"
    echo "  SAMPLE_INTERVAL   Sampling interval in seconds (default: 30)"
    echo "  MIN_BATTERY       Minimum battery % before stopping (default: 10)"
    echo "  CPU_WORKERS       Number of CPU stress workers (default: 8)"
    echo "  GPU_ENABLED       Enable GPU stress test (default: true)"
    echo "  DISK_ENABLED      Enable disk stress test (default: true)"
    echo ""
    echo "Examples:"
    echo "  $0 quick                    # 5-minute quick test"
    echo "  $0 run                      # 1-hour standard test"
    echo "  TEST_DURATION=600 $0 run    # 10-minute custom test"
    echo "  GPU_ENABLED=false $0 run    # Test without GPU stress"
}

run_monitor_only() {
    print_header

    if ! check_battery_present; then
        exit 1
    fi

    mkdir -p "${LOG_DIR}"
    init_csv

    echo -e "${CYAN}Monitoring battery (no stress tests). Press Ctrl+C to stop.${NC}"
    echo "─────────────────────────────────────────────────────────────────"

    local elapsed=0
    while true; do
        collect_sample $elapsed
        sleep $SAMPLE_INTERVAL
        elapsed=$((elapsed + SAMPLE_INTERVAL))
    done
}

#===============================================================================
# Entry Point
#===============================================================================

case "${1:-run}" in
    run)
        run_battery_test
        ;;
    quick)
        run_quick_test
        ;;
    medium)
        run_medium_test
        ;;
    full)
        run_full_test
        ;;
    monitor)
        run_monitor_only
        ;;
    help|--help|-h)
        show_help
        ;;
    *)
        echo "Unknown command: $1"
        show_help
        exit 1
        ;;
esac
