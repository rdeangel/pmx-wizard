# Cloud-Init ISO Location Guide

---

## Where is the Cloud-Init ISO?

When you create a VM with advanced network templates, the script creates a cloud-init ISO containing your `user-data.yaml` and `network-config.yaml` files.

The ISO is attached as **SCSI2** (`qm set $VMID --scsi2 local:iso/cloud-init-$VMID.iso,media=cdrom`). It is not the Proxmox built-in `scsi1` cloud-init disk. Serial console is `serial0=socket` (`--vga serial0`).

---

## ISO Locations

### **Local Execution (Same Machine as Proxmox)**

If you run the script ON the Proxmox server itself:

```bash
# ISO is created directly at:
/var/lib/vz/template/iso/cloud-init-<VMID>.iso

# Example for VMID 999999:
/var/lib/vz/template/iso/cloud-init-999999.iso
```

---

### **Remote Execution (Script on Different Machine)**

If you run the script from a DIFFERENT machine (like your workstation):

**Step 1: Created locally on your machine**
```bash
/tmp/cloud-init-<VMID>.iso

# Example for VMID 999999:
/tmp/cloud-init-999999.iso
```

**Step 2: Transferred to Proxmox node via SCP**
```bash
# Transferred to:
root@<proxmox-node>:/var/lib/vz/template/iso/cloud-init-<VMID>.iso

# Example for node pve-node-a, VMID 999999:
root@pve-node-a:/var/lib/vz/template/iso/cloud-init-999999.iso
```

**Step 3: Local copy deleted**
```bash
# After successful transfer, the local /tmp/cloud-init-999999.iso is deleted
# to save space
```

---

## How to View the ISO Contents

### **On the Proxmox Node**

```bash
# SSH into the Proxmox node
ssh root@pve-node-a

# Navigate to ISO directory
cd /var/lib/vz/template/iso/

# List cloud-init ISOs
ls -lh cloud-init-*.iso

# Example output:
# -rw-r--r-- 1 root root 370K Oct 14 12:54 cloud-init-999999.iso

# Mount the ISO to view contents
mkdir -p /tmp/iso-mount
mount -o loop cloud-init-999999.iso /tmp/iso-mount

# View contents
ls -la /tmp/iso-mount/
# Output:
# -rw-r--r-- 1 root root   33 Oct 14 11:54 meta-data
# -rw-r--r-- 1 root root  851 Oct 14 11:54 network-config
# -rw-r--r-- 1 root root 2797 Oct 14 11:54 user-data

# View network configuration
cat /tmp/iso-mount/network-config

# View user configuration
cat /tmp/iso-mount/user-data

# Unmount when done
umount /tmp/iso-mount
rmdir /tmp/iso-mount
```

---

## How to Extract Network Config from ISO

If you want to check what network configuration was actually saved in the ISO:

```bash
# On the Proxmox node
ssh root@pve-node-a

# Extract network-config from ISO without mounting
isoinfo -i /var/lib/vz/template/iso/cloud-init-999999.iso -x /network-config

# Or use 7z if available
7z x /var/lib/vz/template/iso/cloud-init-999999.iso network-config -so
```

---

## Debugging: Compare Generated vs ISO Contents

If your network config isn't working, compare what was generated vs what's in the ISO:

### **Step 1: Check what was generated locally**

```bash
# On your local machine (where you ran the script)
cat network-config.yaml
```

**Note:** This file is created in the current directory when you run the script, but it's **temporary** and gets cleaned up after the ISO is created.

---

### **Step 2: Check what's in the ISO**

```bash
# On the Proxmox node
ssh root@pve-node-a
mkdir -p /tmp/iso-check
mount -o loop /var/lib/vz/template/iso/cloud-init-999999.iso /tmp/iso-check
cat /tmp/iso-check/network-config
umount /tmp/iso-check
```

---

### **Step 3: Check what the VM sees**

```bash
# SSH into the VM after it boots
ssh user@192.168.1.200

# Check cloud-init data source
sudo cat /var/lib/cloud/instance/cloud-config.txt

# Check network config that cloud-init used
sudo cat /var/lib/cloud/instance/network-config

# Check cloud-init logs
sudo journalctl -u cloud-init-local.service
sudo journalctl -u cloud-init.service

# Check cloud-init status
cloud-init status --long
```

---

## ISO Lifecycle

### **Creation**
```
1. Script creates user-data.yaml and network-config.yaml in current directory
2. Script runs: cloud-localds /tmp/cloud-init-<VMID>.iso user-data.yaml --network-config=network-config.yaml
3. ISO is created at /tmp/cloud-init-<VMID>.iso
```

### **Transfer (Remote Execution Only)**
```
4. Script runs: scp /tmp/cloud-init-<VMID>.iso root@<node>:/var/lib/vz/template/iso/
5. ISO is now on Proxmox node
6. Local /tmp/cloud-init-<VMID>.iso is deleted
```

### **Attachment**
```
7. Script runs: qm set <VMID> --scsi2 local:iso/cloud-init-<VMID>.iso,media=cdrom
8. ISO is attached to VM as SCSI2 CD/DVD drive
```

### **VM Boot**
```
9. VM boots and cloud-init reads from SCSI2 CD/DVD
10. Cloud-init applies user-data.yaml and network-config.yaml
11. VM is configured
```

### **Cleanup (Manual)**
```
# The ISO stays on the Proxmox node even after VM is deleted
# To clean up manually:
ssh root@<node>
rm /var/lib/vz/template/iso/cloud-init-<VMID>.iso

# Or delete via Proxmox web interface:
# Datacenter → <node> → local → ISO Images → cloud-init-<VMID>.iso → Remove
```

---

## Common Issues

### **Issue 1: ISO not found**

```bash
# Check if ISO exists on Proxmox node
ssh root@pve-node-a
ls -lh /var/lib/vz/template/iso/cloud-init-999999.iso

# If not found, check script output for transfer errors
```

---

### **Issue 2: Network config not applied**

```bash
# Check what's in the ISO
ssh root@pve-node-a
mkdir -p /tmp/iso-check
mount -o loop /var/lib/vz/template/iso/cloud-init-999999.iso /tmp/iso-check
cat /tmp/iso-check/network-config
umount /tmp/iso-check

# Check if VM can see the ISO
# In Proxmox web interface: VM → Hardware → SCSI2 (should show cloud-init ISO)

# Check cloud-init logs in the VM
ssh user@<vm-ip>
sudo journalctl -u cloud-init-local.service | grep -i error
```

---

### **Issue 3: Want to modify network config after VM creation**

```bash
# Option 1: Recreate the ISO with new network-config.yaml
cloud-localds /tmp/cloud-init-999999-new.iso user-data.yaml --network-config=network-config-new.yaml
scp /tmp/cloud-init-999999-new.iso root@pve-node-a:/var/lib/vz/template/iso/cloud-init-999999.iso

# Option 2: Detach old ISO, attach new one
qm set 999999 --delete scsi2
qm set 999999 --scsi2 local:iso/cloud-init-999999.iso,media=cdrom

# Option 3: Manually edit network config in the VM
ssh user@<vm-ip>
sudo nano /etc/netplan/50-cloud-init.yaml  # Ubuntu/Debian
sudo nano /etc/NetworkManager/system-connections/*  # Rocky/RHEL
sudo netplan apply  # Ubuntu/Debian
sudo nmcli connection reload  # Rocky/RHEL
```

---

## Quick Reference

| **Scenario** | **ISO Location** | **Cleanup** |
|-------------|------------------|-------------|
| Local execution | `/var/lib/vz/template/iso/cloud-init-<VMID>.iso` | Deleted when VM is destroyed |
| Remote execution (local) | `/tmp/cloud-init-<VMID>.iso` | Auto-deleted after transfer |
| Remote execution (remote) | `root@<node>:/var/lib/vz/template/iso/cloud-init-<VMID>.iso` | Deleted when VM is destroyed |

---

## Summary

**For your VMID 999999 on node pve-node-a:**

```bash
# The ISO is located at:
ssh root@pve-node-a
cat /var/lib/vz/template/iso/cloud-init-999999.iso

# To view the network config inside:
mkdir -p /tmp/iso-check
mount -o loop /var/lib/vz/template/iso/cloud-init-999999.iso /tmp/iso-check
cat /tmp/iso-check/network-config
umount /tmp/iso-check
```

**The local `/tmp/cloud-init-999999.iso` was deleted after successful transfer to save space.**


