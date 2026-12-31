#!/usr/bin/env bash
#
# install.sh — install, update, and verify pmx-wizard from a checkout or GitHub.
#
# Usage:
#   ./install.sh                 Install (setup) into ~/.local/share/pmx-wizard
#   ./install.sh doctor          Check host dependencies and Proxmox connectivity
#   ./install.sh update          Update an existing installation
#   ./install.sh uninstall       Remove the installation, shim, and completion
#
# Options:
#   -y, --yes           Non-interactive: accept defaults, skip prompts
#       --ref REF       Install a specific git ref/tag instead of the latest release
#       --repo URL      Source repository (default: https://github.com/rdeangel/pmx-wizard)
#       --dir PATH      Install directory (default: ~/.local/share/pmx-wizard)
#       --no-skill      Skip linking the pmx-wizard agent skill
#   -h, --help          Show this help

set -euo pipefail

DEFAULT_REPO="https://github.com/rdeangel/pmx-wizard"
REPO="$DEFAULT_REPO"
INSTALL_DIR="${PMXWIZ_INSTALL_DIR:-$HOME/.local/share/pmx-wizard}"
BIN_DIR="$HOME/.local/bin"
COMPLETION_DIR="$HOME/.local/share/bash-completion/completions"
REF=""
ASSUME_YES=false
INSTALL_SKILL="${PMXWIZ_INSTALL_SKILL:-true}"
[ "${PMXWIZ_SKIP_SKILL:-0}" = "1" ] && INSTALL_SKILL=false
COMMAND="setup"

script_name="install.sh"

usage() {
    sed -n '2,17p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
    exit 0
}

log()  { printf '==> %s\n' "$*"; }
warn() { printf 'WARNING: %s\n' "$*" >&2; }
die()  { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

prompt_yes_no() {
    # prompt_yes_no <question> — returns 0 on yes; honors --yes
    local question="$1" answer=""
    if [ "$ASSUME_YES" = true ]; then
        return 0
    fi
    printf '%s [y/N] ' "$question"
    read -r answer
    [ "$answer" = "y" ] || [ "$answer" = "Y" ]
}

parse_args() {
    while [ $# -gt 0 ]; do
        case "$1" in
            setup|doctor|update|uninstall) COMMAND="$1" ;;
            -y|--yes) ASSUME_YES=true ;;
            --ref) REF="${2:?--ref requires a value}"; shift ;;
            --repo) REPO="${2:?--repo requires a value}"; shift ;;
            --dir) INSTALL_DIR="${2:?--dir requires a value}"; shift ;;
            --no-skill) INSTALL_SKILL=false ;;
            -h|--help) usage ;;
            *) die "Unknown option: $1 (see --help)" ;;
        esac
        shift
    done
}

require_cmds() {
    for cmd in curl tar; do
        command -v "$cmd" >/dev/null 2>&1 || die "Missing dependency: $cmd"
    done
}

in_checkout() {
    # True when this script runs from a pmx-wizard source checkout
    [ -f "$(pwd)/pmx-wizard.sh" ] && [ -f "$(pwd)/build.sh" ] && [ -d "$(pwd)/lib" ]
}

fetch_latest_tag() {
    curl -fsSL "https://api.github.com/repos/rdeangel/pmx-wizard/releases/latest" \
        | sed -n 's/.*"tag_name": *"\([^"]*\)".*/\1/p' | head -n1
}

install_from_source() {
    log "Building from current checkout"
    ./build.sh
    mkdir -p "$INSTALL_DIR"
    cp dist/pmx-wizard.sh "$INSTALL_DIR/pmx-wizard.sh"
    chmod +x "$INSTALL_DIR/pmx-wizard.sh"
    if [ -f "pmx-wizard-completion.bash" ]; then
        cp "pmx-wizard-completion.bash" "$INSTALL_DIR/pmx-wizard-completion.bash"
    fi
    if [ -f "skills/pmx-wizard/SKILL.md" ]; then
        mkdir -p "$INSTALL_DIR/skills/pmx-wizard"
        cp "skills/pmx-wizard/SKILL.md" "$INSTALL_DIR/skills/pmx-wizard/SKILL.md"
    fi
    install_support_files
}

install_from_remote() {
    local tag="$REF"
    if [ -z "$tag" ]; then
        log "Resolving latest release"
        tag="$(fetch_latest_tag)"
        [ -n "$tag" ] || die "Could not resolve latest release; pass --ref explicitly"
    fi
    log "Downloading $REPO ($tag)"
    local tmp
    tmp="$(mktemp -d)"
    trap 'rm -rf "${tmp:-}"' EXIT
    curl -fsSL "$REPO/archive/$tag.tar.gz" | tar -xz -C "$tmp"
    local src
    src="$(find "$tmp" -maxdepth 1 -type d -name 'pmx-wizard-*' | head -n1)"
    [ -n "$src" ] || die "Unexpected archive layout"
    mkdir -p "$INSTALL_DIR"
    cp -r "$src"/. "$INSTALL_DIR"/
    ( cd "$INSTALL_DIR" && ./build.sh )
    cp "$INSTALL_DIR/dist/pmx-wizard.sh" "$INSTALL_DIR/pmx-wizard.sh"
    chmod +x "$INSTALL_DIR/pmx-wizard.sh"
    rm -rf "$INSTALL_DIR/dist" "$INSTALL_DIR/internal"
    install_support_files
}

install_agent_skill() {
    [ "$INSTALL_SKILL" = true ] || return 0
    local skill_src="$INSTALL_DIR/skills/pmx-wizard"
    [ -f "$skill_src/SKILL.md" ] || return 0
    local linked=0 agent_root
    for agent_root in "$HOME/.claude" "$HOME/.gemini" "$HOME/.gemini/config" "$HOME/.codex" "$HOME/.agents"; do
        if [ -d "$agent_root" ]; then
            mkdir -p "$agent_root/skills"
            ln -sfn "$skill_src" "$agent_root/skills/pmx-wizard"
            log "Linked agent skill: $agent_root/skills/pmx-wizard"
            linked=1
        fi
    done
    if [ "$linked" -eq 0 ]; then
        log "Agent skill available at $skill_src/SKILL.md"
    fi
}

install_support_files() {
    # PATH shim
    mkdir -p "$BIN_DIR"
    ln -sfn "$INSTALL_DIR/pmx-wizard.sh" "$BIN_DIR/pmx-wizard"
    # Bash completion
    if [ -f "$INSTALL_DIR/pmx-wizard-completion.bash" ]; then
        mkdir -p "$COMPLETION_DIR"
        cp "$INSTALL_DIR/pmx-wizard-completion.bash" "$COMPLETION_DIR/pmx-wizard"
    fi
    install_agent_skill
    log "Installed pmx-wizard to $INSTALL_DIR"
    log "Shim: $BIN_DIR/pmx-wizard (needs $BIN_DIR on PATH)"
}

env_has_secret() {
    # env_has_secret <file> <var> — true when var is set to a non-placeholder value
    local value
    value="$(sed -n "s/^$2=//p" "$1" | head -n1)"
    [ -n "$value" ] && [ "$value" != "your-secret-token-here" ] && [ "$value" != "your-password-here" ]
}

env_upsert() {
    # env_upsert <file> <KEY> <value> — set KEY=value, dropping any existing (or commented placeholder)
    # KEY line first. grep+append instead of sed so values containing /, &, or \ stay literal.
    local file="$1" key="$2" value="$3" tmp
    tmp="$(mktemp)"
    grep -v -e "^${key}=" -e "^# ${key}=" "$file" > "$tmp" || true
    printf '%s=%s\n' "$key" "$value" >> "$tmp"
    mv "$tmp" "$file"
    chmod 600 "$file"
}

configure_env() {
    local env_file="$INSTALL_DIR/.env"
    if [ -f "$env_file" ]; then
        log "Existing $env_file left untouched"
        return 0
    fi
    if ! prompt_yes_no "Create $env_file now?"; then
        log "Skipped. Copy $INSTALL_DIR/.env.example to $env_file later."
        return 0
    fi
    cp "$INSTALL_DIR/.env.example" "$env_file"
    chmod 600 "$env_file"
    printf 'Proxmox host (e.g. 192.168.1.100): '
    read -r pmx_host
    printf 'Proxmox node (e.g. pve): '
    read -r pmx_node
    printf 'Auth mode — [1] API token (recommended), [2] user/password: '
    read -r auth_mode
    env_upsert "$env_file" PROXMOX_HOST "$pmx_host"
    env_upsert "$env_file" PROXMOX_NODE "$pmx_node"
    if [ "$auth_mode" = "2" ]; then
        printf 'Proxmox user (e.g. root@pam): '
        read -r pmx_user
        env_upsert "$env_file" PROXMOX_USER "$pmx_user"
        printf 'Proxmox password: '
        read -rs pmx_pass
        printf '\n'
        env_upsert "$env_file" PROXMOX_PASSWORD "$pmx_pass"
    else
        printf 'Token ID (e.g. user@pam!mytoken): '
        read -r token_id
        env_upsert "$env_file" PROXMOX_TOKEN_ID "$token_id"
        printf 'Token secret: '
        read -rs token_secret
        printf '\n'
        env_upsert "$env_file" PROXMOX_TOKEN_SECRET "$token_secret"
    fi
    log "Wrote $env_file (mode 600)"
}

doctor() {
    local rc=0
    log "Checking host dependencies"
    for cmd in curl jq cloud-localds mkpasswd qemu-img; do
        if command -v "$cmd" >/dev/null 2>&1; then
            printf '  OK      %s\n' "$cmd"
        else
            printf '  MISSING %s (sudo apt-get install cloud-image-utils whois qemu-utils jq curl)\n' "$cmd"
            rc=1
        fi
    done
    if ! command -v pmx-wizard >/dev/null 2>&1 \
        && [ ! -x "$INSTALL_DIR/pmx-wizard.sh" ]; then
        warn "pmx-wizard not found (run: $script_name setup)"
        rc=1
    fi
    log "Probing Proxmox API (--discover)"
    local discover_out=""
    if [ -x "$INSTALL_DIR/pmx-wizard.sh" ]; then
        discover_out="$("$INSTALL_DIR/pmx-wizard.sh" --discover --json 2>/dev/null)" || rc=1
    elif command -v pmx-wizard >/dev/null 2>&1; then
        discover_out="$(pmx-wizard --discover --json 2>/dev/null)" || rc=1
    fi
    if [ -n "$discover_out" ] && printf '%s' "$discover_out" | jq -e . >/dev/null 2>&1; then
        printf '  OK      Proxmox reachable: %s\n' \
            "$(printf '%s' "$discover_out" | jq -r '.nodes[]?.node // .node // "see JSON"')"
    else
        warn "Proxmox API unreachable or returned no JSON (check .env / docs/SETUP/INSTALLATION.md)"
        rc=1
    fi
    if [ "$rc" -eq 0 ]; then
        log "Doctor: all checks passed"
    else
        warn "Doctor: one or more checks failed"
    fi
    return "$rc"
}

update_install() {
    [ -d "$INSTALL_DIR/.git" ] || [ -f "$INSTALL_DIR/pmx-wizard.sh" ] \
        || die "No installation at $INSTALL_DIR (run: $script_name setup)"
    if [ -d "$INSTALL_DIR/.git" ]; then
        log "Updating git checkout at $INSTALL_DIR"
        git -C "$INSTALL_DIR" pull --ff-only
        ( cd "$INSTALL_DIR" && ./build.sh )
        cp "$INSTALL_DIR/dist/pmx-wizard.sh" "$INSTALL_DIR/pmx-wizard.sh"
    else
        install_from_remote
    fi
    chmod +x "$INSTALL_DIR/pmx-wizard.sh" 2>/dev/null || true
    install_support_files
    "$INSTALL_DIR/pmx-wizard.sh" --version 2>/dev/null || true
}

uninstall_install() {
    [ -d "$INSTALL_DIR" ] || die "Nothing to uninstall at $INSTALL_DIR"
    prompt_yes_no "Remove $INSTALL_DIR, the PATH shim, and bash completion?" || exit 0
    rm -rf "$INSTALL_DIR"
    rm -f "$BIN_DIR/pmx-wizard" "$COMPLETION_DIR/pmx-wizard"
    local agent_root
    for agent_root in "$HOME/.claude" "$HOME/.gemini" "$HOME/.gemini/config" "$HOME/.codex" "$HOME/.agents"; do
        if [ -L "$agent_root/skills/pmx-wizard" ]; then
            rm -f "$agent_root/skills/pmx-wizard"
        fi
    done
    log "Uninstalled. VMs on Proxmox are untouched."
}

main() {
    parse_args "$@"
    require_cmds
    case "$COMMAND" in
        setup)
            if in_checkout; then
                install_from_source
            else
                install_from_remote
            fi
            configure_env
            log "Next: run '$BIN_DIR/pmx-wizard' (wizard) or see docs/SETUP/QUICK_START.md"
            ;;
        doctor) doctor ;;
        update) update_install ;;
        uninstall) uninstall_install ;;
    esac
}

main "$@"
