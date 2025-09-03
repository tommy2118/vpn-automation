#!/bin/bash

# VPN Auto-Disconnect Installation Script
# Sets up cron job to automatically disconnect VPN at specified times

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VPN_SCRIPT="${SCRIPT_DIR}/vpn_disconnect.sh"
LOG_FILE="${SCRIPT_DIR}/logs/install.log"

# Source timezone utilities
if [[ -f "${SCRIPT_DIR}/timezone_utils.sh" ]]; then
    source "${SCRIPT_DIR}/timezone_utils.sh"
fi

log() {
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S %Z')
    echo "[$timestamp] $1" | tee -a "$LOG_FILE"
}

show_usage() {
    cat << EOF
Usage: $0 [OPTIONS]

Install VPN auto-disconnect automation

Options:
    -t, --time TIME       Set disconnect time (24-hour format, e.g., "18:00")
    --timezone TZ         Specify timezone (e.g., "America/New_York", default: system)
    -d, --daily           Run daily at specified time (default)
    -i, --interval MIN    Run every N minutes (e.g., 30 for every 30 minutes)
    -h, --help            Show this help message

Examples:
    $0 --time 18:00                              # Disconnect daily at 6 PM (system timezone)
    $0 --time 17:30 --timezone America/New_York # Disconnect daily at 5:30 PM Eastern
    $0 --interval 30                             # Check and disconnect every 30 minutes
    $0 --time 18:00 --interval 60                # Disconnect at 6 PM, then check hourly
    $0 --time 18:00 --timezone UTC               # Disconnect at 6 PM UTC

Default: Disconnects daily at 6:00 PM (18:00) in system timezone
EOF
}

validate_time() {
    local time="$1"
    if ! [[ "$time" =~ ^([0-1]?[0-9]|2[0-3]):[0-5][0-9]$ ]]; then
        echo "ERROR: Invalid time format. Use HH:MM (24-hour format)"
        exit 1
    fi
}

validate_interval() {
    local interval="$1"
    if ! [[ "$interval" =~ ^[0-9]+$ ]] || [[ "$interval" -lt 1 || "$interval" -gt 1440 ]]; then
        echo "ERROR: Invalid interval. Must be between 1 and 1440 minutes"
        exit 1
    fi
}

setup_cron() {
    local schedule="$1"
    local comment="VPN Auto-Disconnect"
    
    log "Setting up cron job with schedule: $schedule"
    
    # Remove existing cron entries for this script
    (crontab -l 2>/dev/null | grep -v "$VPN_SCRIPT" || true) | crontab -
    
    # Add new cron entry
    (
        crontab -l 2>/dev/null || true
        echo "# $comment"
        echo "$schedule $VPN_SCRIPT >> $LOG_FILE 2>&1"
    ) | crontab -
    
    log "Cron job installed successfully"
}

check_dependencies() {
    log "Checking dependencies..."
    
    if [[ ! -f "$VPN_SCRIPT" ]]; then
        log "ERROR: VPN disconnect script not found at $VPN_SCRIPT"
        exit 1
    fi
    
    if [[ ! -x "$VPN_SCRIPT" ]]; then
        log "Making VPN script executable..."
        chmod +x "$VPN_SCRIPT"
    fi
    
    if ! command -v crontab > /dev/null 2>&1; then
        log "ERROR: crontab not found. Please ensure cron is installed"
        exit 1
    fi
    
    log "Dependencies check passed"
}

main() {
    local disconnect_time="18:00"
    local timezone=""
    local interval=""
    local daily=true
    
    # Parse command line arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            -t|--time)
                disconnect_time="$2"
                validate_time "$disconnect_time"
                shift 2
                ;;
            --timezone)
                timezone="$2"
                shift 2
                ;;
            -d|--daily)
                daily=true
                shift
                ;;
            -i|--interval)
                interval="$2"
                validate_interval "$interval"
                daily=false
                shift 2
                ;;
            -h|--help)
                show_usage
                exit 0
                ;;
            *)
                echo "ERROR: Unknown option $1"
                show_usage
                exit 1
                ;;
        esac
    done
    
    log "Starting VPN auto-disconnect installation..."
    
    check_dependencies
    
    # Auto-detect timezone if not specified
    if [[ -z "$timezone" ]]; then
        if command -v detect_system_timezone >/dev/null 2>&1; then
            timezone=$(detect_system_timezone)
            log "Auto-detected timezone: $timezone"
        else
            timezone="UTC"
            log "Using default timezone: $timezone"
        fi
    else
        log "Using specified timezone: $timezone"
    fi
    
    # Create logs directory if it doesn't exist
    mkdir -p "${SCRIPT_DIR}/logs"
    
    # Convert time to UTC for cron if timezone is specified and not UTC
    local cron_time="$disconnect_time"
    if [[ "$timezone" != "UTC" ]] && [[ -n "$timezone" ]] && command -v convert_time_with_timezone >/dev/null 2>&1; then
        local converted_time
        converted_time=$(convert_time_with_timezone "$disconnect_time" "$timezone" "UTC" 2>/dev/null)
        if [[ $? -eq 0 ]] && [[ -n "$converted_time" ]]; then
            cron_time="$converted_time"
            log "Converted $disconnect_time ($timezone) to $cron_time (UTC) for cron"
        else
            log "Warning: Could not convert timezone, using local time"
        fi
    fi
    
    # Build cron schedule
    local cron_schedule
    if [[ "$daily" == true ]]; then
        local hour minute
        hour=$(echo "$cron_time" | cut -d: -f1)
        minute=$(echo "$cron_time" | cut -d: -f2)
        cron_schedule="$minute $hour * * *"
        log "Setting up daily disconnect at $disconnect_time ($timezone) / $cron_time (cron)"
    fi
    
    if [[ -n "$interval" ]]; then
        if [[ "$daily" == true ]]; then
            # Both daily and interval - set up two cron jobs
            setup_cron "$cron_schedule"
            cron_schedule="*/$interval * * * *"
            log "Adding interval check every $interval minutes"
        else
            cron_schedule="*/$interval * * * *"
            log "Setting up interval check every $interval minutes"
        fi
    fi
    
    setup_cron "$cron_schedule"
    
    log "Installation complete!"
    echo ""
    echo "VPN Auto-Disconnect has been installed successfully!"
    echo ""
    echo "Current cron configuration:"
    crontab -l | grep -A1 -B1 "$VPN_SCRIPT" || echo "No cron entries found"
    echo ""
    echo "Logs will be written to: $LOG_FILE"
    echo ""
    echo "To uninstall, run: $SCRIPT_DIR/uninstall.sh"
    echo "To test manually, run: $VPN_SCRIPT"
}

main "$@"