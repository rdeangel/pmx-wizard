# CLI mode

CLI mode is the non-interactive path of `pmx-wizard.sh`. It starts when any VM-config argument is passed (for example `--vmid`), or when you pass `--non-interactive` / `--batch`.

This page is a **pointer**. The single CLI catalog is [CLI arguments](../reference/CLI_ARGUMENTS.md). Do not copy that catalog here.

## Live IPv4 flags

Use `--ipv4-address`, `--ipv4-gateway`, `--ipv4-prefix`, `--ipv4-dns`.

Network templates use the pair `--network-template-type` + `--network-template-name`.

## Minimal example

```bash
./pmx-wizard.sh --vmid 100 --vmname myvm --ram 4096 --cpucores 2
```

Static IPv4:

```bash
./pmx-wizard.sh --vmid 101 --vmname db01 \
  --network-type static \
  --ipv4-address 192.168.1.100 \
  --ipv4-gateway 192.168.1.1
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
```

Dry-run preview (offline validation, outputs planned commands & redacted YAML):

```bash
./pmx-wizard.sh --vmid 100 --vmname myvm --dry-run
```

Structured JSON output (clean stdout, machine-parseable):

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

Native cloud-init snippets (no local ISO utilities needed):

```bash
./pmx-wizard.sh --vmid 100 --vmname myvm --cicustom
```

Password from file (safe credentials):

```bash
./pmx-wizard.sh --vmid 100 --vmname myvm --password-file /path/to/password.txt
```

Defaults (from `show_help` / `apply_defaults`): RAM 2048, cores 2, disk 20, storage `local-zfs`, username `user_name`, bridge `vmbr0`.

See also: [Wizard](wizard.md), [Batch](batch.md), [CONFIGURATION priority](../CONFIGURATION/CLI_PARAMETER_PRIORITY.md) (CLI then template then defaults).
