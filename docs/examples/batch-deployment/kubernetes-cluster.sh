#!/bin/bash
#
# Kubernetes Cluster Deployment Example
#
# This script deploys a complete Kubernetes cluster:
# - 3 master nodes (10.0.0.10-12)
# - 5 worker nodes (10.0.0.20-24)
#
# Usage:
#   chmod +x kubernetes-cluster.sh
#   ./kubernetes-cluster.sh
#

set -e

# ============================================================================
# Configuration
# ============================================================================

SCRIPT_PATH="./pmx-wizard.sh"
TEMPLATE_NAME="kubernetes-node"

# Network Configuration
IPV4_BASE="10.0.0"
MASTER_IP_START=10
WORKER_IP_START=20

# Master Nodes
MASTER_COUNT=3
MASTER_BASE_NAME="k8s-master"
MASTER_START_VMID=500
MASTER_RAM=8192
MASTER_CPUCORES=4
MASTER_DISK="64G"

# Worker Nodes
WORKER_COUNT=5
WORKER_BASE_NAME="k8s-worker"
WORKER_START_VMID=510
WORKER_RAM=16384
WORKER_CPUCORES=8
WORKER_DISK="128G"

# SSH Key
SSH_KEY_FILE="$HOME/.ssh/id_rsa.pub"

# ============================================================================
# Validation
# ============================================================================

if [[ ! -f "$SCRIPT_PATH" ]]; then
    echo "❌ Error: pmx-wizard.sh not found"
    exit 1
fi

if [[ ! -f "$SSH_KEY_FILE" ]]; then
    echo "❌ Error: SSH key not found at: $SSH_KEY_FILE"
    exit 1
fi

# ============================================================================
# Display Configuration
# ============================================================================

echo "╔════════════════════════════════════════════════════════════════╗"
echo "║  Kubernetes Cluster Deployment                                ║"
echo "╚════════════════════════════════════════════════════════════════╝"
echo ""
echo "Master Nodes:"
echo "  Count: $MASTER_COUNT"
echo "  Base Name: $MASTER_BASE_NAME"
echo "  Starting VMID: $MASTER_START_VMID"
echo "  RAM: ${MASTER_RAM}MB"
echo "  CPU Cores: $MASTER_CPUCORES"
echo "  Disk: $MASTER_DISK"
echo "  IP Range: ${IPV4_BASE}.${MASTER_IP_START} - ${IPV4_BASE}.$((MASTER_IP_START + MASTER_COUNT - 1))"
echo ""
echo "Worker Nodes:"
echo "  Count: $WORKER_COUNT"
echo "  Base Name: $WORKER_BASE_NAME"
echo "  Starting VMID: $WORKER_START_VMID"
echo "  RAM: ${WORKER_RAM}MB"
echo "  CPU Cores: $WORKER_CPUCORES"
echo "  Disk: $WORKER_DISK"
echo "  IP Range: ${IPV4_BASE}.${WORKER_IP_START} - ${IPV4_BASE}.$((WORKER_IP_START + WORKER_COUNT - 1))"
echo ""
echo "Total VMs: $((MASTER_COUNT + WORKER_COUNT))"
echo ""

# ============================================================================
# Confirmation
# ============================================================================

read -p "Proceed with cluster deployment? (y/N): " confirm
if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
    echo "Deployment cancelled."
    exit 0
fi

echo ""

# ============================================================================
# Deploy Master Nodes
# ============================================================================

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Deploying Master Nodes"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

MASTER_SUCCESS=0
MASTER_FAILED=0

for i in $(seq 0 $((MASTER_COUNT - 1))); do
    VMID=$((MASTER_START_VMID + i))
    VMNAME="${MASTER_BASE_NAME}-$(printf "%02d" $((i + 1)))"
    IP_ADDR="${IPV4_BASE}.$((MASTER_IP_START + i))"
    
    echo "Deploying Master $((i + 1))/$MASTER_COUNT: $VMNAME ($IP_ADDR)..."
    
    if $SCRIPT_PATH \
        --non-interactive \
        --vmid "$VMID" \
        --vmname "$VMNAME" \
        --ram "$MASTER_RAM" \
        --cpucores "$MASTER_CPUCORES" \
        --disk-size "$MASTER_DISK" \
        --network-template-type advanced \
        --network-template-name "$TEMPLATE_NAME" \
        --ipv4-address "$IP_ADDR" \
        --ssh-key-file "$SSH_KEY_FILE" \
        --auto-start; then
        
        echo "✅ Master $VMNAME deployed successfully"
        ((MASTER_SUCCESS++))
    else
        echo "❌ Master $VMNAME deployment failed"
        ((MASTER_FAILED++))
    fi
    
    echo ""
done

# ============================================================================
# Deploy Worker Nodes
# ============================================================================

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Deploying Worker Nodes"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

WORKER_SUCCESS=0
WORKER_FAILED=0

for i in $(seq 0 $((WORKER_COUNT - 1))); do
    VMID=$((WORKER_START_VMID + i))
    VMNAME="${WORKER_BASE_NAME}-$(printf "%02d" $((i + 1)))"
    IP_ADDR="${IPV4_BASE}.$((WORKER_IP_START + i))"
    
    echo "Deploying Worker $((i + 1))/$WORKER_COUNT: $VMNAME ($IP_ADDR)..."
    
    if $SCRIPT_PATH \
        --non-interactive \
        --vmid "$VMID" \
        --vmname "$VMNAME" \
        --ram "$WORKER_RAM" \
        --cpucores "$WORKER_CPUCORES" \
        --disk-size "$WORKER_DISK" \
        --network-template-type advanced \
        --network-template-name "$TEMPLATE_NAME" \
        --ipv4-address "$IP_ADDR" \
        --ssh-key-file "$SSH_KEY_FILE" \
        --auto-start; then
        
        echo "✅ Worker $VMNAME deployed successfully"
        ((WORKER_SUCCESS++))
    else
        echo "❌ Worker $VMNAME deployment failed"
        ((WORKER_FAILED++))
    fi
    
    echo ""
done

# ============================================================================
# Summary
# ============================================================================

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Kubernetes Cluster Deployment Complete!"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "Master Nodes:"
echo "  Success: $MASTER_SUCCESS/$MASTER_COUNT"
echo "  Failed: $MASTER_FAILED"
echo ""
echo "Worker Nodes:"
echo "  Success: $WORKER_SUCCESS/$WORKER_COUNT"
echo "  Failed: $WORKER_FAILED"
echo ""
echo "Total Success: $((MASTER_SUCCESS + WORKER_SUCCESS))/$((MASTER_COUNT + WORKER_COUNT))"
echo ""

if [[ $((MASTER_FAILED + WORKER_FAILED)) -eq 0 ]]; then
    echo "🎉 All nodes deployed successfully!"
    echo ""
    echo "Next Steps:"
    echo "  1. SSH into master-01: ssh user@${IPV4_BASE}.${MASTER_IP_START}"
    echo "  2. Initialize Kubernetes cluster (kubeadm init / k3s install)"
    echo "  3. Join worker nodes to the cluster"
    echo "  4. Deploy CNI plugin (Calico, Flannel, etc.)"
    echo "  5. Verify cluster: kubectl get nodes"
    echo ""
    exit 0
else
    echo "⚠️  Some nodes failed to deploy. Check the output above."
    exit 1
fi

