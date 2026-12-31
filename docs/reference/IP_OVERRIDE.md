# IP Override Reference

Complete reference for IP address override and placeholder variable substitution in advanced network templates.

---

## 📋 Table of Contents

1. [Overview](#overview)
2. [Supported Placeholders](#supported-placeholders)
3. [CLI Parameters](#cli-parameters)
4. [Substitution Process](#substitution-process)
5. [Validation Rules](#validation-rules)
6. [Examples](#examples)
7. [Troubleshooting](#troubleshooting)

---

## 🎯 Overview

IP override allows you to use placeholder variables in advanced network templates that get replaced with actual IP addresses during VM creation. This enables:

- **Single VM deployment** with custom IPs
- **Batch deployment** with automatic IP incrementation
- **Template reusability** across different networks

---

## 🔤 Supported Placeholders

### Primary Placeholders

| Placeholder | Type | Description | Example Value | Required |
|-------------|------|-------------|---------------|----------|
| `${IPV4_ADDRESS}` | IPv4 | IPv4 address | `192.168.1.100` | No |
| `${IPV6_ADDRESS}` | IPv6 | IPv6 address | `2001:db8::100` | No |

### Optional Placeholders

| Placeholder | Type | Description | Example Value | Status |
|-------------|------|-------------|---------------|--------|
| `${IPV4_GATEWAY}` | IPv4 | IPv4 gateway | `192.168.1.1` | Supported |
| `${IPV6_GATEWAY}` | IPv6 | IPv6 gateway | `2001:db8::1` | Supported |

**Note:** Gateway placeholders are supported but not commonly used. Most templates use static gateways.

---

## 💻 CLI Parameters

### IP Override Parameters

```bash
--ipv4-address <ipv4>          # IPv4 address for ${IPV4_ADDRESS}
--ipv6-address <ipv6>        # IPv6 address for ${IPV6_ADDRESS}
```

### Network Template Parameters

```bash
--network-template-type <type>    # Template type: simple or advanced
--network-template-name <name>    # Template name (without .yaml extension)
```

### Complete Example

```bash
./pmx-wizard.sh \
    --vmid 100 \
    --vmname web-01 \
    --network-template-type advanced \
    --network-template-name dual-stack-server \
    --ipv4-address 192.168.1.100 \
    --ipv6-address 2001:db8::100 \
    --ssh-key-file ~/.ssh/id_rsa.pub
```

---

## 🔄 Substitution Process

### How It Works

1. **Template Selection:** User selects advanced network template
2. **Placeholder Detection:** Script scans template for `${IPV4_ADDRESS}` and `${IPV6_ADDRESS}`
3. **User Prompt/CLI:** User provides IP addresses (wizard or CLI)
4. **Validation:** IP addresses are validated for correct format
5. **Substitution:** Placeholders are replaced with actual values
6. **File Creation:** Final `network-config.yaml` is created with real IPs

### Substitution Logic

**Code (simplified):**
```bash
# Copy template
cp "$template_file" network-config.yaml

# Perform substitutions
if [[ -n "$IPV4_ADDRESS" ]]; then
    sed -i "s/\${IPV4_ADDRESS}/$IPV4_ADDRESS/g" network-config.yaml
fi

if [[ -n "$IPV6_ADDRESS" ]]; then
    sed -i "s/\${IPV6_ADDRESS}/$IPV6_ADDRESS/g" network-config.yaml
fi
```

### Example Transformation

**Template (before):**
```yaml
version: 2
ethernets:
  primary-interface:
    addresses:
      - ${IPV4_ADDRESS}/24
      - ${IPV6_ADDRESS}/64
    routes:
      - to: default
        via: 192.168.1.1
```

**After substitution (with --ipv4-address 192.168.1.100 --ipv6-address 2001:db8::100):**
```yaml
version: 2
ethernets:
  primary-interface:
    addresses:
      - 192.168.1.100/24
      - 2001:db8::100/64
    routes:
      - to: default
        via: 192.168.1.1
```

---

## ✅ Validation Rules

### IPv4 Validation

**Format:** `xxx.xxx.xxx.xxx`

**Rules:**
- Must match regex: `^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$`
- Each octet must be 0-255 (basic check)
- Cannot be empty if template has `${IPV4_ADDRESS}`

**Valid Examples:**
- `192.168.1.100` ✅
- `10.0.0.1` ✅
- `172.16.0.50` ✅

**Invalid Examples:**
- `192.168.1` ❌ (missing octet)
- `192.168.1.256` ❌ (octet > 255)
- `192.168.1.100/24` ❌ (includes prefix)

### IPv6 Validation

**Format:** Must contain colons `:`

**Rules:**
- Must contain at least one colon
- Supports compressed notation (`::`)
- Cannot be empty if template has `${IPV6_ADDRESS}`

**Valid Examples:**
- `2001:db8::100` ✅
- `2001:db8:0:0:0:0:0:100` ✅
- `fe80::1` ✅

**Invalid Examples:**
- `2001:db8:100` ❌ (missing colons)
- `192.168.1.100` ❌ (IPv4 format)

**Note:** Validation is basic. Invalid IPv6 addresses may pass validation but fail during cloud-init.

---

## 📝 Examples

### Example 1: Single VM with IPv4 Only

**Template:** `ipv4-only-server.yaml`
```yaml
addresses:
  - ${IPV4_ADDRESS}/24
```

**Command:**
```bash
./pmx-wizard.sh \
    --vmid 100 \
    --vmname db-01 \
    --network-template-type advanced \
    --network-template-name ipv4-only-server \
    --ipv4-address 10.0.0.10
```

**Result:**
```yaml
addresses:
  - 10.0.0.10/24
```

### Example 2: Single VM with Dual-Stack

**Template:** `dual-stack-server.yaml`
```yaml
addresses:
  - ${IPV4_ADDRESS}/24
  - ${IPV6_ADDRESS}/64
```

**Command:**
```bash
./pmx-wizard.sh \
    --vmid 100 \
    --vmname web-01 \
    --network-template-type advanced \
    --network-template-name dual-stack-server \
    --ipv4-address 192.168.1.100 \
    --ipv6-address 2001:db8::100
```

**Result:**
```yaml
addresses:
  - 192.168.1.100/24
  - 2001:db8::100/64
```

### Example 3: Batch Deployment with Auto-Increment

**Wizard Mode:**
1. Main Menu → Batch VM Deployment
2. Select template with IP placeholders
3. Choose "Yes" for IP incrementation
4. Enter starting IPs: `192.168.1.100` and `2001:db8::100`
5. Enter count: `5`

**Result:**
- VM 1: `192.168.1.100` / `2001:db8::100`
- VM 2: `192.168.1.101` / `2001:db8::101`
- VM 3: `192.168.1.102` / `2001:db8::102`
- VM 4: `192.168.1.103` / `2001:db8::103`
- VM 5: `192.168.1.104` / `2001:db8::104`

### Example 4: CLI Batch Deployment

**Script:**
```bash
for i in {0..4}; do
    ./pmx-wizard.sh \
        --non-interactive \
        --vmid $((200+i)) \
        --vmname "web-$((i+1))" \
        --network-template-type advanced \
        --network-template-name dual-stack-server \
        --ipv4-address "192.168.1.$((100+i))" \
        --ipv6-address "2001:db8::$((100+i))"
done
```

**Result:** Same as Example 3

---

## 🔍 Troubleshooting

### Placeholder Not Replaced

**Symptom:** VM has literal `${IPV4_ADDRESS}` in network config

**Causes:**
1. Forgot to provide `--ipv4-address` parameter
2. Answered "No" to IP override prompt in wizard
3. Typo in placeholder name in template

**Solution:**
```bash
# Verify you provided IP address
./pmx-wizard.sh ... --ipv4-address 192.168.1.100

# Check template has correct placeholder
grep '\${IPV4_ADDRESS}' template.yaml

# Verify spelling (case-sensitive)
```

### Invalid IP Address Error

**Symptom:** "Error: Invalid IP address format"

**Causes:**
1. Wrong format (e.g., included `/24` prefix)
2. Missing octets
3. Invalid characters

**Solution:**
```bash
# Correct format (no prefix)
--ipv4-address 192.168.1.100  # ✅

# Wrong formats
--ipv4-address 192.168.1.100/24  # ❌
--ipv4-address 192.168.1         # ❌
```

### Template Not Found

**Symptom:** "Network template file not found"

**Causes:**
1. Template doesn't exist
2. Wrong template name
3. Wrong template type (simple vs advanced)

**Solution:**
```bash
# List available templates
ls ~/.pmx-wizard/network-templates/advanced/

# Use exact filename without .yaml
--network-template-name dual-stack-server  # ✅
--network-template-name dual-stack-server.yaml  # ❌
```

### Network Not Working After Creation

**Symptom:** VM created but no network connectivity

**Causes:**
1. Wrong IP address (not in correct subnet)
2. Wrong gateway
3. IP conflict with existing device

**Solution:**
1. Check VM's network config:
   ```bash
   cat /etc/cloud/cloud.cfg.d/99-network-config.cfg
   ```

2. Verify IP is correct for your network
3. Test gateway reachability
4. Check for IP conflicts:
   ```bash
   ping 192.168.1.100  # Should not respond if IP is free
   ```

---

## 📚 Related Documentation

- **Network Templates Guide:** `docs/FEATURES/networking.md`
- **Batch Deployment Guide:** `docs/FEATURES/batch.md`
- **Example Templates:** `docs/examples/network-templates/`
- **CLI Arguments:** `docs/reference/CLI_ARGUMENTS.md`

---

## 🔧 Technical Details

### Implementation

**File:** `pmx-wizard.sh`  
**Function:** `create_network_config()`  
**Lines:** ~5175-5212

**Substitution Code:**
```bash
# Perform variable substitutions if variables are set
if [[ -n "$IPV4_ADDRESS" ]]; then
    debug_log "Substituting \${IPV4_ADDRESS} with $IPV4_ADDRESS"
    sed -i "s/\${IPV4_ADDRESS}/$IPV4_ADDRESS/g" network-config.yaml
fi

if [[ -n "$IPV6_ADDRESS" ]]; then
    debug_log "Substituting \${IPV6_ADDRESS} with $IPV6_ADDRESS"
    sed -i "s/\${IPV6_ADDRESS}/$IPV6_ADDRESS/g" network-config.yaml
fi
```

### Variables

**Global Variables:**
```bash
IPV4_ADDRESS=""              # IPv4 address for substitution
IPV6_ADDRESS=""            # IPv6 address for substitution
IP_ADDRESS_OVERRIDE="false"  # Flag indicating IP override is active
IPV6_ENABLED="false"       # Flag indicating IPv6 is enabled
```

### Wizard Prompts

**Location:** `load_advanced_network_template()` function

**IPv4 Prompt:**
```bash
if grep -q '\${IPV4_ADDRESS}' "$template_file"; then
    # Prompt user for IPv4 address
    # Validate format
    # Set IPV4_ADDRESS and IP_ADDRESS_OVERRIDE
fi
```

**IPv6 Prompt:**
```bash
if grep -q '\${IPV6_ADDRESS}' "$template_file"; then
    # Prompt user for IPv6 address
    # Validate format
    # Set IPV6_ADDRESS and IPV6_ENABLED
fi
```

---

## 💡 Best Practices

1. **Always validate IPs** before deployment
2. **Test with single VM** before batch deployment
3. **Use static gateways** in templates (not placeholders)
4. **Document IP ranges** used in deployments
5. **Check for IP conflicts** before deployment
6. **Keep templates simple** - only use placeholders for IPs
7. **Version control** your custom templates

---

## 🎓 Advanced Topics

### Custom Placeholder Variables

Currently, only `${IPV4_ADDRESS}` and `${IPV6_ADDRESS}` are officially supported. To add custom placeholders:

1. Edit `create_network_config()` function
2. Add new substitution logic
3. Add CLI parameter parsing
4. Add wizard prompts

**Example (adding ${HOSTNAME}):**
```bash
if [[ -n "$HOSTNAME" ]]; then
    sed -i "s/\${HOSTNAME}/$HOSTNAME/g" network-config.yaml
fi
```

### IPv6 Hexadecimal Increment

For batch deployments, IPv6 addresses are incremented in hexadecimal:

```bash
# Base: 2001:db8::100
# Increment: +1
# Result: 2001:db8::101

# Calculation:
decimal=$((16#100 + 1))  # 256 + 1 = 257
hex=$(printf "%x" $decimal)  # 257 = 0x101
result="2001:db8::${hex}"  # 2001:db8::101
```

---

## 📊 Feature Matrix

| Feature | Single VM | Wizard Batch | CLI Batch | Custom Script |
|---------|-----------|--------------|-----------|---------------|
| IPv4 Override | ✅ | ✅ | ✅ | ✅ |
| IPv6 Override | ✅ | ✅ | ✅ | ✅ |
| Auto-increment | ❌ | ✅ | ⚠️ Manual | ⚠️ Manual |
| Custom increment | ❌ | ❌ | ✅ | ✅ |
| Validation | ✅ | ✅ | ✅ | ⚠️ Manual |
| Error handling | ✅ | ✅ | ⚠️ Manual | ⚠️ Manual |

