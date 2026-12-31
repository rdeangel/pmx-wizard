# Cloud-Init Templates Reference

Complete reference for all 32 built-in cloud-init templates included with PMX Wizard.

Please see [Cloud-Init Guide](../FEATURES/templates.md) for more information on using cloud-init templates.

DISCLAIMER: These templates are not meant to serve as a working example but rather as an example of what is possible. They are not guaranteed to work and may require additional configuration.

---

## 📋 Table of Contents

- [Template Overview](#template-overview)
- [Template Details](#template-details)
- [Usage](#usage)
- [Customization](#customization)

---

## Template Overview

**Location:** `~/.pmx-wizard/cloud-init-templates/`

All templates are automatically created on first run of PMX Wizard.

### Quick Reference

| Template | Primary Use | Key Packages | Firewall |
|----------|-------------|--------------|----------|
| **makers-favourite** | General purpose | htop, git, vim, neovim, fzf, tmux, network tools | No |
| **web-server** | Web hosting | nginx, certbot | Yes (80, 443, SSH) |
| **database-server** | Database hosting | default-mysql-server | Yes (3306, SSH) |
| **development** | Development work | git, nodejs, python3, docker | No |
| **network-utilities** | Network analysis | tcpdump, nmap, wireshark, iftop | No |
| **container-host** | Container runtime | docker, containerd, k3s install script (ships kubectl) | No |
| **security-hardened** | Security-focused | fail2ban, ufw, aide, auditd | Yes (SSH only) |
| **monitoring-server** | Monitoring/metrics | prometheus, grafana, node-exporter | Yes (9090, 3000) |
| **mail-server** | Email server | postfix, dovecot | Yes (25, 587, 993) |
| **reverse-proxy** | Reverse proxy | nginx, certbot | Yes (80, 443) |
| **cicd-server** | CI/CD pipeline | jenkins, gitlab-runner, docker | Yes (8080) |
| **vpn-server** | VPN gateway | wireguard, openvpn | Yes (51820, 1194) |
| **media-server** | Media streaming | plexmediaserver (runcmd apt install) | Yes (32400, SSH) |
| **file-server** | File sharing | samba, nfs-kernel-server | Yes (445, 2049, SSH) |
| **backup-server** | Backup/recovery | restic, borgbackup, rsync | Yes (SSH) |

---

## Template Details

### 1. makers-favourite

**Description:** Recommended general-purpose template with essential tools and custom bash configuration.

**Packages:**
- `qemu-guest-agent` - Proxmox integration
- `htop` - Process viewer
- `wget`, `curl` - Download tools
- `git` - Version control
- `vim`, `neovim` - Text editors
- `fzf` - Fuzzy finder
- `tmux` - Terminal multiplexer
- `tcpdump`, `net-tools`, `iftop`, `nethogs`, `vnstat` - Network tools
- `tshark`, `wireshark-common`, `iptraf-ng`, `bmon` - Network analysis

**Features:**
- Custom colored bash prompt with git integration
- Enhanced LS_COLORS
- FZF key bindings
- Neovim as default editor

**Usage:**
```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname general-vm \
  --cloudinit-template makers-favourite \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

---

### 2. web-server

**Description:** Web server with nginx and SSL certificate support.

**Packages:**
- `qemu-guest-agent`
- `nginx` - Web server
- `certbot`, `python3-certbot-nginx` - SSL certificates
- `ufw` - Firewall
- `htop`, `curl`, `wget`

**Firewall Rules:**
- Port 80 (HTTP)
- Port 443 (HTTPS)
- Port 22 (SSH)

**Features:**
- Nginx auto-start
- UFW firewall enabled
- Default welcome page

**Usage:**
```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname web-server-01 \
  --cloudinit-template web-server \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

---

### 3. database-server

**Description:** MySQL database server with security hardening.

**Packages:**
- `qemu-guest-agent`
- `default-mysql-server`, `default-mysql-client` (MySQL on Ubuntu, MariaDB on Debian)
- `ufw` - Firewall
- `htop`

**Firewall Rules:**
- Port 3306 (MySQL)
- Port 22 (SSH)

**Features:**
- MySQL auto-start
- No `mysql_secure_installation` (interactive). Root uses unix_socket auth
- UFW firewall enabled

**Usage:**
```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname db-server-01 \
  --cloudinit-template database-server \
  --ram 4096 \
  --cpucores 4 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

---

### 4. development

**Description:** Full development environment with multiple language support.

**Packages:**
- `qemu-guest-agent`
- `git` - Version control
- `nodejs`, `npm` - JavaScript runtime
- `python3`, `python3-pip` - Python
- `docker.io`, `docker-compose` - Containers
- `vim` - Text editor
- `python3-flask`, `python3-django`, `python3-venv` (apt, not pip: PEP 668)

**Features:**
- Docker auto-start
- User added to docker group
- Angular CLI installed globally
- Flask and Django installed

**Usage:**
```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname dev-machine \
  --cloudinit-template development \
  --ram 4096 \
  --cpucores 2 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

---

### 5. network-utilities

**Description:** Comprehensive network analysis and monitoring tools.

**Packages:**
- `qemu-guest-agent`
- `tshark`, `wireshark-common` - Packet analysis
- `tcpdump` - Packet capture
- `nmap` - Network scanner
- `netcat-openbsd`, `socat` - Network utilities
- `iftop`, `nethogs`, `iptraf-ng`, `bmon`, `vnstat` - Traffic monitoring
- `mtr`, `traceroute`, `whois` - Network diagnostics
- `dnsutils`, `bind9-dnsutils` - DNS tools
- `iperf3`, `netperf` - Performance testing
- `ethtool`, `iproute2` - Interface management

**Usage:**
```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname network-tools \
  --cloudinit-template network-utilities \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

---

### 6. container-host

**Description:** Optimized for running containers with Docker and Kubernetes tools.

**Packages:**
- `qemu-guest-agent`
- `docker.io`, `docker-compose` - Docker
- `containerd` - Container runtime
- `kubectl` comes from k3s; runcmd runs `curl -sfL https://get.k3s.io | sh -`. YAML does not install `kubeadm`/`kubelet`.

**Features:**
- Docker auto-start
- User added to docker group
- Swap disabled (for Kubernetes)
- Container networking configured

**Usage:**
```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname container-host \
  --cloudinit-template container-host \
  --ram 4096 \
  --cpucores 2 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

---

### 7. security-hardened

**Description:** Security-focused configuration with intrusion detection and hardening.

**Packages:**
- `qemu-guest-agent`
- `fail2ban` - Intrusion prevention
- `ufw` - Firewall
- `aide` - File integrity monitoring
- `auditd` - Audit daemon
- `rkhunter`, `chkrootkit` - Rootkit detection
- `apparmor`, `apparmor-utils` - Mandatory access control

**Firewall Rules:**
- Port 22 (SSH only)
- All other ports blocked

**Features:**
- Fail2ban enabled for SSH
- UFW default deny
- AIDE database initialized
- Audit rules configured
- SSH hardened (no password auth, no root login)

**Usage:**
```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname secure-server \
  --cloudinit-template security-hardened \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

---

### 8. monitoring-server

**Description:** Monitoring and metrics collection with Prometheus and Grafana.

**Packages:**
- `qemu-guest-agent`
- `prometheus` - Metrics collection
- `grafana` - Visualization (added from apt.grafana.com in runcmd)
- `prometheus-node-exporter` - System metrics
- `prometheus-alertmanager` - Alerting

**Firewall Rules:**
- Port 9090 (Prometheus)
- Port 3000 (Grafana)
- Port 9100 (Node Exporter)
- Port 22 (SSH)

**Features:**
- Prometheus auto-start
- Grafana auto-start
- Node exporter enabled
- Basic Prometheus configuration

**Usage:**
```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname monitoring \
  --cloudinit-template monitoring-server \
  --ram 4096 \
  --cpucores 2 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

---

### 9. mail-server

**Description:** Email server with Postfix and Dovecot.

**Packages:**
- `qemu-guest-agent`
- `postfix` - SMTP server
- `dovecot-core`, `dovecot-imapd` - IMAP server
- `spamassassin` - Spam filtering
- `opendkim` - Email authentication

**Firewall Rules:**
- Port 25 (SMTP)
- Port 587 (Submission)
- Port 993 (IMAPS)
- Port 22 (SSH)

**Usage:**
```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname mail-server \
  --cloudinit-template mail-server \
  --ram 2048 \
  --cpucores 2 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

---

### 10. reverse-proxy

**Description:** Reverse proxy with nginx and HAProxy.

**Packages:**
- `qemu-guest-agent`
- `nginx` - Web server/proxy
- `haproxy` - Load balancer
- `certbot`, `python3-certbot-nginx` - SSL certificates

**Firewall Rules:**
- Port 80 (HTTP)
- Port 443 (HTTPS)
- Port 22 (SSH)

**Usage:**
```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname reverse-proxy \
  --cloudinit-template reverse-proxy \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

---

### 11. cicd-server

**Description:** CI/CD server with Jenkins and GitLab Runner.

**Packages:**
- `qemu-guest-agent`
- `jenkins` - CI/CD server
- `gitlab-runner` - GitLab CI runner
- `docker.io`, `docker-compose` - Containers
- `git` - Version control

**Firewall Rules:**
- Port 8080 (Jenkins)
- Port 22 (SSH)

**Usage:**
```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname cicd-server \
  --cloudinit-template cicd-server \
  --ram 4096 \
  --cpucores 4 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

---

### 12. vpn-server

**Description:** VPN server with WireGuard and OpenVPN.

**Packages:**
- `qemu-guest-agent`
- `wireguard`, `wireguard-tools` - Modern VPN
- `openvpn` - Traditional VPN
- `iptables-persistent` - Firewall rules

**Firewall Rules:**
- Port 51820/UDP (WireGuard)
- Port 1194/UDP (OpenVPN)
- Port 22 (SSH)

**Usage:**
```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname vpn-server \
  --cloudinit-template vpn-server \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

---

### 13. media-server

**Description:** Media streaming with Plex (from repo.plex.tv).

**Packages:**
- `qemu-guest-agent`
- `plexmediaserver` - Plex (installed in runcmd)

**Firewall Rules:**
- Port 32400 (Plex)
- Port 22 (SSH)

**Usage:**
```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname media-server \
  --cloudinit-template media-server \
  --ram 4096 \
  --disk 500 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

---

### 14. file-server

**Description:** File sharing with Samba, NFS, and FTP.

**Packages:**
- `qemu-guest-agent`
- `samba`, `samba-common-bin` - Windows file sharing
- `nfs-kernel-server` - NFS server
- `vsftpd` - FTP server

**Firewall Rules:**
- Port 445 (Samba)
- Port 2049 (NFS)
- Port 21 (FTP)
- Port 22 (SSH)

**Usage:**
```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname file-server \
  --cloudinit-template file-server \
  --ram 2048 \
  --disk 200 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

---

### 15. backup-server

**Description:** Backup and recovery with modern backup tools.

**Packages:**
- `qemu-guest-agent`
- `restic` - Modern backup tool
- `borgbackup` - Deduplicating backup
- `rsync` - File synchronization
- `rclone` - Cloud storage sync

**Firewall Rules:**
- Port 22 (SSH)

**Usage:**
```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname backup-server \
  --cloudinit-template backup-server \
  --ram 2048 \
  --disk 500 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

---

### 16–24. Server building blocks

Each targets Ubuntu 24.04 / Debian 12. Secrets the template needs (database and cache passwords) are generated on the
VM at first boot and saved to a `0600` file, because only `$VMNAME` and `$USERNAME` are substituted.

| Template | Installs | Ports opened | After first boot |
|---|---|---|---|
| `base` | qemu-guest-agent, unattended-upgrades, chrony, fail2ban | none (no firewall change) | Password SSH is disabled only if an SSH key was given |
| `docker-host` | docker-ce, docker-compose-plugin, docker-buildx-plugin (official repo) | none | Log out and back in to use `docker` without sudo |
| `apt-cacher-ng` | apt-cacher-ng | 3142, 22 | On other VMs: `--image-id ubuntu-… --packages-url http://<cache>:3142/archive.ubuntu.com/ubuntu` |
| `caddy-proxy` | caddy | 80, 443, 22 | Add a site block to `/etc/caddy/Caddyfile`, then `systemctl reload caddy` |
| `postgres` | postgresql | 5432, 22 | Connect as `$USERNAME`, password in `~/postgres-password`. Allowed from 10/8, 172.16/12, 192.168/16 |
| `monitoring-agent` | prometheus-node-exporter | none (9100 listens) | Add `<ip>:9100` to the Prometheus scrape config |
| `adguard-dns` | AdGuard Home | 53, 3000, 80, 443, 22 | Open `http://<ip>:3000` to finish setup. Give it a static IP |
| `bastion` | fail2ban, unattended-upgrades | 22 only | Use as `ssh -J $USERNAME@bastion target` |
| `redis` | redis-server | 6379, 22 | `redis-cli -a "$(sudo cat /root/redis-password)"` |

```bash
./pmx-wizard.sh --vmid 120 --vmname docker01 --image-id ubuntu-noble-amd64 \
  --cloudinit-template docker-host --ssh-key-file ~/.ssh/id_ed25519.pub --auto-start
```

### 25–32. Templates with variables (`--set`)

These need values the tool cannot invent (join tokens, keys, URLs). The template references them as `${PMX_NAME}`;
pass each with `--set PMX_NAME=value` (repeatable) or export `PMX_NAME` in the environment. The CLI stops before
touching Proxmox (also in `--dry-run`) if one is unset or contains a quote, backslash, or newline. Values are never
written to saved VM profiles, but they do end up in the VM's cloud-init data (ISO/snippet and
`/var/lib/cloud/instance/user-data.txt`), so use short-lived or scoped tokens.

| Template | Variables | After first boot |
|---|---|---|
| `k3s-server` | `PMX_K3S_TOKEN` | `kubectl get nodes` as `$USERNAME` |
| `k3s-agent` | `PMX_K3S_URL` (`https://<server>:6443`), `PMX_K3S_TOKEN` | Node shows up on the server |
| `kubeadm-node` | `PMX_K8S_VERSION` (`v1.34`) | Run `kubeadm init` or `kubeadm join` yourself |
| `tailscale-node` | `PMX_TS_AUTHKEY` | Appears in the tailnet as `$VMNAME` |
| `wireguard-peer` | `PMX_WG_PRIVKEY`, `PMX_WG_ADDRESS`, `PMX_WG_PEER_PUBKEY`, `PMX_WG_ENDPOINT`, `PMX_WG_ALLOWED_IPS` | `wg show` |
| `ansible-pull` | `PMX_ANSIBLE_REPO` (public git URL), `PMX_ANSIBLE_PLAYBOOK` | Runs at boot, then every 30 min. Playbook must target `localhost` |
| `gitlab-runner` | `PMX_RUNNER_URL`, `PMX_RUNNER_TOKEN` (`glrt-…`) | Runner online, docker executor, image `alpine:latest` |
| `forgejo-runner` | `PMX_RUNNER_URL`, `PMX_RUNNER_TOKEN` | Runner online as `$VMNAME`. Downloads the latest release |

```bash
TOKEN=$(openssl rand -hex 32)
./pmx-wizard.sh --vmid 130 --vmname k3s01 --image-id ubuntu-noble-amd64 \
  --cloudinit-template k3s-server --set PMX_K3S_TOKEN="$TOKEN" \
  --ssh-key-file ~/.ssh/id_ed25519.pub --auto-start
./pmx-wizard.sh --vmid 131 --vmname k3s02 --image-id ubuntu-noble-amd64 \
  --cloudinit-template k3s-agent --set PMX_K3S_TOKEN="$TOKEN" \
  --set PMX_K3S_URL=https://<k3s01-ip>:6443 --ssh-key-file ~/.ssh/id_ed25519.pub --auto-start
```

Your own templates can use the same mechanism: any `${PMX_NAME}` (upper case) is substituted. Plain `$var` and
`${var}` shell variables are left alone.

---

## Delivery Modes: ISO vs cicustom

PMX Wizard supports two methods for delivering cloud-init configuration data to virtual machines:

### 1. ISO CD-ROM Delivery (Default)
By default, PMX Wizard generates an ISO filesystem containing `user-data.yaml` and `network-config.yaml`:
- Uses `cloud-localds` (from `cloud-image-utils`).
- Attaches the resulting ISO image as a CD-ROM drive (`--scsi2 <storage>:iso/cloud-init-<vmid>.iso,media=cdrom`).
- Broad compatibility across standard Proxmox installations.
- Requires ISO generation utilities (`cloud-image-utils`) installed on the host running the wizard.

### 2. cicustom Snippets Delivery (`--cicustom [storage]`)
When `--cicustom [storage]` is passed (default storage: `local`), PMX Wizard uses native Proxmox snippets:
- Uploads snippets `user-<vmid>.yaml` and `network-<vmid>.yaml` to the target storage snippets directory.
- Attaches a standard Proxmox cloudinit drive (`--scsi2 <storage>:cloudinit`).
- Configures custom snippet pointers via `qm set <vmid> --cicustom` with
  `user=<storage>:snippets/user-<vmid>.yaml` and `network=<storage>:snippets/network-<vmid>.yaml`.
- **No local ISO build tools required:** avoids needing `cloud-localds` on the management client.
- When deleting a VM (`--delete-only`), local snippet files are cleaned up automatically.
- **Constraints:**
  - Requires local execution on the Proxmox node or SSH access to the target node
    (snippets cannot be uploaded via API).
  - The target storage pool must have the `snippets` content type enabled
    (`pvesm set <storage> --content <existing>,snippets`).

#### Example using cicustom:
```bash
# Use default 'local' storage snippets
./pmx-wizard.sh \
  --vmid 100 \
  --vmname web-server-01 \
  --cloudinit-template web-server \
  --cicustom

# Or target a specific snippets storage pool
./pmx-wizard.sh \
  --vmid 100 \
  --vmname web-server-01 \
  --cloudinit-template web-server \
  --cicustom pve-snippets
```

---

## Usage


### CLI Mode

```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname my-vm \
  --cloudinit-template <template-name> \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

### Wizard Mode

1. Launch wizard: `./pmx-wizard.sh`
2. Create new VM
3. Select cloud-init template from list

---

## Customization

### Modify Existing Template

```bash
# Edit template
nano ~/.pmx-wizard/cloud-init-templates/makers-favourite.yaml

# Changes take effect on next VM creation
```

### Create Custom Template

See [Cloud-Init Guide](../FEATURES/templates.md) for custom template creation.

---

## Related Documentation

- [Cloud-Init Guide](../FEATURES/templates.md) - Cloud-init basics and customization
- [CLI Arguments Reference](CLI_ARGUMENTS.md) - All CLI options
- [Wizard Mode Guide](../FEATURES/wizard.md) - Interactive template selection

---

**Choose the right template for your needs!** 📋

