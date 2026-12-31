# Quick Start Guide

Get up and running with PMX Wizard in 5 minutes! This guide shows you the fastest way to create your first VM.

## Prerequisites

- ✅ PMX Wizard installed ([Installation Guide](INSTALLATION.md))
- ✅ Proxmox VE 7.0+ accessible
- ✅ Internet connection for downloading cloud images

---

## Method 1: Interactive Wizard (Easiest)

Perfect for first-time users and interactive VM creation.

### Step 1: Launch the Wizard

```bash
./pmx-wizard.sh
```

### Step 2: Select "Create new VM configuration"

```
┌─ Main Menu ─┐
│ 1. 🚀 Create new VM configuration
│ 2. 📁 Load saved configuration
│ ...
└──────────────┘
```

Press `1` and hit Enter.

### Step 3: Configure Your VM

The wizard will guide you through 7 steps:

1. **Basic Configuration**
   - VM ID: `100` (or any unique number)
   - VM Name: `my-first-vm`
   - Architecture: `amd64` (or `arm64`)
   - Node: Auto-selected or choose from list

2. **Hardware**
   - RAM: `2048` MB (2GB)
   - CPU Cores: `2`
   - Disk Size: `20` GB

3. **Cloud Image**
   - Select from catalog: `Ubuntu 22.04 LTS (amd64)`

4. **Network**
   - Bridge: `vmbr0`
   - Network Type: `DHCP` (easiest)

5. **User Account**
   - Username: `admin`
   - Password: Enter your password
   - SSH Key: (Optional) Paste your public key

6. **Cloud-Init Template**
   - Skip extra stacks for a first VM, or pick a live name such as `makers-favourite` (there is no `minimal` template)

7. **Auto-Start**
   - Start VM after creation: `Yes`

### Step 4: Review and Create

Review your configuration and select "Create VM".

### Step 5: Wait for Completion

```
Creating VM
Building cloud-init ISO...
[████████████████████████████████████] 100%

✅ VM 100 (my-first-vm) created successfully!
```

### Step 6: Access Your VM

The VM will start automatically. Wait 30-60 seconds for cloud-init to complete, then:

```bash
# Find the VM's IP address (if using DHCP)
ssh admin@<vm-ip-address>
```

**Done!** Your first VM is running! 🎉

---

## Method 2: Command Line (Fastest)

Perfect for automation and quick deployments.

### One-Command VM Creation

```bash
./pmx-wizard.sh \
    --vmid 100 \
    --vmname my-first-vm \
    --ram 2048 \
    --cpucores 2 \
    --username sysadmin \
    --ssh-key-file ~/.ssh/id_rsa.pub \
    --auto-start
```

This creates a VM with:
- ✅ VM ID: 100
- ✅ Name: my-first-vm
- ✅ 2GB RAM, 2 CPU cores
- ✅ 20GB disk (default)
- ✅ DHCP networking (default)
- ✅ Your SSH key for passwordless login
- ✅ Auto-starts after creation

### Output

```
🚀 PMX Wizard v1.0 for Proxmox
==============================================
✅ Proxmox connection established (api)
✅ All dependencies are available.

🤖 Running in CLI mode (non-interactive)

🔍 Detecting target Proxmox node...
✅ Target node: pve

📋 VM Configuration:
   VMID: 100
   Name: my-first-vm
   RAM: 2048MB
   CPU Cores: 2
   ...

🔧 Creating VM 100 (my-first-vm)...
[1/12] Validating configuration...
   ✅ Configuration validated
[2/12] Validating VM parameters...
   ✅ Parameters validated
...
[12/12] Starting VM...
   ✅ VM started

✅ VM 100 (my-first-vm) created successfully!
```

**Done!** Your VM is ready in under 2 minutes! 🚀

---

## Common Quick Start Scenarios

### Scenario 1: Web Server

```bash
./pmx-wizard.sh \
    --vmid 101 \
    --vmname web01 \
    --ram 4096 \
    --cpucores 2 \
    --cloudinit-template web-server \
    --auto-start
```

Creates a VM with Nginx, Certbot, and firewall pre-configured.

### Scenario 2: Database Server

```bash
./pmx-wizard.sh \
    --vmid 102 \
    --vmname db01 \
    --ram 8192 \
    --cpucores 4 \
    --disk-size 100 \
    --cloudinit-template database-server \
    --auto-start
```

Creates a VM with mysql (`database-server`).

### Scenario 3: Development Environment

```bash
./pmx-wizard.sh \
    --vmid 103 \
    --vmname dev01 \
    --ram 4096 \
    --cpucores 4 \
    --cloudinit-template development \
    --auto-start
```

Creates a VM from the `development` cloud-init template.

### Scenario 4: Static IP Configuration

```bash
./pmx-wizard.sh \
    --vmid 104 \
    --vmname app01 \
    --ram 2048 \
    --cpucores 2 \
    --network-type static \
    --ipv4-address 192.168.1.100 \
    --ipv4-gateway 192.168.1.1 \
    --ipv4-prefix 24 \
    --ipv4-dns 8.8.8.8 \
    --auto-start
```

Creates a VM with a static IP address.

### Scenario 5: Offline Dry-Run Preview

```bash
./pmx-wizard.sh \
    --vmid 105 \
    --vmname preview-vm \
    --ram 2048 \
    --cpucores 2 \
    --image-id ubuntu-noble-amd64 \
    --dry-run
```

Validates inputs offline and displays planned Proxmox commands and generated cloud-init configs without modifying your cluster.

### Scenario 6: Native Cloud-Init Snippets (No ISO Tools)

```bash
./pmx-wizard.sh \
    --vmid 106 \
    --vmname snippet-vm \
    --image-id ubuntu-noble-amd64 \
    --cicustom \
    --auto-start
```

Uses Proxmox native snippets on `local` storage (`qm set --cicustom`), eliminating the requirement for `cloud-localds` on the client.

### Scenario 7: Secure Credentials via File

```bash
# Store password in a protected file (chmod 600)
echo "SecretPassword" > ~/.vm-password.txt
chmod 600 ~/.vm-password.txt

./pmx-wizard.sh \
    --vmid 107 \
    --vmname secure-vm \
    --image-id debian-12-amd64 \
    --username sysadmin \
    --password-file ~/.vm-password.txt \
    --auto-start
```

Prevents plain credentials from showing up in shell history or `ps` process tables.

### Scenario 8: Structured JSON Output with Cloud-Init Template

```bash
./pmx-wizard.sh \
    --node pve1 \
    --cloudinit-template makers-favourite \
    --vmid 108 \
    --vmname test-vm \
    --username sysadmin \
    --password-hash "$(mkpasswd -m sha-512 'SecretPassword')" \
    --json | jq .
```

Combines template selection, node targeting, and secure hash passing with machine-readable JSON output piped directly to `jq`.

---

## Quick Reference Commands

### Get Help
```bash
./pmx-wizard.sh --help
```

### Check System Requirements
```bash
./pmx-wizard.sh
# Select: "Check system requirements"
```

### View System Information
```bash
./pmx-wizard.sh
# Select: "Show system information"
```

### Delete a VM
```bash
./pmx-wizard.sh --delete-only --vmid 100
```

### Enable Debug Mode
```bash
./pmx-wizard.sh --debug --vmid 100 --vmname test
```

---

## What's Next?

Now that you've created your first VM, explore more features:

### Learn More About Features
- **[Wizard Mode Guide](../FEATURES/wizard.md)** - Master the interactive interface
- **[CLI Mode Guide](../FEATURES/cli.md)** - Automate VM creation
- **[Template System](../FEATURES/templates.md)** - Save and reuse configurations
- **[Network Configuration](../FEATURES/networking.md)** - Advanced networking

### Try Advanced Features
- **[Batch Deployment](../FEATURES/batch.md)** - Create multiple VMs at once
- **[Cloud-Init Templates](../reference/CLOUD_INIT_TEMPLATES.md)** - Browse the 15 built-in templates
- **[How this CLI reaches Proxmox](../DEPLOYMENT/REMOTE_EXECUTION.md)** - local / ssh / api, token ACL, port 8006

### Detailed Tutorial
- **[First VM Tutorial](FIRST_VM.md)** - Step-by-step walkthrough with explanations

---

## Troubleshooting Quick Start

### VM Creation Failed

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

### Cannot SSH to VM

1. **Wait for cloud-init to complete** (30-60 seconds after VM starts)

2. **Check VM console:**
   ```bash
   ./pmx-wizard.sh
   # Select: "Manage Existing VMs/LXCs" → "Connect to VM/LXC Console"
   ```

3. **Verify SSH key was added correctly**

### VM ID Already Exists

```bash
# Delete the existing VM first
./pmx-wizard.sh --delete-only --vmid 100

# Or use a different VM ID
./pmx-wizard.sh --vmid 200 --vmname my-vm
```

---

## Tips for Success

💡 **Use DHCP for first VM** - Easier to get started, configure static IP later

💡 **Start with minimal template** - Add packages as needed

💡 **Save successful configurations as templates** - Reuse them later

💡 **Use descriptive VM names** - Makes management easier

💡 **Enable auto-start for production VMs** - They'll start with Proxmox

---

**Ready to dive deeper?** → [First VM Tutorial](FIRST_VM.md) for a detailed walkthrough!

