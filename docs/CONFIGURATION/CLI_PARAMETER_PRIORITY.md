# CLI Parameter Priority and Override Behavior

**PMX Wizard v0.1.0**

---

## 📋 Table of Contents

1. [Overview](#overview)
2. [Priority Order](#priority-order)
3. [How It Works](#how-it-works)
4. [Examples](#examples)
5. [Parameter Reference](#parameter-reference)
6. [Special Cases](#special-cases)
7. [Best Practices](#best-practices)

---

## Overview

When using PMX Wizard in CLI mode, you can combine:
- **CLI parameters** (command-line arguments)
- **Templates** (saved VM configurations)
- **Default values** (built-in defaults)

Understanding the priority order helps you create flexible, reusable configurations.

---

## Priority Order

### 🏆 Winner Takes All - Highest to Lowest Priority

```
1. CLI Parameters (--vmid, --ram, --image-id, etc.)
   ↓
2. Template Values (loaded from template file)
   ↓
3. Default Values (built-in defaults)
```

### Simple Rule

**CLI parameters ALWAYS win!**

If you specify a parameter on the command line, it will override:
- ✅ Any value from a template
- ✅ Any default value

---

## How It Works

### Step-by-Step Processing

When you run a CLI command with a template:

```bash
./pmx-wizard.sh \
  --template web-server \
  --vmid 100 \
  --vmname custom-web \
  --ram 8192
```

**Processing order:**

1. **Parse CLI parameters** (lines are read and stored)
   ```
   CLI_VMID=100
   CLI_VMNAME=custom-web
   CLI_RAM=8192
   LOAD_TEMPLATE=web-server
   ```

2. **Load template** (if `--template` was specified)
   ```bash
   # Template file: web-server.conf
   VMNAME="web-server-default"
   RAM="4096"
   CPUCORES="2"
   STORAGE="local-zfs"
   VMCLOUDINITURL="https://..."
   ```

3. **Restore CLI parameters** (CLI overrides template)
   ```
   # CLI parameters are restored, overwriting template values
   VMID=100           # From CLI (restored)
   VMNAME=custom-web  # From CLI (restored, overrides template)
   RAM=8192           # From CLI (restored, overrides template)
   CPUCORES=2         # From template (no CLI override)
   STORAGE=local-zfs  # From template (no CLI override)
   VMCLOUDINITURL=... # From template (no CLI override)
   ```

4. **Apply defaults** (only for empty values)
   ```bash
   # If BRIDGE is still empty:
   BRIDGE="vmbr0"  # Default applied

   # If DISK_SIZE is still empty:
   DISK_SIZE="20"  # Default applied
   ```

5. **Process special CLI parameters** (like `--image-id`)
   ```bash
   # If --image-id was specified, it overrides VMCLOUDINITURL and ARCH
   # even if they came from template or CLI --arch parameter
   ```

---

## Examples

### Example 1: CLI Parameter Overrides Template

**Template:** `web-server-template.conf`
```bash
VMNAME="web-server"
RAM="4096"
CPUCORES="2"
STORAGE="local-zfs"
```

**Command:**
```bash
./pmx-wizard.sh \
  --template web-server \
  --vmid 100 \
  --vmname my-custom-web \
  --ram 8192 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

**Result:**
| Parameter | Value | Source |
|-----------|-------|--------|
| VMID | 100 | CLI |
| VMNAME | my-custom-web | CLI (overrides template) |
| RAM | 8192 | CLI (overrides template) |
| CPUCORES | 2 | Template |
| STORAGE | local-zfs | Template |
| BRIDGE | vmbr0 | Default |
| DISK_SIZE | 20 | Default |

---

### Example 2: Template Fills Missing Values

**Template:** `production-template.conf`
```bash
RAM="8192"
CPUCORES="4"
STORAGE="nvme-pool"
DISK_SIZE="50"
NETWORK_TYPE="static"
IPV4_ADDRESS="10.0.0.100"
IPV4_GATEWAY="10.0.0.1"
```

**Command:**
```bash
./pmx-wizard.sh \
  --template production \
  --vmid 200 \
  --vmname prod-app-01 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

**Result:**
| Parameter | Value | Source |
|-----------|-------|--------|
| VMID | 200 | CLI |
| VMNAME | prod-app-01 | CLI |
| RAM | 8192 | Template |
| CPUCORES | 4 | Template |
| STORAGE | nvme-pool | Template |
| DISK_SIZE | 50 | Template |
| NETWORK_TYPE | static | Template |
| IPV4_ADDRESS | 10.0.0.100 | Template |
| IPV4_GATEWAY | 10.0.0.1 | Template |

---

### Example 3: Image ID Overrides Everything

**Template:** `ubuntu-jammy-template.conf`
```bash
VMCLOUDINITURL="https://cloud-images.ubuntu.com/jammy/current/jammy-server-cloudimg-amd64.img"
RAM="4096"
CPUCORES="2"
```

**Command:**
```bash
./pmx-wizard.sh \
  --template ubuntu-jammy \
  --vmid 300 \
  --vmname test-noble \
  --image-id ubuntu-noble-amd64 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

**Result:**
| Parameter | Value | Source |
|-----------|-------|--------|
| VMID | 300 | CLI |
| VMNAME | test-noble | CLI |
| VMCLOUDINITURL | https://.../noble-server-cloudimg-amd64.img | CLI (--image-id) |
| RAM | 4096 | Template |
| CPUCORES | 2 | Template |

**Note:** `--image-id` looks up the image in the catalog and sets `VMCLOUDINITURL`, overriding the template value.

---

### Example 4: Using Only Defaults

**Command:**
```bash
./pmx-wizard.sh \
  --vmid 400 \
  --vmname minimal-vm \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

**Result:**
| Parameter | Value | Source |
|-----------|-------|--------|
| VMID | 400 | CLI |
| VMNAME | minimal-vm | CLI |
| VMCLOUDINITURL | https://.../noble-server-cloudimg-amd64.img | Default (Ubuntu Noble) |
| RAM | 2048 | Default |
| CPUCORES | 2 | Default |
| STORAGE | local-zfs | Default |
| DISK_SIZE | 20 | Default |
| BRIDGE | vmbr0 | Default |
| ARCH | amd64 | Default |
| USERNAME | user_name | Default |

---

## Parameter Reference

### Always Required (CLI Mode)

| Parameter | Description | Can be in Template? |
|-----------|-------------|---------------------|
| `--vmid` | VM ID number | ❌ No (must be unique per VM) |
| `--vmname` | VM name | ❌ No (must be unique per VM) |
| `--ssh-key-file` or `--password-hash` | Authentication | ✅ Yes (recommended in template) |

### Optional with Defaults

| Parameter | Default Value | Can be in Template? |
|-----------|---------------|---------------------|
| `--ram` | 2048 MB | ✅ Yes |
| `--cpucores` | 2 | ✅ Yes |
| `--storage` | local-zfs | ✅ Yes |
| `--disk-size` | 20 GB | ✅ Yes |
| `--bridge` | vmbr0 | ✅ Yes |
| `--arch` | amd64 | ✅ Yes |
| `--username` | user_name | ✅ Yes |
| `--cloudimage` | Ubuntu Noble AMD64 | ✅ Yes |

### Image Selection (Priority Order)

1. **`--image-id`** (highest priority)
   - Looks up image in catalog
   - Example: `--image-id ubuntu-jammy-amd64`
   - Overrides `--cloudimage` and template values

2. **`--cloudimage`** (medium priority)
   - Direct URL to cloud image
   - Example: `--cloudimage https://example.com/image.img`
   - Overrides template values

3. **Template value** (low priority)
   - `VMCLOUDINITURL` in template file
   - Used if no CLI parameter specified

4. **Default** (lowest priority)
   - Ubuntu Noble AMD64
   - Used if nothing else specified

---

## Special Cases

### Case 1: Network Templates

Network templates have special override behavior:

```bash
./pmx-wizard.sh \
  --template my-template \
  --network-template-type advanced \
  --network-template-name kubernetes-node \
  --ipv4-address 10.0.0.50
```

**Priority:**
1. CLI network template parameters override template network settings
2. `--ipv4-address` overrides `${IPV4_ADDRESS}` in network template YAML

### Case 2: Batch Mode

In batch mode, VMID and VMNAME are always generated:

```bash
./pmx-wizard.sh \
  --batch \
  --template web-server
```

**Priority:**
1. Generated VMID/VMNAME (from batch prompts)
2. CLI parameters
3. Template values
4. Defaults

### Case 3: Authentication

At least ONE authentication method is required:

**Priority:**
1. CLI `--ssh-key` or `--ssh-key-file`
2. CLI `--password-hash`
3. Template `SSH_KEY`
4. Template `PASSWORD_HASH`

**Error if:** No authentication method found after all sources checked.

---

## Best Practices

### ✅ DO

1. **Use templates for common configurations**
   ```bash
   # Create template with standard settings
   # Override only what changes per VM
   ./pmx-wizard.sh --template production --vmid 100 --vmname app-01
   ```

2. **Put authentication in templates**
   ```bash
   # Template: production-template.conf
   SSH_KEY="ssh-rsa AAAAB3NzaC1yc2E..."
   PASSWORD_HASH="$6$rounds=656000$..."
   ```

3. **Use `--image-id` for clarity**
   ```bash
   # Clear and maintainable
   --image-id ubuntu-noble-amd64
   
   # vs unclear URL
   --cloudimage https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img
   ```

4. **Override selectively**
   ```bash
   # Template has most settings
   # CLI overrides only what's different
   ./pmx-wizard.sh --template web-server --vmid 100 --ram 8192
   ```

### ❌ DON'T

1. **Don't put VMID/VMNAME in templates**
   ```bash
   # BAD: These must be unique per VM
   VMID="100"
   VMNAME="web-server"
   ```

2. **Don't duplicate everything in CLI**
   ```bash
   # BAD: Defeats purpose of templates
   ./pmx-wizard.sh --template web --vmid 100 --vmname web-01 \
     --ram 4096 --cpucores 2 --storage local-zfs --disk-size 20 \
     --bridge vmbr0 --arch amd64 --username sysadmin ...
   ```

3. **Don't mix `--image-id` and `--cloudimage`**
   ```bash
   # CONFUSING: --image-id will win anyway
   --image-id ubuntu-noble-amd64 --cloudimage https://...
   ```

---

## Quick Reference Card

```
┌─────────────────────────────────────────────────────────┐
│  PMX Wizard Parameter Priority                       │
├─────────────────────────────────────────────────────────┤
│                                                          │
│  1️⃣  CLI Parameters        ← HIGHEST PRIORITY          │
│      --vmid, --ram, --image-id, etc.                    │
│                                                          │
│  2️⃣  Template Values       ← MEDIUM PRIORITY           │
│      Loaded from template file                          │
│                                                          │
│  3️⃣  Default Values        ← LOWEST PRIORITY           │
│      Built-in defaults                                  │
│                                                          │
├─────────────────────────────────────────────────────────┤
│  Special Rules:                                          │
│  • --image-id overrides --cloudimage                    │
│  • VMID/VMNAME should NOT be in templates               │
│  • Authentication required from ANY source              │
│  • Empty values get defaults                            │
└─────────────────────────────────────────────────────────┘
```

---

## Summary

**The Golden Rule:** CLI parameters always override template values, which override defaults.

This allows you to:
- ✅ Create reusable templates with common settings
- ✅ Override specific values per VM without duplicating everything
- ✅ Maintain consistency while allowing flexibility
- ✅ Build efficient automation workflows

**For more information:**
- See `./pmx-wizard.sh --help` for all available parameters
- See template examples in `~/.pmx-wizard/templates/`
- See image catalog: `~/.pmx-wizard/image-templates/catalog.conf`

---

**Questions?** Run `./pmx-wizard.sh --help` or check the main menu Help option (13).

