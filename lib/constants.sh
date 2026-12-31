# shellcheck shell=bash
# lib/constants.sh — post-.env global configuration and state. Sourced by pmx-wizard.sh; not executable on its own.

#### SOFTWARE PACKAGE REQUIREMENTS TO RUN THIS SCRIPT ON PROXMOX ####
# sudo apt-get install -y ovmf cloud-image-utils (optional: gum for enhanced TUI)
# sudo apt install whois (contains mkpasswd utility used to generate password sha-512 password hash)
# sudo apt-get install -y cloud-utils #optional not required
#### SOFTWARE PACKAGE REQUIREMENTS TO RUN THIS SCRIPT ON PROXMOX ####

# Configuration file for saving/loading settings
PMXWIZ_VERSION="0.1.0"
# ponytail: one-shot rename migration; delete after 1.0
if [[ -d "$HOME/.pmxcli-wizard" && ! -e "$HOME/.pmx-wizard" ]]; then
    mv "$HOME/.pmxcli-wizard" "$HOME/.pmx-wizard" \
        && echo "Migrated ~/.pmxcli-wizard to ~/.pmx-wizard" >&2
fi
CONFIG_DIR="$HOME/.pmx-wizard"
CONFIG_FILE="$CONFIG_DIR/vm-config.conf"
TEMPLATE_DIR="$CONFIG_DIR/templates"
NETWORK_TEMPLATE_DIR="$CONFIG_DIR/network-templates"
NETWORK_TEMPLATE_SIMPLE_DIR="$NETWORK_TEMPLATE_DIR/simple"
NETWORK_TEMPLATE_ADVANCED_DIR="$NETWORK_TEMPLATE_DIR/advanced"
NETWORK_TEMPLATE_METADATA_DIR="$NETWORK_TEMPLATE_DIR/metadata"
CLOUDINIT_TEMPLATE_DIR="$CONFIG_DIR/cloud-init-templates"
IMAGE_TEMPLATE_DIR="$CONFIG_DIR/image-templates"
BATCH_DIR="$CONFIG_DIR/batch"

# Image catalog files (within image-templates directory)
IMAGE_CATALOG_FILE="$IMAGE_TEMPLATE_DIR/catalog.conf"
CUSTOM_IMAGES_FILE="$IMAGE_TEMPLATE_DIR/custom-images.conf"

# Create config directories if they don't exist
mkdir -p "$CONFIG_DIR" "$TEMPLATE_DIR" "$NETWORK_TEMPLATE_DIR" "$CLOUDINIT_TEMPLATE_DIR" "$IMAGE_TEMPLATE_DIR" "$BATCH_DIR"
chmod 700 "$CONFIG_DIR" 2>/dev/null || true

# Names persist writers write; load_kv_config ignores every other assignment.
PMXWIZ_CONFIG_VARS=(
    VMID VMNAME VMMAC VMCLOUDINITURL VMCLOUDINITIMAGE RAM CPUCORES STORAGE
    DISK_SIZE ARCH PACKAGES_URL FORCE_DOWNLOAD BRIDGE NETWORK_TYPE DNS_SEARCH
    MTU VLAN_TAG VLAN_MODE ADDITIONAL_INTERFACES IPV4_ADDRESS IPV4_PREFIX
    IPV4_GATEWAY IPV4_DNS1 IPV4_DNS2 IPV4_ADDRESS_OVERRIDE IPV4_PREFIX_OVERRIDE
    IPV6_ENABLED IPV6_ADDRESS IPV6_PREFIX IPV6_GATEWAY IPV6_DNS1 IPV6_DNS2
    NETWORK_CONFIG_MODE NETWORK_TEMPLATE_NAME NETWORK_TEMPLATE_TYPE
    NETWORK_TEMPLATE_FILE USERNAME PASSWORD_HASH SSH_KEY CLOUDINIT_TEMPLATE
    TARGET_NODE EXECUTION_MODE AUTO_START_VM TEMPLATE_MODE BATCH_MODE VLAN
)

# Create network template subdirectories
mkdir -p "$NETWORK_TEMPLATE_SIMPLE_DIR" "$NETWORK_TEMPLATE_ADVANCED_DIR" "$NETWORK_TEMPLATE_METADATA_DIR"

# Proxmox API and authentication variables
PROXMOX_HOST="${PROXMOX_HOST:-localhost}"
PROXMOX_USER="${PROXMOX_USER:-}"
PROXMOX_PASSWORD="${PROXMOX_PASSWORD:-}"
PROXMOX_TOKEN_ID="${PROXMOX_TOKEN_ID:-}"
PROXMOX_TOKEN_SECRET="${PROXMOX_TOKEN_SECRET:-}"
PROXMOX_NODE="${PROXMOX_NODE:-}"
PROXMOX_VERIFY_TLS="${PROXMOX_VERIFY_TLS:-false}" # true = verify the API certificate (drops curl -k)
PROXMOX_TIMEOUT="${PROXMOX_TIMEOUT:-10}"          # curl --connect-timeout for API calls, seconds
AUTH_METHOD=""
AUTH_TICKET=""
AUTH_CSRF_TOKEN=""
IS_PROXMOX_NODE=false
HAS_PVE_COMMANDS=false
PROXMOX_POOL="${PROXMOX_POOL:-}"                  # pool= on VM create (decision 6); --pool overrides
ALLOW_SSH="${ALLOW_SSH:-0}"                       # 1 = allow SSH fallback for --cicustom snippets only (Phase 4)
CICUSTOM_LOCAL_PATH="${CICUSTOM_LOCAL_PATH:-}"    # client-side mount of the snippets storage (Phase 4)
MIN_PVE_VERSION="${MIN_PVE_VERSION:-8.4}"         # startup GET /version floor (decision 8, Phase 0 F1)
PVE_VERSION=""                                    # set by check_pve_version
PVE_TASK_TIMEOUT="${PVE_TASK_TIMEOUT:-600}"       # proxmox_wait_task default timeout, seconds
IMPORT_STORAGE="${IMPORT_STORAGE:-}"              # storage for cloud images (import content); empty = auto

# Debug and logging configuration
DEBUG_MODE="${DEBUG:-false}"
VERBOSE_MODE="${VERBOSE:-false}"
LOG_FILE="/tmp/proxmox_wizard_$$.log"

# Default values
DEFAULT_VMCLOUDINITURL="https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img"
DEFAULT_RAM=2048
DEFAULT_CPUCORES=2
DEFAULT_STORAGE="local-zfs"
DEFAULT_DISK_SIZE=20
DEFAULT_BRIDGE="vmbr0"
DEFAULT_ARCH="amd64"
DEFAULT_PACKAGES_URL=""
DEFAULT_USERNAME="user_name"
DEFAULT_PASSWORD_HASH='$6$rounds=4096$saltsalt$hash...'
DEFAULT_AUTO_START_VM="true"

# Global variables for configuration
VMID=""
VMNAME=""
VMMAC=""
VMCLOUDINITURL=""
VMCLOUDINITIMAGE=""
RAM=""
CPUCORES=""
STORAGE=""
DISK_SIZE=""
BRIDGE=""
USERNAME=""
PASSWORD_HASH=""
SSH_KEY=""
ARCH=""
PACKAGES_URL=""
FORCE_DOWNLOAD=false

# Image catalog variables
SELECTED_IMAGE_ID=""
SELECTED_IMAGE_NAME=""
SELECTED_IMAGE_OS=""
SELECTED_IMAGE_VERSION=""
SELECTED_IMAGE_ARCH=""
SELECTED_IMAGE_CHECKSUM=""
SELECTED_IMAGE_DESCRIPTION=""
IMAGE_SELECTION_METHOD=""  # catalog, custom, cached

# Image catalog arrays (associative arrays for bash 4+)
declare -A IMAGE_CATALOG_DATA
declare -a IMAGE_CATALOG_IDS

# Network configuration variables
NETWORK_TYPE="dhcp"  # dhcp or static

# IPv4 configuration variables (unified naming)
IPV4_ADDRESS=""      # IPv4 address (used for both static config and templates)
IPV4_PREFIX="24"     # IPv4 prefix length (default /24)
IPV4_GATEWAY=""      # IPv4 gateway address
IPV4_DNS1=""         # Primary IPv4 DNS server
IPV4_DNS2=""         # Secondary IPv4 DNS server
DNS_SEARCH=""        # DNS search domain
MTU="1500"           # MTU setting, default 1500
VLAN_TAG=""
VLAN_MODE=""         # host | guest (see vlan_mode_effective in network.sh)
ADDITIONAL_INTERFACES=""

# IPv6 configuration variables
IPV6_ENABLED="false"
IPV6_ADDRESS=""
IPV6_PREFIX="64"     # IPv6 prefix length (default /64)
IPV6_GATEWAY=""
IPV6_DNS1=""
IPV6_DNS2=""

# Template override flags
IPV4_ADDRESS_OVERRIDE="false"  # Whether IPv4 address was explicitly set
IPV4_PREFIX_OVERRIDE="false"   # Whether IPv4 prefix was explicitly set

# Network template variables
NETWORK_CONFIG_MODE="manual"      # manual, simple_template, advanced_template
NETWORK_TEMPLATE_NAME=""          # Name of selected template
NETWORK_TEMPLATE_TYPE=""          # simple or advanced
NETWORK_TEMPLATE_FILE=""          # Full path to selected template file (for advanced templates)

# Template and batch variables
TEMPLATE_MODE=false
BATCH_MODE=false
BATCH_FILE=""

# Navigation state variables
CURRENT_STEP=0
WIZARD_STEPS=("welcome" "basic" "hardware" "storage" "network" "user" "review" "create")
STEP_NAMES=("Welcome" "Basic Config" "Hardware" "Storage" "Network" "User Account" "Review" "Create VM")
COMPLETED_STEPS=()
NAVIGATION_HISTORY=()

# Navigation constants
NAV_BACK="🔙 Back"
NAV_EXIT="🚪 Exit"
NAV_MAIN_MENU="🏠 Main Menu"
NAV_SAVE_EXIT="💾 Save & Exit"

# Global array of missing apt packages filled by check_dependencies
MISSING_PACKAGES=()

# NOTE: show_progress() function is now defined in the "OUTPUT MODE DETECTION AND HELPERS" section
# (around line 368) with mode-aware functionality. This old version has been removed.

# Global variable to store the node where a VM was found
VM_FOUND_ON_NODE=""

# Global variable to cache selected target node
CACHED_TARGET_NODE=""

# Helper function to check if VM exists on a specific node
# REMOVED: Duplicate check_vm_exists() function
# The correct implementation is at line ~5972 with multi-node search and multiple API endpoints

CLEANUP_DONE=false
CREATED_TEMP_FILES=()
