#!/bin/bash

# Timezone Utilities for VPN Auto-Disconnect
# Cross-platform timezone detection and conversion functions

detect_system_timezone() {
    local tz=""
    
    case "$(uname -s)" in
        Darwin)
            # macOS methods - try readlink first as it doesn't require admin
            if [[ -L /etc/localtime ]]; then
                tz=$(readlink /etc/localtime 2>/dev/null | sed 's|.*/zoneinfo/||' || true)
            elif command -v systemsetup >/dev/null 2>&1; then
                tz=$(systemsetup -gettimezone 2>/dev/null | sed 's/Time Zone: //' || true)
            fi
            
            
            if [[ -z "$tz" ]] && command -v date >/dev/null 2>&1; then
                tz=$(date +%Z 2>/dev/null || true)
            fi
            ;;
        Linux)
            # Linux methods
            if command -v timedatectl >/dev/null 2>&1; then
                tz=$(timedatectl show --property=Timezone --value 2>/dev/null || true)
            elif [[ -f /etc/timezone ]]; then
                tz=$(cat /etc/timezone 2>/dev/null | tr -d '\n' || true)
            elif [[ -L /etc/localtime ]]; then
                tz=$(readlink /etc/localtime 2>/dev/null | sed 's|.*/zoneinfo/||' || true)
            elif command -v date >/dev/null 2>&1; then
                tz=$(date +%Z 2>/dev/null || true)
            fi
            ;;
    esac
    
    # Default fallback
    echo "${tz:-UTC}"
}

validate_timezone() {
    local tz="$1"
    
    # Try to use the timezone with date command
    if TZ="$tz" date >/dev/null 2>&1; then
        return 0
    else
        return 1
    fi
}

get_timezone_offset() {
    local tz="${1:-$(detect_system_timezone)}"
    
    # Get current UTC offset for the timezone
    if command -v python3 >/dev/null 2>&1; then
        python3 -c "
import datetime
import zoneinfo
try:
    zone = zoneinfo.ZoneInfo('$tz')
    now = datetime.datetime.now(zone)
    offset = now.strftime('%z')
    print(offset)
except:
    print('+0000')
" 2>/dev/null || echo "+0000"
    elif command -v node >/dev/null 2>&1; then
        node -e "
try {
    const date = new Date();
    const offset = date.toLocaleString('sv-SE', {timeZone: '$tz', timeZoneName: 'longOffset'}).split(' ')[1];
    console.log(offset.replace('GMT', '').replace(':', ''));
} catch (e) {
    console.log('+0000');
}
" 2>/dev/null || echo "+0000"
    else
        # Fallback using date command
        TZ="$tz" date +%z 2>/dev/null || echo "+0000"
    fi
}

convert_time_with_timezone() {
    local local_time="$1"
    local from_tz="$2"
    local to_tz="${3:-UTC}"
    
    # Validate time format
    if ! [[ "$local_time" =~ ^([0-1]?[0-9]|2[0-3]):[0-5][0-9]$ ]]; then
        echo "ERROR: Invalid time format" >&2
        return 1
    fi
    
    # Get today's date
    local today=$(date +%Y-%m-%d)
    local datetime="${today} ${local_time}:00"
    
    # Method 1: Try with GNU date (Linux or GNU date on macOS via brew)
    if command -v gdate >/dev/null 2>&1; then
        local converted
        converted=$(TZ="$from_tz" gdate -d "$datetime" +'%s' 2>/dev/null)
        if [[ $? -eq 0 ]] && [[ -n "$converted" ]]; then
            TZ="$to_tz" gdate -d "@$converted" +%H:%M 2>/dev/null && return 0
        fi
    fi
    
    # Method 2: Try with standard date on Linux
    if date --version >/dev/null 2>&1; then
        local converted
        converted=$(TZ="$from_tz" date -d "$datetime" +'%s' 2>/dev/null)
        if [[ $? -eq 0 ]] && [[ -n "$converted" ]]; then
            TZ="$to_tz" date -d "@$converted" +%H:%M 2>/dev/null && return 0
        fi
    fi
    
    # Method 3: Try with Python
    if command -v python3 >/dev/null 2>&1; then
        python3 -c "
import datetime
try:
    import zoneinfo
    from_zone = zoneinfo.ZoneInfo('$from_tz')
    to_zone = zoneinfo.ZoneInfo('$to_tz')
    
    dt = datetime.datetime.strptime('$datetime', '%Y-%m-%d %H:%M:%S')
    dt_with_tz = dt.replace(tzinfo=from_zone)
    converted = dt_with_tz.astimezone(to_zone)
    print(converted.strftime('%H:%M'))
except ImportError:
    # Fallback for older Python versions
    print('$local_time')
except:
    print('$local_time')
" 2>/dev/null && return 0
    fi
    
    # Method 4: Try with Node.js
    if command -v node >/dev/null 2>&1; then
        node -e "
try {
    const date = new Date('$datetime');
    const utc = date.toLocaleString('sv-SE', {timeZone: '$to_tz', hour12: false}).split(' ')[1];
    console.log(utc.substring(0, 5));
} catch (e) {
    console.log('$local_time');
}
" 2>/dev/null && return 0
    fi
    
    # Fallback: Return original time with warning
    echo "$local_time"
    echo "WARNING: Could not convert timezone, using local time" >&2
    return 1
}

format_timezone_info() {
    local tz="$1"
    local current_time
    local offset
    
    current_time=$(TZ="$tz" date '+%Y-%m-%d %H:%M:%S %Z' 2>/dev/null || echo "Unknown")
    offset=$(get_timezone_offset "$tz")
    
    echo "Timezone: $tz"
    echo "Current time: $current_time"
    echo "UTC Offset: $offset"
}

list_common_timezones() {
    cat << 'EOF'
# North America
America/New_York        # Eastern Time (EST/EDT)
America/Chicago         # Central Time (CST/CDT)  
America/Denver          # Mountain Time (MST/MDT)
America/Los_Angeles     # Pacific Time (PST/PDT)
America/Anchorage       # Alaska Time (AKST/AKDT)
America/Hawaii          # Hawaii Time (HST)
America/Toronto         # Eastern Time (Canada)
America/Vancouver       # Pacific Time (Canada)

# Europe
Europe/London           # Greenwich Mean Time (GMT/BST)
Europe/Paris            # Central European Time (CET/CEST)
Europe/Berlin           # Central European Time (CET/CEST)
Europe/Rome             # Central European Time (CET/CEST)
Europe/Madrid           # Central European Time (CET/CEST)
Europe/Amsterdam        # Central European Time (CET/CEST)
Europe/Stockholm        # Central European Time (CET/CEST)
Europe/Moscow           # Moscow Time (MSK)

# Asia Pacific
Asia/Tokyo              # Japan Standard Time (JST)
Asia/Seoul              # Korea Standard Time (KST)
Asia/Shanghai           # China Standard Time (CST)
Asia/Hong_Kong          # Hong Kong Time (HKT)
Asia/Singapore          # Singapore Time (SGT)
Asia/Kolkata            # India Standard Time (IST)
Asia/Dubai              # Gulf Standard Time (GST)
Australia/Sydney        # Australian Eastern Time (AEST/AEDT)
Australia/Melbourne     # Australian Eastern Time (AEST/AEDT)

# Other
UTC                     # Coordinated Universal Time
GMT                     # Greenwich Mean Time
EOF
}

# Main execution for testing
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    case "${1:-}" in
        detect)
            detect_system_timezone
            ;;
        validate)
            if [[ -n "${2:-}" ]]; then
                validate_timezone "$2" && echo "Valid" || echo "Invalid"
            else
                echo "Usage: $0 validate TIMEZONE"
            fi
            ;;
        offset)
            get_timezone_offset "${2:-}"
            ;;
        convert)
            if [[ -n "${2:-}" && -n "${3:-}" ]]; then
                convert_time_with_timezone "$2" "$3" "${4:-UTC}"
            else
                echo "Usage: $0 convert TIME FROM_TZ [TO_TZ]"
            fi
            ;;
        info)
            if [[ -n "${2:-}" ]]; then
                format_timezone_info "$2"
            else
                format_timezone_info "$(detect_system_timezone)"
            fi
            ;;
        list)
            list_common_timezones
            ;;
        *)
            echo "Timezone Utilities"
            echo "Usage: $0 {detect|validate|offset|convert|info|list} [args...]"
            echo ""
            echo "Commands:"
            echo "  detect              - Detect system timezone"
            echo "  validate TZ         - Validate timezone"
            echo "  offset [TZ]         - Get UTC offset for timezone"
            echo "  convert TIME TZ [TZ] - Convert time between timezones"
            echo "  info [TZ]           - Show timezone information"
            echo "  list                - List common timezones"
            ;;
    esac
fi