#!/bin/bash
#
# Simple Batch Deployment Example
#
# This script demonstrates basic batch VM deployment with automatic
# IP incrementation using the dual-stack-server network template.
#
# Usage:
#   chmod +x simple-batch.sh
#   ./simple-batch.sh
#

set -e

# ============================================================================
# Configuration
# ============================================================================

# Script path (adjust if running from different directory)
SCRIPT_PATH="./pmx-wizard.sh"

# Network template
TEMPLATE_NAME="dual-stack-server"

# VM Configuration
BASE_VM_NAME="web-server"
START_VMID=200
VM_COUNT=5
RAM=4096
CPUCORES=2
DISK_SIZE="32G"

# Network Configuration
IPV4_BASE="192.168.1"
IPV4_START=100
IPV6_BASE="2001:db8"
IPV6_START=100

# SSH Key
SSH_KEY_FILE="$HOME/.ssh/id_rsa.pub"

# ============================================================================
# Validation
# ============================================================================

# Check if script exists
if [[ ! -f "$SCRIPT_PATH" ]]; then
    echo "❌ Error: pmx-wizard.sh not found at: $SCRIPT_PATH"
    echo "   Please run this script from the repository root directory."
    exit 1
fi

# Check if SSH key exists
if [[ ! -f "$SSH_KEY_FILE" ]]; then
    echo "❌ Error: SSH key not found at: $SSH_KEY_FILE"
    echo "   Please create an SSH key or update SSH_KEY_FILE variable."
    exit 1
fi

# ============================================================================
# Display Configuration
# ============================================================================

echo "╔════════════════════════════════════════════════════════════════╗"
echo "║  Simple Batch Deployment                                      ║"
echo "╚════════════════════════════════════════════════════════════════╝"
echo ""
echo "Configuration:"
echo "  Template: $TEMPLATE_NAME"
echo "  Base Name: $BASE_VM_NAME"
echo "  VM Count: $VM_COUNT"
echo "  Starting VMID: $START_VMID"
echo "  RAM: ${RAM}MB"
echo "  CPU Cores: $CPUCORES"
echo "  Disk Size: $DISK_SIZE"
echo ""
echo "Network:"
echo "  IPv4 Range: ${IPV4_BASE}.${IPV4_START} - ${IPV4_BASE}.$((IPV4_START + VM_COUNT - 1))"
echo "  IPv6 Range: ${IPV6_BASE}::${IPV6_START} - ${IPV6_BASE}::$((IPV6_START + VM_COUNT - 1))"
echo ""

# ============================================================================
# Confirmation
# ============================================================================

read -p "Proceed with deployment? (y/N): " confirm
if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
    echo "Deployment cancelled."
    exit 0
fi

echo ""
echo "Starting deployment..."
echo ""

# ============================================================================
# Deploy VMs
# ============================================================================

SUCCESS_COUNT=0
FAILED_COUNT=0
DEPLOYED_VMS=()

for i in $(seq 0 $((VM_COUNT - 1))); do
    VMID=$((START_VMID + i))
    VMNAME="${BASE_VM_NAME}-$(printf "%02d" $((i + 1)))"
    IPV4_ADDR="${IPV4_BASE}.$((IPV4_START + i))"
    IPV6_ADDR="${IPV6_BASE}::$((IPV6_START + i))"
    
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "Deploying VM $((i + 1))/$VM_COUNT"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "  VMID: $VMID"
    echo "  Name: $VMNAME"
    echo "  IPv4: $IPV4_ADDR"
    echo "  IPv6: $IPV6_ADDR"
    echo ""
    
    # Deploy VM
    if $SCRIPT_PATH \
        --non-interactive \
        --vmid "$VMID" \
        --vmname "$VMNAME" \
        --ram "$RAM" \
        --cpucores "$CPUCORES" \
        --disk-size "$DISK_SIZE" \
        --network-template-type advanced \
        --network-template-name "$TEMPLATE_NAME" \
        --ipv4-address "$IPV4_ADDR" \
        --ipv6-address "$IPV6_ADDR" \
        --ssh-key-file "$SSH_KEY_FILE" \
        --auto-start; then
        
        echo "✅ VM $VMNAME deployed successfully"
        ((SUCCESS_COUNT++))
        DEPLOYED_VMS+=("$VMID: $VMNAME - $IPV4_ADDR / $IPV6_ADDR")
    else
        echo "❌ VM $VMNAME deployment failed"
        ((FAILED_COUNT++))
    fi
    
    echo ""
done

# ============================================================================
# Summary
# ============================================================================

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Deployment Complete!"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "Results:"
echo "  Total: $VM_COUNT VMs"
echo "  Success: $SUCCESS_COUNT"
echo "  Failed: $FAILED_COUNT"
echo ""

if [[ $SUCCESS_COUNT -gt 0 ]]; then
    echo "Deployed VMs:"
    for vm in "${DEPLOYED_VMS[@]}"; do
        echo "  ✅ $vm"
    done
    echo ""
fi

if [[ $FAILED_COUNT -gt 0 ]]; then
    echo "⚠️  Some VMs failed to deploy. Check the output above for details."
    exit 1
else
    echo "🎉 All VMs deployed successfully!"
    exit 0
fi

