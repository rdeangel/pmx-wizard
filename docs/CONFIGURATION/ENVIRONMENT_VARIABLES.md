# Environment Variables Reference

Complete reference for all environment variables supported by PMX Wizard.

---

## 📋 Table of Contents

- [Proxmox Connection](#proxmox-connection)
- [Debug Configuration](#debug-configuration)
- [Path Configuration](#path-configuration)
- [Default Values](#default-values)
- [Usage Examples](#usage-examples)

---

## Proxmox Connection

How the CLI authenticates is [DEPLOYMENT](../DEPLOYMENT/REMOTE_EXECUTION.md): local `pvesh` first, then API token, then password. The variables below are inputs to that order; listing token before password here is not the runtime order.

### PROXMOX_HOST

**Description:** Proxmox server hostname or IP address

**Required:** Yes (for remote execution)

**Default:** `localhost`

**Example:**
```bash
export PROXMOX_HOST="192.168.1.10"
export PROXMOX_HOST="proxmox.example.com"
```

---

### PROXMOX_TOKEN_ID

**Description:** Proxmox API token ID

**Required:** Yes (for token authentication)

**Format:** `user@realm!token-name`

**Example:**
```bash
export PROXMOX_TOKEN_ID="root@pam!pmx-wizard"
export PROXMOX_TOKEN_ID="admin@pve!automation"
```

**See also:** [How this CLI reaches Proxmox](../DEPLOYMENT/REMOTE_EXECUTION.md)

---

### PROXMOX_TOKEN_SECRET

**Description:** Proxmox API token secret

**Required:** Yes (for token authentication)

**Format:** UUID string

**Example:**
```bash
export PROXMOX_TOKEN_SECRET="xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
```

**Security:** Keep this secret! Do not commit to version control.

---

### PROXMOX_USER

**Description:** Proxmox username (alternative to token)

**Required:** Yes (for password authentication)

**Format:** `user@realm`

**Example:**
```bash
export PROXMOX_USER="root@pam"
export PROXMOX_USER="admin@pve"
```

---

### PROXMOX_PASSWORD

**Description:** Proxmox password (alternative to token)

**Required:** Yes (for password authentication)

**Example:**
```bash
export PROXMOX_PASSWORD="your-password"
```

**Security:** Tokens are more secure than passwords for automation.

---

### PROXMOX_NODE

**Description:** Target Proxmox node name

**Required:** No (auto-detected)

**Example:**
```bash
export PROXMOX_NODE="pve1"
export PROXMOX_NODE="proxmox-node-01"
```

---

### PROXMOX_VERIFY_TLS

**Description:** Verify the TLS certificate of the Proxmox API

**Required:** No

**Values:** `true`, `1`, `yes`, or `on` (case-insensitive, surrounding spaces and CR stripped) verifies the certificate. Anything else skips verification (`curl -k`).

**Default:** `false` (a default Proxmox VE install uses a certificate signed by its own CA)

**Example:**
```bash
export PROXMOX_VERIFY_TLS=true
```

With `true`, `PROXMOX_HOST` must match a name or IP in the certificate, and the issuing CA must be in the system
trust store of the machine running the script. Otherwise the script reports `Cannot connect to Proxmox host`.

**Security:** Without verification, an attacker between you and the host can read the token or password.

---

## Debug Configuration

### DEBUG

**Description:** Enable console debug output

**Values:** `true` or `false`

**Default:** `false`

**Example:**
```bash
export DEBUG=true
./pmx-wizard.sh --vmid 100 --vmname test --ssh-key-file ~/.ssh/id_rsa.pub
```

**Output:** Debug messages to stderr

---

### DEBUG_FILE

**Description:** Enable file debug output

**Values:** `true` or `false`

**Default:** `false`

**Example:**
```bash
export DEBUG_FILE=true
./pmx-wizard.sh --vmid 100 --vmname test --ssh-key-file ~/.ssh/id_rsa.pub
```

**Output:** Debug messages to `./debug_logs/proxmox_wizard_debug_*.log`

---

### DEBUG_DIR / DEBUG_MAX_FILES

**Not env knobs.** File debug writes under `./debug_logs/` and keeps the last **10** files. Those values are hardcoded. Enable file debug with `./pmx-wizard.sh --debug-file` (or `--debug-all`), or export `DEBUG_FILE=true` in the **parent shell** before launching the script. A `.env`-only `DEBUG_FILE=true` is loaded too late for `DEBUG_FILE_ENABLED`.

---

## Path Configuration

`CONFIG_DIR` is hardcoded to `$HOME/.pmx-wizard`. The script also hardcodes `TEMPLATE_DIR`, `CLOUDINIT_TEMPLATE_DIR`, `NETWORK_TEMPLATE_DIR`, `IMAGE_TEMPLATE_DIR`, `IMAGE_CATALOG_FILE` (`…/image-templates/catalog.conf`), and `CUSTOM_IMAGES_FILE` (`…/image-templates/custom-images.conf`).

`export CONFIG_DIR=…` / `export IMAGE_CATALOG_FILE=…` **does not relocate** these paths. Layout details: [configuration files](CONFIGURATION_FILES.md) and the [CONFIGURATION hub](README.md).

---

## Default Values

Built-in defaults (after `apply_defaults()` fills empty VM fields): RAM **2048**, cores **2**, disk **20**, storage **local-zfs**, bridge **vmbr0**, arch **amd64**, username **`user_name`**.

`DEFAULT_RAM=2048` (and the other `DEFAULT_*` names) are assigned in the script **after** `.env` load, so exporting them has no effect. Override with CLI (`--ram`, `--cpucores`, `--disk-size`, `--storage`, `--bridge`, `--arch`, `--username`) or a template. See [CLI parameter priority](CLI_PARAMETER_PRIORITY.md).

---

## Usage Examples

### Example 1: Remote Execution with Token

```bash
# Set Proxmox connection
export PROXMOX_HOST="192.168.1.10"
export PROXMOX_TOKEN_ID="root@pam!pmx-wizard"
export PROXMOX_TOKEN_SECRET="xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"

# Create VM
./pmx-wizard.sh \
  --vmid 100 \
  --vmname web-server \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

---

### Example 2: Debug Mode

```bash
# Enable both console and file debug
export DEBUG=true
export DEBUG_FILE=true

# Create VM with debug output
./pmx-wizard.sh \
  --vmid 100 \
  --vmname test \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

---

### Example 3: Custom paths (not supported)

`CONFIG_DIR` and related path variables are hardcoded. Do not export them expecting a relocated tree. Config lives at `~/.pmx-wizard/` including `image-templates/catalog.conf`.

### Example 4: Custom VM defaults (use CLI or a template)

```bash
# Built-in default RAM is 2048. CLI wins over a template; env DEFAULT_RAM does not.
./pmx-wizard.sh \
  --vmid 100 \
  --vmname high-spec-vm \
  --ram 8192 \
  --cpucores 4 \
  --disk-size 100 \
  --storage local-zfs \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

---

### Example 5: .env File

**Create .env file:**
```bash
cat > .env << 'EOF'
# Proxmox Connection
PROXMOX_HOST=192.168.1.10
PROXMOX_TOKEN_ID=root@pam!pmx-wizard
PROXMOX_TOKEN_SECRET=xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx

# Optional (console debug after .env load)
DEBUG=true
VERBOSE=true
EOF
```

The script loads `.env` from its own directory. You do not need `source .env` first.

```bash
./pmx-wizard.sh \
  --vmid 100 \
  --vmname test \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

---

### Example 6: CI/CD Pipeline

**GitLab CI:**
```yaml
deploy_vm:
  script:
    - export PROXMOX_HOST="${PROXMOX_HOST}"
    - export PROXMOX_TOKEN_ID="${PROXMOX_TOKEN_ID}"
    - export PROXMOX_TOKEN_SECRET="${PROXMOX_TOKEN_SECRET}"
    - export DEBUG_FILE=true
    - ./pmx-wizard.sh --vmid 100 --vmname test --ssh-key-file ~/.ssh/id_rsa.pub --batch
  variables:
    PROXMOX_HOST: "${PROXMOX_HOST}"
    PROXMOX_TOKEN_ID: "${PROXMOX_TOKEN_ID}"
    PROXMOX_TOKEN_SECRET: "${PROXMOX_TOKEN_SECRET}"
```

---

## Precedence (VM settings)

**Highest to lowest:**

1. **CLI arguments** — `--ram 4096`, `--ipv4-address`, `--image-id`, …
2. **Template** — `~/.pmx-wizard/templates/<name>-template.conf` via `--template`
3. **Built-in defaults** — `apply_defaults()` for empty fields (RAM 2048, …)

`PROXMOX_*` env / `.env` configure **connection**, not VM RAM. `DEFAULT_RAM` in the environment is overwritten by the script. Wizard last-used state is `~/.pmx-wizard/vm-config.conf` (interactive), not a fourth CLI-mode layer.

```bash
./pmx-wizard.sh --vmid 100 --vmname test --ram 16384 --ssh-key-file ~/.ssh/id_rsa.pub
# Result: 16384 MB (CLI)
```

---

## Security Best Practices

### 1. Use .env Files

```bash
# Create .env file (not in version control)
cat > .env << 'EOF'
PROXMOX_HOST=192.168.1.10
PROXMOX_TOKEN_ID=root@pam!pmx-wizard
PROXMOX_TOKEN_SECRET=xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
EOF

# Add to .gitignore
echo ".env" >> .gitignore

# The script loads .env from the script directory; source is optional
./pmx-wizard.sh
```

### 2. Use Tokens Instead of Passwords

```bash
# Good - API token
export PROXMOX_TOKEN_ID="root@pam!pmx-wizard"
export PROXMOX_TOKEN_SECRET="xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"

# Avoid - password
export PROXMOX_USER="root@pam"
export PROXMOX_PASSWORD="password123"
```

### 3. Restrict File Permissions

```bash
# Protect .env file
chmod 600 .env

# Protect configuration directory
chmod 700 ~/.pmx-wizard
```

### 4. Use CI/CD Secrets

```bash
# Store in GitLab CI/CD variables (masked)
# Store in GitHub Actions secrets
# Store in Jenkins credentials
# Never commit secrets to version control
```

---

## Troubleshooting

### Issue: Environment variables not working

**Check:**
```bash
# Verify variable is set
echo $PROXMOX_HOST

# Check if exported
export | grep PROXMOX_HOST

# Re-export if needed
export PROXMOX_HOST="192.168.1.10"
```

### Issue: .env file not loading

Put `.env` in the **same directory as `pmx-wizard.sh`**. The script reads it via `load_env_file()`; `source .env` is not required. `sh .env` is still wrong (subshell, and `.env` is not a script).

### Issue: Variables not persisting

**Solution:**
```bash
# Add to shell profile for persistence
echo 'export PROXMOX_HOST="192.168.1.10"' >> ~/.bashrc
source ~/.bashrc

# Or keep PROXMOX_* in `.env` next to the script

```

---

## Related Documentation

- [How this CLI reaches Proxmox](../DEPLOYMENT/REMOTE_EXECUTION.md) - Proxmox connection
- [Debugging Guide](../advanced/DEBUGGING.md) - Debug configuration
- [CONFIGURATION hub](README.md) - Layout, catalog paths, CLI then template then defaults
- [Configuration Files Reference](CONFIGURATION_FILES.md) - File paths
- [Automation Guide](../advanced/AUTOMATION.md) - CI/CD usage

---

**Configure your environment!** ⚙️

