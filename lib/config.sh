# shellcheck shell=bash
# lib/config.sh — .env, persistence, catalog, args. Sourced by pmx-wizard.sh; not executable on its own.
# Load environment variables from .env file if it exists
load_env_file() {
    local env_file="${1:-.env}"
    local script_dir="$PMXWIZ_SCRIPT_DIR"
    local env_path="$script_dir/$env_file"

    if [ -f "$env_path" ]; then
        echo "Loading environment from: $env_path"

        # Read .env file line by line
        local line_number=0
        while IFS= read -r line || [ -n "$line" ]; do
            ((line_number++))

            # Skip empty lines and comments
            if [[ -z "$line" || "$line" =~ ^[[:space:]]*# ]]; then
                continue
            fi

            # Debug: line numbers and names only, the values may be secrets
            if [[ "${DEBUG:-false}" == "true" ]]; then
                echo "  Processing line $line_number"
            fi

            # Check if line contains a variable assignment
            if [[ "$line" =~ ^[A-Za-z_][A-Za-z0-9_]*=.*$ ]]; then
                # Extract variable name and value
                var_name="${line%%=*}"
                var_value="${line#*=}"

                # PMXWIZ_* paths are fixed by the orchestrator before .env loads; .env cannot redirect them
                if [[ "$var_name" == PMXWIZ_* ]]; then
                    continue
                fi

                # Debug: show extraction
                if [[ "${DEBUG:-false}" == "true" ]]; then
                    echo "    Extracted: $var_name"
                fi

                # Remove quotes if present (only if they wrap the entire value)
                if [[ "$var_value" =~ ^\".*\"$ ]]; then
                    var_value="${var_value%\"}"
                    var_value="${var_value#\"}"
                    if [[ "${DEBUG:-false}" == "true" ]]; then
                        echo "    Removed double quotes"
                    fi
                elif [[ "$var_value" =~ ^\'.*\'$ ]]; then
                    var_value="${var_value%\'}"
                    var_value="${var_value#\'}"
                    if [[ "${DEBUG:-false}" == "true" ]]; then
                        echo "    Removed single quotes"
                    fi
                fi

                # Export the variable
                export "$var_name"="$var_value"

                # Never print secret values. Names containing these, or any PMX_* (except PMXWIZ_*), are redacted.
                if [[ "$var_name" =~ (PASSWORD|SECRET|TOKEN|AUTHKEY|PRIVKEY) ]] \
                    || { [[ "$var_name" == PMX_* ]] && [[ "$var_name" != PMXWIZ_* ]]; }; then
                    echo "  Loaded: $var_name=*** (${#var_value} chars)"
                else
                    echo "  Loaded: $var_name=$var_value"
                fi
            else
                # Debug: show lines that don't match
                if [[ "${DEBUG:-false}" == "true" ]]; then
                    echo "    Line $line_number doesn't match pattern"
                fi
            fi
        done < "$env_path"

        echo "Environment file loaded successfully."
        return 0
    else
        # Silently return if no .env file exists
        return 1
    fi
}

# Validate loaded environment variables
validate_env_config() {
    local issues=()

    # Check for required host
    if [ -z "$PROXMOX_HOST" ]; then
        issues+=("PROXMOX_HOST not set")
    fi

    # Check for authentication method
    if [ -n "$PROXMOX_TOKEN_ID" ] && [ -n "$PROXMOX_TOKEN_SECRET" ]; then
        echo "Environment: Using API token authentication"
    elif [ -n "$PROXMOX_USER" ] && [ -n "$PROXMOX_PASSWORD" ]; then
        echo "Environment: Using username/password authentication"
    else
        issues+=("No authentication configured (need TOKEN_ID+SECRET or USER+PASSWORD)")
    fi

    # Check node name
    if [ -z "$PROXMOX_NODE" ]; then
        echo "Environment: Node name will be auto-detected"
    else
        echo "Environment: Using node '$PROXMOX_NODE'"
    fi

    # Report issues
    if [ ${#issues[@]} -gt 0 ]; then
        echo "Environment issues found:"
        for issue in "${issues[@]}"; do
            echo "  - $issue"
        done
        echo "Consider creating/updating your .env file (see .env.example)"
    fi
}

# Initialize image catalog with default OS image references
init_image_catalog() {
    debug_log "Initializing image catalog"

    local default_header="# Proxmox VM Image Catalog
# This file contains references to cloud-init OS images (NOT the actual images)
# Images are downloaded on-demand to the Proxmox node during VM creation
#
# Format: IMAGE_ID|NAME|OS_FAMILY|VERSION|ARCH|URL|CHECKSUM|DESCRIPTION
# Lines starting with # are comments
#
# CHECKSUM can be:
#   - \"auto\" = automatic verification from official sources
#   - \"sha256:xxxxx\" = specific SHA256 hash for strict verification
#   - \"none\" = skip checksum verification (not recommended)"

    local default_entries="
# Ubuntu Images (LTS releases)
ubuntu-resolute-amd64|Ubuntu 26.04 LTS (Resolute)|ubuntu|26.04|amd64|https://cloud-images.ubuntu.com/resolute/current/resolute-server-cloudimg-amd64.img|auto|Ubuntu 26.04 LTS Server (AMD64) - Latest LTS
ubuntu-resolute-arm64|Ubuntu 26.04 LTS (Resolute)|ubuntu|26.04|arm64|https://cloud-images.ubuntu.com/resolute/current/resolute-server-cloudimg-arm64.img|auto|Ubuntu 26.04 LTS Server (ARM64) - Latest LTS
ubuntu-noble-amd64|Ubuntu 24.04 LTS (Noble)|ubuntu|24.04|amd64|https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img|auto|Ubuntu 24.04 LTS Server (AMD64) - Stable LTS
ubuntu-noble-arm64|Ubuntu 24.04 LTS (Noble)|ubuntu|24.04|arm64|https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-arm64.img|auto|Ubuntu 24.04 LTS Server (ARM64) - Stable LTS
ubuntu-jammy-amd64|Ubuntu 22.04 LTS (Jammy)|ubuntu|22.04|amd64|https://cloud-images.ubuntu.com/jammy/current/jammy-server-cloudimg-amd64.img|auto|Ubuntu 22.04 LTS Server (AMD64) - Previous LTS
ubuntu-jammy-arm64|Ubuntu 22.04 LTS (Jammy)|ubuntu|22.04|arm64|https://cloud-images.ubuntu.com/jammy/current/jammy-server-cloudimg-arm64.img|auto|Ubuntu 22.04 LTS Server (ARM64) - Previous LTS
ubuntu-focal-amd64|Ubuntu 20.04 LTS (Focal)|ubuntu|20.04|amd64|https://cloud-images.ubuntu.com/focal/current/focal-server-cloudimg-amd64.img|auto|Ubuntu 20.04 LTS Server (AMD64) - Legacy LTS

# Debian Images
debian-13-amd64|Debian 13 (Trixie)|debian|13|amd64|https://cloud.debian.org/images/cloud/trixie/latest/debian-13-generic-amd64.qcow2|auto|Debian 13 Trixie (AMD64) - Testing / Next Stable
debian-13-arm64|Debian 13 (Trixie)|debian|13|arm64|https://cloud.debian.org/images/cloud/trixie/latest/debian-13-generic-arm64.qcow2|auto|Debian 13 Trixie (ARM64) - Testing / Next Stable
debian-12-amd64|Debian 12 (Bookworm)|debian|12|amd64|https://cloud.debian.org/images/cloud/bookworm/latest/debian-12-generic-amd64.qcow2|auto|Debian 12 Bookworm (AMD64) - Current Stable
debian-12-arm64|Debian 12 (Bookworm)|debian|12|arm64|https://cloud.debian.org/images/cloud/bookworm/latest/debian-12-generic-arm64.qcow2|auto|Debian 12 Bookworm (ARM64) - Current Stable
debian-11-amd64|Debian 11 (Bullseye)|debian|11|amd64|https://cloud.debian.org/images/cloud/bullseye/latest/debian-11-generic-amd64.qcow2|auto|Debian 11 Bullseye (AMD64) - Previous Stable

# Rocky Linux Images (RHEL-compatible)
rocky-10-amd64|Rocky Linux 10|rocky|10|amd64|https://download.rockylinux.org/pub/rocky/10/images/x86_64/Rocky-10-GenericCloud-Base.latest.x86_64.qcow2|auto|Rocky Linux 10 (AMD64) - RHEL 10 Compatible
rocky-10-arm64|Rocky Linux 10|rocky|10|arm64|https://download.rockylinux.org/pub/rocky/10/images/aarch64/Rocky-10-GenericCloud-Base.latest.aarch64.qcow2|auto|Rocky Linux 10 (ARM64) - RHEL 10 Compatible
rocky-9-amd64|Rocky Linux 9|rocky|9|amd64|https://download.rockylinux.org/pub/rocky/9/images/x86_64/Rocky-9-GenericCloud-Base.latest.x86_64.qcow2|auto|Rocky Linux 9 (AMD64) - RHEL 9 Compatible
rocky-9-arm64|Rocky Linux 9|rocky|9|arm64|https://download.rockylinux.org/pub/rocky/9/images/aarch64/Rocky-9-GenericCloud-Base.latest.aarch64.qcow2|auto|Rocky Linux 9 (ARM64) - RHEL 9 Compatible

# AlmaLinux Images (RHEL-compatible)
alma-10-amd64|AlmaLinux 10|alma|10|amd64|https://repo.almalinux.org/almalinux/10/cloud/x86_64/images/AlmaLinux-10-GenericCloud-latest.x86_64.qcow2|auto|AlmaLinux 10 (AMD64) - RHEL 10 Compatible
alma-10-arm64|AlmaLinux 10|alma|10|arm64|https://repo.almalinux.org/almalinux/10/cloud/aarch64/images/AlmaLinux-10-GenericCloud-latest.aarch64.qcow2|auto|AlmaLinux 10 (ARM64) - RHEL 10 Compatible
alma-9-amd64|AlmaLinux 9|alma|9|amd64|https://repo.almalinux.org/almalinux/9/cloud/x86_64/images/AlmaLinux-9-GenericCloud-latest.x86_64.qcow2|auto|AlmaLinux 9 (AMD64) - RHEL 9 Compatible
alma-9-arm64|AlmaLinux 9|alma|9|arm64|https://repo.almalinux.org/almalinux/9/cloud/aarch64/images/AlmaLinux-9-GenericCloud-latest.aarch64.qcow2|auto|AlmaLinux 9 (ARM64) - RHEL 9 Compatible

# CentOS Stream Images
centos-stream-10-amd64|CentOS Stream 10|centos|10|amd64|https://cloud.centos.org/centos/10-stream/x86_64/images/CentOS-Stream-GenericCloud-10-latest.x86_64.qcow2|auto|CentOS Stream 10 (AMD64) - Continuous RHEL 10 Upstream
centos-stream-10-arm64|CentOS Stream 10|centos|10|arm64|https://cloud.centos.org/centos/10-stream/aarch64/images/CentOS-Stream-GenericCloud-10-latest.aarch64.qcow2|auto|CentOS Stream 10 (ARM64) - Continuous RHEL 10 Upstream
centos-stream-9-amd64|CentOS Stream 9|centos|9|amd64|https://cloud.centos.org/centos/9-stream/x86_64/images/CentOS-Stream-GenericCloud-9-latest.x86_64.qcow2|auto|CentOS Stream 9 (AMD64) - Continuous RHEL 9 Upstream
centos-stream-9-arm64|CentOS Stream 9|centos|9|arm64|https://cloud.centos.org/centos/9-stream/aarch64/images/CentOS-Stream-GenericCloud-9-latest.aarch64.qcow2|auto|CentOS Stream 9 (ARM64) - Continuous RHEL 9 Upstream

# Fedora Images
fedora-42-amd64|Fedora 42|fedora|42|amd64|https://download.fedoraproject.org/pub/fedora/linux/releases/42/Cloud/x86_64/images/Fedora-Cloud-Base-Generic-42-1.1.x86_64.qcow2|auto|Fedora 42 Cloud Base (AMD64) - Latest Release
fedora-42-arm64|Fedora 42|fedora|42|arm64|https://download.fedoraproject.org/pub/fedora/linux/releases/42/Cloud/aarch64/images/Fedora-Cloud-Base-Generic-42-1.1.aarch64.qcow2|auto|Fedora 42 Cloud Base (ARM64) - Latest Release
fedora-41-amd64|Fedora 41|fedora|41|amd64|https://download.fedoraproject.org/pub/fedora/linux/releases/41/Cloud/x86_64/images/Fedora-Cloud-Base-Generic-41-1.4.x86_64.qcow2|auto|Fedora 41 Cloud Base (AMD64) - Stable Release
fedora-41-arm64|Fedora 41|fedora|41|arm64|https://download.fedoraproject.org/pub/fedora/linux/releases/41/Cloud/aarch64/images/Fedora-Cloud-Base-Generic-41-1.4.aarch64.qcow2|auto|Fedora 41 Cloud Base (ARM64) - Stable Release
fedora-40-amd64|Fedora 40|fedora|40|amd64|https://download.fedoraproject.org/pub/fedora/linux/releases/40/Cloud/x86_64/images/Fedora-Cloud-Base-Generic.x86_64-40-1.14.qcow2|auto|Fedora 40 Cloud Base (AMD64) - Previous Stable
fedora-40-arm64|Fedora 40|fedora|40|arm64|https://download.fedoraproject.org/pub/fedora/linux/releases/40/Cloud/aarch64/images/Fedora-Cloud-Base-Generic.aarch64-40-1.14.qcow2|auto|Fedora 40 Cloud Base (ARM64) - Previous Stable

# openSUSE Images
opensuse-leap-15.6-amd64|openSUSE Leap 15.6|opensuse|15.6|amd64|https://download.opensuse.org/distribution/leap/15.6/appliances/openSUSE-Leap-15.6-Minimal-VM.x86_64-Cloud.qcow2|auto|openSUSE Leap 15.6 (AMD64) - Regular Stable
opensuse-tumbleweed-amd64|openSUSE Tumbleweed|opensuse|rolling|amd64|https://download.opensuse.org/tumbleweed/appliances/openSUSE-Tumbleweed-Minimal-VM.x86_64-Cloud.qcow2|auto|openSUSE Tumbleweed (AMD64) - Rolling Release

# Arch Linux Images
archlinux-rolling-amd64|Arch Linux|arch|rolling|amd64|https://geo.mirror.pkgbuild.com/images/latest/Arch-Linux-x86_64-cloudimg.qcow2|auto|Arch Linux (AMD64) - Rolling Release

# Amazon Linux Images
amazonlinux-2023-amd64|Amazon Linux 2023|amazon|2023|amd64|https://cdn.amazonlinux.com/al2023/os-images/latest/kvm/al2023-kvm-2023.12.20261016.0-kernel-6.1-x86_64.xfs.gpt.qcow2|auto|Amazon Linux 2023 (AMD64) - Cloud Optimized

# Alpine Linux Images (Minimal)
alpine-3.22-amd64|Alpine Linux 3.22|alpine|3.22|amd64|https://dl-cdn.alpinelinux.org/alpine/v3.22/releases/cloud/generic_alpine-3.22.1-x86_64-uefi-tiny-r0.qcow2|auto|Alpine Linux 3.22 (AMD64) - Minimal Footprint
alpine-3.22-arm64|Alpine Linux 3.22|alpine|3.22|arm64|https://dl-cdn.alpinelinux.org/alpine/v3.22/releases/cloud/generic_alpine-3.22.1-aarch64-uefi-tiny-r0.qcow2|auto|Alpine Linux 3.22 (ARM64) - Minimal Footprint"

    # Create default catalog if it doesn't exist
    if [ ! -f "$IMAGE_CATALOG_FILE" ]; then
        debug_log "Creating default image catalog at: $IMAGE_CATALOG_FILE"
        printf "%s\n%s\n" "$default_header" "$default_entries" > "$IMAGE_CATALOG_FILE"
        debug_log "Created default image catalog with popular OS images"
    else
        debug_log "Image catalog already exists at: $IMAGE_CATALOG_FILE"
        # Sync any missing default entries into existing catalog
        local updated_existing=false
        while IFS= read -r line; do
            [[ "$line" =~ ^[[:space:]]*# ]] && continue
            [[ -z "$line" ]] && continue
            local entry_id="${line%%|*}"
            entry_id=$(echo "$entry_id" | xargs)
            if [ -n "$entry_id" ] && ! grep -q "^[[:space:]]*${entry_id}|" "$IMAGE_CATALOG_FILE" 2>/dev/null; then
                debug_log "Syncing new default image into catalog: $entry_id"
                echo "$line" >> "$IMAGE_CATALOG_FILE"
                updated_existing=true
            fi
        done <<< "$default_entries"
        [ "$updated_existing" = true ] && debug_log "Synced new default images into existing catalog file"
    fi

    # Create custom images file if it doesn't exist
    if [ ! -f "$CUSTOM_IMAGES_FILE" ]; then
        debug_log "Creating custom images file at: $CUSTOM_IMAGES_FILE"
        cat > "$CUSTOM_IMAGES_FILE" << 'EOF'
# Custom Image References
# Add your custom OS image references here using the same format as catalog.conf
# These images are NOT downloaded in advance - only metadata is stored here
#
# Format: IMAGE_ID|NAME|OS_FAMILY|VERSION|ARCH|URL|CHECKSUM|DESCRIPTION
#
# Example entries:
# custom-ubuntu-hardened|Ubuntu 24.04 Hardened|ubuntu|24.04|amd64|https://my-server.com/images/ubuntu-hardened.img|sha256:abc123...|Custom hardened Ubuntu with CIS benchmarks
# custom-app-server|App Server Base|ubuntu|24.04|amd64|https://my-org.com/images/app-server.qcow2|auto|Ubuntu with pre-installed application stack
# custom-kernel-optimized|Optimized Kernel|debian|12|amd64|https://my-org.com/images/debian-optimized.qcow2|none|Debian with custom optimized kernel

EOF
        debug_log "Created custom images file"
    else
        debug_log "Custom images file already exists at: $CUSTOM_IMAGES_FILE"
    fi

    return 0
}

# Load image catalog into memory
# Usage: load_image_catalog <catalog_file> [filter_arch] [filter_os]
# Returns: Populates IMAGE_CATALOG_IDS array and IMAGE_CATALOG_DATA associative array
load_image_catalog() {
    local catalog_file="$1"
    local filter_arch="${2:-}"
    local filter_os="${3:-}"

    debug_log "Loading image catalog from: $catalog_file (arch filter: ${filter_arch:-none}, os filter: ${filter_os:-none})"

    # Check if file exists
    if [ ! -f "$catalog_file" ]; then
        debug_log "Catalog file not found: $catalog_file"
        return 1
    fi

    local loaded_count=0

    # Read catalog file line by line
    while IFS='|' read -r id name os_family version arch url checksum description; do
        # Skip comments and empty lines
        [[ "$id" =~ ^[[:space:]]*#.*$ ]] && continue
        [[ -z "$id" ]] && continue

        # Trim whitespace from id
        id=$(echo "$id" | xargs)

        # Apply architecture filter
        if [ -n "$filter_arch" ] && [ "$arch" != "$filter_arch" ]; then
            debug_log "Skipping image $id: architecture $arch doesn't match filter $filter_arch"
            continue
        fi

        # Apply OS family filter
        if [ -n "$filter_os" ] && [ "$os_family" != "$filter_os" ]; then
            debug_log "Skipping image $id: OS family $os_family doesn't match filter $filter_os"
            continue
        fi

        # Store image data in associative array
        IMAGE_CATALOG_IDS+=("$id")
        IMAGE_CATALOG_DATA["${id}_name"]="$name"
        IMAGE_CATALOG_DATA["${id}_os_family"]="$os_family"
        IMAGE_CATALOG_DATA["${id}_version"]="$version"
        IMAGE_CATALOG_DATA["${id}_arch"]="$arch"
        IMAGE_CATALOG_DATA["${id}_url"]="$url"
        IMAGE_CATALOG_DATA["${id}_checksum"]="$checksum"
        IMAGE_CATALOG_DATA["${id}_description"]="$description"

        ((loaded_count++))
        debug_log "Loaded image: $id ($name)"
    done < "$catalog_file"

    debug_log "Loaded $loaded_count images from catalog"
    return 0
}

# Get image details by ID and set global variables
# Usage: get_image_by_id <image_id>
# Returns: 0 on success, 1 if image not found
get_image_by_id() {
    local image_id="$1"

    debug_log "Getting image by ID: $image_id"

    # Check if image exists in catalog
    if [ -z "${IMAGE_CATALOG_DATA[${image_id}_name]}" ]; then
        debug_log "Image not found in catalog: $image_id"
        return 1
    fi

    # Set global variables for selected image
    SELECTED_IMAGE_ID="$image_id"
    SELECTED_IMAGE_NAME="${IMAGE_CATALOG_DATA[${image_id}_name]}"
    SELECTED_IMAGE_OS="${IMAGE_CATALOG_DATA[${image_id}_os_family]}"
    SELECTED_IMAGE_VERSION="${IMAGE_CATALOG_DATA[${image_id}_version]}"
    SELECTED_IMAGE_ARCH="${IMAGE_CATALOG_DATA[${image_id}_arch]}"
    VMCLOUDINITURL="${IMAGE_CATALOG_DATA[${image_id}_url]}"
    SELECTED_IMAGE_CHECKSUM="${IMAGE_CATALOG_DATA[${image_id}_checksum]}"
    SELECTED_IMAGE_DESCRIPTION="${IMAGE_CATALOG_DATA[${image_id}_description]}"

    debug_log "Selected image: $SELECTED_IMAGE_NAME (ID: $image_id, URL: $VMCLOUDINITURL)"
    return 0
}

# Filter and load images by architecture and OS family
# Usage: filter_images_by_criteria [arch] [os_family]
# Returns: Populates IMAGE_CATALOG_IDS and IMAGE_CATALOG_DATA
filter_images_by_criteria() {
    local filter_arch="${1:-}"
    local filter_os="${2:-}"

    debug_log "Filtering images by criteria: arch=${filter_arch:-any}, os=${filter_os:-any}"

    # Clear existing catalog data
    IMAGE_CATALOG_IDS=()
    IMAGE_CATALOG_DATA=()

    # Load default catalog with filters
    if [ -f "$IMAGE_CATALOG_FILE" ]; then
        load_image_catalog "$IMAGE_CATALOG_FILE" "$filter_arch" "$filter_os"
    fi

    # Also load custom images with same filters
    if [ -f "$CUSTOM_IMAGES_FILE" ]; then
        load_image_catalog "$CUSTOM_IMAGES_FILE" "$filter_arch" "$filter_os"
    fi

    debug_log "Total images after filtering: ${#IMAGE_CATALOG_IDS[@]}"
    return 0
}

# Create environment configuration file
create_env_config() {
    local config_file="$HOME/.proxmox-env"
    local create_file=false

    if [ -f "$config_file" ]; then
        if ui_confirm "Configuration File Exists" \
                      "Environment configuration file already exists:\n$config_file\n\nDo you want to overwrite it?"; then
            create_file=true
        fi
    else
        if ui_confirm "Create Environment Configuration" \
                      "Create environment configuration file?\n\nThis will create: $config_file\nWith your Proxmox connection settings."; then
            create_file=true
        fi
    fi

    if [ "$create_file" = true ]; then
        (
        umask 077
        cat > "$config_file" << EOF
#!/bin/bash
# Proxmox VM Wizard Environment Configuration
# Source this file to set up your environment: source ~/.proxmox-env

# Proxmox Host Configuration
export PROXMOX_HOST="${PROXMOX_HOST:-localhost}"
export PROXMOX_NODE="${PROXMOX_NODE:-}"

# API Token Authentication (Recommended)
export PROXMOX_TOKEN_ID="${PROXMOX_TOKEN_ID:-}"
export PROXMOX_TOKEN_SECRET="${PROXMOX_TOKEN_SECRET:-}"

# Username/Password Authentication (Alternative)
export PROXMOX_USER="${PROXMOX_USER:-}"
export PROXMOX_PASSWORD="${PROXMOX_PASSWORD:-}"

# Additional Configuration
export PROXMOX_VERIFY_TLS="${PROXMOX_VERIFY_TLS:-false}"
export PROXMOX_TIMEOUT="${PROXMOX_TIMEOUT:-10}"

# Usage Instructions:
# 1. Edit this file with your actual values
# 2. Source it: source ~/.proxmox-env
# 3. Run the wizard: ./pmx-wizard.sh
EOF
        )
        chmod 600 "$config_file"

        ui_msg "Configuration File Created" \
               "✅ Environment configuration file created!\n\nFile: $config_file\n\nNext steps:\n1. Edit the file with your actual values\n2. Source it: source ~/.proxmox-env\n3. Restart the wizard\n\nThe file has been created with secure permissions (600)."
    fi
}

# Save configuration to file with timestamp
save_config() {
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    local show_dialog="${1:-true}"  # Optional parameter to control dialog display

    secure_truncate "$CONFIG_FILE"
    (
    umask 077
    cat > "$CONFIG_FILE" << EOF
# Proxmox VM Configuration
# Created: $timestamp
# Version: 1.0.0

# Basic VM Configuration
VMID="$VMID"
VMNAME="$VMNAME"
VMMAC="$VMMAC"
VMCLOUDINITURL="$VMCLOUDINITURL"
VMCLOUDINITIMAGE="$VMCLOUDINITIMAGE"
RAM="$RAM"
CPUCORES="$CPUCORES"
STORAGE="$STORAGE"
DISK_SIZE="$DISK_SIZE"
ARCH="$ARCH"
PACKAGES_URL="$PACKAGES_URL"
FORCE_DOWNLOAD="$FORCE_DOWNLOAD"

# Network Configuration
BRIDGE="$BRIDGE"
NETWORK_TYPE="$NETWORK_TYPE"
DNS_SEARCH="$DNS_SEARCH"
MTU="$MTU"
VLAN_TAG="$VLAN_TAG"
VLAN_MODE="$VLAN_MODE"
ADDITIONAL_INTERFACES="$ADDITIONAL_INTERFACES"

# IPv4 Configuration
IPV4_ADDRESS="$IPV4_ADDRESS"
IPV4_PREFIX="$IPV4_PREFIX"
IPV4_GATEWAY="$IPV4_GATEWAY"
IPV4_DNS1="$IPV4_DNS1"
IPV4_DNS2="$IPV4_DNS2"
IPV4_ADDRESS_OVERRIDE="$IPV4_ADDRESS_OVERRIDE"
IPV4_PREFIX_OVERRIDE="$IPV4_PREFIX_OVERRIDE"

# IPv6 Configuration
IPV6_ENABLED="$IPV6_ENABLED"
IPV6_ADDRESS="$IPV6_ADDRESS"
IPV6_PREFIX="$IPV6_PREFIX"
IPV6_GATEWAY="$IPV6_GATEWAY"
IPV6_DNS1="$IPV6_DNS1"
IPV6_DNS2="$IPV6_DNS2"

# Network Template Configuration
NETWORK_CONFIG_MODE="$NETWORK_CONFIG_MODE"
NETWORK_TEMPLATE_NAME="$NETWORK_TEMPLATE_NAME"
NETWORK_TEMPLATE_TYPE="$NETWORK_TEMPLATE_TYPE"
NETWORK_TEMPLATE_FILE="$NETWORK_TEMPLATE_FILE"

# User Configuration
USERNAME="$USERNAME"
PASSWORD_HASH=$(quote_password_hash "$PASSWORD_HASH")
SSH_KEY="$SSH_KEY"

# Cloud-Init Configuration
CLOUDINIT_TEMPLATE="$CLOUDINIT_TEMPLATE"

# Execution Configuration
TARGET_NODE="$TARGET_NODE"
EXECUTION_MODE="$EXECUTION_MODE"

# VM Startup Configuration
AUTO_START_VM="$AUTO_START_VM"

# Template and Batch Settings
TEMPLATE_MODE="$TEMPLATE_MODE"
BATCH_MODE="$BATCH_MODE"
EOF
    )
    local save_rc=$?
    chmod 600 "$CONFIG_FILE" 2>/dev/null

    if [ "$save_rc" -eq 0 ]; then
        debug_log "Configuration saved successfully to $CONFIG_FILE"
        if [ "$show_dialog" = "true" ]; then
            ui_msg "Configuration Saved" \
                   "Configuration saved successfully to:\n$CONFIG_FILE\n\nTimestamp: $timestamp"
        fi
        return 0
    else
        debug_log "ERROR: Failed to save configuration to $CONFIG_FILE"
        if [ "$show_dialog" = "true" ]; then
            ui_msg "Save Error" \
                   "Failed to save configuration to:\n$CONFIG_FILE\n\nPlease check permissions."
        fi
        return 1
    fi
}

# Save configuration as a template
save_as_template() {
    local template_name="$1"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')

    # If no template name provided, prompt for it
    if [[ -z "$template_name" ]]; then
        if ! template_name=$(ui_input "Save as Template" "Enter template name:") || [ -z "$template_name" ]; then
            return 1
        fi
    fi

    # Sanitize template name (remove spaces, special chars)
    template_name=$(echo "$template_name" | tr ' ' '_' | tr -cd '[:alnum:]_-')

    if [[ -z "$template_name" ]]; then
        ui_msg "Error" "Invalid template name."
        return 1
    fi

    local template_file="$TEMPLATE_DIR/${template_name}.conf"

    # Save template with same format as save_config
    secure_truncate "$template_file"
    (
    umask 077
    cat > "$template_file" << EOF
# Proxmox VM Template: $template_name
# Created: $timestamp
# Version: 1.0.0

# Basic VM Configuration
VMID="$VMID"
VMNAME="$VMNAME"
VMMAC="$VMMAC"
VMCLOUDINITURL="$VMCLOUDINITURL"
VMCLOUDINITIMAGE="$VMCLOUDINITIMAGE"
RAM="$RAM"
CPUCORES="$CPUCORES"
STORAGE="$STORAGE"
DISK_SIZE="$DISK_SIZE"
ARCH="$ARCH"
PACKAGES_URL="$PACKAGES_URL"
FORCE_DOWNLOAD="$FORCE_DOWNLOAD"

# Network Configuration
BRIDGE="$BRIDGE"
NETWORK_TYPE="$NETWORK_TYPE"
DNS_SEARCH="$DNS_SEARCH"
MTU="$MTU"
VLAN_TAG="$VLAN_TAG"
VLAN_MODE="$VLAN_MODE"
VMMAC="$VMMAC"
ADDITIONAL_INTERFACES="$ADDITIONAL_INTERFACES"

# IPv4 Configuration
IPV4_ADDRESS="$IPV4_ADDRESS"
IPV4_PREFIX="$IPV4_PREFIX"
IPV4_GATEWAY="$IPV4_GATEWAY"
IPV4_DNS1="$IPV4_DNS1"
IPV4_DNS2="$IPV4_DNS2"

# IPv6 Configuration
IPV6_ENABLED="$IPV6_ENABLED"
IPV6_ADDRESS="$IPV6_ADDRESS"
IPV6_PREFIX="$IPV6_PREFIX"
IPV6_GATEWAY="$IPV6_GATEWAY"
IPV6_DNS1="$IPV6_DNS1"
IPV6_DNS2="$IPV6_DNS2"

# Template Override Flags
IPV4_ADDRESS_OVERRIDE="$IPV4_ADDRESS_OVERRIDE"
IPV4_PREFIX_OVERRIDE="$IPV4_PREFIX_OVERRIDE"

# Network Template Configuration
NETWORK_CONFIG_MODE="$NETWORK_CONFIG_MODE"
NETWORK_TEMPLATE_NAME="$NETWORK_TEMPLATE_NAME"
NETWORK_TEMPLATE_TYPE="$NETWORK_TEMPLATE_TYPE"
NETWORK_TEMPLATE_FILE="$NETWORK_TEMPLATE_FILE"

# User Configuration
USERNAME="$USERNAME"
PASSWORD_HASH=$(quote_password_hash "$PASSWORD_HASH")
SSH_KEY="$SSH_KEY"

# Cloud-Init Configuration
CLOUDINIT_TEMPLATE="$CLOUDINIT_TEMPLATE"

# Execution Configuration
TARGET_NODE="$TARGET_NODE"
EXECUTION_MODE="$EXECUTION_MODE"

# VM Startup Configuration
AUTO_START_VM="$AUTO_START_VM"

# Template and Batch Settings
TEMPLATE_MODE="$TEMPLATE_MODE"
BATCH_MODE="$BATCH_MODE"
EOF
    )
    local save_rc=$?
    chmod 600 "$template_file" 2>/dev/null

    if [ "$save_rc" -eq 0 ]; then
        debug_log "Template saved successfully to $template_file"
        return 0
    else
        debug_log "ERROR: Failed to save template to $template_file"
        ui_msg "Save Error" \
               "Failed to save template to:\n$template_file\n\nPlease check permissions."
        return 1
    fi
}

_is_config_var() {
    local n="$1" v
    for v in "${PMXWIZ_CONFIG_VARS[@]}"; do
        [[ "$v" == "$n" ]] && return 0
    done
    return 1
}

# Strip quoting our writers produce (NAME="...", NAME='', NAME=\$6\$...). Never evaluates the text.
unquote_config_value() {
    local v="$1" out="" i=0 c
    v="${v%$'\r'}"
    if [[ "$v" == \"*\" ]]; then
        printf '%s' "${v:1:${#v}-2}"
        return 0
    fi
    if [[ "$v" == \'\' ]]; then
        printf ''
        return 0
    fi
    if [[ "$v" == \'*\' ]]; then
        printf '%s' "${v:1:${#v}-2}"
        return 0
    fi
    if [[ "$v" == \$\'*\' ]]; then
        v="${v:2:${#v}-3}"
        v="${v//\\\'/\'}"
        v="${v//\\n/$'\n'}"
        v="${v//\\t/$'\t'}"
        v="${v//\\r/$'\r'}"
        v="${v//\\\\/\\}"
        printf '%s' "$v"
        return 0
    fi
    while (( i < ${#v} )); do
        c="${v:i:1}"
        if [[ "$c" == '\' ]] && (( i + 1 < ${#v} )); then
            out+="${v:i+1:1}"
            ((i += 2))
        else
            out+="$c"
            ((i++))
        fi
    done
    printf '%s' "$out"
}

# Read NAME=value lines from a saved config or template. Assigns only PMXWIZ_CONFIG_VARS.
# Multi-line values are rejected except SSH_KEY (which the caller must still validate).
load_kv_config() {
    local file="$1"
    local line name value collecting="" buf="" decoded
    [[ -f "$file" ]] || return 1

    while IFS= read -r line || [[ -n "$line" ]]; do
        line="${line%$'\r'}"
        if [[ -n "$collecting" ]]; then
            buf+=$'\n'"$line"
            if [[ "$line" == *\" && "$line" != *\\ ]]; then
                decoded=$(unquote_config_value "$buf")
                if [[ "$collecting" != SSH_KEY && "$decoded" == *$'\n'* ]]; then
                    error_log "Multi-line value not allowed for $collecting in $file"
                else
                    printf -v "$collecting" '%s' "$decoded"
                fi
                collecting=""
                buf=""
            fi
            continue
        fi
        [[ -z "$line" || "$line" =~ ^[[:space:]]*# ]] && continue
        if [[ "$line" =~ ^([A-Za-z_][A-Za-z0-9_]*)=(.*)$ ]]; then
            name="${BASH_REMATCH[1]}"
            value="${BASH_REMATCH[2]}"
            _is_config_var "$name" || continue
            if [[ "$value" == \"* && "$value" != \"*\" ]]; then
                collecting="$name"
                buf="$value"
                continue
            fi
            decoded=$(unquote_config_value "$value")
            if [[ "$name" != SSH_KEY && "$decoded" == *$'\n'* ]]; then
                error_log "Multi-line value not allowed for $name in $file"
                continue
            fi
            printf -v "$name" '%s' "$decoded"
        fi
    done < "$file"

    if [[ -n "$collecting" ]]; then
        error_log "Unterminated quoted value for $collecting in $file"
        return 1
    fi

    if [[ "$PASSWORD_HASH" == "(unchanged)" ]] \
        || [[ -n "${DEFAULT_PASSWORD_HASH:-}" && "$PASSWORD_HASH" == "$DEFAULT_PASSWORD_HASH" ]]; then
        PASSWORD_HASH=""
    fi
    return 0
}

# Load configuration from file
load_config() {
    if [[ -f "$CONFIG_FILE" ]]; then
        load_kv_config "$CONFIG_FILE" || return 1

        # Discard any invalid/private SSH_KEY from older saved configs
        if [[ -n "$SSH_KEY" ]] && ! validate_ssh_public_key "$SSH_KEY"; then
            warn_log "SSH key in saved config is not a public key: $CONFIG_FILE (cleared)"
            SSH_KEY=""
        fi

        debug_log "Config loaded successfully"

        # Ensure AUTO_START_VM has a value (for backward compatibility with old configs)
        if [[ -z "$AUTO_START_VM" ]]; then
            AUTO_START_VM="$DEFAULT_AUTO_START_VM"
            debug_log "Config loaded without AUTO_START_VM, using default: $AUTO_START_VM"
        else
            debug_log "Config loaded with AUTO_START_VM=$AUTO_START_VM"
        fi

        # Show loaded configuration summary
        local config_summary="Configuration loaded successfully!\n\n"
        config_summary+="VM ID: $VMID\n"
        config_summary+="VM Name: $VMNAME\n"
        config_summary+="Architecture: $ARCH\n"
        config_summary+="RAM: ${RAM}MB\n"
        config_summary+="CPU Cores: $CPUCORES\n"
        config_summary+="Storage: $STORAGE\n"

        ui_msg "Configuration Loaded" \
               "$config_summary\nYou can modify these settings in the wizard."
        return 0
    else
        ui_msg "No Configuration Found" \
               "No saved configuration found at:\n$CONFIG_FILE\n\nStarting with default values."
        return 1
    fi
}

# Validate configuration completeness
validate_configuration() {
    local errors=()

    [[ -z "$VMID" ]] && errors+=("VM ID is required")
    [[ -z "$VMNAME" ]] && errors+=("VM Name is required")
    [[ -z "$ARCH" ]] && errors+=("Architecture is required")
    [[ -z "$RAM" ]] && errors+=("RAM is required")
    [[ -z "$CPUCORES" ]] && errors+=("CPU Cores is required")
    [[ -z "$STORAGE" ]] && errors+=("Storage is required")
    if [[ -z "$DISK_SIZE" ]]; then
        errors+=("Disk Size is required")
    elif ! validate_positive_number "$DISK_SIZE" "Disk size" >/dev/null; then
        errors+=("Disk size '$DISK_SIZE' is invalid (positive integer, in GB)")
    fi
    [[ -z "$BRIDGE" ]] && errors+=("Network Bridge is required")
    [[ -z "$USERNAME" ]] && errors+=("Username is required")
    if [[ -n "$USERNAME" ]] && ! [[ "$USERNAME" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]]; then
        errors+=("Username '$USERNAME' is invalid (lowercase letters, digits, '_' or '-'; max 32 chars)")
    fi
    # A name that already exists as a group/user in Ubuntu/Debian cloud images makes cloud-init's useradd fail
    # ("group admin exists"): no user, no SSH login, cloud-final.service fails. 'admin' is gid 110 on Ubuntu 24.04.
    # ponytail: fixed list of common image names, not the image's real /etc/group (unknown before boot)
    case " admin adm root daemon bin sys sync games man lp mail news uucp proxy www-data backup list irc nobody \
nogroup sudo staff users operator syslog sshd lxd docker messagebus polkitd tss " in
        *" $USERNAME "*) errors+=("Username '$USERNAME' already exists in Ubuntu/Debian cloud images, cloud-init \
cannot create it; pick another name (e.g. 'sysadmin', 'ops')") ;;
    esac
    [[ -z "$VMCLOUDINITURL" ]] && errors+=("Cloud Image URL is required")

    case "$NETWORK_TYPE" in
        dhcp|static|advanced_template) ;;
        *) errors+=("Network type '$NETWORK_TYPE' is invalid (dhcp or static)") ;;
    esac
    if [[ "$NETWORK_TYPE" == "static" && -z "$IPV4_ADDRESS" ]]; then
        errors+=("IPv4 address is required for static network type")
    fi

    # Checked whenever set, even with DHCP: the values are also reported in the --json result
    [[ -n "$IPV4_ADDRESS" ]] && ! validate_ipv4 "$IPV4_ADDRESS" && errors+=("IPv4 address '$IPV4_ADDRESS' is invalid")
    [[ -n "$IPV4_GATEWAY" ]] && ! validate_ipv4 "$IPV4_GATEWAY" && errors+=("IPv4 gateway '$IPV4_GATEWAY' is invalid")
    [[ -n "$IPV6_ADDRESS" ]] && ! validate_ipv6 "$IPV6_ADDRESS" && errors+=("IPv6 address '$IPV6_ADDRESS' is invalid")
    [[ -n "$IPV6_GATEWAY" ]] && ! validate_ipv6 "$IPV6_GATEWAY" && errors+=("IPv6 gateway '$IPV6_GATEWAY' is invalid")
    # Bare prefix only; a leading slash is rejected so advanced-template substitution stays numeric
    [[ -n "$IPV4_PREFIX" ]] && ! validate_prefix "$IPV4_PREFIX" 32 \
        && errors+=("IPv4 prefix '$IPV4_PREFIX' is invalid (0-32, no leading slash)")
    [[ -n "$IPV6_PREFIX" ]] && ! validate_prefix "$IPV6_PREFIX" 128 \
        && errors+=("IPv6 prefix '$IPV6_PREFIX' is invalid (0-128, no leading slash)")
    [[ -n "$IPV4_DNS1" ]] && ! validate_ipv4 "$IPV4_DNS1" && errors+=("IPv4 DNS server '$IPV4_DNS1' is invalid")
    [[ -n "$IPV4_DNS2" ]] && ! validate_ipv4 "$IPV4_DNS2" && errors+=("IPv4 DNS server '$IPV4_DNS2' is invalid")
    [[ -n "$IPV6_DNS1" ]] && ! validate_ipv6 "$IPV6_DNS1" && errors+=("IPv6 DNS server '$IPV6_DNS1' is invalid")
    [[ -n "$IPV6_DNS2" ]] && ! validate_ipv6 "$IPV6_DNS2" && errors+=("IPv6 DNS server '$IPV6_DNS2' is invalid")
    if [[ "$NETWORK_TYPE" == "dhcp" && -n "$IPV6_ADDRESS" ]]; then
        errors+=("IPv6 address is not applied under DHCP; use --network-type static or omit --ipv6-address")
    fi

    if [[ "$PASSWORD_HASH" == "(unchanged)" ]] \
        || [[ -n "${DEFAULT_PASSWORD_HASH:-}" && "$PASSWORD_HASH" == "$DEFAULT_PASSWORD_HASH" ]]; then
        PASSWORD_HASH=""
    fi
    # Check if at least one authentication method is configured
    if [[ -z "$PASSWORD_HASH" ]] && [[ -z "$SSH_KEY" ]]; then
        errors+=("At least one authentication method (password or SSH key) is required")
    fi
    if [[ -n "$PASSWORD_HASH" ]] && ! validate_password_hash "$PASSWORD_HASH"; then
        errors+=("Password hash is invalid")
    fi
    if [[ -n "$SSH_KEY" ]] && ! validate_ssh_public_key "$SSH_KEY"; then
        errors+=("SSH key is not a valid public key")
    fi

    if [ ${#errors[@]} -gt 0 ]; then
        if [ "$OUTPUT_MODE" = "cli" ]; then
            # CLI mode - text output
            {
                echo ""
                echo "❌ Configuration validation failed:"
                echo ""
                for error in "${errors[@]}"; do
                    echo "  • $error"
                done
                echo ""
                echo "Please complete the configuration before proceeding."
                echo ""
            } >&2
        else
            # Wizard mode - ui_msg
            local error_msg="Configuration validation failed:\n\n"
            for error in "${errors[@]}"; do
                error_msg+="• $error\n"
            done
            error_msg+="\nPlease complete the configuration before proceeding."
            ui_msg "Configuration Incomplete" "$error_msg"
        fi
        return 1
    fi

    return 0
}

# Save VM template to file (helper function)
save_vm_template_to_file() {
    local template_name="$1"
    local template_file="$TEMPLATE_DIR/${template_name}.conf"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')

    # Ensure template directory exists
    mkdir -p "$TEMPLATE_DIR"

    # Save comprehensive template
    secure_truncate "$template_file"
    (
    umask 077
    cat > "$template_file" << EOF
# VM Template: $template_name
# Created: $timestamp
# Version: 1.0.0

# Basic VM Configuration
VMID="$VMID"
VMNAME="$VMNAME"
ARCH="$ARCH"

# Hardware Configuration
RAM="$RAM"
CPUCORES="$CPUCORES"
DISK_SIZE="$DISK_SIZE"

# Network Configuration
BRIDGE="$BRIDGE"
NETWORK_TYPE="$NETWORK_TYPE"
DNS_SEARCH="$DNS_SEARCH"
MTU="$MTU"
VLAN_TAG="$VLAN_TAG"
VLAN_MODE="$VLAN_MODE"
VMMAC="$VMMAC"
ADDITIONAL_INTERFACES="$ADDITIONAL_INTERFACES"

# IPv4 Configuration
IPV4_ADDRESS="$IPV4_ADDRESS"
IPV4_PREFIX="$IPV4_PREFIX"
IPV4_GATEWAY="$IPV4_GATEWAY"
IPV4_DNS1="$IPV4_DNS1"
IPV4_DNS2="$IPV4_DNS2"

# IPv6 Configuration
IPV6_ENABLED="$IPV6_ENABLED"
IPV6_ADDRESS="$IPV6_ADDRESS"
IPV6_PREFIX="$IPV6_PREFIX"
IPV6_GATEWAY="$IPV6_GATEWAY"
IPV6_DNS1="$IPV6_DNS1"
IPV6_DNS2="$IPV6_DNS2"

# Template Override Flags
IPV4_ADDRESS_OVERRIDE="$IPV4_ADDRESS_OVERRIDE"
IPV4_PREFIX_OVERRIDE="$IPV4_PREFIX_OVERRIDE"

# Network Template Configuration
NETWORK_CONFIG_MODE="$NETWORK_CONFIG_MODE"
NETWORK_TEMPLATE_NAME="$NETWORK_TEMPLATE_NAME"
NETWORK_TEMPLATE_TYPE="$NETWORK_TEMPLATE_TYPE"
NETWORK_TEMPLATE_FILE="$NETWORK_TEMPLATE_FILE"

# Storage Configuration
STORAGE="$STORAGE"
FORCE_DOWNLOAD="$FORCE_DOWNLOAD"
VMCLOUDINITIMAGE="$VMCLOUDINITIMAGE"

# User Configuration
USERNAME="$USERNAME"
PASSWORD_HASH=$(quote_password_hash "$PASSWORD_HASH")
SSH_KEY="$SSH_KEY"

# Cloud-Init Configuration
CLOUDINIT_TEMPLATE="$CLOUDINIT_TEMPLATE"

# Execution Configuration
TARGET_NODE="$TARGET_NODE"
EXECUTION_MODE="$EXECUTION_MODE"

# Advanced Configuration
PACKAGES_URL="$PACKAGES_URL"

# VM Startup Configuration
AUTO_START_VM="$AUTO_START_VM"
EOF
    )
    chmod 600 "$template_file" 2>/dev/null

    debug_log "Template saved to: $template_file"
    return 0
}

# Parse command-line arguments
parse_arguments() {
    USE_WIZARD=true
    FORCE_DOWNLOAD=false
    NON_INTERACTIVE=false
    QUIET_MODE=false
    VERBOSE_MODE=false
    AUTO_START_VM=false
    NO_START_VM=false
    BATCH_MODE=false
    DELETE_ONLY_MODE=false
    INFO_MODE=false
    DISCOVER_MODE=false
    DRY_RUN=false
    JSON_OUTPUT="${JSON_OUTPUT:-false}"
    SHOW_VERSION=false
    CHECK_UPDATE=false
    PASSWORD_FILE=""
    CICUSTOM_STORAGE=""
    CLI_NETWORK_TYPE_SET=false
    CLI_IPV4_PREFIX_SET=false

    while [[ "$#" -gt 0 ]]; do
        case "$1" in
            # Mode options
            -w|--wizard) USE_WIZARD=true ;;
            --non-interactive) NON_INTERACTIVE=true; USE_WIZARD=false ;;
            --quiet) QUIET_MODE=true ;;
            --verbose) VERBOSE_MODE=true ;;
            --batch) BATCH_MODE=true; USE_WIZARD=false ;;
            --delete-only) DELETE_ONLY_MODE=true; USE_WIZARD=false ;;
            --vm-info) INFO_MODE=true; USE_WIZARD=false ;;
            --discover) DISCOVER_MODE=true; USE_WIZARD=false ;;
            --dry-run) DRY_RUN=true ;;
            --json) JSON_OUTPUT=true ;;
            --version) SHOW_VERSION=true; USE_WIZARD=false ;;
            --check-update) CHECK_UPDATE=true; USE_WIZARD=false ;;
            --tui|--ui) PMXWIZ_UI="$2"; _ui_detect; shift ;;   # --ui: pre-1.x alias
            --theme)
                case "$2" in dark|light) PMXWIZ_THEME="$2" ;; *) echo "Invalid --theme '$2': expected dark or light" >&2; exit 1 ;; esac
                shift
                ;;

            # VM Configuration
            -i|--vmid) VMID="$2"; USE_WIZARD=false; shift ;;
            -n|--name|--vmname) VMNAME="$2"; USE_WIZARD=false; shift ;;
            -m|--mac) VMMAC="$2"; shift ;;
            -c|--cloudimage|--cloud-image) VMCLOUDINITURL="$2"; shift ;;
            --image-id) CLI_IMAGE_ID="$2"; shift ;;
            -r|--ram) RAM="$2"; shift ;;
            -p|--cpucores|--cores) CPUCORES="$2"; shift ;;
            -s|--storage) STORAGE="$2"; shift ;;
            -d|--disk-size) DISK_SIZE="$2"; shift ;;
            -a|--arch) ARCH="$2"; shift ;;

            # Network Configuration
            -b|--bridge) BRIDGE="$2"; shift ;;
            --vlan) VLAN="$2"; shift ;;
            --vlan-mode) VLAN_MODE_ARG="$2"; shift ;;
            --network-type) NETWORK_TYPE="$2"; CLI_NETWORK_TYPE_SET=true; shift ;;

            # IPv4 Configuration
            --ipv4-address)
                IPV4_ADDRESS="$2"
                IPV4_ADDRESS_OVERRIDE="true"
                NETWORK_TYPE="static"
                CLI_NETWORK_TYPE_SET=true
                shift
                ;;
            --ipv4-gateway) IPV4_GATEWAY="$2"; shift ;;
            --ipv4-prefix) IPV4_PREFIX="$2"; IPV4_PREFIX_OVERRIDE="true"; CLI_IPV4_PREFIX_SET=true; shift ;;
            --ipv4-dns)
                # Parse comma-separated DNS servers
                IFS=',' read -ra DNS_ARRAY <<< "$2"
                IPV4_DNS1="${DNS_ARRAY[0]}"
                IPV4_DNS2="${DNS_ARRAY[1]}"
                shift
                ;;
            --dns-search) DNS_SEARCH="$2"; shift ;;
            --mtu) MTU="$2"; shift ;;

            # IPv6 Configuration
            --ipv6-address) IPV6_ADDRESS="$2"; IPV6_ENABLED="true"; shift ;;
            --ipv6-prefix) IPV6_PREFIX="$2"; shift ;;
            --ipv6-gateway) IPV6_GATEWAY="$2"; shift ;;
            --ipv6-dns)
                # Parse comma-separated DNS servers
                IFS=',' read -ra DNS_ARRAY <<< "$2"
                IPV6_DNS1="${DNS_ARRAY[0]}"
                IPV6_DNS2="${DNS_ARRAY[1]}"
                shift
                ;;

            # Network Template Configuration
            --network-template-type) CLI_NETWORK_TEMPLATE_TYPE="$2"; shift ;;
            --network-template-name) CLI_NETWORK_TEMPLATE_NAME="$2"; shift ;;

            # User Configuration
            -u|--username) USERNAME="$2"; shift ;;
            --password-file)
                if [ -n "$PASSWORD_HASH" ]; then
                    error_log "--password-file and --password-hash are mutually exclusive"
                    exit 1
                fi
                PASSWORD_FILE="$2"
                read_password_file "$PASSWORD_FILE" || exit 1
                shift
                ;;
            --password-hash)
                if [ -n "$PASSWORD_FILE" ]; then
                    error_log "--password-file and --password-hash are mutually exclusive"
                    exit 1
                fi
                PASSWORD_HASH="$2"
                # Validate password hash format
                if ! validate_password_hash "$PASSWORD_HASH"; then
                    error_log "Invalid password hash format"
                    error_log "Expected format: \$6\$salt\$hash (SHA-512)"
                    exit 1
                fi
                shift
                ;;
            --ssh-key)
                if ! validate_ssh_public_key "$2"; then
                    error_log "Invalid SSH key: not a public key"
                    exit 1
                fi
                SSH_KEY="${2%$'\n'}"
                SSH_KEY="${SSH_KEY%$'\r'}"
                shift
                ;;
            --ssh-key-file)
                if [ ! -f "$2" ] || [ ! -r "$2" ]; then
                    error_log "SSH key file not found or not readable: $2"
                    exit 1
                fi
                local ssh_key_raw
                if ! ssh_key_raw=$(cat "$2" 2>/dev/null && printf x); then
                    error_log "Could not read SSH key file: $2"
                    exit 1
                fi
                ssh_key_raw="${ssh_key_raw%x}"
                if ! validate_ssh_public_key "$ssh_key_raw"; then
                    error_log "SSH key file is not a public key: $2"
                    exit 1
                fi
                SSH_KEY="${ssh_key_raw%$'\n'}"
                SSH_KEY="${SSH_KEY%$'\r'}"
                shift
                ;;

            # Cloud-Init Configuration
            -U|--packages-url) PACKAGES_URL="$2"; shift ;;
            --cloudinit-template) CLOUDINIT_TEMPLATE_NAME="$2"; shift ;;
            --set)
                # Template variable: --set PMX_NAME=value fills ${PMX_NAME} in cloud-init templates
                if ! [[ "$2" =~ ^PMX_[A-Z0-9_]+= ]]; then
                    echo "Invalid --set '$2': expected PMX_NAME=value (upper case, PMX_ prefix)" >&2
                    exit 1
                fi
                export "${2%%=*}=${2#*=}"
                shift
                ;;
            --cicustom)
                if [ -n "$2" ] && [[ "$2" != -* ]]; then
                    CICUSTOM_STORAGE="$2"
                    shift
                else
                    CICUSTOM_STORAGE="local"
                fi
                if ! [[ "$CICUSTOM_STORAGE" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
                    error_log "Invalid storage name for --cicustom: '$CICUSTOM_STORAGE'"
                    exit 1
                fi
                ;;

            # Template Configuration
            --template) LOAD_TEMPLATE="$2"; shift ;;
            --save-template) SAVE_TEMPLATE_NAME="$2"; shift ;;

            # Execution Configuration
            --execution-mode)
                EXECUTION_MODE="$2"; shift
                warn_log "--execution-mode is deprecated and ignored; all operations use the Proxmox API"
                ;;
            --node)
                TARGET_NODE="$2"
                if ! [[ "$TARGET_NODE" =~ ^[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?$ ]]; then
                    # error_log already echoes ERROR-level lines to stderr (log_message); no bare echo.
                    error_log "Invalid node name for --node: '$TARGET_NODE'"
                    exit 1
                fi
                CLI_NODE_SET="true"  # Flag to indicate node was set via CLI
                shift
                ;;
            --pool)
                PROXMOX_POOL="$2"
                if ! [[ "$PROXMOX_POOL" =~ ^[A-Za-z0-9_][A-Za-z0-9._/-]*$ ]]; then
                    # error_log already echoes ERROR-level lines to stderr (log_message); no bare echo.
                    error_log "Invalid pool name for --pool: '$PROXMOX_POOL'"
                    exit 1
                fi
                shift
                ;;
            --allow-ssh) ALLOW_SSH=1 ;;
            --cicustom-local-path)
                CICUSTOM_LOCAL_PATH="$2"
                if [ ! -d "$CICUSTOM_LOCAL_PATH" ]; then
                    # error_log already echoes ERROR-level lines to stderr (log_message); no bare echo.
                    error_log "--cicustom-local-path is not a directory: '$CICUSTOM_LOCAL_PATH'"
                    exit 1
                fi
                shift
                ;;
            -f|--force-download) FORCE_DOWNLOAD=true ;;
            --auto-start) AUTO_START_VM=true ;;
            --no-start) NO_START_VM=true ;;

            # Debug options (already processed in main(), but need to be recognized here)
            --debug) ;; # Already processed
            --debug-file) ;; # Already processed
            --debug-all) ;; # Already processed
            --debug-status)
                show_debug_status
                exit 0
                ;;

            # Help
            -h|--help)
                show_help
                exit 0
                ;;

            # Unknown
            *)
                echo "Unknown parameter passed: $1" >&2
                show_help >&2
                exit 1
                ;;
        esac
        shift
    done
}

# Apply default values if not set
apply_defaults() {
    if [ -z "$VMCLOUDINITURL" ]; then
        VMCLOUDINITURL="$DEFAULT_VMCLOUDINITURL"
    fi
    if [ -z "$RAM" ]; then
        RAM="$DEFAULT_RAM"
    fi
    if [ -z "$CPUCORES" ]; then
        CPUCORES="$DEFAULT_CPUCORES"
    fi
    if [ -z "$STORAGE" ]; then
        STORAGE="$DEFAULT_STORAGE"
    fi
    if [ -z "$DISK_SIZE" ]; then
        DISK_SIZE="$DEFAULT_DISK_SIZE"
    fi
    if [ -z "$BRIDGE" ]; then
        BRIDGE="$DEFAULT_BRIDGE"
    fi
    if [ -z "$ARCH" ]; then
        ARCH="$DEFAULT_ARCH"
    fi
    if [ -z "$PACKAGES_URL" ]; then
        PACKAGES_URL="$DEFAULT_PACKAGES_URL"
    fi
    if [ -z "$USERNAME" ]; then
        USERNAME="$DEFAULT_USERNAME"
    fi
    # NOTE: PASSWORD_HASH and SSH_KEY are intentionally NOT given default values
    # These are optional security credentials that should remain empty unless explicitly set
    # Applying placeholder defaults would cause the wizard to incorrectly detect them as "configured"
}

