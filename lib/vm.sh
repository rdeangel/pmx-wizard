# shellcheck shell=bash
# lib/vm.sh — VM lifecycle: create, delete, node ops. Sourced by pmx-wizard.sh; not executable on its own.
# Power operation with retry: retry_vm_operation <start|stop|shutdown|reboot|restart> <vmid> [qemu|lxc] [node]
# API only (both transports go through the wrapper). Each attempt waits for the PVE task, so rc 0 means the task
# finished OK. restart = stop, then start: PVE has no restart endpoint for qemu or lxc. Never sends skiplock (F7).
retry_vm_operation() {
    local operation="$1"
    local vmid="$2"
    local vm_type="${3:-qemu}"
    local vm_node="${4:-$PROXMOX_NODE}"
    local max_attempts=3
    local attempt=1
    local wait_time=2
    local actions action ok

    case "$operation" in
        start|stop|shutdown|reboot) actions="$operation" ;;
        restart) actions="stop start" ;;
        *)
            { error_log "retry_vm_operation: unsupported operation '$operation'"; } 2>/dev/null
            return 1
            ;;
    esac
    if ! [[ "$vmid" =~ ^[0-9]+$ ]] || ! [[ "$vm_type" =~ ^(qemu|lxc)$ ]] \
            || ! [[ "$vm_node" =~ ^[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?$ ]]; then
        { error_log "retry_vm_operation: invalid target '$vm_type' '$vmid' on node '$vm_node'"; } 2>/dev/null
        return 1
    fi
    debug_log "retry_vm_operation: $operation $vm_type $vmid on node $vm_node (AUTH_METHOD=$AUTH_METHOD)"

    while [ $attempt -le $max_attempts ]; do
        ok=true
        for action in $actions; do
            if ! proxmox_api_call_wait POST "/nodes/$vm_node/$vm_type/$vmid/status/$action" >/dev/null 2>&1; then
                ok=false
                debug_log "retry_vm_operation: attempt $attempt: $action failed: $(proxmox_last_error)"
                break
            fi
        done
        if [ "$ok" = true ]; then
            debug_log "retry_vm_operation: $operation succeeded on attempt $attempt"
            return 0
        fi
        if [ $attempt -lt $max_attempts ]; then
            sleep $wait_time
            wait_time=$((wait_time * 2))  # Exponential backoff
        fi
        attempt=$((attempt + 1))
    done

    # stderr-silenced: the only caller runs this inside a dialog gauge; the reason stays in $LOG_FILE.
    { error_log "Failed to $operation $vm_type $vmid on $vm_node after $max_attempts attempts: $(proxmox_last_error)"
    } 2>/dev/null
    return 1
}

# Fetch VM/LXC list with progress indicator
# Returns the VM list via stdout
fetch_vm_list_with_progress() {
    local show_progress="${1:-true}"  # Whether to show progress dialog

    debug_log "=== fetch_vm_list_with_progress: Starting VM Detection ==="
    debug_log "Current environment: AUTH_METHOD=$AUTH_METHOD, PROXMOX_NODE=$PROXMOX_NODE, PROXMOX_HOST=$PROXMOX_HOST"

    # Ensure we have a valid node name for API calls
    ensure_proxmox_node
    debug_log "After ensure_proxmox_node: PROXMOX_NODE=$PROXMOX_NODE"

    local vm_list=""
    local cluster_mode=false
    local nodes_response=""
    local node_count=0

    # Progress tracking
    local progress_file=$(mktemp)
    local vm_count_file=$(mktemp)
    echo "0" > "$vm_count_file"

    # Check if we're in a cluster environment (API in every mode; local mode = pvesh)
    if [ -n "$AUTH_METHOD" ]; then
        if [ "$show_progress" = "true" ]; then
            echo "10" >&2
            echo "# Checking cluster configuration..." >&2
        fi

        nodes_response=$(proxmox_api_call "GET" "/nodes" 2>/dev/null)

        if [ -n "$nodes_response" ] && [ "$nodes_response" != "ERROR" ]; then
            node_count=$(echo "$nodes_response" | jq -r '.data | length' 2>/dev/null || echo "0")

            if [ "$node_count" -gt 1 ]; then
                cluster_mode=true
                debug_log "Detected cluster environment with $node_count nodes"
            fi
        fi
    fi

    if [ -n "$AUTH_METHOD" ]; then
        # Use API calls - either single node or cluster-wide
        if [ "$cluster_mode" = true ]; then
            if [ "$show_progress" = "true" ]; then
                echo "20" >&2
                echo "# Scanning cluster ($node_count nodes)..." >&2
            fi

            # Try cluster resources endpoint first (faster)
            local resources_response=$(proxmox_api_call "GET" "/cluster/resources" 2>/dev/null)

            if [[ "$resources_response" != "ERROR" ]] && [[ -n "$resources_response" ]]; then
                if [ "$show_progress" = "true" ]; then
                    echo "50" >&2
                    echo "# Processing cluster resources..." >&2
                fi

                local qemu_vms=$(echo "$resources_response" | jq -r '.data[]? | select(.type == "qemu") | "\(.vmid)    \(.name // ("VM-" + (.vmid|tostring)))    \(.status)    \(.mem // 0)    \(.disk // 0)    qemu    \(.node)"' 2>/dev/null)
                local lxc_containers=$(echo "$resources_response" | jq -r '.data[]? | select(.type == "lxc") | "\(.vmid)    \(.name // ("CT-" + (.vmid|tostring)))    \(.status)    \(.mem // 0)    0    lxc    \(.node)"' 2>/dev/null)

                if [[ -n "$qemu_vms" ]]; then
                    vm_list="$qemu_vms"
                fi

                if [[ -n "$lxc_containers" ]]; then
                    if [[ -n "$vm_list" ]]; then
                        vm_list+=$'\n'"$lxc_containers"
                    else
                        vm_list="$lxc_containers"
                    fi
                fi

                if [ "$show_progress" = "true" ]; then
                    local count=$(echo "$vm_list" | grep -c "^" || echo "0")
                    echo "100" >&2
                    echo "# Found $count VMs/LXCs across cluster" >&2
                fi
            else
                # Fallback to node-by-node scanning
                debug_log "Cluster resources failed, scanning all nodes"
                vm_list=$(scan_cluster_vms "$nodes_response")

                if [ "$show_progress" = "true" ]; then
                    local count=$(echo "$vm_list" | grep -c "^" || echo "0")
                    echo "100" >&2
                    echo "# Scan complete: found $count VMs/LXCs" >&2
                fi
            fi
        else
            if [ "$show_progress" = "true" ]; then
                echo "30" >&2
                echo "# Scanning node: $PROXMOX_NODE..." >&2
            fi

            vm_list=$(scan_single_node_vms "$PROXMOX_NODE")

            if [ "$show_progress" = "true" ]; then
                local count=$(echo "$vm_list" | grep -c "^" || echo "0")
                echo "100" >&2
                echo "# Found $count VMs/LXCs on $PROXMOX_NODE" >&2
            fi
        fi
    fi

    # Cleanup
    rm -f "$progress_file" "$vm_count_file" 2>/dev/null

    # Return the VM list
    echo "$vm_list"
}

# Delete a VM through the API (both transports): locate it, stop it if running, DELETE with purge=1 (never
# skiplock: a token is never root, F7), wait for the task, confirm it is gone, then remove the cloud-init ISO and
# cicustom snippets the tool created for it (only volumes its config references AND named for this VMID).
# Usage: delete_vm <vmid>. Returns 0 when the VM is gone or never existed, 1 with an error_log reason otherwise.
delete_vm() {
    local vmid="$1"
    local vm_node config rc vol

    info_log "Deleting VM $vmid"
    check_vm_exists "$vmid"
    rc=$?
    if [ $rc -eq 1 ]; then
        echo "ℹ️  VM $vmid does not exist (already deleted)"
        return 0
    elif [ $rc -ne 0 ]; then
        error_log "Cannot locate VM $vmid on any node: $(proxmox_last_error)"
        return 1
    fi
    vm_node="$VM_FOUND_ON_NODE"
    echo "Found VM $vmid on node: $vm_node"
    config=$(proxmox_api_call GET "/nodes/$vm_node/qemu/$vmid/config" 2>/dev/null)

    if [ "$(proxmox_api_call GET "/nodes/$vm_node/qemu/$vmid/status/current" 2>/dev/null \
            | jq -r '.data.status // empty' 2>/dev/null)" = "running" ]; then
        echo "VM $vmid is running. Stopping it first..."
        if ! proxmox_api_call_wait POST "/nodes/$vm_node/qemu/$vmid/status/stop" >/dev/null 2>&1; then
            warn_log "Stopping VM $vmid failed: $(proxmox_last_error); attempting deletion anyway"
        fi
    fi

    echo "Deleting VM $vmid via API..."
    if ! proxmox_api_call_wait DELETE "/nodes/$vm_node/qemu/$vmid" "purge=1" >/dev/null 2>&1; then
        error_log "Deleting VM $vmid on $vm_node failed: $(proxmox_last_error)"
        return 1
    fi
    check_vm_exists "$vmid"
    if [ $? -ne 1 ]; then
        error_log "VM $vmid still exists after its delete task finished on $vm_node"
        return 1
    fi
    echo "✅ VM $vmid deleted successfully"

    for vol in $(jq -r --arg id "$vmid" '.data // {} | .[] | strings | split(",")[] | sub("^[a-z]+="; "")
            | select(test("^[A-Za-z0-9][A-Za-z0-9._-]*:(iso/cloud-init-" + $id + "\\.iso|snippets/(user|network)-"
                + $id + "\\.yaml)$"))' <<< "${config:-null}" 2>/dev/null | sort -u); do
        if ! proxmox_api_call_wait DELETE \
                "/nodes/$vm_node/storage/${vol%%:*}/content/$vol" >/dev/null 2>&1; then
            warn_log "VM $vmid deleted, but $vol could not be removed: $(proxmox_last_error)"
        fi
    done
    return 0
}

# VM Existence Check and Conflict Resolution Workflow
# This function checks if a VM exists BEFORE creation and provides resolution options
# Returns: 0 = proceed with creation, 1 = user cancelled/exit
vm_conflict_resolution() {
    local vmid="$1"
    local vmname="$2"

    debug_log "=== VM Conflict Resolution START ==="
    debug_log "Input parameters: VMID='$vmid', VMNAME='$vmname'"

    # Validate inputs
    if [ -z "$vmid" ]; then
        error_log "vm_conflict_resolution called with empty VMID"
        return 1
    fi

    if [ -z "$vmname" ]; then
        warn_log "vm_conflict_resolution called with empty VMNAME, using 'Unknown'"
        vmname="Unknown"
    fi

    debug_log "Calling check_vm_exists for VMID: $vmid"

    # Check if VM exists
    local vm_exists_result
    check_vm_exists "$vmid"
    vm_exists_result=$?

    debug_log "check_vm_exists returned: $vm_exists_result (0=exists, 1=not exists, 2=cannot determine)"

    if [ $vm_exists_result -eq 1 ]; then
        # VM does not exist
        debug_log "VM $vmid does not exist - no conflict"
        debug_log "=== VM Conflict Resolution END (no conflict) ==="
        return 0  # No conflict, proceed with creation
    elif [ $vm_exists_result -eq 2 ]; then
        # Cannot determine - warn but proceed
        warn_log "Cannot determine if VM $vmid exists - proceeding with caution"
        debug_log "=== VM Conflict Resolution END (cannot determine) ==="
        return 0  # Proceed with creation (will fail if VM exists)
    fi

    # If we get here, vm_exists_result is 0, meaning VM exists
    debug_log "VM $vmid EXISTS - entering conflict resolution workflow"

    # VM exists - get existing VM details
    local existing_vm_name=$(get_vm_name "$vmid")
    if [ -z "$existing_vm_name" ]; then
        existing_vm_name="Unknown"
    fi

    info_log "VM $vmid already exists (name: $existing_vm_name)"
    debug_log "Showing VM conflict resolution menu"

    # Show conflict resolution menu
    while true; do
        local choice=""

        if [ "$OUTPUT_MODE" = "cli" ]; then
            # CLI mode - text-based prompt. Never loop on EOF / non-TTY (cron, --json, CI).
            if [ ! -t 0 ] || [ "$NON_INTERACTIVE" = true ] || [ "$JSON_OUTPUT" = true ]; then
                error_log "VM ID $vmid is already in use"
                return 1
            fi
            echo ""
            echo "⚠️  VM ID Conflict Detected"
            echo "============================"
            echo ""
            echo "VM with ID $vmid already exists!"
            echo ""
            echo "Existing VM Name: $existing_vm_name"
            echo "New VM Name: $vmname"
            echo ""
            echo "How would you like to proceed?"
            echo ""
            echo "  1) Delete existing VM and proceed"
            echo "  2) Exit (cannot change VM ID in CLI mode)"
            echo ""
            if ! read -p "Enter your choice (1-2): " choice; then
                error_log "VM ID $vmid is already in use"
                return 1
            fi

            # Validate choice
            if [[ ! "$choice" =~ ^[12]$ ]]; then
                echo "❌ Invalid choice. Please enter 1 or 2."
                continue
            fi
        else
            # Wizard mode - ui_menu
            if ! choice=$(ui_menu "⚠️  VM ID Conflict Detected" \
                   "VM with ID $vmid already exists!\n\nExisting VM Name: $existing_vm_name\nNew VM Name: $vmname\n\nHow would you like to proceed?" \
                   "1" "Delete existing VM and proceed" \
                   "2" "Change VM ID and retry" \
                   "3" "Exit to main menu"); then
                debug_log "User cancelled conflict resolution dialog"
                return 1  # User cancelled
            fi
        fi

        case "$choice" in
            1)
                # Option 1: Delete existing VM
                debug_log "User chose to delete existing VM"

                # Show warning and require CONFIRM
                local confirmation=""

                if [ "$OUTPUT_MODE" = "cli" ]; then
                    # CLI mode - text-based confirmation
                    echo ""
                    echo "⚠️  DELETION CONFIRMATION REQUIRED"
                    echo "==================================="
                    echo ""
                    echo "⚠️  WARNING: This action cannot be undone!"
                    echo ""
                    echo "VM ID: $vmid"
                    echo "VM Name: $existing_vm_name"
                    echo ""
                    echo "All data, disks, and configuration will be permanently deleted!"
                    echo ""
                    read -p "To confirm deletion, type CONFIRM in all uppercase: " confirmation
                else
                    # Wizard mode - ui_input
                    if ! confirmation=$(ui_input "⚠️  DELETION CONFIRMATION REQUIRED" \
                           "⚠️  WARNING: This action cannot be undone!\n\nVM ID: $vmid\nVM Name: $existing_vm_name\n\nAll data, disks, and configuration will be permanently deleted!\n\nTo confirm deletion, type CONFIRM in all uppercase:"); then
                        # User cancelled confirmation
                        debug_log "User cancelled deletion confirmation"
                        continue  # Return to conflict resolution menu
                    fi
                fi

                # Check if user typed CONFIRM correctly
                if [ "$confirmation" != "CONFIRM" ]; then
                    debug_log "User typed incorrect confirmation: '$confirmation'"

                    if [ "$OUTPUT_MODE" = "cli" ]; then
                        echo ""
                        echo "❌ Deletion cancelled"
                        echo ""
                        echo "You must type exactly 'CONFIRM' (all uppercase) to proceed."
                        echo "You typed: '$confirmation'"
                        echo ""
                        echo "Returning to conflict resolution menu..."
                        echo ""
                    else
                        ui_msg "❌ Incorrect Confirmation" \
                               "Deletion cancelled.\n\nYou must type exactly 'CONFIRM' (all uppercase) to proceed.\n\nYou typed: '$confirmation'\n\nReturning to conflict resolution menu..."
                    fi
                    continue  # Return to conflict resolution menu
                fi

                # Correct confirmation - proceed with deletion
                info_log "User confirmed deletion with CONFIRM"

                if [ "$OUTPUT_MODE" = "cli" ]; then
                    # CLI mode - text-based progress
                    echo ""
                    echo "🗑️  Deleting VM $vmid..."
                    echo ""

                    if delete_vm "$vmid"; then
                        echo "✅ VM deleted successfully"
                    else
                        echo "❌ Deletion failed"
                    fi
                else
                    # Wizard mode - dialog gauge
                    (
                        echo "10"
                        echo "# Stopping VM $vmid if running..."
                        sleep 1

                        echo "50"
                        echo "# Deleting VM $vmid..."

                        if delete_vm "$vmid"; then
                            echo "100"
                            echo "# VM deleted successfully"
                            sleep 1
                        else
                            echo "100"
                            echo "# Deletion failed"
                            sleep 1
                        fi
                    ) | ui_gauge "Deleting VM"
                fi

                # Verify deletion: only rc 1 (VMID free cluster-wide) proves it; rc 2 (cannot determine) does not
                check_vm_exists "$vmid"
                local post_delete_rc=$?
                if [ $post_delete_rc -eq 1 ]; then
                    info_log "VM $vmid deleted successfully"

                    if [ "$OUTPUT_MODE" = "cli" ]; then
                        echo ""
                        echo "✅ VM $vmid has been deleted successfully"
                        echo "   Proceeding with new VM creation..."
                        echo ""
                    else
                        ui_msg "✅ Success" \
                               "VM $vmid has been deleted successfully.\n\nProceeding with new VM creation..."
                    fi

                    debug_log "=== VM Conflict Resolution END (VM deleted) ==="
                    return 0  # Success - proceed with creation
                else
                    # rc 0: still there; rc 2: VMID still in use but invisible, or the API check failed
                    if [ $post_delete_rc -eq 2 ]; then
                        error_log "Cannot confirm VM $vmid was deleted (VMID still in use, or the API check failed)"
                    else
                        error_log "Failed to delete VM $vmid"
                    fi

                    if [ "$OUTPUT_MODE" = "cli" ]; then
                        echo ""
                        echo "❌ Failed to delete VM $vmid"
                        echo ""
                        echo "The VM may still exist or deletion is in progress."
                        echo "Please check manually and try again."
                        echo ""
                        echo "Returning to conflict resolution menu..."
                        echo ""
                    else
                        ui_msg "❌ Deletion Failed" \
                               "Failed to delete VM $vmid.\n\nThe VM may still exist or deletion is in progress.\n\nPlease check manually and try again.\n\nReturning to conflict resolution menu..."
                    fi
                    continue  # Return to conflict resolution menu
                fi
                ;;

            2)
                # Option 2: Change VM ID (wizard mode) or Exit (CLI mode)
                if [ "$OUTPUT_MODE" = "cli" ]; then
                    # CLI mode - cannot change VM ID interactively, so exit
                    debug_log "User chose to exit (CLI mode)"
                    echo ""
                    echo "❌ VM creation cancelled"
                    echo ""
                    echo "To use a different VM ID, run the command again with --vmid <new_id>"
                    echo ""
                    debug_log "=== VM Conflict Resolution END (user exit) ==="
                    return 1  # User chose to exit
                else
                    # Wizard mode - allow changing VM ID
                    debug_log "User chose to change VM ID"

                    local new_vmid
                    if ! new_vmid=$(ui_input "Change VM ID" \
                           "Enter a new VM ID:\n\n(Must be a number between 100 and 999999999)" "$((vmid + 1))"); then
                        # User cancelled
                        debug_log "User cancelled VM ID change"
                        continue  # Return to conflict resolution menu
                    fi

                    # Validate new VM ID
                    if ! [[ "$new_vmid" =~ ^[0-9]+$ ]]; then
                        ui_msg "❌ Invalid VM ID" \
                               "Error: VM ID must be a number.\n\nYou entered: '$new_vmid'\n\nPlease try again."
                        continue  # Return to conflict resolution menu
                    fi

                    if ! validate_number "$new_vmid" "VMID"; then
                        ui_msg "❌ Invalid VM ID" \
                               "Error: VM ID must be between 100 and 999999999.\n\nYou entered: $new_vmid\n\nPlease try again."
                        continue  # Return to conflict resolution menu
                    fi

                    # The new VM ID must be free (rc 1). rc 0 = a VM has it; rc 2 = in use by something not visible
                    # as a VM (an LXC container, a VM on an offline node) or the check failed: not free either.
                    check_vm_exists "$new_vmid"
                    local new_vmid_rc=$?
                    if [ $new_vmid_rc -eq 0 ]; then
                        local new_existing_name=$(get_vm_name "$new_vmid")
                        ui_msg "⚠️  VM ID Still Exists" \
                               "VM ID $new_vmid also already exists!\n\nExisting VM Name: ${new_existing_name:-Unknown}\n\nPlease choose a different VM ID."
                        continue  # Return to conflict resolution menu
                    elif [ $new_vmid_rc -ne 1 ]; then
                        ui_msg "⚠️  VM ID Not Available" \
                               "VM ID $new_vmid is in use (for example by an LXC container) or could \
not be checked.\n\nPlease choose a different VM ID."
                        continue  # Return to conflict resolution menu
                    fi

                    # New VM ID is valid and available
                    info_log "User changed VM ID from $vmid to $new_vmid"
                    VMID="$new_vmid"  # Update global VMID
                    ui_msg "✅ VM ID Changed" \
                           "VM ID has been changed to: $new_vmid\n\nProceeding with VM creation..."
                    debug_log "=== VM Conflict Resolution END (VM ID changed to $new_vmid) ==="
                    return 0  # Proceed with new VM ID
                fi
                ;;

            3)
                # Option 3: Exit to main menu (wizard mode only)
                debug_log "User chose to exit to main menu"
                debug_log "=== VM Conflict Resolution END (user exit) ==="
                return 1  # User chose to exit
                ;;

            *)
                # Invalid choice
                continue
                ;;
        esac
    done
}

# Report a create failure (console + creation log), then undo what this run created.
# Usage: create_vm_fail <message> [<node> <vmid> iso|vm]   iso: delete the uploaded ISO (cicustom: the two
# snippets); vm: delete the VM too. Only called with the VMID this run created or placed cloud-init files for.
create_vm_fail() {
    local msg="$1"
    local node="$2"
    local vmid="$3"
    local undo="$4"
    local kind

    error_log "$msg"
    [ -n "$VM_CREATION_LOG" ] && echo "ERROR: $msg" >> "$VM_CREATION_LOG"
    if [ "$undo" = "vm" ]; then
        if ! proxmox_api_call_wait DELETE "/nodes/$node/qemu/$vmid" >/dev/null 2>&1 \
                && proxmox_api_call GET "/nodes/$node/qemu/$vmid/status/current" >/dev/null 2>&1; then
            error_log "Rollback failed: VM $vmid still exists on $node; delete it manually"
        fi
    fi
    if [ -n "$undo" ] && [ -z "$CICUSTOM_STORAGE" ]; then
        proxmox_api_call_wait DELETE \
            "/nodes/$node/storage/local/content/local:iso/cloud-init-$vmid.iso" >/dev/null 2>&1
    elif [ -n "$undo" ]; then
        for kind in user network; do
            proxmox_api_call_wait DELETE \
                "/nodes/$node/storage/$CICUSTOM_STORAGE/content/$CICUSTOM_STORAGE:snippets/$kind-$vmid.yaml" \
                >/dev/null 2>&1
        done
    fi
    return 1
}

# Create a VM with progress output. API only (decisions 2, 4, 5): one POST creates the VM with the imported boot
# disk, EFI disk, NIC, cloud-init drive, boot order and serial console. Resize and start follow. A failure after
# the create rolls the VM back. Used by the wizard, CLI mode and batch deployment.
create_vm_with_progress() {
    local total_steps=9
    local current_step=0
    local target_node node_storage storage_error image_volid ci_drive cicustom vm_data timeout name_error status
    local create_upid wait_error

    # Create VM creation log file (always, for troubleshooting)
    local VM_CREATION_LOG="/tmp/proxmox_vm_creation_${VMID}_$(date +%Y%m%d_%H%M%S).log"
    echo "=== VM Creation Log for VM $VMID ($VMNAME) ===" > "$VM_CREATION_LOG"
    echo "Started: $(date)" >> "$VM_CREATION_LOG"
    echo "================================================" >> "$VM_CREATION_LOG"
    echo "" >> "$VM_CREATION_LOG"

    # CLI mode: Show header
    if [ "$OUTPUT_MODE" = "cli" ]; then
        echo ""
        echo "🔧 Creating VM $VMID ($VMNAME)..."
        echo "=================================="
        echo "📝 Creation log: $VM_CREATION_LOG"
        echo ""
    fi

    # Step 1: Validation
    ((current_step++))
    show_progress "$current_step" "$total_steps" "Validating configuration..."
    show_step "Validating configuration..."
    if ! validate_configuration; then
        return 1
    fi
    show_step_done "Configuration validated"

    # Step 2: Parameters. These values end up in API paths and bodies, so anything unexpected stops here.
    ((current_step++))
    show_progress "$current_step" "$total_steps" "Validating VM parameters..."
    show_step "Validating VM parameters..."
    if ! validate_number "$VMID" "VMID" || ! validate_number "$RAM" "RAM" \
            || ! validate_number "$CPUCORES" "CPU cores" || ! validate_positive_number "$DISK_SIZE" "Disk size"; then
        return 1
    fi
    if [ -n "$VMMAC" ] && ! validate_mac; then
        return 1
    fi
    if ! name_error=$(validate_vm_name "$VMNAME"); then
        create_vm_fail "Invalid VM name '$VMNAME': $name_error (e.g. '$(sanitize_vm_name "$VMNAME")')"
        return 1
    fi
    if ! [[ "$STORAGE" =~ ^[A-Za-z][A-Za-z0-9._-]*$ ]] || ! [[ "$BRIDGE" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
        create_vm_fail "Invalid storage name '$STORAGE' or bridge name '$BRIDGE'"
        return 1
    fi
    show_step_done "Parameters validated"

    # Step 3: Target node, storage, free VMID
    ((current_step++))
    show_progress "$current_step" "$total_steps" "Selecting target node..."
    show_step "Selecting target node..."
    target_node=$(select_target_node_for_creation)
    if [ $? -ne 0 ] || ! [[ "$target_node" =~ ^[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?$ ]]; then
        create_vm_fail "Failed to select a target node: $target_node"
        return 1
    fi
    if ! proxmox_api_call GET "/nodes/$target_node/storage/$STORAGE/status" >/dev/null 2>&1; then
        storage_error=$(proxmox_last_error)
        if ! node_storage=$(get_node_vm_storage "$target_node"); then
            create_vm_fail "Storage '$STORAGE' is not usable on node $target_node ($storage_error); $node_storage"
            return 1
        fi
        warn_log "Storage '$STORAGE' is not usable on node $target_node ($storage_error); using '$node_storage'"
        echo "WARNING: storage $STORAGE not usable on $target_node, using $node_storage" >> "$VM_CREATION_LOG"
        STORAGE="$node_storage"
    fi
    if ! proxmox_api_call GET "/cluster/nextid" "$(proxmox_form vmid "$VMID")" >/dev/null 2>&1; then
        create_vm_fail "VMID $VMID is not available: $(proxmox_last_error)"
        return 1
    fi
    show_step_done "Target node: $target_node, storage: $STORAGE"

    # Step 4: Cloud image as an import volume on the node (download-url task)
    ((current_step++))
    show_progress "$current_step" "$total_steps" "Preparing cloud image..."
    show_step "Preparing cloud image..."
    if ! image_volid=$(ensure_cloud_image "$target_node"); then
        create_vm_fail "Preparing cloud image $VMCLOUDINITURL failed"
        return 1
    fi
    show_step_done "Cloud image ready: $image_volid"

    # Step 5: Cloud-init configuration files (local)
    ((current_step++))
    show_progress "$current_step" "$total_steps" "Creating cloud-init configuration..."
    show_step "Creating cloud-init configuration..."
    remove_files_if_exist "user-data.yaml" "network-config.yaml" "meta-data.yaml"
    if ! create_cloud_init_config; then
        create_vm_fail "Creating the cloud-init configuration failed"
        return 1
    fi
    show_step_done "Cloud-init configuration created"

    # Step 6: Cloud-init ISO upload (decision 4), or cicustom snippets. The VMID is re-checked first: step 4 can
    # download for up to 30 minutes, and the ISO/snippet names and their rollback are bound to the VMID (N2).
    ((current_step++))
    if ! proxmox_api_call GET "/cluster/nextid" "$(proxmox_form vmid "$VMID")" >/dev/null 2>&1; then
        create_vm_fail "VMID $VMID was taken while the cloud image was prepared (nothing was created for it; \
re-run with a free --vmid): $(proxmox_last_error)"
        return 1
    fi
    if [ -n "$CICUSTOM_STORAGE" ]; then
        show_progress "$current_step" "$total_steps" "Uploading cloud-init snippets..."
        show_step "Uploading cloud-init snippets to $CICUSTOM_STORAGE:snippets..."
        if ! upload_cicustom_snippets "$target_node" "$VMID"; then
            create_vm_fail "Uploading cloud-init snippets to $CICUSTOM_STORAGE:snippets failed" \
                "$target_node" "$VMID" iso
            return 1
        fi
        ci_drive="$STORAGE:cloudinit"
        cicustom=$(cicustom_value "$VMID")
        show_step_done "Cloud-init snippets uploaded to $CICUSTOM_STORAGE:snippets"
    else
        show_progress "$current_step" "$total_steps" "Uploading cloud-init ISO..."
        show_step "Building and uploading cloud-init ISO..."
        if ! upload_cloud_init_iso "$target_node" "$VMID"; then
            create_vm_fail "Cloud-init ISO for VM $VMID could not be built or uploaded"
            return 1
        fi
        ci_drive="local:iso/cloud-init-$VMID.iso,media=cdrom"
        cicustom=""
        show_step_done "Cloud-init ISO uploaded: local:iso/cloud-init-$VMID.iso"
    fi

    # Step 7: One POST creates the VM. The qmcreate task imports the disk and allocates the EFI disk.
    ((current_step++))
    show_progress "$current_step" "$total_steps" "Creating virtual machine..."
    show_step "Creating virtual machine on node $target_node..."
    vm_data=$(proxmox_form vmid "$VMID" name "$VMNAME" memory "$RAM" cores "$CPUCORES" cpu host \
        scsihw virtio-scsi-pci bios ovmf agent 1 \
        efidisk0 "$STORAGE:1,efitype=4m,pre-enrolled-keys=0" \
        net0 "virtio,bridge=$BRIDGE$(net0_vlan_opt)${VMMAC:+,macaddr=$VMMAC},firewall=1" \
        scsi0 "$STORAGE:0,import-from=$image_volid" scsi2 "$ci_drive" cicustom "$cicustom" \
        boot "order=scsi0" serial0 socket vga serial0 pool "$PROXMOX_POOL")
    timeout="$PVE_TASK_TIMEOUT"
    [[ "$timeout" =~ ^[0-9]+$ ]] && [ "$timeout" -ge 1800 ] || timeout=1800
    # POST and wait are split (review H1): a rejected POST means the VMID was never ours, so only the uploaded
    # ISO is undone (a genuinely failed qmcreate task removes its own config and disks). Once the POST returned
    # an UPID the create is ours even if the wait itself fails (status-poll error, timeout, dropped connection):
    # settle the task to a terminal state so the rollback DELETE does not hit a running qmcreate lock, then roll
    # the whole VM back.
    create_upid=$(PVE_TASK_TIMEOUT="$timeout" proxmox_api_call POST "/nodes/$target_node/qemu" "$vm_data" \
        2>/dev/null | jq -r 'if (.data | type) == "string" and (.data | startswith("UPID:")) then .data else empty end')
    if [ -z "$create_upid" ]; then
        create_vm_fail "Creating VM $VMID on $target_node failed: $(proxmox_last_error)" "$target_node" "$VMID" iso
        return 1
    fi
    if ! PVE_TASK_TIMEOUT="$timeout" run_with_gauge "Creating VM $VMID" "Importing disk & creating VM $VMID on $target_node..." 75 \
            proxmox_wait_task "$create_upid"; then
        wait_error=$(proxmox_last_error)
        PVE_TASK_TIMEOUT="$timeout" proxmox_wait_task "$create_upid" >/dev/null 2>&1 || true
        create_vm_fail "Creating VM $VMID on $target_node failed: ${wait_error:-create task wait failed}" \
            "$target_node" "$VMID" vm
        return 1
    fi
    echo "VM $VMID created on $target_node (scsi0 imported from $image_volid)" >> "$VM_CREATION_LOG"
    show_step_done "VM $VMID created on node $target_node"

    # Step 8: Grow the imported disk ('+' is form-encoded by proxmox_form; raw it would arrive as a space)
    ((current_step++))
    show_progress "$current_step" "$total_steps" "Resizing disk..."
    show_step "Resizing disk scsi0 by ${DISK_SIZE}GB..."
    if ! run_with_gauge "Resizing Disk" "Resizing disk scsi0 by ${DISK_SIZE}GB..." 88 \
            proxmox_api_call_wait PUT "/nodes/$target_node/qemu/$VMID/resize" \
            "$(proxmox_form disk scsi0 size "+${DISK_SIZE}G")"; then
        create_vm_fail "Resizing disk of VM $VMID failed: $(proxmox_last_error)" "$target_node" "$VMID" vm
        return 1
    fi
    show_step_done "Disk scsi0 grown by ${DISK_SIZE}GB"

    # Step 9: Start the VM when auto-start is on and --no-start is not set (same rule as the --json auto_start)
    ((current_step++))
    local vm_start_success=false
    if [ "$AUTO_START_VM" = "true" ] && [ "$NO_START_VM" != "true" ]; then
        show_progress "$current_step" "$total_steps" "Starting virtual machine..."
        show_step "Starting virtual machine..."
        if run_with_gauge "Starting VM $VMID" "Starting virtual machine $VMID..." 95 \
                proxmox_api_call_wait POST "/nodes/$target_node/qemu/$VMID/status/start"; then
            vm_start_success=true
            status=$(proxmox_api_call GET "/nodes/$target_node/qemu/$VMID/status/current" 2>/dev/null \
                | jq -r '.data.status // "unknown"')
            if [ "$status" = "running" ]; then
                show_step_done "VM started successfully (status: running)"
            else
                echo "⚠️  VM start command issued but status is: $status"
                echo "   The VM may still be starting. Check via Proxmox web interface."
            fi
        else
            # Not fatal, as before: the VM exists and is fully configured.
            echo "⚠️  Could not start VM via API: $(proxmox_last_error)"
            echo "   Start it in the Proxmox web interface (API: POST /nodes/$target_node/qemu/$VMID/status/start)"
        fi
    else
        show_progress "$current_step" "$total_steps" "Skipping VM start (auto-start disabled)..."
        show_step "VM left in stopped state (auto-start disabled)"
        if [ "$OUTPUT_MODE" = "cli" ]; then
            echo "⏸️  VM created but not started (auto-start disabled)"
            echo "   Start it in the Proxmox web interface (API: POST /nodes/$target_node/qemu/$VMID/status/start)"
        fi
        show_step_done "VM left in stopped state"
    fi

    # Complete
    echo "=== VM Creation Completed ===" >> "$VM_CREATION_LOG"
    echo "Finished: $(date)" >> "$VM_CREATION_LOG"
    echo "VM ID: $VMID" >> "$VM_CREATION_LOG"
    echo "VM Name: $VMNAME" >> "$VM_CREATION_LOG"
    echo "Status: Success" >> "$VM_CREATION_LOG"

    if [ "$OUTPUT_MODE" = "cli" ]; then
        echo ""
        echo "🎉 VM $VMID ($VMNAME) created successfully!"
        echo "📝 Creation log saved to: $VM_CREATION_LOG"
        echo ""
    else
        # Wizard mode - show completion gauge
        printf '100\n# VM creation completed successfully!\n' | ui_gauge "Creating VM"
        sleep 1

        # Check if we're in batch deployment mode
        # If IN_BATCH_DEPLOYMENT is set, skip the interactive summary dialog
        # The batch function will show a comprehensive summary at the end
        if [ "${IN_BATCH_DEPLOYMENT:-false}" != "true" ]; then
            # Single VM creation - show detailed summary dialog
            local summary_msg="VM $VMID ($VMNAME) has been created successfully!\n\n"
            summary_msg="${summary_msg}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n"
            summary_msg="${summary_msg}📋 VM Configuration:\n"
            summary_msg="${summary_msg}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n"
            summary_msg="${summary_msg}• VM ID: $VMID\n"
            summary_msg="${summary_msg}• VM Name: $VMNAME\n"
            summary_msg="${summary_msg}• Target Node: ${TARGET_NODE:-local}\n"
            summary_msg="${summary_msg}• RAM: ${RAM}MB\n"
            summary_msg="${summary_msg}• CPU Cores: $CPUCORES\n"
            summary_msg="${summary_msg}• Disk Size: ${DISK_SIZE}GB\n"
            summary_msg="${summary_msg}• Storage: $STORAGE\n"
            summary_msg="${summary_msg}• Network Bridge: $BRIDGE\n"

            # Add IP configuration if static or IP override was used
            if [ "$NETWORK_TYPE" = "static" ] || [ "$IPV4_ADDRESS_OVERRIDE" = "true" ]; then
                summary_msg="${summary_msg}\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n"
                summary_msg="${summary_msg}🌐 Network Configuration:\n"
                summary_msg="${summary_msg}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n"

                if [ -n "$IPV4_ADDRESS" ]; then
                    summary_msg="${summary_msg}• IPv4 Address: $IPV4_ADDRESS\n"
                fi

                if [ -n "$IPV6_ADDRESS" ]; then
                    summary_msg="${summary_msg}• IPv6 Address: $IPV6_ADDRESS\n"
                fi

                if [ "$NETWORK_TYPE" = "static" ]; then
                    [ -n "$IPV4_GATEWAY" ] && summary_msg="${summary_msg}• Gateway: $IPV4_GATEWAY\n"
                    [ -n "$IPV4_DNS1" ] && summary_msg="${summary_msg}• DNS: $IPV4_DNS1"
                    [ -n "$IPV4_DNS2" ] && summary_msg="${summary_msg}, $IPV4_DNS2\n"
                fi
            fi

            # Add VM status
            summary_msg="${summary_msg}\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n"
            summary_msg="${summary_msg}📊 Status:\n"
            summary_msg="${summary_msg}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n"

            if [ "$AUTO_START_VM" = "true" ] && [ "$vm_start_success" = "true" ]; then
                summary_msg="${summary_msg}• VM Status: Running ✅\n"
            else
                summary_msg="${summary_msg}• VM Status: Stopped (start it in the Proxmox web interface)\n"
            fi

            summary_msg="${summary_msg}\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n"
            summary_msg="${summary_msg}📝 Detailed creation log saved to:\n$VM_CREATION_LOG\n\n"
            summary_msg="${summary_msg}You can review this log if you encounter any issues."

            ui_msg "VM Created Successfully" "$summary_msg"
        fi
    fi

    return 0
}

