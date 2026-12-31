#!/bin/bash
#
# Advanced IP Increment Strategies
#
# This script demonstrates different IP incrementation patterns for batch deployments.
# Run in demo mode to see examples, or uncomment deployment sections to actually deploy.
#

# ============================================================================
# IP Increment Functions
# ============================================================================

# Simple increment: 192.168.1.100 → 192.168.1.101 → 192.168.1.102
simple_increment_ipv4() {
    local base_ip="$1"
    local increment="$2"
    
    IFS='.' read -ra OCTETS <<< "$base_ip"
    local last_octet=$((OCTETS[3] + increment))
    
    if [ $last_octet -gt 254 ]; then
        echo "Error: IP overflow" >&2
        return 1
    fi
    
    echo "${OCTETS[0]}.${OCTETS[1]}.${OCTETS[2]}.$last_octet"
}

# Simple IPv6 increment: 2001:db8::100 → 2001:db8::101
simple_increment_ipv6() {
    local base_ip="$1"
    local increment="$2"
    
    if [[ "$base_ip" =~ ::([0-9a-fA-F]+)$ ]]; then
        local last_segment="${BASH_REMATCH[1]}"
        local base_prefix="${base_ip%::*}"
        
        local decimal_value=$((16#$last_segment))
        local new_value=$((decimal_value + increment))
        local new_hex=$(printf "%x" $new_value)
        
        echo "${base_prefix}::${new_hex}"
    else
        echo "Error: Unsupported IPv6 format" >&2
        return 1
    fi
}

# Skip increment: 192.168.1.100 → 192.168.1.110 → 192.168.1.120
skip_increment_ipv4() {
    local base_ip="$1"
    local increment="$2"
    local skip="$3"
    
    simple_increment_ipv4 "$base_ip" $((increment * skip))
}

# Subnet increment: 192.168.1.10 → 192.168.2.10 → 192.168.3.10
subnet_increment_ipv4() {
    local base_ip="$1"
    local increment="$2"
    
    IFS='.' read -ra OCTETS <<< "$base_ip"
    local third_octet=$((OCTETS[2] + increment))
    
    if [ $third_octet -gt 254 ]; then
        echo "Error: Subnet overflow" >&2
        return 1
    fi
    
    echo "${OCTETS[0]}.${OCTETS[1]}.$third_octet.${OCTETS[3]}"
}

# ============================================================================
# Display Examples
# ============================================================================

echo "╔════════════════════════════════════════════════════════════════╗"
echo "║  Advanced IP Increment Strategies                             ║"
echo "╚════════════════════════════════════════════════════════════════╝"
echo ""

# Strategy 1: Simple Increment
echo "Strategy 1: Simple Increment (+1)"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
BASE_IPV4="192.168.1.100"
BASE_IPV6="2001:db8::100"
echo "Use case: Sequential IP assignment for web servers"
echo ""
for i in {0..4}; do
    ipv4=$(simple_increment_ipv4 "$BASE_IPV4" $i)
    ipv6=$(simple_increment_ipv6 "$BASE_IPV6" $i)
    echo "  VM $((i+1)): $ipv4 / $ipv6"
done
echo ""

# Strategy 2: Skip Increment
echo "Strategy 2: Skip Increment (+10)"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
BASE_IPV4="192.168.1.100"
echo "Use case: Reserve IP ranges between VMs for future expansion"
echo ""
for i in {0..4}; do
    ipv4=$(skip_increment_ipv4 "$BASE_IPV4" $i 10)
    echo "  VM $((i+1)): $ipv4"
done
echo ""

# Strategy 3: Subnet-based Increment
echo "Strategy 3: Subnet-based Increment (3rd octet)"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
BASE_IPV4="192.168.1.10"
echo "Use case: One VM per subnet for network isolation"
echo ""
for i in {0..4}; do
    ipv4=$(subnet_increment_ipv4 "$BASE_IPV4" $i)
    echo "  VM $((i+1)): $ipv4"
done
echo ""

# ============================================================================
# Deployment Examples (Commented Out)
# ============================================================================

echo "╔════════════════════════════════════════════════════════════════╗"
echo "║  Deployment Examples                                          ║"
echo "╚════════════════════════════════════════════════════════════════╝"
echo ""
echo "To actually deploy VMs, uncomment one of the sections below:"
echo ""

# Example 1: Simple Increment Deployment
cat << 'EOF'
# ============================================================================
# Example 1: Deploy 5 VMs with Simple Increment
# ============================================================================
# SCRIPT_PATH="./pmx-wizard.sh"
# TEMPLATE_NAME="dual-stack-server"
# BASE_IPV4="192.168.1.100"
# BASE_IPV6="2001:db8::100"
# 
# for i in {0..4}; do
#     VMID=$((200 + i))
#     VMNAME="web-$((i + 1))"
#     IPV4=$(simple_increment_ipv4 "$BASE_IPV4" $i)
#     IPV6=$(simple_increment_ipv6 "$BASE_IPV6" $i)
#     
#     echo "Deploying $VMNAME with $IPV4 / $IPV6..."
#     
#     $SCRIPT_PATH \
#         --non-interactive \
#         --vmid "$VMID" \
#         --vmname "$VMNAME" \
#         --network-template-type advanced \
#         --network-template-name "$TEMPLATE_NAME" \
#         --ipv4-address "$IPV4" \
#         --ipv6-address "$IPV6" \
#         --ssh-key-file ~/.ssh/id_rsa.pub \
#         --auto-start
# done

EOF

# Example 2: Skip Increment Deployment
cat << 'EOF'
# ============================================================================
# Example 2: Deploy 5 VMs with Skip Increment (+10)
# ============================================================================
# SCRIPT_PATH="./pmx-wizard.sh"
# TEMPLATE_NAME="ipv4-only-server"
# BASE_IPV4="10.0.0.100"
# 
# for i in {0..4}; do
#     VMID=$((300 + i))
#     VMNAME="db-$((i + 1))"
#     IPV4=$(skip_increment_ipv4 "$BASE_IPV4" $i 10)
#     
#     echo "Deploying $VMNAME with $IPV4..."
#     
#     $SCRIPT_PATH \
#         --non-interactive \
#         --vmid "$VMID" \
#         --vmname "$VMNAME" \
#         --network-template-type advanced \
#         --network-template-name "$TEMPLATE_NAME" \
#         --ipv4-address "$IPV4" \
#         --ssh-key-file ~/.ssh/id_rsa.pub \
#         --ram 8192 \
#         --cpucores 4
# done

EOF

# Example 3: Subnet-based Deployment
cat << 'EOF'
# ============================================================================
# Example 3: Deploy 5 VMs Across Subnets
# ============================================================================
# SCRIPT_PATH="./pmx-wizard.sh"
# TEMPLATE_NAME="ipv4-only-server"
# BASE_IPV4="192.168.1.10"
# 
# for i in {0..4}; do
#     VMID=$((400 + i))
#     VMNAME="app-$((i + 1))"
#     IPV4=$(subnet_increment_ipv4 "$BASE_IPV4" $i)
#     
#     echo "Deploying $VMNAME with $IPV4..."
#     
#     $SCRIPT_PATH \
#         --non-interactive \
#         --vmid "$VMID" \
#         --vmname "$VMNAME" \
#         --network-template-type advanced \
#         --network-template-name "$TEMPLATE_NAME" \
#         --ipv4-address "$IPV4" \
#         --ssh-key-file ~/.ssh/id_rsa.pub
# done

EOF

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "💡 Tip: Copy one of the examples above, uncomment it, and customize"
echo "   for your environment. Then run this script to deploy."
echo ""

