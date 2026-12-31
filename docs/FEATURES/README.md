# FEATURES

Area pages for the Bash Proxmox VE VM wizard (`pmx-wizard.sh` + `lib/`; standalone single-file build:
`./build.sh`). Not a REST API. Not Docker. LXC is list/manage of existing containers only —
this product does not create LXC.

CLI catalog (single survivor): [CLI arguments](../reference/CLI_ARGUMENTS.md). `cli.md` is a pointer, not a second catalog.

- [Wizard](wizard.md) — dialog UI, 14-item main menu, create flow
- [CLI](cli.md) — when CLI mode triggers; pointer to the catalog
- [Templates](templates.md) — VM templates plus the 15 cloud-init YAML names
- [Networking](networking.md) — DHCP/static, network templates, subnet prefixes
- [Batch](batch.md) — multiple VMs from template/CSV/scripts
- [Lifecycle](lifecycle.md) — start/stop/delete VMs; list/manage existing LXC

Related:

- [How this CLI reaches Proxmox](../DEPLOYMENT/REMOTE_EXECUTION.md)
- [CONFIGURATION](../CONFIGURATION/)
- [Script section map](../ARCHITECTURE.md)
