# Image Catalog and --image-id Parameter Guide

**PMX Wizard v0.1.0**

---

## 📋 Table of Contents

1. [Overview](#overview)
2. [Using --image-id](#using---image-id)
3. [Available Images](#available-images)
4. [Examples](#examples)
5. [Comparison: --image-id vs --cloudimage](#comparison---image-id-vs---cloudimage)
6. [Custom Images](#custom-images)
7. [Troubleshooting](#troubleshooting)

---

## Overview

The image catalog provides a curated list of cloud-init compatible OS images with easy-to-remember IDs.

**Live catalog path:** `~/.pmx-wizard/image-templates/catalog.conf` (URLs, not downloaded images). User-added rows: `~/.pmx-wizard/image-templates/custom-images.conf`. IDs in the tables below can lag the file — list live IDs from `catalog.conf`.

### Benefits

✅ **Easy to remember:** `ubuntu-noble-amd64` vs long URL  
✅ **Always current:** URLs point to latest releases  
✅ **Verified sources:** Only official distribution images  
✅ **Architecture aware:** Separate IDs for AMD64 and ARM64  
✅ **Automatic checksums:** Built-in verification  

---

## Using --image-id

### Basic Syntax

```bash
./pmx-wizard.sh \
  --vmid <id> \
  --vmname <name> \
  --image-id <catalog-id> \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

### Example

```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname ubuntu-test \
  --image-id ubuntu-noble-amd64 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

This automatically uses:
- **Image:** Ubuntu 24.04 LTS (Noble Numbat)
- **Architecture:** AMD64 (x86_64)
- **URL:** https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img
- **Checksum:** Automatic verification

### Architecture Validation

**Important:** The wizard automatically validates that the image architecture matches the target Proxmox node.

**What happens:**
1. Image ID is looked up in catalog
2. Image architecture is extracted (e.g., `amd64` or `arm64`)
3. Target node architecture is detected
4. Compatibility is checked
5. If mismatch: Error with suggestions for compatible images
6. If compatible: VM creation proceeds

**Example of architecture mismatch:**
```bash
# Trying to use ARM64 image on AMD64 node
./pmx-wizard.sh --vmid 100 --vmname test \
  --image-id ubuntu-noble-arm64 \
  --node amd64-server

# Result:
❌ Error: Architecture mismatch!
   Image architecture: arm64
   Node architecture: x86_64

💡 Suggestion: Use an AMD64 image ID (e.g., ubuntu-noble-amd64)
```

---

## Available Images

Matches the 36 built-in entries in `lib/config.sh` (`catalog.conf`).

### Ubuntu

| Image ID | Description | Architecture |
|----------|-------------|--------------|
| `ubuntu-resolute-amd64` | Ubuntu 26.04 LTS (Resolute) | AMD64 |
| `ubuntu-resolute-arm64` | Ubuntu 26.04 LTS (Resolute) | ARM64 |
| `ubuntu-noble-amd64` | Ubuntu 24.04 LTS (Noble) | AMD64 |
| `ubuntu-noble-arm64` | Ubuntu 24.04 LTS (Noble) | ARM64 |
| `ubuntu-jammy-amd64` | Ubuntu 22.04 LTS (Jammy) | AMD64 |
| `ubuntu-jammy-arm64` | Ubuntu 22.04 LTS (Jammy) | ARM64 |
| `ubuntu-focal-amd64` | Ubuntu 20.04 LTS (Focal) | AMD64 |

**Recommended:** `ubuntu-noble-amd64` (default)

### Debian

| Image ID | Description | Architecture |
|----------|-------------|--------------|
| `debian-13-amd64` | Debian 13 (Trixie) | AMD64 |
| `debian-13-arm64` | Debian 13 (Trixie) | ARM64 |
| `debian-12-amd64` | Debian 12 (Bookworm) | AMD64 |
| `debian-12-arm64` | Debian 12 (Bookworm) | ARM64 |
| `debian-11-amd64` | Debian 11 (Bullseye) | AMD64 |

### Rocky Linux

| Image ID | Description | Architecture |
|----------|-------------|--------------|
| `rocky-10-amd64` | Rocky Linux 10 | AMD64 |
| `rocky-10-arm64` | Rocky Linux 10 | ARM64 |
| `rocky-9-amd64` | Rocky Linux 9 | AMD64 |
| `rocky-9-arm64` | Rocky Linux 9 | ARM64 |

### AlmaLinux

| Image ID | Description | Architecture |
|----------|-------------|--------------|
| `alma-10-amd64` | AlmaLinux 10 | AMD64 |
| `alma-10-arm64` | AlmaLinux 10 | ARM64 |
| `alma-9-amd64` | AlmaLinux 9 | AMD64 |
| `alma-9-arm64` | AlmaLinux 9 | ARM64 |

### CentOS Stream

| Image ID | Description | Architecture |
|----------|-------------|--------------|
| `centos-stream-10-amd64` | CentOS Stream 10 | AMD64 |
| `centos-stream-10-arm64` | CentOS Stream 10 | ARM64 |
| `centos-stream-9-amd64` | CentOS Stream 9 | AMD64 |
| `centos-stream-9-arm64` | CentOS Stream 9 | ARM64 |

### Fedora

| Image ID | Description | Architecture |
|----------|-------------|--------------|
| `fedora-42-amd64` | Fedora 42 Cloud Base | AMD64 |
| `fedora-42-arm64` | Fedora 42 Cloud Base | ARM64 |
| `fedora-41-amd64` | Fedora 41 Cloud Base | AMD64 |
| `fedora-41-arm64` | Fedora 41 Cloud Base | ARM64 |
| `fedora-40-amd64` | Fedora 40 Cloud Base | AMD64 |
| `fedora-40-arm64` | Fedora 40 Cloud Base | ARM64 |

### openSUSE

| Image ID | Description | Architecture |
|----------|-------------|--------------|
| `opensuse-leap-15.6-amd64` | openSUSE Leap 15.6 | AMD64 |
| `opensuse-tumbleweed-amd64` | openSUSE Tumbleweed (Rolling) | AMD64 |

### Arch Linux, Amazon Linux & Alpine

| Image ID | Description | Architecture |
|----------|-------------|--------------|
| `archlinux-rolling-amd64` | Arch Linux (Rolling) | AMD64 |
| `amazonlinux-2023-amd64` | Amazon Linux 2023 | AMD64 |
| `alpine-3.22-amd64` | Alpine Linux 3.22 | AMD64 |
| `alpine-3.22-arm64` | Alpine Linux 3.22 | ARM64 |

### List All Available Images

```bash
# View the catalog file
cat ~/.pmx-wizard/image-templates/catalog.conf | grep -v '^#' | grep -v '^$'

# Or extract just the IDs
cat ~/.pmx-wizard/image-templates/catalog.conf | grep -v '^#' | grep -v '^$' | cut -d'|' -f1
```

---

## Examples

### Example 1: Ubuntu Noble (Latest LTS)

```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname web-server-01 \
  --image-id ubuntu-noble-amd64 \
  --ram 4096 \
  --cpucores 2 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

### Example 2: Debian 12 for Production

```bash
./pmx-wizard.sh \
  --vmid 200 \
  --vmname prod-db-01 \
  --image-id debian-12-amd64 \
  --ram 8192 \
  --cpucores 4 \
  --disk-size 100 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

### Example 3: Rocky Linux for Enterprise

```bash
./pmx-wizard.sh \
  --vmid 300 \
  --vmname enterprise-app \
  --image-id rocky-9-amd64 \
  --ram 16384 \
  --cpucores 8 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

### Example 4: Alpine for Lightweight Container Host

```bash
./pmx-wizard.sh \
  --vmid 400 \
  --vmname docker-host \
  --image-id alpine-3.22-amd64 \
  --ram 2048 \
  --cpucores 2 \
  --disk-size 30 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

### Example 5: ARM64 for Raspberry Pi Cluster

```bash
./pmx-wizard.sh \
  --vmid 500 \
  --vmname rpi-node-01 \
  --image-id ubuntu-noble-arm64 \
  --ram 4096 \
  --cpucores 4 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

### Example 6: Using with Templates

```bash
# Template has most settings, override image
./pmx-wizard.sh \
  --template production \
  --vmid 600 \
  --vmname custom-os-vm \
  --image-id debian-12-amd64 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

**Note:** `--image-id` overrides any `VMCLOUDINITURL` in the template.

---

## Comparison: --image-id vs --cloudimage

### Using --image-id (Recommended)

```bash
--image-id ubuntu-noble-amd64
```

**Advantages:**
- ✅ Short and memorable
- ✅ Self-documenting (includes OS, version, arch)
- ✅ Always points to latest release
- ✅ Automatic checksum verification
- ✅ Curated and tested

**Disadvantages:**
- ❌ Limited to catalog images
- ❌ Requires catalog to be up-to-date

### Using --cloudimage (Direct URL)

```bash
--cloudimage https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img
```

**Advantages:**
- ✅ Works with any URL
- ✅ Can use custom/private images
- ✅ Full control over exact image

**Disadvantages:**
- ❌ Long and hard to remember
- ❌ No automatic checksum
- ❌ Must manually track updates
- ❌ Prone to typos

### Priority When Both Are Used

If you specify both (not recommended):

```bash
--image-id ubuntu-noble-amd64 \
--cloudimage https://example.com/custom.img
```

**Result:** `--image-id` wins! The catalog lookup happens AFTER template loading and overrides any `--cloudimage` value.

**Recommendation:** Use only one method to avoid confusion.

---

## Custom Images

You can add custom images to the catalog for easy reuse.

### Adding a Custom Image

1. **Edit the custom images file** (do not replace `catalog.conf`; that file is the default catalog):
   ```bash
   nano ~/.pmx-wizard/image-templates/custom-images.conf
   ```

2. **Add your custom image:**
   ```
   # Custom Images
   my-ubuntu-hardened|Ubuntu 24.04 Hardened|ubuntu|24.04|amd64|https://my-server.com/ubuntu-hardened.img|sha256:abc123...|Custom hardened Ubuntu
   my-app-server|App Server Base|ubuntu|24.04|amd64|https://my-org.com/app-server.qcow2|auto|Ubuntu with pre-installed apps
   ```

3. **Format:**
   ```
   IMAGE_ID|NAME|OS_FAMILY|VERSION|ARCH|URL|CHECKSUM|DESCRIPTION
   ```

4. **Use your custom image:**
   ```bash
   ./pmx-wizard.sh \
     --vmid 100 \
     --vmname my-vm \
     --image-id my-ubuntu-hardened \
     --ssh-key-file ~/.ssh/id_rsa.pub
   ```

### Checksum Options

| Value | Behavior |
|-------|----------|
| `auto` | Automatic verification from official sources |
| `sha256:xxxxx` | Specific SHA256 hash for strict verification |
| `none` | Skip checksum verification (not recommended) |

---

## Troubleshooting

### Error: Image ID not found

```
❌ Error: Image ID not found in catalog: ubuntu-noblr-amd64
```

**Cause:** Typo in image ID

**Solution:**
```bash
# List available IDs
cat ~/.pmx-wizard/image-templates/catalog.conf | grep -v '^#' | cut -d'|' -f1

# Correct command
./pmx-wizard.sh --vmid 100 --vmname test --image-id ubuntu-noble-amd64 --ssh-key-file ~/.ssh/id_rsa.pub
```

### Error: Catalog file not found

```
❌ Error: Image catalog file not found
```

**Cause:** Catalog file missing or corrupted

**Solution:**
```bash
# Reinitialize catalog (run wizard once)
./pmx-wizard.sh

# Or manually create
mkdir -p ~/.pmx-wizard/image-templates
# Catalog will be auto-created on next run
```

### Wrong Architecture

```
❌ Error: Architecture mismatch!
   Image architecture: arm64
   Node architecture: x86_64
```

**Cause:** Using ARM64 image on AMD64 host (or vice versa)

**Solution:**
```bash
# For AMD64/x86_64 systems (most common)
--image-id ubuntu-noble-amd64

# For ARM64 systems (Raspberry Pi, Apple Silicon)
--image-id ubuntu-noble-arm64
```

**How to check node architecture:**
```bash
# SSH to Proxmox node
ssh root@proxmox-node

# Check architecture
uname -m
# Output: x86_64 (AMD64) or aarch64 (ARM64)
```

**Architecture mapping:**
| Node Output | Use Image IDs ending in |
|-------------|-------------------------|
| `x86_64` | `-amd64` |
| `aarch64` | `-arm64` |

### Image Download Fails

```
❌ Error: Failed to download cloud image
```

**Possible causes:**
1. Network connectivity issues
2. Proxmox node can't reach internet
3. Image URL changed

**Solutions:**
```bash
# 1. Check network
ping cloud-images.ubuntu.com

# 2. Try different image
--image-id ubuntu-jammy-amd64

# 3. Use direct URL
--cloudimage https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img

# 4. Force re-download
--force-download --image-id ubuntu-noble-amd64
```

---

## Quick Reference

### Most Common Images

```bash
# Ubuntu 24.04 LTS (recommended for most users)
--image-id ubuntu-noble-amd64

# Ubuntu 22.04 LTS (stable, widely tested)
--image-id ubuntu-jammy-amd64

# Debian 12 (stable, minimal)
--image-id debian-12-amd64

# Rocky Linux 9 (RHEL-compatible)
--image-id rocky-9-amd64
```

### Complete Example

```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname my-server \
  --image-id ubuntu-noble-amd64 \
  --ram 4096 \
  --cpucores 2 \
  --disk-size 50 \
  --storage local-zfs \
  --bridge vmbr0 \
  --ssh-key-file ~/.ssh/id_rsa.pub \
  --node pve1
```

---

## Summary

- ✅ Use `--image-id` for catalog images (recommended)
- ✅ Use `--cloudimage` for custom URLs
- ✅ `--image-id` overrides template and `--cloudimage`
- ✅ Catalog provides curated, verified images
- ✅ Custom images can be added to catalog
- ✅ Always specify architecture (amd64 or arm64)

**For more information:**
- See `./pmx-wizard.sh --help`
- See [CLI parameter priority](CLI_PARAMETER_PRIORITY.md)
- View catalog: `~/.pmx-wizard/image-templates/catalog.conf`
- Custom rows: `~/.pmx-wizard/image-templates/custom-images.conf`

---

**Happy VM building!** 🚀

