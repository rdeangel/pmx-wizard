# CLI Arguments Reference

Single CLI catalog for `pmx-wizard.sh`. `parse_arguments` recognizes **56** unique long flags this tick
(aliases counted separately: `--name`/`--vmname`, `--cloudimage`/`--cloud-image`, `--cpucores`/`--cores`).
Network templates use `--network-template-type` plus `--network-template-name`.
Live IPv4 flags are `--ipv4-address`, `--ipv4-gateway`, `--ipv4-prefix`, `--ipv4-dns`.

## Quick Reference

```bash
./pmx-wizard.sh [MODE] [VM_CONFIG] [NETWORK] [IPV6] [USER] [CLOUD_INIT] [TEMPLATES] [EXECUTION] [DEBUG] [HELP]
```

---

## Mode Control Arguments

Control how PMX Wizard operates.

### `--non-interactive`
**Description:** Run in CLI mode without dialog prompts  
**Type:** Flag (no value)  
**Default:** Auto-detected based on arguments  
**Example:**
```bash
./pmx-wizard.sh --non-interactive --vmid 100 --vmname test
```

### `--batch`
**Description:** Batch mode for non-interactive deployment (equivalent to `--non-interactive`)
**Type:** Flag (no value)
**Default:** Off
**Notes:**
- This flag is functionally equivalent to `--non-interactive`
- It does NOT provide VM count functionality for creating multiple VMs
- To create multiple VMs from CLI, use bash loops (see [Batch Deployment Guide](../FEATURES/batch.md))
- For interactive batch deployment with VM count, use the wizard's batch deployment menu

**Example:**
```bash
# Single VM deployment in batch mode
./pmx-wizard.sh --batch --template web-server --vmid 100 --vmname web01

# For multiple VMs, use a bash loop:
for i in {1..5}; do
    ./pmx-wizard.sh --batch --template web-server \
        --vmid $((100 + i)) --vmname "web0$i"
done
```

### `--quiet`
**Description:** Minimal output (errors only)  
**Type:** Flag (no value)  
**Default:** Off  
**Example:**
```bash
./pmx-wizard.sh --quiet --vmid 100 --vmname test
```

### `--verbose`
**Description:** Verbose output with detailed information  
**Type:** Flag (no value)  
**Default:** Off  
**Example:**
```bash
./pmx-wizard.sh --verbose --vmid 100 --vmname test
```

### `-w`, `--wizard`
**Description:** Force interactive wizard mode  
**Type:** Flag (no value)  
**Default:** Auto-detected  
**Example:**
```bash
./pmx-wizard.sh --wizard
```

### `--delete-only`
**Description:** Delete VM mode (requires --vmid, skips creation)  
**Type:** Flag (no value)  
**Default:** Off  
**Example:**
```bash
./pmx-wizard.sh --delete-only --vmid 100
```

### `--vm-info`
**Description:** Read-only report of an existing VM: status, cores, memory, `net0`, `ipconfig0` and the guest's
IP addresses (QEMU guest agent). Uses the script's own authentication, so callers never handle the API token.  
**Type:** Flag (no value; requires `--vmid`)  
**Default:** Off  
**Notes:**
- Combine with `--json` for one JSON object on stdout (logs on stderr). Fields: `vmid`, `name`, `node`, `status`,
  `uptime_s`, `cores`, `memory_mb`, `net0`, `ipconfig0`, `ip`, `interfaces[]` (`name`, `mac`, `ipv4[]`, `ipv6[]`;
  `lo` and link-local IPv6 omitted), `agent_error`
- `ip` is the first IPv4 of the interface whose MAC matches `net0` (else of any interface)
- Guest IPs need `qemu-guest-agent` running in the VM and `VM.GuestAgent.Audit` on the VM (PVE 8: `VM.Monitor`).
  Without them the rest of the report still works; `interfaces`/`ip` are `null` and `agent_error` gives the reason
  (HTTP 403 = missing privilege; HTTP 500 = agent not running yet, re-run after boot)
- Exit 0 = VM found; 1 = not found, not accessible, or combined with `--dry-run`/`--delete-only`
**Example:**
```bash
./pmx-wizard.sh --vm-info --vmid 100 --json | jq -r .ip
```

### `--discover`
**Description:** Read-only report of everything the configured credentials can use to create a VM, so callers
(agents included) pick valid values without the API token, curl or SSH.  
**Type:** Flag (no value; optional `--node`)  
**Default:** Off  
**Notes:**
- Node = `--node`, else `PROXMOX_NODE`, else the first online node
- With `--json`, fields: `node`, `arch`, `nodes`, `pool`, `storages[]` (`content`, `avail_gb`), `vm_storages`,
  `import_storages`, `bridges`, `vmids` (`free[]`, `any_free_vmid`, `allowed_count`), `existing_vms`,
  `can_read_guest_ips`, `images[]` (filtered by node arch), `cloudinit_templates[]` (`needs_set` = `PMX_*` vars
  to pass with `--set`), `username_rule`
- `vmids.free` lists up to 5 IDs that are unused **and** allocatable (per-VMID `VM.Allocate` ACLs, or any ID when
  `VM.Allocate` is held on `/`, `/vms` or a pool)
- Lists are filtered by permission: empty means "no access", not "none exist"
**Example:**
```bash
./pmx-wizard.sh --discover --json | jq '{node, vm_storages, bridges, free: .vmids.free}'
```

### `--dry-run`
**Description:** Validate configuration and display planned commands and configurations without making changes  
**Type:** Flag (no value)  
**Default:** Off  
**Notes:**
- CLI mode only (cannot be combined with `--wizard` or `--delete-only`)
- Skips Proxmox authentication and node connectivity checks
- Prints redacted cloud-init YAML configurations and planned qm commands
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --dry-run
```

### `--json`
**Description:** Emit structured JSON result to stdout  
**Type:** Flag (no value)  
**Default:** Off  
**Notes:**
- CLI mode only (cannot be combined with `--wizard` or `--delete-only`)
- Progress messages, banners, and diagnostic logs are redirected to stderr via file descriptor redirect
- Emits schema-valid JSON on success (`{"status":"created",...}`) or dry-run (`{"status":"dry-run",...}`)
- **Failure Contract:** On any failure or invalid parameters, stdout is completely empty, the process exits
  with a non-zero exit code, and all diagnostics are printed to stderr (no JSON error object is emitted)

**JSON Schema:**
```json
{
  "status": "created" | "dry-run",
  "vmid": 954,
  "vmname": "dry01",
  "node": "pve1" | null,
  "resources": {
    "cores": 2,
    "ram_mb": 2048,
    "disk_gb": 10,
    "storage": "local-lvm",
    "bridge": "vmbr0",
    "vlan": null
  },
  "network": {
    "type": "static" | "dhcp",
    "ipv4": {
      "address": "192.168.1.54",
      "prefix": "24",
      "gateway": "192.168.1.1"
    } | null,
    "ipv6": null
  },
  "cloudinit": {
    "mode": "iso" | "cicustom",
    "snippet_storage": "local" | null
  },
  "auto_start": false
}
```

**Examples:**
```bash
# Pretty-printed JSON output
./pmx-wizard.sh --vmid 100 --vmname test --dry-run --json | jq .

# Extract VM ID in scripts / pipelines
VM_ID=$(./pmx-wizard.sh --vmid 100 --vmname test --dry-run --json | jq -r .vmid)
```

---


## VM Configuration Arguments

Configure the virtual machine hardware and basic settings.

### `-i`, `--vmid <id>`
**Description:** VM ID (must be unique in Proxmox cluster)  
**Type:** Integer (100-999999)  
**Required:** Yes (for CLI mode)  
**Default:** None  
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test
```

### `-n`, `--name`, `--vmname <name>`
**Description:** VM name (DNS compliant hostname)  
**Type:** String (lowercase, numbers, hyphens)  
**Required:** Yes (for CLI mode)  
**Default:** None  
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname web-server-01
```

### `-r`, `--ram <mb>`
**Description:** RAM size in megabytes  
**Type:** Integer (minimum 512)  
**Default:** 2048 (2 GB)  
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --ram 4096
```

### `-p`, `--cpucores`, `--cores <n>`
**Description:** Number of CPU cores  
**Type:** Integer (minimum 1)  
**Default:** 2  
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --cpucores 4
```

### `-s`, `--storage <name>`
**Description:** Storage name for VM disk  
**Type:** String (must exist in Proxmox)  
**Default:** local-zfs (or first available)  
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --storage local-lvm
```

### `-d`, `--disk-size <gb>`
**Description:** Disk size in gigabytes  
**Type:** Integer (minimum 10)  
**Default:** 20  
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --disk-size 50
```

### `-a`, `--arch <architecture>`
**Description:** VM architecture  
**Type:** String (amd64, arm64)  
**Default:** amd64  
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --arch arm64
```

---

## Network Configuration Arguments

Configure VM networking.

### `-b`, `--bridge <name>`
**Description:** Network bridge  
**Type:** String (must exist in Proxmox)  
**Default:** vmbr0  
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --bridge vmbr1
```

### `-m`, `--mac <address>`
**Description:** MAC address (optional, auto-generated if not specified)  
**Type:** String (format: XX:XX:XX:XX:XX:XX)  
**Default:** Auto-generated  
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --mac 52:54:00:12:34:56
```

### `--vlan <id>`
**Description:** VLAN ID. Requires `--vlan-mode`.  
**Type:** Integer (1-4094)  
**Default:** None (no VLAN)  
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --vlan 10 --vlan-mode host
```

### `--vlan-mode <host|guest>`
**Description:** Where the VLAN tag is applied. Required with `--vlan`.
- `host`: Proxmox tags the VM NIC (`net0 ... tag=<id>`). The bridge must be VLAN-aware; the VM sees untagged
  traffic. Refused when `--bridge` is an SDN VNet (the VNet already carries its tag; use the VNet without `--vlan`).
- `guest`: the VM tags its own traffic: cloud-init writes a netplan `vlan<id>` sub-interface carrying the IP/DHCP,
  and the parent NIC gets no address. The bridge port must pass tagged frames (trunk).

**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --vlan 10 --vlan-mode guest
```

### `--network-type <type>`
**Description:** Network configuration type  
**Type:** String (dhcp, static)  
**Default:** dhcp  
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --network-type static
```

### `--ipv4-address <ip>`
**Description:** Static IPv4 address (also sets `--network-type` to static). Same flag substitutes `${IPV4_ADDRESS}` in advanced network templates.  
**Type:** String (IPv4 address)  
**Default:** None  
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --ipv4-address 192.168.1.100
```

### `--ipv4-gateway <ip>`
**Description:** IPv4 gateway. Same flag substitutes `${IPV4_GATEWAY}` in advanced network templates.  
**Type:** String (IPv4 address)  
**Default:** None  
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --ipv4-gateway 192.168.1.1
```

### `--ipv4-prefix <length>`
**Description:** IPv4 prefix length (CIDR integer, e.g. 24 for /24). Same flag substitutes `${IPV4_PREFIX}` in advanced network templates. Not a dotted netmask; there is no separate `--ipv4-netmask` flag.  
**Type:** Integer (1–32)  
**Default:** 24  
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --ipv4-address 192.168.1.100 --ipv4-prefix 24
```

### `--ipv4-dns <dns1,dns2>`
**Description:** IPv4 DNS servers (comma-separated; parser stores the first two).  
**Type:** String (comma-separated IPv4 addresses)  
**Default:** None  
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --ipv4-dns 8.8.8.8,8.8.4.4
```

---

## IPv6 Configuration Arguments

Configure IPv6 networking for the VM.

### `--ipv6-address <address>`
**Description:** IPv6 address for the VM
**Type:** String (IPv6 address)
**Default:** None (IPv6 disabled)
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --ipv6-address 2001:db8::100
```

### `--ipv6-prefix <length>`
**Description:** IPv6 prefix length. Same flag substitutes `${IPV6_PREFIX}` in advanced network templates.
**Type:** Integer (1–128)
**Default:** 64
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --ipv6-address 2001:db8::100 --ipv6-prefix 64
```

### `--ipv6-gateway <address>`
**Description:** IPv6 gateway address
**Type:** String (IPv6 address)
**Default:** None
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --ipv6-gateway 2001:db8::1
```

### `--ipv6-dns <servers>`
**Description:** IPv6 DNS servers (comma-separated)
**Type:** String (comma-separated IPv6 addresses)
**Default:** None
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --ipv6-dns "2001:4860:4860::8888,2001:4860:4860::8844"
```

---

## Advanced Network Configuration

The `--ipv4-*` and `--ipv6-*` flags above are the only IP override flags. Pair them with `--network-template-type` and `--network-template-name`. Built-in advanced names include `bonded-lacp`, `bridge-vlans`, `multi-interface`, `kubernetes-node` (network, not cloud-init), `ipv6-dualstack`, `jumbo-frames`. Simple names: `dhcp-default`, `datacenter-static`.

### `--network-template-type <type>`
**Description:** Network template type (simple or advanced)
**Type:** String (simple, advanced)
**Required:** Yes when using network templates
**Default:** None
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test \
  --network-template-type advanced --network-template-name ipv6-dualstack
```

### `--network-template-name <name>`
**Description:** Network template name from `~/.pmx-wizard/network-templates/` (filename without `.yaml`)
**Type:** String
**Required:** Yes when using `--network-template-type`
**Default:** None
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test \
  --network-template-type advanced --network-template-name ipv6-dualstack
```

### `--dns-search <domain>`
**Description:** DNS search domain  
**Type:** String (domain name)  
**Default:** None  
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --dns-search example.com
```

### `--mtu <size>`
**Description:** MTU size  
**Type:** Integer (576-9000)  
**Default:** 1500  
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --mtu 9000
```

---

## User Configuration Arguments

Configure user accounts and authentication.

### `-u`, `--username <name>`
**Description:** Username for VM user account  
**Type:** String  
**Default:** user_name  
**Notes:**
- Lowercase letters, digits, `_`, `-`; max 32 characters
- Rejected: names that already exist as a user or group in Ubuntu/Debian cloud images (`admin`, `adm`, `sudo`,
  `docker`, `lxd`, `root`, `www-data`, ...). cloud-init's `useradd` fails on them (Ubuntu 24.04 ships an `admin`
  group), so the user is never created: no SSH/password login and `cloud-final.service` fails
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --username sysadmin
```

### `--password-hash <hash>`
**Description:** Password hash (use mkpasswd -m sha-512)  
**Type:** String (SHA-512 hash)  
**Default:** None  
**Example:**
```bash
HASH=$(mkpasswd -m sha-512 "SecretPassword")
./pmx-wizard.sh --vmid 100 --vmname test --password-hash "$HASH"
```

### `--password-file <path>`
**Description:** Path to file containing plaintext password or precomputed SHA-512 hash  
**Type:** String (file path)  
**Default:** None  
**Notes:**
- Mutually exclusive with `--password-hash`
- If the file contains a precomputed `$6$` (SHA-512) hash, it is used directly; anything else is hashed as plaintext
- Plaintext passwords in the file are automatically hashed using `mkpasswd -m sha-512`
- Avoids exposing passwords or hashes in shell history and process tables
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --password-file /path/to/secret.txt
```


### `--ssh-key <key>`
**Description:** SSH public key (full key string)  
**Type:** String (SSH public key)  
**Default:** None  
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --ssh-key "ssh-rsa AAAA..."
```

### `--ssh-key-file <path>`
**Description:** Path to SSH public key file  
**Type:** String (file path)  
**Default:** None  
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --ssh-key-file ~/.ssh/id_rsa.pub
```

---

## Cloud-Init Configuration Arguments

Configure cloud-init and cloud images.

### `--image-id <id>`
**Description:** Select OS image from catalog by ID (overrides --cloudimage and template URLs)
**Type:** String (catalog ID)
**Default:** None
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --image-id ubuntu-noble-amd64
```

**Available Images:**
- `ubuntu-resolute-amd64` / `-arm64` - Ubuntu 26.04 LTS (Resolute)
- `ubuntu-noble-amd64` / `-arm64` - Ubuntu 24.04 LTS (Noble)
- `ubuntu-jammy-amd64` / `-arm64` - Ubuntu 22.04 LTS (Jammy)
- `debian-13-amd64` / `-arm64` - Debian 13 (Trixie)
- `debian-12-amd64` / `-arm64` - Debian 12 (Bookworm)
- `rocky-10-amd64` / `-arm64` - Rocky Linux 10
- `rocky-9-amd64` / `-arm64` - Rocky Linux 9
- `alma-10-amd64` / `-arm64` - AlmaLinux 10
- `alma-9-amd64` / `-arm64` - AlmaLinux 9
- `centos-stream-10-amd64` / `-arm64` - CentOS Stream 10
- `centos-stream-9-amd64` / `-arm64` - CentOS Stream 9
- `fedora-42-amd64` / `-arm64` - Fedora 42
- `fedora-41-amd64` / `-arm64` - Fedora 41
- `opensuse-leap-15.6-amd64` - openSUSE Leap 15.6
- `opensuse-tumbleweed-amd64` - openSUSE Tumbleweed
- `archlinux-rolling-amd64` - Arch Linux Rolling
- `amazonlinux-2023-amd64` - Amazon Linux 2023
- `alpine-3.22-amd64` / `-arm64` - Alpine Linux 3.22

**Notes:**
- Automatically validates architecture compatibility with target node
- Overrides any `--cloudimage` URL or template image setting
- Live catalog: `~/.pmx-wizard/image-templates/catalog.conf` (URLs, not downloaded images). IDs above can lag the file.

### `-c`, `--cloudimage`, `--cloud-image <url>`
**Description:** Cloud image URL (direct URL instead of catalog ID). `--cloud-image` is an alias of `--cloudimage`.
**Type:** String (HTTP/HTTPS URL)
**Default:** Ubuntu Noble amd64 catalog URL (`apply_defaults`)
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test \
    --cloudimage "https://cloud-images.ubuntu.com/jammy/current/jammy-server-cloudimg-amd64.img"
```

### `--cloudinit-template <name>`
**Description:** Cloud-init template name (15 built-in YAML names; `development`; no `minimal`)
**Type:** String (template name from `~/.pmx-wizard/cloud-init-templates/`)
**Default:** None (`apply_defaults` does not set this)
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --cloudinit-template web-server
```

### `-U`, `--packages-url <url>`
**Description:** Package repository URL
**Type:** String (HTTP/HTTPS URL)
**Default:** Distribution default
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --packages-url "http://mirror.example.com/ubuntu"
```

### `--cicustom [storage]`
**Description:** Deliver cloud-init data via Proxmox snippets instead of generating and attaching an ISO CD-ROM  
**Type:** Optional String (storage name supporting snippets)  
**Default:** local (if flag is passed without argument)  
**Notes:**
- Creates a standard Proxmox cloudinit drive (`--scsi2 <storage>:cloudinit`)
- Uploads snippets `user-<vmid>.yaml` and `network-<vmid>.yaml` to the target storage snippets directory
- Sets `qm set <vmid> --cicustom` with `user=<storage>:snippets/user-<vmid>.yaml`
  and `network=<storage>:snippets/network-<vmid>.yaml`
- Eliminates dependency on local ISO building tools (`cloud-localds`)
- **Requirements & Constraints:**
  - Requires local execution on the Proxmox node or SSH access to the target node
    (snippets cannot be uploaded via API)
  - The target storage pool must have the `snippets` content type enabled
    (e.g. `pvesm set <storage> --content <existing>,snippets`)
  - Storage name must match `^[A-Za-z0-9][A-Za-z0-9._-]*$`
- When deleting the VM (`--delete-only`), local snippet files are cleaned up automatically
**Example:**
```bash
# Use default 'local' snippets storage
./pmx-wizard.sh --vmid 100 --vmname test --cicustom

# Or specify a custom snippets storage pool
./pmx-wizard.sh --vmid 100 --vmname test --cicustom nfs-snippets
```

---


## Template Configuration Arguments

Work with VM templates.

### `--template <name>`
**Description:** Load VM template  
**Type:** String (template name from ~/.pmx-wizard/templates/)  
**Default:** None  
**Example:**
```bash
./pmx-wizard.sh --template production-web --vmid 100 --vmname web01
```

### `--save-template <name>`
**Description:** Save configuration as template  
**Type:** String (template name)  
**Default:** None  
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --save-template my-template
```

Network templates use `--network-template-type` + `--network-template-name` (see Advanced Network Configuration).

---

## Execution Configuration Arguments

Control how PMX Wizard executes commands.

### `--execution-mode <mode>`
**Description:** Ignored; accepted so saved configs and old scripts keep working. The transport is automatic:
`pvesh` when running on a Proxmox VE node, otherwise the HTTPS API. Passing the flag prints a deprecation
warning (the value has no effect).  
**Type:** String  

### `--node <name>`
**Description:** Target Proxmox node  
**Type:** String (node name)  
**Default:** Auto-detected (single node) or prompted (multi-node)  
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --node pve1
```

### `-f`, `--force-download`
**Description:** Force download cloud image (ignore cache)  
**Type:** Flag (no value)  
**Default:** Off (use cached image if available)  
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --force-download
```

### `--auto-start`
**Description:** Start VM after creation  
**Type:** Flag (no value)  
**Default:** On  
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --auto-start
```

### `--no-start`
**Description:** Don't start VM after creation  
**Type:** Flag (no value)  
**Default:** Off  
**Example:**
```bash
./pmx-wizard.sh --vmid 100 --vmname test --no-start
```

---

## Debug Options

Enable debugging and logging.

### `--debug`
**Description:** Enable console debug output  
**Type:** Flag (no value)  
**Default:** Off  
**Example:**
```bash
./pmx-wizard.sh --debug --vmid 100 --vmname test
```

### `--debug-file`
**Description:** Enable file debug output (quiet console)  
**Type:** Flag (no value)  
**Default:** Off  
**Example:**
```bash
./pmx-wizard.sh --debug-file --vmid 100 --vmname test
```

### `--debug-all`
**Description:** Enable both console and file debug  
**Type:** Flag (no value)  
**Default:** Off  
**Example:**
```bash
./pmx-wizard.sh --debug-all --vmid 100 --vmname test
```

### `--debug-status`
**Description:** Show current debug configuration  
**Type:** Flag (no value)  
**Default:** N/A  
**Example:**
```bash
./pmx-wizard.sh --debug-status
```

---

## Help

### `-h`, `--help`
**Description:** Show help message  
**Type:** Flag (no value)  
**Default:** N/A  
**Example:**
```bash
./pmx-wizard.sh --help
```

---

## Complete Examples

### Minimal VM
```bash
./pmx-wizard.sh --vmid 100 --vmname minimal-vm
```

### Web Server with IPv4 address
```bash
./pmx-wizard.sh \
    --vmid 101 \
    --vmname web01 \
    --ram 4096 \
    --cpucores 2 \
    --disk-size 50 \
    --network-type static \
    --ipv4-address 192.168.1.100 \
    --ipv4-gateway 192.168.1.1 \
    --ipv4-prefix 24 \
    --ipv4-dns 8.8.8.8 \
    --username webadmin \
    --ssh-key-file ~/.ssh/id_rsa.pub \
    --cloudinit-template web-server \
    --auto-start
```

### Database Server from Template
```bash
./pmx-wizard.sh \
    --template database-production \
    --vmid 102 \
    --vmname db01 \
    --node pve2
```

### Ubuntu Server using Image Catalog
```bash
./pmx-wizard.sh \
    --vmid 103 \
    --vmname ubuntu-server \
    --image-id ubuntu-noble-amd64 \
    --ram 4096 \
    --cpucores 2 \
    --ssh-key-file ~/.ssh/id_rsa.pub \
    --auto-start
```

### ARM64 VM
```bash
./pmx-wizard.sh \
    --vmid 104 \
    --vmname arm-test \
    --arch arm64 \
    --image-id ubuntu-noble-arm64 \
    --node pxvirt \
    --ram 2048 \
    --cpucores 2
```

### Dual Stack IPv4/IPv6 Configuration
```bash
./pmx-wizard.sh \
    --vmid 105 \
    --vmname dual-stack \
    --image-id debian-12-amd64 \
    --network-type static \
    --ipv4-address 192.168.1.100 \
    --ipv4-gateway 192.168.1.1 \
    --ipv4-prefix 24 \
    --ipv6-address 2001:db8::100 \
    --ipv6-gateway 2001:db8::1 \
    --ipv6-prefix 64 \
    --ipv6-dns "2001:4860:4860::8888,2001:4860:4860::8844" \
    --ssh-key-file ~/.ssh/id_rsa.pub
```

### Custom Cloud Image
```bash
./pmx-wizard.sh \
    --vmid 106 \
    --vmname custom-vm \
    --cloudimage "https://cloud.debian.org/images/cloud/bookworm/latest/debian-12-generic-amd64.qcow2" \
    --force-download
```

### Offline Dry-Run Validation
Preview the complete VM configuration, planned shell commands, and generated cloud-init YAML (redacted) without making any changes to the Proxmox cluster:
```bash
./pmx-wizard.sh \
    --vmid 107 \
    --vmname dryrun-test \
    --image-id debian-12-amd64 \
    --ram 2048 \
    --cpucores 2 \
    --network-type static \
    --ipv4-address 192.168.1.107 \
    --ipv4-gateway 192.168.1.1 \
    --ipv4-prefix 24 \
    --ssh-key-file ~/.ssh/id_rsa.pub \
    --dry-run
```

### Automated Scripting with JSON Output
Emit machine-readable JSON on stdout (with logs/errors routed to stderr), suitable for CI/CD pipelines and `jq` parsing:
```bash
# Provision targeting a specific node and cloud-init template, parsing JSON with jq
./pmx-wizard.sh \
    --node pve1 \
    --cloudinit-template makers-favourite \
    --vmid 108 \
    --vmname test-vm \
    --username sysadmin \
    --password-hash "$(mkpasswd -m sha-512 'SecretPassword')" \
    --json | jq .

# Validate offline and extract planned VMID and VM name
./pmx-wizard.sh \
    --node pve1 \
    --cloudinit-template makers-favourite \
    --vmid 108 \
    --vmname test-vm \
    --dry-run \
    --json | jq '{status, vmid: .config.vmid, name: .config.vmname}'

# Deploy and verify success status in a script
RESULT=$(./pmx-wizard.sh \
    --vmid 108 \
    --vmname api-worker \
    --image-id ubuntu-noble-amd64 \
    --ssh-key-file ~/.ssh/id_rsa.pub \
    --json)

STATUS=$(echo "$RESULT" | jq -r .status)
if [ "$STATUS" = "success" ]; then
    echo "VM created successfully: $(echo "$RESULT" | jq -r .vmid)"
else
    echo "Deployment failed: $(echo "$RESULT" | jq -r .error)"
    exit 1
fi
```

### Secure Credentials via Password File
Avoid exposing credentials in shell history, CI logs, or `/proc` process listings by reading passwords or pre-computed SHA-512 hashes from a secure file:
```bash
# 1. Create a secure password file (restricted permissions)
echo "SecretPassword" > /tmp/vm_secret.txt
chmod 600 /tmp/vm_secret.txt

# Or use a pre-computed SHA-512 ($6$) crypt hash
# mkpasswd -m sha-512 "SecretPassword" > /tmp/vm_secret.txt

# 2. Deploy VM referencing the file
./pmx-wizard.sh \
    --vmid 109 \
    --vmname secure-box \
    --image-id debian-12-amd64 \
    --username sysadmin \
    --password-file /tmp/vm_secret.txt \
    --ssh-key-file ~/.ssh/id_rsa.pub \
    --auto-start
```

### Native Cloud-Init Snippet Delivery (`--cicustom`)
Deploy cloud-init configurations natively using Proxmox storage snippets (`qm set --cicustom`), bypassing the requirement for local ISO creation tools (`cloud-localds`):
```bash
# Use default 'local' storage snippets
./pmx-wizard.sh \
    --vmid 110 \
    --vmname snippet-vm \
    --image-id ubuntu-noble-amd64 \
    --cicustom \
    --auto-start

# Or specify a custom storage pool that supports snippets (e.g. local-lvm, nfs-snippets)
./pmx-wizard.sh \
    --vmid 111 \
    --vmname snippet-custom \
    --image-id ubuntu-noble-amd64 \
    --cicustom local-lvm \
    --auto-start
```

### Safe VM Deletion
Cleanly stop and remove a VM along with associated cloud-init disks and snippets:
```bash
./pmx-wizard.sh --delete-only --vmid 100
```

---

## Argument Combinations

### Required for CLI Mode
Minimum required arguments:
```bash
--vmid <id> --vmname <name>
```

### IPv4 address Configuration
All IPv4 address arguments:
```bash
--network-type static \
--ipv4-address <ip> \
--ipv4-gateway <gateway> \
--ipv4-prefix <prefix> \
--ipv4-dns <dns>
```

Or use shorthand (sets network-type automatically):
```bash
--ipv4-address <ip> \
--ipv4-gateway <gateway> \
--ipv4-prefix <prefix> \
--ipv4-dns <dns>
```

### IPv6 Configuration
All IPv6 arguments:
```bash
--ipv6-address <address> \
--ipv6-gateway <gateway> \
--ipv6-prefix <prefix> \
--ipv6-dns "<dns1>,<dns2>"
```

### Network Template Configuration
Network template arguments (both required):
```bash
--network-template-type <simple|advanced> \
--network-template-name <template-name>
```

### Image Selection Methods
Choose one method:
```bash
# Method 1: Catalog ID (recommended)
--image-id ubuntu-noble-amd64

# Method 2: Direct URL
--cloudimage https://example.com/image.img

# Method 3: Template (can be overridden with --image-id)
--template <template-name>
```

### Template Loading
Load VM template and override specific values:
```bash
--template <name> \
--vmid <new-id> \
--vmname <new-name>
```

---

## Shell Completion

A bash completion script is provided in `pmx-wizard-completion.bash`.

### Sourcing in Current Shell
```bash
source ./pmx-wizard-completion.bash
```

### Installing System-Wide or User-Wide
To enable completion permanently for your shell session:

```bash
# Per-user:
mkdir -p ~/.local/share/bash-completion/completions
cp pmx-wizard-completion.bash ~/.local/share/bash-completion/completions/pmx-wizard.sh

# Or source in ~/.bashrc:
echo "source /path/to/pmx-wizard/pmx-wizard-completion.bash" >> ~/.bashrc
```

The completion script provides autocomplete for all flags, as well as dynamic completion for template names,
architecture values (`amd64`, `arm64`), network types (`dhcp`, `static`), and execution modes (`local`, `ssh`, `api`).

---

## Additional Flags

The following flags are also supported by `parse_arguments`:

### `--version`
**Description:** Print `pmx-wizard <version>` and exit. Combine with `--json` to emit `{"version":"<version>"}`.  
**Type:** Flag (no value)

### `--check-update`
**Description:** Check GitHub Releases (`PMXWIZ_UPDATE_REPO`, default `rdeangel/pmx-wizard`) for the latest release tag and notes, then exit. Combine with `--json` for structured output. Never runs automatically.  
**Type:** Flag (no value)

### `--pool <name>`
**Description:** Assign the created VM to a Proxmox resource pool.  
**Type:** String

### `--allow-ssh`
**Description:** Allow SSH-based operations where supported.  
**Type:** Flag (no value)

### `--cicustom-local-path <path>`
**Description:** Local filesystem path for Proxmox snippet storage when using `--cicustom`.  
**Type:** Path

### `--tui <backend>`, `--ui <backend>`
**Description:** Select the wizard UI backend (`--ui` is a pre-1.x alias for `--tui`).  
**Type:** String

### `--theme <dark|light>`
**Description:** Select the wizard color theme (`dark` or `light`).  
**Type:** Enum (`dark` | `light`)

---

## See Also


- [CLI mode](../FEATURES/cli.md) - When CLI mode triggers (this page is the catalog)
- [Quick Start](../SETUP/QUICK_START.md) - Quick start examples
- [Image Catalog Guide](../CONFIGURATION/IMAGE_CATALOG_GUIDE.md) - Complete guide to --image-id and available images
- [IP Override Guide](../reference/IP_OVERRIDE.md) - Advanced IP configuration options
- [Environment Variables](../CONFIGURATION/ENVIRONMENT_VARIABLES.md) - Environment configuration

