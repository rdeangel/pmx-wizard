---
name: pmx-wizard
description: Use when asked to create, provision, start, inspect, find the IP of, or delete a cloud-init VM on Proxmox VE with pmx-wizard (Docker host, k3s node, runner, etc.), or when a pmx-wizard run fails with HTTP 401/403, "Permission check failed", "No usable storage with 'import' content", or a VMID conflict.
---

# Proxmox VMs with pmx-wizard

`pmx-wizard.sh` builds cloud-init VMs over the Proxmox API. Drive it in **CLI mode** with `--json` in four
calls: 1. `--discover` → 2. create with `--dry-run` → 3. create → 4. `--vm-info` (status, IP).
**Everything goes through the script.** Never SSH to the Proxmox host, never run `qm`/`pvesh`, never curl the
API with the token. The script authenticates for you.

## 1. Locate the tool

It loads `.env` from its own directory, so call it by path (you may be in another project):

```bash
PMX=$(dirname "$(readlink -f "${PMXWIZ_PATH:-$(command -v pmx-wizard || echo ./pmx-wizard.sh)}")")
test -x "$PMX/pmx-wizard.sh" || echo "not found: ask the user for the path or set PMXWIZ_PATH"
cd "$(mktemp -d)"   # writes user-data.yaml etc. to $PWD; keep them out of project repos
```

Below, `./pmx-wizard.sh` means `"$PMX/pmx-wizard.sh"`; pass absolute paths for key/password files. If it
reports `All authentication methods failed` or no `.env`, stop and ask the user. Do not invent credentials.

## 2. Discover

```bash
./pmx-wizard.sh --discover --json </dev/null > /tmp/pmx-discover.json; jq . /tmp/pmx-discover.json
```

Read the values from it; never guess them:

| Field | Use as |
|---|---|
| `node`, `arch` | `--node`; pick images with matching `arch` |
| `vnets[]` (`name`, `alias`, `zone`, `tag`), `bridges[]` + `bridge_details[]` (`vlan_aware`, `comment`) | `--bridge` (see Network selection) |
| `vmids.free[]` | `--vmid`: first entry, or the user's VMID if listed. Free **and** creatable by you |
| `existing_vms[]` | what you can see; never reuse or delete these unless told to |
| `images[].id` | `--image-id` (default `ubuntu-noble-amd64` if the user did not ask for an OS; needs a storage with `import` content, picked automatically) |
| `cloudinit_templates[]` | `--cloudinit-template <name>`; `needs_set` lists `--set PMX_X=value` you must supply (ask the user) |
| `can_read_guest_ips` | if `false`, `--vm-info` cannot return an IP: tell the user, or use a static IP |

Lists are **permission-filtered**: an empty list means "no access", not "none exist" — report it, don't guess.
All built-in templates install `qemu-guest-agent`, which `--vm-info` needs for IPs.

### Network selection

- Match the network the user names against `vnets[].name`, `vnets[].alias` and `bridges[]` (also
  `bridge_details[].comment`).
- **SDN VNet** (preferred when the VLAN exists as one) → `--bridge <vnet name>`, **no** `--vlan`: the VNet already
  carries its tag (`--vlan-mode host` on a VNet is refused).
- **Plain bridge + VLAN id**: `--vlan <id>` always needs `--vlan-mode` (the tool refuses one without the other):
  - `--vlan-mode host` → Proxmox tags `net0`. Only if that bridge's `vlan_aware` is `true`.
  - `--vlan-mode guest` → the VM gets a netplan `vlan<id>` sub-interface; the bridge port must be a trunk. Use only
    when the user says the VM should tag itself / sits on a trunk.
  - User gave a VLAN id but not the method, and no VNet matches → **ask** "Proxmox tags it (VLAN-aware bridge) or
    the VM tags it (trunk)?". If `vlan_aware` is `false` and the user wants host tagging, stop and tell them.
- **If in doubt, ask.** Several networks visible and the user named none, or the name matches more than one
  entry / matches none exactly → list the candidates (name, alias, zone/tag or vlan-aware) and **ask the user
  which network to attach**. Don't guess and don't silently default to `vmbr0`. Only one network visible and
  none requested → use it and say so.
- Requested network missing from `vnets[]`/`bridges[]` → it is an ACL gap (`SDN.Audit`/`SDN.Use` on
  `/sdn/zones/...`), not "doesn't exist": report it to the user instead of picking another network.

## 3. Create

```bash
# 1. Dry-run: no Proxmox access (does NOT check the VMID is free), validates args, renders cloud-init
./pmx-wizard.sh --vmid "$ID" --vmname web01 --node "$N" --storage "$S" --bridge "$B" \
    --image-id ubuntu-noble-amd64 --cloudinit-template docker-host --ram 4096 --cpucores 2 --disk-size 30 \
    --username sysadmin --ssh-key-file "$HOME/.ssh/id_ed25519.pub" --password-file "$PW" \
    --auto-start --dry-run --json

# 2. Same command without --dry-run. stdout = one JSON object, logs on stderr
... --auto-start --json </dev/null | jq .
```

- Success = exit 0 **and** `"status":"created"` in the JSON.
- `--username`: never `admin`, `root`, `docker` or other system names — they collide with image groups, the user
  is never created, and nobody can log in. The script rejects them.
- **Always pass both** an SSH key (`--ssh-key-file`) and a password (`--password-file`; the console fallback when
  SSH fails). Use the user's password file if given; else generate one outside any repo:
  `PW="$HOME/.pmx-wizard/vm-$ID.pw"; ( umask 077; openssl rand -base64 18 > "$PW" )`.
  Tell the user the username and password file path; print the password only if asked. Never put a plaintext
  password on the command line (`--password-hash` takes a `mkpasswd -m sha-512` hash).
- Static IP (only with an address the user gave you): `--network-type static --ipv4-address 10.0.0.50 --ipv4-prefix 24
  --ipv4-gateway 10.0.0.1 --ipv4-dns 1.1.1.1`. `--vlan <id>` only per Network selection. Full flag list: `--help`.

## 4. Status and IP

```bash
./pmx-wizard.sh --vm-info --vmid "$ID" --json </dev/null | jq '{status, ip, agent_error}'
```

First boot runs cloud-init and takes 1-3 minutes; until then `ip` is `null`. Poll in one **foreground** command
(don't background it or narrate each check — background jobs die when your turn ends):

```bash
for i in $(seq 18); do ip=$(./pmx-wizard.sh --vm-info --vmid "$ID" --json </dev/null 2>/dev/null | jq -r '.ip // empty'); [ -n "$ip" ] && break; sleep 10; done
echo "${ip:-no IP after 3 min, check .agent_error}"
```

`agent_error` HTTP 403 = missing `VM.GuestAgent.Audit` (ask an admin; polling won't fix it). HTTP 500 = agent not running yet (keep polling).

## 5. Delete (only when the user explicitly asks)

Confirm VMID **and** name with `--vm-info` first; never delete a VM you did not create unless told to.

```bash
echo CONFIRM | ./pmx-wizard.sh --delete-only --vmid "$ID"
```

## Common Mistakes

| Symptom | Cause / fix |
|---|---|
| Hangs at "VM ID Conflict Detected" | VMID exists; the CLI prompts on stdin. Take the VMID from `vmids.free`; never answer `1` (deletes the existing VM). |
| `user-data.yaml` etc. appear in the repo | Ran from the project directory. Delete them; run from `mktemp -d`. |
| `HTTP 401` / `All authentication methods failed` | Bad token ID (`user@realm!name`), secret, or expired token. |
| 403 right after a token was (re)created | Recreating a token **deletes its ACLs**; with privilege separation it has zero rights until an admin re-grants. |
| `HTTP 403: Permission check failed (<path>, <priv>)` | Missing ACL. Report path + privilege to the user; don't retry other values to work around it. |
| 403 `VM.Allocate` on a VMID you just deleted | Deleting a VM removes per-VMID ACLs; an admin must re-grant (or grant `VM.Allocate` on the pool). Use another VMID. |
| `No usable storage with 'import' content` | No storage with `import` content visible to the token (missing `Datastore.Audit`, or none configured). |
| `HTTP 403 ... (/sdn/zones/<zone>/<bridge>[/<tag>], SDN.Use)` | No `SDN.Use` on that network (or VLAN). Report it; an admin grants `PVESDNUser` on `/sdn/zones/...`. |
| `is an SDN VNet ... drop --vlan` | You passed `--vlan --vlan-mode host` with a VNet. Remove both. |
| `--vlan and --vlan-mode <host\|guest> must be given together` | Add the mode (see Network selection); ask the user if unsure. |
| `cannot check the architecture of node` | Missing `Sys.Audit` on `/nodes/<node>`. |

Permission setup for admins (roles, ACLs, privsep, token rotation): `$PMX/docs/SETUP/LLM_ACCESS.md`.
