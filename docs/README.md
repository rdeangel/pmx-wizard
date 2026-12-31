# PMX Wizard Documentation

Welcome to the comprehensive documentation for **PMX Wizard** (PMX Wizard for Proxmox) - a powerful tool for creating and managing Proxmox VMs with cloud-init configuration.

## 📚 Documentation Overview

This documentation is organized into several sections to help you find what you need quickly:

### 🚀 [SETUP](SETUP/)
New to PMX Wizard? Start here (clone, dependencies, chmod, first run).
- **[Installation](SETUP/INSTALLATION.md)** - System requirements and setup
- **[Quick Start](SETUP/QUICK_START.md)** - Create your first VM in 5 minutes
- **[First VM Tutorial](SETUP/FIRST_VM.md)** - Step-by-step walkthrough
- **[LLM / automation access](SETUP/LLM_ACCESS.md)** - Least-privilege API token for agents and automation

### [DEPLOYMENT](DEPLOYMENT/)
How this CLI reaches Proxmox (not install):
- **[How this CLI reaches Proxmox](DEPLOYMENT/REMOTE_EXECUTION.md)** - local / ssh / api, token ACL, port 8006

### [FEATURES](FEATURES/)
Area pages (not a second CLI catalog):
- **[Hub](FEATURES/README.md)**
- **[Wizard](FEATURES/wizard.md)** - Interactive dialog-based interface
- **[CLI](FEATURES/cli.md)** - Pointer to the CLI catalog
- **[Templates](FEATURES/templates.md)** - VM templates and 15 cloud-init YAML names
- **[Networking](FEATURES/networking.md)** - DHCP, static IP, VLAN, network templates
- **[Lifecycle](FEATURES/lifecycle.md)** - Start/stop/delete VMs; list/manage existing LXC
- **[Batch](FEATURES/batch.md)** - Deploy multiple VMs at once
- **[Script map](ARCHITECTURE.md)** - `lib/` module map and sourcing order

### [CONFIGURATION](CONFIGURATION/)
`PROXMOX_*` env, `~/.pmx-wizard/` layout, CLI then template then defaults:
- **[Configuration hub](CONFIGURATION/README.md)** - Env table, catalog paths, priority
- **[Environment Variables](CONFIGURATION/ENVIRONMENT_VARIABLES.md)** - `.env` and `PROXMOX_*`
- **[Configuration Files](CONFIGURATION/CONFIGURATION_FILES.md)** - File formats and locations
- **[CLI parameter priority](CONFIGURATION/CLI_PARAMETER_PRIORITY.md)** - CLI > template > defaults
- **[Image catalog](CONFIGURATION/IMAGE_CATALOG_GUIDE.md)** - `--image-id` and catalog paths

### 📋 [Reference](reference/)
- **[CLI Arguments](reference/CLI_ARGUMENTS.md)** - Single CLI catalog
- **[Cloud-Init Templates](reference/CLOUD_INIT_TEMPLATES.md)** - Built-in cloud-init YAML names
- **[Architecture Support](reference/ARCHITECTURE_SUPPORT.md)** - amd64, arm64 compatibility

### 🔧 [Advanced Topics](advanced/)
Advanced features and customization:
- **[Network Templates](advanced/NETWORK_TEMPLATES.md)** - Simple and advanced network templates
- **[Custom Images](advanced/CUSTOM_IMAGES.md)** - Custom cloud images and catalog
- **[Debugging](advanced/DEBUGGING.md)** - Debug system and troubleshooting
- **[Automation](advanced/AUTOMATION.md)** - CI/CD integration and scripting

### [TROUBLESHOOTING](TROUBLESHOOTING/)
Help when things go wrong:
- **[Common Issues](TROUBLESHOOTING/COMMON_ISSUES.md)** - Known problems and solutions
- **[FAQ](TROUBLESHOOTING/FAQ.md)** - Frequently asked questions
- **[Logs](TROUBLESHOOTING/LOGS.md)** - Log file locations and analysis
- **[Cloud-init ISO location](TROUBLESHOOTING/CLOUD_INIT_ISO_LOCATION.md)** - SCSI2 ISO path

---

## 🎯 Quick Links

### Common Tasks

**Create a VM (Interactive):**
```bash
./pmx-wizard.sh
```

**Create a VM (CLI):**
```bash
./pmx-wizard.sh --vmid 100 --vmname web01 --ram 4096 --cpucores 2
```

**Create VM with Static IP:**
```bash
./pmx-wizard.sh --vmid 101 --vmname db01 \
    --network-type static \
    --ipv4-address 192.168.1.100 \
    --ipv4-gateway 192.168.1.1 \
    --ipv4-prefix 24
```

**Delete a VM (Interactive):**
```bash
./pmx-wizard.sh
# Navigate: Manage VMs → Select VM → Delete this VM
```

**Delete a VM (CLI):**
```bash
./pmx-wizard.sh --delete-only --vmid 100
```

**Get Help:**
```bash
./pmx-wizard.sh --help
```

---

## 🔍 Finding What You Need

### By Task

| I want to... | Go to... |
|--------------|----------|
| Install PMX Wizard | [Installation Guide](SETUP/INSTALLATION.md) |
| Create my first VM | [First VM Tutorial](SETUP/FIRST_VM.md) |
| Use the interactive wizard | [Wizard Mode Guide](FEATURES/wizard.md) |
| Automate VM creation | [CLI Mode Guide](FEATURES/cli.md) |
| Use templates | [Template System Guide](FEATURES/templates.md) |
| Configure networking | [Network Configuration](FEATURES/networking.md) |
| Deploy multiple VMs | [Batch Deployment](FEATURES/batch.md) |
| Troubleshoot issues | [Common Issues](TROUBLESHOOTING/COMMON_ISSUES.md) |
| See all CLI options | [CLI Arguments Reference](reference/CLI_ARGUMENTS.md) |
| Browse cloud-init templates | [Cloud-Init Templates](reference/CLOUD_INIT_TEMPLATES.md) |

---

**Happy VM Creating!** 🚀
