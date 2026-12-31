# Wizard Mode Guide

**PMX Wizard** features an interactive dialog-based wizard for easy VM creation. This guide covers using the wizard interface for creating and managing Proxmox VMs.

---

## 📋 Table of Contents

- [Starting the Wizard](#starting-the-wizard)
- [Main Menu](#main-menu)
- [Creating a VM](#creating-a-vm)
- [Navigation](#navigation)
- [Configuration Review](#configuration-review)
- [Wizard Features](#wizard-features)

---

## Starting the Wizard

### Launch Interactive Wizard

```bash
# Default mode (no arguments)
./pmx-wizard.sh

# Explicit wizard mode
./pmx-wizard.sh --wizard
```

**Requirements:**
- `dialog` package (auto-installed if missing)
- Terminal with at least 80x24 characters

---

## Main Menu

The main menu has **14** items (from `show_welcome`):

```
Choose an option:

 1  Create new VM configuration
 2  Load saved configuration
 3  Create VM from template (direct)
 4  Template Management
 5  Batch VM Deployment
 6  Manage Existing VMs/LXCs
 7  Check system requirements
 8  Configure Proxmox connection
 9  Show system information
10  Debug & Logging
11  Save current config
12  Show CLI command
13  Show help
14  Exit
```

### Menu Options

| Option | Description | See Also |
|--------|-------------|----------|
| **1. Create new VM configuration** | Interactive VM creation wizard | [Creating a VM](#creating-a-vm) |
| **2. Load saved configuration** | Load previously saved VM configuration | [Templates](templates.md) |
| **3. Create VM from template (direct)** | Create VM directly from template | [Templates](templates.md) |
| **4. Template Management** | Save/load/manage VM templates | [Templates](templates.md) |
| **5. Batch VM Deployment** | Create multiple VMs from CSV | [Batch](batch.md) |
| **6. Manage Existing VMs/LXCs** | List/manage existing VMs and LXC (no LXC create) | [Lifecycle](lifecycle.md) |
| **7. Check system requirements** | Verify system dependencies | - |
| **8. Configure Proxmox connection** | Set up API credentials | [How this CLI reaches Proxmox](../DEPLOYMENT/REMOTE_EXECUTION.md) |
| **9. Show system information** | Display system and environment info | - |
| **10. Debug & Logging** | Enable debug mode, view logs | [Debugging Guide](../advanced/DEBUGGING.md) |
| **11. Save current config** | Save current configuration for reuse | - |
| **12. Show CLI command** | Display equivalent CLI command | [CLI](cli.md) |
| **13. Show help** | View help and examples | - |
| **14. Exit** | Exit wizard | - |

---

## Creating a VM

### Create flow (`run_wizard`)

The create loop uses these `current_step` values (do not copy SETUP/QUICK_START’s seven-item list: that list inserts “Cloud Image” / “Cloud-Init Template” as numbered steps; those sit inside Basic and User):

1. Basic VM Configuration (dialog title **Step 1/7** — VM ID, name, architecture, cloud image)
2. Hardware Configuration (dialog title **Step 2/7**)
3. Network Configuration (dialog title **Step 4/7** — the title number does not match the loop index)
4. Storage Configuration (default storage **local-zfs**)
5. User Configuration (default username **user_name**; cloud-init YAML picker lives here)
6. Advanced Configuration (package URL)
7. Auto-start (`configure_autostart`). The review **modify menu** also labels this **Step 7**
8. Review (`review_configuration` still prints **Step 7/7**)

Modify-menu labels from the review screen: Basic (Step 1), Hardware (Step 2), Storage (Step 3), Network (Step 4), User (Step 5), Advanced (Step 6), Auto-start (Step 7). Storage/Network step numbers on that menu do not match the create-loop order (network then storage).

### Step-by-Step VM Creation

#### 1. Select "Create new VM" from Main Menu

```
┌─────────────────────────────────────────────────────────┐
│ 🆕 Create New VM                                        │
└─────────────────────────────────────────────────────────┘
```

#### 2. Basic Configuration

**VM ID:**
```
┌─────────────────────────────────────────────────────────┐
│ Enter VM ID (100-999999):                               │
│ ┌─────────────────────────────────────────────────────┐ │
│ │ 100                                                 │ │
│ └─────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────┘
```

**VM Name:**
```
┌─────────────────────────────────────────────────────────┐
│ Enter VM Name:                                          │
│ ┌─────────────────────────────────────────────────────┐ │
│ │ web-server-01                                       │ │
│ └─────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────┘
```

#### 3. Select OS Image

**Choose from catalog:**
```
┌─────────────────────────────────────────────────────────┐
│ Select OS Image:                                        │
├─────────────────────────────────────────────────────────┤
│  1  Ubuntu 24.04 LTS (Noble) - AMD64                    │
│  2  Ubuntu 22.04 LTS (Jammy) - AMD64                    │
│  3  Debian 12 (Bookworm) - AMD64                        │
│  4  Rocky Linux 9 - AMD64                               │
│  5  AlmaLinux 9 - AMD64                                 │
│  6  Custom URL...                                       │
└─────────────────────────────────────────────────────────┘
```

#### 4. Hardware Configuration

**RAM:**
```
┌─────────────────────────────────────────────────────────┐
│ RAM (MB):                                               │
│ ┌─────────────────────────────────────────────────────┐ │
│ │ 2048                                                │ │
│ └─────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────┘
```

**CPU Cores:**
```
┌─────────────────────────────────────────────────────────┐
│ CPU Cores:                                              │
│ ┌─────────────────────────────────────────────────────┐ │
│ │ 2                                                   │ │
│ └─────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────┘
```

**Disk Size:**
```
┌─────────────────────────────────────────────────────────┐
│ Disk Size (GB):                                         │
│ ┌─────────────────────────────────────────────────────┐ │
│ │ 20                                                  │ │
│ └─────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────┘
```

#### 5. Network Configuration

**Choose network mode:**
```
┌─────────────────────────────────────────────────────────┐
│ Network Configuration:                                  │
├─────────────────────────────────────────────────────────┤
│  1  DHCP (automatic)                                    │
│  2  IPv4 address (manual)                               │
│  3  Simple network template                             │
│  4  Advanced network template                           │
└─────────────────────────────────────────────────────────┘
```

**For IPv4 address:**
```
IP Address: 10.0.0.100
Subnet Mask: 24
Gateway: 10.0.0.1
DNS 1: 8.8.8.8
DNS 2: 8.8.4.4
```

**For templates:**
- Select from available templates
- Enter IP address for advanced templates

#### 6. User Configuration

**Username:**
```
┌─────────────────────────────────────────────────────────┐
│ Username:                                               │
│ ┌─────────────────────────────────────────────────────┐ │
│ │ admin                                               │ │
│ └─────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────┘
```

**Authentication method:**
```
┌─────────────────────────────────────────────────────────┐
│ Authentication Method:                                  │
├─────────────────────────────────────────────────────────┤
│  1  SSH Key (recommended)                               │
│  2  Password                                            │
│  3  Both                                                │
└─────────────────────────────────────────────────────────┘
```

**SSH Key:**
```
┌─────────────────────────────────────────────────────────┐
│ SSH Public Key File:                                    │
│ ┌─────────────────────────────────────────────────────┐ │
│ │ /home/user/.ssh/id_rsa.pub                          │ │
│ └─────────────────────────────────────────────────────┘ │
└─────────────────────────────────────────────────────────┘
```

#### 7. Cloud-Init Template (Optional)

**Select template:**
```
┌─────────────────────────────────────────────────────────┐
│ Cloud-Init Template (optional):                         │
├─────────────────────────────────────────────────────────┤
│  1  makers-favourite (recommended)                      │
│  2  web-server                                          │
│  3  database-server                                     │
│  4  development                                         │
│  5  container-host                                      │
│  6  None (basic cloud-init only)                        │
└─────────────────────────────────────────────────────────┘
```

#### 8. Review Configuration

```
┌─────────────────────────────────────────────────────────┐
│ 📋 Configuration Review                                 │
├─────────────────────────────────────────────────────────┤
│                                                         │
│ VM Configuration:                                       │
│   VM ID: 100                                            │
│   VM Name: web-server-01                                │
│   OS Image: Ubuntu 24.04 LTS (Noble) - AMD64            │
│                                                         │
│ Hardware:                                               │
│   RAM: 2048 MB                                          │
│   CPU Cores: 2                                          │
│   Disk Size: 20 GB                                      │
│   Storage: local-zfs                                    │
│                                                         │
│ Network:                                                │
│   Type: IPv4 address                                    │
│   IP Address: 10.0.0.100/24                             │
│   Gateway: 10.0.0.1                                     │
│   DNS: 8.8.8.8, 8.8.4.4                                 │
│                                                         │
│ User:                                                   │
│   Username: admin                                       │
│   Auth: SSH Key                                         │
│                                                         │
├─────────────────────────────────────────────────────────┤
│  1  ✅ Create VM                                        │
│  2  ✏️  Edit Configuration                              │
│  3  💾 Save as Template                                 │
│  4  🏠 Main Menu                                        │
│  5  🚪 Exit                                             │
└─────────────────────────────────────────────────────────┘
```

#### 9. VM Creation Progress

```
┌─────────────────────────────────────────────────────────┐
│ 🚀 Creating VM...                                       │
├─────────────────────────────────────────────────────────┤
│                                                         │
│ [████████████████████████████████████████] 85%          │
│                                                         │
│ Current step: Attaching cloud-init ISO...               │
│                                                         │
└─────────────────────────────────────────────────────────┘
```

#### 10. Success

```
┌─────────────────────────────────────────────────────────┐
│ ✅ VM Created Successfully!                             │
├─────────────────────────────────────────────────────────┤
│                                                         │
│ VM ID: 100                                              │
│ VM Name: web-server-01                                  │
│ IP Address: 10.0.0.100                                  │
│                                                         │
│ Next steps:                                             │
│  • VM will start automatically                          │
│  • Cloud-init will configure the system                 │
│  • SSH will be available in ~2 minutes                  │
│                                                         │
│ Connect via SSH:                                        │
│   ssh admin@10.0.0.100                                  │
│                                                         │
├─────────────────────────────────────────────────────────┤
│  1  🆕 Create Another VM                                │
│  2  🏠 Main Menu                                        │
│  3  🚪 Exit                                             │
└─────────────────────────────────────────────────────────┘
```

---

## Navigation

### Navigation Controls

| Key | Action |
|-----|--------|
| **↑/↓** | Move selection up/down |
| **Enter** | Confirm selection |
| **Tab** | Move between fields |
| **Esc** | Go back / Cancel |
| **Space** | Toggle checkbox (where applicable) |

### Navigation Buttons

| Button | Description |
|--------|-------------|
| **🔙 Back** | Return to previous screen |
| **🏠 Main Menu** | Return to main menu |
| **🚪 Exit** | Exit wizard (with confirmation) |
| **💾 Save & Exit** | Save configuration and exit |

### Breadcrumb Navigation

The wizard maintains navigation history:
```
Main Menu → Create VM → Network Configuration → IPv4 address
```

Press **Esc** to go back one level.

---

## Configuration Review

### Edit Configuration

From the review screen, the modify menu (code titles) is:

```
 1  Create VM with this configuration
 2  Modify Basic Settings (Step 1)
 3  Modify Hardware Settings (Step 2)
 4  Modify Storage Settings (Step 3)
 5  Modify Network Settings (Step 4)
 6  Modify User Settings (Step 5)
 7  Modify Advanced Settings (Step 6)
 8  Modify Auto-Start Settings (Step 7)
```

Review itself is labeled **Step 7/7**. Auto-start is also Step 7 on this menu.

### Save as Template

Save your configuration for reuse:

1. Select **"Save as Template"** from review screen
2. Enter template name
3. Template saved to `~/.pmx-wizard/templates/`

**Use template later:**
- Main Menu → Template Management → Load Template

---

## Wizard Features

### Auto-Detection

The wizard automatically detects:
- ✅ **Proxmox environment** - Local vs remote
- ✅ **Available nodes** - In cluster environments
- ✅ **Storage pools** - Available storage options
- ✅ **Network bridges** - Available network interfaces
- ✅ **Architecture** - AMD64 vs ARM64

### Input Validation

All inputs are validated:
- ✅ **VM ID** - Must be unique and in valid range
- ✅ **IP addresses** - Valid IPv4/IPv6 format
- ✅ **Disk size** - Sufficient space available
- ✅ **SSH keys** - Valid public key format
- ✅ **Templates** - Exist and are readable

### Smart Defaults

The wizard provides sensible defaults:
- **RAM:** 2048 MB
- **CPU Cores:** 2
- **Disk Size:** 20 GB
- **Network:** DHCP
- **Storage:** local-zfs
- **Bridge:** vmbr0

### Context-Sensitive Help

Press **F1** (where available) for context-sensitive help on any screen.

### Configuration Persistence

The wizard remembers your last configuration:
- Saved to `~/.pmx-wizard/vm-config.conf`
- Loaded automatically on next run
- Can be cleared from Advanced Options

---

## Tips & Tricks

### Quick VM Creation

For fastest VM creation:
1. Accept all defaults
2. Only change: VM ID, VM Name, SSH Key
3. Review and create

**Time:** ~30 seconds

### Batch Similar VMs

Create first VM with wizard, then:
1. Save as template
2. Use Batch Deployment with template
3. Create multiple VMs from CSV

### Keyboard Shortcuts

- **Ctrl+C** - Cancel current operation
- **Esc** - Go back
- **Tab** - Next field
- **Shift+Tab** - Previous field

### Copy/Paste in Terminal

- **Ctrl+Shift+C** - Copy
- **Ctrl+Shift+V** - Paste

---

## Troubleshooting

### Issue: Dialog not found

**Error:**
```
❌ dialog command not found
```

**Solution:**
```bash
# Ubuntu/Debian
sudo apt-get install dialog

# RHEL/Rocky/Alma
sudo dnf install dialog

# Or let wizard auto-install
./pmx-wizard.sh
```

### Issue: Terminal too small

**Error:**
```
⚠️  Terminal size too small (minimum 80x24)
```

**Solution:**
- Resize terminal window
- Or use full-screen mode

### Issue: Navigation not working

**Problem:** Arrow keys not working

**Solution:**
- Use **j/k** for up/down
- Or check terminal emulator settings

### Issue: Can't paste SSH key

**Solution:**
```bash
# Use file path instead
~/.ssh/id_rsa.pub

# Or use CLI mode
./pmx-wizard.sh --ssh-key-file ~/.ssh/id_rsa.pub
```

---

## Related Documentation

- [CLI](cli.md) — pointer to the CLI catalog
- [Batch](batch.md)
- [Templates](templates.md)
- [Networking](networking.md)

---

**Enjoy the wizard experience!** 🧙‍♂️

