# Debugging Guide

**PMX Wizard** includes a comprehensive debug system to help troubleshoot issues and understand what's happening during VM creation.

---

## 📋 Table of Contents

- [Debug Modes](#debug-modes)
- [Enabling Debug Mode](#enabling-debug-mode)
- [Debug Output](#debug-output)
- [Log Files](#log-files)
- [Common Debug Scenarios](#common-debug-scenarios)
- [Reading Debug Logs](#reading-debug-logs)

---

## Debug Modes

PMX Wizard supports three debug modes:

| Mode | Description | Output | Use Case |
|------|-------------|--------|----------|
| **Console Debug** | Real-time debug to terminal | `stderr` | Interactive troubleshooting |
| **File Debug** | Debug to log file only | `./debug_logs/` | Quiet operation, log review |
| **Full Debug** | Both console and file | Both | Maximum visibility |

---

## Enabling Debug Mode

### Method 1: CLI Arguments (Recommended)

```bash
# Console debug only
./pmx-wizard.sh --debug

# File debug only (quiet console)
./pmx-wizard.sh --debug-file

# Both console and file
./pmx-wizard.sh --debug-all
```

### Method 2: Environment Variables

```bash
# Console debug
export DEBUG=true
./pmx-wizard.sh

# File debug
export DEBUG_FILE=true
./pmx-wizard.sh

# Both
export DEBUG=true
export DEBUG_FILE=true
./pmx-wizard.sh
```

### Method 3: Interactive Menu

```bash
./pmx-wizard.sh
# Select: "Advanced Options" → "Enable Debug Mode"
```

---

## Debug Output

### Console Debug Format

```
[<YYYY-MM-DD> 14:23:45] [DEBUG] [function_name] Message here
```

**Example:**
```
[<YYYY-MM-DD> 14:23:45] [DEBUG] [detect_proxmox_environment] Starting Proxmox environment detection
[<YYYY-MM-DD> 14:23:45] [DEBUG] [detect_proxmox_environment] Detected running on Proxmox VE node
[<YYYY-MM-DD> 14:23:45] [DEBUG] [detect_proxmox_environment] Proxmox commands (qm, pct, pvesh) are available
[<YYYY-MM-DD> 14:23:45] [DEBUG] [detect_proxmox_environment] Auto-detected node name: pve1
```

### File Debug Format

Same format as console, but written to timestamped log files in `./debug_logs/`.

### Log Levels

| Level | Symbol | Description | Example |
|-------|--------|-------------|---------|
| **DEBUG** | 🔍 | Detailed execution flow | Function entry/exit, variable values |
| **INFO** | ℹ️ | General information | "VM created successfully" |
| **WARN** | ⚠️ | Warnings (non-fatal) | "SSH fallback required" |
| **ERROR** | ❌ | Errors (fatal) | "API authentication failed" |

---

## Log Files

### Debug Logs

**Location:** `./debug_logs/proxmox_wizard_debug_YYYYMMDD_HHMMSS.log`

**Example:**
```
./debug_logs/proxmox_wizard_debug_20251013_142345.log
```

**Retention:** Last 10 debug files are kept automatically

**Contents:**
- All debug messages
- API call details (method, endpoint, status)
- Full API responses
- Function call traces
- Variable values at key points

### VM Creation Logs

**Location:** `/tmp/proxmox_vm_creation_<VMID>_<timestamp>.log`

**Example:**
```
/tmp/proxmox_vm_creation_100_20251013_142345.log
```

**Contents:**
- VM creation steps
- Cloud-init configuration
- Network setup
- Disk operations
- Final VM configuration

---

## Common Debug Scenarios

### Scenario 1: API Authentication Issues

**Enable debug:**
```bash
./pmx-wizard.sh --debug --vmid 100 --vmname test
```

**Look for:**
```
[DEBUG] [authenticate_proxmox] Starting Proxmox authentication
[DEBUG] [authenticate_proxmox] Attempting token authentication
[DEBUG] [proxmox_api_call] API Call: POST /access/ticket
[DEBUG] [proxmox_api_call] API Status: 401
[ERROR] API authentication failed: Invalid credentials
```

**Solution:** Check `PROXMOX_TOKEN_ID` and `PROXMOX_TOKEN_SECRET`

### Scenario 2: Cloud-Init Not Applied

**Enable debug:**
```bash
./pmx-wizard.sh --debug-file --vmid 100 --vmname test
```

**Check log:**
```bash
cat ./debug_logs/proxmox_wizard_debug_*.log | grep -i "cloud-init"
```

**Look for:**
```
[DEBUG] [create_cloud_init_iso] Creating cloud-init ISO
[DEBUG] [create_cloud_init_iso] Cloud-init config written to: /tmp/cloud-init-100/user-data
[DEBUG] [attach_cloud_init_iso] Attaching cloud-init ISO to VM 100
[DEBUG] [attach_cloud_init_iso] Cloud-init ISO attached: local:iso/cloud-init-100.iso
```

### Scenario 3: Network Configuration Issues

**Enable debug:**
```bash
./pmx-wizard.sh --debug --network-template-type advanced --network-template-name my-template
```

**Look for:**
```
[DEBUG] [load_network_template] Loading network template: my-template
[DEBUG] [load_network_template] Template type: advanced
[DEBUG] [load_network_template] Template file: ~/.pmx-wizard/network-templates/advanced/my-template.yaml
[DEBUG] [apply_network_config] Applying network configuration to VM
```

### Scenario 4: VM Creation Fails

**Enable full debug:**
```bash
./pmx-wizard.sh --debug-all --vmid 100 --vmname test
```

**Check both:**
1. Console output for immediate errors
2. Debug log for detailed trace:
   ```bash
   tail -f ./debug_logs/proxmox_wizard_debug_*.log
   ```

**Look for:**
```
[DEBUG] [create_vm] Creating VM with ID: 100
[DEBUG] [create_vm] VM name: test
[DEBUG] [create_vm] Executing: qm create 100 --name test --memory 2048 --cores 2
[ERROR] VM creation failed: VMID 100 already exists
```

### Scenario 5: SSH Fallback Not Working

**Enable debug:**
```bash
./pmx-wizard.sh --debug --vmid 100 --vmname test
```

**Look for:**
```
[DEBUG] [attach_cloud_init_iso] Attempting API attachment
[WARN] API attachment failed, trying SSH fallback
[DEBUG] [ssh_execute] Executing via SSH: qm set 100 --ide2 local:iso/cloud-init-100.iso
[ERROR] SSH connectivity failed: Permission denied (publickey)
```

**Solution:** Configure SSH keys (see [How this CLI reaches Proxmox](../DEPLOYMENT/REMOTE_EXECUTION.md))

---

## Reading Debug Logs

### View Latest Debug Log

```bash
# View entire log
cat ./debug_logs/proxmox_wizard_debug_*.log | tail -1000

# Follow in real-time
tail -f ./debug_logs/proxmox_wizard_debug_$(ls -t ./debug_logs/ | head -1)
```

### Search for Specific Issues

```bash
# Find all errors
grep -i "ERROR" ./debug_logs/proxmox_wizard_debug_*.log

# Find API calls
grep "API Call:" ./debug_logs/proxmox_wizard_debug_*.log

# Find specific function
grep "create_vm" ./debug_logs/proxmox_wizard_debug_*.log

# Find authentication issues
grep -i "auth" ./debug_logs/proxmox_wizard_debug_*.log
```

### Extract API Call Details

```bash
# Show all API calls with status
grep -A 2 "API Call:" ./debug_logs/proxmox_wizard_debug_*.log

# Show failed API calls (4xx, 5xx)
grep -A 3 "API Status: [45]" ./debug_logs/proxmox_wizard_debug_*.log
```

### Check Environment Detection

```bash
# View environment detection results
grep "Environment detection complete" ./debug_logs/proxmox_wizard_debug_*.log
```

**Example output:**
```
Environment detection complete: IS_PROXMOX_NODE=true, HAS_PVE_COMMANDS=true, PROXMOX_NODE=pve1, AUTH_METHOD=local
```

---

## Debug System Configuration

### Environment Variables

| Variable | Description | Default | Example |
|----------|-------------|---------|---------|
| `DEBUG` | Enable console debug | `false` | `true` |
| `DEBUG_FILE` | Enable file debug | `false` | `true` |
| `DEBUG_DIR` | Debug log directory | `./debug_logs` | `/var/log/pmx-wizard` |
| `DEBUG_MAX_FILES` | Max debug files to keep | `10` | `20` |

### Custom Debug Directory

```bash
export DEBUG_DIR="/var/log/pmx-wizard"
export DEBUG_FILE=true
./pmx-wizard.sh
```

### Increase Log Retention

```bash
export DEBUG_MAX_FILES=50
export DEBUG_FILE=true
./pmx-wizard.sh
```

---

## Debug Best Practices

### 1. Start with File Debug

For production or automated deployments:
```bash
./pmx-wizard.sh --debug-file --vmid 100 --vmname test
```

**Why:** Keeps console clean while capturing full debug information

### 2. Use Console Debug for Interactive Troubleshooting

```bash
./pmx-wizard.sh --debug --vmid 100 --vmname test
```

**Why:** Immediate feedback for interactive debugging

### 3. Use Full Debug for Complex Issues

```bash
./pmx-wizard.sh --debug-all --vmid 100 --vmname test
```

**Why:** Maximum visibility for difficult problems

### 4. Review Logs After Failures

```bash
# Check latest debug log
cat ./debug_logs/proxmox_wizard_debug_*.log | tail -100

# Check VM creation log
cat /tmp/proxmox_vm_creation_100_*.log
```

### 5. Include Debug Logs in Bug Reports

When reporting issues, include:
1. Debug log: `./debug_logs/proxmox_wizard_debug_*.log`
2. VM creation log: `/tmp/proxmox_vm_creation_<VMID>_*.log`
3. Command used
4. Expected vs actual behavior

---

## Troubleshooting Debug System

### Issue: Debug logs not created

**Check:**
```bash
# Verify DEBUG_FILE is enabled
echo $DEBUG_FILE

# Check directory permissions
ls -ld ./debug_logs

# Create directory manually
mkdir -p ./debug_logs
```

### Issue: Debug logs too large

**Solution:**
```bash
# Reduce retention
export DEBUG_MAX_FILES=5

# Clean old logs manually
rm -f ./debug_logs/proxmox_wizard_debug_*.log
```

### Issue: Can't find debug logs

**Check default location:**
```bash
ls -lh ./debug_logs/

# Or search
find . -name "proxmox_wizard_debug_*.log"
```

---

## Related Documentation

- [How this CLI reaches Proxmox](../DEPLOYMENT/REMOTE_EXECUTION.md) - Execution modes and authentication
- [Common Issues](../TROUBLESHOOTING/COMMON_ISSUES.md) - Known problems and solutions
- [Logs Guide](../TROUBLESHOOTING/LOGS.md) - All log file locations
- [FAQ](../TROUBLESHOOTING/FAQ.md) - Frequently asked questions

---

**Debug smarter, not harder!** 🔍

