# How this CLI reaches Proxmox

This page is **DEPLOYMENT**: how `pmx-wizard.sh` talks to Proxmox VE (local pvesh / REST API, token ACL, port 8006). It is not install. Clone, dependencies, `chmod`, and first run live in [SETUP](../SETUP/INSTALLATION.md).

The product is a Bash wizard with `lib/` modules (standalone single-file build: `./build.sh`) that *calls* Proxmox
(`pvesh` locally, or `https://$PROXMOX_HOST:8006/api2/json`; TLS verification off by default,
`PROXMOX_VERIFY_TLS=true` turns it on). It does not ship a REST API, Docker
image, GHCR package, or GitHub Pages site.

The transport is chosen automatically; `--execution-mode` is accepted but ignored.

---

## Execution modes

| Mode | What happens | When |
|------|--------------|------|
| **local** | Every API call goes through `pvesh` on the node (same endpoints as the REST API) | Script is running on a Proxmox VE node |
| **api** | HTTPS API on port **8006** (TLS verify off by default) | Workstation / automation host with a token or password |

There is no SSH execution mode. The only SSH use left is the opt-in `--allow-ssh` (`ALLOW_SSH=1`) placement of
`--cicustom` snippet files, which the PVE API cannot write; `--cicustom-local-path` is the SSH-free alternative.
The interactive VM console (`qm terminal` / `pct enter`) is offered only when the wizard runs on the node.

Detection in code:

- Node: `/etc/pve/local/pve-ssl.pem` or `/etc/pve`
- PVE commands: `qm`, `pct`, and `pvesh` on `PATH` (enables local `pvesh` authentication)

---

## Authentication order

`authenticate_proxmox()` tries methods **in this order**. Do not document token-first.

1. **Local `pvesh`** — if `IS_PROXMOX_NODE` and `HAS_PVE_COMMANDS`, and `pvesh get /version` succeeds. Sets `AUTH_METHOD=local`. Node name defaults to `hostname` when unset.
2. **API token** — if `PROXMOX_TOKEN_ID` and `PROXMOX_TOKEN_SECRET` are set. Connectivity test: `https://$PROXMOX_HOST:8006/api2/json/version`. Token test: `Authorization: PVEAPIToken=$id=$secret` against the same URL.
3. **Username / password** — if `PROXMOX_USER` and `PROXMOX_PASSWORD` are set. Ticket from `POST https://$PROXMOX_HOST:8006/api2/json/access/ticket`.

If local `pvesh` is present but `/version` fails, the script does **not** stop; it continues to token, then password.

---

## Local execution

When the wizard runs on the Proxmox node itself, it uses local commands. No `PROXMOX_HOST` / token is required for that path.

Install from GitHub (`scripts/install.sh`) or work from a checkout.

```bash
ssh root@proxmox-host
# copy pmx-wizard.sh onto the node from this checkout, then:
./pmx-wizard.sh
```

Typical log: `Local authentication successful` / detected running on a Proxmox VE node.

---

## API execution (port 8006)

Remote calls use `https://$PROXMOX_HOST:8006/api2/json$endpoint`. TLS verification is off by default; set `PROXMOX_VERIFY_TLS=true` to turn it on. Proxmox nodes often use the default self-signed cert.

### Connectivity smoke test

```bash
curl https://YOUR-HOST:8006/api2/json/version
# Add -k only for a self-signed cert not in the trust store.
# PROXMOX_VERIFY_TLS=true turns on certificate checking in this tool.
```

`:8006` unreachable → firewall, wrong host, or the API is not listening. The wizard help text also tests this port.

### API token

Create a token in the Proxmox UI: **Datacenter → Permissions → API Tokens**. Copy the secret (shown once). Token ID form is `user@realm!token-name`.

```bash
export PROXMOX_HOST="192.168.1.10"
export PROXMOX_TOKEN_ID="root@pam!pmx-wizard"
export PROXMOX_TOKEN_SECRET="your-secret-token-here"
```

Or a `.env` file next to the script (`PROXMOX_HOST`, `PROXMOX_TOKEN_ID`, `PROXMOX_TOKEN_SECRET`). Full env layout: [CONFIGURATION](../CONFIGURATION/README.md). Connection to the API belongs here.

#### Privilege Separation and empty `data[]`

Proxmox tokens with **Privilege Separation enabled** (the default) get the **intersection** of their own ACLs and their user's ACLs, so a token with no ACL of its own has no permissions. A token that authenticates can still return empty `"data": []` on VM list calls.

Grant the token a role on `/`. The working-tree README documents `Administrator` on `/`:

```bash
ssh root@<PROXMOX_HOST> 'pvesh set /access/acl --path / --roles Administrator --tokens root@pam!token-name'
```

Use **single quotes** around the remote command. Unquoted `!token-name` is bash history expansion and the ACL command fails.

Alternatively, create the token with Privilege Separation **unchecked** so it inherits the user's roles. That is what the in-wizard connection help recommends for “full user permissions.”

For a least-privilege identity (LLM agents, automation) see [LLM / automation access](../SETUP/LLM_ACCESS.md). For any user other than `root@pam`, grant each ACL to both the user and the token.

Verify the token can see QEMU VMs (credentials on curl stdin, not argv):

```bash
printf 'header = "Authorization: PVEAPIToken=%s=%s"\n' \
    'root@pam!token-name' 'your-token-secret' \
| curl -K - "https://<PROXMOX_HOST>:8006/api2/json/nodes/<NODE>/qemu"
# Add -k only for a self-signed cert not in the trust store.
```

A successful body lists VMs as JSON. Empty `"data": []` or a permission error means the ACL was not applied.

### Username / password

```bash
export PROXMOX_HOST="192.168.1.10"
export PROXMOX_USER="root@pam"
export PROXMOX_PASSWORD="your-password"
```

Tokens are the better automation credential (revocable without changing the account password). Auth order is still local `pvesh` first, then token, then this.

### CLI example

```bash
export PROXMOX_HOST="192.168.1.10"
export PROXMOX_TOKEN_ID="root@pam!pmx-wizard"
export PROXMOX_TOKEN_SECRET="abc123..."

./pmx-wizard.sh --vmid 100 --vmname test-vm
```

---

## Configuration

### Environment variables

| Variable | Description | Required | Example |
|----------|-------------|----------|---------|
| `PROXMOX_HOST` | Proxmox host IP/hostname (API at `:8006`) | Yes (remote) | `192.168.1.10` |
| `PROXMOX_TOKEN_ID` | API token ID | Yes (token auth) | `root@pam!pmx-wizard` |
| `PROXMOX_TOKEN_SECRET` | API token secret | Yes (token auth) | `abc123...` |
| `PROXMOX_USER` | Username with realm | Yes (password auth) | `root@pam` |
| `PROXMOX_PASSWORD` | Password | Yes (password auth) | `your-password` |
| `PROXMOX_NODE` | Target node name | Optional | `pve1` |

### CLI

```bash
./pmx-wizard.sh --node pve1 --vmid 100 --vmname test
```

`--node` selects the cluster node.

### Interactive

```bash
./pmx-wizard.sh
# Select: "Configure Proxmox connection"
```

---

## Troubleshooting

### No authentication method available

Local `pvesh` failed or was skipped, and no token/password env is set.

```bash
export PROXMOX_HOST="192.168.1.10"
export PROXMOX_TOKEN_ID="root@pam!pmx-wizard"
export PROXMOX_TOKEN_SECRET="your-token"
```

Confirm `:8006` answers: `curl https://192.168.1.10:8006/api2/json/version` (add `-k` only for a self-signed cert not in the trust store).

### Token authenticates but `data[]` is empty

Privilege Separation is on and the token has no ACL. Grant `Administrator` on `/` (or uncheck Privilege Separation). Re-run the QEMU list curl above.

### API call failed: 401 Unauthorized

Invalid or expired token, or wrong `PVEAPIToken=` header shape (`user@realm!token-name=secret`).

### Cannot connect to host `:8006`

Wrong host, firewall, or API not listening. The script warns `Cannot connect to Proxmox host $PROXMOX_HOST:8006`.

### Node selection required

Multi-node cluster without `PROXMOX_NODE` / `--node`. Pass `--node pve1` or let the wizard prompt.

### Debug

```bash
./pmx-wizard.sh --debug
./pmx-wizard.sh --debug-file
./pmx-wizard.sh --debug-all
```

---

## Related documentation

- [Installation Guide](../SETUP/INSTALLATION.md) — clone, deps, chmod, first run
- [Debugging Guide](../advanced/DEBUGGING.md) — debug flags
- [Automation Guide](../advanced/AUTOMATION.md) — scripting
- [FAQ](../TROUBLESHOOTING/FAQ.md) — common questions
- [CLI arguments](../reference/CLI_ARGUMENTS.md) — `--node`
