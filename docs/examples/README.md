# PMX Wizard Examples

This directory contains example templates and scripts to help you get started with advanced features.

---

## 📁 Directory Structure

```
docs/examples/
├── README.md                          # This file
├── network-templates/                 # Advanced network template examples
│   ├── dual-stack-server.yaml        # IPv4 + IPv6 with placeholders
│   ├── ipv4-only-server.yaml         # IPv4 only with placeholders
│   ├── ipv6-only-server.yaml         # IPv6 only with placeholders
│   └── kubernetes-node.yaml          # Kubernetes node networking
└── batch-deployment/                  # Batch deployment scripts
    ├── simple-batch.sh               # Basic batch deployment
    ├── advanced-increment.sh         # Advanced IP strategies
    └── README.md                     # Batch deployment guide
```

---

## 🚀 Quick Start

### Using Example Network Templates

1. **Copy templates to your config directory:**
   ```bash
   cp docs/examples/network-templates/*.yaml \
      ~/.pmx-wizard/network-templates/advanced/
   ```

2. **Use in wizard:**
   - Run wizard → Configure network → Use network template
   - Select "advanced" type
   - Choose template (e.g., "dual-stack-server")
   - Provide custom IP addresses when prompted

3. **Use in CLI:**
   ```bash
   ./pmx-wizard.sh \
       --vmid 100 \
       --vmname web-01 \
       --network-template-type advanced \
       --network-template-name dual-stack-server \
       --ipv4-address 192.168.1.100 \
       --ipv6-address 2001:db8::100
   ```

### Using Batch Deployment Scripts

1. **Review the script:**
   ```bash
   cat docs/examples/batch-deployment/simple-batch.sh
   ```

2. **Customize for your environment:**
   - Edit IP ranges
   - Set VM IDs
   - Configure VM names

3. **Run:**
   ```bash
   chmod +x docs/examples/batch-deployment/simple-batch.sh
   ./docs/examples/batch-deployment/simple-batch.sh
   ```

---

## 📚 Documentation

- **Network Templates Guide:** `docs/FEATURES/networking.md`
- **Batch Deployment Guide:** `docs/FEATURES/batch.md`
- **IP Override Reference:** `docs/reference/IP_OVERRIDE.md`

---

## 💡 Common Use Cases

### Use Case 1: Deploy Single VM with Custom IPs
**Template:** `dual-stack-server.yaml`  
**Method:** Wizard or CLI  
**Guide:** `docs/SETUP/FIRST_VM.md`

### Use Case 2: Deploy 5 Web Servers with Sequential IPs
**Template:** `dual-stack-server.yaml`  
**Method:** Wizard batch deployment  
**Guide:** `docs/FEATURES/batch.md` → "Wizard Method"

### Use Case 3: Deploy Kubernetes Cluster (10 nodes)
**Template:** `kubernetes-node.yaml`  
**Method:** Bash script  
**Guide:** `docs/FEATURES/batch.md` → "Script Method"

### Use Case 4: Deploy VMs Across Multiple Subnets
**Template:** Custom template  
**Method:** Advanced bash script  
**Guide:** `docs/examples/batch-deployment/advanced-increment.sh`

---

## 🔍 Finding What You Need

| I want to... | Look here |
|--------------|-----------|
| Create my first VM with custom IP | `docs/SETUP/FIRST_VM.md` |
| Understand network templates | `docs/FEATURES/networking.md` |
| Deploy multiple VMs (easy way) | `docs/FEATURES/batch.md` |
| Write custom deployment scripts | `docs/examples/batch-deployment/` |
| See all CLI options | `docs/reference/CLI_ARGUMENTS.md` |
| Troubleshoot IP issues | `docs/TROUBLESHOOTING/FAQ.md` |

---

## ✨ Template Features

All example network templates support:
- ✅ **Placeholder variables** for dynamic IP assignment
- ✅ **IPv4 and/or IPv6** configuration
- ✅ **Static gateways** and DNS servers
- ✅ **Cloud-init network config v2** format
- ✅ **Copy-paste ready** - use as-is or customize

---

## 🎓 Learning Path

**Beginner:**
1. Read `docs/SETUP/QUICK_START.md`
2. Try `dual-stack-server.yaml` template
3. Create 1 VM with custom IP

**Intermediate:**
4. Read `docs/FEATURES/batch.md`
5. Use wizard batch deployment
6. Deploy 3-5 VMs with auto-increment

**Advanced:**
7. Read `docs/FEATURES/networking.md`
8. Create custom network template
9. Write bash script for complex scenarios

---

## 📞 Support

- **Documentation:** `docs/`
- **Examples:** `docs/examples/`
- **Troubleshooting:** `docs/TROUBLESHOOTING/FAQ.md`

