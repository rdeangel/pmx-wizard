# Common Issues and Solutions

This guide covers common issues you may encounter when using PMX Wizard and their solutions.

---

## 📋 Table of Contents

- [Authentication Issues](#authentication-issues)
- [Verified failure modes](#verified-failure-modes)
- [VM Creation Issues](#vm-creation-issues)
- [Network Issues](#network-issues)
- [Cloud-Init Issues](#cloud-init-issues)
- [Template Issues](#template-issues)
- [Performance Issues](#performance-issues)

---

## Authentication Issues

### Issue: "No authentication method available"

**Symptoms:**
```
❌ Error: No authentication method available
```

**Cause:** Local `pvesh` was skipped or failed, and no token/password env is set.

`authenticate_proxmox()` tries **local `pvesh` first** (on a Proxmox node), then **API token**, then **password**.

**Solution:**
```bash
# On a Proxmox node with pvesh, local auth may already work — no env required.

# Remote: API token
export PROXMOX_HOST="192.168.1.10"
export PROXMOX_TOKEN_ID="root@pam!pmx-wizard"
export PROXMOX_TOKEN_SECRET="your-secret-token"

# Or username/password
export PROXMOX_HOST="192.168.1.10"
export PROXMOX_USER="root@pam"
export PROXMOX_PASSWORD="your-password"

# Then retry
./pmx-wizard.sh --vmid 100 --vmname test --ssh-key-file ~/.ssh/id_rsa.pub
```

---

### Issue: "API authentication failed: 401 Unauthorized"

**Symptoms:**
```
❌ API authentication failed: 401 Unauthorized
```

**Causes:**
1. Invalid token or password
2. Expired token
3. Incorrect token ID format

**Solutions:**

**Check token format:**
```bash
# Correct format: user@realm!token-name
export PROXMOX_TOKEN_ID="root@pam!pmx-wizard"  # ✅ Correct
export PROXMOX_TOKEN_ID="root!pmx-wizard"      # ❌ Wrong (missing @pam)
```

**Regenerate token:**
1. Log into Proxmox web interface
2. Datacenter → Permissions → API Tokens
3. Delete old token
4. Create new token
5. Copy new secret
6. Update environment variable

---

### Issue: "SSH connectivity failed"

**Symptoms:**
```
⚠️  SSH connectivity failed: Permission denied (publickey)
```

**Cause:** SSH keys not configured for Proxmox nodes

**Solution:**
```bash
# Copy SSH key to Proxmox node
ssh-copy-id root@192.168.1.10

# Test SSH access
ssh root@192.168.1.10 "echo 'SSH works'"

# Then retry VM creation
./pmx-wizard.sh --vmid 100 --vmname test --ssh-key-file ~/.ssh/id_rsa.pub
```

---

## Verified failure modes

These match live script behavior. Short FAQ forms: [FAQ](FAQ.md). Token ACL / `:8006`: [DEPLOYMENT](../DEPLOYMENT/REMOTE_EXECUTION.md).

| Symptom | Cause | What to do |
|---------|--------|------------|
| Token works but QEMU list is `"data": []` | Privilege Separation default; token has no ACL on `/` | Grant `Administrator` on `/` (single quotes around `!token`); least privilege: [LLM / automation access](../SETUP/LLM_ACCESS.md) |
| `Cannot connect to Proxmox host …:8006` | Host/firewall/API down | `curl https://HOST:8006/api2/json/version` (add `-k` only for a self-signed cert) |
| Wizard cannot start; `dialog` missing | Wizard-only dependency | `sudo apt-get install -y dialog` (CLI mode does not need it) |
| `Unknown parameter passed` on old IPv4 names | Dead flag | Use `--ipv4-address` / `--ipv4-gateway` / `--ipv4-prefix` / `--ipv4-dns` |
| Local `pvesh` present but auth continues | `pvesh get /version` failed; script falls through | Fix local PVE API, or set token/password |
| Cloud-init not applied; no `scsi2` ISO | Custom ISO attach is SCSI2, not built-in `scsi1` | `qm config <vmid> \| grep scsi2`; ISO at `local:iso/cloud-init-<VMID>.iso` |
| Storage pool `local-zfs` not found | Default `--storage` is `local-zfs` | `pvesm status`; pass `--storage <pool>` |
| Login user is `user_name` | Default `--username` | Pass `--username` or wait for cloud-init |

---

## VM Creation Issues

### Issue: "VM ID already exists"

**Symptoms:**
```
❌ Error: VM ID 100 already exists
```

**Solutions:**

**Option 1: Use different VM ID**
```bash
./pmx-wizard.sh --vmid 101 --vmname test --ssh-key-file ~/.ssh/id_rsa.pub
```

**Option 2: Delete existing VM**
```bash
# Stop VM
qm stop 100

# Delete VM
qm destroy 100 --purge

# Retry creation
./pmx-wizard.sh --vmid 100 --vmname test --ssh-key-file ~/.ssh/id_rsa.pub
```

---

### Issue: "Failed to download cloud image"

**Symptoms:**
```
❌ Failed to download cloud image
```

**Causes:**
1. Network connectivity issues
2. Invalid image URL
3. Disk space full

**Solutions:**

**Check network:**
```bash
# Test connectivity
ping cloud-images.ubuntu.com

# Test download manually
wget --spider https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img
```

**Check disk space:**
```bash
# Check available space
df -h /var/lib/vz

# Clean up old images if needed
rm /var/lib/vz/template/iso/old-image.img
```

**Use different image:**
```bash
# Try different image source
./pmx-wizard.sh \
  --vmid 100 \
  --vmname test \
  --image-id debian-12-amd64 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

---

### Issue: "Storage pool not found" (`local-zfs` missing)

**Symptoms:** Default storage is **`local-zfs`**. If that pool does not exist on the node, creation fails.

**Solution:**
```bash
# List available storage
pvesm status

# Pass a pool that exists on this node
./pmx-wizard.sh \
  --vmid 100 \
  --vmname test \
  --storage local-lvm \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

---

### Issue: "Insufficient disk space"

**Symptoms:**
```
❌ Error: Insufficient disk space on storage pool
```

**Solutions:**

**Check storage:**
```bash
# Check storage usage
pvesm status

# Check specific pool
pvesm status -storage local-lvm
```

**Free up space:**
```bash
# Remove old VMs
qm destroy 999 --purge

# Remove old images
rm /var/lib/vz/template/iso/old-*.img

# Clean up backups
rm /var/lib/vz/dump/old-*.vma
```

**Use smaller disk:**
```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname test \
  --disk-size 10 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

---

## Network Issues

### Issue: VM has no network connectivity

**Symptoms:**
- VM boots but can't ping gateway
- No IP address assigned
- SSH not accessible

**Solutions:**

**Check VM network config:**
```bash
# On Proxmox host
qm config 100 | grep net0

# Should show: net0: virtio=XX:XX:XX:XX:XX:XX,bridge=vmbr0
```

**Check bridge exists:**
```bash
# On Proxmox host
ip link show vmbr0

# If not found, use different bridge
./pmx-wizard.sh --vmid 100 --vmname test --bridge vmbr1 --ssh-key-file ~/.ssh/id_rsa.pub
```

**Check cloud-init network config:**
```bash
# Inside VM (via console)
sudo cat /var/lib/cloud/instance/network-config

# Check if applied
ip addr show
```

---

### Issue: Static IP not applied

**Symptoms:**
- VM gets DHCP IP instead of static IP
- Wrong IP address

**Solutions:**

**Verify cloud-init config:**
```bash
# Inside VM
sudo cat /var/lib/cloud/instance/network-config

# Should show static IP configuration
```

**Check cloud-init status:**
```bash
# Inside VM
sudo cloud-init status

# If error, check logs
sudo cat /var/log/cloud-init.log
```

**Manually apply network config:**
```bash
# Inside VM
sudo netplan apply  # Ubuntu/Debian with netplan
# Or
sudo systemctl restart networking  # Debian with ifupdown
```

---

### Issue: VLAN not working

**Symptoms:**
- VM can't communicate on VLAN
- No network connectivity

**Solutions:**

**Check Proxmox bridge VLAN aware:**
```bash
# On Proxmox host
cat /etc/network/interfaces | grep vmbr0

# Should have: bridge-vlan-aware yes
```

**Enable VLAN aware:**
```bash
# Edit /etc/network/interfaces
nano /etc/network/interfaces

# Add to bridge config:
auto vmbr0
iface vmbr0 inet static
    address 192.168.1.1/24
    bridge-ports eno1
    bridge-stp off
    bridge-fd 0
    bridge-vlan-aware yes  # ← Add this

# Restart networking
systemctl restart networking
```

**Check switch port:**
- Ensure switch port is configured for VLAN
- Trunk port or access port on correct VLAN

---

## Cloud-Init Issues

### Issue: Cloud-init not applied

**Symptoms:**
- Default username/password
- SSH key not working
- Packages not installed

**Solutions:**

**Check cloud-init status:**
```bash
# Inside VM (via console)
sudo cloud-init status

# Expected: status: done
# If error: status: error
```

**Check cloud-init logs:**
```bash
# Inside VM
sudo cat /var/log/cloud-init.log | grep -i error
sudo cat /var/log/cloud-init-output.log
```

**Re-run cloud-init:**
```bash
# Inside VM
sudo cloud-init clean
sudo cloud-init init
sudo cloud-init modules --mode config
sudo cloud-init modules --mode final
```

---

### Issue: SSH key not working

**Symptoms:**
```
Permission denied (publickey)
```

**Solutions:**

**Verify SSH key in cloud-init:**
```bash
# Inside VM
sudo cat /home/username/.ssh/authorized_keys

# Should contain your public key
```

**Check SSH service:**
```bash
# Inside VM
sudo systemctl status ssh

# If not running
sudo systemctl start ssh
sudo systemctl enable ssh
```

**Try password authentication temporarily:**
```bash
# Inside VM (via console)
sudo passwd username

# Then SSH with password
ssh username@vm-ip
```

---

### Issue: Packages not installed

**Symptoms:**
- Cloud-init template packages missing
- Commands not found

**Solutions:**

**Check cloud-init log:**
```bash
# Inside VM
sudo cat /var/log/cloud-init-output.log | grep -A 10 "package"
```

**Manually install packages:**
```bash
# Inside VM
sudo apt update
sudo apt install package-name
```

**Check network during cloud-init:**
```bash
# Network must be available during cloud-init
# Check if DHCP/static IP was configured correctly
```

---

## Template Issues

### Issue: Template not found

**Symptoms:**
```
❌ Template not found: my-template
```

**Solutions:**

**Check template exists:**
```bash
ls ~/.pmx-wizard/templates/my-template.conf
```

**Use correct name:**
```bash
# Correct (without .conf extension)
./pmx-wizard.sh --template my-template --vmid 100 --vmname test

# Wrong
./pmx-wizard.sh --template my-template.conf --vmid 100 --vmname test
```

**List available templates:**
```bash
ls -1 ~/.pmx-wizard/templates/
```

---

### Issue: Template syntax error

**Symptoms:**
```
❌ Failed to load template
```

**Solutions:**

**Check syntax:**
```bash
# Validate bash syntax
bash -n ~/.pmx-wizard/templates/my-template.conf
```

**Common issues:**
- Missing quotes: `RAM=2048` should be `RAM="2048"`
- Unescaped special characters
- Invalid variable names

**Fix template:**
```bash
nano ~/.pmx-wizard/templates/my-template.conf

# Ensure all values are quoted
RAM="2048"
VMNAME="test"
```

---

## Performance Issues

### Issue: VM creation is slow

**Causes:**
1. Slow network (downloading image)
2. Slow storage
3. Large disk size

**Solutions:**

**Use local image mirror:**
```bash
# Add custom image to catalog
nano ~/.pmx-wizard/image-templates/custom-images.conf

# Add local mirror
ubuntu-noble-local|Ubuntu Noble Local|ubuntu|24.04|amd64|http://local-mirror/ubuntu-noble.img||Local mirror

# Use local image
./pmx-wizard.sh --image-id ubuntu-noble-local --vmid 100 --vmname test --ssh-key-file ~/.ssh/id_rsa.pub
```

**Use faster storage:**
```bash
# Use SSD storage instead of HDD
./pmx-wizard.sh --vmid 100 --vmname test --storage local-ssd --ssh-key-file ~/.ssh/id_rsa.pub
```

**Reduce disk size:**
```bash
# Use smaller disk
./pmx-wizard.sh --vmid 100 --vmname test --disk-size 10 --ssh-key-file ~/.ssh/id_rsa.pub
```

---

### Issue: VM boots slowly

**Causes:**
1. Cloud-init taking long time
2. Package updates during cloud-init
3. Slow storage

**Solutions:**

**Disable package updates:**
```yaml
# Edit cloud-init template
nano ~/.pmx-wizard/cloud-init-templates/my-template.yaml

# Set to false
package_update: false
package_upgrade: false
```

**Use simpler cloud-init template:**
```bash
# Use minimal template
./pmx-wizard.sh --vmid 100 --vmname test --ssh-key-file ~/.ssh/id_rsa.pub
# Don't specify --cloudinit-template
```

---

## Debug Mode

For any issue, enable debug mode to get detailed information:

```bash
# Console debug
./pmx-wizard.sh --debug --vmid 100 --vmname test --ssh-key-file ~/.ssh/id_rsa.pub

# File debug (quiet console)
./pmx-wizard.sh --debug-file --vmid 100 --vmname test --ssh-key-file ~/.ssh/id_rsa.pub

# Both
./pmx-wizard.sh --debug-all --vmid 100 --vmname test --ssh-key-file ~/.ssh/id_rsa.pub

# Check debug log
cat ./debug_logs/proxmox_wizard_debug_*.log
```

---

## Getting Help

If you can't resolve the issue:

1. **Enable debug mode** and capture logs
2. **Check documentation** for similar issues ([FAQ](FAQ.md), [DEPLOYMENT](../DEPLOYMENT/REMOTE_EXECUTION.md))
3. Collect: debug logs, command used, expected vs actual behavior, Proxmox version, OS version

---

## Related Documentation

- [Debugging Guide](../advanced/DEBUGGING.md) - Debug mode details
- [Logs Guide](LOGS.md) - Log file locations
- [FAQ](FAQ.md) - Frequently asked questions
- [How this CLI reaches Proxmox](../DEPLOYMENT/REMOTE_EXECUTION.md) - Authentication setup

---

**Troubleshoot like a pro!** 🔧

