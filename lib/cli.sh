# shellcheck shell=bash
# lib/cli.sh — CLI dispatch, help, mode validation. Sourced by pmx-wizard.sh; not executable on its own.
# Show help information
show_help() {
    printf 'PMX Wizard v%s for Proxmox\n\n' "$PMXWIZ_VERSION"
    cat << 'EOF'
USAGE:
    ./pmx-wizard.sh [OPTIONS]

MODES:
    Interactive Mode (default):
        Run without arguments to launch the interactive wizard

    CLI Mode (non-interactive):
        Provide VM configuration arguments for automated execution
        Example: --vmid 100 --vmname myvm --ram 4096 --cpucores 2 ...

OPTIONS:
    Mode Control:
        --version                    Print version and exit
        --check-update               Check GitHub for the latest release and exit
        --non-interactive            Run in CLI mode (no interactive prompts)
        --batch                      Batch mode (non-interactive deployment with templates)
                                     Equivalent to --non-interactive, optimized for template-based deployment
        --quiet                      Minimal output
        --verbose                    Verbose output
        -w, --wizard                 Force interactive wizard mode
        --tui <gum|dialog|whiptail|plain|auto>
                                     Wizard UI for this run (env PMXWIZ_UI). Without it, the choice
                                     saved via main menu → Wizard UI is used, else auto
                                     (whiptail, dialog, gum, plain). --ui is an old alias
        --theme <dark|light>         Colours for dialog/whiptail for this run (env PMXWIZ_THEME); without
                                     it the theme saved via main menu → Wizard UI is used, else dark
        --delete-only                Delete VM mode (requires --vmid, skips creation)
        --discover                   List what this identity can use to create a VM: node, storages,
                                     bridges, pool, creatable free VMIDs, images, cloud-init templates
                                     (read-only; add --json for a machine-readable object)
        --vm-info                    Show a VM's status, config and guest-agent IPs (requires --vmid;
                                     read-only; add --json for a machine-readable object)
        --dry-run                    Generate cloud-init files and print planned commands; no Proxmox access
        --json                       CLI only: print JSON result object on stdout; all other output to stderr

    VM Configuration:
        -i, --vmid <id>              VM ID (required for CLI mode)
        -n, --name, --vmname <name>  VM name (required for CLI mode)
        -r, --ram <mb>               RAM in MB (default: 2048)
        -p, --cpucores, --cores <n>  CPU cores (default: 2)
        -s, --storage <name>         Storage name (default: local-zfs)
        -d, --disk-size <gb>         Disk size in GB (default: 20)
        -a, --arch <arch>            Architecture: amd64, arm64 (default: amd64)

    Network Configuration:
        -b, --bridge <name>          Network bridge (default: vmbr0)
        -m, --mac <address>          MAC address (optional)
        --vlan <id>                  VLAN ID (optional; requires --vlan-mode)
        --vlan-mode <host|guest>     host: Proxmox tags net0 (bridge must be VLAN-aware; not for SDN VNets)
                                     guest: netplan vlan<id> sub-interface in the VM (bridge is a trunk)
        --network-type <type>        Network type: dhcp or static
        --dns-search <domain>        DNS search domain
        --mtu <size>                 MTU size (default: 1500)

    IPv4 Configuration:
        --ipv4-address <ip>          Static IPv4 address
        --ipv4-gateway <ip>          IPv4 gateway address
        --ipv4-prefix <length>       IPv4 prefix length (e.g., 24 for /24, default: 24)
        --ipv4-dns <dns1,dns2>       IPv4 DNS servers (comma-separated)

    IPv6 Configuration:
        --ipv6-address <ip>          Static IPv6 address (e.g., 2001:db8::1)
        --ipv6-prefix <length>       IPv6 prefix length (default: 64)
        --ipv6-gateway <ip>          IPv6 gateway address
        --ipv6-dns <dns1,dns2>       IPv6 DNS servers (comma-separated)

    Network Template Configuration:
        --network-template-type <type>   Template type: simple or advanced
        --network-template-name <name>   Template name (e.g., kubernetes-node)

        Note: When using advanced templates, use the IPv4/IPv6 parameters above
              to substitute placeholders in the template:
              ${IPV4_ADDRESS}, ${IPV4_PREFIX}, ${IPV4_GATEWAY}
              ${IPV6_ADDRESS}, ${IPV6_PREFIX}, ${IPV6_GATEWAY}

    User Configuration:
        -u, --username <name>        Username (default: user_name)
        --password-file <path>       Read plaintext password from file (first line), hashed locally with mkpasswd
        --password-hash '<hash>'     Password hash (use mkpasswd -m sha-512)
        --ssh-key <key>              SSH public key
        --ssh-key-file <path>        Path to SSH public key file
                                     NOTE: At least one authentication method required
                                           (password-file, password-hash, or ssh-key/ssh-key-file)
                                           If neither is given and stdin is a TTY, prompts for hidden password

    Cloud-Init Configuration:
        -c, --cloudimage, --cloud-image <url>
                                     Cloud image URL
        --image-id <id>              Image catalog ID (e.g., ubuntu-noble-amd64)
                                     NOTE: --image-id takes precedence over --cloudimage
        --cloudinit-template <name>  Cloud-init template name
        --set PMX_NAME=value         Fill ${PMX_NAME} in the cloud-init template (repeatable;
                                     exported PMX_* env vars work too; never saved to profiles)
        -U, --packages-url <url>     Package repository URL
        --cicustom [storage]         Deliver cloud-init via Proxmox snippets (default: local)
                                     instead of an ISO image; the API cannot upload snippets, so
                                     this needs a run on the node, --cicustom-local-path or
                                     --allow-ssh; storage needs 'snippets' content enabled
        --cicustom-local-path <dir>  Client-side mount of the --cicustom storage root (files go
                                     to <dir>/snippets/; env CICUSTOM_LOCAL_PATH)
        --allow-ssh                  Opt in to SSH for --cicustom snippet placement only
                                     (env ALLOW_SSH=1)

    Template Configuration:
        --template <name>            Load VM template
                                     NOTE: Template must include authentication
                                           (password-hash or ssh-key)
        --save-template <name>       Save configuration as template

    Execution Configuration:
        --execution-mode <mode>      Ignored (kept for saved configs); pvesh on a PVE node, else the API
        --node <name>                Target Proxmox node
        --pool <name>                Add the new VM to this resource pool (default: PROXMOX_POOL)
        -f, --force-download         Force download cloud image
        --auto-start                 Start VM after creation
        --no-start                   Don't start VM after creation

    Debug Options:
        --debug                      Enable console debug output
        --debug-file                 Enable file debug output (quiet console)
        --debug-all                  Enable both console and file debug
        --debug-status               Show current debug configuration

    Help:
        -h, --help                   Show this help message

AVAILABLE IMAGE IDs (for --image-id parameter):
    Ubuntu LTS:
        ubuntu-noble-amd64           Ubuntu 24.04 LTS (Noble) - AMD64
        ubuntu-noble-arm64           Ubuntu 24.04 LTS (Noble) - ARM64
        ubuntu-jammy-amd64           Ubuntu 22.04 LTS (Jammy) - AMD64
        ubuntu-jammy-arm64           Ubuntu 22.04 LTS (Jammy) - ARM64
        ubuntu-focal-amd64           Ubuntu 20.04 LTS (Focal) - AMD64

    Debian:
        debian-12-amd64              Debian 12 (Bookworm) - AMD64
        debian-12-arm64              Debian 12 (Bookworm) - ARM64
        debian-11-amd64              Debian 11 (Bullseye) - AMD64

    Rocky Linux:
        rocky-9-amd64                Rocky Linux 9 - AMD64
        rocky-9-arm64                Rocky Linux 9 - ARM64
        rocky-8-amd64                Rocky Linux 8 - AMD64

    Others:
        fedora-39-amd64              Fedora 39 - AMD64
        alpine-3.19-amd64            Alpine Linux 3.19 - AMD64

    View full catalog: cat ~/.config/pmx-wizard/image-catalog.txt

REQUIRED PARAMETERS FOR CLI MODE:
    Minimum required:
        --vmid <id>                  VM ID number
        --vmname <name>              VM name
        --ssh-key-file <path>        SSH public key file (or --password-hash)

    Parameters with defaults (optional):
        --ram <mb>                   Default: 2048
        --cpucores <n>               Default: 2
        --storage <name>             Default: local-zfs
        --disk-size <gb>             Default: 20
        --bridge <name>              Default: vmbr0
        --arch <arch>                Default: amd64
        --username <name>            Default: user_name
        --cloudimage <url>           Default: Ubuntu Noble amd64

EXAMPLES:
    # Interactive wizard (default)
    ./pmx-wizard.sh

    # Minimal working example (uses defaults for most parameters)
    ./pmx-wizard.sh --vmid 100 --vmname test --ssh-key-file ~/.ssh/id_rsa.pub

    # Create VM with specific OS from catalog (recommended method)
    ./pmx-wizard.sh \
        --vmid 101 --vmname ubuntu-jammy \
        --image-id ubuntu-jammy-amd64 \
        --ssh-key-file ~/.ssh/id_rsa.pub

    # Create VM with Debian 12
    ./pmx-wizard.sh \
        --vmid 102 --vmname debian-server \
        --image-id debian-12-amd64 \
        --ram 4096 --cpucores 2 \
        --ssh-key-file ~/.ssh/id_rsa.pub

    # Create VM with Rocky Linux for enterprise
    ./pmx-wizard.sh \
        --vmid 103 --vmname rocky-server \
        --image-id rocky-9-amd64 \
        --ram 8192 --cpucores 4 \
        --ssh-key-file ~/.ssh/id_rsa.pub

    # Create VM with ARM64 image for Raspberry Pi
    ./pmx-wizard.sh \
        --vmid 104 --vmname rpi-node \
        --image-id ubuntu-noble-arm64 \
        --node rpi-cluster-01 \
        --ssh-key-file ~/.ssh/id_rsa.pub

    # Create VM with common parameters
    ./pmx-wizard.sh \
        --vmid 100 --vmname web01 \
        --ram 4096 --cpucores 2 \
        --ssh-key-file ~/.ssh/id_rsa.pub \
        --auto-start

    # Create VM with full configuration
    ./pmx-wizard.sh \
        --vmid 100 --vmname web01 \
        --ram 4096 --cpucores 2 \
        --storage local-lvm --disk-size 20 \
        --bridge vmbr0 --network-type dhcp \
        --username admin \
        --ssh-key-file ~/.ssh/id_rsa.pub \
        --auto-start

    # Create VM with static IPv4 (new prefix format)
    ./pmx-wizard.sh \
        --vmid 101 --vmname db01 \
        --ram 8192 --cpucores 4 \
        --network-type static \
        --ipv4-address 192.168.1.100 \
        --ipv4-prefix 24 \
        --ipv4-gateway 192.168.1.1 \
        --ipv4-dns 8.8.8.8,8.8.4.4 \
        --ssh-key-file ~/.ssh/id_rsa.pub

    # Create VM with dual-stack (IPv4 + IPv6)
    ./pmx-wizard.sh \
        --vmid 102 --vmname web01 \
        --network-type static \
        --ipv4-address 192.168.1.100 \
        --ipv4-prefix 24 \
        --ipv4-gateway 192.168.1.1 \
        --ipv6-address 2001:db8::1 \
        --ipv6-prefix 64 \
        --ipv6-gateway 2001:db8::ffff \
        --ipv6-dns 2001:4860:4860::8888,2001:4860:4860::8844 \
        --ssh-key-file ~/.ssh/id_rsa.pub

    # Create VM with IPv6-only
    ./pmx-wizard.sh \
        --vmid 103 --vmname ipv6-only \
        --ipv6-address 2001:db8::10 \
        --ipv6-prefix 64 \
        --ipv6-gateway 2001:db8::1 \
        --ssh-key-file ~/.ssh/id_rsa.pub

    # Create VM with password authentication
    ./pmx-wizard.sh \
        --vmid 104 --vmname secure01 \
        --ram 4096 --cpucores 2 \
        --password-hash '$6$rounds=4096$saltsalt$...' \
        --auto-start

    # Create VM from template (template must include authentication)
    ./pmx-wizard.sh --template my-web-server --vmid 105

    # Create VM with cloud-init template
    ./pmx-wizard.sh \
        --vmid 106 --vmname app01 \
        --cloudinit-template web-server \
        --ram 4096 --cpucores 2 \
        --ssh-key-file ~/.ssh/id_rsa.pub

    # Create VM with advanced network template
    ./pmx-wizard.sh \
        --vmid 107 --vmname k8s-node-01 \
        --network-template-type advanced \
        --network-template-name kubernetes-node \
        --ipv4-address 10.0.0.50 \
        --ipv4-prefix 24 \
        --ipv4-gateway 10.0.0.1 \
        --ram 4096 --cpucores 2 \
        --ssh-key-file ~/.ssh/id_rsa.pub

    # Create VM with simple network template
    ./pmx-wizard.sh \
        --vmid 108 --vmname web-server-01 \
        --network-template-type simple \
        --network-template-name datacenter-static \
        --ram 2048 --cpucores 1 \
        --ssh-key-file ~/.ssh/id_rsa.pub

    # Delete VM only (no creation)
    ./pmx-wizard.sh --delete-only --vmid 100

    # Show a VM's status and IP addresses (guest agent), as JSON
    ./pmx-wizard.sh --vm-info --vmid 100 --json

    # Batch deployment from template (template must include authentication)
    ./pmx-wizard.sh --batch --template web-server --vmid 200 --node pve1

    # Batch deployment with overrides
    ./pmx-wizard.sh --batch --template web-server --vmid 201 --vmname custom-web-01 --ram 4096

DEBUG FILES:
    Debug files are stored in ./debug_logs/ with timestamps
    Old debug files are automatically cleaned up (keeps last 10)

For more information, see the documentation in docs/guides/

EOF
}

# validate_mode_flags: called in main() right after detect_output_mode
validate_mode_flags() {
    if [ "$SHOW_VERSION" = true ]; then
        if [ "$JSON_OUTPUT" = true ]; then
            printf '{"version":"%s"}\n' "$PMXWIZ_VERSION" >&3   # --json: fd 1 is stderr, see main()
        else
            printf 'pmx-wizard %s\n' "$PMXWIZ_VERSION"
        fi
        exit 0
    fi
    if [ "$CHECK_UPDATE" = true ]; then
        if [ "$JSON_OUTPUT" = true ]; then
            check_for_updates true >&3 || exit 1
        else
            check_for_updates false || exit 1
        fi
        exit 0
    fi
    if [ "$OUTPUT_MODE" = "wizard" ] && { [ "$DRY_RUN" = true ] || [ "$JSON_OUTPUT" = true ]; }; then
        error_log "--dry-run/--json require CLI mode (pass at least --vmid and --vmname)"
        exit 1
    fi
    if [ "$DELETE_ONLY_MODE" = true ] && { [ "$DRY_RUN" = true ] || [ "$JSON_OUTPUT" = true ]; }; then
        error_log "--dry-run/--json are not supported with --delete-only"
        exit 1
    fi
    if [ "$DISCOVER_MODE" = true ] && { [ "$DRY_RUN" = true ] || [ "$DELETE_ONLY_MODE" = true ]; }; then
        error_log "--discover cannot be combined with --dry-run or --delete-only"
        exit 1
    fi
    if [ "$INFO_MODE" = true ] && { [ "$DRY_RUN" = true ] || [ "$DELETE_ONLY_MODE" = true ]; }; then
        error_log "--vm-info cannot be combined with --dry-run or --delete-only"
        exit 1
    fi
}

# emit_json_result: print JSON result object to fd 3 (original stdout)
emit_json_result() {
    local status="$1"
    jq -n \
        --arg status "$status" --argjson vmid "$VMID" --arg vmname "$VMNAME" --arg node "$TARGET_NODE" \
        --argjson cores "$CPUCORES" --argjson ram "$RAM" --arg disk "$DISK_SIZE" \
        --arg storage "$STORAGE" --arg bridge "$BRIDGE" --arg vlan "$VLAN_TAG" --arg vmode "$(vlan_mode_effective)" \
        --arg ntype "$NETWORK_TYPE" --arg ip4 "$IPV4_ADDRESS" --arg p4 "$IPV4_PREFIX" --arg gw4 "$IPV4_GATEWAY" \
        --arg ip6 "$IPV6_ADDRESS" --arg p6 "$IPV6_PREFIX" --arg gw6 "$IPV6_GATEWAY" \
        --arg cistore "$CICUSTOM_STORAGE" \
        --argjson autostart "$([ "$AUTO_START_VM" = true ] && [ "$NO_START_VM" != true ] && echo true || echo false)" \
        'def n: if . == "" then null else . end;
         {status: $status, vmid: $vmid, vmname: $vmname, node: ($node|n),
          resources: {cores: $cores, ram_mb: $ram, disk_gb: ($disk|tonumber? // $disk),
                      storage: $storage, bridge: $bridge, vlan: ($vlan|n), vlan_mode: ($vmode|n)},
          network: {type: $ntype,
                    ipv4: (if $ip4 == "" then null else {address: $ip4, prefix: ($p4|n), gateway: ($gw4|n)} end),
                    ipv6: (if $ntype == "dhcp" or $ip6 == "" then null
                           else {address: $ip6, prefix: ($p6|n), gateway: ($gw6|n)} end)},
          cloudinit: {mode: (if $cistore == "" then "iso" else "cicustom" end), snippet_storage: ($cistore|n)},
          auto_start: $autostart}' >&3
}

# run_dry_run: generate cloud-init files locally, print them and the API calls a create would make. No Proxmox access.
run_dry_run() {
    if ! validate_number "$VMID" "VMID" || \
       ! validate_number "$RAM" "RAM" || \
       ! validate_number "$CPUCORES" "CPU cores"; then
        return 1
    fi
    local node="${TARGET_NODE:-<auto>}"
    local istore="${IMPORT_STORAGE:-<import-storage>}"
    local name="${VMCLOUDINITURL%%[?#]*}"
    name="${name##*/}"
    [[ "$name" == *.img ]] && name="${name%.img}.qcow2"
    local net0="virtio,bridge=$BRIDGE$(net0_vlan_opt)${VMMAC:+,macaddr=$VMMAC},firewall=1"
    local ci_drive="local:iso/cloud-init-$VMID.iso,media=cdrom"
    [ -n "$CICUSTOM_STORAGE" ] && ci_drive="$STORAGE:cloudinit"
    remove_files_if_exist "user-data.yaml" "network-config.yaml" "meta-data.yaml"
    create_cloud_init_config || return 1
    [ "$QUIET_MODE" != true ] && {
        echo ""; echo "=== DRY RUN (no changes made) — target node: $node ==="
        echo "--- user-data.yaml ---"
        local preview name pval
        preview=$(sed -E "s/^([[:space:]]*passwd:).*/\1 '<redacted>'/" user-data.yaml)
        while IFS= read -r name; do
            [[ "$name" == PMXWIZ_* ]] && continue
            pval="${!name}"
            [[ -n "$pval" ]] || continue
            preview="${preview//"$pval"/<redacted>}"
        done < <(compgen -v PMX_)
        printf '%s\n' "$preview"
        echo "--- network-config.yaml ---"; cat network-config.yaml
        echo "--- API calls that would run (on a PVE node the same calls go through pvesh) ---"
        echo "GET  /cluster/nextid vmid=$VMID  (again right before the first VMID-bound write)"
        echo "POST /nodes/$node/storage/$istore/download-url content=import filename=$name url=$VMCLOUDINITURL"
        echo "     (skipped when $istore:import/$name exists; --force-download deletes it first)"
        if [ -n "$CICUSTOM_STORAGE" ]; then
            echo "# place user-data.yaml      -> $CICUSTOM_STORAGE:snippets/user-$VMID.yaml"
            echo "# place network-config.yaml -> $CICUSTOM_STORAGE:snippets/network-$VMID.yaml"
            echo "#   (the API cannot write snippets: on the node, --cicustom-local-path or --allow-ssh)"
            echo "GET  /nodes/$node/storage/$CICUSTOM_STORAGE/content content=snippets  (verify placement)"
        else
            echo "cloud-localds cloud-init-$VMID.iso user-data.yaml meta-data.yaml --network-config=network-config.yaml"
            echo "POST /nodes/$node/storage/local/upload content=iso filename=cloud-init-$VMID.iso"
        fi
        echo "POST /nodes/$node/qemu vmid=$VMID name=$VMNAME memory=$RAM cores=$CPUCORES cpu=host \\"
        echo "     scsihw=virtio-scsi-pci bios=ovmf agent=1 efidisk0=$STORAGE:1,efitype=4m,pre-enrolled-keys=0 \\"
        echo "     net0=$net0 scsi0=$STORAGE:0,import-from=$istore:import/$name \\"
        echo "     scsi2=$ci_drive${CICUSTOM_STORAGE:+ cicustom=$(cicustom_value "$VMID")} \\"
        echo "     boot=order=scsi0 serial0=socket vga=serial0${PROXMOX_POOL:+ pool=$PROXMOX_POOL}"
        echo "PUT  /nodes/$node/qemu/$VMID/resize disk=scsi0 size=+${DISK_SIZE}G"
        [ "$AUTO_START_VM" = true ] && [ "$NO_START_VM" != true ] && echo "POST /nodes/$node/qemu/$VMID/status/start"
    }
    # ponytail: hand-mirrors create_vm_with_progress and ensure_cloud_image (name rule); update them together.
    [ "$JSON_OUTPUT" = true ] && emit_json_result "dry-run"
    return 0
}

# CLI Mode: Non-interactive VM creation
run_cli_mode() {
    # Note: "Running in CLI mode" message is now shown in main() after detect_output_mode()

    # Save CLI parameters before loading template
    # These will be restored after template load to ensure CLI parameters take precedence
    local CLI_VMID="$VMID"
    local CLI_VMNAME="$VMNAME"
    local CLI_RAM="$RAM"
    local CLI_CPUCORES="$CPUCORES"
    local CLI_STORAGE="$STORAGE"
    local CLI_DISK_SIZE="$DISK_SIZE"
    local CLI_BRIDGE="$BRIDGE"
    local CLI_ARCH="$ARCH"
    local CLI_VMCLOUDINITURL="$VMCLOUDINITURL"
    local CLI_USERNAME="$USERNAME"
    local CLI_PASSWORD_HASH="$PASSWORD_HASH"
    local CLI_SSH_KEY="$SSH_KEY"
    local CLI_NETWORK_TYPE="$NETWORK_TYPE"
    local CLI_IPV4_ADDRESS="$IPV4_ADDRESS"
    local CLI_IPV4_GATEWAY="$IPV4_GATEWAY"
    local CLI_IPV4_PREFIX="$IPV4_PREFIX"
    local CLI_IPV4_DNS1="$IPV4_DNS1"
    local CLI_IPV4_DNS2="$IPV4_DNS2"
    local CLI_IPV6_ADDRESS="$IPV6_ADDRESS"
    local CLI_IPV6_PREFIX="$IPV6_PREFIX"
    local CLI_IPV6_GATEWAY="$IPV6_GATEWAY"
    local CLI_IPV6_DNS1="$IPV6_DNS1"
    local CLI_IPV6_DNS2="$IPV6_DNS2"
    local CLI_VLAN="$VLAN"
    local CLI_MTU="$MTU"
    local CLI_DNS_SEARCH="$DNS_SEARCH"
    local CLI_VMMAC="$VMMAC"
    local CLI_PACKAGES_URL="$PACKAGES_URL"
    local CLI_CLOUDINIT_TEMPLATE_NAME="$CLOUDINIT_TEMPLATE_NAME"
    local CLI_TARGET_NODE="$TARGET_NODE"
    local CLI_EXECUTION_MODE="$EXECUTION_MODE"
    local CLI_AUTO_START_VM="$AUTO_START_VM"
    local CLI_NO_START_VM="$NO_START_VM"
    local CLI_NETWORK_TEMPLATE_TYPE="$CLI_NETWORK_TEMPLATE_TYPE"
    local CLI_NETWORK_TEMPLATE_NAME="$CLI_NETWORK_TEMPLATE_NAME"
    local CLI_CICUSTOM_STORAGE="$CICUSTOM_STORAGE"

    # Load template if specified
    if [ -n "$LOAD_TEMPLATE" ]; then
        # Writers save <name>.conf; <name>-template.conf kept for files made by older versions
        local template_file="$TEMPLATE_DIR/${LOAD_TEMPLATE}.conf"
        [ -f "$template_file" ] || template_file="$TEMPLATE_DIR/${LOAD_TEMPLATE}-template.conf"
        if [ -f "$template_file" ]; then
            [ "$QUIET_MODE" != true ] && echo "📋 Loading template: $LOAD_TEMPLATE"
            load_kv_config "$template_file" || {
                echo "❌ Error: Failed to load template: $template_file"
                exit 1
            }
            [ "$QUIET_MODE" != true ] && echo "✅ Template loaded successfully"
        else
            echo "❌ Error: Template not found: $template_file"
            exit 1
        fi

        # Restore CLI parameters (CLI takes precedence over template)
        [ -n "$CLI_VMID" ] && VMID="$CLI_VMID"
        [ -n "$CLI_VMNAME" ] && VMNAME="$CLI_VMNAME"
        [ -n "$CLI_RAM" ] && RAM="$CLI_RAM"
        [ -n "$CLI_CPUCORES" ] && CPUCORES="$CLI_CPUCORES"
        [ -n "$CLI_STORAGE" ] && STORAGE="$CLI_STORAGE"
        [ -n "$CLI_DISK_SIZE" ] && DISK_SIZE="$CLI_DISK_SIZE"
        [ -n "$CLI_BRIDGE" ] && BRIDGE="$CLI_BRIDGE"
        [ -n "$CLI_ARCH" ] && ARCH="$CLI_ARCH"
        [ -n "$CLI_VMCLOUDINITURL" ] && VMCLOUDINITURL="$CLI_VMCLOUDINITURL"
        [ -n "$CLI_USERNAME" ] && USERNAME="$CLI_USERNAME"
        [ -n "$CLI_PASSWORD_HASH" ] && PASSWORD_HASH="$CLI_PASSWORD_HASH"
        [ -n "$CLI_SSH_KEY" ] && SSH_KEY="$CLI_SSH_KEY"
        # NETWORK_TYPE and IPV4_PREFIX have non-empty defaults; restore them only when the flag was given
        # so a static template is not silently rewritten as DHCP /24.
        [ "$CLI_NETWORK_TYPE_SET" = true ] && NETWORK_TYPE="$CLI_NETWORK_TYPE"
        [ -n "$CLI_IPV4_ADDRESS" ] && IPV4_ADDRESS="$CLI_IPV4_ADDRESS"
        [ -n "$CLI_IPV4_GATEWAY" ] && IPV4_GATEWAY="$CLI_IPV4_GATEWAY"
        [ "$CLI_IPV4_PREFIX_SET" = true ] && IPV4_PREFIX="$CLI_IPV4_PREFIX"
        [ -n "$CLI_IPV4_DNS1" ] && IPV4_DNS1="$CLI_IPV4_DNS1"
        [ -n "$CLI_IPV4_DNS2" ] && IPV4_DNS2="$CLI_IPV4_DNS2"
        [ -n "$CLI_IPV6_ADDRESS" ] && IPV6_ADDRESS="$CLI_IPV6_ADDRESS"
        [ -n "$CLI_IPV6_PREFIX" ] && IPV6_PREFIX="$CLI_IPV6_PREFIX"
        [ -n "$CLI_IPV6_GATEWAY" ] && IPV6_GATEWAY="$CLI_IPV6_GATEWAY"
        [ -n "$CLI_IPV6_DNS1" ] && IPV6_DNS1="$CLI_IPV6_DNS1"
        [ -n "$CLI_IPV6_DNS2" ] && IPV6_DNS2="$CLI_IPV6_DNS2"
        [ -n "$CLI_VLAN" ] && VLAN="$CLI_VLAN"
        [ -n "$CLI_MTU" ] && MTU="$CLI_MTU"
        [ -n "$CLI_DNS_SEARCH" ] && DNS_SEARCH="$CLI_DNS_SEARCH"
        [ -n "$CLI_VMMAC" ] && VMMAC="$CLI_VMMAC"
        [ -n "$CLI_PACKAGES_URL" ] && PACKAGES_URL="$CLI_PACKAGES_URL"
        [ -n "$CLI_CLOUDINIT_TEMPLATE_NAME" ] && CLOUDINIT_TEMPLATE_NAME="$CLI_CLOUDINIT_TEMPLATE_NAME"
        [ -n "$CLI_TARGET_NODE" ] && TARGET_NODE="$CLI_TARGET_NODE"
        [ -n "$CLI_EXECUTION_MODE" ] && EXECUTION_MODE="$CLI_EXECUTION_MODE"
        [ -n "$CLI_AUTO_START_VM" ] && AUTO_START_VM="$CLI_AUTO_START_VM"
        [ -n "$CLI_NO_START_VM" ] && NO_START_VM="$CLI_NO_START_VM"
        [ -n "$CLI_NETWORK_TEMPLATE_TYPE" ] && CLI_NETWORK_TEMPLATE_TYPE="$CLI_NETWORK_TEMPLATE_TYPE"
        [ -n "$CLI_NETWORK_TEMPLATE_NAME" ] && CLI_NETWORK_TEMPLATE_NAME="$CLI_NETWORK_TEMPLATE_NAME"
        [ -n "$CLI_CICUSTOM_STORAGE" ] && CICUSTOM_STORAGE="$CLI_CICUSTOM_STORAGE"

        if [[ -n "$SSH_KEY" ]] && ! validate_ssh_public_key "$SSH_KEY"; then
            error_log "SSH key in template is not a public key: $template_file"
            exit 1
        fi

        [ "$QUIET_MODE" != true ] && echo "✅ CLI parameters take precedence over template"
    fi

    # Process --image-id parameter (takes precedence over template and --cloudimage)
    if [ -n "$CLI_IMAGE_ID" ]; then
        [ "$QUIET_MODE" != true ] && echo "🔍 Looking up image from catalog: $CLI_IMAGE_ID"

        # Initialize and load image catalog
        init_image_catalog
        load_image_catalog "$IMAGE_CATALOG_FILE"

        # Get image by ID
        if get_image_by_id "$CLI_IMAGE_ID"; then
            [ "$QUIET_MODE" != true ] && echo "✅ Image found: $SELECTED_IMAGE_NAME"
            [ "$QUIET_MODE" != true ] && echo "   Architecture: $SELECTED_IMAGE_ARCH"
            [ "$QUIET_MODE" != true ] && echo "   URL: $VMCLOUDINITURL"

            # ALWAYS set ARCH from selected image (--image-id takes precedence)
            # This overrides both template and --arch parameter
            ARCH="$SELECTED_IMAGE_ARCH"
            [ "$QUIET_MODE" != true ] && echo "   Setting VM architecture to: $ARCH (from image)"
        else
            echo "❌ Error: Image ID not found in catalog: $CLI_IMAGE_ID"
            echo ""
            echo "Available image IDs:"
            if [ -f "$IMAGE_CATALOG_FILE" ]; then
                grep -v '^#' "$IMAGE_CATALOG_FILE" | grep -v '^$' | cut -d'|' -f1 | sed 's/^/   - /'
            fi
            exit 1
        fi
    fi

    # Apply defaults for missing values
    apply_defaults

    # Process network template CLI parameters (if provided)
    process_network_template_cli

    # Validate required parameters
    if [ -z "$VMID" ] || [ -z "$VMNAME" ]; then
        echo "❌ Error: Missing required parameters"
        echo "   Required: --vmid and --vmname"
        echo "   Use --help for usage information"
        exit 1
    fi

    # Prompt for password if needed and on interactive TTY
    if [ -z "$PASSWORD_HASH" ] && [ -z "$SSH_KEY" ] && [ -t 0 ] \
       && [ "$NON_INTERACTIVE" != true ] && [ "$BATCH_MODE" != true ]; then
        prompt_password_hash || exit 1
    fi

    # Detect and select target node early (non-interactive mode)
    if [ "$DRY_RUN" != true ]; then
        [ "$QUIET_MODE" != true ] && echo "🔍 Detecting target Proxmox node..."
        if ! detect_and_select_target_node "true"; then
            echo "❌ Error: Failed to detect or select target node"
            exit 1
        fi
        [ "$QUIET_MODE" != true ] && echo "✅ Target node: $TARGET_NODE"

        # Validate architecture compatibility with target node
        if [ -n "$SELECTED_IMAGE_ARCH" ] && [ -n "$TARGET_NODE" ]; then
            local target_node_arch=$(detect_node_architecture "$TARGET_NODE")
            [ "$QUIET_MODE" != true ] && echo "🔍 Checking architecture compatibility..."
            [ "$QUIET_MODE" != true ] && echo "   Image architecture: $SELECTED_IMAGE_ARCH"
            [ "$QUIET_MODE" != true ] && echo "   Node architecture: $target_node_arch"

            if ! check_architecture_compatibility "$SELECTED_IMAGE_ARCH" "$target_node_arch"; then
                # R6-3: "unknown" after a refused status read (token without Sys.Audit -> HTTP 403) is not a
                # mismatch. detect_node_architecture's failed GET is the last logged error at this point.
                # ponytail: matches the logged reason, not the HTTP code; return the status from
                # detect_node_architecture if another error ever gets logged in between
                local status_error
                status_error=$(proxmox_last_error)
                if [ "$target_node_arch" = "unknown" ] \
                        && [[ "$status_error" == "API GET /nodes/$TARGET_NODE/status"* ]]; then
                    echo ""
                    echo "❌ Error: cannot check the architecture of node $TARGET_NODE: $status_error"
                    echo "   With an API token this usually means Sys.Audit is missing on /nodes/$TARGET_NODE"
                    echo "   (docs/SETUP/LLM_ACCESS.md, section 4). This is not an image architecture mismatch."
                    exit 1
                fi
                echo ""
                echo "❌ Error: Architecture mismatch!"
                echo "   Image architecture: $SELECTED_IMAGE_ARCH"
                echo "   Node architecture: $target_node_arch"
                echo ""
                echo "💡 Suggestion:"
                if [ "$target_node_arch" = "aarch64" ] || [ "$target_node_arch" = "arm64" ]; then
                    echo "   Use an ARM64 image ID (e.g., ubuntu-noble-arm64)"
                else
                    echo "   Use an AMD64 image ID (e.g., ubuntu-noble-amd64)"
                fi
                echo ""
                echo "Available ${target_node_arch} images:"
                if [ -f "$IMAGE_CATALOG_FILE" ]; then
                    local compatible_arch="$target_node_arch"
                    [ "$target_node_arch" = "aarch64" ] && compatible_arch="arm64"
                    [ "$target_node_arch" = "x86_64" ] && compatible_arch="amd64"
                    grep -v '^#' "$IMAGE_CATALOG_FILE" | grep -v '^$' | \
                        grep "|${compatible_arch}|" | cut -d'|' -f1 | sed 's/^/   - /'
                fi
                exit 1
            fi
            [ "$QUIET_MODE" != true ] && echo "✅ Architecture compatible"
        fi
    fi

    # Set network type default if not specified
    if [ -z "$NETWORK_TYPE" ]; then
        NETWORK_TYPE="dhcp"
    fi

    # --vlan feeds VLAN_TAG (the wizard sets it directly). The mode is never guessed on the CLI:
    #   host  -> net0 tag=<id>, bridge must be VLAN-aware, guest NIC is untagged
    #   guest -> netplan vlan<id> on the guest NIC, bridge passes the tagged frames (trunk)
    if [ -n "$VLAN" ] || [ -n "$VLAN_MODE_ARG" ]; then
        if [ -z "$VLAN" ] || [ -z "$VLAN_MODE_ARG" ]; then
            echo "❌ Error: --vlan and --vlan-mode <host|guest> must be given together"
            exit 1
        fi
        if ! [[ "$VLAN" =~ ^[0-9]+$ ]] || [ "$VLAN" -lt 1 ] || [ "$VLAN" -gt 4094 ]; then
            echo "❌ Error: --vlan must be a number between 1 and 4094 (got '$VLAN')"
            exit 1
        fi
        case "$VLAN_MODE_ARG" in host|guest) ;; *)
            echo "❌ Error: --vlan-mode must be host or guest (got '$VLAN_MODE_ARG')"; exit 1 ;; esac
        VLAN_TAG="$VLAN"
        VLAN_MODE="$VLAN_MODE_ARG"
    fi

    # Load cloud-init template if specified
    if [ -n "$CLOUDINIT_TEMPLATE_NAME" ]; then
        local cloudinit_template_file="$CONFIG_DIR/cloud-init-templates/${CLOUDINIT_TEMPLATE_NAME}.yaml"
        if [ -f "$cloudinit_template_file" ]; then
            [ "$QUIET_MODE" != true ] && echo "☁️  Using cloud-init template: $CLOUDINIT_TEMPLATE_NAME"
            CLOUDINIT_TEMPLATE="$cloudinit_template_file"
            # Fail before touching Proxmox (and in --dry-run) if ${PMX_*} values are missing
            local missing_vars
            missing_vars=$(missing_template_vars "$cloudinit_template_file")
            if [ -n "$missing_vars" ]; then
                echo "❌ Error: template '$CLOUDINIT_TEMPLATE_NAME' needs these variables (unset or containing"
                echo "   quotes/backslashes/newlines):"
                echo "$missing_vars" | sed 's/^/   --set /; s/$/=.../'
                exit 1
            fi
        else
            echo "❌ Error: Cloud-init template not found: $cloudinit_template_file"
            exit 1
        fi
    fi

    # Show configuration summary
    if [ "$QUIET_MODE" != true ]; then
        echo "📋 VM Configuration:"
        echo "   VMID: $VMID"
        echo "   Name: $VMNAME"
        echo "   Target Node: ${TARGET_NODE:-<auto>}"
        echo "   RAM: ${RAM}MB"
        echo "   CPU Cores: $CPUCORES"
        echo "   Storage: $STORAGE"
        echo "   Disk Size: ${DISK_SIZE}GB"
        echo "   Bridge: $BRIDGE"
        echo "   Network: $NETWORK_TYPE"
        if [ "$NETWORK_TYPE" = "static" ]; then
            echo "   IPv4 address: $IPV4_ADDRESS"
            echo "   Gateway: $IPV4_GATEWAY"
            echo "   Prefix: /$IPV4_PREFIX"
            echo "   DNS: $IPV4_DNS1${IPV4_DNS2:+, $IPV4_DNS2}"
        fi
        if [ -n "$VLAN_TAG" ]; then
            echo "   VLAN: $VLAN_TAG ($(vlan_mode_effective) tagging)"
        fi
        echo "   Username: $USERNAME"
        if [ -n "$CLOUDINIT_TEMPLATE" ]; then
            echo "   Cloud-Init Template: $CLOUDINIT_TEMPLATE_NAME"
        fi
        echo ""
    fi

    # Validate configuration
    if ! validate_configuration; then
        echo "❌ Configuration validation failed"
        exit 1
    fi

    # Dry-run execution
    if [ "$DRY_RUN" = true ]; then
        run_dry_run
        exit $?
    fi

    # An SDN VNet already carries its tag; tag=<id> on top would double-tag. Unreadable vnet list = skip check.
    # Guest mode on a VNet is allowed (e.g. a VLAN-aware VNet used as a trunk): an explicit, deliberate choice.
    if [ "$(vlan_mode_effective)" = host ] && proxmox_api_call GET "/cluster/sdn/vnets" 2>/dev/null \
            | jq -e --arg b "$BRIDGE" 'any(.data[]?; .vnet == $b)' >/dev/null 2>&1; then
        echo "❌ Error: --bridge $BRIDGE is an SDN VNet (it carries its own tag); drop --vlan/--vlan-mode host"
        exit 1
    fi

    # Check for VM ID conflicts
    [ "$QUIET_MODE" != true ] && echo "🔍 Checking for VM ID conflicts..."
    if ! vm_conflict_resolution "$VMID" "$VMNAME"; then
        echo "❌ VM ID conflict detected and not resolved"
        exit 1
    fi

    # Create VM
    [ "$QUIET_MODE" != true ] && echo "🚀 Creating VM..."
    if create_vm_with_progress; then
        [ "$QUIET_MODE" != true ] && echo "✅ VM created successfully!"

        # Save as template if requested
        if [ -n "$SAVE_TEMPLATE_NAME" ]; then
            [ "$QUIET_MODE" != true ] && echo "💾 Saving configuration as template: $SAVE_TEMPLATE_NAME"
            save_as_template "$SAVE_TEMPLATE_NAME"
        fi

        # Auto-save configuration
        [ "$QUIET_MODE" != true ] && echo "💾 Saving configuration..."
        save_config "false"  # Silent save

        [ "$JSON_OUTPUT" = true ] && emit_json_result "created"

        # Note: VM start is handled inside create_vm_with_progress() based on AUTO_START_VM
        # No need to start again here to avoid double start

        [ "$QUIET_MODE" != true ] && echo ""
        [ "$QUIET_MODE" != true ] && echo "🎉 VM creation completed!"
        [ "$QUIET_MODE" != true ] && echo "   VMID: $VMID"
        [ "$QUIET_MODE" != true ] && echo "   Name: $VMNAME"
        [ "$QUIET_MODE" != true ] && echo ""

        exit 0
    else
        echo "❌ VM creation failed"
        exit 1
    fi
}

# Validate required parameters
validate_required_params() {
    # Note: PASSWORD_HASH and SSH_KEY are optional, so they are not validated here
    if [ -z "$VMID" ] || [ -z "$VMNAME" ] || [ -z "$VMCLOUDINITURL" ] || [ -z "$RAM" ] || [ -z "$CPUCORES" ] || [ -z "$STORAGE" ] || [ -z "$DISK_SIZE" ] || [ -z "$BRIDGE" ] || [ -z "$USERNAME" ] || [ -z "$ARCH" ]; then
        echo "Error: Missing required arguments."
        show_help
    fi
}

# Delete-only mode: Delete VM without creating a new one
run_delete_only_mode() {
    echo ""
    echo "🗑️  Delete-Only Mode"
    echo "===================="
    echo ""

    # Validate VMID is provided
    if [ -z "$VMID" ]; then
        echo "❌ Error: --vmid is required for delete-only mode"
        echo ""
        echo "Usage: $0 --delete-only --vmid <VM_ID> [--node <NODE>]"
        echo ""
        echo "Examples:"
        echo "  $0 --delete-only --vmid 100"
        echo "  $0 --delete-only --vmid 200 --node pve1"
        exit 1
    fi

    echo "🔍 Checking if VM $VMID exists..."
    echo ""

    # Check if VM exists
    local vm_exists_result
    check_vm_exists "$VMID"
    vm_exists_result=$?

    if [ $vm_exists_result -eq 1 ]; then
        # VM does not exist
        echo "ℹ️  Nothing to delete"
        echo ""
        echo "VM $VMID does not exist on any node in the cluster."
        echo ""
        exit 0
    elif [ $vm_exists_result -eq 2 ]; then
        # Cannot determine
        echo "⚠️  Warning: Cannot determine if VM $VMID exists"
        echo ""
        echo "Proceeding with caution..."
        echo ""
    fi

    # VM exists - get VM details
    local existing_vm_name=$(get_vm_name "$VMID")
    if [ -z "$existing_vm_name" ]; then
        existing_vm_name="Unknown"
    fi

    local vm_node="${VM_FOUND_ON_NODE:-Unknown}"

    echo "✅ VM $VMID found"
    echo ""
    echo "   VM ID: $VMID"
    echo "   VM Name: $existing_vm_name"
    echo "   Node: $vm_node"
    echo ""

    # Require CONFIRM to proceed
    echo "⚠️  WARNING: This action cannot be undone!"
    echo ""
    echo "All data, disks, and configuration will be permanently deleted."
    echo ""
    read -p "To confirm deletion, type CONFIRM in all uppercase: " confirmation
    echo ""

    if [ "$confirmation" != "CONFIRM" ]; then
        echo "❌ Deletion cancelled"
        echo ""
        echo "You must type exactly 'CONFIRM' (all uppercase) to proceed."
        echo "You typed: '$confirmation'"
        echo ""
        exit 1
    fi

    # Confirmed - proceed with deletion
    echo "✅ Confirmation received"
    echo ""
    echo "🗑️  Deleting VM $VMID..."
    echo ""

    if delete_vm "$VMID"; then
        echo ""
        echo "✅ VM $VMID deleted successfully"
        echo ""
        exit 0
    else
        echo ""
        echo "❌ Failed to delete VM $VMID"
        echo ""
        echo "Please check the logs and try again, or delete it in the Proxmox web interface."
        echo ""
        exit 1
    fi
}


# run_vm_info_mode: read-only report of VM $VMID (status, config, guest-agent interfaces) via the
# script's own transport, so callers never handle the token. Human summary, or one JSON object on fd 3
# with --json. Interface data needs the guest agent running and VM.GuestAgent.Audit; without either,
# "interfaces" is null and "agent_error" carries the reason. Exit 0 = VM found, 1 = not found / error.
run_vm_info_mode() {
    local node config status ifaces agent_error=""

    if ! [[ "$VMID" =~ ^[0-9]+$ ]]; then
        error_log "--vm-info requires a numeric --vmid"
        return 1
    fi
    check_vm_exists "$VMID"
    case $? in
        0) node="$VM_FOUND_ON_NODE" ;;
        1) error_log "VM $VMID does not exist"; return 1 ;;
        *) error_log "Cannot locate VM $VMID (no access, or not a qemu VM)"; return 1 ;;
    esac

    config=$(proxmox_api_call GET "/nodes/$node/qemu/$VMID/config" 2>/dev/null) || config='{"data":{}}'
    status=$(proxmox_api_call GET "/nodes/$node/qemu/$VMID/status/current" 2>/dev/null) || status='{"data":{}}'
    # ponytail: one probe, no wait loop; re-run after boot if the agent is not up yet
    if ! ifaces=$(proxmox_api_call GET "/nodes/$node/qemu/$VMID/agent/network-get-interfaces" 2>/dev/null); then
        ifaces='{"data":null}'
        agent_error=$(proxmox_last_error)   # e.g. 403 (no VM.GuestAgent.Audit) or 500 (agent not running)
        agent_error="${agent_error#API GET /nodes/$node/qemu/$VMID/agent/network-get-interfaces failed: }"
    fi

    local info
    info=$(jq -n --argjson vmid "$VMID" --arg node "$node" --arg agent_error "$agent_error" \
        --argjson c "$config" --argjson s "$status" --argjson i "$ifaces" '
        ($i.data.result // null) as $r
        | ($r | if . == null then null else
            [ .[] | select(.name != "lo") | {name, mac: ."hardware-address",
              ipv4: [ (."ip-addresses" // [])[] | select(."ip-address-type" == "ipv4")
                      | "\(."ip-address")/\(.prefix)" ],
              ipv6: [ (."ip-addresses" // [])[] | select(."ip-address-type" == "ipv6")
                      | select(."ip-address" | startswith("fe80") | not) | "\(."ip-address")/\(.prefix)" ] } ]
          end) as $ifs
        | {vmid: $vmid, name: ($c.data.name // null), node: $node,
           status: ($s.data.status // null), uptime_s: ($s.data.uptime // null),
           cores: ($c.data.cores // null), memory_mb: (($c.data.memory // null) | tonumber? // null),
           net0: ($c.data.net0 // null), ipconfig0: ($c.data.ipconfig0 // null),
           ip: (($c.data.net0 // "" | ascii_downcase | capture("=(?<m>[0-9a-f:]{17})").m) as $mac
                | ($ifs // []) | ((map(select(.mac == $mac)) + .) | map(.ipv4[]) | first)
                | if . then sub("/.*"; "") else null end),
           interfaces: $ifs,
           agent_error: (if $agent_error == "" then null else $agent_error end)}') || {
        error_log "Failed to build VM info for $VMID"
        return 1
    }

    if [ "$JSON_OUTPUT" = true ]; then
        echo "$info" >&3
        return 0
    fi
    echo "$info" | jq -r '
        "VM \(.vmid) (\(.name // "?")) on \(.node): \(.status // "unknown")",
        "  cores: \(.cores // "?")  memory: \(.memory_mb // "?") MB  uptime: \(.uptime_s // 0)s",
        "  net0: \(.net0 // "-")",
        "  ipconfig0: \(.ipconfig0 // "-")",
        (if .interfaces then (.interfaces[] | "  \(.name) \(.mac // "")  \((.ipv4 + .ipv6) | join(" "))")
         else "  interfaces: unavailable (\(.agent_error))" end)'
}

# run_discover_mode: read-only inventory of everything a create needs, seen through this identity's ACLs:
# node (+arch), storages with content types, bridges (+VLAN-aware flag), SDN VNets, pool, creatable free VMIDs, image IDs, cloud-init templates.
# Creatable VMIDs: VM.Allocate on /vms/<id> (per-VMID fence) or on the pool/root (any free VMID). Lists the agent
# cannot see are empty, not an error. Human summary, or one JSON object on fd 3 with --json.
run_discover_mode() {
    local node="${TARGET_NODE:-$PROXMOX_NODE}" nodes perms resources storages bridges vnets arch
    local allowed visible ids_json='[]' any_vmid=false id checked=0

    nodes=$(proxmox_api_call GET "/nodes" 2>/dev/null) || { error_log "Cannot list nodes"; return 1; }
    [ -n "$node" ] || node=$(jq -r '[.data[] | select(.status == "online")][0].node // empty' <<< "$nodes")
    [ -n "$node" ] || { error_log "No online node visible to this identity"; return 1; }

    perms=$(proxmox_api_call GET "/access/permissions" 2>/dev/null) || perms='{"data":{}}'
    resources=$(proxmox_api_call GET "/cluster/resources" "type=vm" 2>/dev/null) || resources='{"data":[]}'
    storages=$(proxmox_api_call GET "/nodes/$node/storage" 2>/dev/null) || storages='{"data":[]}'
    bridges=$(proxmox_api_call GET "/nodes/$node/network" "type=any_bridge" 2>/dev/null) || bridges='{"data":[]}'
    # Needs SDN.Audit (PVESDNUser on /sdn/zones); without it, or without SDN, the list is just empty.
    vnets=$(proxmox_api_call GET "/cluster/sdn/vnets" 2>/dev/null) || vnets='{"data":[]}'
    jq -e '.data | type == "array"' <<< "$vnets" >/dev/null 2>&1 || vnets='{"data":[]}'
    arch=$(detect_node_architecture "$node")

    # VM.Allocate on a pool or / means any free VMID; else only the /vms/<id> entries.
    if jq -e '.data | to_entries | any((.key | startswith("/pool/") or . == "/" or . == "/vms")
            and (.value["VM.Allocate"] // 0) == 1)' <<< "$perms" >/dev/null; then
        any_vmid=true
    fi
    allowed=$(jq -r '.data | to_entries[] | select(.key | test("^/vms/[0-9]+$"))
        | select((.value["VM.Allocate"] // 0) == 1) | .key | ltrimstr("/vms/")' <<< "$perms" | sort -n)
    visible=" $(jq -r '[.data[].vmid] | join(" ")' <<< "$resources") "
    # ponytail: probe at most 5 candidates with nextid (a VMID used by a VM we cannot see is not "free")
    for id in $allowed; do
        [[ "$visible" == *" $id "* ]] && continue
        LOG_FILE=/dev/null proxmox_api_call GET "/cluster/nextid" "vmid=$id" >/dev/null 2>&1 \
            && ids_json=$(jq -c --argjson i "$id" '. + [$i]' <<< "$ids_json")
        checked=$((checked + 1)); [ "$checked" -ge 5 ] && break
    done
    if [ "$any_vmid" = true ] && [ "$ids_json" = '[]' ]; then
        id=$(proxmox_api_call GET "/cluster/nextid" 2>/dev/null | jq -r '.data // empty')
        [ -n "$id" ] && ids_json="[$id]"
    fi

    local templates='[]' f desc vars
    for f in "$CONFIG_DIR"/cloud-init-templates/*.yaml; do
        [ -f "$f" ] || continue
        desc=$(sed -n '2s/^# *//p' "$f")
        vars=$(grep -o '\${PMX_[A-Z0-9_]*}' "$f" | tr -d '${}' | sort -u | jq -R . | jq -sc .)
        templates=$(jq -c --arg n "$(basename "$f" .yaml)" --arg d "$desc" --argjson v "$vars" \
            '. + [{name: $n, description: $d, needs_set: $v}]' <<< "$templates")
    done
    local images
    images=$(cat "$IMAGE_CATALOG_FILE" "$CUSTOM_IMAGES_FILE" 2>/dev/null | grep -v '^[[:space:]]*\(#\|$\)' \
        | jq -R 'split("|") | select(length >= 5) | {id: .[0], name: .[1], arch: .[4]}' | jq -sc .)

    local info
    info=$(jq -n --arg node "$node" --arg arch "$arch" --arg pool "${PROXMOX_POOL:-}" \
        --argjson any "$any_vmid" --argjson ids "$ids_json" --argjson nodes "$nodes" --argjson perms "$perms" \
        --argjson res "$resources" --argjson st "$storages" --argjson br "$bridges" --argjson vn "$vnets" \
        --argjson tpl "$templates" --argjson img "$images" '
        ($perms.data) as $p
        | {node: $node, arch: $arch,
           nodes: [$nodes.data[] | {node, status}],
           pool: (if $pool == "" then null else $pool end),
           storages: [$st.data[] | select(.active == 1) | {storage, content: (.content | split(",")),
                      avail_gb: ((.avail // 0) / 1073741824 | floor)}],
           vm_storages: [$st.data[] | select(.active == 1 and (.content | split(",") | index("images")))
                         | .storage],
           import_storages: [$st.data[] | select(.active == 1 and (.content | split(",") | index("import")))
                             | .storage],
           bridges: [$br.data[].iface],
           bridge_details: [$br.data[] | {iface, vlan_aware: ((.bridge_vlan_aware // 0) | tostring == "1"),
                            comment: (.comments // null)}],
           vnets: [$vn.data[] | {name: .vnet, alias: (.alias // null), zone: (.zone // null),
                   tag: (.tag // null)}],
           vmids: {free: $ids, any_free_vmid: $any,
                   allowed_count: ([$p | keys[] | select(test("^/vms/[0-9]+$"))] | length)},
           existing_vms: [$res.data[] | {vmid, name, status}],
           can_read_guest_ips: ([$p[] | .["VM.GuestAgent.Audit"] // 0] | any(. == 1)),
           images: [$img[] | select(.arch == $arch or $arch == "unknown")],
           cloudinit_templates: $tpl,
           username_rule: "lowercase [a-z_][a-z0-9_-]*, not a system name (admin, sudo, docker, root, ...)"}') || {
        error_log "Failed to build discovery output"
        return 1
    }

    if [ "$JSON_OUTPUT" = true ]; then
        echo "$info" >&3
        return 0
    fi
    jq -r '"node: \(.node) (\(.arch))   pool: \(.pool // "-")",
        "vm storage: \(.vm_storages | join(", "))   import storage: \(.import_storages | join(", "))",
        "bridges: \(.bridge_details | map(.iface + (if .vlan_aware then " (vlan-aware)" else "" end)) | join(", "))",
        "sdn vnets: \(.vnets | map(.name + (if .alias then " \"\(.alias)\"" else "" end)
            + " [zone \(.zone // "-")\(if .tag then ", tag \(.tag)" else "" end)]") | join(", "))",
        "free VMIDs you can create: \(.vmids.free | map(tostring) | join(", "))\(if .vmids.any_free_vmid
            then " (any free VMID)" else "" end)",
        "existing VMs: \(.existing_vms | map("\(.vmid) \(.name)") | join(", "))",
        "guest IPs readable: \(.can_read_guest_ips)",
        "images: \(.images | map(.id) | join(", "))",
        "cloud-init templates:", (.cloudinit_templates[] | "  \(.name)  \(.description)\(if .needs_set | length > 0
            then "  [--set \(.needs_set | join(" --set "))]" else "" end)")' <<< "$info"
}
