# Template System Guide

**PMX Wizard** includes a powerful template system for saving and reusing VM configurations. This guide covers creating, managing, and using VM templates.

---

## 📋 Table of Contents

- [Overview](#overview)
- [Creating Templates](#creating-templates)
- [Using Templates](#using-templates)
- [Managing Templates](#managing-templates)
- [Template Format](#template-format)
- [Advanced Usage](#advanced-usage)

---

## Overview

Templates allow you to save VM configurations for reuse, ensuring consistency and speeding up deployments.

**Location:** `~/.pmx-wizard/templates/`

**Benefits:**
- **Consistency** - Same configuration every time
- **Speed** - No need to re-enter parameters
- **Standardization** - Enforce organizational standards
- **Batch deployment** - Create multiple VMs from template

## Built-in cloud-init YAML (32)

Names from `initialize_cloudinit_templates()`. **`kubernetes-node` is not cloud-init** — it is an advanced **network** template (`initialize_network_templates()`).

| Name | What the YAML actually installs |
|---|---|
| `makers-favourite` | qemu-guest-agent, htop, wget, curl, git, vim, neovim, fzf, tmux, plus network tools (tcpdump, net-tools, iftop, …). Not zsh/docker in this file. |
| `web-server` | nginx, certbot, python3-certbot-nginx, ufw |
| `database-server` | default-mysql-server (MySQL on Ubuntu, MariaDB on Debian), default-mysql-client |
| `development` | git, nodejs, npm, python3, python3-flask, python3-django, docker.io, docker-compose, vim, @angular/cli via npm |
| `network-utilities` | tshark, tcpdump, nmap, iperf3, mtr, net-tools, … |
| `container-host` | docker.io, docker-compose, containerd, plus `curl -sfL https://get.k3s.io \| sh -`. kubectl comes with k3s. YAML does **not** install kubeadm/kubelet. |
| `security-hardened` | fail2ban, ufw, aide, rkhunter, chkrootkit, auditd, apparmor |
| `monitoring-server` | prometheus, prometheus-node-exporter, prometheus-alertmanager, grafana (from apt.grafana.com in runcmd) |
| `mail-server` | postfix, dovecot, spamassassin |
| `reverse-proxy` | nginx, certbot, python3-certbot-nginx — **not** haproxy in the YAML |
| `cicd-server` | openjdk-17-jre, docker.io, plus jenkins and gitlab-runner from vendor repos in runcmd |
| `vpn-server` | wireguard, wireguard-tools, openvpn, easy-rsa, ufw — not an iptables package |
| `media-server` | base tools plus runcmd install of plexmediaserver (see YAML) |
| `file-server` | samba, nfs-kernel-server, cifs-utils — **not** vsftpd |
| `backup-server` | restic, rsync, borgbackup, rclone |
| `base` | qemu-guest-agent, unattended-upgrades, chrony, fail2ban (lenient sshd jail), key-only SSH when a key is given |
| `docker-host` | docker-ce, compose and buildx plugins from download.docker.com, log rotation |
| `apt-cacher-ng` | apt-cacher-ng on :3142 (point other VMs at it with `--packages-url`) |
| `caddy-proxy` | caddy with a starter `/etc/caddy/Caddyfile` |
| `postgres` | postgresql, private-range `pg_hba`, superuser role `$USERNAME` with a generated password |
| `monitoring-agent` | prometheus-node-exporter |
| `adguard-dns` | AdGuard Home (official install script), resolved stub listener disabled |
| `bastion` | fail2ban, unattended-upgrades, SSH-only firewall, sshd hardening |
| `redis` | redis-server with a generated `requirepass` |
| `k3s-server` | k3s control plane, kubeconfig copied to `~/.kube/config` (needs `PMX_K3S_TOKEN`) |
| `k3s-agent` | k3s agent joining a server (needs `PMX_K3S_URL`, `PMX_K3S_TOKEN`) |
| `kubeadm-node` | containerd (systemd cgroup), kubelet/kubeadm/kubectl from pkgs.k8s.io, held (needs `PMX_K8S_VERSION`) |
| `tailscale-node` | tailscale, joined with an auth key (needs `PMX_TS_AUTHKEY`) |
| `wireguard-peer` | wireguard-tools, `wg0.conf`, `wg-quick@wg0` enabled (needs 5 `PMX_WG_*`) |
| `ansible-pull` | ansible-core, git, systemd timer every 30 min (needs `PMX_ANSIBLE_REPO`, `PMX_ANSIBLE_PLAYBOOK`) |
| `gitlab-runner` | docker.io, gitlab-runner registered with the docker executor (needs `PMX_RUNNER_URL`, `PMX_RUNNER_TOKEN`) |
| `forgejo-runner` | docker.io, latest forgejo-runner binary + systemd unit (needs `PMX_RUNNER_URL`, `PMX_RUNNER_TOKEN`) |

CLI: `--cloudinit-template development`. Package-level detail: [Cloud-init templates reference](../reference/CLOUD_INIT_TEMPLATES.md).

---

## Creating Templates

### Method 1: Save from Wizard

**During VM creation:**
1. Configure VM in wizard
2. At review screen, select **"Save as Template"**
3. Enter template name
4. Template saved

**After VM creation:**
1. Main Menu → Template Management
2. Select "Create New Template"
3. Configure settings
4. Save template

### Method 2: Save from CLI

```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname template-vm \
  --image-id ubuntu-noble-amd64 \
  --ram 2048 \
  --cpucores 2 \
  --ssh-key-file ~/.ssh/id_rsa.pub \
  --save-template my-template
```

**Note:** VM is created AND template is saved

### Method 3: Manual Creation

```bash
# Create template file
nano ~/.pmx-wizard/templates/my-template.conf
```

**Add configuration:**
```bash
# VM Template: my-template
# Created: <YYYY-MM-DD>

# VM Configuration
VMID=""  # Will be specified at deployment
VMNAME=""  # Will be specified at deployment
RAM="2048"
CPUCORES="2"
DISK_SIZE="20"
STORAGE="local-lvm"
BRIDGE="vmbr0"

# OS Image
CLI_IMAGE_ID="ubuntu-noble-amd64"

# Network Configuration
NETWORK_TYPE="static"
STATIC_IP=""  # Will be specified at deployment
STATIC_PREFIX="24"
IPV4_GATEWAY="10.0.0.1"
STATIC_DNS1="8.8.8.8"
STATIC_DNS2="8.8.4.4"

# User Configuration
USERNAME="sysadmin"
SSH_KEY="ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQ..."

# Cloud-Init Template
CLOUDINIT_TEMPLATE="makers-favourite"
```

---

## Using Templates

### Method 1: Wizard Mode

```bash
./pmx-wizard.sh
```

**Steps:**
1. Main Menu → Template Management
2. Select "Load Template"
3. Choose template from list
4. Modify VMID and VMNAME if needed
5. Review and create

### Method 2: CLI Mode

```bash
./pmx-wizard.sh \
  --template my-template \
  --vmid 100 \
  --vmname web-server-01
```

**Template provides:**
- RAM, CPU, Disk configuration
- Network settings
- OS image
- Cloud-init template
- SSH key

**You provide:**
- VM ID (required)
- VM Name (required)
- IP address (if template uses static IP)

### Method 3: Batch Deployment

```bash
# Create batch CSV
cat > vms.csv << EOF
vmid,vmname,ip_address
101,web-01,10.0.0.51
102,web-02,10.0.0.52
103,web-03,10.0.0.53
EOF

# Deploy with template
./pmx-wizard.sh --batch vms.csv --template my-template
```

---

## Managing Templates

### List Templates

**CLI:**
```bash
ls -1 ~/.pmx-wizard/templates/
```

**Wizard:**
1. Main Menu → Template Management
2. Select "List Templates"

### View Template Details

**CLI:**
```bash
cat ~/.pmx-wizard/templates/my-template.conf
```

**Wizard:**
1. Main Menu → Template Management
2. Select "View Template Details"
3. Choose template

### Edit Template

**CLI:**
```bash
nano ~/.pmx-wizard/templates/my-template.conf
```

**Wizard:**
1. Main Menu → Template Management
2. Select "Edit Template"
3. Choose template
4. Modify settings
5. Save

### Delete Template

**CLI:**
```bash
rm ~/.pmx-wizard/templates/my-template.conf
```

**Wizard:**
1. Main Menu → Template Management
2. Select "Delete Template"
3. Choose template
4. Confirm deletion

### Copy Template

```bash
cp ~/.pmx-wizard/templates/base-template.conf \
   ~/.pmx-wizard/templates/custom-template.conf

# Edit the copy
nano ~/.pmx-wizard/templates/custom-template.conf
```

---

## Template Format

### Basic Template Structure

```bash
# Template metadata (comments)
# VM Template: template-name
# Description: Template description
# Created: YYYY-MM-DD
# Author: Your Name

# VM Configuration
VMID=""                    # Leave empty for deployment-time specification
VMNAME=""                  # Leave empty for deployment-time specification
RAM="2048"                 # RAM in MB
CPUCORES="2"               # Number of CPU cores
DISK_SIZE="20"             # Disk size in GB
STORAGE="local-lvm"        # Storage pool
BRIDGE="vmbr0"             # Network bridge

# OS Image
CLI_IMAGE_ID="ubuntu-noble-amd64"  # Image catalog ID

# Network Configuration
NETWORK_TYPE="dhcp"        # dhcp or static
# For static IP:
# STATIC_IP=""             # Specify at deployment
# STATIC_PREFIX="24"
# IPV4_GATEWAY="10.0.0.1"
# STATIC_DNS1="8.8.8.8"
# STATIC_DNS2="8.8.4.4"

# User Configuration
USERNAME="sysadmin"
SSH_KEY="ssh-rsa AAAAB3..."  # Your SSH public key
# Or use password hash:
# PASSWORD_HASH='$6$rounds=4096$...'

# Cloud-Init Template (optional)
CLOUDINIT_TEMPLATE="makers-favourite"

# Advanced Options (optional)
# VLAN_TAG=""
# MAC_ADDRESS=""
# ARCH="amd64"
```

### Template Variables

| Variable | Description | Required | Example |
|----------|-------------|----------|---------|
| `VMID` | VM ID | No (specify at deployment) | `100` |
| `VMNAME` | VM name | No (specify at deployment) | `web-server` |
| `RAM` | RAM in MB | Yes | `2048` |
| `CPUCORES` | CPU cores | Yes | `2` |
| `DISK_SIZE` | Disk size in GB | Yes | `20` |
| `STORAGE` | Storage pool | Yes | `local-lvm` |
| `BRIDGE` | Network bridge | Yes | `vmbr0` |
| `CLI_IMAGE_ID` | Image catalog ID | Yes | `ubuntu-noble-amd64` |
| `NETWORK_TYPE` | Network type | Yes | `dhcp` or `static` |
| `USERNAME` | Username | Yes | `admin` |
| `SSH_KEY` | SSH public key | Yes* | `ssh-rsa AAAAB3...` |
| `PASSWORD_HASH` | Password hash | Yes* | `$6$rounds=4096$...` |
| `CLOUDINIT_TEMPLATE` | Cloud-init template | No | `web-server` |

*At least one authentication method (SSH_KEY or PASSWORD_HASH) is required

---

## Advanced Usage

### Template with Network Template

```bash
# Template using advanced network template
NETWORK_CONFIG_MODE="advanced_template"
NETWORK_TEMPLATE_TYPE="advanced"
NETWORK_TEMPLATE_NAME="kubernetes-node"
IPV4_ADDRESS=""  # Specify at deployment
```

**Usage:**
```bash
./pmx-wizard.sh \
  --template k8s-template \
  --vmid 101 \
  --vmname k8s-node-01 \
  --ipv4-address 10.0.0.51
```

### Template Inheritance

Create base template and specialized templates:

**Base template:** `base-server.conf`
```bash
RAM="2048"
CPUCORES="2"
DISK_SIZE="20"
STORAGE="local-lvm"
BRIDGE="vmbr0"
CLI_IMAGE_ID="ubuntu-noble-amd64"
USERNAME="sysadmin"
SSH_KEY="ssh-rsa AAAAB3..."
```

**Web server template:** `web-server.conf`
```bash
# Inherit from base-server
source ~/.pmx-wizard/templates/base-server.conf

# Override/add specific settings
RAM="4096"
CLOUDINIT_TEMPLATE="web-server"
```

**Database server template:** `db-server.conf`
```bash
# Inherit from base-server
source ~/.pmx-wizard/templates/base-server.conf

# Override/add specific settings
RAM="8192"
CPUCORES="4"
DISK_SIZE="100"
CLOUDINIT_TEMPLATE="database-server"
```

### Environment-Specific Templates

**Development:**
```bash
# dev-template.conf
RAM="2048"
CPUCORES="2"
DISK_SIZE="20"
NETWORK_TYPE="dhcp"
CLOUDINIT_TEMPLATE="development"
```

**Production:**
```bash
# prod-template.conf
RAM="8192"
CPUCORES="4"
DISK_SIZE="100"
NETWORK_TYPE="static"
CLOUDINIT_TEMPLATE="security-hardened"
```

### Template with Custom Image

```bash
# custom-image-template.conf
CLI_IMAGE_ID="company-base-image"  # From custom images catalog
RAM="4096"
CPUCORES="2"
USERNAME="company-admin"
SSH_KEY="ssh-rsa AAAAB3..."
CLOUDINIT_TEMPLATE="company-standard"
```

---

## Template Examples

### Example 1: Web Server Template

**File:** `~/.pmx-wizard/templates/web-server.conf`

```bash
# Web Server Template
# Optimized for web applications

RAM="4096"
CPUCORES="2"
DISK_SIZE="50"
STORAGE="local-lvm"
BRIDGE="vmbr0"
CLI_IMAGE_ID="ubuntu-noble-amd64"
NETWORK_TYPE="static"
STATIC_PREFIX="24"
IPV4_GATEWAY="10.0.0.1"
STATIC_DNS1="8.8.8.8"
STATIC_DNS2="8.8.4.4"
USERNAME="webadmin"
SSH_KEY="ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQ..."
CLOUDINIT_TEMPLATE="web-server"
```

**Usage:**
```bash
./pmx-wizard.sh \
  --template web-server \
  --vmid 101 \
  --vmname web-01 \
  --ipv4-address 10.0.0.101
```

### Example 2: Database Server Template

**File:** `~/.pmx-wizard/templates/database-server.conf`

```bash
# Database Server Template
# High performance database configuration

RAM="16384"
CPUCORES="8"
DISK_SIZE="200"
STORAGE="local-lvm"
BRIDGE="vmbr0"
CLI_IMAGE_ID="debian-12-amd64"
NETWORK_TYPE="static"
STATIC_PREFIX="24"
IPV4_GATEWAY="10.0.0.1"
STATIC_DNS1="8.8.8.8"
USERNAME="dbadmin"
SSH_KEY="ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQ..."
CLOUDINIT_TEMPLATE="database-server"
```

### Example 3: Kubernetes Node Template

**File:** `~/.pmx-wizard/templates/k8s-node.conf`

```bash
# Kubernetes Node Template
# For Kubernetes cluster nodes

RAM="4096"
CPUCORES="2"
DISK_SIZE="50"
STORAGE="local-lvm"
BRIDGE="vmbr0"
CLI_IMAGE_ID="ubuntu-noble-amd64"
NETWORK_CONFIG_MODE="advanced_template"
NETWORK_TEMPLATE_TYPE="advanced"
NETWORK_TEMPLATE_NAME="kubernetes-node"
USERNAME="k8s-admin"
SSH_KEY="ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQ..."
CLOUDINIT_TEMPLATE="container-host"
```

**Usage:**
```bash
# Create 3 Kubernetes nodes
for i in {1..3}; do
  ./pmx-wizard.sh \
    --template k8s-node \
    --vmid $((100 + i)) \
    --vmname "k8s-node-0$i" \
    --ipv4-address "10.0.0.$((50 + i))" \
    --batch
done
```

---

## Troubleshooting

### Issue: Template not found

**Error:**
```
❌ Template not found: my-template
```

**Solution:**
```bash
# Check template exists
ls ~/.pmx-wizard/templates/my-template.conf

# Verify correct name (without .conf extension)
./pmx-wizard.sh --template my-template
```

### Issue: Missing required fields

**Error:**
```
❌ Template missing required field: SSH_KEY
```

**Solution:**
```bash
# Edit template and add missing field
nano ~/.pmx-wizard/templates/my-template.conf

# Add:
SSH_KEY="ssh-rsa AAAAB3..."
```

### Issue: Template syntax error

**Error:**
```
❌ Failed to load template
```

**Solution:**
```bash
# Check for syntax errors
bash -n ~/.pmx-wizard/templates/my-template.conf

# Common issues:
# - Missing quotes
# - Unescaped special characters
# - Invalid variable names
```

---

## Best Practices

### 1. Use Descriptive Names

```bash
# Good
web-server-production.conf
k8s-worker-node.conf
database-server-dev.conf

# Avoid
template1.conf
test.conf
```

### 2. Add Comments

```bash
# Web Server Template
# Purpose: Production web servers
# Maintained by: DevOps Team
# Last updated: <YYYY-MM-DD>
```

### 3. Leave VMID and VMNAME Empty

```bash
# Allow specification at deployment
VMID=""
VMNAME=""
```

### 4. Version Control Templates

```bash
# Store templates in git
cd ~/.pmx-wizard/templates
git init
git add *.conf
git commit -m "Initial templates"
```

### 5. Test Templates

```bash
# Test template before production use
./pmx-wizard.sh \
  --template my-template \
  --vmid 999 \
  --vmname test-template \
  --batch

# Verify VM works
# Delete test VM
./pmx-wizard.sh --delete-only --vmid 999
```

---

## Related Documentation

- [Wizard](wizard.md)
- [CLI](cli.md)
- [Batch](batch.md)
- [Cloud-init YAML names](#built-in-cloud-init-yaml-15)

---

**Standardize your deployments!** 📋

