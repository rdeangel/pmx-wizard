# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What This Is

**PMX Wizard** is a thin Bash orchestrator (`pmx-wizard.sh`) that sources its code from `lib/` modules and
creates and manages cloud-init VMs on Proxmox VE. It runs in two modes: an interactive `gum`/plain-bash wizard and a
non-interactive CLI. `./build.sh` bundles everything into a standalone single-file `dist/pmx-wizard.sh`.

## Running the Script


```bash
# Interactive wizard mode
./pmx-wizard.sh

# CLI mode (triggers when any VM config arg is passed)
./pmx-wizard.sh --vmid 100 --vmname myvm --ram 4096 --cpucores 2

# Static IP example
./pmx-wizard.sh --vmid 101 --vmname db01 \
    --network-type static \
    --ipv4-address 192.168.1.100 \
    --ipv4-gateway 192.168.1.1

# Delete a VM
./pmx-wizard.sh --delete-only --vmid 100

# VM status + guest-agent IPs (read-only)
./pmx-wizard.sh --vm-info --vmid 100 --json

# Usable node/storage/bridges/free VMIDs/images/templates (read-only)
./pmx-wizard.sh --discover --json

# Dry-run validation (offline preview)
./pmx-wizard.sh --vmid 100 --vmname myvm --dry-run

# Structured JSON output with template and password hash
./pmx-wizard.sh \
    --node pve1 \
    --cloudinit-template makers-favourite \
    --vmid 100 \
    --vmname test-vm \
    --username sysadmin \
    --password-hash "$(mkpasswd -m sha-512 'SecretPassword')" \
    --json | jq .

# Secure password from file
./pmx-wizard.sh --vmid 100 --vmname myvm --password-file /path/to/password.txt

# Proxmox native cloud-init snippets
./pmx-wizard.sh --vmid 100 --vmname myvm --cicustom

# Get help
./pmx-wizard.sh --help
```

## Development Commands

```bash
# Syntax check (primary test before any change)
for f in pmx-wizard.sh lib/*.sh build.sh; do bash -n "$f"; done

# Rebuild the standalone single-file bundle (dist/pmx-wizard.sh)
./build.sh

# Enable console debug output
./pmx-wizard.sh --debug --vmid 999 --vmname test-vm

# Enable file-based debug logging (to ./debug_logs/)
./pmx-wizard.sh --debug-file --vmid 999 --vmname test-vm

# Enable both
./pmx-wizard.sh --debug-all --vmid 999 --vmname test-vm

# Check debug status
./pmx-wizard.sh --debug-status
```

Use VM IDs 900–999 for testing.

## Dependencies

Required on the host running the script:
```bash
sudo apt-get install -y cloud-image-utils whois curl qemu-utils jq ovmf
# Optional (for enhanced TUI in wizard mode; gum preferred, dialog fallback):
# apt install gum  (or https://github.com/charmbracelet/gum#installation)
# apt install dialog
```

- `whiptail` (first-run default), `dialog` or `gum` are optional for interactive wizard mode (falls back to plain bash if missing; `PMXWIZ_UI=gum|dialog|whiptail|plain` or `--tui` forces one per run; main menu → Wizard UI saves a default to `~/.pmx-wizard/ui`; dialog and whiptail get a dark (default) or light theme: `--theme dark|light`, `PMXWIZ_THEME`, or saved via the same menu to `~/.pmx-wizard/ui-theme`; applied through `NEWT_COLORS` and `DIALOGRC` (`~/.pmx-wizard/dialogrc-<theme>`, rewritten each run) unless the user has their own).
- `cloud-image-utils` (for `cloud-localds`) is only needed for ISO-based cloud-init; not needed with `--cicustom`.
- `whois` provides `mkpasswd` for SHA-512 password hash generation.
- `qemu-utils` and `ovmf` are host packages on Proxmox VE (or for local disk images), not remote client deps.
- `jq` and `curl` are essential for CLI/API execution.

## Authentication / Connection

Configure via environment variables or a `.env` file in the same directory:

```bash
# API token auth (preferred)
export PROXMOX_HOST="your-proxmox-host"
export PROXMOX_TOKEN_ID="user@realm!token-name"
export PROXMOX_TOKEN_SECRET="your-token-secret"

# Or username/password auth
export PROXMOX_USER="root@pam"
export PROXMOX_PASSWORD="your-password"
```

Auth methods (tried in order in `authenticate_proxmox()`): local `pvesh` first (when `IS_PROXMOX_NODE` and `HAS_PVE_COMMANDS`), then API token, then password.
Least-privilege token setup (roles, privsep, `SDN.Use`, snippet placement outside RBAC): `docs/SETUP/LLM_ACCESS.md`.

Process dumps live in a nested gitignored tree (`internal/`).

## Script Architecture

Code lives in sourced `lib/` modules; `pmx-wizard.sh` is a thin orchestrator (init order: libs →
`init_debug_system` → `.env` load → `lib/constants.sh` → `main()` → traps → `main "$@"`):

| Module | Content |
|---|---|
| `lib/logging.sh` | Pre-`.env` `DEBUG_*` globals, debug system, active logger set |
| `lib/utils.sh` | `OUTPUT_MODE`, UI helpers, password-hash utils, validators, dependency checks, tempfiles |
| `lib/config.sh` | `.env` loader, `parse_arguments`, `apply_defaults`, template persistence, image catalog loader |
| `lib/proxmox.sh` | Environment detection, API/local (pvesh) transport, auth, node discovery, storage, image download |
| `lib/network.sh` | Netmask/CIDR math, network template library + loaders, network-config generation |
| `lib/cloudinit.sh` | Cloud-init template library, user-data rendering, remote ISO creation, `--cicustom` snippets |
| `lib/vm.sh` | VM lifecycle: create/delete VM, conflict resolution, per-node `qm` ops, retry |
| `lib/ui.sh` | Wizard UI helpers (`gum` with plain-bash fallback) |
| `lib/wizard.sh` | All wizard screens: forms, templates, batch, VM management, image selection |
| `lib/cli.sh` | CLI dispatch: help, mode-flag validation, dry-run, JSON output, delete-only mode, param checks |
| `lib/constants.sh` | All post-`.env` top-level globals, in original order |

Four load-order rules:
1. Library files contain function definitions only, except the two pre-`.env` literal blocks
   (`DEBUG_*` in `logging.sh`, `OUTPUT_MODE` in `utils.sh`). New globals go in `constants.sh`.
2. Anything that reads the environment / could be set by `.env` must be in `constants.sh` (post-fence) unless
   it is one of the existing pre-fence `DEBUG_*` lines.
3. Every `source` is a top-level line in `pmx-wizard.sh` of the form `source "$PMXWIZ_LIB_DIR/<m>.sh" || …`.
4. No `*_log` call may run before `constants.sh` is sourced (`log_message` writes `$LOG_FILE`, defined there).
   Today nothing does — `init_debug_system`, `load_env_file`, `validate_env_config` use bare `echo`; keep it so.


## Persistent Config Files

All user data is stored under `~/.pmx-wizard/`:

| Path | Purpose |
|---|---|
| `vm-config.conf` | Last-used VM configuration |
| `templates/*.conf` | Saved VM templates |
| `network-templates/simple/` | Simple network templates (YAML) |
| `network-templates/advanced/` | Advanced network templates (YAML) |
| `network-templates/metadata/` | Template metadata |
| `cloud-init-templates/` | Custom cloud-init templates |
| `image-templates/catalog.conf` | OS image catalog (URLs, not images) |
| `image-templates/custom-images.conf` | User-added custom images |
| `batch/` | Batch deployment configs |

## Coding Standards

- **4 spaces** indentation, no tabs; max 120 chars per line
- Global variables: `UPPERCASE`; local variables: `lowercase`; functions: `snake_case`
- Always `local` variables inside functions
- Use `debug_log` / `info_log` / `warn_log` / `error_log` — never bare `echo` for status
- Check return codes; use `error_log` and `return 1` on failure
- Functions follow this order: debug/logging → utilities → configuration → core logic → UI → main
