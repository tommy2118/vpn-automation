# VPN Auto-Disconnect

Cross-platform automation system to automatically disconnect VPN connections at scheduled times. Prevents work VPN timeouts and admin lockouts by proactively disconnecting VPNs after work hours.

## Features

- **Cross-platform**: Supports macOS and Linux
- **Comprehensive VPN detection**: OpenVPN, WireGuard, Viscosity, Tunnelblick, system VPNs, and network interfaces
- **Timezone-aware**: Automatic timezone detection and conversion with 180+ timezone support
- **Flexible scheduling**: Daily disconnect, periodic intervals, or both
- **Interactive setup**: Beautiful CLI wizard with colors, Unicode symbols, and guided configuration
- **Robust disconnection**: Graceful app termination with fallback to process killing
- **Comprehensive logging**: Timezone-aware logs with detailed operation history
- **Dry-run testing**: Test disconnection without actually disconnecting
- **Smart detection**: Identifies VPN connections via processes, network interfaces, and system services

## Quick Start

### Interactive Setup (Recommended)
```bash
./setup.sh
```
The interactive wizard will guide you through configuration with a beautiful CLI interface.

### Direct Installation
```bash
# Disconnect daily at 6 PM (system timezone)
./install.sh --time 18:00

# Disconnect daily at 5:30 PM Eastern Time
./install.sh --time 17:30 --timezone America/New_York

# Check every 30 minutes
./install.sh --interval 30

# Daily disconnect + periodic checks
./install.sh --time 18:00 --interval 60
```

### Test Without Installing
```bash
# Test what would be disconnected
./vpn_disconnect.sh --dry-run

# Test with different timezone
./vpn_disconnect.sh --dry-run --timezone UTC
```

## Project Structure

```
vpn-automation/
├── setup.sh              # Interactive CLI wizard
├── vpn_disconnect.sh      # Main VPN disconnect script
├── install.sh            # Cron installation script
├── uninstall.sh          # Removal and cleanup script
├── timezone_utils.sh     # Timezone detection and conversion utilities
└── logs/                 # Log files directory
```

## Scripts

### setup.sh - Interactive Setup Wizard
Interactive CLI wizard with beautiful interface for guided configuration.
- System compatibility check
- Automatic timezone detection
- Schedule configuration (daily, interval, or both)
- Real-time configuration preview
- Automatic installation

### vpn_disconnect.sh - Main VPN Disconnect Script
```
Usage: ./vpn_disconnect.sh [OPTIONS]

Options:
    --dry-run       Show what would be disconnected without actually disconnecting
    --quiet         Suppress non-error output
    --force         Force disconnect even if no VPN detected
    --timezone TZ   Use specific timezone for logging (default: system timezone)
    -h, --help      Show this help message

Examples:
    ./vpn_disconnect.sh                    # Normal disconnect
    ./vpn_disconnect.sh --dry-run         # Test what would be disconnected
    ./vpn_disconnect.sh --quiet           # Silent operation
    ./vpn_disconnect.sh --timezone UTC    # Log in UTC timezone
```

### install.sh - Cron Installation Script
```
Usage: ./install.sh [OPTIONS]

Options:
    -t, --time TIME       Set disconnect time (24-hour format, e.g., "18:00")
    --timezone TZ         Specify timezone (e.g., "America/New_York", default: system)
    -d, --daily           Run daily at specified time (default)
    -i, --interval MIN    Run every N minutes (e.g., 30 for every 30 minutes)
    -h, --help            Show this help message

Examples:
    ./install.sh --time 18:00                              # Disconnect daily at 6 PM (system timezone)
    ./install.sh --time 17:30 --timezone America/New_York # Disconnect daily at 5:30 PM Eastern
    ./install.sh --interval 30                             # Check and disconnect every 30 minutes
    ./install.sh --time 18:00 --interval 60                # Disconnect at 6 PM, then check hourly
    ./install.sh --time 18:00 --timezone UTC               # Disconnect at 6 PM UTC
```

### uninstall.sh - Removal Script
```
Usage: ./uninstall.sh [OPTIONS]

Options:
    --clean-logs    Remove all log files
    -y, --yes       Skip confirmation prompts
    -h, --help      Show this help message

Examples:
    ./uninstall.sh                  # Remove cron jobs only
    ./uninstall.sh --clean-logs     # Remove cron jobs and all logs
    ./uninstall.sh -y --clean-logs  # Remove everything without prompts
```

### timezone_utils.sh - Timezone Utilities
Standalone utility for timezone operations:
```bash
./timezone_utils.sh detect                    # Detect system timezone
./timezone_utils.sh convert 18:00 America/New_York UTC  # Convert time between timezones
./timezone_utils.sh info America/New_York     # Show timezone information
./timezone_utils.sh list                      # List common timezones
```

## Supported VPN Types

### macOS
- **System VPN connections** (via `scutil --nc`)
- **OpenVPN processes** (command line `openvpn`)
- **OpenVPN Connect** (official OpenVPN app)
- **Viscosity** (popular macOS VPN client)
- **Tunnelblick** (open-source OpenVPN client)
- **WireGuard** (processes and apps)
- **Network interfaces** (detects active `utun`/`tun`/`tap` interfaces with IPv4)

### Linux
- **NetworkManager VPN** connections (via `nmcli`)
- **OpenVPN processes** (command line `openvpn`)
- **WireGuard interfaces** (via `wg-quick` or `ip`)
- **Network interfaces** (detects active `tun`/`tap` interfaces)

## Timezone Support

The system automatically detects your timezone and handles conversions for cron scheduling. Supported timezones include:

### North America
- America/New_York (Eastern Time)
- America/Chicago (Central Time)
- America/Denver (Mountain Time)
- America/Los_Angeles (Pacific Time)
- America/Anchorage (Alaska Time)
- America/Hawaii (Hawaii Time)

### Europe
- Europe/London (GMT/BST)
- Europe/Paris (CET/CEST)
- Europe/Berlin (CET/CEST)
- Europe/Rome (CET/CEST)

### Asia Pacific
- Asia/Tokyo (JST)
- Asia/Shanghai (CST)
- Asia/Singapore (SGT)
- Australia/Sydney (AEST/AEDT)

### Other
- UTC (Coordinated Universal Time)
- GMT (Greenwich Mean Time)

## Logging

All operations are logged with timezone-aware timestamps:
- `logs/vpn_disconnect.log` - VPN disconnect operations
- `logs/install.log` - Installation and setup operations
- `logs/setup.log` - Interactive wizard operations

## Requirements

### System Dependencies
- `crontab` (for scheduling)
- `bash` (version 4.0+)

### macOS Specific
- `scutil` (for system VPN connections)
- `pkill/pgrep` (for process management)

### Linux Specific
- `nmcli` (optional, for NetworkManager VPNs)
- `ip` command (for network interface management)
- `wg-quick` (optional, for WireGuard)

## Management Commands

```bash
# Check current cron jobs
crontab -l | grep vpn_disconnect

# View recent logs
tail -f logs/vpn_disconnect.log

# Check system status
./uninstall.sh --status

# Test manual disconnect
./vpn_disconnect.sh --dry-run

# Reconfigure
./setup.sh
```

## Troubleshooting

### No VPN Connections Detected
```bash
# Test with verbose output
./vpn_disconnect.sh --dry-run

# Force disconnect attempt
./vpn_disconnect.sh --force
```

### Timezone Issues
```bash
# Check detected timezone
./timezone_utils.sh detect

# Test time conversion
./timezone_utils.sh convert 18:00 America/New_York UTC

# View timezone info
./timezone_utils.sh info
```

### Cron Not Running
```bash
# Check cron service (Linux)
systemctl status cron

# Check cron logs (macOS)
tail -f /var/log/system.log | grep cron

# Verify cron entries
crontab -l
```

## Security Notes

- Scripts use `set -euo pipefail` for error handling
- No credentials or sensitive data are logged
- Process termination uses graceful methods before force killing
- All file operations use absolute paths