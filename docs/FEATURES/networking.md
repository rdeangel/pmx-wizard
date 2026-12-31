# Network Configuration Guide

**PMX Wizard** supports flexible network configuration including DHCP, static IP, and network templates. This guide covers all network configuration options.

---

## 📋 Table of Contents

- [Network Modes](#network-modes)
- [DHCP Configuration](#dhcp-configuration)
- [Static IP Configuration](#static-ip-configuration)
- [Network Templates](#network-templates)
- [VLAN Configuration](#vlan-configuration)
- [IPv6 Configuration](#ipv6-configuration)

---

## Network Modes

PMX Wizard supports four network configuration modes:

| Mode | Description | Use Case |
|------|-------------|----------|
| **DHCP** | Automatic IP assignment | Development, testing |
| **Static IP** | Manual IP configuration | Production servers |
| **Simple Template** | Predefined network configs | Standardized deployments |
| **Advanced Template** | Dynamic network configs with placeholders | Complex networking, batch deployments |

---

## DHCP Configuration

### Overview

DHCP mode automatically assigns IP addresses from your network's DHCP server.

### Wizard Mode

```
┌─────────────────────────────────────────────────────────┐
│ Network Configuration:                                   │
├─────────────────────────────────────────────────────────┤
│  1  DHCP (automatic)  ← Select this                     │
│  2  Static IP (manual)                                  │
│  3  Simple network template                             │
│  4  Advanced network template                           │
└─────────────────────────────────────────────────────────┘
```

### CLI Mode

```bash
# DHCP is the default, no additional parameters needed
./pmx-wizard.sh \
  --vmid 100 \
  --vmname test-vm \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

### Advantages

- ✅ **Simple** - No manual configuration
- ✅ **Fast** - Quick deployment
- ✅ **Flexible** - Easy to move VMs

### Disadvantages

- ⚠️ **Unpredictable IPs** - IP may change on reboot
- ⚠️ **Requires DHCP server** - Must have working DHCP
- ⚠️ **Not ideal for servers** - Production servers need static IPs

---

## Static IP Configuration

### Overview

Static IP mode assigns a fixed IP address to the VM.

### Wizard Mode

```
┌─────────────────────────────────────────────────────────┐
│ Network Configuration:                                   │
├─────────────────────────────────────────────────────────┤
│  1  DHCP (automatic)                                    │
│  2  Static IP (manual)  ← Select this                   │
│  3  Simple network template                             │
│  4  Advanced network template                           │
└─────────────────────────────────────────────────────────┘
```

**Then enter:**
```
IP Address: 10.0.0.100
Subnet Mask (CIDR): 24
Gateway: 10.0.0.1
DNS 1: 8.8.8.8
DNS 2: 8.8.4.4 (optional)
```

### CLI Mode

```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname web-server \
  --network-type static \
  --ipv4-address 10.0.0.100 \
  --ipv4-prefix 24 \
  --ipv4-gateway 10.0.0.1 \
  --ipv4-dns 8.8.8.8,8.8.4.4 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

### Parameters

| Parameter | Description | Example | Required |
|-----------|-------------|---------|----------|
| `--ipv4-address` | IP address | `10.0.0.100` | Yes |
| `--ipv4-prefix` | Prefix length (CIDR integer) | `24` | No (default 24) |
| `--ipv4-gateway` | Gateway IP | `10.0.0.1` | Yes |
| `--ipv4-dns` | DNS servers (comma-separated) | `8.8.8.8,8.8.4.4` | No |

### CIDR Notation

| CIDR | Subnet Mask | Usable IPs |
|------|-------------|------------|
| `/24` | 255.255.255.0 | 254 |
| `/23` | 255.255.254.0 | 510 |
| `/22` | 255.255.252.0 | 1022 |
| `/16` | 255.255.0.0 | 65534 |

### Example Configurations

**Home network:**
```bash
--ipv4-address 192.168.1.100 \
--ipv4-prefix 24 \
--ipv4-gateway 192.168.1.1 \
--ipv4-dns 192.168.1.1
```

**Corporate network:**
```bash
--ipv4-address 10.0.10.50 \
--ipv4-prefix 24 \
--ipv4-gateway 10.0.10.1 \
--ipv4-dns 10.0.10.10,10.0.10.11
```

**Data center:**
```bash
--ipv4-address 172.16.0.100 \
--ipv4-prefix 22 \
--ipv4-gateway 172.16.0.1 \
--ipv4-dns 8.8.8.8,8.8.4.4
```

---

## Network Templates

### Simple Templates

**Location:** `~/.pmx-wizard/network-templates/simple/`

**Format:** Bash variable file

**Example:** `datacenter-static.conf`
```bash
# Static network configuration for datacenter
NETWORK_MODE="static"
IPV4_ADDRESS="10.0.1.100"
SUBNET_MASK="24"
IPV4_GATEWAY="10.0.1.1"
DNS1="8.8.8.8"
DNS2="8.8.4.4"
VLAN_TAG=""
```

**Usage (CLI):**
```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname web-server \
  --network-template-type simple \
  --network-template-name datacenter-static \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

**Usage (Wizard):**
1. Select "Simple network template"
2. Choose template from list

### Advanced Templates

**Location:** `~/.pmx-wizard/network-templates/advanced/`

**Format:** Cloud-init YAML with placeholders

**Example:** `kubernetes-node.yaml` (this is **networking**, not a cloud-init stack)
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

**Usage (CLI):**
```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname k8s-node-01 \
  --network-template-type advanced \
  --network-template-name kubernetes-node \
  --ipv4-address 10.0.0.51 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

**See also:** [Advanced Network Templates Guide](../advanced/NETWORK_TEMPLATES.md)

Built-in advanced network names: `bonded-lacp`, `bridge-vlans`, `multi-interface`, **`kubernetes-node`**, `ipv6-dualstack`, `jumbo-frames`. Simple: `dhcp-default`, `datacenter-static`. Cloud-init `container-host` is a different file (docker + k3s install script).

---

## VLAN Configuration

### Overview

VLANs allow network segmentation on the same physical interface. There are three ways to put a VM on a VLAN:

| Setup | Flags | Who tags |
|---|---|---|
| SDN VNet (the VLAN is defined in Datacenter → SDN) | `--bridge <vnet>` (no `--vlan`) | Proxmox, via the VNet |
| VLAN-aware bridge | `--bridge vmbr0 --vlan 10 --vlan-mode host` | Proxmox (`net0 tag=10`) |
| Trunk to the VM | `--bridge vmbr0 --vlan 10 --vlan-mode guest` | The VM (netplan `vlan10`) |

`--vlan` without `--vlan-mode` is an error: the two modes need a different bridge setup, so the tool never guesses.

### CLI Mode

```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname vlan-server \
  --network-type static \
  --ipv4-address 10.10.0.100 \
  --ipv4-prefix 24 \
  --ipv4-gateway 10.10.0.1 \
  --ipv4-dns 8.8.8.8 \
  --vlan 10 --vlan-mode host \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

### Wizard Mode

During network configuration, choose "Configure VLAN tagging", enter the tag, then pick where it is applied:
`host` (Proxmox tags net0) or `guest` (netplan inside the VM). On an SDN VNet, skip the VLAN step.

### VLAN Examples

**Management VLAN:**
```bash
--vlan 10 --vlan-mode host --ipv4-address 10.10.0.100
```

**Production VLAN:**
```bash
--vlan 20 --vlan-mode host --ipv4-address 10.20.0.100
```

**DMZ VLAN:**
```bash
--vlan 30 --vlan-mode host --ipv4-address 10.30.0.100
```

---

## IPv6 Configuration

### Dual-Stack (IPv4 + IPv6)

**CLI Mode:**
```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname ipv6-server \
  --network-type static \
  --ipv4-address 10.0.0.100 \
  --ipv4-prefix 24 \
  --ipv4-gateway 10.0.0.1 \
  --ipv4-dns 8.8.8.8 \
  --ipv6-address 2001:db8::100 \
  --ipv6-prefix 64 \
  --ipv6-gateway 2001:db8::1 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

### IPv6-Only

Use advanced network template:

**File:** `~/.pmx-wizard/network-templates/advanced/ipv6-only.yaml`
```yaml
version: 2
ethernets:
  eth0:
    addresses:
      - ${IPV6_ADDRESS}/64
    gateway6: 2001:db8::1
    nameservers:
      addresses:
        - 2001:4860:4860::8888
        - 2001:4860:4860::8844
```

**Usage:**
```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname ipv6-vm \
  --network-template-type advanced \
  --network-template-name ipv6-only \
  --ipv6-address 2001:db8::100 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

---

## Network Bridge Configuration

### Default Bridge

Default bridge is `vmbr0`. To use a different bridge:

**CLI Mode:**
```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname test-vm \
  --bridge vmbr1 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

### Multiple Bridges

For VMs with multiple network interfaces, use advanced network templates:

**File:** `dual-nic.yaml`
```yaml
version: 2
ethernets:
  eth0:
    addresses:
      - ${IPV4_ADDRESS}/24
    gateway4: 10.0.0.1
  eth1:
    addresses:
      - 192.168.100.10/24
```

---

## Troubleshooting

### Issue: No network connectivity

**Check:**
1. **IP configuration:**
   ```bash
   ssh user@vm-ip
   ip addr show
   ```

2. **Gateway reachable:**
   ```bash
   ping 10.0.0.1
   ```

3. **DNS working:**
   ```bash
   ping google.com
   ```

### Issue: Wrong IP assigned

**DHCP mode:**
- Check DHCP server logs
- Verify DHCP range

**Static IP mode:**
- Verify cloud-init applied:
  ```bash
  sudo cat /var/lib/cloud/instance/network-config
  ```

### Issue: VLAN not working

**Check:**
1. **Proxmox bridge VLAN aware:**
   ```bash
   # On Proxmox host
   cat /etc/network/interfaces | grep vmbr0
   # Should have: bridge-vlan-aware yes
   ```

2. **Switch port configured for VLAN**

### Issue: IPv6 not working

**Check:**
1. **IPv6 enabled on host:**
   ```bash
   sysctl net.ipv6.conf.all.disable_ipv6
   # Should be 0
   ```

2. **IPv6 routing:**
   ```bash
   ip -6 route show
   ```

---

## Best Practices

### 1. Use Static IPs for Servers

```bash
# Production servers should have static IPs
--network-type static --ipv4-address 10.0.0.100 --ipv4-prefix 24 --ipv4-gateway 10.0.0.1
```

### 2. Use DHCP for Development

```bash
# Development VMs can use DHCP
# No network parameters needed
```

### 3. Use Network Templates for Consistency

```bash
# Create template once, use many times
--network-template-type simple --network-template-name production-static
```

### 4. Document IP Assignments

```bash
# Keep IP address spreadsheet
# 10.0.0.100 - web-server-01
# 10.0.0.101 - web-server-02
# 10.0.0.102 - db-server-01
```

### 5. Use VLANs for Segmentation

```bash
# Management: VLAN 10
# Production: VLAN 20
# DMZ: VLAN 30
```

---

## Subnet prefix placeholders

Folded from `docs/SUBNET_PREFIX_QUICK_REFERENCE.md`. Live IPv4 address flag is `--ipv4-address`. `kubernetes-node` here is the **advanced network** template.

| Placeholder | CLI Parameter | Default | Example |
|------------|---------------|---------|---------|
| `${IPV4_ADDRESS}` | `--ipv4-address` | None | `192.168.1.100` |
| `${IPV6_ADDRESS}` | `--ipv6-address` | None | `2001:db8::100` |
| `${IPV4_PREFIX}` | `--ipv4-prefix` | `24` | `24`, `16`, `8` |
| `${IPV6_PREFIX}` | `--ipv6-prefix` | `64` | `64`, `48`, `56` |
| `${IPV4_GATEWAY}` | `--ipv4-gateway` | None | `192.168.1.1` |
| `${IPV6_GATEWAY}` | `--ipv6-gateway` | None | `2001:db8::1` |

IPv4 prefix examples: `/24` (254 hosts), `/16`, `/12`, `/8`. IPv6: `/64` standard subnet, `/56` typical ISP, `/48` site prefix.

---

## Related Documentation

- [Advanced Network Templates Guide](../advanced/NETWORK_TEMPLATES.md) - Complex network configurations
- [Templates](templates.md) - VM templates and cloud-init YAML names
- [Wizard](wizard.md) - Interactive network setup
- [CLI](cli.md) - pointer to the CLI catalog

---

**Network like a pro!** 🌐

