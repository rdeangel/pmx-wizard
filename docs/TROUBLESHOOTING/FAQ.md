# Frequently Asked Questions (FAQ)

Quick answers to common questions about PMX Wizard.

## General Questions

### What is PMX Wizard?

PMX Wizard is a comprehensive tool for creating and managing Proxmox VMs with cloud-init configuration. It provides both an interactive wizard interface and a powerful command-line interface for automation.

### What are the system requirements?

- Proxmox VE 7.0+ (tested on 7.x and 8.x)
- Bash 4.0+
- Internet connectivity for downloading cloud images
- Root or sudo access for dependency installation

See [Installation Guide](../SETUP/INSTALLATION.md) for details.

### Is PMX Wizard free?

Yes, PMX Wizard is free and open source.

---

## Installation & Setup

### How do I install PMX Wizard?

One-line install, or run straight from a checkout:

```bash
curl -fsSL https://raw.githubusercontent.com/rdeangel/pmx-wizard/main/scripts/install.sh | bash

# or from a checkout
chmod +x pmx-wizard.sh
./pmx-wizard.sh
```

Dependencies will be auto-installed on first run when `apt`/`sudo` is available. See [Installation Guide](../SETUP/INSTALLATION.md).

### What dependencies are required?

- `dialog` - Interactive UI (**wizard mode only**; CLI mode does not need it)
- `cloud-image-utils` - Cloud image tools (`cloud-localds`)
- `whois` - Password hashing (`mkpasswd`)
- `curl` - HTTP client
- `qemu-utils` - Disk image tools
- `jq` - JSON processing
- `ovmf` - UEFI firmware

These are auto-installed on first run when `apt`/`sudo` is available. If `dialog` is missing and you want the wizard, install it: `sudo apt-get install -y dialog`.

### Can I run PMX Wizard from a remote machine?

Yes! PMX Wizard supports three execution modes:
- **Local** - Direct execution on Proxmox node
- **SSH** - Remote execution via SSH
- **API** - Remote execution via Proxmox API

See [How this CLI reaches Proxmox](../DEPLOYMENT/REMOTE_EXECUTION.md).

### How do I configure Proxmox connection?

`authenticate_proxmox()` tries **local `pvesh` first** (when running on a Proxmox node with `qm`/`pct`/`pvesh`), then **API token**, then **username/password**. It is not token-first.

**Method 1: Environment variables** (remote API)
```bash
export PROXMOX_HOST="192.168.1.10"
export PROXMOX_TOKEN_ID="user@realm!token-name"
export PROXMOX_TOKEN_SECRET="your-token-secret"
```

**Method 2: Interactive configuration**
```bash
./pmx-wizard.sh
# Select: "Configure Proxmox connection"
```

See [How this CLI reaches Proxmox](../DEPLOYMENT/REMOTE_EXECUTION.md) for token ACL, empty `data[]`, and port 8006.

---

## VM Creation

### How do I create my first VM?

**Interactive Mode:**
```bash
./pmx-wizard.sh
# Select: "Create new VM configuration"
```

**CLI Mode:**
```bash
./pmx-wizard.sh --vmid 100 --vmname my-vm
```

See [Quick Start Guide](../SETUP/QUICK_START.md) or [First VM Tutorial](../SETUP/FIRST_VM.md).

### What cloud images are supported?

PMX Wizard includes a curated catalog of cloud images:
- Ubuntu (20.04, 22.04, 24.04)
- Debian (11, 12)
- Rocky Linux (8, 9)
- AlmaLinux (8, 9)
- Fedora (38, 39, 40)
- And more...

You can also use custom cloud images. See [Custom Images Guide](../advanced/CUSTOM_IMAGES.md).

### Can I use static IP addresses?

Yes! Both in wizard and CLI mode:

**Wizard Mode:**
- Select "Static IP" during network configuration
- Enter IP, gateway, netmask, and DNS

**CLI Mode:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test \
    --network-type static \
    --ipv4-address 192.168.1.100 \
    --ipv4-gateway 192.168.1.1 \
    --ipv4-prefix 24 \
    --ipv4-dns 8.8.8.8
```

`--ipv4-prefix` is a CIDR integer (default 24), not a dotted netmask. Older IPv4 names are not in `parse_arguments` (those print `Unknown parameter passed`).

See [Network Configuration Guide](../FEATURES/networking.md).

### How long does VM creation take?

Typical creation time:
- **First time:** 2-5 minutes (includes cloud image download)
- **Subsequent VMs:** 30-60 seconds (uses cached image)

Cloud-init configuration takes an additional 30-60 seconds after VM starts.

### Can I create multiple VMs at once?

Yes! Use batch deployment:

**From Template:**
```bash
./pmx-wizard.sh --batch --template web-server --vmid 100
```

**In Wizard:**
- Select "Batch VM Deployment" from main menu

See [Batch Deployment Guide](../FEATURES/batch.md).

---

## Templates

### What are the different types of templates?

PMX Wizard supports three types of templates:

1. **VM Templates** - Complete VM configurations (hardware, network, user settings)
2. **Network Templates** - Reusable network configurations (simple and advanced)
3. **Cloud-Init Templates** - Pre-configured software stacks (**15** built-in YAML names)

See [Template System Guide](../FEATURES/templates.md).

### How do I save a VM configuration as a template?

**After VM Creation:**
- Wizard will ask: "Save this configuration as a template?"
- Select "Yes" and enter template name

**From Main Menu:**
- Select "Template Management" → "Save Current Config as Template"

**CLI Mode:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --save-template my-template
```

### Where are templates stored?

Templates are stored in `~/.pmx-wizard/`:
- VM templates: `~/.pmx-wizard/templates/`
- Network templates: `~/.pmx-wizard/network-templates/`
- Cloud-init templates: `~/.pmx-wizard/cloud-init-templates/`

### What cloud-init templates are available?

The 15 built-in YAML names: `makers-favourite`, `web-server`, `database-server`, `development`, `network-utilities`, `container-host`, `security-hardened`, `monitoring-server`, `mail-server`, `reverse-proxy`, `cicd-server`, `vpn-server`, `media-server`, `file-server`, `backup-server`.

Honesty from those YAML files: `web-server` is nginx + certbot; `database-server` is mysql; `container-host` is docker + containerd + kubectl plus a k3s install script. Use `development` (the YAML name). `kubernetes-node` is an advanced **network** template, not a cloud-init stack.

See [Cloud-Init Templates Reference](../reference/CLOUD_INIT_TEMPLATES.md).

---

## Architecture & Compatibility

### What architectures are supported?

- **amd64** (x86_64) - Intel/AMD processors
- **arm64** (aarch64) - ARM processors

### Can I run amd64 VMs on arm64 nodes?

No. Architecture compatibility rules:
- **amd64 VMs** → Can only run on amd64 nodes
- **arm64 VMs** → Can run on arm64 or unknown nodes (with warning)

PMX Wizard automatically filters nodes by architecture compatibility.

See [Architecture Support Reference](../reference/ARCHITECTURE_SUPPORT.md).

### What if my node shows "unknown" architecture?

Unknown architecture nodes are likely PXVIRT (ARM-based Proxmox port). PMX Wizard treats them as arm64-compatible with a warning.

---

## Networking

### How do I configure VLANs?

**Wizard Mode:**
- During network configuration, select "Configure VLAN"
- Enter VLAN ID (1-4094), then choose `host` (Proxmox tags net0, VLAN-aware bridge) or `guest` (netplan in the VM, trunk)

**CLI Mode:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --vlan 10 --vlan-mode host   # or guest
```

### Can I set custom MAC addresses?

Yes:

**CLI Mode:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --mac 52:54:00:12:34:56
```

**Wizard Mode:**
- During network configuration, select "Custom MAC address"

### How do I configure MTU?

**CLI Mode:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --mtu 9000
```

**Wizard Mode:**
- Available in advanced network configuration

---

## Troubleshooting

### VM creation failed. What should I do?

1. **Check logs:**
   ```bash
   tail -f /tmp/proxmox_vm_creation_*.log
   ```

2. **Enable debug mode:**
   ```bash
   ./pmx-wizard.sh --debug --vmid 100 --vmname test
   ```

3. **Verify Proxmox connection:**
   ```bash
   ./pmx-wizard.sh
   # Select: "Show system information"
   ```

See [Common Issues](COMMON_ISSUES.md) for specific error messages.

### I can't SSH to my VM. Why?

**Common causes:**
1. **Cloud-init not finished** - Wait 30-60 seconds after VM starts
2. **Wrong IP address** - Check VM console for actual IP
3. **SSH key not added** - Verify key was added during creation
4. **Firewall blocking** - Check firewall rules

**Solutions:**
```bash
# Check VM console
./pmx-wizard.sh
# Select: "Manage Existing VMs/LXCs" → "Connect to VM/LXC Console"

# Verify cloud-init status (in VM console)
cloud-init status

# Check SSH key (in VM console)
cat ~/.ssh/authorized_keys
```

### VM ID already exists. What should I do?

**Option 1: Delete existing VM**
```bash
./pmx-wizard.sh --delete-only --vmid 100
```

**Option 2: Use different VM ID**
```bash
./pmx-wizard.sh --vmid 200 --vmname my-vm
```

### How do I enable debug mode?

**Console debug:**
```bash
./pmx-wizard.sh --debug
```

**File debug (quiet console):**
```bash
./pmx-wizard.sh --debug-file
```

**Both:**
```bash
./pmx-wizard.sh --debug-all
```

Debug logs are saved to `./debug_logs/`.

### Where are log files located?

- **VM creation logs:** `/tmp/proxmox_vm_creation_<VMID>_<timestamp>.log`
- **Debug logs:** `./debug_logs/proxmox_wizard_debug_<timestamp>.log`

See [Logs Guide](LOGS.md).

### Token authenticates but VM lists are empty (`data[]`)

Privilege Separation is on (Proxmox UI default) and the token has no ACL. Grant `Administrator` on `/`, or create the token with Privilege Separation unchecked. Full steps: [How this CLI reaches Proxmox](../DEPLOYMENT/REMOTE_EXECUTION.md). Least privilege: [LLM / automation access](../SETUP/LLM_ACCESS.md).

### Cannot reach host `:8006`

Wrong host, firewall, or the API is not listening. The script warns `Cannot connect to Proxmox host $PROXMOX_HOST:8006`. Smoke test: `curl https://YOUR-HOST:8006/api2/json/version` (add `-k` only for a self-signed cert not in the trust store).

### Wizard fails because `dialog` is missing

`dialog` is required for wizard mode only. CLI mode (any VM-config arg) does not need it. Install: `sudo apt-get install -y dialog`. The script also tries `auto_install_dependencies` when `apt`/`sudo` is available.

### Unknown parameter passed for old IPv4 names

Those names are not in `parse_arguments`. The parser prints `Unknown parameter passed: …` and exits. Live IPv4 flags: `--ipv4-address`, `--ipv4-gateway`, `--ipv4-prefix`, `--ipv4-dns`.

### Local `pvesh` is present but auth still fails (socket / API)

On a Proxmox node, `authenticate_proxmox()` tries local `pvesh get /version` first. If that fails it does **not** stop; it continues to token, then password. Check that the local PVE API is up, then set `PROXMOX_TOKEN_*` or `PROXMOX_USER`/`PROXMOX_PASSWORD`. VM serial console uses `serial0=socket` (`qm set --serial0 socket --vga serial0`) — that is console config, not API auth.

### Cloud-init ISO / SCSI attach

The custom cloud-init ISO is `local:iso/cloud-init-<VMID>.iso`, attached as **SCSI2** (`qm set --scsi2 …,media=cdrom`). It is not the Proxmox built-in `scsi1` cloud-init disk. Locations: [Cloud-init ISO location](CLOUD_INIT_ISO_LOCATION.md).

### Storage `local-zfs` is missing

Default `--storage` is **`local-zfs`**. If that pool does not exist, `pvesm status` and pass `--storage <name>` for a pool that does.

### Username is still `user_name`

Default `--username` is **`user_name`**. Pass `--username` or set it in a VM template. Cloud-init has to finish before SSH works with that user.

---

## CLI Mode

### How do I use CLI mode?

CLI mode activates automatically when you provide `--vmid` and `--vmname`:

```bash
./pmx-wizard.sh --vmid 100 --vmname my-vm
```

Or force it with `--non-interactive`:

```bash
./pmx-wizard.sh --non-interactive --vmid 100 --vmname my-vm
```

See [CLI Mode Guide](../FEATURES/cli.md).

### What CLI arguments are available?

**52** unique long flags in `parse_arguments`. Examples:
- VM configuration: `--vmid`, `--vmname`, `--ram`, `--cpucores`, `--disk-size`
- Network: `--bridge`, `--vlan`, `--ipv4-address`, `--ipv4-gateway`, `--ipv4-prefix`, `--ipv4-dns`
- User: `--username` (default `user_name`), `--ssh-key-file`, `--password-hash`
- Templates: `--template`, `--cloudinit-template`, `--save-template`
- Execution: `--node`, `--execution-mode`, `--auto-start`
- Debug: `--debug`, `--debug-file`, `--verbose`

See [CLI Arguments Reference](../reference/CLI_ARGUMENTS.md).

### Can I automate VM creation?

Yes! PMX Wizard is perfect for automation:

```bash
#!/bin/bash
# Create 3 web servers
for i in {1..3}; do
    ./pmx-wizard.sh \
        --vmid $((100 + i)) \
        --vmname "web0$i" \
        --template production-web \
        --auto-start
done
```

See [Automation Guide](../advanced/AUTOMATION.md).

---

## Advanced Topics

### Can I use custom cloud images?

Yes! Two methods:

**Method 1: Direct URL**
```bash
./pmx-wizard.sh --vmid 100 --vmname test \
    --cloudimage "https://example.com/custom-image.qcow2"
```

**Method 2: Add to catalog**
- Edit `~/.pmx-wizard/image-templates/custom-images.conf`

See [Custom Images Guide](../advanced/CUSTOM_IMAGES.md).

### How do I create advanced network templates?

Advanced network templates use raw YAML for complete control:

1. Create YAML file in `~/.pmx-wizard/network-templates/advanced/`
2. Write network-config.yaml content
3. Template appears in wizard

See [Network Templates Guide](../advanced/NETWORK_TEMPLATES.md).

### Can I integrate with CI/CD?

Yes! PMX Wizard works great in CI/CD pipelines:

```bash
# GitLab CI example
deploy_test_vm:
  script:
    - ./pmx-wizard.sh --vmid $CI_JOB_ID --vmname "test-$CI_COMMIT_SHORT_SHA" --quiet
```

See [Automation Guide](../advanced/AUTOMATION.md).

---

## Updates

### How do I update PMX Wizard?

From this checkout:

```bash
cd <this-checkout>
git pull origin main
```

Your configuration in `~/.pmx-wizard/` is preserved. Current release in [CHANGELOG](../../CHANGELOG.md) is **1.0.0** (`show_help` prints v1.0).

---

## Getting More Help

### Where can I find more documentation?

- [Main Documentation](../README.md)
- [SETUP](../SETUP/INSTALLATION.md)
- [DEPLOYMENT](../DEPLOYMENT/REMOTE_EXECUTION.md)
- [FEATURES](../FEATURES/)
- [Reference](../reference/)
- [Advanced Topics](../advanced/)

### How do I report a bug?

1. Enable debug mode: `./pmx-wizard.sh --debug`
2. Reproduce the issue
3. Collect logs from `./debug_logs/` and `/tmp/proxmox_vm_creation_*.log`
4. Report with logs and steps to reproduce

---

**Still have questions?** Check [Common Issues](COMMON_ISSUES.md) or review the [User Guide](../FEATURES/).

