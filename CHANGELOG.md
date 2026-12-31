# Changelog

All notable changes to PMX Wizard will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.1.1]

### 🐛 Fixed
- Guard `EXIT` trap in `scripts/install.sh` against unbound local `tmp` variable under `set -u`.

## [0.1.0]

### ✨ Added
- Interactive wizard for creating and managing cloud-init VMs on Proxmox VE with `gum`, `dialog`, `whiptail`, and plain-bash backends.
- Non-interactive CLI mode with `--dry-run` validation and preview, `--json` structured output, and `--check-update` GitHub release check.
- Read-only `--discover [--json]` (nodes, storages, bridges, SDN VNets, free VMIDs, image catalog, cloud-init templates) and `--vm-info --vmid <id> [--json]` commands.
- Curated catalog of 36 official cloud-init OS images (Ubuntu, Debian, Rocky, AlmaLinux, CentOS Stream, Fedora, openSUSE, Arch, Amazon Linux, Alpine) across AMD64 and ARM64.
- Built-in cloud-init templates, VM configuration templates, and batch VM deployment from templates or CSV.
- Secure Proxmox API authentication via API token or password (no secrets on process argv), TLS verification (`PROXMOX_VERIFY_TLS`), `--password-file`, and strict SHA-512 crypt hash and SSH public key validation.
- Snippet-based cloud-init (`--cicustom`) as well as ISO-based cloud-init delivery, with `ui_gauge` progress indicators across wizard steps.
- Standalone single-file bundle builder (`./build.sh` → `dist/pmx-wizard.sh`), installer (`scripts/install.sh`), Bash completion (`pmx-wizard-completion.bash`), and bundled `pmx-wizard` agent skill (`skills/pmx-wizard/SKILL.md`).
