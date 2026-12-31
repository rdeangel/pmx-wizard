# VM Management Guide

**PMX Wizard** can start, stop, and delete **QEMU VMs**, and can **list/manage existing LXC** containers. It does **not** create LXC.

---

## 📋 Table of Contents

- [Overview](#overview)
- [Starting VMs](#starting-vms)
- [Stopping VMs](#stopping-vms)
- [Deleting VMs](#deleting-vms)
- [VM Status](#vm-status)
- [Console Access](#console-access)

---

## Overview

Main menu item 6 is **Manage Existing VMs/LXCs**. The management dialog (`vm_management_menu`) offers:

1. List Managed VMs/LXCs
2. Manage VMs/LXCs (start/stop)
3. Show VM/LXC Status
4. Connect to VM/LXC Console

LXC rows come from `GET /nodes/$node/lxc`. Delete CLI is `--delete-only --vmid` (VMs). Do not claim LXC create.

Operations can also run through:
- **Wizard Mode** — item 6 above
- **CLI Mode** — `--delete-only`, `--auto-start` / `--no-start` on create
- **Direct Proxmox commands** — `qm` on a node with `pvesh`

---

## Starting VMs

### Wizard Mode

```bash
./pmx-wizard.sh
```

**Steps:**
1. Main Menu → Manage Existing VMs/LXCs
2. Select "Manage VMs/LXCs" then start
3. Enter VM ID
4. Confirm

### CLI Mode

**Auto-start after creation:**
```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname test-vm \
  --ssh-key-file ~/.ssh/id_rsa.pub \
  --auto-start
```

**Start existing VM (using qm):**
```bash
# On Proxmox host or with SSH access
qm start 100
```

**Remote start (using API):**
```bash
# Set Proxmox credentials
export PROXMOX_HOST="192.168.1.10"
export PROXMOX_TOKEN_ID="root@pam!pmx-wizard"
export PROXMOX_TOKEN_SECRET="your-token"

# Start VM via API (credentials on curl stdin, not argv)
# Add -k only for a self-signed cert not in the trust store.
# PROXMOX_VERIFY_TLS=true turns on certificate checking in this tool.
printf 'header = "Authorization: PVEAPIToken=%s=%s"\n' \
  "$PROXMOX_TOKEN_ID" "$PROXMOX_TOKEN_SECRET" \
| curl -K - -X POST "https://$PROXMOX_HOST:8006/api2/json/nodes/pve1/qemu/100/status/start"
```

### Verify VM Started

```bash
# Check VM status
qm status 100

# Expected output:
# status: running
```

---

## Stopping VMs

### Wizard Mode

```bash
./pmx-wizard.sh
```

**Steps:**
1. Main Menu → Manage Existing VMs/LXCs
2. Select "Manage VMs/LXCs" then stop
3. Enter VM ID
4. Choose shutdown method:
   - **Graceful shutdown** (recommended)
   - **Force stop**
5. Confirm

### CLI Mode

**Graceful shutdown:**
```bash
qm shutdown 100
```

**Force stop:**
```bash
qm stop 100
```

**Stop and wait:**
```bash
qm shutdown 100 && qm wait 100
```

### Shutdown vs Stop

| Command | Method | Use Case |
|---------|--------|----------|
| `qm shutdown` | Graceful ACPI shutdown | Normal operation |
| `qm stop` | Force stop (like pulling power) | VM not responding |

---

## Deleting VMs

### Wizard Mode

```bash
./pmx-wizard.sh
```

**Steps:**
1. Main Menu → Manage Existing VMs/LXCs
2. Select a VM, then delete (or CLI `--delete-only --vmid`)
3. Enter VM ID
4. Review VM details
5. Confirm deletion
6. VM and all disks deleted

### CLI Mode

**Delete VM only:**
```bash
./pmx-wizard.sh --delete-only --vmid 100
```

**Delete with qm:**
```bash
# Delete VM and all disks
qm destroy 100 --purge

# Delete VM but keep disks
qm destroy 100
```

### What Gets Deleted

**With `--purge` flag:**
- ✅ VM configuration
- ✅ All VM disks
- ✅ Cloud-init ISO
- ✅ All snapshots

**Without `--purge` flag:**
- ✅ VM configuration
- ❌ Disks remain (orphaned)

### Safety Checks

**Before deleting:**
1. **Stop VM first:**
   ```bash
   qm stop 100
   ```

2. **Verify VM ID:**
   ```bash
   qm config 100
   ```

3. **Backup if needed:**
   ```bash
   vzdump 100 --mode snapshot --storage local
   ```

4. **Then delete:**
   ```bash
   qm destroy 100 --purge
   ```

---

## VM Status

### Check VM Status

**Single VM:**
```bash
qm status 100
```

**Output:**
```
status: running
```

**Possible statuses:**
- `running` - VM is running
- `stopped` - VM is stopped
- `paused` - VM is paused

### List All VMs

**On Proxmox host:**
```bash
qm list
```

**Output:**
```
      VMID NAME                 STATUS     MEM(MB)    BOOTDISK(GB) PID
       100 web-server-01        running    2048              20.00 12345
       101 db-server-01         running    4096              50.00 12346
       102 test-vm              stopped    2048              20.00 0
```

### Detailed VM Info

```bash
qm config 100
```

**Output:**
```
boot: order=scsi0;ide2;net0
cores: 2
ide2: local:iso/cloud-init-100.iso,media=cdrom
memory: 2048
name: web-server-01
net0: virtio=XX:XX:XX:XX:XX:XX,bridge=vmbr0
scsi0: local-lvm:vm-100-disk-0,size=20G
scsihw: virtio-scsi-pci
```

---

## Console Access

### VNC Console

**From Proxmox web interface:**
1. Select VM
2. Click "Console"
3. VNC console opens

**From command line:**
```bash
# Get VNC port
qm vncproxy 100

# Connect with VNC client
vncviewer proxmox-host:5900
```

### Serial Console

**Access serial console:**
```bash
qm terminal 100
```

**Exit:** Press `Ctrl+O` then `q`

### SSH Access

**After VM is running:**
```bash
# Wait for cloud-init to complete (~2 minutes)
sleep 120

# SSH to VM
ssh username@vm-ip-address
```

**Find VM IP:**
```bash
# From any client (same auth as create; needs the guest agent + VM.GuestAgent.Audit)
./pmx-wizard.sh --vm-info --vmid 100

# On Proxmox host
qm guest cmd 100 network-get-interfaces
```

---

## Advanced Operations

### Restart VM

```bash
# Graceful restart
qm shutdown 100 && qm wait 100 && qm start 100

# Force restart
qm reset 100
```

### Pause/Resume VM

```bash
# Pause VM
qm suspend 100

# Resume VM
qm resume 100
```

### Clone VM

```bash
# Full clone
qm clone 100 200 --name web-server-02 --full

# Linked clone (faster, uses less space)
qm clone 100 200 --name web-server-02
```

### Resize Disk

```bash
# Increase disk size by 10GB
qm resize 100 scsi0 +10G
```

### Change VM Resources

**Increase RAM:**
```bash
qm set 100 --memory 4096
```

**Increase CPU:**
```bash
qm set 100 --cores 4
```

**Note:** VM must be restarted for changes to take effect

---

## Batch Operations

### Start Multiple VMs

```bash
# Start VMs 100-105
for i in {100..105}; do
  qm start $i
  sleep 5  # Wait between starts
done
```

### Stop Multiple VMs

```bash
# Gracefully shutdown VMs 100-105
for i in {100..105}; do
  qm shutdown $i
done

# Wait for all to stop
for i in {100..105}; do
  qm wait $i
done
```

### Delete Multiple VMs

```bash
# Delete VMs 100-105
for i in {100..105}; do
  qm stop $i
  qm destroy $i --purge
done
```

---

## Monitoring

### Resource Usage

**CPU and Memory:**
```bash
qm status 100 --verbose
```

**Disk usage:**
```bash
qm disk list 100
```

### Logs

**VM logs:**
```bash
# On Proxmox host
tail -f /var/log/pve/tasks/active
```

**Cloud-init logs (inside VM):**
```bash
ssh user@vm-ip
sudo cat /var/log/cloud-init.log
sudo cat /var/log/cloud-init-output.log
```

---

## Troubleshooting

### Issue: VM won't start

**Check:**
1. **VM configuration:**
   ```bash
   qm config 100
   ```

2. **Storage available:**
   ```bash
   pvesm status
   ```

3. **Start with verbose:**
   ```bash
   qm start 100 --verbose
   ```

4. **Check logs:**
   ```bash
   tail -f /var/log/pve/tasks/active
   ```

### Issue: VM won't stop

**Try graceful shutdown:**
```bash
qm shutdown 100
```

**Wait 60 seconds, then force:**
```bash
qm stop 100
```

**If still running:**
```bash
# Find VM process
ps aux | grep "kvm.*100"

# Kill process (last resort)
kill -9 <PID>
```

### Issue: Can't delete VM

**Error:** "VM is locked"

**Solution:**
```bash
# Unlock VM
qm unlock 100

# Then delete
qm destroy 100 --purge
```

### Issue: VM not accessible via SSH

**Check:**
1. **VM is running:**
   ```bash
   qm status 100
   ```

2. **Cloud-init completed:**
   ```bash
   # Wait 2-3 minutes after VM start
   ```

3. **Get VM IP:**
   ```bash
   qm guest cmd 100 network-get-interfaces
   ```

4. **Test connectivity:**
   ```bash
   ping vm-ip
   ```

5. **Check SSH service (via console):**
   ```bash
   qm terminal 100
   # Inside VM:
   sudo systemctl status ssh
   ```

---

## Best Practices

### 1. Always Use Graceful Shutdown

```bash
# Good
qm shutdown 100

# Avoid (unless necessary)
qm stop 100
```

### 2. Verify Before Deleting

```bash
# Check VM details
qm config 100

# Confirm it's the right VM
qm status 100

# Then delete
qm destroy 100 --purge
```

### 3. Use --purge When Deleting

```bash
# Good - removes everything
qm destroy 100 --purge

# Avoid - leaves orphaned disks
qm destroy 100
```

### 4. Monitor Resource Usage

```bash
# Regular monitoring
watch -n 5 'qm list'
```

### 5. Keep VM IDs Organized

```
100-199: Web servers
200-299: Database servers
300-399: Development VMs
400-499: Testing VMs
```

---

## Related Documentation

- [Wizard](wizard.md)
- [CLI](cli.md)
- [Batch](batch.md)
- [Troubleshooting Guide](../TROUBLESHOOTING/COMMON_ISSUES.md) - Common issues

---

**Manage your VMs like a pro!** 🖥️

