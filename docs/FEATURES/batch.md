# Batch Deployment Guide

This guide explains the three methods for deploying multiple VMs with automatic IP incrementation in PMX Wizard.

---

## 📋 Table of Contents

1. [Overview](#overview)
2. [Supported Placeholders](#supported-placeholders) 🆕
3. [Method 1: Wizard Batch Deployment](#method-1-wizard-batch-deployment) ⭐ Recommended
4. [Method 2: CLI Batch Deployment](#method-2-cli-batch-deployment)
5. [Method 3: Custom Bash Scripts](#method-3-custom-bash-scripts)
6. [Comparison of Methods](#comparison-of-methods)
7. [Common Use Cases](#common-use-cases)
8. [Troubleshooting](#troubleshooting)

---

## 🎯 Overview

PMX Wizard provides three ways to deploy multiple VMs with unique IP addresses:

| Method | Difficulty | Flexibility | Best For |
|--------|-----------|-------------|----------|
| **Wizard** | ⭐ Easy | ⭐⭐ Medium | Quick deployments (1-20 VMs) |
| **CLI** | ⭐⭐ Medium | ⭐⭐⭐ High | Automation, scripts |
| **Custom Scripts** | ⭐⭐⭐ Advanced | ⭐⭐⭐⭐⭐ Full | Complex scenarios, custom logic |

---

## 🔧 Supported Placeholders

Advanced network templates support variable substitution for flexible network configuration across different subnets and environments.

### Available Placeholders

| Placeholder | Description | CLI Parameter | Default | Example Value |
|------------|-------------|---------------|---------|---------------|
| `${IPV4_ADDRESS}` | IPv4 address | `--ipv4-address` | None | `192.168.1.100` |
| `${IPV6_ADDRESS}` | IPv6 address | `--ipv6-address` | None | `2001:db8::100` |
| `${IPV4_PREFIX}` | IPv4 subnet prefix (alias) | `--ipv4-prefix` | `24` | `24`, `16`, `8` |
| `${IPV4_PREFIX}` | IPv4 subnet prefix | `--ipv4-prefix` | `24` | `24`, `16`, `8` |
| `${IPV6_PREFIX}` | IPv6 subnet prefix | `--ipv6-prefix` | `64` | `64`, `48`, `56` |
| `${IPV4_GATEWAY}` | IPv4 gateway | `--ipv4-gateway` | None | `192.168.1.1` |
| `${IPV6_GATEWAY}` | IPv6 gateway | `--ipv6-gateway` | None | `2001:db8::1` |

### Common Subnet Prefix Values

**IPv4 Prefixes:**
- `/24` (255.255.255.0) - 254 usable hosts - Standard small network
- `/16` (255.255.0.0) - 65,534 usable hosts - Medium network
- `/12` (255.240.0.0) - 1,048,574 usable hosts - Large network
- `/8` (255.0.0.0) - 16,777,214 usable hosts - Very large network

**IPv6 Prefixes:**
- `/64` - Standard subnet size (18 quintillion addresses)
- `/56` - Typical ISP allocation to customers
- `/48` - Site prefix (65,536 /64 subnets)

### Example: Deploying Across Different Subnets

```bash
# Subnet 1: 192.168.1.0/24 (small office network)
./pmx-wizard.sh --vmid 100 --vmname web-01 \
    --network-template-type advanced \
    --network-template-name kubernetes-node \
    --ipv4-address 192.168.1.10 \
    --ipv4-prefix 24 \
    --ipv4-gateway 192.168.1.1

# Subnet 2: 10.0.0.0/16 (data center network)
./pmx-wizard.sh --vmid 101 --vmname web-02 \
    --network-template-type advanced \
    --network-template-name kubernetes-node \
    --ipv4-address 10.0.0.10 \
    --ipv4-prefix 16 \
    --ipv4-gateway 10.0.0.1

# Subnet 3: 172.16.0.0/12 (cloud network)
./pmx-wizard.sh --vmid 102 --vmname web-03 \
    --network-template-type advanced \
    --network-template-name kubernetes-node \
    --ipv4-address 172.16.0.10 \
    --ipv4-prefix 12 \
    --ipv4-gateway 172.16.0.1
```

### Template Example with Placeholders

```yaml
version: 2
ethernets:
  primary-interface:
    match:
      name: "en*"
    addresses:
      - ${IPV4_ADDRESS}/${IPV4_PREFIX}
      - ${IPV6_ADDRESS}/${IPV6_PREFIX}
    routes:
      - to: default
        via: ${IPV4_GATEWAY}
      - to: default
        via: ${IPV6_GATEWAY}
    nameservers:
      addresses:
        - 8.8.8.8
        - 1.1.1.1
```

**See Also:**
- [Advanced Network Templates Guide](../advanced/NETWORK_TEMPLATES.md)
- [CLI Arguments Reference](../reference/CLI_ARGUMENTS.md)

---

## 🖥️ Method 1: Wizard Batch Deployment

### ⭐ Recommended for Most Users

The wizard provides an interactive, user-friendly way to deploy multiple VMs with automatic IP incrementation.

### Prerequisites

1. **Create a VM template** that uses an advanced network template
2. **Ensure network template has IP placeholders** (`${IPV4_ADDRESS}`, `${IPV6_ADDRESS}`)

### Step-by-Step Guide

#### Step 1: Start Wizard

```bash
./pmx-wizard.sh
```

#### Step 2: Navigate to Batch Deployment

- Main Menu → Option 5: "📦 Batch VM Deployment"
- Select Option 3: "📋 Create multiple VMs from template"

#### Step 3: Select VM Template

Choose a template that uses an advanced network template with IP placeholders.

#### Step 4: Configure IP Incrementation

**Wizard asks:** "Do you want to use automatic IP incrementation?"

Choose **Yes**, then provide:

**IPv4 Configuration:**
```
Enter starting IPv4 address: 192.168.1.100

Each VM will increment the last octet:
• VM 1: 192.168.1.100
• VM 2: 192.168.1.101
• VM 3: 192.168.1.102
```

**IPv6 Configuration (if template supports it):**
```
Enter starting IPv6 address: 2001:db8::100

Each VM will increment the last segment:
• VM 1: 2001:db8::100
• VM 2: 2001:db8::101
• VM 3: 2001:db8::102
```

#### Step 5: Configure Batch Parameters

- **Base VM name:** `web-server` (becomes web-server-01, web-server-02, etc.)
- **Starting VM ID:** `200`
- **Number of VMs:** `5`

#### Step 6: Confirm Deployment

Review the summary:

```
Create 5 VMs from template?

Template: web-server-template
Base name: web-server
Starting ID: 200
Ending ID: 204

Template Settings:
• RAM: 4096MB
• CPU: 2 cores
• Storage: local-lvm
• Disk: 32G
• Bridge: vmbr0

IP Incrementation:
• IPv4: 192.168.1.100 - 192.168.1.104
• IPv6: 2001:db8::100 - 2001:db8::104

Proceed?
```

#### Step 7: Watch Progress

```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
📦 Batch Creation: VM 1 of 5
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
   VM ID: 200
   VM Name: web-server-01
   Target Node: pve
   IPv4: 192.168.1.100
   IPv6: 2001:db8::100
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

✅ VM 200 (web-server-01) created successfully!
   IPv4: 192.168.1.100
   IPv6: 2001:db8::100
```

### Advantages

✅ No scripting required  
✅ Interactive prompts guide you  
✅ IP range preview before creation  
✅ Progress display shows IP assignments  
✅ Summary shows all created VMs  
✅ Error handling built-in  

### Limitations

⚠️ Maximum 20 VMs per batch  
⚠️ Only +1 increment (no custom steps)  
⚠️ Sequential IPs only (no subnet-based)  

---

## 💻 Method 2: CLI Batch Deployment

### For Automation and Scripts

Use CLI mode with bash loops for automated deployments.

### Basic Example

```bash
#!/bin/bash

for i in {0..4}; do
    ./pmx-wizard.sh \
        --non-interactive \
        --vmid $((200 + i)) \
        --vmname "web-server-$(printf "%02d" $((i + 1)))" \
        --ram 4096 \
        --cpucores 2 \
        --network-template-type advanced \
        --network-template-name dual-stack-server \
        --ipv4-address "192.168.1.$((100 + i))" \
        --ipv6-address "2001:db8::$((100 + i))" \
        --ssh-key-file ~/.ssh/id_rsa.pub \
        --auto-start
done
```

### With Error Handling

```bash
#!/bin/bash

SUCCESS=0
FAILED=0

for i in {0..4}; do
    VMID=$((200 + i))
    VMNAME="web-server-$(printf "%02d" $((i + 1)))"
    IPV4="192.168.1.$((100 + i))"
    
    echo "Deploying $VMNAME with $IPV4..."
    
    if ./pmx-wizard.sh \
        --non-interactive \
        --vmid "$VMID" \
        --vmname "$VMNAME" \
        --network-template-type advanced \
        --network-template-name dual-stack-server \
        --ipv4-address "$IPV4" \
        --ssh-key-file ~/.ssh/id_rsa.pub; then
        
        echo "✅ $VMNAME deployed successfully"
        ((SUCCESS++))
    else
        echo "❌ $VMNAME deployment failed"
        ((FAILED++))
    fi
done

echo ""
echo "Results: $SUCCESS success, $FAILED failed"
```

### Advantages

✅ Full automation  
✅ Can be integrated into larger scripts  
✅ No VM count limit  
✅ Can customize increment logic  
✅ Can add conditional logic  

### Limitations

⚠️ Requires bash scripting knowledge  
⚠️ No built-in progress display  
⚠️ Manual error handling needed  

---

## 🔧 Method 3: Custom Bash Scripts

### For Complex Scenarios

Write custom scripts for advanced use cases.

### Example: Skip Increment (+10)

```bash
#!/bin/bash

# Deploy VMs with IPs: .100, .110, .120, .130, .140
for i in {0..4}; do
    VMID=$((300 + i))
    VMNAME="db-server-$((i + 1))"
    IPV4="10.0.0.$((100 + i * 10))"
    
    ./pmx-wizard.sh \
        --non-interactive \
        --vmid "$VMID" \
        --vmname "$VMNAME" \
        --network-template-type advanced \
        --network-template-name ipv4-only-server \
        --ipv4-address "$IPV4" \
        --ram 8192 \
        --cpucores 4
done
```

### Example: Subnet-Based Increment

```bash
#!/bin/bash

# Deploy VMs across subnets: 192.168.1.10, 192.168.2.10, 192.168.3.10
for i in {0..4}; do
    VMID=$((400 + i))
    VMNAME="app-server-$((i + 1))"
    IPV4="192.168.$((1 + i)).10"
    
    ./pmx-wizard.sh \
        --non-interactive \
        --vmid "$VMID" \
        --vmname "$VMNAME" \
        --network-template-type advanced \
        --network-template-name ipv4-only-server \
        --ipv4-address "$IPV4"
done
```

### Ready-Made Scripts

See `docs/examples/batch-deployment/` for:
- `simple-batch.sh` - Basic deployment with progress display
- `advanced-strategies.sh` - Multiple increment patterns
- `kubernetes-cluster.sh` - Complete K8s cluster deployment

### Advantages

✅ Complete flexibility  
✅ Custom increment logic  
✅ Complex conditional logic  
✅ Integration with other tools  
✅ Reusable for similar deployments  

### Limitations

⚠️ Requires advanced bash knowledge  
⚠️ More code to maintain  
⚠️ Need to handle all edge cases  

---

## 📊 Comparison of Methods

| Feature | Wizard | CLI Loop | Custom Script |
|---------|--------|----------|---------------|
| **Ease of Use** | ⭐⭐⭐⭐⭐ | ⭐⭐⭐ | ⭐⭐ |
| **Setup Time** | 2 min | 5 min | 15 min |
| **Flexibility** | Low | Medium | High |
| **Max VMs** | 20 | Unlimited | Unlimited |
| **IP Patterns** | +1 only | Custom | Any |
| **Error Handling** | Built-in | Manual | Manual |
| **Progress Display** | Yes | No | Custom |
| **Reusability** | No | Medium | High |

### When to Use Each Method

**Use Wizard when:**
- Deploying 1-20 VMs
- Need quick deployment
- Want guided experience
- Sequential IPs are sufficient

**Use CLI Loop when:**
- Automating deployments
- Need >20 VMs
- Want simple custom increment
- Integrating with other scripts

**Use Custom Script when:**
- Complex IP patterns needed
- Deploying across subnets
- Need conditional logic
- Want reusable solution

---

## 🎯 Common Use Cases

### Use Case 1: Web Server Farm (5 servers)

**Method:** Wizard  
**Why:** Quick, simple, sequential IPs

**Steps:**
1. Wizard → Batch Deployment
2. Select web-server template
3. IPv4: 192.168.1.100
4. Count: 5

**Result:** web-server-01 through web-server-05

### Use Case 2: Database Cluster (10 servers with reserved IPs)

**Method:** CLI Loop with skip increment  
**Why:** Need IP gaps for future expansion

**Script:**
```bash
for i in {0..9}; do
    ./pmx-wizard.sh --vmid $((300+i)) \
        --vmname "db-$((i+1))" \
        --ipv4-address "10.0.0.$((100 + i * 10))"
done
```

**Result:** IPs .100, .110, .120, ... .190

### Use Case 3: Kubernetes Cluster (3 masters + 10 workers)

**Method:** Custom Script  
**Why:** Different specs for masters vs workers

**Script:** See `docs/examples/batch-deployment/kubernetes-cluster.sh`

**Result:** 
- Masters: 10.0.0.10-12 (8GB RAM, 4 cores)
- Workers: 10.0.0.20-29 (16GB RAM, 8 cores)

---

## 🔍 Troubleshooting

### VM ID Conflicts

**Problem:** "VM ID already exists" error

**Solution:**
```bash
# Check existing VMs
qm list

# Use different starting ID
# Or destroy conflicting VMs first
```

### IP Address Conflicts

**Problem:** VMs created but network not working

**Solution:**
- Verify IP range is available on your network
- Check for DHCP conflicts
- Use `ping` to test IPs before deployment

### Template Not Found

**Problem:** "Network template not found" error

**Solution:**
```bash
# List available templates
ls ~/.pmx-wizard/network-templates/advanced/

# Copy example templates
cp docs/examples/network-templates/*.yaml \
   ~/.pmx-wizard/network-templates/advanced/
```

### Batch Deployment Stops Midway

**Problem:** Some VMs created, then deployment stops

**Solution:**
- Check debug logs: `~/.pmx-wizard/debug.log`
- Verify Proxmox node has resources (RAM, disk)
- Check network connectivity to Proxmox
- Resume from last successful VM ID

---

## 📚 Related Documentation

- **Network Templates:** `docs/FEATURES/networking.md`
- **IP Override Reference:** `docs/reference/IP_OVERRIDE.md`
- **Example Scripts:** `docs/examples/batch-deployment/`
- **CLI Arguments:** `docs/reference/CLI_ARGUMENTS.md`

---

## 💡 Best Practices

1. **Test with 2-3 VMs first** before large deployments
2. **Check VM IDs** don't conflict with existing VMs
3. **Verify IP ranges** are available on your network
4. **Use descriptive names** (e.g., `web-prod-01` not `vm1`)
5. **Document your deployments** (save scripts, note IP ranges)
6. **Monitor resources** during large deployments
7. **Have rollback plan** (know how to delete VMs quickly)

---

## 🎓 Next Steps

- Learn about [Network Templates](networking.md)
- See [IP Override Reference](../reference/IP_OVERRIDE.md)
- Try [Example Scripts](../examples/batch-deployment/)
- Read [CLI Arguments Reference](../reference/CLI_ARGUMENTS.md)

