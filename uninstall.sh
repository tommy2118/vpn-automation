#!/bin/bash

# VPN Auto-Disconnect Uninstallation Script
# Removes cron jobs and optionally cleans up logs

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VPN_SCRIPT="${SCRIPT_DIR}/vpn_disconnect.sh"
LOG_FILE="${SCRIPT_DIR}/logs/install.log"
TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S')

log() {
    echo "[$TIMESTAMP] $1" | tee -a "$LOG_FILE"
}

show_usage() {
    cat << EOF
Usage: $0 [OPTIONS]

Uninstall VPN auto-disconnect automation

Options:
    --clean-logs    Remove all log files
    -y, --yes       Skip confirmation prompts
    -h, --help      Show this help message

Examples:
    $0                  # Remove cron jobs only
    $0 --clean-logs     # Remove cron jobs and all logs
    $0 -y --clean-logs  # Remove everything without prompts
EOF
}

confirm_action() {
    local message="$1"
    local skip_confirm="$2"
    
    if [[ "$skip_confirm" == "true" ]]; then
        return 0
    fi
    
    echo -n "$message (y/N): "
    read -r response
    case "$response" in
        [yY]|[yY][eE][sS])
            return 0
            ;;
        *)
            return 1
            ;;
    esac
}

remove_cron_jobs() {
    log "Checking for existing cron jobs..."
    
    local existing_jobs
    existing_jobs=$(crontab -l 2>/dev/null | grep -c "$VPN_SCRIPT" || echo "0")
    
    if [[ "$existing_jobs" -eq 0 ]]; then
        log "No VPN auto-disconnect cron jobs found"
        return 0
    fi
    
    log "Found $existing_jobs cron job(s) for VPN auto-disconnect"
    
    # Show current cron entries
    echo "Current cron entries to be removed:"
    crontab -l 2>/dev/null | grep -A1 -B1 "$VPN_SCRIPT" || true
    echo ""
    
    # Remove cron entries
    (crontab -l 2>/dev/null | grep -v "$VPN_SCRIPT" || true) | crontab -
    
    # Also remove comment lines that might be orphaned
    (crontab -l 2>/dev/null | grep -v "VPN Auto-Disconnect" || true) | crontab -
    
    log "Cron jobs removed successfully"
}

clean_logs() {
    local logs_dir="${SCRIPT_DIR}/logs"
    
    if [[ ! -d "$logs_dir" ]]; then
        log "No logs directory found"
        return 0
    fi
    
    local log_count
    log_count=$(find "$logs_dir" -type f -name "*.log" | wc -l)
    
    if [[ "$log_count" -eq 0 ]]; then
        log "No log files found"
        return 0
    fi
    
    log "Found $log_count log file(s)"
    echo "Log files to be removed:"
    find "$logs_dir" -type f -name "*.log" -exec ls -lh {} \;
    echo ""
    
    rm -f "$logs_dir"/*.log
    
    # Remove logs directory if it's empty
    if [[ -z "$(ls -A "$logs_dir" 2>/dev/null)" ]]; then
        rmdir "$logs_dir"
        log "Empty logs directory removed"
    fi
    
    log "Log files cleaned successfully"
}

show_status() {
    echo "VPN Auto-Disconnect Status:"
    echo "=========================="
    echo ""
    
    # Check cron jobs
    local cron_jobs
    cron_jobs=$(crontab -l 2>/dev/null | grep -c "$VPN_SCRIPT" || echo "0")
    echo "Active cron jobs: $cron_jobs"
    
    if [[ "$cron_jobs" -gt 0 ]]; then
        echo "Cron entries:"
        crontab -l 2>/dev/null | grep -A1 -B1 "$VPN_SCRIPT" || true
    fi
    echo ""
    
    # Check logs
    local logs_dir="${SCRIPT_DIR}/logs"
    if [[ -d "$logs_dir" ]]; then
        local log_count
        log_count=$(find "$logs_dir" -type f -name "*.log" 2>/dev/null | wc -l)
        echo "Log files: $log_count"
        
        if [[ "$log_count" -gt 0 ]]; then
            echo "Log directory size: $(du -sh "$logs_dir" 2>/dev/null | cut -f1)"
        fi
    else
        echo "Log files: 0"
    fi
    echo ""
    
    # Check script files
    echo "Script files:"
    for script in vpn_disconnect.sh install.sh uninstall.sh; do
        if [[ -f "${SCRIPT_DIR}/$script" ]]; then
            echo "  ✓ $script"
        else
            echo "  ✗ $script (missing)"
        fi
    done
}

main() {
    local clean_logs_flag=false
    local skip_confirm=false
    
    # Parse command line arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --clean-logs)
                clean_logs_flag=true
                shift
                ;;
            -y|--yes)
                skip_confirm=true
                shift
                ;;
            -h|--help)
                show_usage
                exit 0
                ;;
            --status)
                show_status
                exit 0
                ;;
            *)
                echo "ERROR: Unknown option $1"
                show_usage
                exit 1
                ;;
        esac
    done
    
    log "Starting VPN auto-disconnect uninstallation..."
    
    # Show current status
    show_status
    
    # Confirm uninstallation
    if ! confirm_action "Remove VPN auto-disconnect cron jobs?" "$skip_confirm"; then
        echo "Uninstallation cancelled"
        exit 0
    fi
    
    # Remove cron jobs
    remove_cron_jobs
    
    # Clean logs if requested
    if [[ "$clean_logs_flag" == true ]]; then
        if confirm_action "Remove all log files?" "$skip_confirm"; then
            clean_logs
        else
            log "Log cleanup skipped"
        fi
    fi
    
    echo ""
    echo "VPN Auto-Disconnect has been uninstalled successfully!"
    echo ""
    
    # Show final status
    local remaining_jobs
    remaining_jobs=$(crontab -l 2>/dev/null | grep -c "$VPN_SCRIPT" || echo "0")
    
    if [[ "$remaining_jobs" -eq 0 ]]; then
        echo "✓ All cron jobs removed"
    else
        echo "⚠ Warning: $remaining_jobs cron job(s) may still exist"
    fi
    
    if [[ "$clean_logs_flag" == true ]]; then
        echo "✓ Log files cleaned"
    else
        echo "→ Log files preserved (use --clean-logs to remove)"
    fi
    
    echo ""
    echo "To reinstall, run: $SCRIPT_DIR/install.sh"
}

main "$@"