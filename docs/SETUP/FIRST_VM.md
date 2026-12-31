# Your First VM - Complete Tutorial

This comprehensive tutorial walks you through creating your first VM with PMX Wizard, explaining each step in detail.

## What You'll Learn

- ✅ How to navigate the wizard interface
- ✅ Understanding each configuration option
- ✅ Best practices for VM configuration
- ✅ How to verify your VM is working
- ✅ How to access and manage your VM

**Time Required:** 10-15 minutes

---

## Prerequisites

Before starting, ensure you have:
- ✅ PMX Wizard installed ([Installation Guide](INSTALLATION.md))
- ✅ Proxmox VE accessible (local or remote)
- ✅ Internet connection for cloud image download
- ✅ (Optional) SSH public key for passwordless access

---

## Step-by-Step Tutorial

### Step 1: Launch PMX Wizard

Open your terminal and run:

```bash
./pmx-wizard.sh
```

You'll see the startup screen:

```
🚀 PMX Wizard v1.0 for Proxmox
==============================================
✅ Proxmox connection established (api)
✅ All dependencies are available.
```

**What's happening:**
- PMX Wizard checks for required dependencies
- Connects to your Proxmox server
- Initializes configuration directories

---

### Step 2: Main Menu

You'll see the main menu:

```
┌─ Main Menu ─────────────────────────────────────┐
│ 1. 🚀 Create new VM configuration               │
│ 2. 📁 Load saved configuration                  │
│ 3. ⚡ Create VM from template (direct)          │
│ 4. 📋 Template Management                       │
│ 5. 📦 Batch VM Deployment                       │
│ 6. 🖥️  Manage Existing VMs/LXCs                 │
│ 7. 🔧 Check system requirements                 │
│ 8. 🔗 Configure Proxmox connection              │
│ 9. 📊 Show system information                   │
│ 10. 🔍 Debug & Logging                          │
│ 11. 💾 Save current config                      │
│ 12. 📋 Show CLI command                         │
│ 13. ❓ Show help                                 │
│ 14. 🚪 Exit                                      │
└─────────────────────────────────────────────────┘
```

**Select:** `1` (Create new VM configuration)

---

### Step 3: Basic VM Configuration

#### VM ID

```
Enter VM ID (100-999999):
[100]
```

**What is VM ID?**
- Unique identifier for your VM in Proxmox
- Must be unique across your Proxmox cluster
- Common practice: 100-199 for VMs, 200-299 for templates

**Recommendation:** Use `100` for your first VM

---

#### VM Name

```
Enter VM name (DNS compliant):
[my-vm]
```

**What is VM Name?**
- Hostname for your VM
- Must be DNS compliant (lowercase, numbers, hyphens)
- Will be used as the VM's hostname

**Recommendation:** Use descriptive names like `web01`, `db01`, `dev-server`

**Example:** `my-first-vm`

---

#### Architecture

```
Select architecture:
1. amd64 (x86_64)
2. arm64 (aarch64)

Choice: [1]
```

**What is Architecture?**
- CPU architecture for your VM
- Must match your Proxmox node's architecture
- Most common: amd64 (Intel/AMD processors)

**Recommendation:** Select `1` (amd64) unless you have ARM-based Proxmox

---

#### Node Selection

**Single-Node Environment:**
```
ℹ️  Auto-selected node: pve (single-node environment)
```

**Multi-Node Environment:**
```
Select target Proxmox node:
1. pve1 (online, 16GB RAM, 50% CPU)
2. pve2 (online, 32GB RAM, 30% CPU)
3. pve3 (online, 16GB RAM, 60% CPU)

Choice: [1]
```

**What is Node?**
- Physical Proxmox server where VM will be created
- PMX Wizard auto-detects single nodes
- For clusters, choose based on available resources

---

### Step 4: Hardware Configuration

#### RAM (Memory)

```
Enter RAM size in MB:
[2048]
```

**What is RAM?**
- Memory allocated to your VM
- Measured in megabytes (MB)
- 1024 MB = 1 GB

**Recommendations:**
- **Minimal VM:** 1024 MB (1 GB)
- **Web Server:** 2048 MB (2 GB)
- **Database:** 4096-8192 MB (4-8 GB)
- **Development:** 4096 MB (4 GB)

**Example:** `2048` (2 GB)

---

#### CPU Cores

```
Enter number of CPU cores:
[2]
```

**What are CPU Cores?**
- Number of virtual CPU cores for your VM
- More cores = better multi-threaded performance

**Recommendations:**
- **Minimal VM:** 1-2 cores
- **Web Server:** 2 cores
- **Database:** 4+ cores
- **Development:** 2-4 cores

**Example:** `2`

---

#### Disk Size

```
Enter disk size in GB:
[20]
```

**What is Disk Size?**
- Storage space for your VM
- Measured in gigabytes (GB)
- Can be expanded later if needed

**Recommendations:**
- **Minimal VM:** 10-20 GB
- **Web Server:** 20-50 GB
- **Database:** 50-100+ GB
- **Development:** 30-50 GB

**Example:** `20`

---

### Step 5: Cloud Image Selection

```
Select cloud image source:
1. 📚 Browse image catalog
2. 🔗 Enter custom image URL
3. 📁 Use previously downloaded image

Choice: [1]
```

**Select:** `1` (Browse image catalog)

Then choose an image:

```
Select cloud image:
1. Ubuntu 22.04 LTS (Jammy) - amd64
2. Ubuntu 20.04 LTS (Focal) - amd64
3. Debian 12 (Bookworm) - amd64
4. Debian 11 (Bullseye) - amd64
5. Rocky Linux 9 - amd64
...

Choice: [1]
```

**What is Cloud Image?**
- Pre-built OS image optimized for cloud/virtualization
- Includes cloud-init for automated configuration
- Smaller and faster than traditional ISOs

**Recommendation:** `1` (Ubuntu 22.04 LTS) - Most popular and well-supported

---

### Step 6: Network Configuration

#### Network Bridge

```
Enter network bridge:
[vmbr0]
```

**What is Network Bridge?**
- Virtual network interface on Proxmox
- Connects VM to your network
- Default: vmbr0

**Recommendation:** Use default `vmbr0`

---

#### Network Type

```
Select network configuration:
1. DHCP (automatic IP)
2. Static IP (manual configuration)

Choice: [1]
```

**What is Network Type?**
- **DHCP:** VM gets IP automatically from your router
- **Static IP:** You assign a specific IP address

**Recommendation for first VM:** `1` (DHCP) - Easier to start

**For Static IP:** Select `2` and provide:
- Static IP address (e.g., 192.168.1.100)
- Gateway (e.g., 192.168.1.1)
- Netmask (e.g., 255.255.255.0)
- DNS server (e.g., 8.8.8.8)

---

#### VLAN (Optional)

```
Configure VLAN? (yes/no):
[no]
```

**What is VLAN?**
- Virtual LAN for network segmentation
- Advanced networking feature

**Recommendation for first VM:** `no`

---

### Step 7: User Configuration

#### Username

```
Enter username for VM:
[admin]
```

**What is Username?**
- Primary user account for your VM
- Used for SSH access
- Has sudo privileges

**Recommendation:** `admin` or your preferred username

---

#### Password

```
Enter password for user:
[password will be hidden]
```

**What is Password?**
- Password for the user account
- Will be hashed securely (SHA-512)
- Used for console and SSH access (if no key)

**Recommendation:** Use a strong password (12+ characters)

---

#### SSH Key (Optional but Recommended)

```
Add SSH public key? (yes/no):
[yes]
```

If yes:
```
Enter SSH public key (or path to key file):
[~/.ssh/id_rsa.pub]
```

**What is SSH Key?**
- Enables passwordless SSH access
- More secure than password-only
- Recommended for automation

**How to get your SSH key:**
```bash
cat ~/.ssh/id_rsa.pub
```

**Recommendation:** Add your SSH key for easier access

---

### Step 8: Cloud-Init Template

```
Select cloud-init template:
1. makers-favourite - qemu-guest-agent, git, vim, network tools
2. web-server - nginx + certbot
3. database-server - mysql
4. development - development tools
5. container-host - docker + containerd + kubectl, plus a k3s install script
...

Choice: [1]
```

**What is Cloud-Init Template?**
- Pre-configured software packages
- Automatically installed on first boot
- Saves time on manual setup
- Live names (15): `makers-favourite` `web-server` `database-server` `development` `network-utilities` `container-host` `security-hardened` `monitoring-server` `mail-server` `reverse-proxy` `cicd-server` `vpn-server` `media-server` `file-server` `backup-server`. There is no `minimal` template.

**Recommendations:**
- **First VM / Learning:** `makers-favourite` (or skip extra stacks)
- **Web hosting:** `web-server` (nginx + certbot)
- **Database:** `database-server` (mysql)
- **Development:** `development`

**Example:** `makers-favourite` for your first VM

---

### Step 9: Auto-Start Configuration

```
Start VM automatically after creation? (yes/no):
[yes]
```

**What is Auto-Start?**
- Whether to start the VM immediately after creation
- If no, VM will be created but remain stopped

**Recommendation:** `yes` - Start immediately to test

---

### Step 10: Review Configuration

```
┌─ VM Configuration Summary ─────────────────────┐
│ VMID: 100                                      │
│ Name: my-first-vm                              │
│ Node: pve                                      │
│ Architecture: amd64                            │
│ RAM: 2048 MB                                   │
│ CPU Cores: 2                                   │
│ Disk Size: 20 GB                               │
│ Storage: local-lvm                             │
│ Cloud Image: Ubuntu 22.04 LTS                  │
│ Network: vmbr0 (DHCP)                          │
│ Username: admin                                │
│ Cloud-Init: makers-favourite                   │
│ Auto-Start: Yes                                │
└────────────────────────────────────────────────┘

Proceed with VM creation? (yes/no):
```

**Review carefully!** Make sure everything is correct.

**Select:** `yes` to create the VM

---

### Step 11: VM Creation

You'll see a progress bar:

```
Creating VM
Building cloud-init ISO...
[████████████████████████████████████] 100%
```

Behind the scenes, PMX Wizard is:
1. ✅ Validating configuration
2. ✅ Downloading cloud image (if needed)
3. ✅ Creating VM in Proxmox
4. ✅ Importing disk image
5. ✅ Attaching disk
6. ✅ Resizing disk to specified size
7. ✅ Creating cloud-init ISO
8. ✅ Attaching cloud-init ISO
9. ✅ Configuring VM settings
10. ✅ Starting VM (if auto-start enabled)

---

### Step 12: Success!

```
✅ VM 100 (my-first-vm) created successfully!
📝 Creation log saved to: /tmp/proxmox_vm_creation_100_20251012_143022.log

Would you like to save this configuration as a template? (yes/no):
```

**Congratulations!** Your first VM is created! 🎉

**Optional:** Save as template for future use

---

## Accessing Your VM

### Wait for Cloud-Init

After VM creation, wait 30-60 seconds for cloud-init to:
- Configure network
- Create user account
- Install SSH keys
- Run cloud-init template scripts

### Find VM IP Address

**Method 1: Proxmox Web UI**
- Open Proxmox web interface
- Select your VM (100)
- Click "Summary"
- Look for IP address under "IPs"

**Method 2: PMX Wizard**
```bash
./pmx-wizard.sh
# Select: "Manage Existing VMs/LXCs" → "Show VM/LXC Status"
```

**Method 3: Console**
```bash
./pmx-wizard.sh
# Select: "Manage Existing VMs/LXCs" → "Connect to VM/LXC Console"
# Login and run: ip addr show
```

### SSH to Your VM

```bash
ssh admin@<vm-ip-address>
```

If you added your SSH key, you'll be logged in without a password!

---

## Verifying Your VM

Once logged in, verify everything is working:

```bash
# Check OS version
cat /etc/os-release

# Check cloud-init status
cloud-init status

# Check network
ip addr show

# Check disk space
df -h

# Check memory
free -h

# Check CPU
lscpu
```

---

## Next Steps

Now that you have a working VM:

1. **Explore the VM** - Install software, configure services
2. **Create more VMs** - Try different configurations
3. **Save templates** - Reuse successful configurations
4. **Try CLI mode** - Automate VM creation
5. **Batch deployment** - Create multiple VMs at once

### Recommended Reading

- **[Wizard Mode Guide](../FEATURES/wizard.md)** - Master all wizard features
- **[CLI Mode Guide](../FEATURES/cli.md)** - Automate with command line
- **[Template System](../FEATURES/templates.md)** - Save and reuse configurations
- **[Cloud-Init Templates](../reference/CLOUD_INIT_TEMPLATES.md)** - Browse all templates

---

## Troubleshooting

### Cannot SSH to VM

**Wait longer** - Cloud-init can take up to 2 minutes on first boot

**Check VM console:**
```bash
./pmx-wizard.sh
# Select: "Manage Existing VMs/LXCs" → "Connect to VM/LXC Console"
```

**Verify SSH key was added:**
```bash
# In VM console
cat ~/.ssh/authorized_keys
```

### VM Not Getting IP Address

**Check network bridge** - Ensure vmbr0 is configured correctly in Proxmox

**Try static IP** - Configure static IP instead of DHCP

**Check VM console** - Look for network errors

### VM Creation Failed

**Check logs:**
```bash
tail -f /tmp/proxmox_vm_creation_*.log
```

**Enable debug mode:**
```bash
./pmx-wizard.sh --debug
```

**Verify Proxmox connection:**
```bash
./pmx-wizard.sh
# Select: "Show system information"
```

---

**Congratulations on creating your first VM!** 🎉

Ready to explore more? → [User Guide](../FEATURES/wizard.md)

