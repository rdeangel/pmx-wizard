# Documentation index

Index for all pmx-wizard documentation. Product: Bash Proxmox VE VM wizard (`pmx-wizard.sh` + `lib/`;
standalone single-file build: `./build.sh`), dialog + CLI. Not a REST API. Not Docker.

`docs/SETUP/`, `docs/DEPLOYMENT/`, `docs/CONFIGURATION/`, `docs/FEATURES/`, and `docs/TROUBLESHOOTING/` are live. The live tree also includes `docs/advanced/` and `docs/reference/`. Do not create a `docs/api/` tree.

CLI catalog (single survivor): [CLI arguments](reference/CLI_ARGUMENTS.md).

Current overview: [docs/README.md](README.md).

## SETUP

Intended path: `docs/SETUP/` (clone, dependencies, chmod, first run). Not port 8006. Token ACL basics live in DEPLOYMENT; the one exception is the least-privilege identity guide `LLM_ACCESS.md`.

Live:

- [Installation](SETUP/INSTALLATION.md)
- [Quick start](SETUP/QUICK_START.md)
- [First VM](SETUP/FIRST_VM.md)
- [LLM / automation access](SETUP/LLM_ACCESS.md)

## DEPLOYMENT

Intended path: `docs/DEPLOYMENT/` (how this CLI reaches Proxmox: local / ssh / api, token ACL, port 8006). Not install.

Live:

- [How this CLI reaches Proxmox](DEPLOYMENT/REMOTE_EXECUTION.md)

## CONFIGURATION

Intended path: `docs/CONFIGURATION/` (`PROXMOX_*` env, `~/.pmx-wizard/` layout, CLI then template then defaults). Catalog file is `~/.pmx-wizard/image-templates/catalog.conf`. Never one page per flag or per Proxmox endpoint.

Live:

- [Hub](CONFIGURATION/README.md)
- [Environment variables](CONFIGURATION/ENVIRONMENT_VARIABLES.md)
- [Configuration files](CONFIGURATION/CONFIGURATION_FILES.md)
- [CLI parameter priority](CONFIGURATION/CLI_PARAMETER_PRIORITY.md)
- [Image catalog](CONFIGURATION/IMAGE_CATALOG_GUIDE.md)

## FEATURES

Live path: `docs/FEATURES/`. `cli.md` is a pointer to [CLI arguments](reference/CLI_ARGUMENTS.md). LXC is list/manage existing only; this product does not create LXC.

- [Hub](FEATURES/README.md)
- [Wizard](FEATURES/wizard.md)
- [CLI](FEATURES/cli.md)
- [Templates](FEATURES/templates.md) (VM templates + 15 cloud-init YAML names)
- [Networking](FEATURES/networking.md) (includes subnet prefixes; `kubernetes-node` is network)
- [Batch](FEATURES/batch.md)
- [Lifecycle](FEATURES/lifecycle.md)

Script map: [ARCHITECTURE.md](ARCHITECTURE.md).

## TROUBLESHOOTING

Live path: `docs/TROUBLESHOOTING/`.

- [FAQ](TROUBLESHOOTING/FAQ.md)
- [Common issues](TROUBLESHOOTING/COMMON_ISSUES.md)
- [Logs](TROUBLESHOOTING/LOGS.md)
- [Cloud-init ISO location](TROUBLESHOOTING/CLOUD_INIT_ISO_LOCATION.md)

## Other surviving public pages (remap later)

- [Architecture support](reference/ARCHITECTURE_SUPPORT.md)
- [Script section map](ARCHITECTURE.md)
- [Templates: what is available (all layers)](reference/TEMPLATES.md)
- [Cloud-init templates](reference/CLOUD_INIT_TEMPLATES.md)
- [Custom images](advanced/CUSTOM_IMAGES.md)
- [Debugging](advanced/DEBUGGING.md)
- [Automation](advanced/AUTOMATION.md)
- [Advanced network templates](advanced/NETWORK_TEMPLATES.md)
- [Subnet prefix quick reference](SUBNET_PREFIX_QUICK_REFERENCE.md)
- [Examples](examples/README.md)
