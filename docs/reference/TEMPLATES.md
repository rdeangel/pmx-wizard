# Templates: What Is Available

One page listing every template kind PMX Wizard uses to build a VM, what ships by default, and how to select it.
Detail pages: [cloud-init templates](CLOUD_INIT_TEMPLATES.md), [VM templates](../FEATURES/templates.md),
[network templates](../advanced/NETWORK_TEMPLATES.md), [image catalog](../CONFIGURATION/IMAGE_CATALOG_GUIDE.md).

A VM is assembled from four independent layers. Each one has its own directory under `~/.pmx-wizard/`. The
defaults are written on first run, and only when the file is missing.

| Layer | Directory | Format | Seeded by | Selected with |
|---|---|---|---|---|
| OS image | `image-templates/catalog.conf`, `custom-images.conf` | `ID\|NAME\|OS\|VER\|ARCH\|URL\|CHECKSUM\|DESC` | `init_image_catalog()` (`lib/config.sh`) | `--image-id <id>` or `--cloud-image <url>` |
| Cloud-init (software/config) | `cloud-init-templates/*.yaml` | `#cloud-config` YAML | `initialize_cloudinit_templates()` (`lib/cloudinit.sh`) | `--cloudinit-template <name>` |
| Network | `network-templates/{simple,advanced}/` | simple `.conf` (bash vars) / advanced `.yaml` (netplan v2) | `initialize_network_templates()` (`lib/network.sh`) | `--network-template-type <t> --network-template-name <n>` |
| VM profile | `templates/*.conf` | sourced bash vars | user-created only (no defaults) | `--template <name>`, wizard *Template Management* |

The VM profile is the bundle. It stores hardware, user, and network settings, plus pointers to a cloud-init template
and a network template.

---

## 1. OS images (`catalog.conf`): 18 entries

| ID | OS | Notes |
|---|---|---|
| `ubuntu-noble-amd64` / `-arm64` | Ubuntu 24.04 LTS | default family, best template coverage |
| `ubuntu-jammy-amd64` / `-arm64` | Ubuntu 22.04 LTS | |
| `ubuntu-focal-amd64` | Ubuntu 20.04 LTS | standard support ended in 2025 |
| `debian-12-amd64` / `-arm64` | Debian 12 | |
| `debian-11-amd64` | Debian 11 | LTS only |
| `rocky-9-amd64` / `-arm64`, `rocky-10-amd64` / `-arm64` | Rocky 9 / 10 | `rocky-10-arm64` description wrongly says "Rocky Linux 9" |
| `alma-9-amd64` / `-arm64` | AlmaLinux 9 | |
| `fedora-40-amd64` / `-arm64` | Fedora 40 | EOL. Pinned to a third-party mirror (`mirror.maeen.sa`) |
| `alpine-3.22-amd64` / `-arm64` | Alpine 3.22 | `uefi-tiny` image. None of the cloud-init templates work on it (apk, no apt) |

Missing and worth adding: Debian 13 (trixie), Ubuntu 26.04 LTS, AlmaLinux/Rocky 10 parity, a current Fedora release.

## 2. Cloud-init templates: 32 built-in

All 32 are **apt/Ubuntu-oriented** (Ubuntu 24.04 / Debian 12). All of them pass `cloud-init schema`.
cloud-init installs `packages:` in **one** `apt-get install` call, so a single unknown package makes the whole list
fail. Packages that are not in the distro repos are therefore installed from vendor repos in `runcmd` instead.

| Template | Purpose | Status | Notes |
|---|---|---|---|
| `makers-favourite` | General shell box, nvim + fzf prompt, net tools | ✅ | |
| `web-server` | nginx + certbot + ufw | ✅ | |
| `database-server` | MySQL (Ubuntu) / MariaDB (Debian) | ✅ | `default-mysql-server`. Root uses unix_socket auth. Opens 3306 to all |
| `development` | Node/Python/Docker | ✅ | Python libs come from apt (PEP 668). No code-server |
| `container-host` | Docker + k3s | ✅ | kubectl comes with k3s |
| `monitoring-server` | Prometheus + Grafana | ✅ | Grafana from apt.grafana.com |
| `cicd-server` | Jenkins + GitLab Runner | ✅ | Java 17. Jenkins and the runner come from vendor repos |
| `backup-server` | restic/borg/rclone | ✅ | Duplicati dropped (not in repos) |
| `network-utilities` | Diagnostics toolbox | ✅ | |
| `security-hardened` | fail2ban, auditd, aide, ufw | ✅ | `aideinit` takes several minutes on first boot |
| `media-server` | Plex | ✅ | repo.plex.tv with a signed-by keyring |
| `vpn-server` | WireGuard + OpenVPN | ⚠️ skeleton | Packages and forwarding only. Write `wg0.conf`, then `systemctl enable --now wg-quick@wg0` |
| `reverse-proxy` | nginx + certbot | ⚠️ inert | Site written to `sites-available` only. `proxy_pass http://backend` has no upstream |
| `file-server` | Samba + NFS | ⚠️ skeleton | No share defined. `/srv/shares/public` set to `chmod 777` |
| `mail-server` | Postfix + Dovecot | ⚠️ skeleton | No domain, TLS, or DKIM configuration |
| `base` | Guest agent, auto security updates, chrony, fail2ban | ✅ | Key-only SSH is applied only if an SSH key was given |
| `docker-host` | Docker CE + compose plugin (download.docker.com) | ✅ | Log rotation in `daemon.json`. `$USERNAME` in the `docker` group |
| `apt-cacher-ng` | Package cache on :3142 for your other VMs | ✅ | Use from other VMs with `--packages-url http://<cache>:3142/archive.ubuntu.com/ubuntu` |
| `caddy-proxy` | Reverse proxy with automatic HTTPS | ✅ | Edit `/etc/caddy/Caddyfile`. Replaces the inert `reverse-proxy` |
| `postgres` | PostgreSQL 16/15, reachable from private ranges | ✅ | Superuser role `$USERNAME`. Password in `~/postgres-password` |
| `monitoring-agent` | Node exporter on :9100 | ✅ | Scrape it from `monitoring-server` |
| `adguard-dns` | AdGuard Home DNS + ad blocking | ✅ | Finish setup at `http://<ip>:3000`. Frees port 53 from systemd-resolved. Use a static IP |
| `bastion` | SSH jump host | ✅ | Only SSH open. Key-only when a key was given |
| `redis` | Redis with a password, on all interfaces | ✅ | Password in `/root/redis-password` |
| `k3s-server` | k3s control plane | ✅ | `--set PMX_K3S_TOKEN=…` |
| `k3s-agent` | k3s agent | ✅ | `--set PMX_K3S_URL=https://<server>:6443 PMX_K3S_TOKEN=…` |
| `kubeadm-node` | containerd + kubeadm/kubelet/kubectl | ✅ | `--set PMX_K8S_VERSION=v1.34`. You run `kubeadm init/join` |
| `tailscale-node` | Joins a tailnet | ✅ | `--set PMX_TS_AUTHKEY=…` |
| `wireguard-peer` | wg0 tunnel to one peer | ✅ | 5 `PMX_WG_*` variables |
| `ansible-pull` | Pull-mode config management | ✅ | `PMX_ANSIBLE_REPO`, `PMX_ANSIBLE_PLAYBOOK`. Public repo only |
| `gitlab-runner` | GitLab runner, docker executor | ✅ | `PMX_RUNNER_URL`, `PMX_RUNNER_TOKEN` |
| `forgejo-runner` | Forgejo Actions runner | ✅ | `PMX_RUNNER_URL`, `PMX_RUNNER_TOKEN` |

**Existing installs keep their old YAML.** Templates are written only when the file is missing. To get the fixed
versions, delete the old file and run the tool once:
`rm ~/.pmx-wizard/cloud-init-templates/<name>.yaml`.

`$VMNAME`/`${VMNAME}` and `$USERNAME`/`${USERNAME}` are substituted, plus any `${PMX_NAME}` given with
`--set PMX_NAME=value` (or exported). A template that references an unset `${PMX_*}` stops the CLI before it touches
Proxmox, including in `--dry-run`. The wizard then **appends** `hostname`,
`fqdn`, `users:`, and `ssh_pwauth` to the template. A custom template that defines any of those keys itself is
silently overridden, because YAML keeps the last duplicate key.

With no `--cloudinit-template`, `create_standard_cloud_init()` builds user-data that matches `makers-favourite`. Both paths
add the `--packages-url` mirror (`apt:` / `yum_repos:`) when the image OS is known (from `--image-id`).

## 3. Network templates: 2 simple, 6 advanced

| Name | Type | Purpose |
|---|---|---|
| `dhcp-default` | simple | DHCP on `vmbr0` |
| `datacenter-static` | simple | Static IPv4 skeleton |
| `bonded-lacp` | advanced | 802.3ad bond |
| `bridge-vlans` | advanced | Bridge with VLAN sub-interfaces |
| `multi-interface` | advanced | Separate mgmt/data NICs |
| `kubernetes-node` | advanced | Static IPv4 with substitution, for k8s nodes |
| `ipv6-dualstack` | advanced | IPv4 + IPv6 static with substitution |
| `jumbo-frames` | advanced | MTU 9000 static |

## 4. VM profile templates (`templates/*.conf`)

None ship by default. You create them by saving from the wizard (*Template Management → Save*) or with
`--save-template <name>`. Each one stores RAM, cores, disk, storage, bridge, the IPv4/IPv6 fields, username, password
hash, SSH key, the cloud-init template **absolute path**, network-template pointers, node, and execution mode. It does
**not** store an image ID, CPU type, BIOS, tags, or `onboot`. The CPU is hard-coded to `--cpu host` with OVMF.

The wizard can save, load, view, rename, delete, and batch-create from a profile. The CLI can save and load only;
there is no `--list-templates`.

## Known issues (found in this review)

1. ~~**`--template <name>` cannot load saved profiles.**~~ Fixed: the CLI now reads `templates/<name>.conf` and falls
   back to `<name>-template.conf`.
2. ~~**`--vlan` is ignored.**~~ Fixed: `--vlan` now sets `VLAN_TAG` (validated 1–4094), the same as the wizard. It needs
   `--vlan-mode host` (`tag=<id>` on `net0`, VLAN-aware bridge) or `guest` (netplan `vlan<id>` in the VM, trunk).
   Profiles saved without `VLAN_MODE` keep the old guest behaviour.
3. Profiles are `source`d as shell, and most values are written as `KEY="$VAL"`. A `"`, `` ` `` or `$(` in any field
   (an SSH key comment, for example) breaks the file or runs as code. Only `PASSWORD_HASH` is escaped. Treat
   shared profile files as executable code.
4. There are two diverging writers: `save_as_template()` (CLI) and `save_vm_template_to_file()` (wizard). The wizard
   writer omits `VMCLOUDINITURL`.
5. Seeded files are never updated. Fixes to built-in templates do not reach existing `~/.pmx-wizard/`
   installs.
6. ~~Every VM got the same `instance-id: iid-local01`.~~ Fixed: the ISO now carries a `meta-data.yaml` with
   `instance-id: pmx-<vmid>-<epoch>`, so a cloned disk re-runs its per-instance setup. (`--cicustom` was unaffected:
   Proxmox generates its own meta-data.)
