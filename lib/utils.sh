# shellcheck shell=bash
# lib/utils.sh — output mode, UI, validators, hashing. Sourced by pmx-wizard.sh; not executable on its own.

# Global variable to track output mode
OUTPUT_MODE="wizard"  # Can be: "wizard" (interactive) or "cli" (text-only)

# Detect output mode based on USE_WIZARD flag
detect_output_mode() {
    if [ "$USE_WIZARD" = false ] || [ "$DELETE_ONLY_MODE" = true ] || [ "$INFO_MODE" = true ] \
            || [ "$DISCOVER_MODE" = true ]; then
        OUTPUT_MODE="cli"
        debug_log "Output mode: CLI (text-only)"
    else
        OUTPUT_MODE="wizard"
        debug_log "Output mode: Wizard (interactive)"
    fi
}

# Show progress - adapts based on output mode
# Usage: show_progress <step> <total_steps> <message>
show_progress() {
    local step="$1"
    local total_steps="$2"
    local message="$3"

    if [ "$OUTPUT_MODE" = "cli" ]; then
        # CLI mode - simple text output
        echo "[$step/$total_steps] $message"
    else
        # Wizard mode - ui_gauge (only print title on step 1)
        local percentage=$((step * 100 / total_steps))
        local title=""
        [ "$step" -eq 1 ] && title="${PROGRESS_TITLE:-Creating VM}"
        printf '%s\n# %s\n' "$percentage" "$message" | ui_gauge "$title"
    fi
}

# Show message - adapts based on output mode
# Usage: show_message <title> <message>
show_message() {
    local title="$1"
    local message="$2"

    if [ "$OUTPUT_MODE" = "cli" ]; then
        # CLI mode - simple text output
        echo ""
        echo "=== $title ==="
        echo "$message"
        echo ""
    else
        # Wizard mode - ui_msg
        ui_msg "$title" "$message"
    fi
}

# Show error - adapts based on output mode
# Usage: show_error <title> <message>
show_error() {
    local title="$1"
    local message="$2"

    if [ "$OUTPUT_MODE" = "cli" ]; then
        # CLI mode - simple text output
        echo ""
        echo "❌ ERROR: $title"
        echo "$message"
        echo ""
    else
        # Wizard mode - ui_msg
        ui_msg "❌ $title" "$message"
    fi
}

# Show success - adapts based on output mode
# Usage: show_success <title> <message>
show_success() {
    local title="$1"
    local message="$2"

    if [ "$OUTPUT_MODE" = "cli" ]; then
        # CLI mode - simple text output
        echo ""
        echo "✅ $title"
        echo "$message"
        echo ""
    else
        # Wizard mode - ui_msg
        ui_msg "✅ $title" "$message"
    fi
}

# Show step - CLI mode only, shows current step with icon
# Usage: show_step <message>
show_step() {
    local message="$1"

    if [ "$OUTPUT_MODE" = "cli" ]; then
        echo "🔧 $message"
    fi
}

# Show step done - CLI mode only, shows completion with checkmark
# Usage: show_step_done <message>
show_step_done() {
    local message="$1"

    if [ "$OUTPUT_MODE" = "cli" ]; then
        echo "   ✅ $message"
    fi
}

# Run a command while displaying a ui_gauge progress box in wizard mode.
# In CLI mode (or when ui_gauge is unavailable), runs the command directly.
# Usage: run_with_gauge <title> <message> <pct_start> <command> [args...]
run_with_gauge() {
    local title="$1" message="$2" pct_start="$3"
    shift 3
    if [ "$OUTPUT_MODE" = "cli" ] || ! declare -F ui_gauge >/dev/null 2>&1; then
        "$@"
        return $?
    fi
    local rc_file rc
    rc_file="$(mktemp)"
    {
        printf '# %s\n%s\n' "$message" "$pct_start"
        if "$@"; then
            echo 0 >"$rc_file"
            printf '# %s (done)\n100\n' "$message"
        else
            echo $? >"$rc_file"
            printf '# %s (failed)\n100\n' "$message"
        fi
    } | ui_gauge "$title"
    rc="$(cat "$rc_file" 2>/dev/null || echo 1)"
    rm -f "$rc_file"
    return "$rc"
}

# Quote password hash for safe storage in config files
# Usage: quote_password_hash "$PASSWORD_HASH"
# Returns: a shell-quoted string (printf %q). load_kv_config unquotes it without eval.
quote_password_hash() {
    local hash="$1"
    if [ -z "$hash" ]; then
        echo "''"
        return 0
    fi
    printf '%q' "$hash"
}

# YAML single-quoted scalar. A ' in the value is doubled. Never evaluates the text.
# Usage: yaml_single_quote "$value"
yaml_single_quote() {
    local s="$1"
    s="${s//\'/\'\'}"
    printf "'%s'" "$s"
}

# Make an existing dest mode 600 before truncating, so umask cannot leave a world-readable secret file.
# Usage: secure_truncate "$path"
secure_truncate() {
    local f="$1"
    if [[ -e "$f" ]]; then
        chmod 600 "$f" 2>/dev/null || rm -f "$f"
    fi
}

# Validate that a string is a valid password hash
# Usage: validate_password_hash "$PASSWORD_HASH"
# Returns: 0 if valid, 1 if invalid
validate_password_hash() {
    local hash="$1"

    # Empty hash is valid (no password)
    if [ -z "$hash" ]; then
        return 0
    fi

    # Disallow single quotes and whitespace unconditionally to prevent YAML injection
    if [[ "$hash" =~ [\'[:space:]] ]]; then
        debug_log "Invalid password hash (contains invalid characters or whitespace)"
        return 1
    fi

    # SHA-512 hash format: $6$[rounds=N$]salt$hash
    # - Must start with $6$
    # - Optional rounds parameter: rounds=N$
    # - Salt: 1-16 base64 characters ([./A-Za-z0-9])
    # - Hash: exactly 86 base64 characters ([./A-Za-z0-9])
    if [[ "$hash" =~ ^\$6\$(rounds=[0-9]+\$)?[./A-Za-z0-9]{1,16}\$[./A-Za-z0-9]{86}$ ]]; then
        return 0
    fi

    # Any other $6$ hash is invalid (wrong length, truncated, invalid salt, etc.)
    if [[ "$hash" =~ ^\$6\$ ]]; then
        debug_log "Invalid SHA-512 password hash format"
        return 1
    fi

    # Also accept other standard crypt formats: $1$ (MD5: 22 chars), $5$ (SHA-256: 43 chars)
    if [[ "$hash" =~ ^\$[1-57-9a-z]\$(rounds=[0-9]+\$)?[./A-Za-z0-9]{1,16}\$[./A-Za-z0-9]{20,86}$ ]]; then
        return 0
    fi

    debug_log "Invalid password hash format"
    return 1
}

# Validate that a string is a single-line SSH public key of a known type.
# Usage: validate_ssh_public_key "$key"
# Returns: 0 if valid, 1 if invalid. Never logs the key content.
validate_ssh_public_key() {
    local key="$1"

    # Trim a single trailing newline (and optional CR from CRLF)
    key="${key%$'\n'}"
    key="${key%$'\r'}"

    # Reject empty, multi-line, or PEM/private-key headers
    [ -n "$key" ] || return 1
    [[ "$key" == *$'\n'* || "$key" == *$'\r'* ]] && return 1
    [[ "$key" == *"-----BEGIN"* ]] && return 1

    local key_types="ssh-ed25519|ssh-rsa|ecdsa-sha2-nistp256|ecdsa-sha2-nistp384"
    key_types+="|ecdsa-sha2-nistp521|sk-ssh-ed25519@openssh.com|sk-ecdsa-sha2-nistp256@openssh.com"
    [[ "$key" =~ ^(${key_types})[[:blank:]]+[A-Za-z0-9+/]+=*([[:blank:]].*)?$ ]]
}

# Hash a plaintext password from stdin-free args into PASSWORD_HASH. Never logs the input.
# Usage: hash_plaintext_password "$pw"
hash_plaintext_password() {
    local pw="$1"
    if ! command -v mkpasswd &>/dev/null; then
        error_log "mkpasswd not found. Install with: sudo apt-get install -y whois"
        return 1
    fi
    [ -z "$pw" ] && { error_log "Password is empty"; return 1; }
    PASSWORD_HASH=$(printf '%s\n' "$pw" | mkpasswd -m sha-512 -s) || return 1
    [ -n "$PASSWORD_HASH" ]
}

# Read first line of a file as plaintext password or pre-computed $6$ hash.
read_password_file() {
    local file="$1" pw=""
    [ -r "$file" ] || { error_log "Password file not readable: $file"; return 1; }
    [ -n "$(find "$file" -perm /077 2>/dev/null)" ] && \
        warn_log "Password file $file is readable by group/others (chmod 600 recommended)"
    IFS= read -r pw < "$file" || [ -n "$pw" ]   # tolerate missing trailing newline
    pw="${pw%$'\r'}"
    [ -z "$pw" ] && { error_log "Password is empty"; return 1; }

    # Detect candidate $6$ hash (including indented)
    if [[ "$pw" =~ ^[[:space:]]*\$6\$ ]]; then
        if [[ "$pw" =~ ^[[:space:]] ]] || ! validate_password_hash "$pw"; then
            error_log "Invalid password hash format in $file"
            unset pw
            return 1
        fi
        PASSWORD_HASH="$pw"
        unset pw
        return 0
    fi
    hash_plaintext_password "$pw"
    local rc=$?
    unset pw
    return $rc
}

# Hidden interactive prompt (CLI mode only). Prompts go to stderr (read -p does that natively).
prompt_password_hash() {
    local pw="" pw2=""
    read -rsp "🔑 Password for user '$USERNAME': " pw; echo >&2
    read -rsp "🔑 Confirm password: " pw2; echo >&2
    if [ "$pw" != "$pw2" ]; then
        unset pw pw2
        error_log "Passwords do not match"
        return 1
    fi
    hash_plaintext_password "$pw"
    local rc=$?
    unset pw pw2
    return $rc
}

# Prompt user to install gum (based on Linux package manager) or accept plain CLI fallback
prompt_gum_or_fallback() {
    local install_cmd="" sudo_prefix="" choice=""
    [ "${EUID:-$(id -u)}" -ne 0 ] && command -v sudo >/dev/null 2>&1 && sudo_prefix="sudo "

    if command -v apt-get >/dev/null 2>&1; then
        install_cmd="${sudo_prefix}apt-get update && ${sudo_prefix}apt-get install -y gum"
    elif command -v dnf >/dev/null 2>&1; then
        install_cmd="${sudo_prefix}dnf install -y gum"
    elif command -v yum >/dev/null 2>&1; then
        install_cmd="${sudo_prefix}yum install -y gum"
    elif command -v pacman >/dev/null 2>&1; then
        install_cmd="${sudo_prefix}pacman -S --noconfirm gum"
    elif command -v zypper >/dev/null 2>&1; then
        install_cmd="${sudo_prefix}zypper install -y gum"
    elif command -v apk >/dev/null 2>&1; then
        install_cmd="${sudo_prefix}apk add gum"
    elif command -v brew >/dev/null 2>&1; then
        install_cmd="brew install gum"
    fi

    if [ ! -t 0 ] && [ ! -r /dev/tty ]; then
        echo "Hint: install 'gum' for an enhanced inline TUI (${install_cmd:-https://github.com/charmbracelet/gum#installation}). Continuing in plain mode." >&2
        PMXWIZ_UI="plain"
        UI_BACKEND=plain
        UI_GUM=false
        return 0
    fi

    echo "" >&2
    echo "⚠️  'gum' is not installed (recommended for the interactive TUI)." >&2
    echo "   'dialog' or 'whiptail' are also supported (apt install dialog / whiptail)." >&2
    if [ -n "$install_cmd" ]; then
        echo "   Detected install command: $install_cmd" >&2
        echo "   1) Install 'gum' now" >&2
        echo "   2) Continue with basic CLI fallback" >&2
        echo "   3) Exit" >&2
        printf "Select [1-3] (default: 2): " >&2
        read -r choice </dev/tty || choice="2"
    else
        echo "   Install guide: https://github.com/charmbracelet/gum#installation" >&2
        echo "   1) Continue with basic CLI fallback" >&2
        echo "   2) Exit" >&2
        printf "Select [1-2] (default: 1): " >&2
        read -r choice </dev/tty || choice="1"
        case "$choice" in
            2) choice="3" ;;
            *) choice="2" ;;
        esac
    fi

    case "$choice" in
        1)
            echo "Installing gum..." >&2
            if bash -c "$install_cmd" && command -v gum >/dev/null 2>&1; then
                _ui_detect
                echo "✅ 'gum' installed successfully." >&2
            else
                echo "❌ Failed to install 'gum'. Continuing with basic CLI fallback." >&2
                PMXWIZ_UI="plain"
                UI_BACKEND=plain
                UI_GUM=false
            fi
            ;;
        3)
            exit 0
            ;;
        *)
            PMXWIZ_UI="plain"
            UI_BACKEND=plain
            UI_GUM=false
            ;;
    esac
}

# Sets MISSING_PACKAGES; returns 1 if anything required is missing.
check_dependencies() {
    local cmds=() cmd
    MISSING_PACKAGES=()
    if [ "$DRY_RUN" = true ]; then
        [ "$JSON_OUTPUT" = true ] && cmds+=(jq)
    elif [ "$OUTPUT_MODE" = "wizard" ]; then
        cmds=(curl jq cloud-localds mkpasswd)
        if [ "$UI_BACKEND" = plain ] && [ "${PMXWIZ_UI:-auto}" = auto ]; then
            prompt_gum_or_fallback
        fi
    elif [ "$DELETE_ONLY_MODE" = true ] || [ "$INFO_MODE" = true ] || [ "$DISCOVER_MODE" = true ]; then
        cmds=(curl jq)
    else
        cmds=(curl jq)
        [ -z "$CICUSTOM_STORAGE" ] && cmds+=(cloud-localds)
    fi
    [ -n "$PASSWORD_FILE" ] && cmds+=(mkpasswd)   # harmless duplicate in wizard
    for cmd in "${cmds[@]}"; do
        command -v "$cmd" &>/dev/null && continue
        case "$cmd" in
            cloud-localds) MISSING_PACKAGES+=(cloud-image-utils) ;;
            mkpasswd) MISSING_PACKAGES+=(whois) ;;
            *) MISSING_PACKAGES+=("$cmd") ;;
        esac
    done
    [ ${#MISSING_PACKAGES[@]} -eq 0 ]
}

# Auto-install missing dependencies
auto_install_dependencies() {
    if [ ${#MISSING_PACKAGES[@]} -eq 0 ]; then
        return 0
    fi

    echo "🔍 Checking dependencies..."
    echo "Missing packages detected: ${MISSING_PACKAGES[*]}"
    echo ""

    # Check if we can install packages (root or sudo access)
    if [[ $EUID -eq 0 ]]; then
        echo "🔧 Installing missing dependencies as root..."
        apt-get update -qq
        apt-get install -y "${MISSING_PACKAGES[@]}"
    elif command -v sudo &> /dev/null; then
        echo "🔧 Installing missing dependencies with sudo..."
        echo "You may be prompted for your password to install required packages."
        sudo apt-get update -qq
        sudo apt-get install -y "${MISSING_PACKAGES[@]}"
    else
        echo "❌ Cannot install dependencies automatically."
        echo "Please install manually as root:"
        echo "apt-get update && apt-get install -y ${MISSING_PACKAGES[*]}"
        return 1
    fi

    # Verify installation
    if ! check_dependencies; then
        echo "❌ Failed to install required packages."
        echo "Please install manually and try again."
        return 1
    fi

    echo "✅ All dependencies installed successfully!"
    return 0
}

# Validation functions (improved to not exit)
validate_mac() {
    if [[ ! "$VMMAC" =~ ^([a-fA-F0-9]{2}:){5}[a-fA-F0-9]{2}$ ]]; then
        echo "Error: Invalid MAC address format."
        return 1
    fi
    return 0
}

validate_number() {
    if ! [[ "$1" =~ ^[0-9]+$ ]]; then
        echo "Error: $2 must be a number."
        return 1
    fi
    return 0
}

validate_positive_number() {
    # Cap at 9 digits so bash arithmetic cannot skip the check (20-digit values overflow `[`).
    if ! [[ "$1" =~ ^[1-9][0-9]{0,8}$ ]]; then
        echo "Error: $2 must be a positive number."
        return 1
    fi
    return 0
}

# Dotted quad, octets 0-255, no leading zeros
validate_ipv4() {
    local octet='(25[0-5]|2[0-4][0-9]|1[0-9][0-9]|[1-9]?[0-9])'
    [[ "$1" =~ ^$octet(\.$octet){3}$ ]]
}

# Eight hex groups, or fewer with one '::'.
# ponytail: no zone index (fe80::1%eth0) and no embedded IPv4 (::ffff:1.2.3.4); extend if a guest config needs them
validate_ipv6() {
    local group='[0-9A-Fa-f]{1,4}'
    [[ "$1" =~ ^($group:){7}$group$ ]] && return 0
    [[ "$1" =~ ^($group(:$group)*)?::($group(:$group)*)?$ ]] || return 1
    local groups
    read -ra groups <<< "${1//:/ }"
    [ ${#groups[@]} -le 7 ]
}

# validate_prefix VALUE MAX
validate_prefix() {
    [[ "$1" =~ ^[0-9]{1,3}$ ]] && [ "$1" -le "$2" ]
}

# Check GitHub for the latest release tag and notes.
# Returns 0 on success, 1 on network/parse error.
# Uses fd 1 for output; callers in --json mode should redirect stdout to fd 3.
check_for_updates() {
    local json_mode="${1:-false}"
    local repo="${PMXWIZ_UPDATE_REPO:-rdeangel/pmx-wizard}"
    local url="${PMXWIZ_UPDATE_URL:-https://api.github.com/repos/${repo}/releases/latest}"
    local current="${PMXWIZ_VERSION#v}"
    local response latest_tag latest html_url body update_available=false

    if ! command -v curl >/dev/null 2>&1 || ! command -v jq >/dev/null 2>&1; then
        echo "Error: curl and jq are required to check for updates." >&2
        return 1
    fi

    if ! response=$(curl -fsSL --connect-timeout 5 --max-time 10 -H "Accept: application/vnd.github+json" "$url" 2>/dev/null); then
        echo "Error: Failed to fetch latest release from GitHub ($url)." >&2
        return 1
    fi

    latest_tag=$(printf '%s' "$response" | jq -r '.tag_name // empty' 2>/dev/null)
    if [ -z "$latest_tag" ]; then
        echo "Error: No release tag found in GitHub response." >&2
        return 1
    fi

    latest="${latest_tag#v}"
    html_url=$(printf '%s' "$response" | jq -r '.html_url // empty' 2>/dev/null)
    body=$(printf '%s' "$response" | jq -r '.body // ""' 2>/dev/null)

    if [ "$latest" != "$current" ]; then
        local highest
        highest=$(printf '%s\n%s\n' "$current" "$latest" | sort -V | tail -n1)
        if [ "$highest" = "$latest" ]; then
            update_available=true
        fi
    fi

    if [ "$json_mode" = true ]; then
        jq -n \
            --arg current "$current" \
            --arg latest "$latest" \
            --arg tag "$latest_tag" \
            --argjson available "$update_available" \
            --arg url "$html_url" \
            --arg notes "$body" \
            '{current_version:$current, latest_version:$latest, latest_tag:$tag, update_available:$available, url:$url, notes:$notes}'
    else
        printf 'Current version: %s\n' "$current"
        printf 'Latest release:  %s\n' "$latest_tag"
        if [ "$update_available" = true ]; then
            printf 'Status:          Update available\n'
        else
            printf 'Status:          Up to date\n'
        fi
        [ -n "$html_url" ] && printf 'URL:             %s\n' "$html_url"
        if [ -n "$body" ]; then
            printf '\nRelease notes:\n%s\n' "$body"
        fi
    fi
}

remove_files_if_exist() {
    for file in "$@"; do
        if [ -e "$file" ]; then
            if [ "$OUTPUT_MODE" = "cli" ]; then
                echo "Removing existing $file"
            fi
            rm -f "$file"
        else
            if [ "$OUTPUT_MODE" = "cli" ]; then
                echo "File $file does not exist, skipping."
            fi
        fi
    done
}

# Validate and sanitize VM name for DNS compliance
# Proxmox requires VM names to be valid DNS names
validate_vm_name() {
    local name="$1"

    # Check if name is empty
    if [ -z "$name" ]; then
        echo "ERROR: VM name cannot be empty"
        return 1
    fi

    # Check length (DNS names should be <= 63 characters)
    if [ ${#name} -gt 63 ]; then
        echo "ERROR: VM name too long (max 63 characters)"
        return 1
    fi

    # Check if name starts/ends with hyphen
    if [[ "$name" =~ ^- ]] || [[ "$name" =~ -$ ]]; then
        echo "ERROR: VM name cannot start or end with hyphen"
        return 1
    fi

    # Check for invalid characters (only alphanumeric and hyphens allowed)
    if [[ ! "$name" =~ ^[a-zA-Z0-9-]+$ ]]; then
        echo "ERROR: VM name contains invalid characters (only letters, numbers, and hyphens allowed)"
        return 1
    fi

    # All checks passed
    return 0
}

# Sanitize VM name to make it DNS compliant
sanitize_vm_name() {
    local name="$1"

    # Convert to lowercase
    name=$(echo "$name" | tr '[:upper:]' '[:lower:]')

    # Replace invalid characters with hyphens
    name=$(echo "$name" | sed 's/[^a-zA-Z0-9-]/-/g')

    # Remove multiple consecutive hyphens
    name=$(echo "$name" | sed 's/--*/-/g')

    # Remove leading/trailing hyphens
    name=$(echo "$name" | sed 's/^-*//;s/-*$//')

    # Truncate to 63 characters if needed
    if [ ${#name} -gt 63 ]; then
        name="${name:0:63}"
        # Remove trailing hyphen if truncation created one
        name=$(echo "$name" | sed 's/-*$//')
    fi

    # Ensure name is not empty after sanitization
    if [ -z "$name" ]; then
        name="vm-$(date +%s)"
    fi

    echo "$name"
}

# Track temporary file created by this run for cleanup on exit
track_temp_file() {
    local file="$1"
    [ -n "$file" ] && CREATED_TEMP_FILES+=("$file")
}

# Untrack and remove temporary file after normal processing
untrack_temp_file() {
    local file="$1"
    local new_list=()
    for f in "${CREATED_TEMP_FILES[@]}"; do
        [ "$f" != "$file" ] && new_list+=("$f")
    done
    CREATED_TEMP_FILES=("${new_list[@]}")
    rm -f "$file" 2>/dev/null
}

# Idempotent temp-file cleanup; safe to run from EXIT trap and explicitly.
cleanup_temp_files() {
    [ "$CLEANUP_DONE" = true ] && return 0
    CLEANUP_DONE=true

    # Scoped cleanup of files created only by this run
    local f
    for f in "${CREATED_TEMP_FILES[@]}"; do
        [ -n "$f" ] && rm -f "$f" 2>/dev/null
    done
    [ -n "$VMID" ] && rm -f "/tmp/cloud-init-${VMID}.iso" 2>/dev/null
    return 0
}

# Cleanup function for proper exit
cleanup_and_exit() {
    local exit_code=${1:-0}
    trap - INT TERM
    cleanup_temp_files
    if [ "$OUTPUT_MODE" = "wizard" ]; then
        clear
        if [ "$exit_code" -eq 0 ]; then
            echo "✅ PMX Wizard for Proxmox exited successfully."
        else
            echo "❌ PMX Wizard for Proxmox exited with error code: $exit_code"
        fi
    elif [ "$exit_code" -ne 0 ]; then
        error_log "Interrupted (exit code $exit_code)"
    fi
    exit "$exit_code"
}

