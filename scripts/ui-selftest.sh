#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

export PMXWIZ_UI=plain
export PMXWIZ_UI_STDIN=1
PREF_DIR=$(mktemp -d)
export PMXWIZ_UI_PREF_FILE="$PREF_DIR/ui"   # never read the operator's saved choice

# shellcheck source=../lib/ui.sh
source "$REPO_ROOT/lib/ui.sh"

# 1. ui_menu returns tag
tag=$(printf '2\n' | ui_menu "Menu Title" "Pick one" "alpha" "First Item" "beta" "Second Item" 2>/dev/null)
[ "$tag" = "beta" ] || { echo "FAIL: ui_menu expected 'beta', got '$tag'" >&2; exit 1; }

# 2. ui_menu --default returns default tag on Enter
tag_def=$(printf '\n' | ui_menu --default beta "Menu Title" "Pick one" "alpha" "First Item" "beta" "Second Item" 2>/dev/null)
[ "$tag_def" = "beta" ] || { echo "FAIL: ui_menu --default expected 'beta', got '$tag_def'" >&2; exit 1; }

# 3. ui_input returns initial value on Enter
val=$(printf '\n' | ui_input "Input Title" "Enter value" "default-val" 2>/dev/null)
[ "$val" = "default-val" ] || { echo "FAIL: ui_input expected 'default-val', got '$val'" >&2; exit 1; }

# 4. ui_gauge consumes protocol without hanging
gauge_out=$(printf '10\n# Step one\n50\n# Step two\n100\n# Done\n' | ui_gauge "Progress" 2>&1)
printf '%s' "$gauge_out" | grep -q "Step two" || { echo "FAIL: ui_gauge missing expected output" >&2; exit 1; }

# 5. Literal \n expansion in ui_msg (writes to stderr)
msg_out=$(printf '\n' | ui_msg "Msg Title" 'line1\nline2' 2>&1)
line_count=$(printf '%s\n' "$msg_out" | grep -c '^line[12]$')
[ "$line_count" -eq 2 ] || { echo "FAIL: ui_msg did not expand \\n" >&2; exit 1; }

# 6. Duplicate menu labels map unambiguously via tag
dup_tag=$(printf '2\n' | ui_menu "Dup Menu" "Pick one" "t1" "VM template" "t2" "VM template" 2>/dev/null)
[ "$dup_tag" = "t2" ] || { echo "FAIL: ui_menu duplicate label expected 't2', got '$dup_tag'" >&2; exit 1; }

# 7. ui_msg inside $(...) does not pollute stdout
err_file=$(mktemp)
cap_out=$(printf '\n' | ui_msg "Cap Title" "hello stderr" 2>"$err_file")
[ -z "$cap_out" ] || { rm -f "$err_file"; echo "FAIL: ui_msg wrote to stdout inside \$()" >&2; exit 1; }
grep -q "hello stderr" "$err_file" || { rm -f "$err_file"; echo "FAIL: ui_msg missing on stderr" >&2; exit 1; }
rm -f "$err_file"

# 8. Static check: no `local` after `$(ui_...)` (even with blank lines) in lib/wizard.sh
if python3 -c '
import re, sys
lines = open("'"$REPO_ROOT"'/lib/wizard.sh").read().splitlines()
for i in range(len(lines) - 1):
    m = re.match(r"^\s*([A-Za-z_][A-Za-z0-9_]*)=\$\(ui_", lines[i])
    if m:
        j = i + 1
        while j < len(lines) and lines[j].strip() == "":
            j += 1
        if j < len(lines) and re.match(rf"^\s*local\s+{re.escape(m.group(1))}\b", lines[j]):
            print(f"Line {j+1}: local after $(ui_...)"); sys.exit(1)
'; then :; else
    echo "FAIL: found local after \$(ui_...) in lib/wizard.sh" >&2
    exit 1
fi

# 9. Static check: no `ui_menu ... 2>` in lib/wizard.sh
if grep -qE 'ui_menu\b.*2>' "$REPO_ROOT/lib/wizard.sh"; then
    echo "FAIL: found ui_menu with 2> redirection in lib/wizard.sh" >&2
    exit 1
fi

# Static check: password hash is never the ui_input default (visible on screen and in argv)
if grep -nE 'ui_input.*\$PASSWORD_HASH' "$REPO_ROOT/lib/wizard.sh"; then
    echo "FAIL: ui_input default is the password hash in lib/wizard.sh" >&2
    exit 1
fi

# Static check: SSH key ui_input default remains $SSH_KEY (public key material, not a secret)
if ! grep -qE 'ui_input "SSH Key Setup" "Enter SSH public key:" "\$SSH_KEY"' "$REPO_ROOT/lib/wizard.sh"; then
    echo "FAIL: SSH key ui_input default should remain \$SSH_KEY (public key)" >&2
    exit 1
fi

# Help screens must not present curl -k as the smoke-test command
if grep -nE 'curl -k https://' "$REPO_ROOT/lib/wizard.sh"; then
    echo "FAIL: wizard help still uses curl -k as the plain command" >&2
    exit 1
fi
if ! grep -q 'PROXMOX_VERIFY_TLS=true' "$REPO_ROOT/lib/wizard.sh"; then
    echo "FAIL: wizard help should mention PROXMOX_VERIFY_TLS=true" >&2
    exit 1
fi

# --- dialog backend tests (fake dialog on PATH) ---
FAKE_BIN=$(mktemp -d)
FAKE_WT=$(mktemp -d)
trap 'rm -rf "$FAKE_BIN" "$FAKE_WT" "$FAKE_DLG" "$PREF_DIR"' EXIT
cat >"$FAKE_BIN/dialog" <<'EOF'
#!/bin/bash
printf '%s' "${NEWT_COLORS:-}" >"$FAKE_ARGS.newt"
printf '%s' "${DIALOGRC:-}" >"$FAKE_ARGS.drc"
# fake dialog: logs argv, writes $FAKE_OUT to --output-fd, eats stdin for --gauge, exits $FAKE_RC
printf '%s\n' "$@" >"$FAKE_ARGS"; basename "$0" >"$FAKE_ARGS.bin"
fd=2
while [ $# -gt 0 ]; do
    [ "$1" = --output-fd ] && fd=$2
    [ "$1" = --gauge ] && cat >"$FAKE_ARGS.stdin"
    shift
done
[ -n "${FAKE_OUT:-}" ] && printf '%s' "$FAKE_OUT" >&"$fd"
echo "drawn-ui"
exit "${FAKE_RC:-0}"
EOF
chmod +x "$FAKE_BIN/dialog"
cp "$FAKE_BIN/dialog" "$FAKE_BIN/whiptail"
cp "$FAKE_BIN/dialog" "$FAKE_WT/whiptail"
FAKE_DLG=$(mktemp -d); cp "$FAKE_BIN/dialog" "$FAKE_DLG/dialog"   # dialog only
export FAKE_ARGS="$FAKE_BIN/args"

# 10. Detection, forced dialog
(
    PATH="$FAKE_BIN:$PATH" PMXWIZ_UI=dialog _ui_detect
    [ "$UI_BACKEND" = "dialog" ]
) || { echo "FAIL: forced dialog detection" >&2; exit 1; }

# 11. Detection, forced dialog but missing -> plain + warning on stderr
(
    EMPTY_DIR=$(mktemp -d)
    trap 'rm -rf "$EMPTY_DIR"' EXIT
    warn=$(PATH="$EMPTY_DIR" PMXWIZ_UI=dialog _ui_detect 2>&1)
    PATH="$EMPTY_DIR" PMXWIZ_UI=dialog _ui_detect 2>/dev/null
    [ "$UI_BACKEND" = "plain" ] && [ -n "$warn" ]
) || { echo "FAIL: missing forced dialog fallback" >&2; exit 1; }

# 12. Detection, auto (first-run default) prefers whiptail
(
    unset PMXWIZ_UI
    PATH="$FAKE_BIN" _ui_detect
    [ "$UI_BACKEND" = "whiptail" ]
) || { echo "FAIL: auto detection should prefer whiptail" >&2; exit 1; }

# 13. ui_menu returns the tag and keeps stdout clean
out=$(
    export PATH="$FAKE_BIN:$PATH" PMXWIZ_UI=dialog PMXWIZ_UI_STDIN=1 FAKE_OUT=beta
    _ui_detect
    ui_menu --default beta T X alpha Alpha beta Beta 2>/dev/null
)
if [ "$out" != "beta" ] || ! grep -qx -- '--default-item' "$FAKE_ARGS" || ! grep -qx -- 'beta' "$FAKE_ARGS" || ! grep -qx -- '--menu' "$FAKE_ARGS"; then
    echo "FAIL: dialog ui_menu (got '$out')" >&2
    exit 1
fi

# 14. Cancel propagates (FAKE_RC=1 and FAKE_RC=255)
(
    export PATH="$FAKE_BIN:$PATH" PMXWIZ_UI=dialog PMXWIZ_UI_STDIN=1
    _ui_detect
    out=$(FAKE_RC=1 ui_input T X 2>/dev/null)
    rc=$?
    [ $rc -ne 0 ] && [ -z "$out" ]
) || { echo "FAIL: dialog ui_input cancel rc=1" >&2; exit 1; }

(
    export PATH="$FAKE_BIN:$PATH" PMXWIZ_UI=dialog PMXWIZ_UI_STDIN=1
    _ui_detect
    FAKE_RC=255 ui_input T X >/dev/null 2>&1
    rc=$?
    [ $rc -ne 0 ]
) || { echo "FAIL: dialog ui_input cancel rc=255" >&2; exit 1; }

# 15. ui_confirm --default-no --yes Go
(
    export PATH="$FAKE_BIN:$PATH" PMXWIZ_UI=dialog PMXWIZ_UI_STDIN=1
    _ui_detect
    FAKE_RC=1 ui_confirm --default-no --yes Go T X >/dev/null 2>&1
    rc=$?
    [ $rc -eq 1 ] && grep -qx -- '--defaultno' "$FAKE_ARGS" && grep -qx -- '--yes-label' "$FAKE_ARGS" && grep -qx -- 'Go' "$FAKE_ARGS"
) || { echo "FAIL: dialog ui_confirm flags/rc" >&2; exit 1; }

# 16. ui_msg produces empty stdout and doesn't block
out=$(
    timeout 5 bash -c 'export PATH="$1" PMXWIZ_UI=dialog PMXWIZ_UI_STDIN=1; source "$2/lib/ui.sh"; ui_msg T X' _ "$FAKE_BIN:$PATH" "$REPO_ROOT" </dev/null 2>/dev/null
)
if [ -n "$out" ]; then
    echo "FAIL: dialog ui_msg stdout not empty (got '$out')" >&2
    exit 1
fi

# 17. Gauge translation
(
    export PATH="$FAKE_BIN:$PATH" PMXWIZ_UI=dialog PMXWIZ_UI_STDIN=1
    _ui_detect
    printf '10\n# Step one\n50\n' | ui_gauge P >/dev/null 2>&1
    grep -qx 'XXX' "$FAKE_ARGS.stdin" && grep -qx '10' "$FAKE_ARGS.stdin" && grep -qx 'Step one' "$FAKE_ARGS.stdin" && grep -qx '50' "$FAKE_ARGS.stdin"
) || { echo "FAIL: dialog ui_gauge translation" >&2; exit 1; }

# 18. \n expansion in ui_msg
(
    export PATH="$FAKE_BIN:$PATH" PMXWIZ_UI=dialog PMXWIZ_UI_STDIN=1
    _ui_detect
    ui_msg T 'a\nb' >/dev/null 2>&1
    grep -qx 'a' "$FAKE_ARGS" && grep -qx 'b' "$FAKE_ARGS"
) || { echo "FAIL: dialog ui_msg newline expansion" >&2; exit 1; }

# --- whiptail backend tests (same fake binary, named whiptail) ---
# 19. Forced whiptail
(
    PATH="$FAKE_BIN:$PATH" PMXWIZ_UI=whiptail _ui_detect
    [ "$UI_BACKEND" = "whiptail" ]
) || { echo "FAIL: forced whiptail detection" >&2; exit 1; }

# 20. Forced whiptail but missing -> plain + warning
(
    EMPTY_DIR=$(mktemp -d)
    trap 'rm -rf "$EMPTY_DIR"' EXIT
    warn=$(PATH="$EMPTY_DIR" PMXWIZ_UI=whiptail _ui_detect 2>&1)
    PATH="$EMPTY_DIR" PMXWIZ_UI=whiptail _ui_detect 2>/dev/null
    [ "$UI_BACKEND" = "plain" ] && [ -n "$warn" ]
) || { echo "FAIL: missing forced whiptail fallback" >&2; exit 1; }

# 21. Auto: whiptail beats dialog; dialog alone is picked
(
    unset PMXWIZ_UI
    PATH="$FAKE_BIN" _ui_detect
    [ "$UI_BACKEND" = "whiptail" ]
    PATH="$FAKE_DLG" _ui_detect
    [ "$UI_BACKEND" = "dialog" ]
) || { echo "FAIL: auto detection whiptail/dialog order" >&2; exit 1; }

# 22. whiptail ui_confirm uses --yes-button, not --yes-label
(
    export PATH="$FAKE_BIN:$PATH" PMXWIZ_UI=whiptail PMXWIZ_UI_STDIN=1
    _ui_detect
    FAKE_RC=1 ui_confirm --default-no --yes Go T X >/dev/null 2>&1
    rc=$?
    [ $rc -eq 1 ] && [ "$(cat "$FAKE_ARGS.bin")" = whiptail ] && grep -qx -- '--yes-button' "$FAKE_ARGS" && grep -qx -- 'Go' "$FAKE_ARGS" \
        && grep -qx -- '--defaultno' "$FAKE_ARGS" && ! grep -qx -- '--yes-label' "$FAKE_ARGS"
) || { echo "FAIL: whiptail ui_confirm flags/rc" >&2; exit 1; }

# 23. whiptail ui_password: no --insecure
(
    export PATH="$FAKE_BIN:$PATH" PMXWIZ_UI=whiptail PMXWIZ_UI_STDIN=1 FAKE_OUT=s3cret
    _ui_detect
    out=$(ui_password T X 2>/dev/null)
    [ "$out" = "s3cret" ] && [ "$(cat "$FAKE_ARGS.bin")" = whiptail ] && grep -qx -- '--passwordbox' "$FAKE_ARGS" && ! grep -qx -- '--insecure' "$FAKE_ARGS"
) || { echo "FAIL: whiptail ui_password" >&2; exit 1; }

# 24. whiptail ui_file uses the plain prompt (no binary call)
(
    export PATH="$FAKE_BIN:$PATH" PMXWIZ_UI=whiptail PMXWIZ_UI_STDIN=1
    _ui_detect
    rm -f "$FAKE_ARGS"
    out=$(printf '/tmp/x\n' | ui_file T /tmp 2>/dev/null)
    [ "$out" = "/tmp/x" ] && [ ! -e "$FAKE_ARGS" ]
) || { echo "FAIL: whiptail ui_file plain fallback" >&2; exit 1; }

# 25. whiptail ui_pager: rc 0 on ESC; args checked only when a tty exists
(
    export PATH="$FAKE_BIN:$PATH" PMXWIZ_UI=whiptail PMXWIZ_UI_STDIN=1
    _ui_detect
    pf=$(mktemp); echo hi >"$pf"
    rm -f "$FAKE_ARGS"
    FAKE_RC=255 ui_pager T "$pf" >/dev/null 2>&1
    rc=$?
    rm -f "$pf"
    [ $rc -eq 0 ]
    if [ -r /dev/tty ] || [ -t 1 ]; then
        grep -qx -- '--textbox' "$FAKE_ARGS" && grep -qx -- '--scrolltext' "$FAKE_ARGS"
    fi
) || { echo "FAIL: whiptail ui_pager" >&2; exit 1; }

# 26. whiptail gauge translation
(
    export PATH="$FAKE_BIN:$PATH" PMXWIZ_UI=whiptail PMXWIZ_UI_STDIN=1
    _ui_detect
    rm -f "$FAKE_ARGS" "$FAKE_ARGS.stdin"
    printf '10\n# Step one\n50\n' | ui_gauge P >/dev/null 2>&1
    [ "$(cat "$FAKE_ARGS.bin")" = whiptail ] && grep -qx -- '--gauge' "$FAKE_ARGS" && grep -qx 'XXX' "$FAKE_ARGS.stdin" && grep -qx '10' "$FAKE_ARGS.stdin" && grep -qx 'Step one' "$FAKE_ARGS.stdin" && grep -qx '50' "$FAKE_ARGS.stdin"
) || { echo "FAIL: whiptail ui_gauge translation" >&2; exit 1; }

# 27. Saved choice is used when PMXWIZ_UI is unset; env/--tui overrides it
(
    export PATH="$FAKE_BIN:$PATH"
    unset PMXWIZ_UI
    ui_save_backend whiptail
    _ui_detect; [ "$UI_BACKEND" = whiptail ]
    PMXWIZ_UI=dialog _ui_detect; [ "$UI_BACKEND" = dialog ]
    rm -f "$PMXWIZ_UI_PREF_FILE"
    _ui_detect; [ "$UI_BACKEND" = whiptail ]   # nothing saved → whiptail
) || { echo "FAIL: saved UI preference" >&2; exit 1; }

# 28. whiptail gets the readable palette unless the user set NEWT_COLORS
(
    export PATH="$FAKE_BIN:$PATH" PMXWIZ_UI=whiptail PMXWIZ_UI_STDIN=1
    unset NEWT_COLORS
    _ui_detect
    ui_msg T hi >/dev/null 2>&1
    grep -q 'root=lightgray,black' "$FAKE_ARGS.newt"
    NEWT_COLORS='root=red,red'; ui_msg T hi >/dev/null 2>&1
    [ "$(cat "$FAKE_ARGS.newt")" = 'root=red,red' ]
) || { echo "FAIL: whiptail NEWT_COLORS" >&2; exit 1; }

# 30. dialog gets the theme file unless the user has DIALOGRC or ~/.dialogrc
(
    export PATH="$FAKE_BIN:$PATH" PMXWIZ_UI=dialog PMXWIZ_UI_STDIN=1 HOME="$PREF_DIR"
    unset DIALOGRC
    _ui_detect
    ui_msg T hi >/dev/null 2>&1
    [ "$(cat "$FAKE_ARGS.drc")" = "$PREF_DIR/dialogrc-dark" ] && grep -q 'screen_color = (WHITE,BLACK,ON)' "$PREF_DIR/dialogrc-dark"
    unset DIALOGRC; touch "$HOME/.dialogrc"; ui_msg T hi >/dev/null 2>&1
    [ -z "$(cat "$FAKE_ARGS.drc")" ]
) || { echo "FAIL: dialog DIALOGRC theme" >&2; exit 1; }

# 31. light theme: whiptail palette + dialog light file; --theme in parser and help
(
    export PATH="$FAKE_BIN:$PATH" PMXWIZ_UI_STDIN=1 HOME="$PREF_DIR" PMXWIZ_THEME=light
    unset NEWT_COLORS DIALOGRC; rm -f "$HOME/.dialogrc"
    PMXWIZ_UI=whiptail _ui_detect; ui_msg T hi >/dev/null 2>&1
    grep -q 'root=black,lightgray' "$FAKE_ARGS.newt"
    PMXWIZ_UI=dialog _ui_detect; ui_msg T hi >/dev/null 2>&1
    [ "$(cat "$FAKE_ARGS.drc")" = "$PREF_DIR/dialogrc-light" ] && grep -q 'screen_color = (BLACK,WHITE,OFF)' "$PREF_DIR/dialogrc-light"
    # switching back to dark in-session replaces our own exports
    PMXWIZ_THEME=dark; ui_msg T hi >/dev/null 2>&1
    [ "$(cat "$FAKE_ARGS.drc")" = "$PREF_DIR/dialogrc-dark" ]
    unset PMXWIZ_THEME; ui_save_theme light; [ "$(_ui_theme)" = light ]
) || { echo "FAIL: light theme" >&2; exit 1; }
grep -q -- '--theme)' "$REPO_ROOT/lib/config.sh" && grep -q -- '--theme <dark|light>' "$REPO_ROOT/lib/cli.sh" \
    || { echo "FAIL: --theme flag/help" >&2; exit 1; }

# 29. --tui is parsed (and --ui kept as alias); both are in --help
grep -q -- '--tui|--ui)' "$REPO_ROOT/lib/config.sh" && grep -q -- '--tui <' "$REPO_ROOT/lib/cli.sh" \
    || { echo "FAIL: --tui flag/help" >&2; exit 1; }

# 32. Wizard SSH key guard: file load validates via validate_ssh_public_key and load_config clears private keys
grep -q 'validate_ssh_public_key' "$REPO_ROOT/lib/wizard.sh" \
    || { echo "FAIL: lib/wizard.sh should validate SSH keys with validate_ssh_public_key" >&2; exit 1; }
(
    set +u
    export HOME="$PREF_DIR"
    # shellcheck source=/dev/null
    source "$REPO_ROOT/lib/logging.sh"
    # shellcheck source=/dev/null
    source "$REPO_ROOT/lib/utils.sh"
    # shellcheck source=/dev/null
    source "$REPO_ROOT/lib/config.sh"
    # shellcheck source=/dev/null
    source "$REPO_ROOT/lib/constants.sh"
    LOG_FILE="$PREF_DIR/test.log"
    ui_msg() { :; }
    CONFIG_FILE="$PREF_DIR/vm-config.conf"
    printf -- 'SSH_KEY="-----BEGIN OPENSSH PRIVATE KEY-----\nDUMMY"\n' >"$CONFIG_FILE"
    load_config >/dev/null 2>&1
    [ -z "$SSH_KEY" ]
) || { echo "FAIL: load_config did not clear private SSH_KEY" >&2; exit 1; }

# C1. list_managed_vms writes pager output (temp file is created inside the function)
(
    set +u
    export HOME="$PREF_DIR" PATH="$FAKE_BIN:$PATH" PMXWIZ_UI=plain PMXWIZ_UI_STDIN=1
    for lib in logging utils config proxmox network cloudinit vm wizard constants; do
        # shellcheck source=/dev/null
        source "$REPO_ROOT/lib/$lib.sh"
    done
    LOG_FILE="$PREF_DIR/test.log"
    AUTH_METHOD=token
    cluster_mode=false
    PROXMOX_NODE=pve-node-a
    PROXMOX_HOST=pve.invalid
    fetch_vm_list_with_progress() { printf '100 testhost running 1024 2147483648 qemu pve-node-a\n'; }
    ui_gauge() { cat >/dev/null; echo; }
    ui_pager() { cat "$2"; }
    ui_msg() { :; }
    out=$(list_managed_vms)
    printf '%s\n' "$out" | grep -q testhost
) || { echo "FAIL: list_managed_vms did not write VM list output" >&2; exit 1; }

# C2. Review screen: menu tags 2-8 map to wizard steps 1-7 (4=Network, 5=Storage)
(
    set +u
    export HOME="$PREF_DIR"
    for lib in logging utils config proxmox network cloudinit vm wizard constants; do
        # shellcheck source=/dev/null
        source "$REPO_ROOT/lib/$lib.sh"
    done
    LOG_FILE="$PREF_DIR/test.log"
    push_navigation_history() { :; }
    pop_navigation_history() { :; }
    ui_msg() { :; }
    VMID=100 VMNAME=rev ARCH=amd64 RAM=2048 CPUCORES=2 DISK_SIZE=20 BRIDGE=vmbr0
    STORAGE=local-zfs VMCLOUDINITURL=https://example.invalid/img FORCE_DOWNLOAD=false
    USERNAME=sysadmin PASSWORD_HASH="" SSH_KEY="" PACKAGES_URL="" AUTO_START_VM=true VMMAC=""
    fail=0
    for pair in 2:1 3:2 4:3 5:4 6:5 7:6 8:7; do
        tag=${pair%%:*}
        want=${pair##*:}
        ui_menu() { echo "$tag"; }
        unset WIZARD_NAV_FILE
        review_configuration >/dev/null 2>&1 || true
        [ -n "${WIZARD_NAV_FILE:-}" ] && [ -f "$WIZARD_NAV_FILE" ] || { echo "no nav file for tag $tag" >&2; fail=1; continue; }
        got=$(cat "$WIZARD_NAV_FILE")
        rm -f "$WIZARD_NAV_FILE"
        [ "$got" = "$tag" ] || { echo "nav wrote '$got' want '$tag'" >&2; fail=1; }
        case $got in
            2) step=1 ;; 3) step=2 ;; 4) step=3 ;; 5) step=4 ;;
            6) step=5 ;; 7) step=6 ;; 8) step=7 ;; *) step=x ;;
        esac
        [ "$step" = "$want" ] || { echo "tag $tag mapped to $step want $want" >&2; fail=1; }
    done
    grep -q 'Modify Network Settings (Step 3)' "$REPO_ROOT/lib/wizard.sh" \
        && grep -q 'Modify Storage Settings (Step 4)' "$REPO_ROOT/lib/wizard.sh" \
        || { echo "review menu labels do not match the wizard step order" >&2; fail=1; }
    [ "$fail" -eq 0 ]
) || { echo "FAIL: review screen step mapping" >&2; exit 1; }

# C3. Batch rejects a duplicate static IP before creating anything
(
    set +u
    export HOME="$PREF_DIR"
    for lib in logging utils config proxmox network cloudinit vm wizard constants; do
        # shellcheck source=/dev/null
        source "$REPO_ROOT/lib/$lib.sh"
    done
    LOG_FILE="$PREF_DIR/test.log"
    ui_msg() { printf '%s\n' "$2" >&2; }
    batch_reject_duplicate_ips 192.168.1.50 192.168.1.51 192.168.1.52
    [ $? -eq 0 ] || exit 1
    if batch_reject_duplicate_ips 192.168.1.50 192.168.1.50 192.168.1.51; then
        echo "duplicate IPs were accepted" >&2
        exit 1
    fi
) || { echo "FAIL: batch_reject_duplicate_ips" >&2; exit 1; }

echo "ui-selftest: all checks passed"
