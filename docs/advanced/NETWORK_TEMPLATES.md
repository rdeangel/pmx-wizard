# Advanced Network Templates Guide

**PMX Wizard** supports advanced network templates for complex networking scenarios. This guide covers creating and using advanced network templates with dynamic IP substitution.

---

## 📋 Table of Contents

- [Template Types](#template-types)
- [Simple vs Advanced Templates](#simple-vs-advanced-templates)
- [Creating Advanced Templates](#creating-advanced-templates)
- [Using Advanced Templates](#using-advanced-templates)
- [IP Address Substitution](#ip-address-substitution)
- [Template Examples](#template-examples)

---

## Template Types

PMX Wizard supports two types of network templates:

| Type | Format | Location | Use Case |
|------|--------|----------|----------|
| **Simple** | Bash variables | `~/.pmx-wizard/network-templates/simple/` | Static network configs |
| **Advanced** | Cloud-init YAML | `~/.pmx-wizard/network-templates/advanced/` | Dynamic configs with placeholders |

---

## Simple vs Advanced Templates

### Simple Templates

**Format:** Bash variable file (`.conf`)

**Location:** `~/.pmx-wizard/network-templates/simple/`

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

**Use case:** Fixed IP addresses, no dynamic substitution needed

**See also:** [Network Templates Guide](../FEATURES/networking.md) for simple template details

### Advanced Templates

**Format:** Cloud-init network configuration YAML

**Location:** `~/.pmx-wizard/network-templates/advanced/`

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

**Use case:** Dynamic IP substitution, complex network configs, multiple interfaces

---

## Creating Advanced Templates

### Step 1: Create Template File

```bash
# Create template directory if it doesn't exist
mkdir -p ~/.pmx-wizard/network-templates/advanced

# Create template file
nano ~/.pmx-wizard/network-templates/advanced/my-template.yaml
```

### Step 2: Write Cloud-Init Network Config

**Basic template with IP substitution:**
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

**Advanced template with multiple interfaces:**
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
  eth1:
    addresses:
      - 192.168.100.${IP_LAST_OCTET}/24
    routes:
      - to: 192.168.100.0/24
        via: 192.168.100.1
```

**Template with VLANs:**
```yaml
version: 2
ethernets:
  eth0:
    addresses:
      - ${IPV4_ADDRESS}/24
vlans:
  vlan100:
    id: 100
    link: eth0
    addresses:
      - 10.100.0.${IP_LAST_OCTET}/24
```

### Step 3: Test Template

```bash
# Test with IP substitution
./pmx-wizard.sh \
  --vmid 100 \
  --vmname test-vm \
  --network-template-type advanced \
  --network-template-name my-template \
  --ipv4-address 10.0.0.50 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

---

## Using Advanced Templates

### Method 1: CLI Arguments

```bash
./pmx-wizard.sh \
  --vmid 107 \
  --vmname k8s-node-01 \
  --network-template-type advanced \
  --network-template-name kubernetes-node \
  --ipv4-address 10.0.0.50 \
  --ram 4096 \
  --cpucores 2 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

**Required arguments:**
- `--network-template-type advanced` - Specifies advanced template
- `--network-template-name <name>` - Template filename (without `.yaml`)
- `--ipv4-address <ip>` - IP address for substitution

### Method 2: Interactive Wizard

```bash
./pmx-wizard.sh
```

**Steps:**
1. Select "Create new VM"
2. Choose "Advanced network template"
3. Select template from list
4. Enter IP address when prompted

### Method 3: Batch Deployment

```bash
# Create batch CSV with IP addresses
cat > vms.csv << EOF
vmid,vmname,ip_address
101,k8s-node-01,10.0.0.51
102,k8s-node-02,10.0.0.52
103,k8s-node-03,10.0.0.53
EOF

# Deploy with advanced template
./pmx-wizard.sh --batch vms.csv \
  --network-template-type advanced \
  --network-template-name kubernetes-node
```

---

## Variable Substitution

Advanced network templates support automatic variable substitution for flexible network configuration across different subnets and environments.

### Supported Placeholders

| Placeholder | Description | CLI Parameter | Default | Example |
|------------|-------------|---------------|---------|---------|
| `${IPV4_ADDRESS}` | IPv4 address | `--ipv4-address` | None | `192.168.1.100` |
| `${IPV6_ADDRESS}` | IPv6 address | `--ipv6-address` | None | `2001:db8::100` |
| `${IPV4_PREFIX}` | IPv4 subnet prefix (alias) | `--ipv4-prefix` | `24` | `24`, `16`, `8` |
| `${IPV4_PREFIX}` | IPv4 subnet prefix | `--ipv4-prefix` | `24` | `24`, `16`, `8` |
| `${IPV6_PREFIX}` | IPv6 subnet prefix | `--ipv6-prefix` | `64` | `64`, `48`, `56` |
| `${IPV4_GATEWAY}` | IPv4 gateway | `--ipv4-gateway` | None | `192.168.1.1` |
| `${IPV6_GATEWAY}` | IPv6 gateway | `--ipv6-gateway` | None | `2001:db8::1` |

### Example 1: Basic IPv4 with Variable Prefix

**Template:**
```yaml
version: 2
ethernets:
  eth0:
    addresses:
      - ${IPV4_ADDRESS}/${IPV4_PREFIX}
    gateway4: ${IPV4_GATEWAY}
    dhcp4: false
    dhcp6: false
```

**CLI Command (Subnet 1: /24):**
```bash
./pmx-wizard.sh --vmid 100 --vmname web-01 \
    --network-template-type advanced \
    --network-template-name my-template \
    --ipv4-address 192.168.1.10 \
    --ipv4-prefix 24 \
    --ipv4-gateway 192.168.1.1
```

**Result:**
```yaml
version: 2
ethernets:
  eth0:
    addresses:
      - 192.168.1.10/24
    gateway4: 192.168.1.1
    dhcp4: false
    dhcp6: false
```

**CLI Command (Subnet 2: /16):**
```bash
./pmx-wizard.sh --vmid 101 --vmname web-02 \
    --network-template-type advanced \
    --network-template-name my-template \
    --ipv4-address 10.0.0.10 \
    --ipv4-prefix 16 \
    --ipv4-gateway 10.0.0.1
```

**Result:**
```yaml
version: 2
ethernets:
  eth0:
    addresses:
      - 10.0.0.10/16
    gateway4: 10.0.0.1
    dhcp4: false
    dhcp6: false
```

### Example 2: Dual-Stack with All Placeholders

**Template:**
```yaml
version: 2
ethernets:
  eth0:
    addresses:
      - ${IPV4_ADDRESS}/${IPV4_PREFIX}
      - ${IPV6_ADDRESS}/${IPV6_PREFIX}
    gateway4: ${IPV4_GATEWAY}
    gateway6: ${IPV6_GATEWAY}
    nameservers:
      addresses:
        - 8.8.8.8
        - 2001:4860:4860::8888
    dhcp4: false
    dhcp6: false
```

**CLI Command:**
```bash
./pmx-wizard.sh --vmid 100 --vmname dual-stack-01 \
    --network-template-type advanced \
    --network-template-name dual-stack \
    --ipv4-address 192.168.1.100 \
    --ipv6-address 2001:db8::100 \
    --ipv4-prefix 24 \
    --ipv6-prefix 64 \
    --ipv4-gateway 192.168.1.1 \
    --ipv6-gateway 2001:db8::1
```

**Result:**
```yaml
version: 2
ethernets:
  eth0:
    addresses:
      - 192.168.1.100/24
      - 2001:db8::100/64
    gateway4: 192.168.1.1
    gateway6: 2001:db8::1
    nameservers:
      addresses:
        - 8.8.8.8
        - 2001:4860:4860::8888
    dhcp4: false
    dhcp6: false
```

### Use Case: Deploying Across Different Subnets

The prefix placeholders enable deploying VMs across different subnets with different prefix lengths using the same template:

```bash
# Small office network: 192.168.1.0/24
./pmx-wizard.sh --vmid 100 --vmname app-01 \
    --network-template-name kubernetes-node \
    --ipv4-address 192.168.1.10 --ipv4-prefix 24 --ipv4-gateway 192.168.1.1

# Data center network: 10.0.0.0/16
./pmx-wizard.sh --vmid 101 --vmname app-02 \
    --network-template-name kubernetes-node \
    --ipv4-address 10.0.0.10 --ipv4-prefix 16 --ipv4-gateway 10.0.0.1

# Cloud network: 172.16.0.0/12
./pmx-wizard.sh --vmid 102 --vmname app-03 \
    --network-template-name kubernetes-node \
    --ipv4-address 172.16.0.10 --ipv4-prefix 12 --ipv4-gateway 172.16.0.1
```

---

## Template Examples

### Example 1: Kubernetes Node

**File:** `~/.pmx-wizard/network-templates/advanced/kubernetes-node.yaml`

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
    routes:
      - to: 10.96.0.0/12  # Kubernetes service CIDR
        via: 10.0.0.1
      - to: 10.244.0.0/16  # Kubernetes pod CIDR
        via: 10.0.0.1
```

**Usage:**
```bash
./pmx-wizard.sh \
  --vmid 101 --vmname k8s-node-01 \
  --network-template-type advanced \
  --network-template-name kubernetes-node \
  --ipv4-address 10.0.0.51 \
  --ram 4096 --cpucores 2 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

### Example 2: Multi-Interface Server

**File:** `~/.pmx-wizard/network-templates/advanced/dual-nic.yaml`

```yaml
version: 2
ethernets:
  eth0:
    # Public interface
    addresses:
      - ${IPV4_ADDRESS}/24
    gateway4: 10.0.0.1
    nameservers:
      addresses:
        - 8.8.8.8
        - 8.8.4.4
  eth1:
    # Private/storage interface
    addresses:
      - 192.168.100.10/24
    routes:
      - to: 192.168.100.0/24
        via: 192.168.100.1
        metric: 200
```

**Usage:**
```bash
./pmx-wizard.sh \
  --vmid 102 --vmname storage-server \
  --network-template-type advanced \
  --network-template-name dual-nic \
  --ipv4-address 10.0.0.100 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

### Example 3: VLAN Configuration

**File:** `~/.pmx-wizard/network-templates/advanced/vlan-setup.yaml`

```yaml
version: 2
ethernets:
  eth0:
    # Trunk interface (no IP)
    dhcp4: false
vlans:
  vlan10:
    id: 10
    link: eth0
    addresses:
      - ${IPV4_ADDRESS}/24
    gateway4: 10.10.0.1
    nameservers:
      addresses:
        - 8.8.8.8
  vlan20:
    id: 20
    link: eth0
    addresses:
      - 10.20.0.10/24
```

**Usage:**
```bash
./pmx-wizard.sh \
  --vmid 103 --vmname vlan-server \
  --network-template-type advanced \
  --network-template-name vlan-setup \
  --ipv4-address 10.10.0.50 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

### Example 4: IPv6 Dual-Stack

**File:** `~/.pmx-wizard/network-templates/advanced/ipv6-dualstack.yaml`

```yaml
version: 2
ethernets:
  eth0:
    addresses:
      - ${IPV4_ADDRESS}/24
      - 2001:db8::${IP_LAST_OCTET}/64
    gateway4: 10.0.0.1
    gateway6: 2001:db8::1
    nameservers:
      addresses:
        - 8.8.8.8
        - 2001:4860:4860::8888
```

**Usage:**
```bash
./pmx-wizard.sh \
  --vmid 104 --vmname ipv6-server \
  --network-template-type advanced \
  --network-template-name ipv6-dualstack \
  --ipv4-address 10.0.0.60 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

---

## Template Management

### List Available Templates

```bash
# List advanced templates
ls -1 ~/.pmx-wizard/network-templates/advanced/

# Show template contents
cat ~/.pmx-wizard/network-templates/advanced/kubernetes-node.yaml
```

### Copy Template

```bash
# Copy existing template as starting point
cp ~/.pmx-wizard/network-templates/advanced/kubernetes-node.yaml \
   ~/.pmx-wizard/network-templates/advanced/my-custom-template.yaml

# Edit
nano ~/.pmx-wizard/network-templates/advanced/my-custom-template.yaml
```

### Delete Template

```bash
rm ~/.pmx-wizard/network-templates/advanced/old-template.yaml
```

---

## Troubleshooting

### Issue: Template not found

**Error:**
```
❌ Advanced network template not found: my-template
```

**Solution:**
```bash
# Check template exists
ls ~/.pmx-wizard/network-templates/advanced/my-template.yaml

# Verify correct name (without .yaml extension)
./pmx-wizard.sh --network-template-name my-template
```

### Issue: IP substitution not working

**Problem:** `${IPV4_ADDRESS}` appears literally in cloud-init config

**Solution:**
```bash
# Ensure --ipv4-address is provided
./pmx-wizard.sh \
  --network-template-type advanced \
  --network-template-name my-template \
  --ipv4-address 10.0.0.50  # ← Required!
```

### Issue: Invalid YAML syntax

**Error:**
```
❌ Cloud-init configuration failed
```

**Solution:**
```bash
# Validate YAML syntax
yamllint ~/.pmx-wizard/network-templates/advanced/my-template.yaml

# Or use Python
python3 -c "import yaml; yaml.safe_load(open('~/.pmx-wizard/network-templates/advanced/my-template.yaml'))"
```

### Debug Template Application

```bash
# Enable debug mode
./pmx-wizard.sh --debug \
  --network-template-type advanced \
  --network-template-name my-template \
  --ipv4-address 10.0.0.50

# Check cloud-init config in VM
ssh user@10.0.0.50
sudo cat /var/lib/cloud/instance/network-config
```

---

## Related Documentation

- [Network Templates Guide](../FEATURES/networking.md) - Simple templates
- [Network Configuration Guide](../FEATURES/networking.md) - Manual network setup
- [Cloud-Init Guide](../FEATURES/templates.md) - Cloud-init basics
- [Batch Deployment Guide](../FEATURES/batch.md) - Batch VM creation

---

**Master advanced networking!** 🌐

