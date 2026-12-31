# Custom Cloud Images Guide

**PMX Wizard** includes a comprehensive image catalog system for managing cloud images. This guide covers using the image catalog, adding custom images, and managing image references.

---

## 📋 Table of Contents

- [Image Catalog Overview](#image-catalog-overview)
- [Using Image Catalog](#using-image-catalog)
- [Adding Custom Images](#adding-custom-images)
- [Image Catalog Format](#image-catalog-format)
- [Direct Image URLs](#direct-image-urls)
- [Image Management](#image-management)

---

## Image Catalog Overview

The image catalog provides a centralized way to manage cloud image references with friendly IDs.

**Location:** `~/.pmx-wizard/image-templates/catalog.conf`

**Benefits:**
- ✅ **Friendly IDs** - Use `ubuntu-noble-amd64` instead of long URLs
- ✅ **Version management** - Track OS versions and architectures
- ✅ **Checksums** - Verify image integrity
- ✅ **Metadata** - Store descriptions and OS family information
- ✅ **Custom images** - Add your own cloud images

---

## Using Image Catalog

### Method 1: CLI with Image ID (Recommended)

```bash
# Use image ID from catalog
./pmx-wizard.sh \
  --vmid 100 \
  --vmname ubuntu-server \
  --image-id ubuntu-noble-amd64 \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

**Available Image IDs:**

**Ubuntu LTS:**
- `ubuntu-noble-amd64` - Ubuntu 24.04 LTS (Noble) - AMD64
- `ubuntu-noble-arm64` - Ubuntu 24.04 LTS (Noble) - ARM64
- `ubuntu-jammy-amd64` - Ubuntu 22.04 LTS (Jammy) - AMD64
- `ubuntu-jammy-arm64` - Ubuntu 22.04 LTS (Jammy) - ARM64
- `ubuntu-focal-amd64` - Ubuntu 20.04 LTS (Focal) - AMD64

**Debian:**
- `debian-12-amd64` - Debian 12 (Bookworm) - AMD64
- `debian-12-arm64` - Debian 12 (Bookworm) - ARM64
- `debian-11-amd64` - Debian 11 (Bullseye) - AMD64

**Rocky Linux:**
- `rocky-9-amd64` - Rocky Linux 9 - AMD64
- `rocky-9-arm64` - Rocky Linux 9 - ARM64
- `rocky-8-amd64` - Rocky Linux 8 - AMD64

**AlmaLinux:**
- `almalinux-9-amd64` - AlmaLinux 9 - AMD64
- `almalinux-8-amd64` - AlmaLinux 8 - AMD64

**Fedora:**
- `fedora-39-amd64` - Fedora 39 - AMD64
- `fedora-39-arm64` - Fedora 39 - ARM64

### Method 2: Interactive Wizard

```bash
./pmx-wizard.sh
```

**Steps:**
1. Select "Create new VM"
2. Choose "Select from image catalog"
3. Browse available images
4. Select desired image

### Method 3: List Available Images

```bash
# View help to see all image IDs
./pmx-wizard.sh --help | grep -A 30 "AVAILABLE IMAGE IDs"
```

---

## Adding Custom Images

### Step 1: Find Cloud Image URL

**Ubuntu:**
```
https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img
```

**Debian:**
```
https://cloud.debian.org/images/cloud/bookworm/latest/debian-12-generic-amd64.qcow2
```

**Rocky Linux:**
```
https://download.rockylinux.org/pub/rocky/9/images/x86_64/Rocky-9-GenericCloud-Base.latest.x86_64.qcow2
```

### Step 2: Add to Custom Images File

**Edit custom images file:**
```bash
nano ~/.pmx-wizard/image-templates/custom-images.conf
```

**Add entry:**
```bash
# Format: IMAGE_ID|NAME|OS_FAMILY|VERSION|ARCH|URL|CHECKSUM|DESCRIPTION

# Custom Ubuntu image
custom-ubuntu-noble|Ubuntu Noble Custom|ubuntu|24.04|amd64|https://your-mirror.com/ubuntu-noble.img|sha256:abc123...|Custom Ubuntu 24.04 image

# Custom Debian image
custom-debian-12|Debian 12 Custom|debian|12|amd64|https://your-mirror.com/debian-12.qcow2|sha256:def456...|Custom Debian 12 image

# Internal company image
company-base-image|Company Base Image|ubuntu|22.04|amd64|https://internal-repo.company.com/base.img||Company standard base image
```

**Field descriptions:**
- `IMAGE_ID` - Unique identifier (use in `--image-id`)
- `NAME` - Human-readable name
- `OS_FAMILY` - OS family (ubuntu, debian, rocky, alma, fedora, etc.)
- `VERSION` - OS version
- `ARCH` - Architecture (amd64, arm64)
- `URL` - Direct download URL
- `CHECKSUM` - SHA256 checksum (optional but recommended)
- `DESCRIPTION` - Description

### Step 3: Use Custom Image

```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname custom-vm \
  --image-id custom-ubuntu-noble \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

---

## Image Catalog Format

### Catalog File Structure

**Location:** `~/.pmx-wizard/image-templates/catalog.conf`

**Format:**
```bash
# Comment lines start with #
IMAGE_ID|NAME|OS_FAMILY|VERSION|ARCH|URL|CHECKSUM|DESCRIPTION
```

**Example entries:**
```bash
# Ubuntu 24.04 LTS
ubuntu-noble-amd64|Ubuntu 24.04 LTS (Noble)|ubuntu|24.04|amd64|https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img|sha256:abc123...|Ubuntu 24.04 LTS Noble Numbat

# Debian 12
debian-12-amd64|Debian 12 (Bookworm)|debian|12|amd64|https://cloud.debian.org/images/cloud/bookworm/latest/debian-12-generic-amd64.qcow2|sha256:def456...|Debian 12 Bookworm

# Rocky Linux 9
rocky-9-amd64|Rocky Linux 9|rocky|9|amd64|https://download.rockylinux.org/pub/rocky/9/images/x86_64/Rocky-9-GenericCloud-Base.latest.x86_64.qcow2||Rocky Linux 9 Enterprise
```

### Custom Images File

**Location:** `~/.pmx-wizard/image-templates/custom-images.conf`

**Same format as catalog.conf** - entries here override catalog entries with same IMAGE_ID

---

## Direct Image URLs

### Using --cloudimage Parameter

For one-off deployments or testing, use direct URLs:

```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname test-vm \
  --cloudimage https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

**Note:** `--image-id` takes precedence over `--cloudimage` if both are specified.

### When to Use Direct URLs

**Use `--cloudimage` for:**
- ✅ Testing new images
- ✅ One-off deployments
- ✅ Images not in catalog

**Use `--image-id` for:**
- ✅ Production deployments
- ✅ Standardized images
- ✅ Batch deployments
- ✅ Repeatable configurations

---

## Image Management

### View Catalog

```bash
# View default catalog
cat ~/.pmx-wizard/image-templates/catalog.conf

# View custom images
cat ~/.pmx-wizard/image-templates/custom-images.conf
```

### Update Image URL

**Edit catalog:**
```bash
nano ~/.pmx-wizard/image-templates/custom-images.conf
```

**Update URL:**
```bash
# Old
custom-ubuntu|Ubuntu Custom|ubuntu|24.04|amd64|https://old-url.com/image.img||Custom Ubuntu

# New
custom-ubuntu|Ubuntu Custom|ubuntu|24.04|amd64|https://new-url.com/image.img|sha256:new123...|Custom Ubuntu - Updated
```

### Remove Custom Image

```bash
# Edit custom images file
nano ~/.pmx-wizard/image-templates/custom-images.conf

# Delete or comment out the line
# custom-old-image|...
```

### Verify Image Checksum

```bash
# Download image
wget https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img

# Calculate SHA256
sha256sum noble-server-cloudimg-amd64.img

# Add checksum to catalog
# ubuntu-noble-amd64|...|sha256:calculated_checksum_here|...
```

---

## Advanced Usage

### Batch Deployment with Custom Images

```bash
# Create batch CSV
cat > vms.csv << EOF
vmid,vmname,image_id
101,web-01,custom-ubuntu-noble
102,web-02,custom-ubuntu-noble
103,db-01,custom-debian-12
EOF

# Deploy
./pmx-wizard.sh --batch vms.csv --ssh-key-file ~/.ssh/id_rsa.pub
```

### Template with Custom Image

```bash
# Create VM template with custom image
./pmx-wizard.sh \
  --vmid 100 \
  --vmname template-vm \
  --image-id custom-ubuntu-noble \
  --ram 2048 \
  --cpucores 2 \
  --ssh-key-file ~/.ssh/id_rsa.pub \
  --save-template my-custom-template

# Use template
./pmx-wizard.sh \
  --vmid 101 \
  --vmname prod-vm \
  --template my-custom-template
```

### Mirror Official Images

```bash
# Download official image to local mirror
wget https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img \
  -O /var/www/html/images/ubuntu-noble-amd64.img

# Add to custom images
cat >> ~/.pmx-wizard/image-templates/custom-images.conf << EOF
ubuntu-noble-local|Ubuntu Noble Local Mirror|ubuntu|24.04|amd64|http://local-mirror.lan/images/ubuntu-noble-amd64.img||Local mirror of Ubuntu 24.04
EOF

# Use local mirror
./pmx-wizard.sh \
  --vmid 100 \
  --vmname test \
  --image-id ubuntu-noble-local \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

---

## Troubleshooting

### Issue: Image ID not found

**Error:**
```
❌ Image ID not found in catalog: my-custom-image
```

**Solution:**
```bash
# Check custom images file exists
ls -l ~/.pmx-wizard/image-templates/custom-images.conf

# Verify IMAGE_ID matches exactly
grep "my-custom-image" ~/.pmx-wizard/image-templates/custom-images.conf

# Check format (pipe-separated)
cat ~/.pmx-wizard/image-templates/custom-images.conf
```

### Issue: Image download fails

**Error:**
```
❌ Failed to download cloud image
```

**Solution:**
```bash
# Test URL manually
wget --spider https://your-image-url.com/image.img

# Check network connectivity
ping cloud-images.ubuntu.com

# Try direct download
wget https://your-image-url.com/image.img
```

### Issue: Checksum mismatch

**Error:**
```
⚠️  Image checksum mismatch
```

**Solution:**
```bash
# Recalculate checksum
sha256sum downloaded-image.img

# Update catalog with correct checksum
nano ~/.pmx-wizard/image-templates/custom-images.conf
```

### Debug Image Selection

```bash
# Enable debug mode
./pmx-wizard.sh --debug \
  --image-id custom-ubuntu-noble \
  --vmid 100 \
  --vmname test

# Look for:
# [DEBUG] Loading image from catalog: custom-ubuntu-noble
# [DEBUG] Image URL: https://...
# [DEBUG] Image checksum: sha256:...
```

---

## Related Documentation

- [Image Catalog Guide](../CONFIGURATION/IMAGE_CATALOG_GUIDE.md) - Detailed catalog documentation
- [CLI Arguments Reference](../reference/CLI_ARGUMENTS.md) - All CLI options
- [Batch Deployment Guide](../FEATURES/batch.md) - Batch VM creation
- [Template System Guide](../FEATURES/templates.md) - VM templates

---

**Manage your cloud images like a pro!** 📦

