#!/bin/bash
# Offline self-test for the non-interactive CLI and the --json contract. Needs jq, curl and python3; never
# contacts Proxmox (the only real request goes to a loopback server started here).
# .env is loaded from the directory of pmx-wizard.sh (not from the CWD), so the script and lib/ are copied to a
# temp dir and run there with a clean environment and a throwaway HOME.
set -uo pipefail

for cmd in jq curl python3; do
    command -v "$cmd" >/dev/null || { echo "FAIL: $cmd is required" >&2; exit 1; }
done

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir "$WORK/app" "$WORK/bin" "$WORK/cwd" "$WORK/home"
cp -r "$REPO_ROOT/pmx-wizard.sh" "$REPO_ROOT/lib" "$WORK/app/"

# Anything that could reach Proxmox is replaced by a stub that records the call and fails.
for cmd in curl wget ssh scp pvesh; do
    printf '#!/bin/bash\necho "%s $*" >>"%s/net.log"\nexit 1\n' "$cmd" "$WORK" >"$WORK/bin/$cmd"
    chmod +x "$WORK/bin/$cmd"
done

# shellcheck disable=SC2016  # literal $6$ crypt prefix
HASH='$6$saltsalt$'"$(printf 'a%.0s' {1..86})"   # shape-valid SHA-512 crypt hash
FAILS=0
pass() { echo "PASS: $1"; }
fail() { echo "FAIL: $1" >&2; FAILS=$((FAILS + 1)); }

# check NAME COMMAND...   PASS if the command succeeds
check() {
    local name="$1"; shift
    if "$@" >/dev/null 2>&1; then pass "$name"; else fail "$name"; fi
}

# run NAME EXPECTED_RC args...   sets OUT (stdout) and ERR (stderr)
run() {
    local name="$1" want="$2" rc; shift 2
    (cd "$WORK/cwd" && env -i PATH="$WORK/bin:$PATH" HOME="$WORK/home" \
        bash "$WORK/app/pmx-wizard.sh" "$@" </dev/null >"$WORK/out" 2>"$WORK/err")
    rc=$?
    OUT="$(cat "$WORK/out")"
    ERR="$(cat "$WORK/err")"
    check "$name: exit code $want (got $rc)" [ "$rc" -eq "$want" ]
}

contains() { grep -qF -- "$2" <<<"$1"; }
lacks() { ! contains "$1" "$2"; }
matches() { [[ "$1" =~ $2 ]]; }
json() { jq -e "$1" <<<"$OUT"; }
one_object() { jq -es 'length == 1 and (.[0] | type == "object")' <<<"$OUT"; }

# rejected NAME MESSAGE args...   exit 1, empty stdout, reason on stderr
rejected() {
    local name="$1" message="$2"; shift 2
    run "$name" 1 "$@"
    check "$name: stdout empty" [ -z "$OUT" ]
    check "$name: reason on stderr" contains "$ERR" "$message"
}

# 1. --version and --help
run "version text" 0 --version
check "version text: format" matches "$OUT" '^pmx-wizard [0-9]+\.[0-9]+\.[0-9]+$'
VERSION="${OUT#pmx-wizard }"
run "version json" 0 --version --json
check "version json: stdout is exactly one object" one_object
check "version json: version" json ".version == \"$VERSION\""
run "help" 0 --help
check "help: documents --json" contains "$OUT" '--json'

# 2. --dry-run --json with defaults: one object on stdout, logs on stderr
run "json default" 0 --vmid 950 --vmname smoke --password-hash "$HASH" --dry-run --json
check "json default: stdout is exactly one object" one_object
check "json default: status and identity" \
    json '.status == "dry-run" and .vmid == 950 and .vmname == "smoke" and .node == null'
check "json default: resources" json '.resources == {cores: 2, ram_mb: 2048, disk_gb: 20, storage: "local-zfs",
    bridge: "vmbr0", vlan: null, vlan_mode: null}'
check "json default: network" json '.network == {type: "dhcp", ipv4: null, ipv6: null}'
check "json default: cloudinit" json '.cloudinit == {mode: "iso", snippet_storage: null}'
check "json default: auto_start" json '.auto_start == false'
check "json default: logs on stderr" contains "$ERR" 'DRY RUN (no changes made)'
check "json default: hash not printed" lacks "$OUT$ERR" "$HASH"
check "json default: passwd redacted in preview" contains "$ERR" "passwd: '<redacted>'"
check "json default: generated user-data.yaml has the hash" grep -qF -- "$HASH" "$WORK/cwd/user-data.yaml"
check "json default: user-data.yaml mode 600" [ "$(stat -c '%a' "$WORK/cwd/user-data.yaml")" = "600" ]

# 3. --dry-run --json with static IPv4
run "json static" 0 --vmid 951 --vmname db01 --password-hash "$HASH" --network-type static \
    --ipv4-address 192.168.1.100 --ipv4-gateway 192.168.1.1 --ipv4-prefix 25 --dry-run --json
check "json static: stdout is exactly one object" one_object
check "json static: network" json '.network.type == "static" and .network.ipv6 == null and
    .network.ipv4.address == "192.168.1.100" and .network.ipv4.gateway == "192.168.1.1" and
    (.network.ipv4.prefix | tonumber) == 25'

# 4. --dry-run --json with every non-default field (static so the IPv6 address is actually applied)
run "json options" 0 --vmid 952 --vmname opts --password-hash "$HASH" --node pve1 --ram 4096 --cores 4 \
    --disk-size 40 --storage fast --bridge vmbr1 --vlan 30 --vlan-mode host \
    --ipv4-address 192.168.1.10 --ipv4-gateway 192.168.1.1 --ipv4-prefix 24 \
    --ipv6-address 2001:db8::10 --ipv6-prefix 48 --ipv6-gateway 2001:db8::1 \
    --cicustom snips --auto-start --dry-run --json
check "json options: stdout is exactly one object" one_object
check "json options: node and auto_start" json '.node == "pve1" and .auto_start == true'
check "json options: resources" json '(.resources.vlan | tonumber) == 30 and (.resources | del(.vlan)) ==
    {cores: 4, ram_mb: 4096, disk_gb: 40, storage: "fast", bridge: "vmbr1", vlan_mode: "host"}'
check "json options: ipv4" json '.network.type == "static" and .network.ipv4.address == "192.168.1.10"'
check "json options: ipv6" json '.network.ipv6.address == "2001:db8::10" and
    .network.ipv6.gateway == "2001:db8::1" and (.network.ipv6.prefix | tonumber) == 48'
check "json options: cloudinit" json '.cloudinit == {mode: "cicustom", snippet_storage: "snips"}'

# 5. --dry-run text mode
run "text" 0 --vmid 953 --vmname txt --password-hash "$HASH" --dry-run
check "text: banner on stdout" contains "$OUT" 'DRY RUN (no changes made)'
check "text: planned API calls on stdout" contains "$OUT" 'POST /nodes/<auto>/qemu vmid=953 name=txt'
check "text: passwd redacted" contains "$OUT" "passwd: '<redacted>'"
check "text: hash not printed" lacks "$OUT$ERR" "$HASH"

# 6. Validation failures
rejected "bad hash" 'Invalid password hash format' --vmid 954 --vmname x --password-hash not-a-hash --dry-run --json
# shellcheck disable=SC2016  # literal $6$ crypt prefix
BAD_HASH='$6$saltsalt$leakedhashfragment'   # right prefix, wrong length
rejected "truncated hash" 'Invalid password hash format' --debug --vmid 954 --vmname x --password-hash "$BAD_HASH" \
    --dry-run --json
check "truncated hash: no fragment printed" lacks "$OUT$ERR" 'saltsalt'
printf '%s\n' "$BAD_HASH" >"$WORK/pw"; chmod 600 "$WORK/pw"
rejected "bad password file" 'Invalid password hash format' --vmid 954 --vmname x --password-file "$WORK/pw" \
    --dry-run --json
check "bad password file: content not printed" lacks "$OUT$ERR" 'saltsalt'
if command -v mkpasswd >/dev/null; then
    echo 'plain-pass-word' >"$WORK/pw"
    rejected "password with bad disk size" "Disk size 'abc' is invalid" --vmid 954 --vmname x \
        --password-file "$WORK/pw" --disk-size abc --dry-run --json
    # shellcheck disable=SC2016
    check "password with bad disk size: no hash printed" lacks "$OUT$ERR" '$6$'
    check "password with bad disk size: password not printed" lacks "$OUT$ERR" 'plain-pass-word'
fi

# invalid NAME MESSAGE args...   rejected by validate_configuration, without printing the (valid) hash
invalid() {
    local name="$1" message="$2"; shift 2
    rejected "$name" "$message" --vmid 954 --vmname x --password-hash "$HASH" --dry-run --json "$@"
    check "$name: hash not printed" lacks "$OUT$ERR" "${HASH:0:20}"
}
invalid "disk size text" "Disk size 'abc' is invalid" --disk-size abc
invalid "disk size zero" "Disk size '0' is invalid" --disk-size 0
invalid "ipv4 address" "IPv4 address '999.1.1.1' is invalid" --ipv4-address 999.1.1.1 --ipv4-gateway 192.168.1.1
invalid "ipv4 address with dhcp" "IPv4 address '1.2.3' is invalid" --ipv4-address 1.2.3 --network-type dhcp
invalid "ipv4 gateway" "IPv4 gateway 'zz' is invalid" --ipv4-address 192.168.1.5 --ipv4-gateway zz
invalid "ipv4 prefix" "IPv4 prefix '33' is invalid" --ipv4-address 192.168.1.5 --ipv4-prefix 33
invalid "ipv6 address" "IPv6 address '2001:db8::1::2' is invalid" --ipv6-address 2001:db8::1::2
invalid "ipv6 gateway" "IPv6 gateway 'zz' is invalid" --ipv6-address 2001:db8::5 --ipv6-gateway zz
invalid "ipv6 prefix" "IPv6 prefix '129' is invalid" --ipv6-address 2001:db8::5 --ipv6-prefix 129 \
    --ipv4-address 192.168.1.5 --ipv4-gateway 192.168.1.1
invalid "ipv4 prefix slash" "IPv4 prefix '/24' is invalid" --ipv4-address 192.168.1.5 --ipv4-prefix /24
invalid "disk size too many digits" "Disk size '99999999999999999999' is invalid" --disk-size 99999999999999999999
invalid "unknown network type" "Network type 'bogus' is invalid" --network-type bogus
invalid "ipv6 under dhcp" "not applied under DHCP" --ipv6-address 2001:db8::10
invalid "ipv4 dns" "IPv4 DNS server 'zz' is invalid" --ipv4-address 192.168.1.5 --ipv4-gateway 192.168.1.1 \
    --ipv4-dns zz
invalid "static without address" "IPv4 address is required for static" --network-type static
rejected "bad vmid" 'VMID must be a number' --vmid abc --vmname x --password-hash "$HASH" --dry-run --json
rejected "missing vmname" 'Missing required parameters' --vmid 954 --password-hash "$HASH" --dry-run --json
rejected "no credentials" 'At least one authentication method' --vmid 954 --vmname x --dry-run --json
rejected "unknown flag" 'Unknown parameter passed: --bogus' --bogus --json

# 7. Mode combinations
rejected "discover+dry-run" '--discover cannot be combined' --discover --dry-run
rejected "discover+delete-only" '--discover cannot be combined' --discover --delete-only --vmid 950
rejected "vm-info+dry-run" '--vm-info cannot be combined' --vm-info --vmid 950 --dry-run
rejected "vm-info+delete-only" '--vm-info cannot be combined' --vm-info --vmid 950 --delete-only
rejected "delete-only+json" 'not supported with --delete-only' --delete-only --vmid 950 --json
rejected "delete-only+dry-run" 'not supported with --delete-only' --delete-only --vmid 950 --dry-run
rejected "json without VM args" 'require CLI mode' --dry-run --json

# 8. Nothing above tried to reach Proxmox
check "no network or pvesh calls" [ ! -e "$WORK/net.log" ]

# 9. Secrets never reach curl's argv. The API code runs in a subshell against a curl stub that logs its arguments
# and its stdin (the "-K -" config) and answers like Proxmox VE.
REAL_CURL="$(command -v curl)"
TOKEN='tok"en\sec&ret'
PASSWORD='p&a+s%s=w"o\rd'
cat >"$WORK/bin/curl" <<EOF
#!/bin/bash
printf '%s\n' "\$*" >>"$WORK/argv.log"
cat >>"$WORK/config.log"
case "\$*" in
    */access/ticket) echo '{"data":{"ticket":"TICKET-SECRET","CSRFPreventionToken":"CSRF-SECRET"}}' ;;
    *) printf '{"data":{"version":"9.0"}}'; [[ "\$*" == *http_code* ]] && printf 200 ;;
esac
exit 0
EOF

# api NAME FUNCTION   PASS if FUNCTION succeeds with lib/ loaded and curl stubbed; credentials come from the environment
api() {
    local name="$1" function="$2"
    if (
        cd "$WORK/cwd" || exit 1
        export HOME="$WORK/home" PATH="$WORK/bin:$PATH" DEBUG=true PROXMOX_HOST=pve.invalid PROXMOX_NODE=pve1
        for lib in logging utils config proxmox constants; do
            # shellcheck source=/dev/null
            source "$WORK/app/lib/$lib.sh"
        done
        LOG_FILE="$WORK/api.log"
        "$function"
    ) >>"$WORK/api.out" 2>&1; then pass "$name"; else fail "$name"; fi
}
login_and_call() { authenticate_proxmox && proxmox_api_call GET /version && proxmox_api_call POST /x a=b; }
login_and_upload() { authenticate_proxmox && proxmox_api_upload pve1 local iso "$WORK/pw" seed.iso; }
login_and_upload_mapped_node() {
    PROXMOX_HOST=pve.example.test
    authenticate_proxmox && proxmox_api_upload pve-node-a local iso "$WORK/pw" seed.iso
}
unset PROXMOX_TOKEN_ID PROXMOX_TOKEN_SECRET PROXMOX_USER PROXMOX_PASSWORD PROXMOX_VERIFY_TLS

export PROXMOX_TOKEN_ID='u@pam!t' PROXMOX_TOKEN_SECRET="$TOKEN"
api "api token: login and calls" login_and_call
api "api token: upload" login_and_upload
check "api token: header in curl config" \
    grep -qxF 'header = "Authorization: PVEAPIToken=u@pam!t=tok\"en\\sec&ret"' "$WORK/config.log"
check "api token: -k by default" grep -qF -- ' -k ' "$WORK/argv.log"
check "api token: default connect-timeout 10" grep -qF -- '--connect-timeout 10' "$WORK/argv.log"
unset PROXMOX_TOKEN_ID PROXMOX_TOKEN_SECRET

export PROXMOX_USER=root@pam PROXMOX_PASSWORD="$PASSWORD"
api "api password: login and calls" login_and_call
check "api password: one login only" [ "$(grep -c '/access/ticket' "$WORK/argv.log")" -eq 1 ]
check "api password: ticket in curl config" \
    grep -qxF 'header = "Cookie: PVEAuthCookie=TICKET-SECRET"' "$WORK/config.log"
check "api password: CSRF token in curl config" \
    grep -qxF 'header = "CSRFPreventionToken: CSRF-SECRET"' "$WORK/config.log"
for secret in "$TOKEN" "$PASSWORD" 'sec&ret' 'p&a+s' TICKET-SECRET CSRF-SECRET; do
    check "api: $secret not in argv" lacks "$(cat "$WORK/argv.log")" "$secret"
    check "api: $secret not in debug output" lacks "$(cat "$WORK/api.log" "$WORK/api.out")" "$secret"
done

: >"$WORK/argv.log"
export PROXMOX_VERIFY_TLS=true
api "verify tls: login and calls" login_and_call
check "verify tls: curl was called" [ -s "$WORK/argv.log" ]
check "verify tls: no -k" lacks "$(cat "$WORK/argv.log")" ' -k '
unset PROXMOX_USER PROXMOX_PASSWORD PROXMOX_VERIFY_TLS

# What the real curl sends for that config, recorded by a one-request loopback server
python3 -I - "$WORK/port" "$WORK/body" <<'PY' &
import http.server, sys
class Handler(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        with open(sys.argv[2], "wb") as f:
            f.write(self.rfile.read(int(self.headers["Content-Length"])))
        self.send_response(200)
        self.end_headers()
    def log_message(self, *args):
        pass
server = http.server.HTTPServer(("127.0.0.1", 0), Handler)
server.timeout = 10
with open(sys.argv[1], "w") as f:
    f.write(f"{server.server_port}\n")
server.handle_request()
PY
for _ in {1..50}; do [ -s "$WORK/port" ] && break; sleep 0.1; done
(
    # shellcheck source=/dev/null
    source "$WORK/app/lib/proxmox.sh"
    curl() { "$REAL_CURL" "$@"; }
    PROXMOX_VERIFY_TLS=false
    proxmox_curl "$(proxmox_curl_config data-urlencode username=root@pam data-urlencode "password=$PASSWORD")" \
        --noproxy '*' --max-time 5 "http://127.0.0.1:$(cat "$WORK/port")/"
)
wait
check "api password: url-encoded in the request body" \
    [ "$(cat "$WORK/body")" = 'username=root%40pam&password=p%26a%2Bs%25s%3Dw%22o%5Crd' ]

# 10. .env: PROXMOX_VERIFY_TLS is honoured like the other settings, and debug output shows names, not values
printf 'PROXMOX_PASSWORD="envsecret"\nexport PROXMOX_TOKEN_SECRET=envsecret\nPROXMOX_VERIFY_TLS=true\n' \
    >"$WORK/app/.env"
(cd "$WORK/cwd" && env -i DEBUG=true PATH="$WORK/bin:$PATH" HOME="$WORK/home" \
    bash "$WORK/app/pmx-wizard.sh" --version </dev/null >"$WORK/env.out" 2>&1)
check "env debug: file was loaded" grep -qF 'Loaded: PROXMOX_VERIFY_TLS=true' "$WORK/env.out"
check "env debug: values not printed" lacks "$(cat "$WORK/env.out")" envsecret

# 11. Upload always uses PROXMOX_HOST, even when the node name matches the old mapping table
: >"$WORK/argv.log"
export PROXMOX_TOKEN_ID='u@pam!t' PROXMOX_TOKEN_SECRET="$TOKEN"
unset PROXMOX_USER PROXMOX_PASSWORD PROXMOX_VERIFY_TLS
api "upload target: mapped node name uses configured host" login_and_upload_mapped_node
check "upload target: configured host in URL" grep -qF 'https://pve.example.test:8006/' "$WORK/argv.log"
check "upload target: never 192.168.1.21" lacks "$(cat "$WORK/argv.log")" '192.168.1.21'
check "upload target: node still in path" grep -qF '/nodes/pve-node-a/' "$WORK/argv.log"

# 12. PROXMOX_TIMEOUT is read by proxmox_curl (--connect-timeout)
: >"$WORK/argv.log"
export PROXMOX_TOKEN_ID='u@pam!t' PROXMOX_TOKEN_SECRET="$TOKEN" PROXMOX_TIMEOUT=7
unset PROXMOX_USER PROXMOX_PASSWORD PROXMOX_VERIFY_TLS
api "timeout env: login and calls" login_and_call
check "timeout env: connect-timeout 7" grep -qF -- '--connect-timeout 7' "$WORK/argv.log"
unset PROXMOX_TIMEOUT PROXMOX_TOKEN_ID PROXMOX_TOKEN_SECRET

# 13. user-data.yaml is created mode 600 (umask 077) even under a permissive umask
mkdir -p "$WORK/ci"
(
    umask 022
    cd "$WORK/ci" || exit 1
    # shellcheck source=/dev/null
    source "$WORK/app/lib/cloudinit.sh"
    create_network_config() { :; }
    VMNAME=ci-test
    USERNAME=ciuser
    PASSWORD_HASH='$6$saltsalt$dummyhashforpermcheck'
    SSH_KEY=""
    PACKAGES_URL=""
    SELECTED_IMAGE_OS=""
    ARCH=amd64
    NETWORK_TYPE=dhcp
    create_standard_cloud_init
)
check "cloud-init write: user-data.yaml exists" [ -f "$WORK/ci/user-data.yaml" ]
check "cloud-init write: mode 600" [ "$(stat -c '%a' "$WORK/ci/user-data.yaml")" = "600" ]
check "cloud-init write: contains hash" grep -qF 'dummyhashforpermcheck' "$WORK/ci/user-data.yaml"

# 14. save_config writes mode 600 (file contains PASSWORD_HASH)
SAVE_CFG="$WORK/home/.pmx-wizard/vm-config.conf"
rm -f "$SAVE_CFG"
(
    export HOME="$WORK/home" PATH="$WORK/bin:$PATH"
    for lib in logging utils config proxmox constants; do
        # shellcheck source=/dev/null
        source "$WORK/app/lib/$lib.sh"
    done
    LOG_FILE="$WORK/api.log"
    PASSWORD_HASH='$6$saltsalt$dummyhashforpermcheck'
    CLOUDINIT_TEMPLATE=""
    TARGET_NODE=""
    EXECUTION_MODE=""
    AUTO_START_VM=""
    printf '%s\n' "${VMCLOUDINITIMAGE-UNSET}" >"$WORK/vmcloudinitimage.val"
    save_config false
)
check "VMCLOUDINITIMAGE: initialised (not unset under set -u)" [ "$(cat "$WORK/vmcloudinitimage.val")" = "" ]
check "save_config: file exists" [ -f "$SAVE_CFG" ]
check "save_config: mode 600" [ "$(stat -c '%a' "$SAVE_CFG")" = "600" ]
check "save_config: contains hash" grep -qF 'dummyhashforpermcheck' "$SAVE_CFG"

# 15. SSH public key validation (--ssh-key-file, --ssh-key, and validate_ssh_public_key)
printf 'ssh-ed25519 AAAAdummy test@example\n' >"$WORK/id_ed25519.pub"
run "ssh public key file" 0 --vmid 955 --vmname ssh-ok --ssh-key-file "$WORK/id_ed25519.pub" --dry-run --json
check "ssh public key file: stdout is one object" one_object
check "ssh public key file: written to user-data.yaml" \
    grep -qF -- 'ssh-ed25519 AAAAdummy test@example' "$WORK/cwd/user-data.yaml"

printf -- '-----BEGIN OPENSSH PRIVATE KEY-----\nb3BlbnNzaC1rZXktdjEAAAAADUMMYSECRET\n-----END OPENSSH PRIVATE KEY-----\n' \
    >"$WORK/id_ed25519"
rejected "ssh private key file" 'not a public key' --vmid 955 --vmname ssh-priv \
    --ssh-key-file "$WORK/id_ed25519" --dry-run --json
check "ssh private key file: path on stderr" contains "$ERR" "$WORK/id_ed25519"
check "ssh private key file: header not leaked" lacks "$OUT$ERR" '-----BEGIN'
check "ssh private key file: body not leaked" lacks "$OUT$ERR" 'DUMMYSECRET'

printf 'ssh-ed25519 AAAAdummy1 a@example\nssh-ed25519 AAAAdummy2 b@example\n' >"$WORK/two_keys.pub"
rejected "ssh two-line key file" 'not a public key' --vmid 955 --vmname ssh-two \
    --ssh-key-file "$WORK/two_keys.pub" --dry-run --json
check "ssh two-line key file: key text not leaked" lacks "$OUT$ERR" 'AAAAdummy'

printf 'ssh-ed25519 AAAAdummy1 a@example\n\n' >"$WORK/trailing_blank.pub"
rejected "ssh trailing blank line file" 'not a public key' --vmid 955 --vmname ssh-blank \
    --ssh-key-file "$WORK/trailing_blank.pub" --dry-run --json

rejected "ssh private key inline" 'not a public key' --vmid 955 --vmname ssh-inline \
    --ssh-key '-----BEGIN OPENSSH PRIVATE KEY-----DUMMYINLINE' --dry-run --json
check "ssh private key inline: key text not leaked" lacks "$OUT$ERR" 'DUMMYINLINE'

# Direct unit tests of validate_ssh_public_key
(
    # shellcheck source=/dev/null
    source "$WORK/app/lib/utils.sh"
    for kt in \
        'ssh-ed25519' \
        'ssh-rsa' \
        'ecdsa-sha2-nistp256' \
        'ecdsa-sha2-nistp384' \
        'ecdsa-sha2-nistp521' \
        'sk-ssh-ed25519@openssh.com' \
        'sk-ecdsa-sha2-nistp256@openssh.com'; do
        validate_ssh_public_key "$kt AAAAdummy== test@example" || { echo "rejected valid $kt" >&2; exit 1; }
    done
    validate_ssh_public_key $'ssh-ed25519 AAAAdummy test@example\n' || exit 1
    validate_ssh_public_key 'ssh-ed25519 AAAAdummy' || exit 1
)
check "validate_ssh_public_key: accepts all known types" [ $? -eq 0 ]

(
    # shellcheck source=/dev/null
    source "$WORK/app/lib/utils.sh"
    for bad in \
        '-----BEGIN OPENSSH PRIVATE KEY-----' \
        'ssh-ed25519 AAAAdummy -----BEGIN PRIVATE KEY-----' \
        $'ssh-ed25519 AAAAdummy\nssh-ed25519 AAAAsecond' \
        'ssh-dss AAAAdummy test@example' \
        'ssh-rsa AAAA... user@example.com' \
        ''; do
        if validate_ssh_public_key "$bad"; then
            echo "accepted invalid key" >&2
            exit 1
        fi
    done
)
check "validate_ssh_public_key: rejects private/multi-line/unknown/empty keys" [ $? -eq 0 ]

# 16. TLS flag spellings: true/1/yes/on, case-insensitive, trimmed spaces and CR
export PROXMOX_TOKEN_ID='u@pam!t' PROXMOX_TOKEN_SECRET="$TOKEN"
unset PROXMOX_USER PROXMOX_PASSWORD
for tls_val in True TRUE 1 yes YES on 'true ' $'true\r'; do
    : >"$WORK/argv.log"
    export PROXMOX_VERIFY_TLS="$tls_val"
    api "verify tls spelling $(printf %q "$tls_val")" login_and_call
    check "verify tls '$tls_val': no -k" lacks "$(cat "$WORK/argv.log")" ' -k '
done
export PROXMOX_VERIFY_TLS=false
: >"$WORK/argv.log"
api "verify tls false: login" login_and_call
check "verify tls false: has -k" grep -qF -- ' -k ' "$WORK/argv.log"
unset PROXMOX_VERIFY_TLS PROXMOX_TOKEN_ID PROXMOX_TOKEN_SECRET

# 17. PUT credentials stay in the curl config, never argv
: >"$WORK/argv.log"; : >"$WORK/config.log"
export PROXMOX_TOKEN_ID='u@pam!t' PROXMOX_TOKEN_SECRET="$TOKEN"
login_and_put() { authenticate_proxmox && proxmox_api_call PUT /nodes/x/qemu/1/config a=b; }
api "api token: PUT" login_and_put
check "api PUT: token not in argv" lacks "$(cat "$WORK/argv.log")" "$TOKEN"
check "api PUT: token in curl config" grep -q 'PVEAPIToken' "$WORK/config.log"
: >"$WORK/argv.log"
export PROXMOX_VERIFY_TLS=true
api "verify tls: upload" login_and_upload
check "verify tls upload: no -k" lacks "$(cat "$WORK/argv.log")" ' -k '
unset PROXMOX_VERIFY_TLS PROXMOX_TOKEN_ID PROXMOX_TOKEN_SECRET

# 18. save_config / save_as_template chmod 600 even when the file already exists as 0644
SAVE_CFG="$WORK/home/.pmx-wizard/vm-config.conf"
SAVE_TPL="$WORK/home/.pmx-wizard/templates/perm-tpl.conf"
mkdir -p "$WORK/home/.pmx-wizard/templates"
printf 'old=1\n' >"$SAVE_CFG"; chmod 644 "$SAVE_CFG"
printf 'old=1\n' >"$SAVE_TPL"; chmod 644 "$SAVE_TPL"
(
    export HOME="$WORK/home" PATH="$WORK/bin:$PATH"
    for lib in logging utils config proxmox constants; do
        # shellcheck source=/dev/null
        source "$WORK/app/lib/$lib.sh"
    done
    LOG_FILE="$WORK/api.log"
    PASSWORD_HASH='$6$saltsalt$dummyhashforpermcheck'
    CLOUDINIT_TEMPLATE=""; TARGET_NODE=""; EXECUTION_MODE=""; AUTO_START_VM=""
    save_config false
    save_as_template perm-tpl
)
check "save_config: existing 0644 becomes 600" [ "$(stat -c '%a' "$SAVE_CFG")" = "600" ]
check "save_as_template: existing 0644 becomes 600" [ "$(stat -c '%a' "$SAVE_TPL")" = "600" ]

# 19. Config round-trip: writers -> load_kv_config, including spaces, \$, quotes; no eval
(
    export HOME="$WORK/home" PATH="$WORK/bin:$PATH"
    for lib in logging utils config proxmox constants; do
        # shellcheck source=/dev/null
        source "$WORK/app/lib/$lib.sh"
    done
    LOG_FILE="$WORK/api.log"
    ui_msg() { :; }
    VMID=961 VMNAME='my vm' RAM=4096 CPUCORES=2 STORAGE=local-zfs DISK_SIZE=20
    ARCH=amd64 BRIDGE=vmbr0 NETWORK_TYPE=static IPV4_ADDRESS=192.168.1.80
    IPV4_PREFIX=24 IPV4_GATEWAY=192.168.1.1 USERNAME=sysadmin
    PASSWORD_HASH="$HASH"
    SSH_KEY="ssh-ed25519 AAAAdummy bob's laptop"
    CLOUDINIT_TEMPLATE=""; TARGET_NODE=""; EXECUTION_MODE=""; AUTO_START_VM=true
    PACKAGES_URL=""; FORCE_DOWNLOAD=false VMCLOUDINITURL="https://example.invalid/img"
    VMCLOUDINITIMAGE="" VMMAC="" DNS_SEARCH="a.example" MTU=1500 VLAN_TAG="" VLAN_MODE=""
    ADDITIONAL_INTERFACES="" IPV4_DNS1=8.8.8.8 IPV4_DNS2=8.8.4.4
    IPV4_ADDRESS_OVERRIDE=true IPV4_PREFIX_OVERRIDE=false
    IPV6_ENABLED=false IPV6_ADDRESS="" IPV6_PREFIX=64 IPV6_GATEWAY="" IPV6_DNS1="" IPV6_DNS2=""
    NETWORK_CONFIG_MODE=manual NETWORK_TEMPLATE_NAME="" NETWORK_TEMPLATE_TYPE=""
    NETWORK_TEMPLATE_FILE="" TEMPLATE_MODE=false BATCH_MODE=false
    CONFIG_FILE="$WORK/home/.pmx-wizard/roundtrip.conf"
    save_config false || exit 1
    # poison: command substitution must not run
    printf '\nEVIL="$(touch %s/pwned)"\n' "$WORK" >>"$CONFIG_FILE"
    VMID="" VMNAME="" RAM="" SSH_KEY="" PASSWORD_HASH="" IPV4_ADDRESS="" DNS_SEARCH=""
    load_kv_config "$CONFIG_FILE" || exit 1
    [[ "$VMNAME" == "my vm" ]] || { echo "VMNAME='$VMNAME'" >&2; exit 1; }
    [[ "$IPV4_ADDRESS" == "192.168.1.80" ]] || exit 1
    [[ "$SSH_KEY" == "ssh-ed25519 AAAAdummy bob's laptop" ]] || exit 1
    [[ "$PASSWORD_HASH" == "$HASH" ]] || exit 1
    [[ "$DNS_SEARCH" == "a.example" ]] || exit 1
    [[ ! -e "$WORK/pwned" ]] || { echo "eval executed" >&2; exit 1; }
)
check "config round-trip: save_config then load_kv_config" [ $? -eq 0 ]

# 20. SSH key comment with apostrophe produces valid YAML
APOS_KEY="ssh-ed25519 AAAAdummy bob's key"
(
    umask 022
    cd "$WORK/ci" || exit 1
    # shellcheck source=/dev/null
    source "$WORK/app/lib/utils.sh"
    # shellcheck source=/dev/null
    source "$WORK/app/lib/cloudinit.sh"
    create_network_config() { :; }
    VMNAME=ci-apos USERNAME=ciuser PASSWORD_HASH="" SSH_KEY="$APOS_KEY"
    PACKAGES_URL="" SELECTED_IMAGE_OS="" ARCH=amd64 NETWORK_TYPE=dhcp
    create_standard_cloud_init
)
check "ssh yaml: user-data exists" [ -f "$WORK/ci/user-data.yaml" ]
check "ssh yaml: doubled single quote" grep -qF "bob''s key" "$WORK/ci/user-data.yaml"
if command -v python3 >/dev/null && python3 -c 'import yaml' 2>/dev/null; then
    py_key=$(python3 -c 'import yaml,sys; d=yaml.safe_load(open(sys.argv[1])); print(d["users"][0]["ssh_authorized_keys"][0])' \
        "$WORK/ci/user-data.yaml")
    check "ssh yaml: parses back to the same key" [ "$py_key" = "$APOS_KEY" ]
else
    check "ssh yaml: line is a single-quoted scalar" \
        grep -qE "^[[:space:]]+- 'ssh-ed25519 AAAAdummy bob''s key'$" "$WORK/ci/user-data.yaml"
fi

# 21. VMID conflict with stdin closed must exit 1 (no infinite loop)
timeout 3 env -i PATH="$WORK/bin:$PATH" HOME="$WORK/home" bash -c '
    for lib in logging utils config proxmox constants vm; do
        # shellcheck source=/dev/null
        source "$1/app/lib/$lib.sh"
    done
    LOG_FILE="$1/api.log"
    OUTPUT_MODE=cli
    JSON_OUTPUT=true
    NON_INTERACTIVE=true
    check_vm_exists() { return 0; }
    get_vm_name() { echo existing; }
    vm_conflict_resolution 100 conflict-vm
' _ "$WORK" </dev/null
check "vmid conflict: no TTY exits 1" [ $? -eq 1 ]

# 22. --template keeps static network (defaults are not restored over the template)
mkdir -p "$WORK/home/.pmx-wizard/templates"
(
    export HOME="$WORK/home" PATH="$WORK/bin:$PATH"
    for lib in logging utils config proxmox constants; do
        # shellcheck source=/dev/null
        source "$WORK/app/lib/$lib.sh"
    done
    LOG_FILE="$WORK/api.log"
    VMID=100 VMNAME=tpl RAM=2048 CPUCORES=2 STORAGE=local-zfs DISK_SIZE=20 ARCH=amd64
    BRIDGE=vmbr0 NETWORK_TYPE=static IPV4_ADDRESS=192.168.1.50 IPV4_PREFIX=16
    IPV4_GATEWAY=192.168.1.1 USERNAME=sysadmin PASSWORD_HASH="$HASH" SSH_KEY=""
    CLOUDINIT_TEMPLATE=""; TARGET_NODE=""; EXECUTION_MODE=""; AUTO_START_VM=true
    VMCLOUDINITURL="https://example.invalid/img" PACKAGES_URL="" FORCE_DOWNLOAD=false
    save_as_template static-lab
)
run "template static kept" 0 --template static-lab --vmid 962 --vmname fromtpl --dry-run --json
check "template static kept: type static" json '.network.type == "static"'
check "template static kept: address and prefix" \
    json '.network.ipv4.address == "192.168.1.50" and (.network.ipv4.prefix | tonumber) == 16'

# invalid hash in a saved template is rejected
printf 'PASSWORD_HASH="x'\'' evil"\nVMID="100"\nVMNAME="x"\nUSERNAME="sysadmin"\nNETWORK_TYPE="dhcp"\n' \
    >"$WORK/home/.pmx-wizard/templates/badhash.conf"
rejected "template bad hash" 'Password hash is invalid' --template badhash --vmid 963 --vmname x --dry-run --json

# 23. PMX_* secrets are not printed (loader or dry-run)
printf 'PMX_TS_AUTHKEY=tskey-LEAK\nPMX_WG_PRIVKEY=wgLEAK\n' >"$WORK/app/.env"
(cd "$WORK/cwd" && env -i PATH="$WORK/bin:$PATH" HOME="$WORK/home" \
    bash "$WORK/app/pmx-wizard.sh" --version </dev/null >"$WORK/env2.out" 2>&1)
check "pmx secrets: authkey value not printed" lacks "$(cat "$WORK/env2.out")" tskey-LEAK
check "pmx secrets: wg value not printed" lacks "$(cat "$WORK/env2.out")" wgLEAK
run "dry-run redacts pmx" 0 --vmid 964 --vmname redact --password-hash "$HASH" \
    --cloudinit-template tailscale-node --set PMX_TS_AUTHKEY=tskey-LEAK --dry-run
check "dry-run: authkey value not printed" lacks "$OUT$ERR" tskey-LEAK
check "dry-run: redacted placeholder in preview" contains "$OUT$ERR" '<redacted>'

if [ "$FAILS" -gt 0 ]; then
    echo "cli-json-selftest: $FAILS check(s) failed" >&2
    exit 1
fi
echo "cli-json-selftest: all checks passed"
