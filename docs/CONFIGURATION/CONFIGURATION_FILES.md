# Configuration Files Reference

Complete reference for all configuration files and directories used by PMX Wizard.

---

## 📋 Table of Contents

- [Configuration Directory](#configuration-directory)
- [Configuration Files](#configuration-files)
- [Template Directories](#template-directories)
- [Log Files](#log-files)
- [File Formats](#file-formats)

---

## Configuration Directory

**Main directory:** `~/.pmx-wizard/`

Created automatically on first run.

### Directory Structure

```
~/.pmx-wizard/
├── vm-config.conf                    # Last VM configuration
├── templates/                        # VM templates
│   ├── web-server.conf
│   ├── database-server.conf
│   └── ...
├── cloud-init-templates/             # Cloud-init templates
│   ├── makers-favourite.yaml
│   ├── web-server.yaml
│   ├── database-server.yaml
│   └── ...
├── network-templates/                # Network templates
│   ├── simple/                       # Simple templates (bash)
│   │   ├── datacenter-static.conf
│   │   └── ...
│   ├── advanced/                     # Advanced templates (YAML)
│   │   ├── kubernetes-node.yaml
│   │   └── ...
│   └── metadata/                     # Template metadata
├── image-templates/                  # Image catalog
│   ├── catalog.conf                  # Default image catalog
│   └── custom-images.conf            # Custom images
└── batch/                            # Batch deployment files
    └── ...
```

---

## Configuration Files

### 1. vm-config.conf

**Location:** `~/.pmx-wizard/vm-config.conf`

**Purpose:** Stores last VM configuration for reuse

**Format:** Bash variable file

**Example:**
```bash
# Proxmox VM Configuration
# Created: <YYYY-MM-DD> 14:23:45
# Version: 1.0.0

# Basic VM Configuration
VMID="100"
VMNAME="web-server-01"
RAM="2048"
CPUCORES="2"
DISK_SIZE="20"
STORAGE="local-lvm"
BRIDGE="vmbr0"

# OS Image
CLI_IMAGE_ID="ubuntu-noble-amd64"

# Network Configuration
NETWORK_TYPE="static"
IPV4_ADDRESS="10.0.0.100"
IPV4_PREFIX="24"
IPV4_GATEWAY="10.0.0.1"
IPV4_DNS1="8.8.8.8"
IPV4_DNS2="8.8.4.4"

# User Configuration
USERNAME="sysadmin"
SSH_KEY="ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQ..."

# Cloud-Init Template
CLOUDINIT_TEMPLATE="makers-favourite"
```

**Usage:**
- Automatically saved after each VM creation
- Loaded on wizard startup
- Can be manually edited

---

### 2. VM Templates

**Location:** `~/.pmx-wizard/templates/*.conf`

**Purpose:** Reusable VM configurations

**Format:** Same as vm-config.conf

**Example:** `~/.pmx-wizard/templates/web-server-template.conf` (`--template web-server` loads this name)
```bash
# VM Template: web-server
# Created: <YYYY-MM-DD>
# Description: Standard web server configuration

VMID=""  # Specify at deployment
VMNAME=""  # Specify at deployment
RAM="4096"
CPUCORES="2"
DISK_SIZE="50"
STORAGE="local-zfs"
BRIDGE="vmbr0"
CLI_IMAGE_ID="ubuntu-noble-amd64"
NETWORK_TYPE="static"
IPV4_PREFIX="24"
IPV4_GATEWAY="10.0.0.1"
IPV4_DNS1="8.8.8.8"
USERNAME="webadmin"
SSH_KEY="ssh-rsa AAAAB3..."
CLOUDINIT_TEMPLATE="web-server"
```

**See also:** [Template System Guide](../FEATURES/templates.md)

---

### 3. Cloud-Init Templates

**Location:** `~/.pmx-wizard/cloud-init-templates/*.yaml`

**Purpose:** Cloud-init configuration templates

**Format:** YAML (cloud-config format)

**Example:** `~/.pmx-wizard/cloud-init-templates/web-server.yaml`
```yaml
#cloud-config
# Web Server Template

package_update: true
package_upgrade: true

packages:
  - qemu-guest-agent
  - nginx
  - certbot
  - ufw

runcmd:
  - systemctl enable nginx
  - systemctl start nginx
  - ufw allow 'Nginx Full'
  - ufw --force enable
```

**See also:** [Cloud-Init Templates Reference](../reference/CLOUD_INIT_TEMPLATES.md)

---

### 4. Network Templates

#### Simple Templates

**Location:** `~/.pmx-wizard/network-templates/simple/*.conf`

**Purpose:** Static network configurations

**Format:** Bash variable file

**Example:** `datacenter-static.conf`
```bash
# Static network configuration for datacenter
NETWORK_TYPE="static"
BRIDGE="vmbr0"
IPV4_ADDRESS="192.168.1.100"
IPV4_PREFIX="24"
IPV4_GATEWAY="192.168.1.1"
IPV4_DNS1="8.8.8.8"
IPV4_DNS2="8.8.4.4"
DNS_SEARCH="local"
MTU="1500"
VLAN_TAG=""
VMMAC=""
```

#### Advanced Templates

**Location:** `~/.pmx-wizard/network-templates/advanced/*.yaml`

**Purpose:** Dynamic network configurations with placeholders

**Format:** YAML (cloud-init network config)

**Example:** `kubernetes-node.yaml`
```yaml
version: 2
ethernets:
  eth0:
    addresses:
      - ${IPV4_ADDRESS}/24
    gateway4: 10.0.0.1
    nameservers:
      addresses:
        - 8.8.8.8
        - 8.8.4.4
```

**See also:** [Advanced Network Templates Guide](../advanced/NETWORK_TEMPLATES.md)

---

### 5. Image Catalog

**Location:** `~/.pmx-wizard/image-templates/catalog.conf`

**Purpose:** Default OS image catalog

**Format:** Pipe-separated values

**Example:**
```bash
# Proxmox VM Image Catalog
# Format: IMAGE_ID|NAME|OS_FAMILY|VERSION|ARCH|URL|CHECKSUM|DESCRIPTION

ubuntu-noble-amd64|Ubuntu 24.04 LTS (Noble)|ubuntu|24.04|amd64|https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img|sha256:abc123...|Ubuntu 24.04 LTS Noble Numbat

debian-12-amd64|Debian 12 (Bookworm)|debian|12|amd64|https://cloud.debian.org/images/cloud/bookworm/latest/debian-12-generic-amd64.qcow2|sha256:def456...|Debian 12 Bookworm

rocky-9-amd64|Rocky Linux 9|rocky|9|amd64|https://download.rockylinux.org/pub/rocky/9/images/x86_64/Rocky-9-GenericCloud-Base.latest.x86_64.qcow2||Rocky Linux 9 Enterprise
```

**Fields:**
1. `IMAGE_ID` - Unique identifier
2. `NAME` - Human-readable name
3. `OS_FAMILY` - OS family (ubuntu, debian, rocky, etc.)
4. `VERSION` - OS version
5. `ARCH` - Architecture (amd64, arm64)
6. `URL` - Download URL
7. `CHECKSUM` - SHA256 checksum (optional)
8. `DESCRIPTION` - Description

---

### 6. Custom Images

**Location:** `~/.pmx-wizard/image-templates/custom-images.conf`

**Purpose:** User-defined custom images

**Format:** Same as catalog.conf

**Example:**
```bash
# Custom Images
# Format: IMAGE_ID|NAME|OS_FAMILY|VERSION|ARCH|URL|CHECKSUM|DESCRIPTION

company-base|Company Base Image|ubuntu|22.04|amd64|https://internal-repo.company.com/base.img||Company standard base image

custom-debian|Custom Debian 12|debian|12|amd64|https://mirror.local/debian-12-custom.qcow2|sha256:xyz789...|Custom Debian 12 with pre-installed software
```

**See also:** [Custom Images Guide](../advanced/CUSTOM_IMAGES.md)

---

## Template Directories

### Templates Directory

**Location:** `~/.pmx-wizard/templates/`

**Contents:** VM template files (`.conf`)

**Management:**
```bash
# List templates
ls ~/.pmx-wizard/templates/

# Create template (`--template my-template` loads `my-template-template.conf`)
nano ~/.pmx-wizard/templates/my-template-template.conf

# Delete template
rm ~/.pmx-wizard/templates/old-template-template.conf
```

### Cloud-Init Templates Directory

**Location:** `~/.pmx-wizard/cloud-init-templates/`

**Contents:** Cloud-init template files (`.yaml`)

**Auto-generated:** 15 default templates created on first run

### Network Templates Directory

**Location:** `~/.pmx-wizard/network-templates/`

**Subdirectories:**
- `simple/` - Simple network templates
- `advanced/` - Advanced network templates
- `metadata/` - Template metadata

---

## Log Files

### Debug Logs

**Location:** `./debug_logs/proxmox_wizard_debug_YYYYMMDD_HHMMSS.log`

**Purpose:** Debug output when debug mode enabled

**Retention:** Last 10 files kept automatically

**Example:**
```
./debug_logs/proxmox_wizard_debug_20251013_142345.log
```

**Enable:**
```bash
./pmx-wizard.sh --debug-file
```

### VM Creation Logs

**Location:** `/tmp/proxmox_vm_creation_<VMID>_<timestamp>.log`

**Purpose:** VM creation process log

**Example:**
```
/tmp/proxmox_vm_creation_100_20251013_142345.log
```

**Contents:**
- VM creation steps
- Cloud-init configuration
- Network setup
- Disk operations

---

## File Formats

### Bash Variable Files

**Used for:**
- VM configuration
- VM templates
- Simple network templates

Image catalog files (`catalog.conf`, `custom-images.conf`) are **pipe-separated** rows, not bash assignments.

**Format:**
```bash
# Comments start with #
VARIABLE_NAME="value"
ANOTHER_VAR="another value"
```

**Quoting rules:**
- Always quote values
- Use single quotes for literal strings
- Use double quotes for variable expansion

### YAML Files

**Used for:**
- Cloud-init templates
- Advanced network templates

**Format:**
```yaml
# Comments start with #
key: value
nested:
  key: value
list:
  - item1
  - item2
```

**Validation:**
```bash
# Check YAML syntax
yamllint file.yaml

# Or use Python
python3 -c "import yaml; yaml.safe_load(open('file.yaml'))"
```

---

## Internal path names (not environment knobs)

These names exist **inside the script**. Exporting them does not relocate the tree. Live layout is always under `~/.pmx-wizard/` (see the [CONFIGURATION hub](README.md)).

| Name | Live path |
|------|-----------|
| `CONFIG_DIR` | `~/.pmx-wizard` |
| `CONFIG_FILE` | `~/.pmx-wizard/vm-config.conf` |
| `TEMPLATE_DIR` | `~/.pmx-wizard/templates` |
| `CLOUDINIT_TEMPLATE_DIR` | `~/.pmx-wizard/cloud-init-templates` |
| `NETWORK_TEMPLATE_DIR` | `~/.pmx-wizard/network-templates` |
| `IMAGE_TEMPLATE_DIR` | `~/.pmx-wizard/image-templates` |
| `IMAGE_CATALOG_FILE` | `~/.pmx-wizard/image-templates/catalog.conf` |
| `CUSTOM_IMAGES_FILE` | `~/.pmx-wizard/image-templates/custom-images.conf` |
| `BATCH_DIR` | `~/.pmx-wizard/batch` |
| `DEBUG_DIR` | `./debug_logs` (hardcoded) |
| `DEBUG_MAX_FILES` | `10` (hardcoded) |

`PROXMOX_*` connection variables are documented in [environment variables](ENVIRONMENT_VARIABLES.md).

---

## Backup and Migration

### Backup Configuration

```bash
# Backup entire configuration
tar -czf pmx-wizard-backup.tar.gz ~/.pmx-wizard/

# Backup specific components
tar -czf templates-backup.tar.gz ~/.pmx-wizard/templates/
tar -czf cloud-init-backup.tar.gz ~/.pmx-wizard/cloud-init-templates/
```

### Restore Configuration

```bash
# Restore entire configuration
tar -xzf pmx-wizard-backup.tar.gz -C ~/

# Restore specific components
tar -xzf templates-backup.tar.gz -C ~/.pmx-wizard/
```

### Migration to New System

```bash
# On old system
tar -czf pmx-wizard-config.tar.gz ~/.pmx-wizard/
scp pmx-wizard-config.tar.gz newhost:~

# On new system
tar -xzf pmx-wizard-config.tar.gz -C ~/
```

---

## Troubleshooting

### Issue: Configuration not loading

**Check:**
```bash
# Verify config file exists
ls -l ~/.pmx-wizard/vm-config.conf

# Check file permissions
chmod 644 ~/.pmx-wizard/vm-config.conf

# Verify syntax
bash -n ~/.pmx-wizard/vm-config.conf
```

### Issue: Template not found

**Check:**
```bash
# List templates
ls ~/.pmx-wizard/templates/

# Verify template name (without .conf)
./pmx-wizard.sh --template my-template  # Not my-template.conf
```

### Issue: Corrupted configuration

**Solution:**
```bash
# Remove corrupted config
rm ~/.pmx-wizard/vm-config.conf

# Wizard will create new default config
./pmx-wizard.sh
```

---

## Related Documentation

- [Template System Guide](../FEATURES/templates.md) - VM templates
- [Cloud-Init Templates Reference](../reference/CLOUD_INIT_TEMPLATES.md) - Cloud-init templates
- [Advanced Network Templates](../advanced/NETWORK_TEMPLATES.md) - Network templates
- [Custom Images Guide](../advanced/CUSTOM_IMAGES.md) - Image catalog

---

**Master your configuration!** ⚙️

