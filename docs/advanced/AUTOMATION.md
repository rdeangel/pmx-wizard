# Automation Guide

**PMX Wizard** is designed for automation with full CLI support, batch processing, and CI/CD integration. This guide covers automating VM deployments at scale.

---

## 📋 Table of Contents

- [Automation Methods](#automation-methods)
- [Bash Scripting](#bash-scripting)
- [CI/CD Integration](#cicd-integration)
- [Batch Processing](#batch-processing)
- [Environment Variables](#environment-variables)
- [Error Handling](#error-handling)

---

## Automation Methods

| Method | Use Case | Complexity | Scale |
|--------|----------|------------|-------|
| **Bash Scripts** | Simple automation, loops | Low | Small-Medium |
| **Batch CSV** | Bulk deployments | Low | Medium-Large |
| **CI/CD Pipelines** | Infrastructure as Code | Medium | Any |
| **Ansible/Terraform** | Configuration management | High | Enterprise |

---

## Bash Scripting

### Basic Loop

```bash
#!/bin/bash
# Create 5 web servers

for i in {1..5}; do
  ./pmx-wizard.sh \
    --vmid $((100 + i)) \
    --vmname "web-server-0$i" \
    --image-id ubuntu-noble-amd64 \
    --ram 2048 \
    --cpucores 2 \
    --ipv4-address "10.0.0.$((50 + i))" \
    --network-template-type advanced \
    --network-template-name kubernetes-node \
    --ssh-key-file ~/.ssh/id_rsa.pub \
    --batch
done
```

### Parallel Deployment

```bash
#!/bin/bash
# Deploy VMs in parallel

deploy_vm() {
  local vmid=$1
  local vmname=$2
  local ip=$3
  
  ./pmx-wizard.sh \
    --vmid "$vmid" \
    --vmname "$vmname" \
    --image-id ubuntu-noble-amd64 \
    --ipv4-address "$ip" \
    --network-template-type advanced \
    --network-template-name kubernetes-node \
    --ssh-key-file ~/.ssh/id_rsa.pub \
    --batch
}

# Deploy 3 VMs in parallel
deploy_vm 101 "k8s-master" "10.0.0.51" &
deploy_vm 102 "k8s-worker-01" "10.0.0.52" &
deploy_vm 103 "k8s-worker-02" "10.0.0.53" &

# Wait for all to complete
wait

echo "✅ All VMs deployed"
```

### Error Handling

```bash
#!/bin/bash
# Deploy with error handling

set -e  # Exit on error
set -u  # Exit on undefined variable

LOG_FILE="deployment_$(date +%Y%m%d_%H%M%S).log"

deploy_vm() {
  local vmid=$1
  local vmname=$2
  
  echo "Deploying VM $vmid ($vmname)..." | tee -a "$LOG_FILE"
  
  if ./pmx-wizard.sh \
    --vmid "$vmid" \
    --vmname "$vmname" \
    --image-id ubuntu-noble-amd64 \
    --ssh-key-file ~/.ssh/id_rsa.pub \
    --batch >> "$LOG_FILE" 2>&1; then
    echo "✅ VM $vmid deployed successfully" | tee -a "$LOG_FILE"
    return 0
  else
    echo "❌ VM $vmid deployment failed" | tee -a "$LOG_FILE"
    return 1
  fi
}

# Deploy VMs
FAILED=0
for i in {1..5}; do
  if ! deploy_vm $((100 + i)) "web-server-0$i"; then
    FAILED=$((FAILED + 1))
  fi
done

if [ $FAILED -eq 0 ]; then
  echo "✅ All deployments successful"
  exit 0
else
  echo "❌ $FAILED deployments failed"
  exit 1
fi
```

### Dynamic Configuration

```bash
#!/bin/bash
# Deploy with dynamic configuration from JSON

CONFIG_FILE="vm-config.json"

# Read JSON config (requires jq)
VMS=$(jq -r '.vms[] | "\(.vmid)|\(.vmname)|\(.ip)|\(.ram)|\(.cpucores)"' "$CONFIG_FILE")

while IFS='|' read -r vmid vmname ip ram cpucores; do
  echo "Deploying $vmname..."
  
  ./pmx-wizard.sh \
    --vmid "$vmid" \
    --vmname "$vmname" \
    --image-id ubuntu-noble-amd64 \
    --ipv4-address "$ip" \
    --ram "$ram" \
    --cpucores "$cpucores" \
    --network-template-type advanced \
    --network-template-name kubernetes-node \
    --ssh-key-file ~/.ssh/id_rsa.pub \
    --batch
done <<< "$VMS"
```

**Example JSON config:**
```json
{
  "vms": [
    {"vmid": 101, "vmname": "k8s-master", "ip": "10.0.0.51", "ram": 4096, "cpucores": 2},
    {"vmid": 102, "vmname": "k8s-worker-01", "ip": "10.0.0.52", "ram": 2048, "cpucores": 2},
    {"vmid": 103, "vmname": "k8s-worker-02", "ip": "10.0.0.53", "ram": 2048, "cpucores": 2}
  ]
}
```

### Pre-Flight Validation with `--dry-run` and `--json`

Before committing resources or executing cluster actions, validate VM parameters offline. This checks CLI syntax, resolves templates, and produces the exact configuration JSON:

```bash
#!/bin/bash
# Validate VM parameters offline before running
if ! OUT=$(./pmx-wizard.sh \
    --vmid 105 \
    --vmname "staging-app" \
    --image-id ubuntu-noble-amd64 \
    --ram 4096 \
    --cpucores 2 \
    --dry-run \
    --json); then
  echo "❌ Configuration validation failed!" >&2
  exit 1
fi

echo "✅ Configuration validated successfully:"
echo "$OUT" | jq '{status, vmid: .config.vmid, name: .config.vmname, ram: .config.ram}'
```

### Machine-Readable Parsing with `--json`

When running in scripts or automation pipelines, `--json` guarantees clean stdout containing only a structured JSON document, while informational logs and errors are directed to stderr:

```bash
# Direct CLI execution piped to jq
./pmx-wizard.sh \
  --node pve1 \
  --cloudinit-template makers-favourite \
  --vmid 108 \
  --vmname test-vm \
  --username sysadmin \
  --password-hash "$(mkpasswd -m sha-512 'SecretPassword')" \
  --json | jq .
```

In a Bash deployment script:

```bash
#!/bin/bash
# Create VM and capture JSON result
RESPONSE=$(./pmx-wizard.sh \
  --node pve1 \
  --cloudinit-template makers-favourite \
  --vmid 108 \
  --vmname "test-vm" \
  --username sysadmin \
  --password-hash "$(mkpasswd -m sha-512 "$ADMIN_PASSWORD")" \
  --json)

STATUS=$(echo "$RESPONSE" | jq -r '.status')
if [ "$STATUS" = "success" ]; then
  VMID=$(echo "$RESPONSE" | jq -r '.vmid')
  echo "✅ Provisioned VM $VMID successfully"
else
  ERR=$(echo "$RESPONSE" | jq -r '.error // "Unknown error"')
  echo "❌ Provisioning failed: $ERR" >&2
  exit 1
fi
```

### Secure Credentials with `--password-file`

Avoid exposing plaintext passwords or password hashes in process listings (`ps aux`) or CI logs. Create a temporary or restricted-permission file and pass `--password-file`:

```bash
#!/bin/bash
# Securely inject password from environment or secrets vault
PASS_FILE=$(mktemp)
chmod 600 "$PASS_FILE"
echo "$VM_SECRET_PASSWORD" > "$PASS_FILE"

# Clean up secret file upon exit
trap 'rm -f "$PASS_FILE"' EXIT

./pmx-wizard.sh \
  --vmid 107 \
  --vmname "vault-node" \
  --image-id ubuntu-noble-amd64 \
  --username sysadmin \
  --password-file "$PASS_FILE" \
  --ssh-key-file ~/.ssh/id_rsa.pub \
  --batch
```

### Snippet-Based Deployment with `--cicustom`

In automated CI/CD runners or container environments where ISO tools like `cloud-localds` (`cloud-image-utils`) cannot easily be installed, use Proxmox native snippet storage:

```bash
./pmx-wizard.sh \
  --vmid 108 \
  --vmname "runner-vm" \
  --image-id ubuntu-noble-amd64 \
  --cicustom local \
  --ssh-key-file ~/.ssh/id_rsa.pub \
  --batch
```

---

## CI/CD Integration

### GitLab CI

```yaml
# .gitlab-ci.yml
stages:
  - deploy

deploy_vms:
  stage: deploy
  image: ubuntu:latest
  before_script:
    - apt-get update && apt-get install -y git curl
    - git clone https://github.com/rdeangel/pmx-wizard.git && cd pmx-wizard
  script:
    - |
      ./pmx-wizard.sh \
        --vmid ${VM_ID} \
        --vmname ${VM_NAME} \
        --image-id ubuntu-noble-amd64 \
        --ram 2048 \
        --cpucores 2 \
        --ssh-key-file ${SSH_KEY_FILE} \
        --batch
  variables:
    PROXMOX_HOST: "${PROXMOX_HOST}"
    PROXMOX_TOKEN_ID: "${PROXMOX_TOKEN_ID}"
    PROXMOX_TOKEN_SECRET: "${PROXMOX_TOKEN_SECRET}"
  only:
    - main
```

### GitHub Actions

```yaml
# .github/workflows/deploy-vm.yml
name: Deploy Proxmox VM

on:
  workflow_dispatch:
    inputs:
      vmid:
        description: 'VM ID'
        required: true
      vmname:
        description: 'VM Name'
        required: true

jobs:
  deploy:
    runs-on: ubuntu-latest
    steps:
      - name: Checkout
        uses: actions/checkout@v3
      
      - name: Setup SSH Key
        run: |
          mkdir -p ~/.ssh
          echo "${{ secrets.SSH_PUBLIC_KEY }}" > ~/.ssh/id_rsa.pub
      
      - name: Pre-Flight Validation (Dry Run)
        run: |
          ./pmx-wizard.sh \
            --vmid ${{ github.event.inputs.vmid }} \
            --vmname ${{ github.event.inputs.vmname }} \
            --image-id ubuntu-noble-amd64 \
            --ram 2048 \
            --cpucores 2 \
            --ssh-key-file ~/.ssh/id_rsa.pub \
            --dry-run --json

      - name: Deploy VM
        env:
          PROXMOX_HOST: ${{ secrets.PROXMOX_HOST }}
          PROXMOX_TOKEN_ID: ${{ secrets.PROXMOX_TOKEN_ID }}
          PROXMOX_TOKEN_SECRET: ${{ secrets.PROXMOX_TOKEN_SECRET }}
        run: |
          ./pmx-wizard.sh \
            --vmid ${{ github.event.inputs.vmid }} \
            --vmname ${{ github.event.inputs.vmname }} \
            --image-id ubuntu-noble-amd64 \
            --ram 2048 \
            --cpucores 2 \
            --ssh-key-file ~/.ssh/id_rsa.pub \
            --batch
```

### Jenkins Pipeline

```groovy
// Jenkinsfile
pipeline {
    agent any
    
    parameters {
        string(name: 'VM_ID', defaultValue: '100', description: 'VM ID')
        string(name: 'VM_NAME', defaultValue: 'test-vm', description: 'VM Name')
        choice(name: 'IMAGE_ID', choices: ['ubuntu-noble-amd64', 'debian-12-amd64', 'rocky-9-amd64'], description: 'OS Image')
    }
    
    environment {
        PROXMOX_HOST = credentials('proxmox-host')
        PROXMOX_TOKEN_ID = credentials('proxmox-token-id')
        PROXMOX_TOKEN_SECRET = credentials('proxmox-token-secret')
    }
    
    stages {
        stage('Deploy VM') {
            steps {
                sh """
                    ./pmx-wizard.sh \
                        --vmid ${params.VM_ID} \
                        --vmname ${params.VM_NAME} \
                        --image-id ${params.IMAGE_ID} \
                        --ram 2048 \
                        --cpucores 2 \
                        --ssh-key-file ~/.ssh/id_rsa.pub \
                        --batch
                """
            }
        }
    }
    
    post {
        success {
            echo "✅ VM ${params.VM_NAME} deployed successfully"
        }
        failure {
            echo "❌ VM deployment failed"
        }
    }
}
```

---

## Batch Processing

### CSV Batch File

```bash
# Create batch CSV
cat > vms.csv << EOF
vmid,vmname,ram,cpucores,ip_address
101,web-01,2048,2,10.0.0.51
102,web-02,2048,2,10.0.0.52
103,db-01,4096,4,10.0.0.53
104,cache-01,8192,2,10.0.0.54
EOF

# Deploy all VMs
./pmx-wizard.sh --batch vms.csv \
  --image-id ubuntu-noble-amd64 \
  --network-template-type advanced \
  --network-template-name kubernetes-node \
  --ssh-key-file ~/.ssh/id_rsa.pub
```

**See also:** [Batch Deployment Guide](../FEATURES/batch.md)

---

## Environment Variables

### Authentication

```bash
# API Token (recommended)
export PROXMOX_HOST="192.168.1.10"
export PROXMOX_TOKEN_ID="root@pam!pmx-wizard"
export PROXMOX_TOKEN_SECRET="your-secret-token"

# Username/Password
export PROXMOX_HOST="192.168.1.10"
export PROXMOX_USER="root@pam"
export PROXMOX_PASSWORD="your-password"
```

### Debug Mode

```bash
# File debug for automation (writes under ./debug_logs/)
./pmx-wizard.sh --debug-file --vmid 999 --vmname test-vm
```

`CONFIG_DIR` is hardcoded to `$HOME/.pmx-wizard`. Catalog file is `image-templates/catalog.conf` under that directory. Those paths are not relocated by env exports.

### .env File

```bash
# Create .env file
cat > .env << EOF
PROXMOX_HOST=192.168.1.10
PROXMOX_TOKEN_ID=root@pam!pmx-wizard
PROXMOX_TOKEN_SECRET=your-secret-token
DEBUG_FILE=true
EOF

# Load and use
source .env
./pmx-wizard.sh --vmid 100 --vmname test --ssh-key-file ~/.ssh/id_rsa.pub --batch
```

---

## Error Handling

### Exit Codes

```bash
# Check exit code
./pmx-wizard.sh --vmid 100 --vmname test --ssh-key-file ~/.ssh/id_rsa.pub --batch
if [ $? -eq 0 ]; then
  echo "Success"
else
  echo "Failed"
  exit 1
fi
```

### Retry Logic

```bash
#!/bin/bash
# Retry deployment on failure

MAX_RETRIES=3
RETRY_DELAY=10

deploy_with_retry() {
  local vmid=$1
  local vmname=$2
  local attempt=1
  
  while [ $attempt -le $MAX_RETRIES ]; do
    echo "Attempt $attempt of $MAX_RETRIES..."
    
    if ./pmx-wizard.sh \
      --vmid "$vmid" \
      --vmname "$vmname" \
      --image-id ubuntu-noble-amd64 \
      --ssh-key-file ~/.ssh/id_rsa.pub \
      --batch; then
      echo "✅ Success on attempt $attempt"
      return 0
    fi
    
    if [ $attempt -lt $MAX_RETRIES ]; then
      echo "⚠️  Attempt $attempt failed, retrying in ${RETRY_DELAY}s..."
      sleep $RETRY_DELAY
    fi
    
    attempt=$((attempt + 1))
  done
  
  echo "❌ All $MAX_RETRIES attempts failed"
  return 1
}

deploy_with_retry 100 "test-vm"
```

### Validation

```bash
#!/bin/bash
# Validate before deployment

validate_config() {
  local errors=0
  
  # Check required variables
  if [ -z "$PROXMOX_HOST" ]; then
    echo "❌ PROXMOX_HOST not set"
    errors=$((errors + 1))
  fi
  
  if [ -z "$PROXMOX_TOKEN_ID" ] && [ -z "$PROXMOX_USER" ]; then
    echo "❌ No authentication configured"
    errors=$((errors + 1))
  fi
  
  # Check SSH key
  if [ ! -f ~/.ssh/id_rsa.pub ]; then
    echo "❌ SSH public key not found"
    errors=$((errors + 1))
  fi
  
  return $errors
}

# Validate before deployment
if validate_config; then
  echo "✅ Configuration valid"
  ./pmx-wizard.sh --vmid 100 --vmname test --ssh-key-file ~/.ssh/id_rsa.pub --batch
else
  echo "❌ Configuration validation failed"
  exit 1
fi
```

---

## Best Practices

### 1. Use API Tokens

```bash
# More secure than passwords
export PROXMOX_TOKEN_ID="root@pam!automation"
export PROXMOX_TOKEN_SECRET="your-token"
```

### 2. Enable File Debug

```bash
# Keep console clean, log to file
export DEBUG_FILE=true
./pmx-wizard.sh --batch ...
```

### 3. Use Image Catalog

```bash
# Use image IDs instead of URLs
--image-id ubuntu-noble-amd64  # ✅ Good
--cloudimage https://...       # ❌ Avoid in automation
```

### 4. Validate Inputs

```bash
# Check VMID doesn't exist
if qm status $VMID 2>/dev/null; then
  echo "❌ VMID $VMID already exists"
  exit 1
fi
```

### 5. Use Templates

```bash
# Create template once
./pmx-wizard.sh --save-template base-template ...

# Reuse template
./pmx-wizard.sh --template base-template --vmid 100 --vmname vm-01 --batch
```

---

## Related Documentation

- [Batch Deployment Guide](../FEATURES/batch.md) - CSV batch processing
- [How this CLI reaches Proxmox](../DEPLOYMENT/REMOTE_EXECUTION.md) - API authentication
- [CLI Arguments Reference](../reference/CLI_ARGUMENTS.md) - All CLI options
- [Debugging Guide](DEBUGGING.md) - Troubleshooting automation

---

**Automate all the things!** 🤖

