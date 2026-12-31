# Running pmx-wizard under an LLM agent or automation identity

How to give an LLM agent (or any unattended automation) a Proxmox VE identity that can run pmx-wizard and
little else. Everything below is derived from the API calls the tool actually makes (`lib/*.sh`) and from the
permission checks in Proxmox VE **9.1.2** (pve-manager 9.1.2, qemu-server 9.1.3, libpve-access-control 9.0.5,
libpve-storage-perl 9.1.0). Other PVE versions are **UNVERIFIED**: re-check with `pveum user token permissions`
(section 2) after an upgrade.

Related: [How this CLI reaches Proxmox](../DEPLOYMENT/REMOTE_EXECUTION.md) ·
[CLI arguments](../reference/CLI_ARGUMENTS.md) · [Installation](INSTALLATION.md)

## 0. Ground rules

- **Run the agent off the PVE nodes.** On a node that has `pvesh`/`qm`, `authenticate_proxmox` tries local
  `pvesh` first. That runs as the real `root@pam`: the token is ignored and no RBAC applies.
- **Token only.** The agent's environment holds `PROXMOX_HOST`, `PROXMOX_TOKEN_ID`, `PROXMOX_TOKEN_SECRET` and
  nothing else: no `PROXMOX_USER`/`PROXMOX_PASSWORD`, no SSH keys, `ALLOW_SSH` unset (section 7).
- **A token is never root.** Root-only VM options (`args`, real `serial`/`usb`/`hostpci` devices, absolute
  `import-from` paths) are refused even for a `root@pam!…` token. pmx-wizard sends none of them.
- **Least privilege means a custom role.** `PVEVMAdmin`, `PVEAdmin` and `Administrator` grant far more than the
  tool uses. For example, a `root@pam` token with `Administrator` on `/` runs every flow, but it can also
  change any VM, storage, user or node in the cluster. That is an example of what works, not a recommendation.

## 1. Create the identity

Run once as an administrator, on any node:

```bash
pveum pool add llm-pool --comment "VMs managed by pmx-wizard"
pveum user add llm-agent@pve --comment "pmx-wizard automation"
pveum user token add llm-agent@pve wizard --privsep 1 --comment "pmx-wizard"
```

The last command prints the token secret once. The token ID is `llm-agent@pve!wizard` (token IDs need at least
two characters). Put it in the agent's `.env`. The loader reads values literally, so `!` needs no escaping:

```bash
PROXMOX_HOST=pve1.example.lan
PROXMOX_TOKEN_ID=llm-agent@pve!wizard
PROXMOX_TOKEN_SECRET=<secret>
PROXMOX_POOL=llm-pool
```

`PROXMOX_POOL` (or `--pool`) is required with this setup: `VM.Allocate` is granted on the pool, and PVE
accepts it for a new VM only when the create request names that pool. No `Pool.Allocate` is needed.

## 2. Privilege separation (`privsep`)

`privsep=1` is the default for new tokens. A privilege-separated token's effective privileges on each path are
the **intersection** of the token's own ACLs and its user's ACLs:

- ACLs granted only to the **user**: the user has the privileges, but the token sees empty VM and storage
  lists and gets HTTP 403 on writes.
- ACLs granted only to the **token**: also empty, because the user contributes nothing. The one exception is
  a token owned by `root@pam`, which is exempt from the intersection.
- So grant every ACL in section 4 to **both** `--users llm-agent@pve` and `--tokens 'llm-agent@pve!wizard'`.

With `privsep=0` the token simply gets the user's privileges. That also works with a dedicated user, but
`privsep=1` lets you revoke or rescope the token without touching the user.

Check what the token really has:

```bash
pvesh get /access/users/llm-agent@pve/token/wizard            # privsep, expire
pveum user token permissions llm-agent@pve wizard              # effective privileges, every path
pveum user token permissions llm-agent@pve wizard --path /pool/llm-pool
pvesh get /access/acl --output-format json-pretty              # raw ACL entries (users and tokens)
```

Single-quote token IDs on a shell command line (`'llm-agent@pve!wizard'`): unquoted `!` is history
expansion in interactive bash.

## 3. What the tool calls, and what each call needs

Every endpoint pmx-wizard can call. "any" means any authenticated identity; list endpoints marked
"filtered" return only the objects you may see instead of failing.

| Endpoint | Used for | Privilege (path) |
|---|---|---|
| `GET /version` | auth check, version check | any |
| `GET /nodes` | node discovery and selection | any (status is shown without `Sys.Audit`) |
| `GET /nodes/{node}/status` | architecture detection, host-to-node match, wizard system info | `Sys.Audit` (`/nodes/{node}`) |
| `GET /nodes/{node}/network` | wizard system info | any; bridges filtered by `SDN.Audit` or `SDN.Use` |
| `GET /cluster/nextid` | VMID free check | any |
| `GET /cluster/resources` | VM lists | any; VMs filtered by `VM.Audit` |
| `GET /nodes/{node}/qemu`, `GET /nodes/{node}/lxc` | VM/CT lists | any; filtered by `VM.Audit` |
| `GET /nodes/{node}/{qemu,lxc}/{vmid}/status/current` | VM status | `VM.Audit` (`/vms/{vmid}`) |
| `GET /nodes/{node}/{qemu,lxc}/{vmid}/config` | VM existence, config, delete cleanup | `VM.Audit` (`/vms/{vmid}`) |
| `GET /storage` | wizard system info | any; filtered by `Datastore.Audit` or `Datastore.AllocateSpace` |
| `GET /nodes/{node}/storage` | storage checks, import-storage auto-pick | any; same filter |
| `GET /nodes/{node}/storage/{storage}/status` | VM storage check | `Datastore.Audit` or `Datastore.AllocateSpace` |
| `GET /nodes/{node}/storage/{storage}/content` | image cache, snippet verification | `Datastore.Audit` or `Datastore.AllocateSpace` |
| `GET /nodes/{node}/tasks/{upid}/status` | waiting for tasks | none for the token's own tasks |
| `POST /nodes/{node}/storage/{storage}/download-url` | cloud image into the import storage | `Datastore.AllocateTemplate` (storage) **and** `Sys.AccessNetwork` (`/nodes/{node}`) |
| `POST /nodes/{node}/storage/{storage}/upload` | cloud-init ISO into `local` | `Datastore.AllocateTemplate` (`/storage/local`) |
| `POST /nodes/{node}/qemu` | VM create | see below |
| `PUT /nodes/{node}/qemu/{vmid}/resize` | grow the imported disk | `VM.Config.Disk` |
| `POST /nodes/{node}/{qemu,lxc}/{vmid}/status/{start,stop,shutdown,reboot}` | start, delete, power actions | `VM.PowerMgmt` |
| `GET /nodes/{node}/qemu/{vmid}/agent/network-get-interfaces` | `--vm-info` guest IPs (optional; the rest of `--vm-info` works without it) | `VM.GuestAgent.Audit` (`/vms/{vmid}`); PVE 8: `VM.Monitor` |
| `DELETE /nodes/{node}/qemu/{vmid}` | `--delete-only`, rollback | `VM.Allocate` |
| `DELETE /nodes/{node}/storage/{storage}/content/{volume}` | ISO/snippet cleanup, `--force-download` | `Datastore.Allocate` (storage) |
| `POST /access/ticket` | password login (not used with a token) | valid credentials |

`POST /nodes/{node}/qemu` checks, for the options the tool sends:

| Option(s) | Privilege |
|---|---|
| create itself (`pool=llm-pool`) | `VM.Allocate` on `/pool/llm-pool` (or `/vms/{vmid}`) |
| `name`, `agent`, `bios` | `VM.Config.Options` |
| `cores`, `cpu` (`host` is not a custom model) | `VM.Config.CPU` |
| `memory` | `VM.Config.Memory` |
| `scsihw`, `vga`, `serial0=socket` | `VM.Config.HWType` |
| `boot` | `VM.Config.Disk` |
| `net0` | `VM.Config.Network`, plus `SDN.Use` on the bridge (section 6) |
| `cicustom` | `VM.Config.Cloudinit` (or `VM.Config.Network`) |
| `efidisk0`, `scsi0` (new disks on `--storage`) | `Datastore.AllocateSpace` on `/storage/<vm-storage>` |
| `scsi0` `import-from=<import-storage>:import/…` | `Datastore.Audit` or `Datastore.AllocateSpace` on the import storage |
| `scsi2=local:iso/cloud-init-<vmid>.iso` (ISO mode) | `Datastore.Audit` or `Datastore.AllocateSpace` on `/storage/local` |
| `scsi2=<storage>:cloudinit` (`--cicustom`) | nothing extra |

The tool never calls `PUT /storage/{storage}` (it needs `Datastore.Allocate` on `/storage`). When a snippets
storage lacks `snippets` content, the tool only **prints** that call as advice for an administrator.

## 4. Minimal roles and ACLs

Substitute your names: node `pve1`, VM storage `local-zfs`, import storage `nfs-images` (needs `import`
content), snippets storage `nfs-images` (needs `snippets` content, only for `--cicustom`), bridge `vmbr0`.

```bash
pveum role add PmxWizVM --privs "VM.Allocate,VM.Audit,VM.Config.CPU,VM.Config.Cloudinit,VM.Config.Disk,\
VM.Config.HWType,VM.Config.Memory,VM.Config.Network,VM.Config.Options,VM.PowerMgmt,VM.GuestAgent.Audit"
pveum role add PmxWizImage --privs "Datastore.Audit,Datastore.AllocateTemplate"
pveum role add PmxWizSnippets --privs "Datastore.Audit"
pveum role add PmxWizNode --privs "Sys.Audit,Sys.AccessNetwork"

grant() { pveum acl modify "$1" --roles "$2" --users llm-agent@pve --tokens 'llm-agent@pve!wizard'; }
grant /pool/llm-pool                   PmxWizVM          # create/delete/power only inside the pool
grant /storage/local-zfs               PVEDatastoreUser  # Datastore.AllocateSpace + Datastore.Audit
grant /storage/nfs-images              PmxWizImage       # download-url + import-from read
grant /storage/local                   PmxWizImage       # cloud-init ISO upload + attach (ISO mode)
grant /nodes/pve1                      PmxWizNode        # node status + download-url network access
grant /sdn/zones/localnetwork/vmbr0    PVESDNUser        # SDN.Use (+ SDN.Audit) on the bridge
# --cicustom only, if the snippets storage is not already covered above:
# grant /storage/<snippets-storage>    PmxWizSnippets
```

`PVEDatastoreUser` is `Datastore.AllocateSpace` + `Datastore.Audit`; `PVESDNUser` is `SDN.Audit` + `SDN.Use`.
Repeat the node, storage and bridge lines for every node, storage and bridge the agent may use.

The role is **not** free of `Sys.*` privileges, and cannot be: `download-url` requires `Sys.AccessNetwork` on
the node (or `Sys.Audit` + `Sys.Modify` on `/`; do not grant that). What it avoids is every node-mutation
privilege: no `Sys.Modify`, `Sys.PowerMgmt`, `Sys.Console` or `Sys.Incoming`. `Sys.Audit` on the node is
read-only, and without it the create flow cannot read the node's CPU: with `--image-id` (an `amd64` catalog
image) the create aborts with `cannot check the architecture of node <node>` and the HTTP 403 reason.

**Optional cleanup privilege.** `Datastore.Allocate` on `/storage/local` (and on the snippets storage) lets the
tool delete the per-VM cloud-init ISO/snippets after `--delete-only` and after a failed create, and enables
`--force-download`. Without it: `--delete-only` deletes the VM, then warns that the ISO/snippet files could not
be removed; a failed create leaves them silently; `--force-download` fails. The trade-off: `Datastore.Allocate`
on a storage allows deleting **any** volume on it, so grant it only on storage the agent owns.

`VM.Config.CDROM` is not needed: the create path does not check it.

`VM.GuestAgent.Audit` is read-only and only used by `--vm-info` to read the guest's IP addresses. Existing
role: `pveum role modify PmxWizVM --append 1 --privs VM.GuestAgent.Audit` (PVE 8 has no such privilege; use
`VM.Monitor`).

## 5. Worked examples

| Flow | Command | Privileges exercised |
|---|---|---|
| Dry-run | `./pmx-wizard.sh --vmid 950 --vmname llm-test --dry-run` | **none**: no authentication, no API call; it only prints the calls a real run would make |
| Create (ISO mode) | `./pmx-wizard.sh --node pve1 --vmid 950 --vmname llm-test --image-id ubuntu-noble-amd64 --storage local-zfs --bridge vmbr0` | `PmxWizVM` on the pool, `PVEDatastoreUser` on `local-zfs`, `PmxWizImage` on the import storage and on `local`, `PmxWizNode` on the node, `PVESDNUser` on the bridge |
| Create (`--cicustom`) | same, plus `--cicustom nfs-images --cicustom-local-path /mnt/nfs-images` | as above, minus `local`; plus `Datastore.Audit` on the snippets storage. Snippet **placement** is outside RBAC (section 7) |
| Delete | `./pmx-wizard.sh --delete-only --vmid 950` | `VM.Audit` (find it), `VM.PowerMgmt` (stop if running), `VM.Allocate` (delete with `purge=1`); `Datastore.Allocate` only for ISO/snippet cleanup |
| VM info | `./pmx-wizard.sh --vm-info --vmid 950 --json` | `VM.Audit` (find it, config, status); `VM.GuestAgent.Audit` for guest IPs (optional) |
| Wizard lists, power actions | `./pmx-wizard.sh` | `VM.Audit`, `VM.PowerMgmt`; system info also reads node status (`Sys.Audit`) and storage lists |

Every create and dry-run command in this guide also needs a guest credential (`--password-hash`,
`--password-file` or `--ssh-key-file`); without one the tool stops with
"At least one authentication method (password or SSH key) is required". This is the VM's
cloud-init login, not the API token in section 0.

`purge=1` on delete needs nothing beyond `VM.Allocate`; it removes the VM from backup/replication/HA
configuration, which a pool-scoped agent's VMs normally do not have.

## 6. Bridges and SDN (`SDN.Use`)

PVE checks `SDN.Use` for **every** bridge in a `netX` option, not only SDN VNets:

- A plain Linux bridge such as `vmbr0` sits in the implicit zone `localnetwork`: grant on
  `/sdn/zones/localnetwork/vmbr0`.
- An SDN VNet sits in its zone: grant on `/sdn/zones/<zone>/<vnet>`.
- `--vlan <id> --vlan-mode host` sets `tag=<id>` on `net0` (a VLAN-aware bridge does the tagging), which moves the
  check to `/sdn/zones/localnetwork/<bridge>/<id>`. A propagating grant on the bridge path covers every tag.
  pmx-wizard refuses host mode with an SDN VNet: the VNet carries its own tag.
- `--vlan <id> --vlan-mode guest` leaves `net0` untagged (the VM tags in netplan), so only the bridge path is checked.

`--discover` lists SDN VNets from `GET /cluster/sdn/vnets`, which needs `SDN.Audit`. Grant `PVESDNUser`
(`SDN.Audit` + `SDN.Use`) on `/sdn/zones` to the user **and** the token (privsep) so the agent can both see and
attach every VNet and bridge:

```bash
pveum acl modify /sdn/zones --roles PVESDNUser --users llm-agent@pve --tokens 'llm-agent@pve!wizard'
```

Narrow it to `/sdn/zones/<zone>` or `/sdn/zones/<zone>/<vnet>` to expose only some networks. Anything not
granted is simply missing from `vnets[]` / `bridges[]`.

Without it the create fails with `HTTP 403: Permission check failed (/sdn/zones/localnetwork/vmbr0, SDN.Use)`.

## 7. Snippet placement is outside RBAC (`--cicustom`)

The PVE API cannot upload snippets (the upload and download-url content types are `iso`, `vztmpl` and `import`
only). So `--cicustom` writes `user-<vmid>.yaml`/`network-<vmid>.yaml` by one of:

1. local mode on the node (`pvesh`/`pvesm`, real root, no RBAC; see section 0),
2. `CICUSTOM_LOCAL_PATH` / `--cicustom-local-path`: a client-side mount of the storage, governed only by the
   mount's file permissions,
3. `ALLOW_SSH=1` / `--allow-ssh`: `ssh root@<node>`, full root on the node.

None of these is controlled by PVE RBAC. Granting the token `VM.*` and `Datastore.*` privileges does **not**
limit what the agent can do to snippet files, or (with SSH) to the node. Treat `ALLOW_SSH=1` as break-glass:
never put it, or a root SSH key, in an agent's environment. Prefer a dedicated snippets storage mounted
read-write only for the agent, and remember that PVE does not validate `cicustom` files until the VM starts.

If none of the three methods applies, the tool refuses: the create fails before the VM is created with "the
Proxmox API cannot upload snippets; set CICUSTOM_LOCAL_PATH … or opt in to SSH with ALLOW_SSH=1". It never
uses SSH unless you opt in.

### Granting a specific VMID range (e.g., 100 IDs)

If you want to restrict an agent token to a specific block of VMIDs (for example `900–999`) instead of granting `VM.Allocate` on the entire pool, grant your role on each `/vms/<id>` path in a loop on a Proxmox node as `root`:

```bash
# Replace <ROLE> with your agent role (e.g., LLMVmCreator)
# Check existing role names with: pveum acl list | grep llm-agent
for id in $(seq 900 999); do
  pveum aclmod "/vms/$id" -token 'llm-agent@pve!wizard' -role <ROLE>
done
```

**Important Proxmox behavior:**
- When a VM is **deleted**, Proxmox removes **every** ACL entry on `/vms/<id>`. To reuse that VMID later, you must re-run `pveum aclmod "/vms/$id" ...` (or re-run the loop above).
- Remember that with privilege separation enabled, the **user** (`llm-agent@pve`) must also hold the role on the same path (or on `/pool/llm-pool`).
- For most setups, granting `VM.Allocate` on `/pool/llm-pool` (section 4) is simpler because pool ACLs survive VM deletion.

## 8. Permission failure modes

All API failures are logged as `API <METHOD> <endpoint> failed: HTTP <code>: <reason>` (to the log file; the
create flow repeats the reason on screen). The create path special-cases one 403 (a refused node-status
read prints the missing-`Sys.Audit` row below instead of "Architecture mismatch"); other 401/403s have
no special handling, so read the code and reason:

Messages below come from the tool's code and the PVE source. Exercised live on 9.1.2: the 401 case, the
missing-`Sys.Audit` case, and a create and delete with exactly the section 4 roles.

| Symptom | Meaning | Check |
|---|---|---|
| Startup: `API token authentication failed for <id>`, then `All authentication methods failed` | the token did not pass `GET /version` (HTTP 401; PVE puts the reason only in the HTTP status line, so the log has no reason) | token ID `user@realm!name`, secret, token/user `expire`, user enabled, `printf 'header = "Authorization: PVEAPIToken=%s=%s"\n' '<id>' '<secret>' \| curl -K - https://<host>:8006/api2/json/version` (add `-k` only for a self-signed cert) |
| `HTTP 403: Permission check failed (<path>, <privilege>)` | the privilege is missing on that path for the **token** | section 2: is it granted to both user and token? `pveum user token permissions … --path <path>` |
| VM lists empty, VM "not found", new VMID "not available" | list endpoints filter silently; a VMID used by a VM you cannot see reads as "cannot determine" | `VM.Audit` on the pool; is the VM in the pool? |
| `Storage '<id>' is not visible on node <node> (not enabled there, or no Datastore.Audit on it)` | storage listing filtered | `Datastore.Audit` on `/storage/<id>` |
| `HTTP 403: Permission check failed (/vms/<id>, VM.Allocate)` recreating a VMID that was just deleted | Proxmox removes every ACL entry on `/vms/<id>` when the VM is deleted, so per-VMID grants do not survive a delete | grant `VM.Allocate` on the pool (section 4), or re-run the per-VMID `grant` after each delete |
| `cannot check the architecture of node <node>` (`--image-id` creates) | `GET /nodes/{node}/status` refused (HTTP 403) | `Sys.Audit` on `/nodes/<node>` |
| `… could not be removed`, `--force-download: cannot remove …` | content delete refused | optional `Datastore.Allocate` (section 4) |

## 9. Hardening and verification

- Protect VMs the agent must never delete: `pvesh set /nodes/<node>/qemu/<vmid>/config --protection 1`
  (a protected VM cannot be deleted even with `VM.Allocate`). Keep such VMs outside `llm-pool` anyway.
- Run the agent as its own Linux user or container with its own `.env` (token only) and no SSH keys.
- RBAC has no quotas: it cannot cap CPU, RAM, disk size or VM count, and it does not control in-guest IP
  addresses. Use a dedicated storage, a dedicated bridge/VLAN and, if needed, a dedicated node. pmx-wizard's
  own limits are advisory: the token holder can call the API directly.

Checklist, run with the agent's `.env` (expected result in brackets):

1. `pveum user token permissions llm-agent@pve wizard` [no entry for `/`; only section 4's paths and the
   pool's own VMs]
2. `./pmx-wizard.sh --vmid 950 --vmname llm-test --password-hash "$(mkpasswd -m sha-512 x)" --dry-run`
   [succeeds without contacting PVE]
3. A create into the pool, then `--delete-only` of the same VMID. [both succeed]
4. `--delete-only --vmid <a VM outside the pool>` [refused: the VM cannot be located; nothing deleted]
5. The wizard's VM list [shows only pool VMs]
