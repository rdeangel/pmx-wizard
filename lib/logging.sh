# shellcheck shell=bash
# lib/logging.sh — debug system and loggers. Sourced by pmx-wizard.sh; not executable on its own.

# Debug system configuration
DEBUG_ENABLED="${DEBUG:-false}"
DEBUG_FILE_ENABLED="${DEBUG_FILE:-false}"
DEBUG_DIR="./debug_logs"
DEBUG_FILE="$DEBUG_DIR/proxmox_wizard_debug_$(date +%Y%m%d_%H%M%S).log"
DEBUG_MAX_FILES=10

# Initialize debug system
init_debug_system() {
    # Create debug directory if it doesn't exist
    if [ "$DEBUG_FILE_ENABLED" = "true" ] || [ "$DEBUG_ENABLED" = "true" ]; then
        mkdir -p "$DEBUG_DIR"

        # Clean up old debug files (keep only last DEBUG_MAX_FILES)
        if [ -d "$DEBUG_DIR" ]; then
            ls -t "$DEBUG_DIR"/proxmox_wizard_debug_*.log 2>/dev/null | tail -n +$((DEBUG_MAX_FILES + 1)) | xargs rm -f 2>/dev/null
        fi

        # Initialize debug file (regenerate filename if file debug is enabled)
        if [ "$DEBUG_FILE_ENABLED" = "true" ]; then
            # Regenerate DEBUG_FILE with current timestamp
            DEBUG_FILE="$DEBUG_DIR/proxmox_wizard_debug_$(date +%Y%m%d_%H%M%S).log"

            echo "=== PMX Wizard for Proxmox Debug Log ===" > "$DEBUG_FILE"
            echo "Started: $(date)" >> "$DEBUG_FILE"
            echo "PID: $$" >> "$DEBUG_FILE"
            echo "User: $(whoami)" >> "$DEBUG_FILE"
            echo "Working Directory: $(pwd)" >> "$DEBUG_FILE"
            echo "Script: $0 $*" >> "$DEBUG_FILE"
            echo "================================================" >> "$DEBUG_FILE"
            echo "" >> "$DEBUG_FILE"
        fi
    fi
}

# Function to log API calls and responses
debug_api_call() {
    local method="$1"
    local endpoint="$2"
    local response="$3"
    local status="$4"

    if [ "$DEBUG_ENABLED" = "true" ] || [ "$DEBUG_FILE_ENABLED" = "true" ]; then
        debug_log "API Call: $method $endpoint"
        debug_log "API Status: $status"
        debug_log "API Response Length: ${#response} characters"
        debug_log "API Response Preview: ${response:0:200}..."

        # Log full response to file only
        if [ "$DEBUG_FILE_ENABLED" = "true" ] && [ -n "$DEBUG_FILE" ]; then
            echo "--- Full API Response ---" >> "$DEBUG_FILE"
            echo "$response" >> "$DEBUG_FILE"
            echo "--- End API Response ---" >> "$DEBUG_FILE"
            echo "" >> "$DEBUG_FILE"
        fi
    fi
}

# Function to show debug status
show_debug_status() {
    echo "Debug Status:"
    echo "  Console Debug: $DEBUG_ENABLED"
    echo "  File Debug: $DEBUG_FILE_ENABLED"
    if [ "$DEBUG_FILE_ENABLED" = "true" ]; then
        echo "  Debug File: $DEBUG_FILE"
        echo "  Debug Directory: $DEBUG_DIR"
        if [ -f "$DEBUG_FILE" ]; then
            echo "  Current Debug File Size: $(du -h "$DEBUG_FILE" | cut -f1)"
        fi
        echo "  Debug Files Available:"
        if [ -d "$DEBUG_DIR" ]; then
            ls -la "$DEBUG_DIR"/*.log 2>/dev/null | while read -r line; do
                echo "    $line"
            done
        fi
    fi
}

# Function to clean up debug files
cleanup_debug_files() {
    local keep_files="${1:-$DEBUG_MAX_FILES}"

    if [ -d "$DEBUG_DIR" ]; then
        echo "Cleaning up debug files (keeping last $keep_files files)..."
        ls -t "$DEBUG_DIR"/proxmox_wizard_debug_*.log 2>/dev/null | tail -n +$((keep_files + 1)) | while read -r file; do
            echo "  Removing: $file"
            rm -f "$file"
        done
    fi
}

# Function to view debug file
view_debug_file() {
    local file="${1:-$DEBUG_FILE}"

    if [ -f "$file" ]; then
        echo "=== Debug File: $file ==="
        echo "Size: $(du -h "$file" | cut -f1)"
        echo "Last modified: $(stat -c %y "$file" 2>/dev/null || stat -f %Sm "$file" 2>/dev/null)"
        echo ""
        echo "Content:"
        cat "$file"
    else
        echo "Debug file not found: $file"
        echo "Available debug files:"
        ls -la "$DEBUG_DIR"/*.log 2>/dev/null || echo "No debug files found"
    fi
}

# Function to tail debug file
tail_debug_file() {
    local file="${1:-$DEBUG_FILE}"
    local lines="${2:-50}"

    if [ -f "$file" ]; then
        echo "=== Last $lines lines of: $file ==="
        tail -n "$lines" "$file"
    else
        echo "Debug file not found: $file"
    fi
}

# Function to search debug file
search_debug_file() {
    local pattern="$1"
    local file="${2:-$DEBUG_FILE}"

    if [ -z "$pattern" ]; then
        echo "Usage: search_debug_file <pattern> [file]"
        return 1
    fi

    if [ -f "$file" ]; then
        echo "=== Searching for '$pattern' in: $file ==="
        grep -n "$pattern" "$file" || echo "Pattern not found"
    else
        echo "Debug file not found: $file"
    fi
}

# Logging and debug functions
log_message() {
    local level="$1"
    local message="$2"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')

    # Always log to file
    echo "[$timestamp] [$level] $message" >> "$LOG_FILE"

    # Show debug messages if debug mode is enabled
    if [ "$DEBUG_MODE" = true ] && [ "$level" = "DEBUG" ]; then
        echo "DEBUG: $message" >&2
    fi

    # Show verbose messages if verbose mode is enabled
    if [ "$VERBOSE_MODE" = true ] && [[ "$level" =~ ^(INFO|VERBOSE)$ ]]; then
        echo "$level: $message" >&2
    fi

    # Always show warnings and errors
    if [[ "$level" =~ ^(WARN|ERROR)$ ]]; then
        echo "$level: $message" >&2
    fi
}

debug_log() {
    log_message "DEBUG" "$1"
}

verbose_log() {
    log_message "VERBOSE" "$1"
}

error_log() {
    log_message "ERROR" "$1"
}

warn_log() {
    log_message "WARN" "$1"
}

info_log() {
    log_message "INFO" "$1"
}

# Enhanced error handling with user-friendly messages
handle_error() {
    local error_code="$1"
    local context="$2"
    local suggestion="$3"

    error_log "Error in $context (code: $error_code)"

    local error_msg="❌ Error in $context\n\n"

    case $error_code in
        1)
            error_msg+="General error occurred.\n"
            ;;
        2)
            error_msg+="Command not found or permission denied.\n"
            ;;
        3)
            error_msg+="Network or connectivity issue.\n"
            ;;
        4)
            error_msg+="Authentication failed.\n"
            ;;
        5)
            error_msg+="Resource not found or unavailable.\n"
            ;;
        *)
            error_msg+="Unknown error (code: $error_code).\n"
            ;;
    esac

    if [ -n "$suggestion" ]; then
        error_msg+="\n💡 Suggestion: $suggestion"
    fi

    error_msg+="\n\n🔍 Debug info logged to: $LOG_FILE"

    ui_msg "Error" "$error_msg"
}

