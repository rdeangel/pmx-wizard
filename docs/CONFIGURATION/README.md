# Configuration

This folder is **CONFIGURATION**: `PROXMOX_*` environment, the `~/.pmx-wizard/` layout, and CLI then template then defaults. It is not install ([SETUP](../SETUP/INSTALLATION.md)) and not how this CLI reaches Proxmox ([DEPLOYMENT](../DEPLOYMENT/REMOTE_EXECUTION.md)).

The product is a Bash Proxmox VE VM wizard (`pmx-wizard.sh` + `lib/`; standalone single-file build:
`./build.sh`). There is no product REST API and no Docker image. Do not look for a `docs/api/` tree. The single CLI
catalog is [CLI arguments](../reference/CLI_ARGUMENTS.md).

---

## Environment (`.env` next to the script)

`load_env_file()` reads `.env` from the **script directory** (same directory as `pmx-wizard.sh`). You do not need to `source .env` first. Copy `.env.example` to `.env` and fill in values.

Keys in `.env.example` (the live connection/debug set):

| Variable | Purpose |
|----------|---------|
| `PROXMOX_HOST` | Proxmox hostname or IP. Code default if unset: `localhost` |
| `PROXMOX_NODE` | Target node. Empty means auto-detect |
| `PROXMOX_TOKEN_ID` | API token id (`user@realm!token-name`) |
| `PROXMOX_TOKEN_SECRET` | API token secret |
| `PROXMOX_USER` | Username (`user@realm`) for password auth |
| `PROXMOX_PASSWORD` | Password for password auth |
| `DEBUG` | Optional. `true` enables console debug (`DEBUG_MODE` after `.env` load). CLI `--debug` / `--debug-all` also set this |
| `VERBOSE` | Optional. `true` enables verbose logs (`VERBOSE_MODE`) |
| `DEBUG_FILE` | Optional in the parent environment or via CLI `--debug-file`. The script reads `DEBUG_FILE` **before** loading `.env`, so a `.env`-only `DEBUG_FILE=true` does not turn on file debug |

Connection method order is **not** “token first”. `authenticate_proxmox()` tries local `pvesh`, then token, then password. Token ACL, port 8006, and `PROXMOX_VERIFY_TLS` live in [DEPLOYMENT](../DEPLOYMENT/REMOTE_EXECUTION.md).

### Capability / env table (code)

These names are **assigned in the script** after `.env` load. Exporting them does **not** relocate config or change VM defaults:

| Name | Live value | Env override? |
|------|------------|----------------|
| `CONFIG_DIR` | `$HOME/.pmx-wizard` | No (hardcoded) |
| `IMAGE_CATALOG_FILE` | `$CONFIG_DIR/image-templates/catalog.conf` | No |
| `CUSTOM_IMAGES_FILE` | `$CONFIG_DIR/image-templates/custom-images.conf` | No |
| `DEFAULT_RAM` | `2048` | No (hardcoded after `.env`) |
| `DEFAULT_CPUCORES` | `2` | No |
| `DEFAULT_DISK_SIZE` | `20` | No |
| `DEFAULT_STORAGE` | `local-zfs` | No |
| `DEFAULT_BRIDGE` | `vmbr0` | No |
| `DEFAULT_ARCH` | `amd64` | No |
| `DEFAULT_USERNAME` | `user_name` | No |
| `DEBUG_DIR` | `./debug_logs` | No |
| `DEBUG_MAX_FILES` | `10` | No |

Override VM sizing with **CLI flags** (`--ram`, `--cpucores`, `--disk-size`, `--storage`, …) or a saved template, not with `DEFAULT_*` environment variables.

---

## `~/.pmx-wizard/` layout

Created on first run (`mkdir -p` of these directories):

```
~/.pmx-wizard/
├── vm-config.conf                 # last-used VM configuration (`save_config`)
├── templates/                     # VM templates (`<name>.conf`)
├── cloud-init-templates/          # cloud-init YAML
├── network-templates/
│   ├── simple/
│   ├── advanced/
│   └── metadata/
├── image-templates/
│   ├── catalog.conf               # default OS image catalog (URLs, not images)
│   └── custom-images.conf         # user-added image rows
└── batch/
```

Catalog path is **`~/.pmx-wizard/image-templates/catalog.conf`**. Custom image rows belong in `custom-images.conf`, same pipe format as `catalog.conf`.

`save_config` writes `IPV4_ADDRESS` / `IPV4_PREFIX` / `IPV4_GATEWAY` / `IPV4_DNS1` / `IPV4_DNS2`. It does not write `STATIC_IP`.

---

## CLI then template then defaults

In `run_cli_mode()`:

1. Parse CLI (including `--ipv4-address`).
2. If `--template` is set, `source` `~/.pmx-wizard/templates/<name>.conf` (falls back to `<name>-template.conf`).
3. Restore any CLI values that were set (CLI wins).
4. `apply_defaults()` fills **empty** RAM, cores, storage, disk, bridge, arch, username, and cloud-image URL.

`--image-id` is applied after that restore and looks up `catalog.conf` (then `custom-images.conf`). Network templates use the live pair `--network-template-type` + `--network-template-name`. `--ipv4-address` fills `${IPV4_ADDRESS}` in advanced YAML.

---

## Pages in this folder

- [Environment variables](ENVIRONMENT_VARIABLES.md) — `PROXMOX_*`, debug, `.env`
- [Configuration files](CONFIGURATION_FILES.md) — layout and file formats
- [CLI parameter priority](CLI_PARAMETER_PRIORITY.md) — CLI > template > defaults
- [Image catalog](IMAGE_CATALOG_GUIDE.md) — `--image-id` and catalog **paths**
