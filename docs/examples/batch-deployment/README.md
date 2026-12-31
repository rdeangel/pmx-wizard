# Batch Deployment Examples

This directory contains example scripts for deploying multiple VMs with automatic IP incrementation.

---

## 📁 Files

- **`simple-batch.sh`** - Basic batch deployment with sequential IPs
- **`advanced-strategies.sh`** - Advanced IP increment strategies (skip, subnet-based, etc.)
- **`kubernetes-cluster.sh`** - Deploy a complete Kubernetes cluster

---

## 🚀 Quick Start

### 1. Simple Batch Deployment

Deploy 5 VMs with sequential IP addresses:

```bash
chmod +x docs/examples/batch-deployment/simple-batch.sh
./docs/examples/batch-deployment/simple-batch.sh
```

**What it does:**
- Creates 5 VMs named `web-server-01` through `web-server-05`
- Assigns IPs: 192.168.1.100, 192.168.1.101, 192.168.1.102, etc.
- Uses the `dual-stack-server` network template

### 2. Advanced IP Strategies

See different IP increment patterns:

```bash
chmod +x docs/examples/batch-deployment/advanced-strategies.sh
./docs/examples/batch-deployment/advanced-strategies.sh
```

**Demonstrates:**
- Simple increment (+1)
- Skip increment (+10)
- Subnet-based increment
- IPv6 hexadecimal increment

### 3. Kubernetes Cluster Deployment

Deploy a complete K8s cluster:

```bash
chmod +x docs/examples/batch-deployment/kubernetes-cluster.sh
./docs/examples/batch-deployment/kubernetes-cluster.sh
```

**Deploys:**
- 3 master nodes (10.0.0.10-12)
- 5 worker nodes (10.0.0.20-24)

---

## 📚 Documentation

For detailed information, see:
- **User Guide:** `docs/FEATURES/batch.md`
- **Network Templates:** `docs/FEATURES/networking.md`
- **IP Override Reference:** `docs/reference/IP_OVERRIDE.md`

---

## 💡 Customization

All scripts can be customized by editing these variables at the top:

```bash
# Network Configuration
IPV4_BASE="192.168.1"
IPV4_START=100
IPV6_BASE="2001:db8"
IPV6_START=100

# VM Configuration
START_VMID=200
VM_COUNT=5
BASE_VM_NAME="web-server"
RAM=4096
CPUCORES=2
```

---

## 🎓 Learning Path

1. **Start here:** Run `simple-batch.sh` to see basic batch deployment
2. **Explore:** Review `advanced-strategies.sh` for different patterns
3. **Apply:** Customize scripts for your environment
4. **Advanced:** Create your own scripts for complex scenarios

---

## ⚠️ Important Notes

- **Test first:** Always test with 2-3 VMs before large deployments
- **Check IDs:** Ensure VM IDs don't conflict with existing VMs
- **Verify network:** Confirm IP ranges are available on your network
- **SSH keys:** Make sure SSH key file exists before running scripts

