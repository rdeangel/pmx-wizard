# shellcheck shell=bash
# lib/network.sh — CIDR math, network templates and config. Sourced by pmx-wizard.sh; not executable on its own.
# Save network configuration as template
save_network_template() {
    local template_name
    template_name=$(ui_input "Save Network Template" "Enter template name:")
    [[ $? -ne 0 ]] && return 1

    if [[ -z "$template_name" ]]; then
        ui_msg "" "Error: Template name cannot be empty."
        return 1
    fi

    local template_file="$NETWORK_TEMPLATE_DIR/${template_name}.conf"

    secure_truncate "$template_file"
    ( umask 077
    cat > "$template_file" << EOF
# Network Template: $template_name
# Created: $(date)
NETWORK_TYPE="$NETWORK_TYPE"
BRIDGE="$BRIDGE"
IPV4_ADDRESS="$IPV4_ADDRESS"
IPV4_PREFIX="$IPV4_PREFIX"
IPV4_GATEWAY="$IPV4_GATEWAY"
IPV4_DNS1="$IPV4_DNS1"
IPV4_DNS2="$IPV4_DNS2"
DNS_SEARCH="$DNS_SEARCH"
MTU="$MTU"
VLAN_TAG="$VLAN_TAG"
VMMAC="$VMMAC"
EOF
    )
    chmod 600 "$template_file" 2>/dev/null

    ui_msg "Template Saved" "Network template '$template_name' saved successfully!"
}

# Load network template - Updated to support simple and advanced templates
load_network_template() {
    # Determine default template type based on current configuration
    local default_template_type="${NETWORK_TEMPLATE_TYPE:-simple}"

    # First, ask user which type of template they want
    local template_type
    template_type=$(ui_menu --default "$default_template_type" "Network Template Type" "Choose template type:\n\n📄 Simple = Wizard-based (modify values)\n⚙️  Advanced = Direct YAML (ready to use)" "simple" "📄 Simple Templates - Wizard-based" "advanced" "⚙️  Advanced Templates - Direct YAML")

    if [[ $? -ne 0 ]]; then
        return 1
    fi

    if [[ "$template_type" == "simple" ]]; then
        load_simple_network_template
    else
        load_advanced_network_template
    fi
}

# Load simple network template
load_simple_network_template() {
    local templates=()
    local template_files=()

    # Find available simple templates
    if [[ -d "$NETWORK_TEMPLATE_SIMPLE_DIR" ]]; then
        while IFS= read -r -d '' file; do
            local basename=$(basename "$file" .conf)
            local desc="Network template"
            # Try to get description from metadata
            if [[ -f "$NETWORK_TEMPLATE_METADATA_DIR/${basename}.meta" ]]; then
                desc=$(grep "^DESCRIPTION=" "$NETWORK_TEMPLATE_METADATA_DIR/${basename}.meta" | cut -d'"' -f2)
            fi
            templates+=("$basename" "📄 $desc")
            template_files+=("$file")
        done < <(find "$NETWORK_TEMPLATE_SIMPLE_DIR" -name "*.conf" -print0 2>/dev/null)
    fi

    if [[ ${#templates[@]} -eq 0 ]]; then
        ui_msg "" "No simple templates found.\n\nTemplates should auto-create on startup.\nCheck: ~/.pmx-wizard/network-templates/simple/"
        return 1
    fi

    # Determine default item based on previously selected template
    local default_item=""
    if [[ "$NETWORK_TEMPLATE_TYPE" == "simple" ]] && [[ -n "$NETWORK_TEMPLATE_NAME" ]]; then
        default_item="$NETWORK_TEMPLATE_NAME"
    fi

    local selected_template
    if [[ -n "$default_item" ]]; then
        selected_template=$(ui_menu --default "$default_item" "Load Simple Network Template" "Choose a simple template:" "${templates[@]}")
    else
        selected_template=$(ui_menu "Load Simple Network Template" "Choose a simple template:" "${templates[@]}")
    fi
    [[ $? -ne 0 ]] && return 1

    # Find the corresponding file
    local template_file=""
    for i in "${!templates[@]}"; do
        if [[ "${templates[$i]}" == "$selected_template" ]]; then
            local file_index=$((i / 2))
            template_file="${template_files[$file_index]}"
            break
        fi
    done

    if [[ -f "$template_file" ]]; then
        load_kv_config "$template_file" || return 1

        # Set network template tracking variables
        NETWORK_CONFIG_MODE="simple_template"
        NETWORK_TEMPLATE_NAME="$selected_template"
        NETWORK_TEMPLATE_TYPE="simple"

        ui_msg "Template Loaded" "Simple template '$selected_template' loaded!\n\nType: $NETWORK_TYPE\nBridge: $BRIDGE\nMTU: $MTU\n\nYou can modify these values in the wizard."
    else
        ui_msg "" "Error: Template file not found."
        return 1
    fi
}

# Load advanced network template
load_advanced_network_template() {
    local templates=()
    local template_files=()

    # Find available advanced templates
    if [[ -d "$NETWORK_TEMPLATE_ADVANCED_DIR" ]]; then
        while IFS= read -r -d '' file; do
            local basename=$(basename "$file" .yaml)
            local desc="Advanced network template"
            # Try to get description from metadata
            if [[ -f "$NETWORK_TEMPLATE_METADATA_DIR/${basename}.meta" ]]; then
                desc=$(grep "^DESCRIPTION=" "$NETWORK_TEMPLATE_METADATA_DIR/${basename}.meta" | cut -d'"' -f2)
            fi
            templates+=("$basename" "⚙️  $desc")
            template_files+=("$file")
        done < <(find "$NETWORK_TEMPLATE_ADVANCED_DIR" -name "*.yaml" -print0 2>/dev/null)
    fi

    if [[ ${#templates[@]} -eq 0 ]]; then
        ui_msg "" "No advanced templates found.\n\nTemplates should auto-create on startup.\nCheck: ~/.pmx-wizard/network-templates/advanced/"
        return 1
    fi

    # Determine default item based on previously selected template
    local default_item=""
    if [[ "$NETWORK_TEMPLATE_TYPE" == "advanced" ]] && [[ -n "$NETWORK_TEMPLATE_NAME" ]]; then
        default_item="$NETWORK_TEMPLATE_NAME"
    fi

    local selected_template
    if [[ -n "$default_item" ]]; then
        selected_template=$(ui_menu --default "$default_item" "Load Advanced Network Template" "Choose an advanced template:\n\nThese templates contain complete YAML configurations." "${templates[@]}")
    else
        selected_template=$(ui_menu "Load Advanced Network Template" "Choose an advanced template:\n\nThese templates contain complete YAML configurations." "${templates[@]}")
    fi
    [[ $? -ne 0 ]] && return 1

    # Find the corresponding file
    local template_file=""
    for i in "${!templates[@]}"; do
        if [[ "${templates[$i]}" == "$selected_template" ]]; then
            local file_index=$((i / 2))
            template_file="${template_files[$file_index]}"
            break
        fi
    done

    if [[ ! -f "$template_file" ]]; then
        ui_msg "" "Error: Template file not found."
        return 1
    fi

    # Validate YAML syntax
    if ! validate_advanced_template "$template_file"; then
        ui_msg "Invalid Template" "The selected template has invalid YAML syntax.\n\nPlease check the template file:\n$template_file"
        return 1
    fi

    # Show preview
    local preview_text=$(head -30 "$template_file")
    if ui_confirm "Preview: $selected_template" "$preview_text\n\n... (showing first 30 lines)\n\nUse this advanced template?"; then

        # Store the template file path for later use
        NETWORK_TEMPLATE_FILE="$template_file"

        # Check if template contains IP address placeholders
        local has_ipv4_placeholder=false
        local has_ipv6_placeholder=false
        local has_gateway_placeholder=false
        local has_ipv6_gateway_placeholder=false
        local has_ipv4_prefix_placeholder=false
        local has_ipv6_prefix_placeholder=false

        if grep -q '\${IPV4_ADDRESS}' "$template_file"; then
            has_ipv4_placeholder=true
        fi

        if grep -q '\${IPV6_ADDRESS}' "$template_file"; then
            has_ipv6_placeholder=true
        fi

        if grep -q '\${IPV4_GATEWAY}' "$template_file"; then
            has_gateway_placeholder=true
        fi

        if grep -q '\${IPV6_GATEWAY}' "$template_file"; then
            has_ipv6_gateway_placeholder=true
        fi

        if grep -q '\${IPV4_PREFIX}' "$template_file"; then
            has_ipv4_prefix_placeholder=true
        fi

        if grep -q '\${IPV6_PREFIX}' "$template_file"; then
            has_ipv6_prefix_placeholder=true
        fi

        # Prompt for IP address if template requires it (MANDATORY)
        if [[ "$has_ipv4_placeholder" == "true" ]]; then
            ui_msg "⚠️  Required: IP Address" "This template REQUIRES an IPv4 address.\n\nThe template contains the placeholder: \${IPV4_ADDRESS}\n\nYou must provide an IP address to continue.\n\nVM creation will fail if this is left empty."

            while true; do
                IPV4_ADDRESS=$(ui_input "IPv4 Address (REQUIRED)" "Enter IPv4 address for this VM:\n\nExample: 192.168.1.100\n\nThis will replace \${IPV4_ADDRESS} in the template.\n\n⚠️  This field is REQUIRED." "$IPV4_ADDRESS")

                if [[ $? -ne 0 ]]; then
                    # User cancelled - show error and re-prompt
                    if ui_confirm "❌ Cannot Continue" "Template requires IP address!\n\nWithout an IP address, the VM will have broken networking.\n\nDo you want to:\n• Yes = Go back and enter IP address\n• No = Cancel template selection"; then
                        continue  # Re-prompt
                    else
                        # User wants to cancel template selection
                        ui_msg "" "Template selection cancelled.\n\nReturning to network configuration menu."
                        return 1
                    fi
                fi

                if [[ -z "$IPV4_ADDRESS" ]]; then
                    ui_msg "" "❌ Error: IP address cannot be empty.\n\nThis template requires an IP address.\nPlease enter a valid IP address."
                    continue
                fi

                # Basic IP validation
                if ! [[ "$IPV4_ADDRESS" =~ ^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$ ]]; then
                    ui_msg "" "❌ Error: Invalid IP address format.\n\nPlease use xxx.xxx.xxx.xxx format.\n\nExample: 192.168.1.100"
                    continue
                fi

                IPV4_ADDRESS_OVERRIDE="true"
                break
            done
        fi

        # Prompt for IPv6 address if template requires it (MANDATORY)
        if [[ "$has_ipv6_placeholder" == "true" ]]; then
            ui_msg "⚠️  Required: IPv6 Address" "This template REQUIRES an IPv6 address.\n\nThe template contains the placeholder: \${IPV6_ADDRESS}\n\nYou must provide an IPv6 address to continue.\n\nVM creation will fail if this is left empty."

            while true; do
                IPV6_ADDRESS=$(ui_input "IPv6 Address (REQUIRED)" "Enter IPv6 address for this VM:\n\nExample: 2001:db8::100\n\nThis will replace \${IPV6_ADDRESS} in the template.\n\n⚠️  This field is REQUIRED." "$IPV6_ADDRESS")

                if [[ $? -ne 0 ]]; then
                    # User cancelled - show error and re-prompt
                    if ui_confirm "❌ Cannot Continue" "Template requires IPv6 address!\n\nWithout an IPv6 address, the VM will have broken networking.\n\nDo you want to:\n• Yes = Go back and enter IPv6 address\n• No = Cancel template selection"; then
                        continue  # Re-prompt
                    else
                        # User wants to cancel template selection
                        ui_msg "" "Template selection cancelled.\n\nReturning to network configuration menu."
                        return 1
                    fi
                fi

                if [[ -z "$IPV6_ADDRESS" ]]; then
                    ui_msg "" "❌ Error: IPv6 address cannot be empty.\n\nThis template requires an IPv6 address.\nPlease enter a valid IPv6 address."
                    continue
                fi

                # Basic IPv6 validation
                if ! [[ "$IPV6_ADDRESS" =~ : ]]; then
                    ui_msg "" "❌ Error: Invalid IPv6 address format.\n\nIPv6 addresses must contain colons (:)\n\nExample: 2001:db8::100"
                    continue
                fi

                break
            done
        fi

        # Prompt for IPv4 prefix if template requires it (MANDATORY)
        if [[ "$has_ipv4_prefix_placeholder" == "true" ]]; then
            ui_msg "⚠️  Required: IPv4 Prefix" "This template REQUIRES an IPv4 subnet prefix.\n\nThe template contains the placeholder: \${IPV4_PREFIX} or \${IPV4_PREFIX}\n\nYou must provide a prefix length to continue.\n\nVM creation will fail if this is left empty."

            while true; do
                IPV4_PREFIX=$(ui_input "IPv4 Prefix Length (REQUIRED)" "Enter IPv4 subnet prefix length:\n\nCommon values:\n• 24 = /24 (255.255.255.0) - 254 hosts\n• 16 = /16 (255.255.0.0) - 65,534 hosts\n• 8 = /8 (255.0.0.0) - 16,777,214 hosts\n\nEnter number only (without /):\n\n⚠️  This field is REQUIRED." "$IPV4_PREFIX")

                if [[ $? -ne 0 ]]; then
                    # User cancelled - show error and re-prompt
                    if ui_confirm "❌ Cannot Continue" "Template requires IPv4 prefix!\n\nWithout a prefix, the VM will have broken networking.\n\nDo you want to:\n• Yes = Go back and enter prefix\n• No = Cancel template selection"; then
                        continue  # Re-prompt
                    else
                        # User wants to cancel template selection
                        ui_msg "" "Template selection cancelled.\n\nReturning to network configuration menu."
                        return 1
                    fi
                fi

                if [[ -z "$IPV4_PREFIX" ]]; then
                    ui_msg "" "❌ Error: Prefix cannot be empty.\n\nThis template requires a prefix length.\nPlease enter a valid prefix (1-32)."
                    continue
                fi

                # Validate prefix length (1-32)
                if ! [[ "$IPV4_PREFIX" =~ ^[0-9]+$ ]] || [ "$IPV4_PREFIX" -lt 1 ] || [ "$IPV4_PREFIX" -gt 32 ]; then
                    ui_msg "" "❌ Error: Invalid prefix length.\n\nMust be a number between 1 and 32.\n\nExample: 24"
                    continue
                fi

                IPV4_PREFIX_OVERRIDE="true"
                break
            done
        fi

        # Prompt for IPv6 prefix if template requires it (MANDATORY)
        if [[ "$has_ipv6_prefix_placeholder" == "true" ]]; then
            ui_msg "⚠️  Required: IPv6 Prefix" "This template REQUIRES an IPv6 subnet prefix.\n\nThe template contains the placeholder: \${IPV6_PREFIX}\n\nYou must provide a prefix length to continue.\n\nVM creation will fail if this is left empty."

            while true; do
                IPV6_PREFIX=$(ui_input "IPv6 Prefix Length (REQUIRED)" "Enter IPv6 subnet prefix length:\n\nCommon values:\n• 64 = /64 (standard subnet)\n• 48 = /48 (site prefix)\n• 56 = /56 (ISP allocation)\n\nEnter number only (without /):\n\n⚠️  This field is REQUIRED." "$IPV6_PREFIX")

                if [[ $? -ne 0 ]]; then
                    # User cancelled - show error and re-prompt
                    if ui_confirm "❌ Cannot Continue" "Template requires IPv6 prefix!\n\nWithout a prefix, the VM will have broken networking.\n\nDo you want to:\n• Yes = Go back and enter prefix\n• No = Cancel template selection"; then
                        continue  # Re-prompt
                    else
                        # User wants to cancel template selection
                        ui_msg "" "Template selection cancelled.\n\nReturning to network configuration menu."
                        return 1
                    fi
                fi

                if [[ -z "$IPV6_PREFIX" ]]; then
                    ui_msg "" "❌ Error: Prefix cannot be empty.\n\nThis template requires a prefix length.\nPlease enter a valid prefix (1-128)."
                    continue
                fi

                # Validate prefix length (1-128)
                if ! [[ "$IPV6_PREFIX" =~ ^[0-9]+$ ]] || [ "$IPV6_PREFIX" -lt 1 ] || [ "$IPV6_PREFIX" -gt 128 ]; then
                    ui_msg "" "❌ Error: Invalid prefix length.\n\nMust be a number between 1 and 128.\n\nExample: 64"
                    continue
                fi

                break
            done
        fi

        # Prompt for IPv4 gateway if template requires it (MANDATORY)
        if [[ "$has_gateway_placeholder" == "true" ]]; then
            ui_msg "⚠️  Required: IPv4 Gateway" "This template REQUIRES an IPv4 gateway.\n\nThe template contains the placeholder: \${IPV4_GATEWAY}\n\nYou must provide a gateway address to continue.\n\nVM creation will fail if this is left empty."

            while true; do
                IPV4_GATEWAY=$(ui_input "IPv4 Gateway (REQUIRED)" "Enter IPv4 gateway address:\n\nExample: 192.168.1.1\n\nThis will replace \${IPV4_GATEWAY} in the template.\n\n⚠️  This field is REQUIRED." "$IPV4_GATEWAY")

                if [[ $? -ne 0 ]]; then
                    # User cancelled - show error and re-prompt
                    if ui_confirm "❌ Cannot Continue" "Template requires IPv4 gateway!\n\nWithout a gateway, the VM will have broken networking.\n\nDo you want to:\n• Yes = Go back and enter gateway\n• No = Cancel template selection"; then
                        continue  # Re-prompt
                    else
                        # User wants to cancel template selection
                        ui_msg "" "Template selection cancelled.\n\nReturning to network configuration menu."
                        return 1
                    fi
                fi

                if [[ -z "$IPV4_GATEWAY" ]]; then
                    ui_msg "" "❌ Error: Gateway cannot be empty.\n\nThis template requires a gateway address.\nPlease enter a valid gateway."
                    continue
                fi

                # Basic IP validation
                if ! [[ "$IPV4_GATEWAY" =~ ^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$ ]]; then
                    ui_msg "" "❌ Error: Invalid gateway format.\n\nPlease use xxx.xxx.xxx.xxx format.\n\nExample: 192.168.1.1"
                    continue
                fi

                break
            done
        fi

        # Prompt for IPv6 gateway if template requires it (MANDATORY)
        if [[ "$has_ipv6_gateway_placeholder" == "true" ]]; then
            ui_msg "⚠️  Required: IPv6 Gateway" "This template REQUIRES an IPv6 gateway.\n\nThe template contains the placeholder: \${IPV6_GATEWAY}\n\nYou must provide a gateway address to continue.\n\nVM creation will fail if this is left empty."

            while true; do
                IPV6_GATEWAY=$(ui_input "IPv6 Gateway (REQUIRED)" "Enter IPv6 gateway address:\n\nExample: 2001:db8::1\n\nThis will replace \${IPV6_GATEWAY} in the template.\n\n⚠️  This field is REQUIRED." "$IPV6_GATEWAY")

                if [[ $? -ne 0 ]]; then
                    # User cancelled - show error and re-prompt
                    if ui_confirm "❌ Cannot Continue" "Template requires IPv6 gateway!\n\nWithout a gateway, the VM will have broken networking.\n\nDo you want to:\n• Yes = Go back and enter gateway\n• No = Cancel template selection"; then
                        continue  # Re-prompt
                    else
                        # User wants to cancel template selection
                        ui_msg "" "Template selection cancelled.\n\nReturning to network configuration menu."
                        return 1
                    fi
                fi

                if [[ -z "$IPV6_GATEWAY" ]]; then
                    ui_msg "" "❌ Error: Gateway cannot be empty.\n\nThis template requires a gateway address.\nPlease enter a valid gateway."
                    continue
                fi

                # Basic IPv6 validation
                if ! [[ "$IPV6_GATEWAY" =~ : ]]; then
                    ui_msg "" "❌ Error: Invalid IPv6 gateway format.\n\nIPv6 addresses must contain colons (:)\n\nExample: 2001:db8::1"
                    continue
                fi

                break
            done
        fi

        # FINAL VALIDATION: Ensure all required placeholders have values before proceeding
        if ! validate_template_placeholders "$template_file"; then
            # Validation failed - error messages already displayed
            ui_msg "" "❌ Template validation failed!\n\nPlease provide all required values.\n\nReturning to network configuration menu."
            return 1
        fi

        # Copy the template to network-config.yaml (substitution happens in create_network_config)
        cp "$template_file" network-config.yaml

        local override_msg=""
        if [[ "$IPV4_ADDRESS_OVERRIDE" == "true" ]] || [[ -n "$IPV4_ADDRESS" ]]; then
            override_msg="\n\nIPv4: $IPV4_ADDRESS"
        fi
        if [[ -n "$IPV6_ADDRESS" ]]; then
            override_msg="${override_msg}\nIPv6: $IPV6_ADDRESS"
        fi
        if [[ -n "$IPV4_PREFIX" ]]; then
            override_msg="${override_msg}\nIPv4 Prefix: /$IPV4_PREFIX"
        fi
        if [[ -n "$IPV6_PREFIX" ]]; then
            override_msg="${override_msg}\nIPv6 Prefix: /$IPV6_PREFIX"
        fi
        if [[ -n "$IPV4_GATEWAY" ]]; then
            override_msg="${override_msg}\nIPv4 Gateway: $IPV4_GATEWAY"
        fi
        if [[ -n "$IPV6_GATEWAY" ]]; then
            override_msg="${override_msg}\nIPv6 Gateway: $IPV6_GATEWAY"
        fi

        ui_msg "✅ Template Applied" "Advanced template '$selected_template' applied successfully!${override_msg}\n\nAll required placeholders validated.\n\nThe YAML configuration will be processed during VM creation.\n\nNetwork wizard will be skipped."

        # Set network template tracking variables
        NETWORK_CONFIG_MODE="advanced_template"
        NETWORK_TEMPLATE_NAME="$selected_template"
        NETWORK_TEMPLATE_TYPE="advanced"

        # Set NETWORK_TYPE to indicate advanced template was used
        # (Advanced templates contain complete YAML, so we set a descriptive type)
        NETWORK_TYPE="advanced_template"

        return 0
    else
        return 1
    fi
}

# Validate advanced template YAML syntax
validate_advanced_template() {
    local template_file="$1"

    # Check if python3 with yaml module is available
    if command -v python3 &> /dev/null; then
        if python3 -c "import yaml" 2>/dev/null; then
            python3 << PYEOF 2>/dev/null
import yaml
with open("$template_file") as f:
    yaml.safe_load(f)
PYEOF
            return $?
        fi
    fi

    # Fallback: basic syntax check
    # Check for required keys
    if ! grep -q "version:" "$template_file"; then
        return 1
    fi

    if ! grep -qE "ethernets:|bonds:|bridges:|vlans:" "$template_file"; then
        return 1
    fi

    return 0
}

# Convert netmask to CIDR notation
netmask_to_cidr() {
    local netmask="$1"

    # If already in CIDR format (starts with /), return as-is
    if [[ "$netmask" =~ ^/ ]]; then
        echo "$netmask"
        return 0
    fi

    # If it's just a number (like "24"), add the slash
    if [[ "$netmask" =~ ^[0-9]+$ ]]; then
        echo "/$netmask"
        return 0
    fi

    # Convert dotted decimal to CIDR
    case "$netmask" in
        255.255.255.255) echo "/32" ;;
        255.255.255.254) echo "/31" ;;
        255.255.255.252) echo "/30" ;;
        255.255.255.248) echo "/29" ;;
        255.255.255.240) echo "/28" ;;
        255.255.255.224) echo "/27" ;;
        255.255.255.192) echo "/26" ;;
        255.255.255.128) echo "/25" ;;
        255.255.255.0)   echo "/24" ;;
        255.255.254.0)   echo "/23" ;;
        255.255.252.0)   echo "/22" ;;
        255.255.248.0)   echo "/21" ;;
        255.255.240.0)   echo "/20" ;;
        255.255.224.0)   echo "/19" ;;
        255.255.192.0)   echo "/18" ;;
        255.255.128.0)   echo "/17" ;;
        255.255.0.0)     echo "/16" ;;
        255.254.0.0)     echo "/15" ;;
        255.252.0.0)     echo "/14" ;;
        255.248.0.0)     echo "/13" ;;
        255.240.0.0)     echo "/12" ;;
        255.224.0.0)     echo "/11" ;;
        255.192.0.0)     echo "/10" ;;
        255.128.0.0)     echo "/9" ;;
        255.0.0.0)       echo "/8" ;;
        *)
            # If we can't convert, return as-is and hope for the best
            echo "$netmask"
            ;;
    esac
}

# Validate that all placeholders in template have corresponding variable values
validate_template_placeholders() {
    local template_file="$1"
    local errors=()

    if [[ ! -f "$template_file" ]]; then
        return 0  # No template to validate
    fi

    debug_log "Validating placeholders in template: $template_file"

    # Check for ${IPV4_ADDRESS} placeholder
    if grep -q '\${IPV4_ADDRESS}' "$template_file"; then
        if [[ -z "$IPV4_ADDRESS" ]]; then
            errors+=("IPV4_ADDRESS: Template requires IPv4 address. Use --ipv4-address parameter or provide value in wizard.")
        fi
    fi

    # Check for ${IPV6_ADDRESS} placeholder
    if grep -q '\${IPV6_ADDRESS}' "$template_file"; then
        if [[ -z "$IPV6_ADDRESS" ]]; then
            errors+=("IPV6_ADDRESS: Template requires IPv6 address. Use --ipv6-address parameter or provide value in wizard.")
        fi
    fi

    # Check for ${IPV4_PREFIX} placeholder
    if grep -q '\${IPV4_PREFIX}' "$template_file"; then
        if [[ -z "$IPV4_PREFIX" ]]; then
            errors+=("IPV4_PREFIX: Template requires IPv4 subnet prefix. Use --ipv4-prefix parameter or provide value in wizard.")
        fi
    fi

    # Check for ${IPV6_PREFIX} placeholder
    if grep -q '\${IPV6_PREFIX}' "$template_file"; then
        if [[ -z "$IPV6_PREFIX" ]]; then
            errors+=("IPV6_PREFIX: Template requires IPv6 subnet prefix. Use --ipv6-prefix parameter or provide value in wizard.")
        fi
    fi

    # Check for ${IPV4_GATEWAY} placeholder
    if grep -q '\${IPV4_GATEWAY}' "$template_file"; then
        if [[ -z "$IPV4_GATEWAY" ]]; then
            errors+=("IPV4_GATEWAY: Template requires IPv4 gateway. Use --ipv4-gateway parameter or provide value in wizard.")
        fi
    fi

    # Check for ${IPV6_GATEWAY} placeholder
    if grep -q '\${IPV6_GATEWAY}' "$template_file"; then
        if [[ -z "$IPV6_GATEWAY" ]]; then
            errors+=("IPV6_GATEWAY: Template requires IPv6 gateway. Use --ipv6-gateway parameter or provide value in wizard.")
        fi
    fi

    # If there are errors, display them and return failure
    if [[ ${#errors[@]} -gt 0 ]]; then
        echo "" >&2
        echo "❌ ERROR: Network template validation failed!" >&2
        echo "" >&2
        echo "Template: $template_file" >&2
        echo "Template name: ${NETWORK_TEMPLATE_NAME:-unknown}" >&2
        echo "" >&2
        echo "Missing required placeholder values:" >&2
        for error in "${errors[@]}"; do
            echo "  • $error" >&2
        done
        echo "" >&2
        echo "VM creation aborted to prevent broken networking." >&2
        echo "Please provide all required network parameters and try again." >&2
        echo "" >&2
        return 1
    fi

    debug_log "All template placeholders validated successfully"
    return 0
}

# Create network configuration based on settings
# VLAN_MODE: host = Proxmox tags net0 (VLAN-aware bridge); guest = netplan vlans: sub-interface (bridge is a trunk).
# Empty with a VLAN_TAG = guest: profiles saved before VLAN_MODE existed produced guest-side config.
vlan_mode_effective() { [ -n "$VLAN_TAG" ] && echo "${VLAN_MODE:-guest}"; }
# ",tag=<id>" for net0 in host mode, else nothing.
net0_vlan_opt() { [ "$(vlan_mode_effective)" = host ] && echo ",tag=$VLAN_TAG"; }
# Guest mode: the parent NIC carries no address; every line appended after this lands on vlan<id>.
write_guest_vlan_parent() {
    printf '    dhcp4: false\n    dhcp6: false\n' >> network-config.yaml
    [[ -n "$MTU" ]] && [[ "$MTU" != "1500" ]] && echo "    mtu: $MTU" >> network-config.yaml
    printf 'vlans:\n  vlan%s:\n    id: %s\n    link: primary-interface\n' "$VLAN_TAG" "$VLAN_TAG" >> network-config.yaml
}

create_network_config() {
    # Phase 1 Enhancement: Use cloud-init v2 match capabilities for flexible interface detection
    # This works across all architectures and naming schemes without hardcoding

    # If advanced template was used, copy it to network-config.yaml
    if [[ "$NETWORK_CONFIG_MODE" == "advanced_template" ]]; then
        debug_log "Advanced template mode detected: $NETWORK_TEMPLATE_NAME"

        # Determine the template file path
        local template_file=""
        if [[ -n "$NETWORK_TEMPLATE_FILE" ]] && [[ -f "$NETWORK_TEMPLATE_FILE" ]]; then
            # Use the stored path if available
            template_file="$NETWORK_TEMPLATE_FILE"
            debug_log "Using stored template file: $template_file"
        elif [[ -n "$NETWORK_TEMPLATE_NAME" ]]; then
            # Reconstruct the path from the template name
            template_file="$NETWORK_TEMPLATE_ADVANCED_DIR/${NETWORK_TEMPLATE_NAME}.yaml"
            debug_log "Reconstructing template path: $template_file"
        fi

        if [[ -f "$template_file" ]]; then
            # VALIDATION: Check that all placeholders have corresponding values
            if ! validate_template_placeholders "$template_file"; then
                # Validation failed - error messages already displayed
                exit 1
            fi

            debug_log "Copying advanced template to network-config.yaml with variable substitution"

            # Copy template and perform variable substitution
            cp "$template_file" network-config.yaml

            # Perform variable substitutions if variables are set
            if [[ -n "$IPV4_ADDRESS" ]]; then
                debug_log "Substituting \${IPV4_ADDRESS} with $IPV4_ADDRESS"
                sed -i "s/\${IPV4_ADDRESS}/$IPV4_ADDRESS/g" network-config.yaml
            fi

            if [[ -n "$IPV6_ADDRESS" ]]; then
                debug_log "Substituting \${IPV6_ADDRESS} with $IPV6_ADDRESS"
                sed -i "s/\${IPV6_ADDRESS}/$IPV6_ADDRESS/g" network-config.yaml
            fi

            if [[ -n "$IPV4_GATEWAY" ]]; then
                debug_log "Substituting \${IPV4_GATEWAY} with $IPV4_GATEWAY"
                sed -i "s/\${IPV4_GATEWAY}/$IPV4_GATEWAY/g" network-config.yaml
            fi

            if [[ -n "$IPV6_GATEWAY" ]]; then
                debug_log "Substituting \${IPV6_GATEWAY} with $IPV6_GATEWAY"
                sed -i "s/\${IPV6_GATEWAY}/$IPV6_GATEWAY/g" network-config.yaml
            fi

            # Substitute subnet prefix placeholders
            if [[ -n "$IPV4_PREFIX" ]]; then
                debug_log "Substituting \${IPV4_PREFIX} with $IPV4_PREFIX"
                sed -i "s/\${IPV4_PREFIX}/$IPV4_PREFIX/g" network-config.yaml
            fi

            if [[ -n "$IPV6_PREFIX" ]]; then
                debug_log "Substituting \${IPV6_PREFIX} with $IPV6_PREFIX"
                sed -i "s/\${IPV6_PREFIX}/$IPV6_PREFIX/g" network-config.yaml
            fi

            if [[ -f "network-config.yaml" ]]; then
                debug_log "Advanced template copied and substituted successfully"
                return 0
            else
                debug_log "ERROR: Failed to copy advanced template"
                echo "⚠️  Warning: Failed to copy advanced network template" >&2
            fi
        else
            debug_log "ERROR: Advanced template file not found: $template_file"
            echo "⚠️  Warning: Advanced network template file not found: $template_file" >&2
        fi

        # If we get here, something went wrong, but continue with default config
        echo "⚠️  Falling back to default network configuration" >&2
    fi

    if [[ "$NETWORK_TYPE" == "static" ]]; then
        # Use direct prefix (no conversion needed)
        local ipv4_prefix="${IPV4_PREFIX}"

        # Ensure prefix has leading slash
        if [[ -n "$ipv4_prefix" ]] && [[ ! "$ipv4_prefix" =~ ^/ ]]; then
            ipv4_prefix="/$ipv4_prefix"
        fi

        # Create static network configuration
        cat << EOF > network-config.yaml
version: 2
ethernets:
  primary-interface:
EOF

        # Add match criteria based on available information
        if [[ -n "$VMMAC" ]]; then
            # If MAC address is specified, use it for precise matching
            cat << EOF >> network-config.yaml
    match:
      macaddress: "$VMMAC"
EOF
        else
            # Match any Ethernet interface (en* for predictable names like ens18, eth* for traditional names like eth0)
            cat << EOF >> network-config.yaml
    match:
      name: "e*"
EOF
        fi
        [ "$(vlan_mode_effective)" = guest ] && write_guest_vlan_parent

        # Determine DHCP settings based on IPv6 configuration
        local dhcp6_setting="false"
        if [[ "$IPV6_ENABLED" == "true" ]] && [[ -z "$IPV6_ADDRESS" ]]; then
            dhcp6_setting="true"  # Enable DHCPv6 if IPv6 is enabled but no static address
        fi

        # Add IPv4 address configuration
        cat << EOF >> network-config.yaml
    dhcp4: false
    dhcp6: $dhcp6_setting
    addresses:
EOF

        # Add IPv4 address
        if [[ -n "$IPV4_ADDRESS" ]]; then
            echo "      - ${IPV4_ADDRESS}${ipv4_prefix}" >> network-config.yaml
        fi

        # Add IPv6 address if configured
        if [[ "$IPV6_ENABLED" == "true" ]] && [[ -n "$IPV6_ADDRESS" ]]; then
            local ipv6_prefix="${IPV6_PREFIX:-64}"
            echo "      - ${IPV6_ADDRESS}/${ipv6_prefix}" >> network-config.yaml
        fi

        # Add gateways
        if [[ -n "$IPV4_GATEWAY" ]]; then
            echo "    gateway4: $IPV4_GATEWAY" >> network-config.yaml
        fi

        if [[ "$IPV6_ENABLED" == "true" ]] && [[ -n "$IPV6_GATEWAY" ]]; then
            echo "    gateway6: $IPV6_GATEWAY" >> network-config.yaml
        fi

        # Add nameservers section if DNS servers are specified (IPv4 or IPv6)
        if [[ -n "$IPV4_DNS1" ]] || [[ -n "$IPV4_DNS2" ]] || [[ -n "$IPV6_DNS1" ]] || [[ -n "$IPV6_DNS2" ]]; then
            cat << EOF >> network-config.yaml
    nameservers:
      addresses:
EOF
            # Add IPv4 DNS servers (only if specified)
            [[ -n "$IPV4_DNS1" ]] && echo "        - $IPV4_DNS1" >> network-config.yaml
            [[ -n "$IPV4_DNS2" ]] && echo "        - $IPV4_DNS2" >> network-config.yaml

            # Add IPv6 DNS servers (only if specified)
            [[ -n "$IPV6_DNS1" ]] && echo "        - $IPV6_DNS1" >> network-config.yaml
            [[ -n "$IPV6_DNS2" ]] && echo "        - $IPV6_DNS2" >> network-config.yaml

            # Add DNS search domains if specified
            if [[ -n "$DNS_SEARCH" ]]; then
                cat << EOF >> network-config.yaml
      search:
        - $DNS_SEARCH
EOF
            fi
        fi

        # Add MTU if specified and not default
        if [[ -n "$MTU" ]] && [[ "$MTU" != "1500" ]]; then
            echo "    mtu: $MTU" >> network-config.yaml
        fi
    else
        # Create DHCP network configuration (default)
        local dhcp6_setting="false"
        if [[ "$IPV6_ENABLED" == "true" ]]; then
            dhcp6_setting="true"
        fi

        # If MAC is provided, match by MAC; otherwise define both ens18 and eth0 so
        # systemd-networkd (Amazon Linux, RHEL) and Netplan (Ubuntu, Debian) match
        # the real interface at stage 1 without falling back to a dummy "primary-interface" name.
        if [ "$(vlan_mode_effective)" = guest ]; then
            # One parent (a vlan can link to only one ethernets key), matched by MAC or any e* NIC.
            printf 'version: 2\nethernets:\n  primary-interface:\n    match:\n' > network-config.yaml
            if [[ -n "$VMMAC" ]]; then
                echo "      macaddress: \"$VMMAC\"" >> network-config.yaml
            else
                echo '      name: "e*"' >> network-config.yaml
            fi
            write_guest_vlan_parent
            printf '    dhcp4: true\n    dhcp6: %s\n' "$dhcp6_setting" >> network-config.yaml
        elif [[ -n "$VMMAC" ]]; then
            cat << EOF > network-config.yaml
version: 2
ethernets:
  primary-interface:
    match:
      macaddress: "$VMMAC"
    dhcp4: true
    dhcp6: $dhcp6_setting
EOF
        else
            cat << EOF > network-config.yaml
version: 2
ethernets:
  ens18:
    match:
      name: "en*"
    dhcp4: true
    dhcp6: $dhcp6_setting
  eth0:
    match:
      name: "eth*"
    dhcp4: true
    dhcp6: $dhcp6_setting
EOF
        fi

        # Add MTU if specified and not default
        if [[ -n "$MTU" ]] && [[ "$MTU" != "1500" ]]; then
            echo "    mtu: $MTU" >> network-config.yaml
        fi
    fi

    debug_log "Network configuration created: NETWORK_TYPE=$NETWORK_TYPE, MAC=$VMMAC, VLAN_TAG=$VLAN_TAG, VLAN_MODE=$(vlan_mode_effective), MTU=$MTU, DNS_SEARCH=$DNS_SEARCH"
}

# Initialize network templates
initialize_network_templates() {
    # Create default network templates if they don't exist

    # Simple Template: DHCP Default
    if [[ ! -f "$NETWORK_TEMPLATE_SIMPLE_DIR/dhcp-default.conf" ]]; then
        cat > "$NETWORK_TEMPLATE_SIMPLE_DIR/dhcp-default.conf" << 'EOF'
# Network Template: DHCP Default
# Type: simple
# Description: Basic DHCP configuration with qemu-guest-agent
NETWORK_TYPE="dhcp"
BRIDGE="vmbr0"
IPV4_ADDRESS=""
IPV4_PREFIX="24"
IPV4_GATEWAY=""
IPV4_DNS1=""
IPV4_DNS2=""
DNS_SEARCH=""
MTU="1500"
VLAN_TAG=""
VMMAC=""
EOF
        # Save metadata
        cat > "$NETWORK_TEMPLATE_METADATA_DIR/dhcp-default.meta" << 'EOF'
NAME="dhcp-default"
TYPE="simple"
DESCRIPTION="Basic DHCP configuration with qemu-guest-agent"
CREATED="$(date '+%Y-%m-%d %H:%M:%S')"
EOF
    fi

    # Simple Template: Datacenter Static
    if [[ ! -f "$NETWORK_TEMPLATE_SIMPLE_DIR/datacenter-static.conf" ]]; then
        cat > "$NETWORK_TEMPLATE_SIMPLE_DIR/datacenter-static.conf" << 'EOF'
# Network Template: Datacenter Static
# Type: simple
# Description: IPv4 address configuration for datacenter use
NETWORK_TYPE="static"
BRIDGE="vmbr0"
IPV4_ADDRESS="192.168.1.100"
IPV4_PREFIX="24"
IPV4_GATEWAY="192.168.1.1"
IPV4_DNS1="8.8.8.8"
IPV4_DNS2="8.8.4.4"
DNS_SEARCH="local"
MTU="1500"
VLAN_TAG=""
VMMAC=""
EOF
        # Save metadata
        cat > "$NETWORK_TEMPLATE_METADATA_DIR/datacenter-static.meta" << 'EOF'
NAME="datacenter-static"
TYPE="simple"
DESCRIPTION="IPv4 address configuration for datacenter use"
CREATED="$(date '+%Y-%m-%d %H:%M:%S')"
EOF
    fi

    # Advanced Template: Bonded LACP
    if [[ ! -f "$NETWORK_TEMPLATE_ADVANCED_DIR/bonded-lacp.yaml" ]]; then
        cat > "$NETWORK_TEMPLATE_ADVANCED_DIR/bonded-lacp.yaml" << 'EOF'
# Network Template: Bonded LACP
# Type: advanced
# Description: LACP bonding for high availability and bandwidth aggregation
version: 2
ethernets:
  eth0:
    match:
      name: "en*"
    dhcp4: false
    dhcp6: false
  eth1:
    match:
      macaddress: "52:54:00:12:34:57"
    dhcp4: false
    dhcp6: false

bonds:
  bond0:
    interfaces:
      - eth0
      - eth1
    parameters:
      mode: 802.3ad
      lacp-rate: fast
      mii-monitor-interval: 100
      transmit-hash-policy: layer3+4
    dhcp4: true
    dhcp6: false
    mtu: 1500
EOF
        # Save metadata
        cat > "$NETWORK_TEMPLATE_METADATA_DIR/bonded-lacp.meta" << 'EOF'
NAME="bonded-lacp"
TYPE="advanced"
DESCRIPTION="LACP bonding for high availability and bandwidth aggregation"
CREATED="$(date '+%Y-%m-%d %H:%M:%S')"
EOF
    fi

    # Advanced Template: Bridge with VLANs
    if [[ ! -f "$NETWORK_TEMPLATE_ADVANCED_DIR/bridge-vlans.yaml" ]]; then
        cat > "$NETWORK_TEMPLATE_ADVANCED_DIR/bridge-vlans.yaml" << 'EOF'
# Network Template: Bridge with VLANs
# Type: advanced
# Description: Bridge configuration with multiple VLAN interfaces
version: 2
ethernets:
  eth0:
    match:
      name: "en*"
    dhcp4: false
    dhcp6: false

bridges:
  br0:
    interfaces:
      - eth0
    dhcp4: true
    dhcp6: false
    mtu: 1500

vlans:
  vlan10:
    id: 10
    link: br0
    addresses:
      - 10.0.10.100/24
  vlan20:
    id: 20
    link: br0
    addresses:
      - 10.0.20.100/24
  vlan30:
    id: 30
    link: br0
    addresses:
      - 10.0.30.100/24
EOF
        # Save metadata
        cat > "$NETWORK_TEMPLATE_METADATA_DIR/bridge-vlans.meta" << 'EOF'
NAME="bridge-vlans"
TYPE="advanced"
DESCRIPTION="Bridge configuration with multiple VLAN interfaces"
CREATED="$(date '+%Y-%m-%d %H:%M:%S')"
EOF
    fi

    # Advanced Template: Multi-Interface
    if [[ ! -f "$NETWORK_TEMPLATE_ADVANCED_DIR/multi-interface.yaml" ]]; then
        cat > "$NETWORK_TEMPLATE_ADVANCED_DIR/multi-interface.yaml" << 'EOF'
# Network Template: Multi-Interface
# Type: advanced
# Description: Multiple network interfaces for different purposes
version: 2
ethernets:
  # Management interface
  mgmt:
    match:
      name: "ens18"
    addresses:
      - 192.168.1.100/24
    routes:
      - to: default
        via: 192.168.1.1
    nameservers:
      addresses:
        - 8.8.8.8
        - 8.8.4.4
    mtu: 1500

  # Data interface
  data:
    match:
      name: "ens19"
    addresses:
      - 10.0.0.100/24
    mtu: 9000

  # Storage interface
  storage:
    match:
      name: "ens20"
    addresses:
      - 172.16.0.100/24
    mtu: 9000
EOF
        # Save metadata
        cat > "$NETWORK_TEMPLATE_METADATA_DIR/multi-interface.meta" << 'EOF'
NAME="multi-interface"
TYPE="advanced"
DESCRIPTION="Multiple network interfaces for different purposes - management, data, storage"
CREATED="$(date '+%Y-%m-%d %H:%M:%S')"
EOF
    fi

    # Advanced Template: Kubernetes Node
    if [[ ! -f "$NETWORK_TEMPLATE_ADVANCED_DIR/kubernetes-node.yaml" ]]; then
        cat > "$NETWORK_TEMPLATE_ADVANCED_DIR/kubernetes-node.yaml" << 'EOF'
# Network Template: Kubernetes Node
# Type: advanced
# Description: Optimized networking for Kubernetes cluster nodes with variable substitution
# Placeholders: ${IPV4_ADDRESS}, ${IPV4_PREFIX}, ${IPV4_GATEWAY}
# Usage: --network-template-name kubernetes-node --ipv4-address 10.0.0.10 --ipv4-prefix 24 --ipv4-gateway 10.0.0.1
version: 2
ethernets:
  primary-interface:
    match:
      name: "en*"
    addresses:
      - ${IPV4_ADDRESS}/${IPV4_PREFIX}
    gateway4: ${IPV4_GATEWAY}
    nameservers:
      addresses:
        - 8.8.8.8
        - 1.1.1.1
      search:
        - cluster.local
        - svc.cluster.local
    dhcp4: false
    dhcp6: false
    mtu: 1450
    # Disable offloading for better compatibility with CNI plugins
    optional: true
EOF
        # Save metadata
        cat > "$NETWORK_TEMPLATE_METADATA_DIR/kubernetes-node.meta" << 'EOF'
NAME="kubernetes-node"
TYPE="advanced"
DESCRIPTION="Kubernetes cluster nodes with IP, prefix, and gateway override support"
CREATED="$(date '+%Y-%m-%d %H:%M:%S')"
EOF
    fi

    # Advanced Template: IPv6 Dual-Stack (with IP override support)
    if [[ ! -f "$NETWORK_TEMPLATE_ADVANCED_DIR/ipv6-dualstack.yaml" ]]; then
        cat > "$NETWORK_TEMPLATE_ADVANCED_DIR/ipv6-dualstack.yaml" << 'EOF'
# Network Template: IPv6 Dual-Stack
# Type: advanced
# Description: IPv4 and IPv6 dual-stack configuration with full variable substitution
# Placeholders: ${IPV4_ADDRESS}, ${IPV6_ADDRESS}, ${IPV4_PREFIX}, ${IPV6_PREFIX}, ${IPV4_GATEWAY}, ${IPV6_GATEWAY}
# Usage: --network-template-name ipv6-dualstack --ipv4-address 192.168.1.100 --ipv6-address 2001:db8::100 --ipv4-prefix 24 --ipv6-prefix 64 --ipv4-gateway 192.168.1.1 --ipv6-gateway 2001:db8::1
version: 2
ethernets:
  primary-interface:
    match:
      name: "en*"
    addresses:
      - ${IPV4_ADDRESS}/${IPV4_PREFIX}
      - ${IPV6_ADDRESS}/${IPV6_PREFIX}
    gateway4: ${IPV4_GATEWAY}
    gateway6: ${IPV6_GATEWAY}
    nameservers:
      addresses:
        - 8.8.8.8
        - 2001:4860:4860::8888
        - 1.1.1.1
        - 2606:4700:4700::1111
    dhcp4: false
    dhcp6: false
    mtu: 1500
EOF
        # Save metadata
        cat > "$NETWORK_TEMPLATE_METADATA_DIR/ipv6-dualstack.meta" << 'EOF'
NAME="ipv6-dualstack"
TYPE="advanced"
DESCRIPTION="IPv4/IPv6 dual-stack with full variable substitution (IP, prefix, gateway)"
CREATED="$(date '+%Y-%m-%d %H:%M:%S')"
EOF
    fi

    # Advanced Template: Jumbo Frames
    if [[ ! -f "$NETWORK_TEMPLATE_ADVANCED_DIR/jumbo-frames.yaml" ]]; then
        cat > "$NETWORK_TEMPLATE_ADVANCED_DIR/jumbo-frames.yaml" << 'EOF'
# Network Template: Jumbo Frames
# Type: advanced
# Description: High-performance networking with jumbo frames - MTU 9000 with variable substitution
# Placeholders: ${IPV4_ADDRESS}, ${IPV4_PREFIX}, ${IPV4_GATEWAY}
# Usage: --network-template-name jumbo-frames --ipv4-address 192.168.1.100 --ipv4-prefix 24 --ipv4-gateway 192.168.1.1
version: 2
ethernets:
  primary-interface:
    match:
      name: "en*"
    addresses:
      - ${IPV4_ADDRESS}/${IPV4_PREFIX}
    gateway4: ${IPV4_GATEWAY}
    nameservers:
      addresses:
        - 8.8.8.8
        - 8.8.4.4
    dhcp4: false
    dhcp6: false
    mtu: 9000
EOF
        # Save metadata
        cat > "$NETWORK_TEMPLATE_METADATA_DIR/jumbo-frames.meta" << 'EOF'
NAME="jumbo-frames"
TYPE="advanced"
DESCRIPTION="Jumbo frames (MTU 9000) with IP, prefix, and gateway override support"
CREATED="$(date '+%Y-%m-%d %H:%M:%S')"
EOF
    fi
}

# Process network template CLI parameters
process_network_template_cli() {
    # Check if network template parameters were provided
    if [[ -n "$CLI_NETWORK_TEMPLATE_TYPE" ]] || [[ -n "$CLI_NETWORK_TEMPLATE_NAME" ]]; then

        # Validate both parameters are provided
        if [[ -z "$CLI_NETWORK_TEMPLATE_TYPE" ]]; then
            echo "❌ Error: --network-template-name provided without --network-template-type"
            echo "   Both parameters are required when using network templates"
            exit 1
        fi

        if [[ -z "$CLI_NETWORK_TEMPLATE_NAME" ]]; then
            echo "❌ Error: --network-template-type provided without --network-template-name"
            echo "   Both parameters are required when using network templates"
            exit 1
        fi

        # Validate template type
        if [[ "$CLI_NETWORK_TEMPLATE_TYPE" != "simple" ]] && [[ "$CLI_NETWORK_TEMPLATE_TYPE" != "advanced" ]]; then
            echo "❌ Error: Invalid network template type: $CLI_NETWORK_TEMPLATE_TYPE"
            echo "   Valid types: simple, advanced"
            exit 1
        fi

        # Check for conflicting manual network parameters
        if [[ -n "$NETWORK_TYPE" ]] || [[ -n "$IPV4_ADDRESS" ]]; then
            echo "⚠️  Warning: Both network template and manual network parameters provided"
            echo "   Network template will take precedence"
            echo ""
        fi

        # Process based on template type
        if [[ "$CLI_NETWORK_TEMPLATE_TYPE" == "advanced" ]]; then
            # Advanced template
            local template_file="$NETWORK_TEMPLATE_ADVANCED_DIR/${CLI_NETWORK_TEMPLATE_NAME}.yaml"

            if [[ ! -f "$template_file" ]]; then
                echo "❌ Error: Advanced network template not found: $CLI_NETWORK_TEMPLATE_NAME"
                echo ""
                echo "Available advanced templates:"
                if [[ -d "$NETWORK_TEMPLATE_ADVANCED_DIR" ]]; then
                    find "$NETWORK_TEMPLATE_ADVANCED_DIR" -name "*.yaml" -exec basename {} .yaml \; | while read name; do
                        echo "  - $name"
                    done
                else
                    echo "  (none found)"
                fi
                exit 1
            fi

            echo "📄 Loading advanced network template: $CLI_NETWORK_TEMPLATE_NAME"

            # Store the template file path for later use
            NETWORK_TEMPLATE_FILE="$template_file"

            # VALIDATION: Check that all placeholders have corresponding CLI parameter values
            echo "🔍 Validating template placeholders..."
            if ! validate_template_placeholders "$template_file"; then
                # Validation failed - error messages already displayed
                echo ""
                echo "💡 Hint: Check which placeholders are in the template:"
                echo "   grep '\${' \"$template_file\""
                echo ""
                exit 1
            fi
            echo "   ✅ All required placeholders validated"

            # Copy template to network-config.yaml
            cp "$template_file" network-config.yaml

            # Set tracking variables
            NETWORK_CONFIG_MODE="advanced_template"
            NETWORK_TEMPLATE_NAME="$CLI_NETWORK_TEMPLATE_NAME"
            NETWORK_TEMPLATE_TYPE="advanced"
            NETWORK_TYPE="advanced_template"

            echo "   ✅ Advanced template loaded successfully"

        elif [[ "$CLI_NETWORK_TEMPLATE_TYPE" == "simple" ]]; then
            # Simple template
            local template_file="$NETWORK_TEMPLATE_SIMPLE_DIR/${CLI_NETWORK_TEMPLATE_NAME}.conf"

            if [[ ! -f "$template_file" ]]; then
                echo "❌ Error: Simple network template not found: $CLI_NETWORK_TEMPLATE_NAME"
                echo ""
                echo "Available simple templates:"
                if [[ -d "$NETWORK_TEMPLATE_SIMPLE_DIR" ]]; then
                    find "$NETWORK_TEMPLATE_SIMPLE_DIR" -name "*.conf" -exec basename {} .conf \; | while read name; do
                        echo "  - $name"
                    done
                else
                    echo "  (none found)"
                fi
                exit 1
            fi

            echo "📄 Loading simple network template: $CLI_NETWORK_TEMPLATE_NAME"

            load_kv_config "$template_file" || {
                echo "❌ Error: Failed to load simple network template: $template_file"
                exit 1
            }

            # Set tracking variables
            NETWORK_CONFIG_MODE="simple_template"
            NETWORK_TEMPLATE_NAME="$CLI_NETWORK_TEMPLATE_NAME"
            NETWORK_TEMPLATE_TYPE="simple"

            echo "   ✅ Simple template loaded"
            echo "   Network Type: $NETWORK_TYPE"
            echo "   Bridge: $BRIDGE"
            if [[ "$NETWORK_TYPE" == "static" ]]; then
                echo "   IPv4 address: $IPV4_ADDRESS"
            fi
        fi

        echo ""
    fi
}

