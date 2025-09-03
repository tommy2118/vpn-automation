#!/bin/bash

# VPN Auto-Disconnect Setup Wizard
# Interactive CLI wizard for configuring VPN automation

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_FILE="${SCRIPT_DIR}/logs/setup.log"

# Colors and formatting (will be initialized based on terminal support)
RED=''
GREEN=''
YELLOW=''
BLUE=''
PURPLE=''
CYAN=''
WHITE=''
NC=''

# Unicode symbols (using compatible ASCII alternatives)
CHECK='✓'
CROSS='✗'
ARROW='->'
STAR='*'
CLOCK='⏰'
GEAR='⚙'

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" >> "$LOG_FILE"
}

# Detect if terminal supports colors
supports_colors() {
    if [[ -t 1 ]] && [[ "${TERM}" != "dumb" ]] && command -v tput >/dev/null 2>&1 && tput colors >/dev/null 2>&1; then
        local colors
        colors=$(tput colors 2>/dev/null || echo 0)
        [[ $colors -ge 8 ]]
    else
        return 1
    fi
}

# Initialize colors based on terminal support
init_colors() {
    if supports_colors; then
        RED='\033[0;31m'
        GREEN='\033[0;32m'
        YELLOW='\033[1;33m'
        BLUE='\033[0;34m'
        PURPLE='\033[0;35m'
        CYAN='\033[0;36m'
        WHITE='\033[1;37m'
        NC='\033[0m'
    else
        # No color support - use empty strings
        RED=''
        GREEN=''
        YELLOW=''
        BLUE=''
        PURPLE=''
        CYAN=''
        WHITE=''
        NC=''
    fi
}

print_header() {
    # Clear screen only if terminal supports it
    if [[ -t 1 ]] && command -v tput >/dev/null 2>&1; then
        tput clear 2>/dev/null || printf '\033[2J\033[H'
    fi
    
    if supports_colors; then
        printf "%b\n" "${CYAN}╔══════════════════════════════════════════════════════════════╗${NC}"
        printf "%b\n" "${CYAN}║                                                              ║${NC}"
        printf "%b\n" "${CYAN}║              ${WHITE}VPN Auto-Disconnect Setup Wizard${CYAN}             ║${NC}"
        printf "%b\n" "${CYAN}║                                                              ║${NC}"
        printf "%b\n" "${CYAN}║          ${YELLOW}${STAR}${CYAN} Automatically disconnect VPN after work ${YELLOW}${STAR}${CYAN}          ║${NC}"
        printf "%b\n" "${CYAN}║                                                              ║${NC}"
        printf "%b\n" "${CYAN}╚══════════════════════════════════════════════════════════════╝${NC}"
    else
        echo "=============================================================="
        echo ""
        echo "              VPN Auto-Disconnect Setup Wizard"
        echo ""
        echo "          ${STAR} Automatically disconnect VPN after work ${STAR}"
        echo ""
        echo "=============================================================="
    fi
    echo ""
}

print_step() {
    printf "%b\n" "${BLUE}${GEAR} $1${NC}"
    echo ""
}

print_success() {
    printf "%b\n" "${GREEN}${CHECK} $1${NC}"
}

print_error() {
    printf "%b\n" "${RED}${CROSS} $1${NC}"
}

print_warning() {
    printf "%b\n" "${YELLOW}⚠ $1${NC}"
}

print_info() {
    printf "%b\n" "${CYAN}${ARROW} $1${NC}"
}

prompt_user() {
    local prompt="$1"
    local default="$2"
    local response
    
    echo ""
    if [[ -n "$default" ]]; then
        printf "%b" "${WHITE}$prompt ${YELLOW}[$default]${NC}: "
    else
        printf "%b" "${WHITE}$prompt${NC}: "
    fi
    
    read -r response
    echo "${response:-$default}"
}

prompt_yes_no() {
    local prompt="$1"
    local default="$2"
    local response
    
    while true; do
        echo ""
        if [[ "$default" == "y" ]]; then
            printf "%b" "${WHITE}$prompt (y/n) ${YELLOW}[y]${NC}: "
        else
            printf "%b" "${WHITE}$prompt (y/n) ${YELLOW}[n]${NC}: "
        fi
        
        read -r response
        
        # Handle empty response (use default)
        if [[ -z "$response" ]]; then
            response="$default"
        fi
        
        # Convert to lowercase
        local lower_response
        lower_response=$(echo "$response" | tr '[:upper:]' '[:lower:]')
        
        case "$lower_response" in
            y|yes) 
                return 0 
                ;;
            n|no) 
                return 1 
                ;;
            *) 
                printf "%b\n" "${RED}Please enter y or n${NC}"
                ;;
        esac
    done
}

select_option() {
    local prompt="$1"
    shift
    local options=("$@")
    local choice
    
    echo -e "${WHITE}$prompt${NC}"
    echo ""
    
    for i in "${!options[@]}"; do
        echo -e "  ${YELLOW}$((i+1)))${NC} ${options[i]}"
    done
    echo ""
    
    while true; do
        choice=$(prompt_user "Select option (1-${#options[@]})" "1")
        
        if [[ "$choice" =~ ^[0-9]+$ ]] && [[ "$choice" -ge 1 ]] && [[ "$choice" -le ${#options[@]} ]]; then
            echo "${options[$((choice-1))]}"
            return
        else
            print_error "Invalid selection. Please choose 1-${#options[@]}"
        fi
    done
}


validate_time() {
    local time="$1"
    if [[ "$time" =~ ^([0-1]?[0-9]|2[0-3]):[0-5][0-9]$ ]]; then
        return 0
    else
        return 1
    fi
}


welcome_screen() {
    print_header
    
    printf "%b\n" "${WHITE}Welcome to the VPN Auto-Disconnect Setup Wizard!${NC}"
    echo ""
    echo "This wizard will help you configure automatic VPN disconnection"
    echo "to prevent work VPN timeouts and admin lockouts."
    echo ""
    printf "%b\n" "${CYAN}${CLOCK} Features:${NC}"
    printf "%b\n" "  • ${GREEN}Cross-platform${NC} (macOS and Linux)"
    printf "%b\n" "  • ${GREEN}Timezone-aware${NC} scheduling"
    printf "%b\n" "  • ${GREEN}Multiple VPN types${NC} (OpenVPN, WireGuard, System VPNs)"
    printf "%b\n" "  • ${GREEN}Flexible scheduling${NC} (daily, interval, or both)"
    printf "%b\n" "  • ${GREEN}Comprehensive logging${NC}"
    echo ""
    
    if ! prompt_yes_no "Ready to get started?" "y"; then
        printf "%b\n" "${YELLOW}Setup cancelled. Run this script again when ready.${NC}"
        exit 0
    fi
}

check_system() {
    print_step "Checking system compatibility..."
    
    local os
    case "$(uname -s)" in
        Darwin) os="macOS" ;;
        Linux) os="Linux" ;;
        *) os="Unknown" ;;
    esac
    
    print_info "Operating System: $os"
    
    if [[ "$os" == "Unknown" ]]; then
        print_error "Unsupported operating system"
        exit 1
    fi
    
    # Check for required commands
    local missing_deps=()
    
    if ! command -v crontab >/dev/null 2>&1; then
        missing_deps+=("crontab")
    fi
    
    if [[ ${#missing_deps[@]} -gt 0 ]]; then
        print_error "Missing required dependencies: ${missing_deps[*]}"
        echo ""
        echo "Please install the missing dependencies and run setup again."
        exit 1
    fi
    
    print_success "System check passed"
    echo ""
    log "System check completed, proceeding to configuration..."
}

configure_timezone() {
    print_step "Configuring timezone..." >&2
    
    local detected_tz
    detected_tz=$("${SCRIPT_DIR}/timezone_utils.sh" detect)
    print_info "Detected timezone: $detected_tz" >&2
    
    local use_detected
    if prompt_yes_no "Use detected timezone?" "y"; then
        echo "$detected_tz"
    else
        echo ""
        echo -e "${CYAN}Common timezones:${NC}"
        echo -e "  ${YELLOW}Examples:${NC}"
        echo -e "    America/New_York    (Eastern Time)"
        echo -e "    America/Chicago     (Central Time)"
        echo -e "    America/Denver      (Mountain Time)"
        echo -e "    America/Los_Angeles (Pacific Time)"
        echo -e "    Europe/London       (GMT/BST)"
        echo -e "    Europe/Paris        (CET/CEST)"
        echo -e "    Asia/Tokyo          (JST)"
        echo ""
        
        local custom_tz
        custom_tz=$(prompt_user "Enter your timezone" "$detected_tz")
        echo "$custom_tz"
    fi
}

configure_schedule() {
    print_step "Configuring schedule..."
    
    local schedule_type
    schedule_type=$(select_option "How would you like to schedule VPN disconnection?" \
        "Daily at a specific time (recommended for work VPNs)" \
        "Periodic intervals (e.g., every 30 minutes)" \
        "Both daily and periodic (maximum protection)")
    
    echo ""
    
    case "$schedule_type" in
        "Daily"*)
            echo "daily"
            ;;
        "Periodic"*)
            echo "interval"
            ;;
        "Both"*)
            echo "both"
            ;;
    esac
}

configure_daily_time() {
    print_step "Setting daily disconnect time..."
    
    echo -e "${CYAN}When should the VPN disconnect each day?${NC}"
    echo ""
    echo -e "${YELLOW}Recommended times:${NC}"
    echo -e "  18:00 (6:00 PM) - Standard work day end"
    echo -e "  17:30 (5:30 PM) - Early finish"
    echo -e "  19:00 (7:00 PM) - Late work day"
    echo ""
    
    local time_input
    while true; do
        time_input=$(prompt_user "Enter time (24-hour format HH:MM)" "18:00")
        
        if validate_time "$time_input"; then
            break
        else
            print_error "Invalid time format. Please use HH:MM (e.g., 18:00)"
        fi
    done
    
    echo "$time_input"
}

configure_interval() {
    print_step "Setting check interval..."
    
    local interval_type
    interval_type=$(select_option "How often should we check for active VPN connections?" \
        "Every 30 minutes (recommended)" \
        "Every hour" \
        "Every 2 hours" \
        "Custom interval")
    
    case "$interval_type" in
        "Every 30"*) echo "30" ;;
        "Every hour"*) echo "60" ;;
        "Every 2"*) echo "120" ;;
        "Custom"*)
            local custom_interval
            while true; do
                custom_interval=$(prompt_user "Enter interval in minutes (1-1440)" "30")
                
                if [[ "$custom_interval" =~ ^[0-9]+$ ]] && [[ "$custom_interval" -ge 1 ]] && [[ "$custom_interval" -le 1440 ]]; then
                    break
                else
                    print_error "Invalid interval. Please enter a number between 1 and 1440"
                fi
            done
            echo "$custom_interval"
            ;;
    esac
}

show_configuration_summary() {
    local timezone="$1"
    local schedule_type="$2"
    local daily_time="$3"
    local interval="$4"
    local utc_time="$5"
    
    print_step "Configuration Summary"
    
    if supports_colors; then
        printf "%b\n" "${CYAN}╔══════════════════════════════════════════════════════════════╗${NC}"
        printf "%b\n" "${CYAN}║${NC}                    ${WHITE}Configuration Summary${NC}                    ${CYAN}║${NC}"
        printf "%b\n" "${CYAN}╚══════════════════════════════════════════════════════════════╝${NC}"
    else
        echo "Configuration Summary"
        echo "==================="
    fi
    echo ""
    
    printf "%b\n" "${WHITE}Timezone:${NC} $timezone"
    echo ""
    
    case "$schedule_type" in
        "daily")
            printf "%b\n" "${WHITE}Schedule:${NC} Daily disconnect"
            printf "%b\n" "${WHITE}Local Time:${NC} $daily_time"
            if [[ "$utc_time" != "$daily_time" ]]; then
                printf "%b\n" "${WHITE}UTC Time:${NC} $utc_time (for cron)"
            fi
            ;;
        "interval")
            printf "%b\n" "${WHITE}Schedule:${NC} Every $interval minutes"
            ;;
        "both")
            printf "%b\n" "${WHITE}Schedule:${NC} Daily disconnect + periodic checks"
            printf "%b\n" "${WHITE}Daily Local Time:${NC} $daily_time"
            if [[ "$utc_time" != "$daily_time" ]]; then
                printf "%b\n" "${WHITE}Daily UTC Time:${NC} $utc_time (for cron)"
            fi
            printf "%b\n" "${WHITE}Check Interval:${NC} Every $interval minutes"
            ;;
    esac
    
    echo ""
    printf "%b\n" "${WHITE}Logs Directory:${NC} ${SCRIPT_DIR}/logs/"
    echo ""
}

install_configuration() {
    local timezone="$1"
    local schedule_type="$2"
    local daily_time="$3"
    local interval="$4"
    local utc_time="$5"
    
    print_step "Installing configuration..."
    
    # Create logs directory
    mkdir -p "${SCRIPT_DIR}/logs"
    
    # Build install command arguments
    local install_args=()
    
    case "$schedule_type" in
        "daily")
            install_args+=(--time "$utc_time" --timezone "$timezone")
            ;;
        "interval")
            install_args+=(--interval "$interval")
            ;;
        "both")
            install_args+=(--time "$utc_time" --timezone "$timezone" --interval "$interval")
            ;;
    esac
    
    # Run the installation
    log "Running installation with args: ${install_args[*]}"
    
    if "${SCRIPT_DIR}/install.sh" "${install_args[@]}"; then
        print_success "Installation completed successfully!"
    else
        print_error "Installation failed. Check ${LOG_FILE} for details."
        return 1
    fi
}

final_instructions() {
    print_step "Setup Complete!"
    
    echo -e "${GREEN}${CHECK} VPN Auto-Disconnect is now configured and running!${NC}"
    echo ""
    
    echo -e "${CYAN}${ARROW} Management Commands:${NC}"
    echo -e "  ${WHITE}Test manually:${NC}     ./vpn_disconnect.sh"
    echo -e "  ${WHITE}Check status:${NC}      ./uninstall.sh --status"
    echo -e "  ${WHITE}View logs:${NC}         tail -f logs/vpn_disconnect.log"
    echo -e "  ${WHITE}Uninstall:${NC}        ./uninstall.sh"
    echo -e "  ${WHITE}Reconfigure:${NC}      ./setup.sh"
    echo ""
    
    echo -e "${CYAN}${ARROW} Current Cron Jobs:${NC}"
    crontab -l 2>/dev/null | grep -A1 -B1 "vpn_disconnect.sh" || echo "  No cron jobs found"
    echo ""
    
    echo -e "${YELLOW}${STAR} The system will now automatically disconnect your VPN${NC}"
    echo -e "${YELLOW}   according to your configured schedule.${NC}"
    echo ""
    
    if prompt_yes_no "Would you like to test the disconnect script now?" "n"; then
        echo ""
        print_info "Testing VPN disconnect..."
        "${SCRIPT_DIR}/vpn_disconnect.sh"
    fi
}

main() {
    log "Starting VPN Auto-Disconnect Setup Wizard"
    
    # Initialize colors based on terminal capabilities
    init_colors
    
    # Create logs directory
    mkdir -p "${SCRIPT_DIR}/logs"
    
    # Main wizard flow
    welcome_screen
    check_system
    
    # Configuration
    log "Starting timezone configuration..."
    print_step "Configuring timezone..."
    
    local detected_tz
    detected_tz=$("${SCRIPT_DIR}/timezone_utils.sh" detect)
    print_info "Detected timezone: $detected_tz"
    
    local timezone
    if prompt_yes_no "Use detected timezone?" "y"; then
        timezone="$detected_tz"
    else
        echo ""
        printf "%b\n" "${CYAN}Common timezones:${NC}"
        printf "%b\n" "  ${YELLOW}Examples:${NC}"
        printf "%b\n" "    America/New_York    (Eastern Time)"
        printf "%b\n" "    America/Chicago     (Central Time)"
        printf "%b\n" "    America/Denver      (Mountain Time)"
        printf "%b\n" "    America/Los_Angeles (Pacific Time)"
        echo ""
        
        local custom_tz
        custom_tz=$(prompt_user "Enter your timezone" "$detected_tz")
        timezone="$custom_tz"
    fi
    
    log "Selected timezone: $timezone"
    
    print_step "Configuring schedule..."
    
    printf "%b\n" "${WHITE}How would you like to schedule VPN disconnection?${NC}"
    echo ""
    
    echo -e "  ${YELLOW}1)${NC} Daily at a specific time (recommended for work VPNs)"
    echo -e "  ${YELLOW}2)${NC} Periodic intervals (e.g., every 30 minutes)" 
    echo -e "  ${YELLOW}3)${NC} Both daily and periodic (maximum protection)"
    echo ""
    
    local choice
    while true; do
        echo ""
        printf "%b" "${WHITE}Select option (1-3) ${YELLOW}[1]${NC}: "
        read -r choice
        
        # Handle empty response (use default)
        if [[ -z "$choice" ]]; then
            choice="1"
        fi
        
        if [[ "$choice" =~ ^[1-3]$ ]]; then
            break
        else
            printf "%b\n" "${RED}Invalid selection. Please choose 1-3${NC}"
        fi
    done
    
    local schedule_type
    case "$choice" in
        1)
            schedule_type="daily"
            ;;
        2)
            schedule_type="interval"
            ;;
        3)
            schedule_type="both"
            ;;
    esac
    
    log "Selected schedule type: $schedule_type"
    
    local daily_time=""
    local interval=""
    local utc_time=""
    
    case "$schedule_type" in
        "daily")
            # Configure daily time
            print_step "Setting daily disconnect time..."
            
            printf "%b\n" "${CYAN}When should the VPN disconnect each day?${NC}"
            echo ""
            printf "%b\n" "${YELLOW}Recommended times:${NC}"
            echo "  18:00 (6:00 PM) - Standard work day end"
            echo "  17:30 (5:30 PM) - Early finish"  
            echo "  19:00 (7:00 PM) - Late work day"
            echo ""
            
            while true; do
                echo ""
                printf "%b" "${WHITE}Enter time (24-hour format HH:MM) ${YELLOW}[18:00]${NC}: "
                read -r daily_time
                
                # Handle empty response (use default)
                if [[ -z "$daily_time" ]]; then
                    daily_time="18:00"
                fi
                
                if validate_time "$daily_time"; then
                    break
                else
                    printf "%b\n" "${RED}Invalid time format. Please use HH:MM (e.g., 18:00)${NC}"
                fi
            done
            
            utc_time=$("${SCRIPT_DIR}/timezone_utils.sh" convert "$daily_time" "$timezone" "UTC")
            log "Daily time: $daily_time (local), $utc_time (UTC)"
            ;;
        "interval")
            interval=$(configure_interval)
            log "Interval: $interval minutes"
            ;;
        "both")
            # Configure daily time
            print_step "Setting daily disconnect time..."
            
            printf "%b\n" "${CYAN}When should the VPN disconnect each day?${NC}"
            echo ""
            printf "%b\n" "${YELLOW}Recommended times:${NC}"
            echo "  18:00 (6:00 PM) - Standard work day end"
            echo "  17:30 (5:30 PM) - Early finish"
            echo "  19:00 (7:00 PM) - Late work day"
            echo ""
            
            while true; do
                echo ""
                printf "%b" "${WHITE}Enter time (24-hour format HH:MM) ${YELLOW}[18:00]${NC}: "
                read -r daily_time
                
                # Handle empty response (use default)
                if [[ -z "$daily_time" ]]; then
                    daily_time="18:00"
                fi
                
                if validate_time "$daily_time"; then
                    break
                else
                    printf "%b\n" "${RED}Invalid time format. Please use HH:MM (e.g., 18:00)${NC}"
                fi
            done
            
            utc_time=$("${SCRIPT_DIR}/timezone_utils.sh" convert "$daily_time" "$timezone" "UTC")
            log "Daily time: $daily_time (local), $utc_time (UTC)"
            interval=$(configure_interval)
            log "Interval: $interval minutes"
            ;;
    esac
    
    # Show summary and confirm
    echo ""
    show_configuration_summary "$timezone" "$schedule_type" "$daily_time" "$interval" "$utc_time"
    
    if ! prompt_yes_no "Proceed with this configuration?" "y"; then
        echo -e "${YELLOW}Setup cancelled.${NC}"
        exit 0
    fi
    
    # Install configuration
    if install_configuration "$timezone" "$schedule_type" "$daily_time" "$interval" "$utc_time"; then
        echo ""
        final_instructions
    else
        echo ""
        print_error "Setup failed. Please check the logs and try again."
        exit 1
    fi
    
    log "Setup wizard completed successfully"
}

main "$@"