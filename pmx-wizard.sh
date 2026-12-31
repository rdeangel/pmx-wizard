#!/bin/bash

# PMX Wizard for Proxmox — orchestrator
# Interactive wizard for creating cloud-init enabled VMs in Proxmox VE
# Supports local execution, remote API, and SSH fallback for complex operations
#
# Code lives in lib/*.sh. Order below is load-bearing (see docs/plans/phase-4-modularization.md):
#   1. function libraries (+ pre-.env literals)  2. init_debug_system  3. .env  4. lib/constants.sh
#   5. main()  6. traps  7. main "$@"
# Every `source` must stay at top level (never inside a function): `declare -A` in a sourced file
# inside a function would create a local. build.sh inlines each `source "$PMXWIZ_LIB_DIR/<m>.sh"` line.

# Directory the script was invoked from (unresolved): .env lookup, same semantics as the monolith.
PMXWIZ_SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
# Real checkout location (follows a symlinked pmx-wizard.sh) for lib/.
PMXWIZ_LIB_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)/lib"

source "$PMXWIZ_LIB_DIR/logging.sh" || { echo "pmx-wizard: cannot load $PMXWIZ_LIB_DIR/logging.sh" >&2; exit 1; }
source "$PMXWIZ_LIB_DIR/ui.sh" || { echo "pmx-wizard: cannot load $PMXWIZ_LIB_DIR/ui.sh" >&2; exit 1; }
source "$PMXWIZ_LIB_DIR/utils.sh" || { echo "pmx-wizard: cannot load $PMXWIZ_LIB_DIR/utils.sh" >&2; exit 1; }
source "$PMXWIZ_LIB_DIR/config.sh" || { echo "pmx-wizard: cannot load $PMXWIZ_LIB_DIR/config.sh" >&2; exit 1; }
source "$PMXWIZ_LIB_DIR/proxmox.sh" || { echo "pmx-wizard: cannot load $PMXWIZ_LIB_DIR/proxmox.sh" >&2; exit 1; }
source "$PMXWIZ_LIB_DIR/network.sh" || { echo "pmx-wizard: cannot load $PMXWIZ_LIB_DIR/network.sh" >&2; exit 1; }
source "$PMXWIZ_LIB_DIR/cloudinit.sh" || { echo "pmx-wizard: cannot load $PMXWIZ_LIB_DIR/cloudinit.sh" >&2; exit 1; }
source "$PMXWIZ_LIB_DIR/vm.sh" || { echo "pmx-wizard: cannot load $PMXWIZ_LIB_DIR/vm.sh" >&2; exit 1; }
source "$PMXWIZ_LIB_DIR/wizard.sh" || { echo "pmx-wizard: cannot load $PMXWIZ_LIB_DIR/wizard.sh" >&2; exit 1; }
source "$PMXWIZ_LIB_DIR/cli.sh" || { echo "pmx-wizard: cannot load $PMXWIZ_LIB_DIR/cli.sh" >&2; exit 1; }

# Initialize debug system early (pre-.env, as in the monolith)
init_debug_system

# Load .env file early in script execution
if load_env_file ".env" >&2; then
    validate_env_config >&2
fi

# Post-.env globals (must come after .env: PROXMOX_*/DEBUG_MODE/VERBOSE_MODE read the environment)
source "$PMXWIZ_LIB_DIR/constants.sh" || { echo "pmx-wizard: cannot load $PMXWIZ_LIB_DIR/constants.sh" >&2; exit 1; }

# Enhanced main execution with auto-dependency installation
main() {
    # If explicit help or debug-status was requested, skip early fd swap so output stays on stdout
    local has_help=false
    for arg in "$@"; do
        case "$arg" in
            --help|-h|--debug-status) has_help=true; break ;;
        esac
    done

    # Early detection of --json flag to route all diagnostics to stderr before argument parsing
    if [ "$has_help" = false ]; then
        for arg in "$@"; do
            if [ "$arg" = "--json" ]; then
                JSON_OUTPUT=true
                exec 3>&1 1>&2
                break
            fi
        done
    fi

    # Parse debug flags first (before parse_arguments)
    while [[ $# -gt 0 ]]; do
        case $1 in
            --debug)
                DEBUG_ENABLED="true"
                export DEBUG="true"
                echo "🔍 Console debug mode enabled" >&2
                shift
                ;;
            --debug-file)
                DEBUG_FILE_ENABLED="true"
                export DEBUG_FILE="true"
                echo "📁 File debug mode enabled" >&2
                shift
                ;;
            --debug-all)
                DEBUG_ENABLED="true"
                DEBUG_FILE_ENABLED="true"
                export DEBUG="true"
                export DEBUG_FILE="true"
                echo "🔍📁 Full debug mode enabled (console + file)" >&2
                shift
                ;;
            --debug-status)
                show_debug_status
                exit 0
                ;;
            --help|-h)
                show_help
                exit 0
                ;;
            *)
                # Not a debug flag, will be handled by parse_arguments
                break
                ;;
        esac
    done

    # Re-initialize debug system with new settings
    init_debug_system

    # Parse command line arguments
    parse_arguments "$@"

    # Detect output mode (wizard vs CLI)
    detect_output_mode

    # Validate mode combinations (reject illegal combos, exit 1)
    validate_mode_flags

    # (stdout redirection for --json mode is performed at the start of main)

    echo "🚀 PMX Wizard v0.1.1 for Proxmox"
    echo "=============================================="

    # Show debug status if enabled
    if [ "$DEBUG_ENABLED" = "true" ] || [ "$DEBUG_FILE_ENABLED" = "true" ]; then
        show_debug_status
        echo ""
    fi

    # Initialize logging
    info_log "Starting PMX Wizard v0.1.1 for Proxmox"
    debug_log "Command line arguments processed"
    debug_log "Debug enabled: $DEBUG_ENABLED, File debug: $DEBUG_FILE_ENABLED"

    # Check and auto-install dependencies
    if ! check_dependencies; then
        if [ "$OUTPUT_MODE" = "wizard" ] && auto_install_dependencies; then
            :   # installed
        else
            error_log "Missing required tools. Install with:"
            error_log "  sudo apt-get update && sudo apt-get install -y ${MISSING_PACKAGES[*]}"
            exit 1
        fi
    fi

    # Detect Proxmox environment
    detect_proxmox_environment

    # Try to authenticate with Proxmox
    if [ "$DRY_RUN" = true ]; then
        debug_log "dry-run: skipping authentication"
    elif authenticate_proxmox; then
        echo "✅ Proxmox connection established ($AUTH_METHOD)"
        if [ -n "$PROXMOX_HOST" ]; then
            echo "📡 Connected to: $PROXMOX_HOST"
        elif [ -n "$PROXMOX_NODE" ]; then
            echo "📡 Connected to node: $PROXMOX_NODE"
        fi
        if ! check_pve_version; then
            echo "❌ Proxmox VE $PVE_VERSION is older than the minimum supported version $MIN_PVE_VERSION" >&2
            echo "   Upgrade Proxmox VE, or set MIN_PVE_VERSION to override (unsupported)" >&2
            exit 1
        fi
    else
        echo "⚠️  No Proxmox connection available"
        echo "   Some VM management features will be limited"
        echo "   To enable full functionality, configure:"
        echo "   • PROXMOX_HOST, PROXMOX_USER, PROXMOX_PASSWORD"
        echo "   • Or PROXMOX_TOKEN_ID, PROXMOX_TOKEN_SECRET"
        echo "   • Or run on a Proxmox VE node"
    fi
    echo ""

    # Initialize image catalog (create default catalog files if needed)
    init_image_catalog

    # Initialize cloud-init templates (create default templates if needed)
    initialize_cloudinit_templates

    # Initialize network templates (create default templates if needed)
    initialize_network_templates

    # Show mode indicator for CLI mode
    if [ "$OUTPUT_MODE" = "cli" ]; then
        echo ""
        echo "🤖 Running in CLI mode (non-interactive)"
        echo ""
    fi

    if [ "$DISCOVER_MODE" = true ]; then
        run_discover_mode
        exit $?
    fi
    if [ "$INFO_MODE" = true ]; then
        run_vm_info_mode
        exit $?
    fi

    # Check if delete-only mode is enabled
    if [ "$DELETE_ONLY_MODE" = true ]; then
        run_delete_only_mode
        exit $?
    fi

    # Run wizard or use command line mode
    if [ "$USE_WIZARD" = true ]; then
        echo "🧙‍♂️ Starting Enhanced PMX Wizard for Proxmox..."
        echo ""

        # Main wizard loop - allows returning to main menu
        while true; do
            if run_wizard; then
                if [ "$OUTPUT_MODE" = "cli" ]; then
                    echo "✅ Configuration completed via wizard."
                fi

                # Validate configuration before proceeding
                if ! validate_configuration; then
                    echo "❌ Configuration validation failed."
                    # Return to main menu instead of exiting
                    continue
                fi

                # CRITICAL: Check for VM ID conflicts BEFORE final confirmation
                # This prevents API failures during VM creation
                if [ "$OUTPUT_MODE" = "cli" ]; then
                    echo "🔍 Checking for VM ID conflicts..."
                fi
                if ! vm_conflict_resolution "$VMID" "$VMNAME"; then
                    # User cancelled or chose to exit
                    if [ "$OUTPUT_MODE" = "cli" ]; then
                        echo "🚫 VM creation cancelled by user."
                    fi
                    # Return to main menu instead of exiting
                    continue
                fi

            # Ask for final confirmation before creating VM
            if ui_confirm "🚀 Final Confirmation" \
                          "Ready to create VM '$VMNAME' (ID: $VMID)?\n\nThis will:\n• Download cloud image if needed\n• Create and configure the VM\n• Start the VM\n\nProceed?"; then

                # Auto-save configuration BEFORE VM creation
                # This ensures configuration is saved even if VM creation fails
                debug_log "Auto-saving configuration before VM creation"
                save_config "false"  # Don't show dialog
                debug_log "Configuration auto-saved to $CONFIG_FILE"

                if [ "$OUTPUT_MODE" = "cli" ]; then
                    echo "🔧 Creating VM with enhanced monitoring..."
                fi

                # Create VM with progress tracking (includes VM deletion safety check)
                if create_vm_with_progress; then
                    # Determine execution mode
                    local execution_mode=$(detect_execution_mode)

                    # Show success message
                    if [ "$execution_mode" = "local" ]; then
                        ui_msg "🎉 Success!" \
                               "VM '$VMNAME' (ID: $VMID) created successfully!\n\n🖥️  Console: qm terminal $VMID\n🔌 Exit console: Ctrl+O\n📊 Status: qm status $VMID"
                    else
                        local cli_success_msg="VM '$VMNAME' (ID: $VMID) created successfully!\n\n"
                        cli_success_msg+="📊 Status and console: Proxmox web interface\n\n"
                        cli_success_msg+="Note: Console access requires local execution or SSH to the Proxmox node."
                        ui_msg "🎉 Success!" "$cli_success_msg"
                    fi

                    # Offer to save configuration as template
                    if ui_confirm "Save Configuration" "Would you like to save this configuration as a template for future use?"; then
                        local template_name
                        if template_name=$(ui_input "Save Template" \
                               "Enter a name for this template:\n\n(This will be saved to ~/.pmx-wizard/templates/)" "${VMNAME}-template") && [ -n "$template_name" ]; then
                            # Save to templates directory
                            save_vm_template_to_file "$template_name"
                            ui_msg "Template Saved" \
                                   "Configuration saved as template: $template_name\n\nLocation: $TEMPLATE_DIR/${template_name}.conf\n\nYou can use this template from:\n• Main menu → Create VM from template (direct)\n• Main menu → Template Management → Load Template"
                        fi
                    fi

                    # Offer to show VM status (API read, every mode)
                    if ui_confirm "VM Status" "Would you like to see the VM status now?"; then
                        local vm_status
                        vm_status=$(get_vm_current_status "$VMID" qemu "${TARGET_NODE:-$PROXMOX_NODE}")
                        ui_msg "VM Status" "VM $VMID ($VMNAME): $vm_status"
                    fi

                    # Offer to return to main menu or exit
                    if ui_confirm "Next Action" "Would you like to return to the main menu?\n\n(No will exit the wizard)"; then
                        # Return to main menu (loop back to show_welcome)
                        if [ "$OUTPUT_MODE" = "cli" ]; then
                            echo "↩️  Returning to main menu..."
                        fi
                        continue
                    else
                        exit 0
                    fi
                else
                    ui_msg "❌ Error" \
                           "VM creation failed. Please check:\n\n• Console output for error details\n• Storage availability\n• Network configuration\n• Permissions"
                    # Return to main menu instead of exiting
                    continue
                fi
            else
                if [ "$OUTPUT_MODE" = "cli" ]; then
                    echo "🚫 VM creation cancelled by user."
                fi
                # Return to main menu instead of exiting
                continue
            fi
        else
            # User chose to return to main menu from wizard steps
            # This is normal behavior when clicking "Yes" on navigation dialog
            if [ "$OUTPUT_MODE" = "cli" ]; then
                echo "↩️  Returning to main menu..."
            fi
            continue
        fi
    done
    else
        # CLI mode - non-interactive execution
        run_cli_mode
    fi
}

# Set up signal handlers for clean exit
trap cleanup_temp_files EXIT
trap 'cleanup_and_exit 130' INT  # Ctrl+C
trap 'cleanup_and_exit 143' TERM # Termination signal

# Run main function with all arguments
main "$@"

# If we reach here, exit cleanly
cleanup_and_exit 0
