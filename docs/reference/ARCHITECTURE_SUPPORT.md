# Architecture Support Reference

**PMX Wizard** supports both AMD64 (x86_64) and ARM64 (aarch64) architectures. This guide covers architecture-specific considerations and usage.

---

## 📋 Table of Contents

- [Supported Architectures](#supported-architectures)
- [Architecture Detection](#architecture-detection)
- [Using ARM64 Images](#using-arm64-images)
- [Architecture-Specific Considerations](#architecture-specific-considerations)
- [Troubleshooting](#troubleshooting)

---

## Supported Architectures

### AMD64 (x86_64)

**Also known as:** x86_64, x64, Intel 64, EM64T

**Use cases:**
- ✅ Standard servers
- ✅ Desktop virtualization
- ✅ Most cloud providers
- ✅ Intel and AMD processors

**Default architecture:** Yes

### ARM64 (aarch64)

**Also known as:** aarch64, ARMv8

**Use cases:**
- ✅ Raspberry Pi 4/5
- ✅ ARM-based servers
- ✅ Apple Silicon (via Proxmox on ARM)
- ✅ Energy-efficient workloads

**Default architecture:** No (must specify explicitly)

---

## Architecture Detection

### Automatic Detection

PMX Wizard automatically detects the Proxmox node architecture:

```bash
# On AMD64 node
./pmx-wizard.sh --vmid 100 --vmname test --ssh-key-file ~/.ssh/id_rsa.pub
# Uses AMD64 images by default

# On ARM64 node
./pmx-wizard.sh --vmid 100 --vmname test --ssh-key-file ~/.ssh/id_rsa.pub
# Automatically selects ARM64-compatible images
```

### Manual Override

Specify architecture explicitly:

```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname test \
  --arch arm64 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

---

## Available Images by Architecture

### AMD64 Images

**Ubuntu:**
- `ubuntu-noble-amd64` - Ubuntu 24.04 LTS
- `ubuntu-jammy-amd64` - Ubuntu 22.04 LTS
- `ubuntu-focal-amd64` - Ubuntu 20.04 LTS

**Debian:**
- `debian-12-amd64` - Debian 12 (Bookworm)
- `debian-11-amd64` - Debian 11 (Bullseye)

**Rocky Linux:**
- `rocky-9-amd64` - Rocky Linux 9
- `rocky-8-amd64` - Rocky Linux 8

**AlmaLinux:**
- `almalinux-9-amd64` - AlmaLinux 9
- `almalinux-8-amd64` - AlmaLinux 8

**Fedora:**
- `fedora-39-amd64` - Fedora 39

**Alpine:**
- `alpine-3.19-amd64` - Alpine Linux 3.19

### ARM64 Images

**Ubuntu:**
- `ubuntu-noble-arm64` - Ubuntu 24.04 LTS
- `ubuntu-jammy-arm64` - Ubuntu 22.04 LTS

**Debian:**
- `debian-12-arm64` - Debian 12 (Bookworm)

**Rocky Linux:**
- `rocky-9-arm64` - Rocky Linux 9

**Fedora:**
- `fedora-39-arm64` - Fedora 39

---

## Using ARM64 Images

### Method 1: Automatic (on ARM64 host)

```bash
# On ARM64 Proxmox node (e.g., Raspberry Pi)
./pmx-wizard.sh \
  --vmid 100 \
  --vmname rpi-vm \
  --image-id ubuntu-noble-arm64 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

### Method 2: Explicit Architecture

```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname arm-vm \
  --arch arm64 \
  --image-id ubuntu-noble-arm64 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

### Method 3: Wizard Mode

```bash
./pmx-wizard.sh
```

**Steps:**
1. Create new VM
2. Select OS image
3. Choose ARM64 variant (e.g., "Ubuntu 24.04 LTS - ARM64")

---

## Architecture-Specific Considerations

### Performance

**AMD64:**
- ✅ Higher single-thread performance
- ✅ Better software compatibility
- ✅ More mature virtualization support

**ARM64:**
- ✅ Better power efficiency
- ✅ Lower heat generation
- ✅ Cost-effective for scale-out workloads

### Software Availability

**AMD64:**
- ✅ All software available
- ✅ Pre-compiled binaries widely available
- ✅ Full Docker image support

**ARM64:**
- ⚠️ Some software may require compilation
- ⚠️ Fewer pre-compiled binaries
- ✅ Growing Docker ARM64 support

### Use Case Recommendations

**Choose AMD64 for:**
- Production servers
- High-performance computing
- Legacy software
- Maximum compatibility

**Choose ARM64 for:**
- Edge computing
- IoT gateways
- Development clusters
- Cost-sensitive deployments
- Raspberry Pi clusters

---

## Cross-Architecture Deployment

### Cluster with Mixed Architectures

**Scenario:** Proxmox cluster with both AMD64 and ARM64 nodes

**Solution:** Specify target node explicitly

```bash
# Deploy to AMD64 node
./pmx-wizard.sh \
  --vmid 100 \
  --vmname amd64-vm \
  --node pve-amd64-01 \
  --image-id ubuntu-noble-amd64 \
  --ssh-key-file ~/.ssh/id_rsa.pub

# Deploy to ARM64 node
./pmx-wizard.sh \
  --vmid 101 \
  --vmname arm64-vm \
  --node pve-arm64-01 \
  --image-id ubuntu-noble-arm64 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

### Architecture Mismatch Prevention

PMX Wizard prevents architecture mismatches:

```bash
# This will fail with error
./pmx-wizard.sh \
  --vmid 100 \
  --vmname test \
  --node arm64-node \
  --image-id ubuntu-noble-amd64  # AMD64 image on ARM64 node
  --ssh-key-file ~/.ssh/id_rsa.pub

# Error: Architecture mismatch detected
# Node architecture: arm64
# Image architecture: amd64
```

---

## Custom Images for ARM64

### Add ARM64 Custom Image

```bash
# Edit custom images file
nano ~/.pmx-wizard/image-templates/custom-images.conf
```

**Add ARM64 image:**
```bash
# Custom ARM64 image
custom-ubuntu-arm64|Custom Ubuntu ARM64|ubuntu|24.04|arm64|https://your-mirror.com/ubuntu-noble-arm64.img|sha256:abc123...|Custom Ubuntu 24.04 for ARM64
```

**Use custom ARM64 image:**
```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname custom-arm \
  --image-id custom-ubuntu-arm64 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

---

## Batch Deployment with Mixed Architectures

### CSV with Architecture Column

```bash
# Create batch CSV
cat > vms.csv << EOF
vmid,vmname,node,image_id
100,amd64-vm-01,pve-amd64-01,ubuntu-noble-amd64
101,amd64-vm-02,pve-amd64-01,ubuntu-noble-amd64
102,arm64-vm-01,pve-arm64-01,ubuntu-noble-arm64
103,arm64-vm-02,pve-arm64-01,ubuntu-noble-arm64
EOF

# Deploy
./pmx-wizard.sh --batch vms.csv --ssh-key-file ~/.ssh/id_rsa.pub
```

---

## Troubleshooting

### Issue: Architecture mismatch error

**Error:**
```
❌ Architecture mismatch detected
Node architecture: arm64
Image architecture: amd64
```

**Solution:**
```bash
# Use ARM64 image
./pmx-wizard.sh \
  --vmid 100 \
  --vmname test \
  --image-id ubuntu-noble-arm64 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

### Issue: ARM64 image not found

**Error:**
```
❌ Image ID not found: ubuntu-noble-arm64
```

**Solution:**
```bash
# Check available ARM64 images
./pmx-wizard.sh --help | grep arm64

# Or view catalog
cat ~/.pmx-wizard/image-templates/catalog.conf | grep arm64
```

### Issue: VM won't boot on ARM64

**Check:**
1. **Correct architecture:**
   ```bash
   qm config 100 | grep arch
   ```

2. **UEFI boot (required for ARM64):**
   ```bash
   qm config 100 | grep bios
   # Should show: bios: ovmf
   ```

3. **Correct machine type:**
   ```bash
   qm config 100 | grep machine
   # Should show: machine: virt
   ```

### Issue: Software not available for ARM64

**Solutions:**

**Option 1: Compile from source**
```bash
# Inside ARM64 VM
git clone https://github.com/project/repo.git
cd repo
./configure
make
sudo make install
```

**Option 2: Use Docker ARM64 images**
```bash
# Use multi-arch Docker images
docker pull --platform linux/arm64 ubuntu:latest
```

**Option 3: Use AMD64 VM instead**
```bash
# Deploy to AMD64 node
./pmx-wizard.sh \
  --vmid 100 \
  --vmname amd64-vm \
  --node pve-amd64-01 \
  --image-id ubuntu-noble-amd64 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

---

## Best Practices

### 1. Use Architecture-Specific Image IDs

```bash
# Good - explicit architecture
--image-id ubuntu-noble-amd64
--image-id ubuntu-noble-arm64

# Avoid - ambiguous
--cloudimage https://cloud-images.ubuntu.com/...
```

### 2. Specify Node for Mixed Clusters

```bash
# Always specify node in mixed-architecture clusters
./pmx-wizard.sh \
  --vmid 100 \
  --vmname test \
  --node pve-arm64-01 \
  --image-id ubuntu-noble-arm64 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

### 3. Test ARM64 Deployments

```bash
# Test on single VM first
./pmx-wizard.sh \
  --vmid 999 \
  --vmname test-arm64 \
  --image-id ubuntu-noble-arm64 \
  --ssh-key-file ~/.ssh/id_rsa.pub

# Verify it works
ssh user@vm-ip

# Then deploy production VMs
```

### 4. Document Architecture in VM Names

```bash
# Include architecture in VM name
--vmname web-server-01-amd64
--vmname web-server-02-arm64
```

### 5. Use Templates for Each Architecture

```bash
# Create AMD64 template
./pmx-wizard.sh \
  --image-id ubuntu-noble-amd64 \
  --save-template base-amd64 \
  ...

# Create ARM64 template
./pmx-wizard.sh \
  --image-id ubuntu-noble-arm64 \
  --save-template base-arm64 \
  ...
```

---

## Related Documentation

- [Custom Images Guide](../advanced/CUSTOM_IMAGES.md) - Adding custom ARM64 images
- [CLI Arguments Reference](CLI_ARGUMENTS.md) - Architecture parameter
- [Batch Deployment Guide](../FEATURES/batch.md) - Mixed-architecture deployments
- [Image Catalog Guide](../CONFIGURATION/IMAGE_CATALOG_GUIDE.md) - Available images

---

**Support all architectures!** 🏗️

