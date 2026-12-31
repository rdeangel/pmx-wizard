# Installation Guide

This guide covers install, dependencies, and first run of PMX Wizard. How the CLI reaches Proxmox
(local pvesh / REST API, tokens, API port) is not SETUP — see [How this CLI reaches Proxmox](../DEPLOYMENT/REMOTE_EXECUTION.md).

## System Requirements

### Proxmox Environment
- **Proxmox VE 7.0+** (tested on 7.x and 8.x)
- **Root or sudo access** on Proxmox host or management machine
- **Internet connectivity** for downloading cloud images

### Supported Operating Systems
PMX Wizard can run on:
- **Proxmox VE nodes** (direct execution)
- **Ubuntu/Debian** workstations (remote execution via the REST API)
- **Any Linux distribution** with bash 4.0+ (remote execution via the REST API)

### Hardware Requirements
- **Minimal:** 512MB RAM, 1 CPU core
- **Recommended:** 1GB+ RAM for running the wizard
- **Storage:** ~100MB for the script and dependencies

---

## Installation Methods

### Method 1: One-line install (Recommended)

Installs the latest release to `~/.local/share/pmx-wizard`, shims `pmx-wizard` onto `~/.local/bin`,
installs bash completion, and offers to create `~/.local/share/pmx-wizard/.env` (mode 600, secrets
prompted without echo):

```bash
curl -fsSL https://raw.githubusercontent.com/rdeangel/pmx-wizard/main/scripts/install.sh | bash
```

Prefer to inspect the script first?

```bash
curl -fsSLO https://raw.githubusercontent.com/rdeangel/pmx-wizard/main/scripts/install.sh
less install.sh && bash install.sh
```

Useful subcommands:

```bash
pmx-wizard --version                 # installed version
bash install.sh doctor                  # host deps + Proxmox API reachability
bash install.sh update                  # update an existing install
bash install.sh uninstall               # remove install, shim, completion
```

Non-interactive: add `-y` (accept defaults, skip prompts). Options `--ref`, `--repo`, `--dir` override
the release tag, source repository, and install directory.

---

### Method 2: From a git checkout

```bash
git clone https://github.com/rdeangel/pmx-wizard.git
cd pmx-wizard
```

#### Step 1: Install Dependencies

**On Debian/Ubuntu/Proxmox:**
```bash
sudo apt-get update
sudo apt-get install -y \
    dialog \
    cloud-image-utils \
    whois \
    curl \
    qemu-utils \
    jq \
    ovmf
```

**Dependency Descriptions:**
- `dialog` - Interactive wizard UI (`dialog` is wizard-only; CLI mode does not need it)
- `cloud-image-utils` - Cloud image manipulation tools
- `whois` - Password hashing utilities (`mkpasswd`)
- `curl` - HTTP client for API calls and downloads
- `qemu-utils` - VM disk image tools
- `jq` - JSON processing for API operations
- `ovmf` - UEFI firmware for VMs

#### Step 2: Run

```bash
chmod +x pmx-wizard.sh
./pmx-wizard.sh
```

Keep `lib/` next to `pmx-wizard.sh` — the orchestrator sources it at startup. For a one-file copy, run
`./build.sh` and deploy the standalone `dist/pmx-wizard.sh`.

The wizard will automatically detect and install missing dependencies on first run.

---

## Verification

```bash
pmx-wizard --version   # or ./pmx-wizard.sh --version from a checkout
pmx-wizard --help      # full CLI argument catalog
pmx-wizard --discover --json | jq .   # read-only Proxmox connectivity probe
```

---

## Directory Structure

After first run, PMX Wizard creates configuration under `~/.pmx-wizard/`:

```
~/.pmx-wizard/
├── templates/                          # VM templates
├── network-templates/                  # Network templates
│   ├── simple/                         # Simple (wizard-based) templates
│   └── advanced/                       # Advanced (YAML) templates
├── cloud-init-templates/               # Cloud-init templates
├── image-templates/                    # Image catalog (URLs, not images)
│   ├── catalog.conf                    # Default image catalog
│   └── custom-images.conf              # User-added custom images
├── vm-config.conf                      # Last-used VM configuration
└── batch/                              # Batch deployment configs
```

These directories are created automatically on first run.

---

## Updating PMX Wizard

```bash
# Installed via install.sh
bash ~/.local/share/pmx-wizard/scripts/install.sh update

# From a git checkout
git pull origin main && ./build.sh
```

Configuration in `~/.pmx-wizard/` and `.env` are preserved by updates.

---

## Uninstallation

```bash
# Installed via install.sh (VMs on Proxmox are untouched)
bash ~/.local/share/pmx-wizard/scripts/install.sh uninstall

# From a checkout: just delete the directory
```

Optionally remove user data (backup first):

```bash
cp -r ~/.pmx-wizard ~/.pmx-wizard.backup
rm -rf ~/.pmx-wizard
```

---

## Troubleshooting Installation

### Issue: "Command not found: pmx-wizard"

`~/.local/bin` is not on your `PATH`. Add it:

```bash
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc && source ~/.bashrc
```

### Issue: "Command not found: dialog"

`dialog` is required for wizard mode only. CLI mode can run without it.

**Solution:**
```bash
sudo apt-get update
sudo apt-get install -y dialog
```

### Issue: "mkpasswd: command not found"

**Solution:**
```bash
sudo apt-get install -y whois
```

---

## Next Steps

1. **[Quick Start Guide](QUICK_START.md)** - Create your first VM in 5 minutes
2. **[First VM Tutorial](FIRST_VM.md)** - Detailed walkthrough
3. **[Wizard Mode Guide](../FEATURES/wizard.md)** - Learn the interactive interface
4. **[Configuration](../CONFIGURATION/README.md)** - `.env`, `~/.pmx-wizard/`, CLI then template then defaults

---

## Getting Help

If you encounter issues during installation:

1. Check the [Troubleshooting Guide](../TROUBLESHOOTING/COMMON_ISSUES.md)
2. Review the [FAQ](../TROUBLESHOOTING/FAQ.md)
3. Enable debug mode: `./pmx-wizard.sh --debug`

---

Ready to create your first VM? → [Quick Start Guide](QUICK_START.md)
