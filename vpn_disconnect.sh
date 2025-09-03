#!/bin/bash

# VPN Auto-Disconnect Script
# Cross-platform script to automatically disconnect VPN connections
# Supports macOS and Linux with multiple VPN types

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_FILE="${SCRIPT_DIR}/logs/vpn_disconnect.log"

# Source timezone utilities
if [[ -f "${SCRIPT_DIR}/timezone_utils.sh" ]]; then
    source "${SCRIPT_DIR}/timezone_utils.sh"
fi

log() {
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S %Z')
    echo "[$timestamp] $1" | tee -a "$LOG_FILE"
}

detect_os() {
    case "$(uname -s)" in
        Darwin)
            echo "macos"
            ;;
        Linux)
            echo "linux"
            ;;
        *)
            echo "unknown"
            ;;
    esac
}

check_vpn_status() {
    local os="$1"
    case "$os" in
        macos)
            # Check for active VPN connections on macOS
            if scutil --nc list | grep -q "Connected"; then
                return 0
            fi
            # Check for OpenVPN processes
            if pgrep -f "openvpn" > /dev/null 2>&1; then
                return 0
            fi
            # Check for OpenVPN Connect app
            if pgrep -f "OpenVPN Connect" > /dev/null 2>&1; then
                return 0
            fi
            # Check for Viscosity VPN client
            if pgrep -f "Viscosity" > /dev/null 2>&1; then
                return 0
            fi
            # Check for Tunnelblick
            if pgrep -f "Tunnelblick" > /dev/null 2>&1; then
                return 0
            fi
            # Check for WireGuard on macOS
            if pgrep -f "WireGuard" > /dev/null 2>&1; then
                return 0
            fi
            # Check for any tun/tap/utun interfaces (common for VPNs)
            # Note: utun interfaces with IPv4 addresses are likely VPN connections
            if ifconfig | grep -A5 "utun" | grep -q "inet "; then
                return 0
            fi
            # Also check for traditional tun/tap interfaces
            if ifconfig | grep -q "^tun\|^tap"; then
                return 0
            fi
            ;;
        linux)
            # Check NetworkManager VPN connections
            if command -v nmcli > /dev/null 2>&1; then
                if nmcli con show --active | grep -q "vpn"; then
                    return 0
                fi
            fi
            # Check for OpenVPN processes
            if pgrep -f "openvpn" > /dev/null 2>&1; then
                return 0
            fi
            # Check for WireGuard interfaces
            if ip link show | grep -q "wg[0-9]"; then
                return 0
            fi
            ;;
    esac
    return 1
}

disconnect_macos_vpn() {
    log "Attempting to disconnect VPN on macOS..."
    
    # Disconnect system VPN connections
    local vpn_services
    vpn_services=$(scutil --nc list | grep "Connected" | awk -F'"' '{print $2}' || true)
    
    if [[ -n "$vpn_services" ]]; then
        while IFS= read -r service; do
            log "Disconnecting VPN service: $service"
            scutil --nc stop "$service" || log "Failed to disconnect $service"
        done <<< "$vpn_services"
    fi
    
    # Kill OpenVPN processes
    if pgrep -f "openvpn" > /dev/null 2>&1; then
        log "Terminating OpenVPN processes..."
        pkill -f "openvpn" || log "Failed to kill OpenVPN processes"
    fi
    
    # Kill OpenVPN Connect app
    if pgrep -f "OpenVPN Connect" > /dev/null 2>&1; then
        log "Terminating OpenVPN Connect app..."
        pkill -f "OpenVPN Connect" || log "Failed to kill OpenVPN Connect"
    fi
    
    # Kill Viscosity VPN client
    if pgrep -f "Viscosity" > /dev/null 2>&1; then
        log "Terminating Viscosity VPN client..."
        pkill -f "Viscosity" || log "Failed to kill Viscosity"
    fi
    
    # Kill Tunnelblick
    if pgrep -f "Tunnelblick" > /dev/null 2>&1; then
        log "Terminating Tunnelblick..."
        pkill -f "Tunnelblick" || log "Failed to kill Tunnelblick"
    fi
    
    # Kill WireGuard processes
    if pgrep -f "WireGuard" > /dev/null 2>&1; then
        log "Terminating WireGuard processes..."
        pkill -f "WireGuard" || log "Failed to kill WireGuard processes"
    fi
}

disconnect_linux_vpn() {
    log "Attempting to disconnect VPN on Linux..."
    
    # Disconnect NetworkManager VPN connections
    if command -v nmcli > /dev/null 2>&1; then
        local vpn_connections
        vpn_connections=$(nmcli con show --active | grep "vpn" | awk '{print $1}' || true)
        
        if [[ -n "$vpn_connections" ]]; then
            while IFS= read -r connection; do
                log "Disconnecting NetworkManager VPN: $connection"
                nmcli con down "$connection" || log "Failed to disconnect $connection"
            done <<< "$vpn_connections"
        fi
    fi
    
    # Kill OpenVPN processes
    if pgrep -f "openvpn" > /dev/null 2>&1; then
        log "Terminating OpenVPN processes..."
        pkill -f "openvpn" || log "Failed to kill OpenVPN processes"
    fi
    
    # Bring down WireGuard interfaces
    local wg_interfaces
    wg_interfaces=$(ip link show | grep -o "wg[0-9]*" || true)
    
    if [[ -n "$wg_interfaces" ]]; then
        while IFS= read -r interface; do
            log "Bringing down WireGuard interface: $interface"
            if command -v wg-quick > /dev/null 2>&1; then
                wg-quick down "$interface" || log "Failed to bring down $interface with wg-quick"
            else
                ip link set "$interface" down || log "Failed to bring down $interface"
            fi
        done <<< "$wg_interfaces"
    fi
}

show_usage() {
    cat << EOF
Usage: $0 [OPTIONS]

Automatically disconnect VPN connections

Options:
    --dry-run       Show what would be disconnected without actually disconnecting
    --quiet         Suppress non-error output
    --force         Force disconnect even if no VPN detected
    --timezone TZ   Use specific timezone for logging (default: system timezone)
    -h, --help      Show this help message

Examples:
    $0                    # Normal disconnect
    $0 --dry-run         # Test what would be disconnected
    $0 --quiet           # Silent operation
    $0 --timezone UTC    # Log in UTC timezone
EOF
}

main() {
    local dry_run=false
    local quiet=false
    local force=false
    local log_timezone=""
    
    # Parse command line arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --dry-run)
                dry_run=true
                shift
                ;;
            --quiet)
                quiet=true
                shift
                ;;
            --force)
                force=true
                shift
                ;;
            --timezone)
                log_timezone="$2"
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
    
    # Set timezone for logging if specified
    if [[ -n "$log_timezone" ]]; then
        export TZ="$log_timezone"
    fi
    
    if [[ "$dry_run" == true ]]; then
        log "DRY RUN: Starting VPN disconnect script (no changes will be made)..."
    else
        log "Starting VPN disconnect script..."
    fi
    
    local os
    os=$(detect_os)
    
    if [[ "$os" == "unknown" ]]; then
        log "ERROR: Unsupported operating system"
        exit 1
    fi
    
    log "Detected OS: $os"
    
    if ! check_vpn_status "$os"; then
        if [[ "$force" == true ]]; then
            log "No active VPN connections found, but --force specified, proceeding anyway..."
        else
            log "No active VPN connections found"
            exit 0
        fi
    else
        log "Active VPN connection detected, proceeding with disconnect..."
    fi
    
    if [[ "$dry_run" == true ]]; then
        log "DRY RUN: Would disconnect VPN using $os methods"
        exit 0
    fi
    
    case "$os" in
        macos)
            disconnect_macos_vpn
            ;;
        linux)
            disconnect_linux_vpn
            ;;
    esac
    
    # Wait a moment and check if disconnection was successful
    sleep 3
    
    if check_vpn_status "$os"; then
        log "WARNING: VPN may still be connected after disconnect attempt"
        exit 1
    else
        log "VPN successfully disconnected"
    fi
}

main "$@"