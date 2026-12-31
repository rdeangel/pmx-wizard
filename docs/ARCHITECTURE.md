# Architecture

PMX Wizard is a thin Bash orchestrator (`pmx-wizard.sh`) that sources its code from `lib/` modules at startup.
Two UIs: `dialog` wizard (default) and CLI (any VM-config arg). It talks to Proxmox VE at
`https://$PROXMOX_HOST:8006/api2/json` (TLS verification off by default; `PROXMOX_VERIFY_TLS=true` turns it on)
or local `pvesh`. It does not ship a product HTTP API.

Auth order in `authenticate_proxmox()`: **local `pvesh` first** (when `IS_PROXMOX_NODE` and `HAS_PVE_COMMANDS`), then **API token**, then **password**.

`CONFIG_DIR` is `$HOME/.pmx-wizard`. Live image catalog is `image-templates/catalog.conf`.

Process dumps live in a nested gitignored tree (named only here; no dump paths).

## Module map

| Module | Content |
|---|---|
| `lib/logging.sh` | Pre-`.env` `DEBUG_*` globals, debug system, active logger set |
| `lib/utils.sh` | `OUTPUT_MODE`, UI helpers, password-hash utils, validators, dependency checks, tempfiles |
| `lib/config.sh` | `.env` loader, `parse_arguments`, `apply_defaults`, template persistence, image catalog loader |
| `lib/proxmox.sh` | Environment detection, API/SSH/local transport, auth, node discovery, storage, image download |
| `lib/network.sh` | Netmask/CIDR math, network template library + loaders, network-config generation |
| `lib/cloudinit.sh` | Cloud-init template library, user-data rendering, remote ISO creation, `--cicustom` snippets |
| `lib/vm.sh` | VM lifecycle: create/delete VM, conflict resolution, per-node `qm` ops, retry |
| `lib/wizard.sh` | All dialog screens: forms, templates, batch, VM management, image selection |
| `lib/cli.sh` | CLI dispatch: help, mode-flag validation, dry-run, JSON output, delete-only mode, param checks |
| `lib/constants.sh` | All post-`.env` top-level globals, in original order |

Sourcing order: `logging` → `utils` → `config` → `proxmox` → `network` → `cloudinit` → `vm` → `wizard` →
`cli`, then `init_debug_system` + the `.env` load (in the orchestrator), `lib/constants.sh`, `main()`, traps,
`main "$@"`.

Cloud-init YAML names live in `initialize_cloudinit_templates()`. Advanced network names (including `kubernetes-node`) live in `initialize_network_templates()` — networking, not cloud-init.

See also: [FEATURES](FEATURES/), [DEPLOYMENT](DEPLOYMENT/REMOTE_EXECUTION.md), [CONFIGURATION](CONFIGURATION/).
