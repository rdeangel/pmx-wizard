<p align="center"><img src="docs/assets/logo.svg" width="360" alt="PMX Wizard"></p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-yellow.svg" alt="License: MIT"></a>
  <a href="https://github.com/rdeangel/pmx-wizard/releases/latest"><img src="https://img.shields.io/github/v/release/rdeangel/pmx-wizard" alt="Release"></a>
</p>

<p align="center"><img src="docs/assets/wizard-main-menu.png" width="600" alt="PMX Wizard main menu in a terminal, listing options to create, load, template, batch-deploy and manage VMs"></p>

**Create cloud-init VMs on Proxmox VE from a wizard or the CLI.**

Bash script with `lib/` modules (`pmx-wizard.sh`; standalone single-file build: `./build.sh`) that creates
and manages cloud-init VMs on Proxmox VE. Two UIs: an interactive wizard (`whiptail`, `dialog` or `gum`, with
plain-bash fallback), and a non-interactive CLI.

> **Disclaimer:** This is a third-party utility and is NOT affiliated with, endorsed by, or produced by Proxmox Server Solutions GmbH. It is an independent community tool that uses the Proxmox VE API.

## Install

Install the latest release to `~/.local/share/pmx-wizard` with a `pmx-wizard` shim on `~/.local/bin`:

```bash
curl -fsSL https://raw.githubusercontent.com/rdeangel/pmx-wizard/main/scripts/install.sh | bash
```

Prefer to inspect before running:

```bash
curl -fsSLO https://raw.githubusercontent.com/rdeangel/pmx-wizard/main/scripts/install.sh
less install.sh && bash install.sh
```

`install.sh doctor` checks host dependencies and Proxmox connectivity; `install.sh update` and
`install.sh uninstall` manage an existing install (re-running the one-liner also updates in place).

## From this checkout

```bash
chmod +x pmx-wizard.sh
./pmx-wizard.sh
```

Wizard mode is the default (no VM-config args). CLI mode starts when any VM-config argument is passed.

> Dependencies are listed in [docs/SETUP/](docs/SETUP/); when the script runs locally on a Proxmox VE node,
> `jq` must be installed on that node too (on-node API reads go through `pvesh` and are parsed with `jq`).

```bash
./pmx-wizard.sh --vmid 100 --vmname myvm --ram 4096 --cpucores 2
```

Static IPv4:

```bash
./pmx-wizard.sh --vmid 101 --vmname db01 \
  --network-type static \
  --ipv4-address 192.168.1.100 \
  --ipv4-gateway 192.168.1.1 \
  --ipv4-prefix 24
```

Production deployment from image catalog with SSH key & template:

```bash
./pmx-wizard.sh \
  --vmid 102 --vmname prod-api \
  --image-id ubuntu-noble-amd64 \
  --ram 4096 --cpucores 4 --disk-size 50 \
  --network-type static \
  --ipv4-address 192.168.1.50 --ipv4-gateway 192.168.1.1 --ipv4-prefix 24 \
  --ssh-key-file ~/.ssh/id_rsa.pub \
  --cloudinit-template makers-favourite \
  --auto-start
```

Secure password from file (keeps secrets out of process tables and history):

```bash
./pmx-wizard.sh --vmid 100 --vmname myvm --password-file /run/secrets/vm_password.txt
```

Dry-run preview (offline validation, outputs planned commands & redacted YAML):

```bash
./pmx-wizard.sh --vmid 100 --vmname myvm --dry-run
```

Structured JSON output (clean stdout, pipeable to jq):

```bash
./pmx-wizard.sh \
  --node pve1 \
  --cloudinit-template makers-favourite \
  --vmid 100 \
  --vmname test-vm \
  --username sysadmin \
  --password-hash "$(mkpasswd -m sha-512 'SecretPassword')" \
  --json | jq .
```

Snippet-based cloud-init (cicustom, no local ISO tools needed):

```bash
./pmx-wizard.sh --vmid 100 --vmname myvm --cicustom
# Or target a specific snippet storage pool:
./pmx-wizard.sh --vmid 100 --vmname myvm --cicustom local-lvm
```

Delete:

```bash
./pmx-wizard.sh --delete-only --vmid 100
```

VM status and IP addresses (read-only; guest IPs need the QEMU guest agent):

```bash
./pmx-wizard.sh --vm-info --vmid 100 --json | jq -r .ip

# What can I use? (node, storages, bridges, free VMIDs, images, templates)
./pmx-wizard.sh --discover --json

# Check GitHub for the latest release (opt-in, never runs automatically)
./pmx-wizard.sh --check-update
./pmx-wizard.sh --check-update --json
```

How the CLI reaches Proxmox (local pvesh / REST API, token ACL, port 8006): [DEPLOYMENT](docs/DEPLOYMENT/REMOTE_EXECUTION.md).

## Agent Skill

This repo includes an agent skill at [`skills/pmx-wizard/SKILL.md`](skills/pmx-wizard/SKILL.md) that teaches AI coding agents how to drive `pmx-wizard` safely via `--discover` → `--dry-run` → create → `--vm-info` without handling API tokens or SSHing to Proxmox.

- **Automatic install:** `scripts/install.sh` copies the skill into `~/.local/share/pmx-wizard/skills/pmx-wizard/` and symlinks it into any detected agent skills directory (`~/.claude/skills/`, `~/.gemini/skills/`, `~/.codex/skills/`, `~/.agents/skills/`). Pass `--no-skill` (or set `PMXWIZ_SKIP_SKILL=1`) to skip linking.
- **Manual install:** copy `skills/pmx-wizard/` into your agent's skills directory.
- **Release asset:** GitHub Releases attach `pmx-wizard-SKILL.md` alongside `pmx-wizard.sh` and `SHA256SUMS`.

## Shell Completion

Tab completion is available for Bash via `pmx-wizard-completion.bash`:

```bash
source pmx-wizard-completion.bash
```


## Documentation

- [SETUP](docs/SETUP/) — clone, dependencies, chmod, first run; [least-privilege token for LLM agents](docs/SETUP/LLM_ACCESS.md)
- [DEPLOYMENT](docs/DEPLOYMENT/) — how the CLI reaches Proxmox
- [CONFIGURATION](docs/CONFIGURATION/) — `PROXMOX_*` env, `~/.pmx-wizard/`, CLI then template then defaults
- [FEATURES](docs/FEATURES/) — wizard, CLI pointer, templates, networking, batch, lifecycle
- [TROUBLESHOOTING](docs/TROUBLESHOOTING/) — FAQ, common issues, logs
- [CLI arguments](docs/reference/CLI_ARGUMENTS.md) — single CLI catalog
- [Documentation index](docs/README.md)

## License

MIT. See [LICENSE](LICENSE).

This project is not affiliated with Proxmox Server Solutions GmbH. Proxmox® is a registered trademark of Proxmox Server Solutions GmbH.
