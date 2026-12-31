# shellcheck shell=bash
# lib/wizard.sh — all dialog wizard screens. Sourced by pmx-wizard.sh; not executable on its own.
# Configure Proxmox API credentials
configure_proxmox_credentials() {
    local choice
    choice=$(ui_menu "Proxmox Connection Setup" "Choose authentication method to configure:" 1 "🔑 API Token (Recommended)" 2 "👤 Username/Password" 3 "🏠 Host Configuration" 4 "🔍 Test Current Configuration")
    local dialog_exit_code=$?
    rm -f "$temp_file"

    # If dialog was cancelled, return
    if [ $dialog_exit_code -ne 0 ]; then
        return 1
    fi

    case $choice in
        1)
            # Configure API token
            ui_msg "API Token Setup" "API tokens are the recommended authentication method.\n\nTo create an API token:\n1. Log into Proxmox web interface\n2. Go to Datacenter → Permissions → API Tokens\n3. Click 'Add' to create a new token\n4. Note the Token ID and Secret\n\nFormat: user@realm!tokenname"

            local token_id
            token_id=$(ui_input "API Token Configuration" "Enter Token ID (format: user@realm!tokenname):" "$PROXMOX_TOKEN_ID")
            local dialog_exit_code=$?
            rm -f "$temp_file"
            [[ $dialog_exit_code -ne 0 ]] && return 1

            local token_secret
            # Try multiple methods for passwordbox input to handle terminal compatibility issues
            local dialog_exit_code

            # Method 1: Standard stderr redirection (current approach)
            token_secret=$(ui_password "API Token Configuration" "Enter Token Secret:")
            dialog_exit_code=$?

            # Method 2: If first method failed or returned empty, try alternative approach
            if [ $dialog_exit_code -ne 0 ] || [ -z "$token_secret" ]; then
                rm -f "$temp_file"
                temp_file=$(mktemp)
                # Force TTY input/output for passwordbox
                token_secret=$(ui_password "API Token Configuration" "Enter Token Secret:")
                dialog_exit_code=$?
            fi

            # Method 3: If still failed, try the old redirection method as last resort
            if [ $dialog_exit_code -ne 0 ] || [ -z "$token_secret" ]; then
                rm -f "$temp_file"
                token_secret=$(ui_password "API Token Configuration" "Enter Token Secret:")
                dialog_exit_code=$?
            fi

            rm -f "$temp_file"
            [[ $dialog_exit_code -ne 0 ]] && return 1

            if [ -n "$token_id" ] && [ -n "$token_secret" ]; then
                # Test the token
                if validate_api_token "$token_id" "$token_secret" "$PROXMOX_HOST"; then
                    export PROXMOX_TOKEN_ID="$token_id"
                    export PROXMOX_TOKEN_SECRET="$token_secret"
                    ui_msg "Success" "✅ API token validated successfully!\n\nToken ID: $token_id\nHost: $PROXMOX_HOST\n\nTo make this permanent, add to your environment:\nexport PROXMOX_TOKEN_ID=\"$token_id\"\nexport PROXMOX_TOKEN_SECRET=\"<the secret you entered>\""

                    # Re-authenticate with new credentials
                    authenticate_proxmox
                else
                    ui_msg "Validation Failed" "❌ API token validation failed.\n\nPlease check:\n• Token ID format (user@realm!tokenname)\n• Token secret is correct\n• Token has sufficient permissions\n• Proxmox host is accessible"
                fi
            fi
            ;;
        2)
            # Configure username/password
            ui_msg "Username/Password Setup" "Username/password authentication is less secure than API tokens.\n\nFormat: user@realm (e.g., root@pam)"

            local username
            username=$(ui_input "Username/Password Configuration" "Enter username (format: user@realm):" "$PROXMOX_USER")
            local dialog_exit_code=$?
            rm -f "$temp_file"
            [[ $dialog_exit_code -ne 0 ]] && return 1

            local password
            # Try multiple methods for passwordbox input to handle terminal compatibility issues
            local dialog_exit_code

            # Method 1: Standard stderr redirection
            password=$(ui_password "Username/Password Configuration" "Enter password:")
            dialog_exit_code=$?

            # Method 2: If first method failed, try alternative approach
            if [ $dialog_exit_code -ne 0 ] || [ -z "$password" ]; then
                rm -f "$temp_file"
                temp_file=$(mktemp)
                password=$(ui_password "Username/Password Configuration" "Enter password:")
                dialog_exit_code=$?
            fi

            # Method 3: If still failed, try old redirection method
            if [ $dialog_exit_code -ne 0 ] || [ -z "$password" ]; then
                rm -f "$temp_file"
                password=$(ui_password "Username/Password Configuration" "Enter password:")
                dialog_exit_code=$?
            fi

            rm -f "$temp_file"
            [[ $dialog_exit_code -ne 0 ]] && return 1

            if [ -n "$username" ] && [ -n "$password" ]; then
                # Test the credentials
                if validate_user_auth "$username" "$password" "$PROXMOX_HOST"; then
                    export PROXMOX_USER="$username"
                    export PROXMOX_PASSWORD="$password"
                    ui_msg "Success" "✅ Username/password validated successfully!\n\nUsername: $username\nHost: $PROXMOX_HOST\n\nTo make this permanent, add to your environment:\nexport PROXMOX_USER=\"$username\"\nexport PROXMOX_PASSWORD=\"<the password you entered>\""

                    # Re-authenticate with new credentials
                    authenticate_proxmox
                else
                    ui_msg "Validation Failed" "❌ Username/password validation failed.\n\nPlease check:\n• Username format (user@realm)\n• Password is correct\n• User has sufficient permissions\n• Proxmox host is accessible"
                fi
            fi
            ;;
        3)
            # Configure host
            local host
            host=$(ui_input "Host Configuration" "Enter Proxmox host (IP or FQDN):" "$PROXMOX_HOST")
            local dialog_exit_code=$?
            rm -f "$temp_file"
            [[ $dialog_exit_code -ne 0 ]] && return 1

            if [ -n "$host" ]; then
                if test_api_connectivity "$host"; then
                    export PROXMOX_HOST="$host"
                    AUTH_METHOD=""
                    AUTH_TICKET=""
                    AUTH_CSRF_TOKEN=""
                    ui_msg "Success" "✅ Host connectivity verified!\n\nHost: $host\n\nPrevious session credentials were cleared. Re-authenticate before making API calls.\n\nTo make this permanent, add to your environment:\nexport PROXMOX_HOST=\"$host\""
                else
                    ui_msg "Connection Failed" "❌ Cannot connect to host $host:8006\n\nPlease check:\n• Host is correct\n• Port 8006 is accessible\n• SSL certificate issues"
                fi
            fi
            ;;
        4)
            # Test current configuration
            local test_result=""
            test_result+="🔍 Current Configuration Test\n\n"
            test_result+="Host: ${PROXMOX_HOST:-Not set}\n"
            test_result+="Node: ${PROXMOX_NODE:-Auto-detect}\n\n"

            if [ -n "$PROXMOX_TOKEN_ID" ]; then
                test_result+="API Token: ${PROXMOX_TOKEN_ID}\n"
                if validate_api_token "$PROXMOX_TOKEN_ID" "$PROXMOX_TOKEN_SECRET" "$PROXMOX_HOST"; then
                    test_result+="Token Status: ✅ Valid\n\n"
                else
                    test_result+="Token Status: ❌ Invalid\n\n"
                fi
            fi

            if [ -n "$PROXMOX_USER" ]; then
                test_result+="Username: ${PROXMOX_USER}\n"
                if validate_user_auth "$PROXMOX_USER" "$PROXMOX_PASSWORD" "$PROXMOX_HOST"; then
                    test_result+="Auth Status: ✅ Valid\n\n"
                else
                    test_result+="Auth Status: ❌ Invalid\n\n"
                fi
            fi

            if [ -z "$PROXMOX_TOKEN_ID" ] && [ -z "$PROXMOX_USER" ]; then
                test_result+="❌ No credentials configured\n\n"
            fi

            # Test connectivity
            if test_api_connectivity "$PROXMOX_HOST"; then
                test_result+="Connectivity: ✅ Host reachable\n"
            else
                test_result+="Connectivity: ❌ Host unreachable\n"
            fi

            ui_msg "Configuration Test Results" "$test_result"
            ;;
    esac
}

# Show setup guide for different deployment scenarios
show_setup_guide() {
    local choice
    choice=$(ui_menu "Connection & Setup Guide" "Choose your deployment scenario for detailed setup guidance:" 1 "🏠 Running on Proxmox VE Node (Local)" 2 "💻 Remote Management via API" 3 "🔧 Connection Troubleshooting" 4 "📚 Best Practices & Security" 5 "🔑 User Permissions & Roles")

    case $choice in
        1)
            ui_msg "Local Proxmox VE Node Setup" " 🏠 Running on Proxmox VE Node (Local Setup)

✅ AUTOMATIC CONFIGURATION
When running directly on a Proxmox VE node, the wizard automatically
detects the environment and enables full functionality with no
additional configuration required.

📋 WHAT'S DETECTED AUTOMATICALLY:
• Proxmox VE installation and version
• Available nodes in cluster
• Local command availability (qm, pct, pvesh)
• Storage pools and network bridges
• Current node name and resources

✅ READY TO USE:
• VM creation and management
• Template operations
• Batch deployment
• Full API access via local commands
• Console access to VMs

🔧 OPTIONAL ENHANCEMENTS:

Install Recommended Packages:
   sudo apt update
   sudo apt install -y jq curl whois cloud-image-utils
   # Optional (enhanced TUI): apt install whiptail (default) or dialog; gum also works

Verify Permissions:
   • Ensure your user has sudo privileges
   • Or run wizard as root
   • Check: sudo -l

Setup SSH Keys (for VM access):
   • Generate: ssh-keygen -t ed25519
   • Location: ~/.ssh/id_ed25519.pub
   • Use in wizard for passwordless VM access

📊 CURRENT STATUS:
• Environment: $([ "$IS_PROXMOX_NODE" = true ] && echo "✅ Proxmox Node Detected" || echo "❌ Not a Proxmox Node")
• PVE Commands: $([ "$HAS_PVE_COMMANDS" = true ] && echo "✅ Available" || echo "❌ Not Found")
• Node: ${PROXMOX_NODE:-Not Set}

💡 ADVANTAGES OF LOCAL SETUP:
• Fastest performance (no API overhead)
• Direct access to all Proxmox features
• Console access to VMs
• No network authentication required
• Full cluster visibility" 40 78
            ;;
        2)
            ui_msg "Remote API Management Setup" " 💻 Remote Management via Proxmox API

🌐 OVERVIEW
Manage Proxmox VE from any remote system using the REST API.
Perfect for automation, remote administration, and CI/CD pipelines.

📋 PREREQUISITES:
✓ Proxmox VE host accessible on network
✓ Port 8006 open (HTTPS API endpoint)
✓ Valid Proxmox user account or API token
✓ Network connectivity to Proxmox host

🔑 AUTHENTICATION METHODS:

1️⃣ API TOKEN (Recommended for Automation)

   Why use tokens?
   • More secure than passwords
   • Can be revoked without changing password
   • Granular permissions per token
   • Audit trail in Proxmox logs
   • No password exposure in scripts

   Creating an API Token:
   a) Log into Proxmox web UI (https://your-host:8006)
   b) Navigate: Datacenter → Permissions → API Tokens
   c) Click 'Add' button
   d) Fill in:
      - User: Select user (e.g., root@pam)
      - Token ID: Give it a name (e.g., wizard-token)
      - Privilege Separation: Uncheck for full user permissions
   e) Click 'Add' and COPY the secret (shown only once!)

   Configuration in Wizard:
   • Use '🔗 Configure Proxmox connection' menu
   • Select 'API Token' authentication
   • Enter Token ID: user@realm!tokenname
     Example: root@pam!wizard-token
   • Enter Token Secret: (paste the secret you copied)

2️⃣ USERNAME & PASSWORD (Interactive Use)

   When to use:
   • Interactive sessions
   • Testing and development
   • One-time operations
   • Learning the wizard

   Configuration in Wizard:
   • Use '🔗 Configure Proxmox connection' menu
   • Select 'Username/Password' authentication
   • Enter username with realm: user@realm
     Examples: root@pam, admin@pve, user@ldap
   • Enter password (stored securely in memory only)

🌐 HOST CONFIGURATION:

Required Settings:
   • Proxmox Host: IP address or FQDN
     Examples: 192.168.1.100, pve.example.com
   • Proxmox Node: Node name from cluster
     Examples: pve, proxmox01, node1
   • Port: 8006 (default, usually no change needed)

Finding Your Node Name:
   • Proxmox web UI: Look at left sidebar under Datacenter
   • SSH to Proxmox: Run 'hostname' command
   • Usually matches hostname of Proxmox server

🚀 QUICK SETUP STEPS:

1. From main menu, select '🔗 Configure Proxmox connection'
2. Choose authentication method (API Token recommended)
3. Enter Proxmox host IP/hostname
4. Enter credentials (token or username/password)
5. Select target node from list
6. Test connection
7. Save configuration (optional)

✅ TESTING CONNECTION:

The wizard provides built-in connection testing:
   • Verifies host is reachable
   • Tests authentication credentials
   • Validates API access
   • Checks node availability
   • Confirms permissions

Manual Testing:
   curl https://YOUR-HOST:8006/api2/json/version
   Add -k only for a self-signed cert not in the trust store.
   PROXMOX_VERIFY_TLS=true turns on certificate checking in this tool.

💾 SAVING CONFIGURATION:

Option 1: Environment File
   • Create ~/.proxmox-env file
   • Automatically loaded on wizard start
   • Use '🛠️ Create Environment Config' from help menu

Option 2: Environment Variables
   export PROXMOX_HOST=\"192.168.1.100\"
   export PROXMOX_NODE=\"pve\"
   export PROXMOX_TOKEN_ID=\"root@pam!wizard\"
   export PROXMOX_TOKEN_SECRET=\"your-secret-here\"

🔒 SECURITY CONSIDERATIONS:

• Use API tokens instead of passwords for automation
• Restrict token permissions to minimum required
• Use firewall rules to limit API access
• Enable proper SSL certificates (not self-signed)
• Regularly rotate API tokens
• Monitor API access logs in Proxmox
• Use VPN for remote access when possible

📊 REQUIRED PERMISSIONS:

Minimum permissions needed (least-privilege recipe: docs/SETUP/LLM_ACCESS.md):
   • VM.* - Create, configure and power VMs (VM.Allocate, VM.Audit,
     VM.Config.*, VM.PowerMgmt)
   • Datastore.Audit - List storages and images
   • Datastore.AllocateSpace - Allocate VM disk space
   • Datastore.AllocateTemplate - Download cloud images and upload ISOs
   • Sys.Audit - Read node status (architecture detection)
   • Sys.AccessNetwork - Network access for image download (on the node)
   • SDN.Use - Use network bridges and SDN VNets (checked for every bridge)

Optional: Datastore.Allocate - Delete/ISO-cleanup flows only (removes the per-VM
   cloud-init ISO/snippets; also enables --force-download)

Least-privilege setup uses custom roles scoped per path - built-in roles grant
   far more than the tool uses. Full pveum recipe: docs/SETUP/LLM_ACCESS.md

💡 TROUBLESHOOTING:

Can't connect?
   → Check firewall allows port 8006
   → Verify host IP/hostname is correct
   → Test with curl command above

Authentication fails?
   → Verify username format includes realm (@pam, @pve)
   → Check token ID format: user@realm!tokenname
   → Ensure token/password is correct
   → Verify user has required permissions

No VMs visible?
   → Check node name is correct (case-sensitive)
   → Verify user has permissions on that node
   → Ensure VMs exist on specified node" 80 78
            ;;
        3)
            ui_msg "Connection Troubleshooting" " 🔧 Connection Troubleshooting Guide

This section covers common connection issues and their solutions.
For general troubleshooting, see '🔧 Troubleshooting' in main help menu.

🔌 CANNOT CONNECT TO PROXMOX HOST

Symptoms:
   • \"Connection refused\" errors
   • \"Host unreachable\" messages
   • Timeout errors

Solutions:
   ✓ Verify host IP/hostname is correct
   ✓ Check Proxmox web UI is accessible in browser
   ✓ Ensure port 8006 is open in firewall
   ✓ Test connectivity: ping YOUR-HOST
   ✓ Test API: curl https://YOUR-HOST:8006/api2/json/version
   ✓ Add -k only for a self-signed cert not in the trust store
   ✓ PROXMOX_VERIFY_TLS=true turns on certificate checking in this tool
   ✓ Check network connectivity (VPN, routing)
   ✓ Verify Proxmox service is running: systemctl status pveproxy

🔐 AUTHENTICATION FAILURES

Symptoms:
   • \"Authentication failed\" errors
   • \"Permission denied\" messages
   • \"Invalid credentials\" errors

Solutions:
   ✓ Verify username format includes realm:
     Correct: root@pam, admin@pve, user@ldap
     Wrong: root, admin, user
   ✓ Check password is correct (case-sensitive)
   ✓ For API tokens, verify format: user@realm!tokenname
   ✓ Ensure token secret is correct (no extra spaces)
   ✓ Check user account is not locked/disabled
   ✓ Verify user has required permissions (see below)
   ✓ Try logging into Proxmox web UI with same credentials

🔑 PERMISSION ISSUES

Symptoms:
   • \"Permission denied\" for specific operations
   • Can connect but can't create VMs
   • Can't see VMs or storage

Solutions:
   ✓ Check user has PVEVMAdmin role or equivalent (least-privilege
     recipe: docs/SETUP/LLM_ACCESS.md)
   ✓ Verify permissions on specific resources:
     - Datacenter → Permissions → Users
     - Check user's roles and paths
   ✓ For API tokens, ensure 'Privilege Separation' is unchecked
     (or token has its own permissions assigned)
   ✓ Verify user has access to target node
   ✓ Check storage pool permissions
   ✓ Ensure user can access network bridges

🌐 NODE DETECTION ISSUES

Symptoms:
   • \"Node not found\" errors
   • Wrong node selected
   • Can't see expected node

Solutions:
   ✓ Verify node name is correct (case-sensitive!)
   ✓ Check node is online in Proxmox web UI
   ✓ For clusters, ensure node is part of cluster
   ✓ List nodes via the API: curl -H \"Authorization: ...\" \\
     https://HOST:8006/api2/json/nodes
   ✓ Check node name matches exactly (no typos)

🔒 SSL CERTIFICATE ISSUES

Symptoms:
   • SSL certificate errors
   • \"Certificate verification failed\"
   • HTTPS warnings

Solutions:
   ✓ Add -k only for a self-signed cert not in the trust store
   ✓ PROXMOX_VERIFY_TLS=true turns on certificate checking in this tool
   ✓ For production: Install proper SSL certificate
   ✓ Wizard accepts self-signed certs unless PROXMOX_VERIFY_TLS=true
   ✓ Check system time is correct (affects cert validation)
   ✓ Update CA certificates: update-ca-certificates

📡 NETWORK ISSUES

Symptoms:
   • Intermittent connection failures
   • Slow API responses
   • Timeouts

Solutions:
   ✓ Check network stability (packet loss)
   ✓ Verify DNS resolution: nslookup YOUR-HOST
   ✓ Test with IP address instead of hostname
   ✓ Check for proxy/firewall interference
   ✓ Verify MTU settings if using VPN
   ✓ Test from different network if possible

🔍 DEBUGGING TOOLS

Enable Debug Mode:
   ./pmx-wizard.sh --debug

   Or with environment variable:
   DEBUG=true ./pmx-wizard.sh

   This shows:
   • API requests and responses
   • Authentication details (sanitized)
   • Connection attempts
   • Error details

   For file logging (quieter console):
   ./pmx-wizard.sh --debug-file

   For both console and file:
   ./pmx-wizard.sh --debug-all

Manual API Testing:
   # Test version endpoint (no auth required)
   curl https://YOUR-HOST:8006/api2/json/version
   Add -k only for a self-signed cert not in the trust store.
   PROXMOX_VERIFY_TLS=true turns on certificate checking in this tool.

   # Test with API token (credentials on curl stdin, not argv)
   printf 'header = \"Authorization: PVEAPIToken=%s=%s\"\\n' \\
     \"USER@REALM!TOKENNAME\" \"SECRET\" \\
   | curl -K - https://YOUR-HOST:8006/api2/json/nodes
   Add -k only for a self-signed cert not in the trust store.

   # Test with username/password (body on stdin)
   printf 'username=%s&password=%s' \"USER@REALM\" \"PASS\" \\
   | curl -K - -d @- https://YOUR-HOST:8006/api2/json/access/ticket

Check Proxmox Logs:
   • API access: /var/log/pveproxy/access.log
   • Proxy errors: /var/log/pveproxy/error.log
   • System log: journalctl -u pveproxy

Wizard Debug Logs:
   • Location: ./debug_logs/
   • Files: proxmox_wizard_debug_*.log
   • Enable: DEBUG_FILE=true ./pmx-wizard.sh

🆘 STILL HAVING ISSUES?

1. Verify basic connectivity:
   ping YOUR-HOST

2. Test Proxmox web UI:
   Open https://YOUR-HOST:8006 in browser

3. Check Proxmox service:
   systemctl status pveproxy pvedaemon

4. Review Proxmox logs:
   journalctl -u pveproxy -n 50

5. Test with minimal curl command:
   curl https://YOUR-HOST:8006/api2/json/version

6. Enable wizard debug mode and review logs

7. Check Proxmox forum for similar issues:
   forum.proxmox.com

💡 COMMON MISTAKES:

❌ Using username without realm: \"root\" instead of \"root@pam\"
❌ Wrong token format: Missing ! separator or realm
❌ Incorrect node name: Case-sensitive, must match exactly
❌ Firewall blocking port 8006
❌ Using wrong Proxmox host IP/hostname
❌ Insufficient user permissions
❌ Expired or revoked API token" 80 78
            ;;
        4)
            ui_msg "Best Practices & Security" " 🔒 Best Practices & Security Guidelines

🔑 AUTHENTICATION BEST PRACTICES

API Tokens (Recommended):
   ✓ Use API tokens for all automation and scripts
   ✓ Create separate tokens for different purposes
   ✓ Use descriptive token names (e.g., backup-token, wizard-token)
   ✓ Rotate tokens regularly (every 90 days recommended)
   ✓ Revoke unused tokens immediately
   ✓ Never commit tokens to version control
   ✓ Store tokens securely (password manager, vault)

Passwords:
   ✓ Use strong, unique passwords (16+ characters)
   ✓ Enable two-factor authentication in Proxmox
   ✓ Never hardcode passwords in scripts
   ✓ Use password managers
   ✓ Rotate passwords regularly
   ✓ Avoid reusing passwords across systems

🌐 NETWORK SECURITY

Remote Access:
   ✓ Use VPN for remote Proxmox access
   ✓ Restrict API access by IP (Proxmox firewall)
   ✓ Use proper SSL certificates (not self-signed)
   ✓ Enable HTTPS only (disable HTTP)
   ✓ Consider using SSH tunnels for API access
   ✓ Monitor API access logs regularly

Firewall Configuration:
   ✓ Limit port 8006 to trusted networks
   ✓ Use Proxmox built-in firewall
   ✓ Enable rate limiting for API
   ✓ Block unused ports
   ✓ Log all connection attempts

👤 USER MANAGEMENT

Account Strategy:
   ✓ Create dedicated users for different purposes:
     - wizard-user: For this wizard
     - backup-user: For backup operations
     - monitoring-user: For monitoring tools
   ✓ Never use root@pam for automation
   ✓ Use principle of least privilege
   ✓ Document user purposes and permissions
   ✓ Regularly audit user accounts
   ✓ Disable/remove unused accounts

Permission Management:
   ✓ Use built-in roles when possible (PVEVMAdmin, etc.); see
     docs/SETUP/LLM_ACCESS.md for least privilege
   ✓ Create custom roles for specific needs
   ✓ Grant permissions at appropriate level:
     - Datacenter: For cluster-wide access
     - Node: For node-specific access
     - VM: For individual VM access
   ✓ Review permissions quarterly
   ✓ Use groups for team-based access

🔐 VM SECURITY

User Access:
   ✓ Use SSH keys instead of passwords
   ✓ Disable password authentication in SSH (production)
   ✓ Use strong passwords if password auth required
   ✓ Create unique users per VM (not shared accounts)
   ✓ Limit sudo access (use NOPASSWD sparingly)
   ✓ Regularly update SSH keys
   ✓ Use ed25519 keys (more secure than RSA)

Cloud-Init Security:
   ✓ Never include plain-text passwords in templates
   ✓ Use password hashes (wizard does this automatically)
   ✓ Protect template files (chmod 600)
   ✓ Don't commit templates with secrets to git
   ✓ Use separate templates for different environments
   ✓ Review cloud-init configs before deployment

📊 MONITORING & AUDITING

What to Monitor:
   ✓ API access logs (/var/log/pveproxy/access.log)
   ✓ Failed authentication attempts
   ✓ VM creation/deletion events
   ✓ Resource usage (CPU, RAM, storage)
   ✓ Network traffic patterns
   ✓ Storage capacity
   ✓ Backup success/failure

Alerting:
   ✓ Set up alerts for failed logins
   ✓ Monitor resource thresholds
   ✓ Alert on unusual API activity
   ✓ Track VM state changes
   ✓ Monitor backup completion

💾 BACKUP & RECOVERY

Configuration Backups:
   ✓ Backup Proxmox configuration regularly
   ✓ Export VM templates and save externally
   ✓ Version control cloud-init configs
   ✓ Document network configurations
   ✓ Keep CSV files for batch deployments
   ✓ Backup wizard configuration files

VM Backups:
   ✓ Use Proxmox backup scheduler
   ✓ Store backups on separate storage
   ✓ Test restore procedures regularly
   ✓ Keep multiple backup generations
   ✓ Document backup retention policy

🔄 UPDATE & MAINTENANCE

Keep Systems Updated:
   ✓ Update Proxmox VE regularly
   ✓ Apply security patches promptly
   ✓ Update VM operating systems
   ✓ Keep wizard script updated
   ✓ Update dependencies (jq, curl, etc.)

Maintenance Tasks:
   ✓ Review and clean up old VMs
   ✓ Remove unused templates
   ✓ Clean up old backups
   ✓ Review and update firewall rules
   ✓ Audit user accounts and permissions
   ✓ Check storage usage and plan capacity

💡 PERFORMANCE BEST PRACTICES

Resource Allocation:
   ✓ Don't overcommit resources
   ✓ Leave headroom for peak usage (20-30%)
   ✓ Use appropriate VM sizing
   ✓ Monitor actual usage vs allocated
   ✓ Right-size VMs based on metrics

Storage:
   ✓ Use SSD for VM disks when possible
   ✓ Separate OS and data disks
   ✓ Use appropriate storage type:
     - local-zfs: Fast, snapshots, compression
     - local-lvm: Fast, thin provisioning
     - NFS/CIFS: Shared storage, migration
   ✓ Monitor IOPS and latency
   ✓ Plan for growth

Network:
   ✓ Use VLANs for isolation
   ✓ Separate management and VM traffic
   ✓ Use appropriate network bridges
   ✓ Monitor bandwidth usage
   ✓ Consider bonding for redundancy

📚 DOCUMENTATION

What to Document:
   ✓ Network topology and IP assignments
   ✓ VM naming conventions
   ✓ Template purposes and configurations
   ✓ User accounts and their purposes
   ✓ Backup schedules and retention
   ✓ Disaster recovery procedures
   ✓ Change management process

🎯 COMPLIANCE & GOVERNANCE

For Regulated Environments:
   ✓ Implement change control process
   ✓ Maintain audit logs
   ✓ Document all access
   ✓ Regular security assessments
   ✓ Compliance reporting
   ✓ Data classification and handling
   ✓ Incident response procedures

🔍 SECURITY CHECKLIST

Before Going to Production:
   □ API tokens configured (not passwords)
   □ Firewall rules in place
   □ SSL certificates installed
   □ User permissions reviewed
   □ Monitoring and alerting configured
   □ Backup strategy implemented
   □ Documentation completed
   □ Security audit performed
   □ Disaster recovery tested
   □ Team trained on procedures" 80 78
            ;;
        5)
            ui_msg "User Permissions & Roles" " 🔑 User Permissions & Roles Guide

📋 UNDERSTANDING PROXMOX PERMISSIONS

Proxmox uses a path-based permission system with roles assigned
to users/groups at different levels of the hierarchy.

Permission Hierarchy:
   /                    (Root - entire datacenter)
   ├── /nodes/          (All nodes)
   │   └── /nodes/pve   (Specific node)
   ├── /storage/        (All storage)
   │   └── /storage/local-zfs  (Specific storage)
   └── /vms/            (All VMs)
       └── /vms/100     (Specific VM)

🎭 BUILT-IN ROLES

Administrator:
   • Full access to everything
   • Can manage users and permissions
   • Use for: Proxmox administrators only

PVEVMAdmin (Recommended for Wizard):
   • Create, modify, delete VMs
   • Start, stop, restart VMs
   • Configure VM settings
   • Allocate storage
   • Use for: VM management, this wizard
   • Note: grants more than the wizard needs - least-privilege
     recipe: docs/SETUP/LLM_ACCESS.md

PVEVMUser:
   • Start, stop, restart VMs
   • View VM configuration
   • Console access
   • Cannot create or delete VMs
   • Use for: End users who only operate VMs

PVEAuditor:
   • Read-only access
   • View all settings
   • Cannot make changes
   • Use for: Monitoring, reporting

PVEDatastoreUser:
   • Datastore.AllocateSpace + Datastore.Audit
   • Allocate disks on a storage and view it
   • Use for: VM disk storage (docs/SETUP/LLM_ACCESS.md)

🔧 REQUIRED PERMISSIONS FOR WIZARD

Minimum Permissions Needed:
   ✓ VM.Allocate - Create new VMs
   ✓ VM.Audit - List and view VMs
   ✓ VM.Config.Disk - Configure VM disks
   ✓ VM.Config.CPU - Configure CPU
   ✓ VM.Config.Memory - Configure RAM
   ✓ VM.Config.Network - Configure network
   ✓ VM.Config.Options - Configure VM options
   ✓ VM.Config.Cloudinit - Attach cloud-init ISO or snippets
   ✓ VM.Config.HWType - Set SCSI controller, VGA and serial
   ✓ VM.PowerMgmt - Start/stop/restart VMs
   ✓ Datastore.AllocateSpace - Use storage
   ✓ Datastore.Audit - View storage
   ✓ Datastore.AllocateTemplate - Download images, upload ISOs
   ✓ SDN.Use - Use network bridges (checked for every bridge)
   ✓ Sys.Audit - Read node status (architecture detection)
   ✓ Sys.AccessNetwork - Network access for image download

Recommended: Assign PVEVMAdmin role at /vms/ path (simple option), or use the
   least-privilege recipe: docs/SETUP/LLM_ACCESS.md

👥 CREATING A DEDICATED WIZARD USER

Step-by-Step:

1. Create User (Proxmox Web UI):
   a) Datacenter → Permissions → Users
   b) Click 'Add'
   c) User name: wizard-user
   d) Realm: pve (Proxmox VE authentication)
   e) Set password
   f) Click 'Add'

2. Assign Role:
   a) Datacenter → Permissions → Add → User Permission
   b) Path: /vms (plus storages/node in use - never at /)
   c) User: wizard-user@pve
   d) Role: PVEVMAdmin
   e) Click 'Add'

3. Create API Token:
   a) Datacenter → Permissions → API Tokens
   b) Click 'Add'
   c) User: wizard-user@pve
   d) Token ID: wizard-token
   e) Privilege Separation: Unchecked (use user permissions)
   f) Click 'Add'
   g) COPY the secret (shown only once!)

4. Use in Wizard:
   • Token ID: wizard-user@pve!wizard-token
   • Token Secret: (paste the secret)

🔐 PRIVILEGE SEPARATION

When creating API tokens, you can choose:

Privilege Separation UNCHECKED (Recommended):
   • Token inherits all user permissions
   • Simpler to manage
   • Token has same access as user
   • Revoke token without affecting user

Privilege Separation CHECKED:
   • Token has separate permissions
   • More granular control
   • Must assign permissions to token separately
   • More complex to manage
   • Use for: Highly restricted automation

📊 PERMISSION EXAMPLES

Example 1: Full VM Management
   User: vmadmin@pve
   Path: /vms (never at /)
   Role: PVEVMAdmin
   Result: Can manage all VMs on all nodes

Example 2: Single Node Status
   User: node1-monitor@pve
   Path: /nodes/pve
   Role: PVEAuditor
   Result: Reads node 'pve' only (VM rights need /vms or a pool)

Example 3: Specific VM Pool
   User: dev-team@pve
   Path: /pool/development
   Role: PVEVMAdmin
   Result: Can manage VMs in 'development' pool only

Example 4: Read-Only Monitoring
   User: monitor@pve
   Path: /vms (view-only; avoid /)
   Role: PVEAuditor
   Result: Can view all VMs, change nothing

🛡️ SECURITY BEST PRACTICES

User Creation:
   ✓ Create dedicated users per purpose
   ✓ Use descriptive names (wizard-user, backup-user)
   ✓ Document user purposes
   ✓ Use pve realm for Proxmox-local users
   ✓ Use ldap/ad realm for enterprise integration

Permission Assignment:
   ✓ Start with minimal permissions
   ✓ Add permissions as needed
   ✓ Use most specific path possible
   ✓ Avoid granting Administrator unless necessary
   ✓ Review permissions regularly

Token Management:
   ✓ Use tokens for automation (not passwords)
   ✓ Create separate tokens per application
   ✓ Use descriptive token IDs
   ✓ Rotate tokens regularly (90 days)
   ✓ Revoke unused tokens immediately
   ✓ Never commit tokens to version control

🔍 TROUBLESHOOTING PERMISSIONS

\"Permission denied\" errors:

1. Check user has required role:
   Datacenter → Permissions → Users → Select user
   View assigned permissions

2. Verify path is correct:
   Permissions are inherited down the tree
   /vms/100 inherits from /vms and /

3. Check API token privileges:
   If using token with privilege separation,
   check token has its own permissions assigned

4. Test with broader permissions:
   Temporarily assign PVEVMAdmin at /vms/ plus the storages in
   use - never at / - then narrow down to specific paths

5. Review Proxmox logs:
   /var/log/pveproxy/access.log
   Look for 403 Forbidden errors

📚 ADVANCED: CUSTOM ROLES

Creating Custom Roles:

1. Datacenter → Permissions → Roles
2. Click 'Create'
3. Name: CustomVMRole
4. Select specific privileges needed
5. Click 'Create'

Example Custom Role (VM Creator Only):
   Privileges:
   • VM.Allocate
   • VM.Config.*
   • Datastore.AllocateSpace
   • SDN.Use

   Use case: Users who can create VMs but not delete them

🎓 LEARNING MORE

Proxmox Documentation:
   • User Management: pve.proxmox.com/wiki/User_Management
   • Permissions: pve.proxmox.com/wiki/Permissions
   • API Tokens: pve.proxmox.com/wiki/Proxmox_VE_API#API_Tokens

💡 QUICK REFERENCE

For This Wizard:
   • Recommended Role: PVEVMAdmin (simple option) or custom
     roles - least privilege: docs/SETUP/LLM_ACCESS.md
   • Recommended Path: /vms plus the storages and node in use
   • Authentication: API Token (privilege separation OFF)
   • Minimum Permissions: See 'Required Permissions' above

For End Users:
   • Recommended Role: PVEVMUser
   • Recommended Path: /vms/<specific-vm-id>
   • Authentication: Username/Password with 2FA" 80 78
            ;;
    esac
}

# Show debug information and logs
show_debug_info() {
    local choice
    choice=$(ui_menu "Debug & Logging Information" "Choose debug option:" 1 "📊 Current Status & Configuration" 2 "📝 View Recent Log Entries" 3 "🔧 Toggle Debug Mode" 4 "📋 Toggle Verbose Mode" 5 "🗑️  Clear Log File")

    case $choice in
        1)
            local status_info=""
            status_info+="🔍 Debug & Configuration Status\n\n"
            status_info+="Debug Mode: $([ "$DEBUG_MODE" = true ] && echo "✅ Enabled" || echo "❌ Disabled")\n"
            status_info+="Verbose Mode: $([ "$VERBOSE_MODE" = true ] && echo "✅ Enabled" || echo "❌ Disabled")\n"
            status_info+="Log File: $LOG_FILE\n"
            status_info+="Log Size: $([ -f "$LOG_FILE" ] && du -h "$LOG_FILE" | cut -f1 || echo "0B")\n\n"

            status_info+="🔗 Connection Status:\n"
            status_info+="Auth Method: ${AUTH_METHOD:-None}\n"
            status_info+="Proxmox Host: ${PROXMOX_HOST}\n"
            status_info+="Proxmox Node: ${PROXMOX_NODE:-Auto-detect}\n"
            status_info+="Is Proxmox Node: $([ "$IS_PROXMOX_NODE" = true ] && echo "Yes" || echo "No")\n"
            status_info+="Has PVE Commands: $([ "$HAS_PVE_COMMANDS" = true ] && echo "Yes" || echo "No")\n\n"

            status_info+="🌐 Environment Variables:\n"
            status_info+="PROXMOX_TOKEN_ID: $([ -n "$PROXMOX_TOKEN_ID" ] && echo "Set" || echo "Not set")\n"
            status_info+="PROXMOX_TOKEN_SECRET: $([ -n "$PROXMOX_TOKEN_SECRET" ] && echo "Set" || echo "Not set")\n"
            status_info+="PROXMOX_USER: $([ -n "$PROXMOX_USER" ] && echo "Set" || echo "Not set")\n"
            status_info+="PROXMOX_PASSWORD: $([ -n "$PROXMOX_PASSWORD" ] && echo "Set" || echo "Not set")\n"

            ui_msg "Debug Status" "$status_info"
            ;;
        2)
            if [ -f "$LOG_FILE" ]; then
                local recent_logs=$(tail -50 "$LOG_FILE" 2>/dev/null || echo "No logs available")
                ui_pager "Recent Log Entries (Last 50)" <(echo "$recent_logs")
            else
                ui_msg "Log File" "Log file not found: $LOG_FILE"
            fi
            ;;
        3)
            if [ "$DEBUG_MODE" = true ]; then
                DEBUG_MODE=false
                ui_msg "Debug Mode" "🔍 Debug mode disabled.\n\nDebug messages will no longer be shown."
            else
                DEBUG_MODE=true
                ui_msg "Debug Mode" "🔍 Debug mode enabled.\n\nDetailed debug information will be shown and logged."
            fi
            ;;
        4)
            if [ "$VERBOSE_MODE" = true ]; then
                VERBOSE_MODE=false
                ui_msg "Verbose Mode" "📝 Verbose mode disabled.\n\nVerbose messages will no longer be shown."
            else
                VERBOSE_MODE=true
                ui_msg "Verbose Mode" "📝 Verbose mode enabled.\n\nAdditional information will be shown during operations."
            fi
            ;;
        5)
            if ui_confirm "Clear Log File" "Are you sure you want to clear the log file?\n\nThis will permanently delete all logged information.\n\nFile: $LOG_FILE"; then
                > "$LOG_FILE"
                ui_msg "Log Cleared" "✅ Log file cleared successfully."
                info_log "Log file cleared by user"
            fi
            ;;
    esac
}

# Get system information for welcome screen
get_system_info() {
    local pve_version="Unknown"
    local storage_info="Unknown"
    local vm_count="Unknown"

    # Get Proxmox version
    if [ -n "$AUTH_METHOD" ]; then
        local response=$(proxmox_api_call "GET" "/version" 2>/dev/null)
        pve_version=$(echo "$response" | jq -r '.data.version // "Unknown"' 2>/dev/null)
    fi

    # Get storage information
    if [ -n "$AUTH_METHOD" ]; then
        local response=$(proxmox_api_call "GET" "/storage" 2>/dev/null)
        if [[ -n "$response" ]]; then
            storage_info=$(echo "$response" | jq -r '.data | length' 2>/dev/null || echo "Unknown")
        fi
    fi

    # Get VM count
    if [ -n "$AUTH_METHOD" ]; then
        local nodes_resp=$(proxmox_api_call "GET" "/nodes" 2>/dev/null)
        local node_count=$(echo "$nodes_resp" | jq -r '.data | length' 2>/dev/null || echo "0")
        if [ "$node_count" -gt 1 ]; then
            local resources_resp=$(proxmox_api_call "GET" "/cluster/resources" 2>/dev/null)
            local qemu_count=$(echo "$resources_resp" | jq -r '[.data[]? | select(.type == "qemu")] | length' 2>/dev/null || echo "0")
            local lxc_count=$(echo "$resources_resp" | jq -r '[.data[]? | select(.type == "lxc")] | length' 2>/dev/null || echo "0")
            vm_count=$((qemu_count + lxc_count))
        else
            local qemu_response=$(proxmox_api_call "GET" "/nodes/$PROXMOX_NODE/qemu" 2>/dev/null)
            local lxc_response=$(proxmox_api_call "GET" "/nodes/$PROXMOX_NODE/lxc" 2>/dev/null)
            local qemu_count=$(echo "$qemu_response" | jq -r '.data | length' 2>/dev/null || echo "0")
            local lxc_count=$(echo "$lxc_response" | jq -r '.data | length' 2>/dev/null || echo "0")
            vm_count=$((qemu_count + lxc_count))
        fi
    fi

    # Show connection status with actual target
    local connection_status=""
    if [ "$AUTH_METHOD" = "local" ]; then
        connection_status="Local"
    elif [ "$AUTH_METHOD" = "token" ]; then
        connection_status="API Token → $PROXMOX_HOST"
    elif [ "$AUTH_METHOD" = "password" ]; then
        connection_status="API Auth → $PROXMOX_HOST"
    else
        connection_status="No Connection"
        pve_version="Not Connected"
        storage_info="N/A"
        vm_count="N/A"
    fi

    echo "Proxmox VE: $pve_version | Storage: $storage_info | VMs: $vm_count | Auth: $connection_status"
}

# Enhanced navigation functions
push_navigation_history() {
    local current_location="$1"
    NAVIGATION_HISTORY+=("$current_location")
}

pop_navigation_history() {
    if [ ${#NAVIGATION_HISTORY[@]} -gt 0 ]; then
        unset 'NAVIGATION_HISTORY[${#NAVIGATION_HISTORY[@]}-1]'
    fi
}

get_current_location() {
    if [ ${#NAVIGATION_HISTORY[@]} -gt 0 ]; then
        echo "${NAVIGATION_HISTORY[${#NAVIGATION_HISTORY[@]}-1]}"
    else
        echo "main_menu"
    fi
}

# Enhanced exit confirmation with save option
confirm_exit_with_save() {
    local title="$1"
    local message="$2"

    # Check if we have any configuration to save
    local has_config=false
    if [[ -n "$VMNAME" ]] || [[ -n "$VMID" ]] || [[ -n "$RAM" ]]; then
        has_config=true
    fi

    if $has_config; then
        local choice
        choice=$(ui_menu "$title" "$message\n\nWhat would you like to do?" 1 "💾 Save configuration and exit" 2 "🚪 Exit without saving" 3 "🔙 Continue working" 4 "🏠 Return to main menu")
        local dialog_exit_code=$?
        rm -f "$temp_file"

        # If dialog was cancelled, default to continue
        if [ $dialog_exit_code -ne 0 ]; then
            return 1  # Continue
        fi

        case $choice in
            1) save_config; return 0 ;;  # Exit
            2) return 0 ;;               # Exit without saving
            3) return 1 ;;               # Continue
            4) return 2 ;;               # Main menu
            *) return 1 ;;               # Continue (default)
        esac
    else
        if ui_confirm "$title" "$message"; then
            return 0  # Exit
        else
            return 1  # Continue
        fi
    fi
}

# Generate CLI command from current configuration
generate_cli_command() {
    local cmd="./pmx-wizard.sh"

    # Add required parameters
    [ -n "$VMID" ] && cmd+=" --vmid $VMID"
    [ -n "$VMNAME" ] && cmd+=" --vmname \"$VMNAME\""

    # Add VM configuration
    [ -n "$RAM" ] && cmd+=" --ram $RAM"
    [ -n "$CPUCORES" ] && cmd+=" --cpucores $CPUCORES"
    [ -n "$STORAGE" ] && cmd+=" --storage $STORAGE"
    [ -n "$DISK_SIZE" ] && cmd+=" --disk-size $DISK_SIZE"
    [ -n "$ARCH" ] && cmd+=" --arch $ARCH"

    # Add network configuration
    [ -n "$BRIDGE" ] && cmd+=" --bridge $BRIDGE"
    [ -n "$VLAN_TAG" ] && cmd+=" --vlan $VLAN_TAG --vlan-mode $(vlan_mode_effective)"
    [ -n "$VMMAC" ] && cmd+=" --mac $VMMAC"

    if [ -n "$NETWORK_TYPE" ]; then
        cmd+=" --network-type $NETWORK_TYPE"
        if [ "$NETWORK_TYPE" = "static" ]; then
            [ -n "$IPV4_ADDRESS" ] && cmd+=" --ipv4-address $IPV4_ADDRESS"
            [ -n "$IPV4_GATEWAY" ] && cmd+=" --ipv4-gateway $IPV4_GATEWAY"
            [ -n "$IPV4_PREFIX" ] && cmd+=" --ipv4-prefix $IPV4_PREFIX"
            [ -n "$IPV4_DNS1" ] && [ -n "$IPV4_DNS2" ] && cmd+=" --ipv4-dns $IPV4_DNS1,$IPV4_DNS2"
            [ -n "$IPV4_DNS1" ] && [ -z "$IPV4_DNS2" ] && cmd+=" --ipv4-dns $IPV4_DNS1"
        fi
    fi

    # Add user configuration
    [ -n "$USERNAME" ] && cmd+=" --username \"$USERNAME\""
    [ -n "$PASSWORD_HASH" ] && cmd+=" --password-file \"\$HOME/.pmx-wizard/password.txt\""
    [ -n "$SSH_KEY" ] && cmd+=" --ssh-key \"$SSH_KEY\""

    # Add cloud-init configuration
    [ -n "$VMCLOUDINITURL" ] && cmd+=" --cloudimage \"$VMCLOUDINITURL\""
    [ -n "$PACKAGES_URL" ] && cmd+=" --packages-url \"$PACKAGES_URL\""

    # Add cloud-init template if set
    if [ -n "$CLOUDINIT_TEMPLATE" ]; then
        local template_name=$(basename "$CLOUDINIT_TEMPLATE" .yaml)
        cmd+=" --cloudinit-template $template_name"
    fi

    # Add node placement and download options
    [ -n "$TARGET_NODE" ] && cmd+=" --node $TARGET_NODE"
    [ "$FORCE_DOWNLOAD" = true ] && cmd+=" --force-download"

    # Add auto-start flag
    cmd+=" --auto-start"

    echo "$cmd"
}

# Show CLI command for current configuration
show_cli_command() {
    if [ -z "$VMID" ] && [ -z "$VMNAME" ]; then
        ui_msg "No Configuration" "No configuration loaded.\n\nPlease:\n• Create a new VM configuration, or\n• Load a saved configuration, or\n• Load a template\n\nThen you can view the CLI command."
        return 1
    fi

    local cli_cmd=$(generate_cli_command)

    # Format the command for better readability
    local formatted_cmd=$(echo "$cli_cmd" | sed 's/ --/\n    --/g')
    local tip_msg="You can create this VM using the following CLI command:\n\n"
    tip_msg+="$formatted_cmd\n\n💡 Tips:\n"
    tip_msg+="• Copy this command to use in scripts\n"
    tip_msg+="• Modify parameters as needed\n"
    tip_msg+="• Password: if needed, create \$HOME/.pmx-wizard/password.txt (chmod 600)\n"
    tip_msg+="• Use --quiet for silent execution\n"
    tip_msg+="• Use --batch for default values\n\n"
    tip_msg+="📝 To copy: Select text in terminal and use Ctrl+Shift+C"
    ui_msg "📋 CLI Command for Current Configuration" "$tip_msg"

    # Also offer to save to file
    if ui_confirm "Save Command" "Would you like to save this command to a file?"; then
        local save_file="$HOME/vm-${VMID:-config}-cli-command.sh"

        cat > "$save_file" << EOF
#!/bin/bash
# CLI command to create VM: ${VMNAME:-Unnamed}
# Generated: $(date)
# Configuration: ${CONFIG_FILE:-None}
# Password: put the plaintext password in \$HOME/.pmx-wizard/password.txt (chmod 600)

$cli_cmd
EOF
        chmod +x "$save_file"

        ui_msg "Command Saved" "CLI command saved to:\n\n$save_file\n\nYou can run it with:\n\nbash $save_file\n\nor\n\n./$save_file"
    fi
}

# Enhanced welcome screen with better navigation
show_welcome() {
    push_navigation_history "main_menu"

    while true; do
        local system_info=$(get_system_info)
        local config_status="No saved configuration"

        if [[ -f "$CONFIG_FILE" ]]; then
            local config_date=$(stat -c %y "$CONFIG_FILE" 2>/dev/null | cut -d' ' -f1)
            config_status="Last saved: $config_date"
        fi
        choice=$(ui_menu "PMX Wizard v0.1.0 for Proxmox" "Welcome to PMX Wizard, a Cloud-init Manager for Proxmox\n\nSystem Info: $system_info\nConfig Status: $config_status\n\nChoose an option:" 1 "🚀 Create new VM configuration" 2 "📁 Load saved configuration" 3 "⚡ Create VM from template (direct)" 4 "📋 Template Management" 5 "📦 Batch VM Deployment" 6 "🖥️  Manage Existing VMs/LXCs" 7 "🔧 Check system requirements" 8 "🔗 Configure Proxmox connection" 9 "📊 Show system information" 10 "🔍 Debug & Logging" 11 "💾 Save current config" 12 "📋 Show CLI command" 13 "❓ Show help" 14 "🎨 Wizard UI (now: $UI_BACKEND)" 15 "🚪 Exit")

        local exit_code=$?
        rm -f "$temp_file"

        # Handle dialog cancellation (ESC key)
        if [ $exit_code -ne 0 ]; then
            confirm_exit_with_save "Confirm Exit" "Are you sure you want to exit the wizard?"
            local exit_choice=$?
            case $exit_choice in
                0) cleanup_and_exit 0 ;;        # Exit completely
                1) continue ;;      # Continue
                2) continue ;;      # Main menu (already here)
            esac
        fi

        case $choice in
            1)
                # Starting fresh wizard - clear TARGET_NODE but preserve CACHED_TARGET_NODE
                # This ensures the Scenario 1 prompt will appear if a cached node exists
                # Only clear if not set via CLI
                if [ "$CLI_NODE_SET" != "true" ]; then
                    debug_log "Starting fresh wizard - clearing TARGET_NODE (preserving CACHED_TARGET_NODE)"
                    TARGET_NODE=""
                fi
                CURRENT_STEP=1
                COMPLETED_STEPS=()
                return 0
                ;;
            2)
                if load_config; then
                    CURRENT_STEP=1
                    return 0
                else
                    continue
                fi
                ;;
            3)
                load_template_and_create_vm
                continue
                ;;
            4)
                template_management_menu
                continue
                ;;
            5)
                batch_deployment_menu
                continue
                ;;
            6)
                vm_management_menu
                continue
                ;;
            7)
                show_system_requirements
                continue
                ;;
            8)
                configure_proxmox_credentials
                continue
                ;;
            9)
                show_system_information
                continue
                ;;
            10)
                show_debug_info
                continue
                ;;
            11)
                if [[ -n "$VMNAME" ]] || [[ -n "$VMID" ]]; then
                    save_config
                else
                    ui_msg "No Configuration" "No configuration to save. Please configure a VM first."
                fi
                continue
                ;;
            12)
                show_cli_command
                continue
                ;;
            13)
                show_help_dialog
                continue
                ;;
            14)
                choose_ui_backend
                continue
                ;;
            15)
                # Exit option - ensure we actually exit
                confirm_exit_with_save "Confirm Exit" "Are you sure you want to exit the wizard?"
                local exit_choice=$?
                case $exit_choice in
                    0) cleanup_and_exit 0 ;;        # Exit completely
                    1) continue ;;                   # Continue wizard
                    2) continue ;;                   # Main menu (already here)
                esac
                ;;
            *) continue ;;
        esac
    done
}

# Main menu → Wizard UI: pick a backend and remember it (--tui / PMXWIZ_UI still override per run).
choose_ui_backend() {
    local pick saved
    saved=$(ui_saved_backend)
    pick=$(ui_menu --default "${saved:-auto}" "Wizard UI" "Choose the interface used next time (saved to $PMXWIZ_UI_PREF_FILE).\n\nCurrent: $UI_BACKEND" \
        auto "Auto: whiptail, dialog, gum, plain" gum "gum (inline)" dialog "dialog (full screen)" \
        whiptail "whiptail (full screen)" plain "Plain bash prompts") || return 0
    ui_save_backend "$pick" || { ui_msg "Wizard UI" "❌ Could not save to $PMXWIZ_UI_PREF_FILE"; return 0; }
    PMXWIZ_UI=$pick
    _ui_detect
    local theme=""
    if [ "$pick" != gum ] && [ "$pick" != plain ]; then
        theme=$(ui_menu --default "$(_ui_theme)" "Wizard UI" "Colour theme for dialog / whiptail:" \
            dark "Dark (light text on black)" light "Light (dark text on grey)") || theme=""
        if [ -n "$theme" ]; then
            ui_save_theme "$theme" || { ui_msg "Wizard UI" "❌ Could not save to $PMXWIZ_THEME_PREF_FILE"; return 0; }
            PMXWIZ_THEME=$theme
        fi
    fi
    ui_msg "Wizard UI" "✅ Saved: $pick${theme:+, $theme theme} (using $UI_BACKEND)"
}

# System requirements check dialog
show_system_requirements() {
    local req_status=""
    local all_good=true

    # Check each requirement
    local tui found=""
    for tui in whiptail dialog gum; do command -v "$tui" &> /dev/null && found+="$tui "; done
    if [ -n "$found" ]; then
        req_status+="✅ TUI available: ${found% } (in use: $UI_BACKEND)\n"
    else
        req_status+="ℹ️  whiptail/dialog/gum - Optional (running in plain-bash fallback mode)\n"
    fi

    if command -v cloud-localds &> /dev/null; then
        req_status+="✅ cloud-image-utils - Cloud-init tools\n"
    else
        req_status+="❌ cloud-image-utils - Cloud-init tools (MISSING)\n"
        all_good=false
    fi

    if command -v mkpasswd &> /dev/null; then
        req_status+="✅ whois - Password hashing utility\n"
    else
        req_status+="❌ whois - Password hashing utility (MISSING)\n"
        all_good=false
    fi

    if command -v curl &> /dev/null; then
        req_status+="✅ curl - Download utility\n"
    else
        req_status+="❌ curl - Download utility (MISSING)\n"
        all_good=false
    fi

    if command -v qemu-img &> /dev/null; then
        req_status+="✅ qemu-utils - Disk image tools\n"
    else
        req_status+="⚠️  qemu-utils - Disk image tools (OPTIONAL)\n"
    fi

    # Check Proxmox access (API; local mode = pvesh on the node)
    if [ -n "$AUTH_METHOD" ]; then
        req_status+="✅ Proxmox VE - VM management (API: $AUTH_METHOD)\n"
    else
        req_status+="❌ Proxmox VE - VM management (MISSING)\n"
        req_status+="   Configure API access or run on Proxmox node\n"
        all_good=false
    fi

    local title="System Requirements Check"
    if $all_good; then
        title+=" - ✅ All Good!"
    else
        title+=" - ❌ Issues Found"
    fi

    ui_msg "$title" "$req_status\n\nMissing packages can be auto-installed when you start the wizard."
}

# System information dialog
show_system_information() {
    local sys_info=""

    # System basics
    sys_info+="🖥️  System Information:\n"
    sys_info+="OS: $(lsb_release -d 2>/dev/null | cut -f2 || echo "Unknown")\n"
    sys_info+="Kernel: $(uname -r)\n"
    sys_info+="Architecture: $(uname -m)\n\n"

    # Connection status
    sys_info+="🔗 Proxmox Connection:\n"
    if [ -n "$AUTH_METHOD" ]; then
        sys_info+="Status: Connected ($AUTH_METHOD)\n"
        sys_info+="Host: $PROXMOX_HOST\n"
        if [ -n "$PROXMOX_NODE" ]; then
            sys_info+="Node: $PROXMOX_NODE\n"
        fi
    else
        sys_info+="Status: Not connected\n"
    fi
    sys_info+="\n"

    # Proxmox info
    if [ -n "$AUTH_METHOD" ]; then
        sys_info+="🔧 Proxmox VE (API):\n"
        local response=$(proxmox_api_call "GET" "/version" 2>/dev/null)
        local version_info=$(echo "$response" | jq -r '.data.version // "Unknown"' 2>/dev/null)
        sys_info+="Version: $version_info\n\n"
    fi

    # Storage info
    if [ -n "$AUTH_METHOD" ]; then
        sys_info+="💾 Storage Pools (API):\n"
        local response=$(proxmox_api_call "GET" "/storage" 2>/dev/null)
        if [[ -n "$response" ]]; then
            local storage_info=$(echo "$response" | jq -r '.data[] | "\(.storage) (\(.type))"' 2>/dev/null | head -5)
            sys_info+="$storage_info\n\n"
        else
            sys_info+="No storage pools found\n\n"
        fi
    fi

    # Network info
    sys_info+="🌐 Network Bridges:\n"
    local bridges=""

    # Bridges of the Proxmox node via the API (local mode = pvesh)
    if [ -n "$AUTH_METHOD" ] && [ -n "$PROXMOX_NODE" ]; then
        debug_log "Fetching network bridges from node $PROXMOX_NODE via API"
        local network_response=$(proxmox_api_call "GET" "/nodes/$PROXMOX_NODE/network" 2>/dev/null)
        if [[ -n "$network_response" ]] && [[ "$network_response" != "ERROR" ]]; then
            bridges=$(echo "$network_response" | jq -r '.data[] | select(.type == "bridge") | .iface' 2>/dev/null | head -5)
            if [[ -n "$bridges" ]]; then
                debug_log "Found bridges via API: $bridges"
            fi
        fi
    fi

    # Fallback to local detection if running on Proxmox node or if API failed
    if [[ -z "$bridges" ]]; then
        bridges=$(ip link show type bridge 2>/dev/null | grep -o "^[0-9]*: [^:]*" | cut -d' ' -f2 | head -5)
        if [[ -n "$bridges" ]]; then
            debug_log "Found bridges via local ip command: $bridges"
        fi
    fi

    if [[ -n "$bridges" ]]; then
        sys_info+="$bridges\n\n"
    else
        sys_info+="No bridges found\n\n"
    fi

    # Cluster and VM info
    if [ -n "$AUTH_METHOD" ]; then
        # Get cluster information
        local nodes_response=$(proxmox_api_call "GET" "/nodes" 2>/dev/null)

        if [[ "$nodes_response" != "ERROR" ]] && [[ -n "$nodes_response" ]]; then
            local node_count=$(echo "$nodes_response" | jq -r '.data | length' 2>/dev/null || echo "0")

            if [ "$node_count" -gt 1 ]; then
                sys_info+="🏢 Cluster Information:\n"
                sys_info+="Nodes: $node_count\n"

                # Show cluster nodes
                while IFS= read -r node_info; do
                    [ -z "$node_info" ] && continue
                    sys_info+="  $node_info\n"
                done <<< "$(echo "$nodes_response" | jq -r '.data[] | "• \(.node): \(.status) (CPU: \(.cpu*100|floor)%, Mem: \(.mem/1024/1024/1024|floor)GB/\(.maxmem/1024/1024/1024|floor)GB)"' 2>/dev/null)"

                sys_info+="\n"

                # Get cluster-wide VM counts using cluster resources
                local resources_response=$(proxmox_api_call "GET" "/cluster/resources" 2>/dev/null)

                if [[ "$resources_response" != "ERROR" ]] && [[ -n "$resources_response" ]]; then
                    local total_qemu=$(echo "$resources_response" | jq -r '.data[] | select(.type == "qemu") | .vmid' 2>/dev/null | wc -l)
                    local total_lxc=$(echo "$resources_response" | jq -r '.data[] | select(.type == "lxc") | .vmid' 2>/dev/null | wc -l)

                    sys_info+="🖥️  Cluster VMs/Containers: $total_qemu VMs, $total_lxc containers\n"

                    # Per-node breakdown
                    sys_info+="Per-node breakdown:\n"
                    while IFS= read -r node; do
                        [ -z "$node" ] && continue
                        local node_qemu=$(echo "$resources_response" | jq -r ".data[] | select(.type == \"qemu\" and .node == \"$node\") | .vmid" 2>/dev/null | wc -l)
                        local node_lxc=$(echo "$resources_response" | jq -r ".data[] | select(.type == \"lxc\" and .node == \"$node\") | .vmid" 2>/dev/null | wc -l)
                        sys_info+="  $node: $node_qemu VMs, $node_lxc containers\n"
                    done <<< "$(echo "$nodes_response" | jq -r '.data[] | .node' 2>/dev/null)"

                else
                    # Fallback: scan each node individually
                    sys_info+="🖥️  Cluster VMs/Containers (scanning nodes):\n"
                    local total_qemu=0
                    local total_lxc=0

                    while IFS= read -r node; do
                        [ -z "$node" ] && continue
                        local node_qemu_resp=$(proxmox_api_call "GET" "/nodes/$node/qemu" 2>/dev/null)
                        local node_lxc_resp=$(proxmox_api_call "GET" "/nodes/$node/lxc" 2>/dev/null)

                        local node_qemu=0
                        local node_lxc=0

                        if [[ "$node_qemu_resp" != "ERROR" ]]; then
                            node_qemu=$(echo "$node_qemu_resp" | jq -r '.data | length' 2>/dev/null || echo "0")
                        fi

                        if [[ "$node_lxc_resp" != "ERROR" ]]; then
                            node_lxc=$(echo "$node_lxc_resp" | jq -r '.data | length' 2>/dev/null || echo "0")
                        fi

                        total_qemu=$((total_qemu + node_qemu))
                        total_lxc=$((total_lxc + node_lxc))

                        sys_info+="  $node: $node_qemu VMs, $node_lxc containers\n"
                    done <<< "$(echo "$nodes_response" | jq -r '.data[] | .node' 2>/dev/null)"

                    sys_info+="Total: $total_qemu VMs, $total_lxc containers\n"
                fi

            else
                # Single node environment
                sys_info+="🖥️  Single Node Environment:\n"
                sys_info+="Node: $PROXMOX_NODE\n"

                local qemu_response=$(proxmox_api_call "GET" "/nodes/$PROXMOX_NODE/qemu" 2>/dev/null)
                local lxc_response=$(proxmox_api_call "GET" "/nodes/$PROXMOX_NODE/lxc" 2>/dev/null)
                local qemu_count=$(echo "$qemu_response" | jq -r '.data | length' 2>/dev/null || echo "0")
                local lxc_count=$(echo "$lxc_response" | jq -r '.data | length' 2>/dev/null || echo "0")
                sys_info+="VMs/Containers: $qemu_count VMs, $lxc_count containers\n"
            fi
        else
            sys_info+="🖥️  VMs/Containers: Unable to get cluster information\n"
        fi
    else
        sys_info+="🖥️  VMs/Containers: Connection required\n"
    fi

    ui_msg "System Information" "$sys_info"
}

# Enhanced help dialog with navigation information
show_help_dialog() {
    local help_choice
    help_choice=$(ui_menu "Help - PMX Wizard v0.1.0 for Proxmox" "Choose help topic:" 1 "📖 General Help & Features" 2 "🔗 Connection & Setup Guide" 3 "🚀 Quick Start Guide" 4 "🔧 Troubleshooting" 5 "📚 Advanced Features" 6 "🛠️  Create Environment Config" 7 "🔄 Check for updates")

    case $help_choice in
        1)
            ui_msg "General Help & Features" " 🧙‍♂️ PMX Wizard v0.1.0 for Proxmox
Interactive Cloud-Init VM Creation & Management Tool

⚠️  DISCLAIMER:
This is a third-party utility and is NOT affiliated with, endorsed by,
or produced by Proxmox Server Solutions GmbH. It is an independent
community tool that uses the Proxmox VE API.

📖 WHAT IS THIS WIZARD?
A comprehensive third-party tool for creating and managing cloud-init
enabled virtual machines on Proxmox VE. Supports both local and remote
management with an intuitive dialog-based interface.

✨ KEY FEATURES:
• 🚀 Interactive VM Creation - Step-by-step guided setup
• 🌐 Cloud-Init Integration - Automated OS configuration
• 📋 Template System - Save and reuse VM configurations
• 🔗 Remote Management - Control Proxmox from anywhere via API
• 📦 Batch Deployment - Create multiple VMs at once
• 🖥️  VM Lifecycle Management - Start, stop, restart, monitor, delete
• 🌍 Network Flexibility - DHCP, static IPv4, IPv6, dual-stack
• 🔐 Security First - SSH keys, password hashing, API tokens
• 🔧 Flexible Configuration - Hardware, storage, OS selection
• 📊 Production Ready - Progress tracking, error handling, debugging

📋 MAIN MENU OVERVIEW:
1. 🚀 Create New VM - Launch the interactive VM creation wizard
2. 📁 Load Configuration - Resume from saved configurations
3. 📋 Template Management - Browse, load, and manage templates
4. 📦 Batch Deployment - Deploy multiple VMs from templates/CSV
5. 🖥️  VM Management - Control and monitor existing VMs
6. 🔧 System Requirements - Check dependencies and install tools
7. 🔗 Configure Connection - Set up Proxmox API access
8. ❓ Help - Access this comprehensive help system
9. 📊 System Information - View Proxmox cluster status
10. 💾 Save Configuration - Save your work in progress
11. 🚪 Exit - Exit wizard with optional save

🔧 NAVIGATION TIPS:
• Arrow Keys - Navigate menu options
• Enter - Select highlighted option
• Tab - Switch between buttons (OK/Cancel)
• Escape - Go back to previous screen
• Space - Toggle checkboxes and radio buttons

💡 GETTING STARTED:
First time? Select '🚀 Quick Start Guide' from the help menu!" 35 78
            ;;
        2)
            show_setup_guide
            ;;
        3)
            ui_msg "Quick Start Guide" " 🚀 Quick Start Guide - Create Your First VM in 5 Minutes

📍 STEP 1: INITIAL SETUP (First Time Only)
   If running remotely:
   • Select '🔗 Configure Proxmox connection' from main menu
   • Choose authentication method (API Token recommended)
   • Enter Proxmox host IP/hostname
   • Test connection to verify setup

   If running on Proxmox node:
   • Connection is automatic - skip to Step 2!

📍 STEP 2: START VM CREATION
   • Select '🚀 Create new VM configuration' from main menu
   • Enter unique VM ID (e.g., 100, 101, 102...)
   • Enter VM name (e.g., web-server-01, dev-machine)
   • Choose resources: RAM (default 2GB), CPU cores (default 2)
   • Select storage location (default: local-zfs)

📍 STEP 3: CHOOSE OPERATING SYSTEM
   • Select from image catalog:
     - Ubuntu 24.04 LTS (recommended for beginners)
     - Debian 12, Rocky Linux, AlmaLinux, Fedora, Alpine
   • Image downloads automatically to Proxmox
   • Supports both AMD64 and ARM64 architectures

📍 STEP 4: CONFIGURE NETWORK
   For first VM, choose DHCP (easiest):
   • Automatic IP assignment
   • No manual configuration needed

   Advanced users can configure:
   • Static IPv4 with custom IP/gateway/DNS
   • IPv6 or dual-stack networking
   • VLAN tagging and custom bridges

📍 STEP 5: SET UP USER ACCESS
   Choose authentication method:
   • SSH Key (recommended): Paste your public key
   • Password: Enter password (auto-hashed securely)
   • Both: Maximum flexibility

   Default username: user_name (customizable)
   User gets sudo access automatically

📍 STEP 6: REVIEW AND CREATE
   • Review all settings in summary screen
   • Option to save as template for future use
   • Click 'Create VM' to start deployment
   • VM boots automatically with cloud-init configuration

✅ WHAT HAPPENS NEXT:
   • VM is created on Proxmox
   • Cloud-init configures OS on first boot (1-2 minutes)
   • User account is created with your SSH key/password
   • Network is configured automatically
   • VM is ready to use!

🔑 ACCESSING YOUR VM:
   ssh your-username@vm-ip-address
   (Find IP in Proxmox web UI or use VM Management menu)

💡 PRO TIPS:
   • Save your first successful config as a template
   • Use DHCP for testing, static IPs for production
   • Keep your SSH keys secure and backed up
   • Check '📚 Advanced Features' for templates and batch deployment" 50 78
            ;;
        4)
            ui_msg "Troubleshooting" " 🔧 Troubleshooting Guide - Common Issues & Solutions

🔌 CONNECTION ISSUES

❌ \"Cannot connect to Proxmox host\"
   ✓ Verify Proxmox host IP/hostname is correct
   ✓ Check port 8006 is accessible (firewall rules)
   ✓ Test manually: curl https://YOUR-HOST:8006/api2/json/version
   ✓ Add -k only for a self-signed cert not in the trust store
   ✓ PROXMOX_VERIFY_TLS=true turns on certificate checking in this tool
   ✓ Ensure Proxmox web interface is accessible in browser
   ✓ Check network connectivity (ping, traceroute)

❌ \"Authentication failed\"
   ✓ Verify username format: user@realm (e.g., root@pam, admin@pve)
   ✓ Check password or API token is correct
   ✓ Ensure user has sufficient permissions (PVEVMAdmin role;
     least privilege: docs/SETUP/LLM_ACCESS.md)
   ✓ Use '🔗 Configure Connection' menu to test credentials
   ✓ Try creating a new API token in Proxmox web UI

❌ \"Node not found\" or \"Cannot detect node\"
   ✓ Verify node name matches Proxmox cluster (case-sensitive)
   ✓ Check node is online in Proxmox web UI
   ✓ Use correct node name in configuration
   ✓ For clusters, specify exact node name

🖥️  VM CREATION ISSUES

❌ \"VM creation failed\"
   ✓ Check VM ID is unique (not already in use)
   ✓ Verify sufficient resources available (RAM, CPU, storage)
   ✓ Ensure storage pool has enough free space
   ✓ Check storage pool is enabled and accessible
   ✓ Review Proxmox task log in web UI for details

❌ \"Image download fails\"
   ✓ Verify internet connectivity from Proxmox node
   ✓ Check DNS resolution is working
   ✓ Ensure storage has sufficient space (images are 200MB-2GB)
   ✓ Try alternative image mirror if available
   ✓ Check proxy settings if behind corporate firewall

❌ \"Cloud-init ISO creation failed\"
   ✓ Ensure cloud-image-utils package is installed
   ✓ Check /tmp has sufficient space for temporary files
   ✓ Verify user-data.yaml and network-config.yaml are valid
   ✓ Review debug logs for specific errors

🔐 AUTHENTICATION & ACCESS ISSUES

❌ \"Cannot SSH to VM after creation\"
   ✓ Wait 2-3 minutes for cloud-init to complete first boot
   ✓ Verify SSH key was added correctly (check for typos)
   ✓ Ensure VM has network connectivity (check IP in Proxmox)
   ✓ Try password authentication if SSH key fails
   ✓ Check VM console in Proxmox for boot errors

❌ \"Password login not working\"
   ✓ Verify password hash was generated correctly
   ✓ Try regenerating password hash with mkpasswd
   ✓ Check cloud-init logs in VM: /var/log/cloud-init.log
   ✓ Ensure lock_passwd is set to false in configuration

📦 TEMPLATE & BATCH ISSUES

❌ \"Template not loading correctly\"
   ✓ Verify template file exists in ~/.pmx-wizard/templates/
   ✓ Check template file format is valid
   ✓ Ensure all required fields are present
   ✓ Try creating a new template from working configuration

❌ \"Batch deployment fails\"
   ✓ Verify CSV file format matches expected structure
   ✓ Check all VM IDs in CSV are unique
   ✓ Ensure sufficient resources for all VMs
   ✓ Review individual VM creation errors

🛠️  SYSTEM & DEPENDENCY ISSUES

❌ \"Missing dependencies\"
   ✓ Use '🔧 System Requirements' menu to check and install
   ✓ Required: curl, jq, mkpasswd (whois package)
   ✓ Optional: gum (enhanced inline TUI; falls back to plain bash)
   ✓ Optional: cloud-image-utils, ovmf
   ✓ Run: apt-get update && apt-get install -y <package>

❌ \"Dialog interface not working\"
   ✓ Ensure terminal supports dialog (most do)
   ✓ Check TERM environment variable is set
   ✓ Try resizing terminal window
   ✓ Use CLI mode as alternative: --non-interactive

🔍 DEBUGGING TOOLS

Enable Debug Mode:
   Using CLI parameters (recommended):
   • Console: ./pmx-wizard.sh --debug
   • File logging: ./pmx-wizard.sh --debug-file
   • Both: ./pmx-wizard.sh --debug-all
   • Check status: ./pmx-wizard.sh --debug-status

   Using environment variables:
   • Console: DEBUG=true ./pmx-wizard.sh
   • File logging: DEBUG_FILE=true ./pmx-wizard.sh
   • Both: DEBUG=true DEBUG_FILE=true ./pmx-wizard.sh

   Debug logs location:
   • ./debug_logs/proxmox_wizard_debug_*.log

Check Proxmox Logs:
   • Task log: Proxmox web UI → Node → Tasks
   • System log: /var/log/pve/tasks/
   • VM log: /var/log/pve/qemu-server/<vmid>.log

Test Components:
   • API: curl https://HOST:8006/api2/json/version
     (-k only for a self-signed cert not in the trust store;
     PROXMOX_VERIFY_TLS=true turns on checking in this tool)
   • Nodes: printf 'header = \"Authorization: PVEAPIToken=%s=%s\"\\n' TOKENID SECRET \\
     | curl -K - https://HOST:8006/api2/json/nodes
   • VMs: same, /api2/json/cluster/resources?type=vm
   • Storage: same, /api2/json/nodes/NODE/storage

📞 GETTING HELP

Still stuck? Check these resources:
   • Proxmox Community Forum: forum.proxmox.com
   • Proxmox Documentation: pve.proxmox.com/pve-docs/
   • Cloud-init Docs: cloudinit.readthedocs.io
   • Script debug logs: ./debug_logs/
   • Proxmox task logs: Web UI → Node → Tasks

💡 TIPS FOR REPORTING ISSUES:
   • Include debug log output
   • Specify Proxmox version (pveversion)
   • Describe exact steps to reproduce
   • Include error messages verbatim
   • Note if issue is consistent or intermittent" 80 78
            ;;
        5)
            ui_msg "Advanced Features" " 📚 Advanced Features Guide - Power User Features

🏗️  TEMPLATE SYSTEM

What are templates?
   Reusable VM configurations that save time and ensure consistency.
   Perfect for deploying similar VMs repeatedly.

Creating Templates:
   • Create a VM with your desired configuration
   • At review screen, select 'Save as Template'
   • Give it a descriptive name (e.g., 'web-server-ubuntu')
   • Template saved to ~/.pmx-wizard/templates/

Using Templates:
   • Main menu → '📋 Template Management'
   • Browse available templates with descriptions
   • Load template and customize as needed
   • Deploy immediately or save as new template

Template Contents:
   ✓ VM resources (RAM, CPU, disk size)
   ✓ Network configuration (static IPs, VLANs)
   ✓ User accounts and authentication
   ✓ Cloud-init customizations
   ✓ Package selections

📦 BATCH DEPLOYMENT

Deploy Multiple VMs at Once:
   • Create VMs from templates with different IDs/names
   • Import from CSV file for bulk deployment
   • Automatic VM ID assignment
   • Parallel or sequential deployment

Use Cases:
   • Kubernetes cluster nodes (10+ identical VMs)
   • Development environments for team
   • Testing multiple OS versions
   • Classroom or lab setups

CSV Format:
   vmid,vmname,ram,cores,ip_address
   100,web-01,4096,2,192.168.1.100
   101,web-02,4096,2,192.168.1.101

🌐 NETWORK TEMPLATES

Simple Templates:
   • Pre-configured network settings
   • DHCP, static IPv4, IPv6, dual-stack
   • Reusable across multiple VMs

Advanced Templates:
   • Custom network-config.yaml files
   • Multiple network interfaces
   • VLAN configurations
   • Bond/bridge setups
   • DNS and routing customization

Creating Network Templates:
   • Configure network during VM creation
   • Save as network template
   • Reuse for consistent network configs

☁️  CLOUD-INIT CUSTOMIZATION

Built-in Templates:
   • Standard: Basic user setup and packages
   • Minimal: Lightweight configuration
   • Network-utilities: Pre-installed networking tools
   • Custom: Create your own cloud-init configs

Custom Cloud-Init:
   • Write your own user-data.yaml
   • Add custom packages, scripts, files
   • Configure services and systemd units
   • Run commands on first boot
   • Saved to ~/.pmx-wizard/cloud-init-templates/

🖥️  VM MANAGEMENT FEATURES

Enhanced Operations:
   • Start/stop/restart with automatic retry
   • Graceful shutdown with timeout
   • Force stop for unresponsive VMs
   • Status monitoring and health checks

Bulk Operations:
   • Start/stop multiple VMs
   • Filter by name pattern
   • Sequential or parallel execution

Console Access:
   • Direct console access (local nodes)
   • Monitor boot process
   • Troubleshoot network issues
   • Emergency access when SSH fails

🔗 REMOTE MANAGEMENT

API Token Authentication (Recommended):
   • More secure than passwords
   • Can be revoked without changing password
   • Granular permissions
   • Audit trail in Proxmox

Setup:
   1. Proxmox UI → Datacenter → Permissions → API Tokens
   2. Create token with PVEVMAdmin privileges (least-privilege
      recipe: docs/SETUP/LLM_ACCESS.md)
   3. Copy token ID and secret
   4. Configure in wizard connection menu

Username/Password:
   • Alternative to API tokens
   • Supports all Proxmox realms (pam, pve, ldap)
   • Less secure for automation
   • Use for interactive sessions

🎨 IMAGE CATALOG

Pre-configured OS Images:
   • Ubuntu (20.04, 22.04, 24.04 LTS)
   • Debian (11, 12)
   • Rocky Linux (9, 10)
   • AlmaLinux (9)
   • Fedora (40)
   • Alpine Linux (3.22)

Architecture Support:
   • AMD64 (x86_64) - Most common
   • ARM64 (aarch64) - For ARM servers

Custom Images:
   • Add your own cloud images
   • Custom hardened images
   • Pre-configured application images
   • Stored in ~/.pmx-wizard/image-templates/

🔐 SECURITY FEATURES

SSH Key Management:
   • Paste public key directly
   • Load from file (~/.ssh/id_rsa.pub)
   • Multiple keys supported
   • Automatic key validation

Password Security:
   • Passwords hashed with SHA-512
   • Secure storage in templates
   • Never stored in plain text
   • Compatible with all Linux distributions

User Configuration:
   • Custom username (default: user_name)
   • Automatic sudo access (NOPASSWD)
   • Shell selection (bash default)
   • Home directory setup

🛠️  CLI MODE (Non-Interactive)

Automation Support:
   • Full CLI parameter support
   • No dialog prompts
   • Perfect for scripts and CI/CD
   • JSON output available

Example:
   ./pmx-wizard.sh --non-interactive \\
     --vmid 100 --vmname web01 \\
     --ram 4096 --cpucores 2 \\
     --ssh-key-file ~/.ssh/id_rsa.pub \\
     --auto-start

📊 SYSTEM INFORMATION

View Cluster Status:
   • Node list and status
   • Resource usage (CPU, RAM, storage)
   • VM/container counts
   • Storage pool information
   • Network configuration

Monitoring:
   • Real-time resource monitoring
   • Storage capacity tracking
   • VM distribution across nodes
   • Health check status

💡 PRO TIPS FOR POWER USERS:

1. Template Strategy:
   • Create base templates for each OS
   • Layer-specific templates (web, db, app)
   • Environment templates (dev, staging, prod)

2. Network Planning:
   • Use VLAN templates for isolation
   • IPv4 address templates for servers
   • DHCP templates for development

3. Security Best Practices:
   • Use API tokens for automation
   • Rotate tokens regularly
   • Dedicated Proxmox users per purpose
   • Minimal permission principle

4. Backup Strategy:
   • Export templates regularly
   • Version control for cloud-init configs
   • Document network templates
   • Keep CSV files for batch deployments

5. Resource Management:
   • Monitor cluster resources before batch deployment
   • Use appropriate VM sizing
   • Consider storage performance (SSD vs HDD)
   • Plan for growth and scaling" 80 78
            ;;
        6)
            create_env_config
            ;;
        7)
            local update_msg
            if update_msg=$(check_for_updates false 2>&1); then
                ui_msg "Check for Updates" "$update_msg"
            else
                ui_msg "Check for Updates" "Could not check for updates.\n\n$update_msg"
            fi
            ;;
    esac
}

# Enhanced Basic VM configuration with navigation
configure_basic_vm() {
    if [ "${DRY_RUN:-false}" != "true" ] && [ -z "${AUTH_METHOD:-}" ]; then
        ui_msg "❌ Error" "No Proxmox connection available.\n\nPlease configure PROXMOX_HOST and credentials (or run on a Proxmox VE node) before creating a VM."
        return 1
    fi

    push_navigation_history "basic_config"

    # SCENARIO 1: Check for cached node at wizard start (before any configuration)
    # This handles the case where user previously selected a node, canceled, and is now starting fresh
    # We check for CACHED_TARGET_NODE and prompt user, unless:
    # - CLI_NODE_SET is true (node was explicitly set via --node CLI parameter)
    # - TEMPLATE_MODE is set (template loading already handled this)
    if [ -n "$CACHED_TARGET_NODE" ] && [ "$CLI_NODE_SET" != "true" ] && [ -z "$TEMPLATE_MODE" ]; then
        debug_log "Fresh wizard start with cached node: $CACHED_TARGET_NODE (TARGET_NODE=$TARGET_NODE)"

        # Ask if user wants to keep the cached node or select a different one
        if ui_confirm --yes "Keep $CACHED_TARGET_NODE" --no "Select different node" "Node Selection" "A node was previously selected: $CACHED_TARGET_NODE\n\nDo you want to keep this node or select a different one?"; then
            # User wants to keep cached node
            debug_log "User chose to keep cached node at wizard start: $CACHED_TARGET_NODE"
            TARGET_NODE="$CACHED_TARGET_NODE"
        else
            # User wants to select different node - clear cache
            debug_log "User chose to select different node at wizard start, clearing cache"
            CACHED_TARGET_NODE=""
            TARGET_NODE=""
        fi
    fi

    while true; do
        local progress_info=

        # VM ID
        VMID=$(ui_input "Basic VM Configuration - Step 1/7" "Enter VM ID (must be unique):\n\nNavigation: ESC to go back" "$VMID")
        local exit_code=$?

        # Only update VMID if user didn't cancel (exit_code == 0)
        if [ $exit_code -ne 0 ]; then
            pop_navigation_history
            return 1
        fi

        rm -f "$temp_file"

        # Validate VM ID
        if ! [[ "$VMID" =~ ^[0-9]+$ ]]; then
            ui_msg "" "Error: VM ID must be a number. Please try again."
            continue
        fi

        # Note: VM existence check is now done later in the workflow
        # via vm_conflict_resolution() before final confirmation
        break
    done

    # Outer loop to allow going back from architecture to VM name
    local arch_confirmed=false
    while [ "$arch_confirmed" = false ]; do
        while true; do
            # VM Name
            local input_name
            input_name=$(ui_input "Basic VM Configuration - Step 1/7" "Enter VM name (DNS compliant):\n\nRules:\n- Only letters, numbers, and hyphens\n- Cannot start/end with hyphen\n- Max 63 characters\n\nNavigation: ESC to go back" "$VMNAME")
            local exit_code=$?
            rm -f "$temp_file"

            if [ $exit_code -ne 0 ]; then
                pop_navigation_history
                return 1
            fi

            if [ -z "$input_name" ]; then
                ui_msg "Error" "VM name cannot be empty!"
                continue
            fi

            # Validate VM name (declare local separately — local always returns 0, masking the subcommand exit code)
            local validation_error
            validation_error=$(validate_vm_name "$input_name")
            if [ $? -ne 0 ]; then
                # Offer to sanitize the name
                local sanitized_name=$(sanitize_vm_name "$input_name")
                ui_confirm "Invalid VM Name" "$validation_error\n\nOriginal: '$input_name'\nSuggested: '$sanitized_name'\n\nUse the suggested name?"

                if [ $? -eq 0 ]; then
                    VMNAME="$sanitized_name"
                    ui_msg "Name Updated" "VM name updated to: '$VMNAME'"
                else
                    ui_msg "Name Rejected" "Please enter a valid VM name following DNS naming rules."
                    continue
                fi
            else
                VMNAME="$input_name"
            fi
            break
        done

        while true; do
            # Architecture
            ARCH=$(ui_menu "Basic VM Configuration - Step 1/7" "Select architecture:\n\nNavigation: ESC to go back" "amd64" "AMD64/x86_64" "arm64" "ARM64" "custom" "Enter custom" "$NAV_BACK" "Go back to previous field")

            local exit_code=$?
            if [ $exit_code -ne 0 ]; then
                pop_navigation_history
                return 1
            fi

            case "$ARCH" in
                "$NAV_BACK")
                    # Break out of architecture loop to go back to VM name
                    break
                    ;;
                "custom")
                    ARCH=$(ui_input "Custom Architecture" "Enter architecture:")
                    if [[ $? -ne 0 ]]; then
                        continue  # Go back to architecture selection
                    fi

                    if [[ -z "$ARCH" ]]; then
                        ui_msg "" "Error: Architecture cannot be empty. Please try again."
                        continue
                    fi
                    ;;
            esac

            # If we get here and ARCH is not NAV_BACK, we're done
            if [ "$ARCH" != "$NAV_BACK" ]; then
                arch_confirmed=true
            fi
            break
        done
    done

    # SCENARIO 4: Backward navigation - always prompt when TARGET_NODE is already set
    # This handles backward navigation where user returns to Step 1 after node was selected
    # We always prompt the user to confirm or change their node selection
    if [ -n "$TARGET_NODE" ] && [ -n "$ARCH" ] && [ "$CLI_NODE_SET" != "true" ]; then
        debug_log "Backward navigation detected: TARGET_NODE ($TARGET_NODE) already set, prompting user"

        # Detect the current target node's architecture
        local target_node_arch=$(detect_node_architecture "$TARGET_NODE")
        debug_log "TARGET_NODE $TARGET_NODE has architecture: $target_node_arch"

        # Check if the current ARCH is compatible with the target node's architecture
        if check_architecture_compatibility "$ARCH" "$target_node_arch"; then
            # COMPATIBLE: Offer choice to keep or change
            debug_log "TARGET_NODE $TARGET_NODE is compatible with ARCH $ARCH - offering choice"

            local compat_msg="The previously selected node $TARGET_NODE ($target_node_arch) is compatible\nwith the selected architecture ($ARCH).\n\n"
            compat_msg+="Do you want to keep this node or select a different one?"

            if ui_confirm --yes "Keep $TARGET_NODE" --no "Select different node" "Node Selection" "$compat_msg"; then
                # User wants to keep the node
                debug_log "User chose to keep TARGET_NODE during backward navigation: $TARGET_NODE"
                # Keep TARGET_NODE as is
            else
                # User wants to select a different node
                debug_log "User chose to select different node during backward navigation"
                TARGET_NODE=""
                CACHED_TARGET_NODE=""
            fi
        else
            # INCOMPATIBLE: Inform user and force new selection
            debug_log "TARGET_NODE $TARGET_NODE is incompatible with ARCH $ARCH - forcing new selection"

            local incompat_msg="The previously selected node $TARGET_NODE ($target_node_arch)\nis not compatible with the selected architecture ($ARCH).\n\n"
            incompat_msg+="You must select a compatible node."

            ui_msg "Architecture Incompatibility" "$incompat_msg"

            # Clear TARGET_NODE and CACHED_TARGET_NODE to force new selection
            debug_log "Clearing incompatible TARGET_NODE after backward navigation"
            TARGET_NODE=""
            CACHED_TARGET_NODE=""
        fi
    fi

    # Detect and select target node early in the wizard flow
    # This happens after basic VM config (VMID, VMNAME, ARCH) is set
    # For single-node: auto-selects silently
    # For multi-node: prompts user to select
    # Note: We always call this even if CACHED_TARGET_NODE exists, because the function
    # will check architecture compatibility and prompt accordingly
    if [ -z "$TARGET_NODE" ]; then
        debug_log "Detecting target node in configure_basic_vm (ARCH=$ARCH, CACHED_TARGET_NODE=$CACHED_TARGET_NODE)"

        local had_cached_node=false
        if [ -n "$CACHED_TARGET_NODE" ]; then
            had_cached_node=true
        fi

        # Show progress bar while detecting nodes (only if no cached node)
        local gauge_pid=""
        if [ "$had_cached_node" = false ]; then
            ui_title "Node Detection"
        fi

        # Detect and select node (interactive mode)
        # This will handle cached node with architecture compatibility checking
        if ! detect_and_select_target_node "false"; then
            # Kill the gauge if still running
            if [ -n "$gauge_pid" ]; then
                kill $gauge_pid 2>/dev/null
                wait $gauge_pid 2>/dev/null
            fi

            # If detection fails, continue anyway - it will be handled later
            debug_log "Node detection failed in configure_basic_vm, will retry later"
        else
            # Kill the gauge if still running
            if [ -n "$gauge_pid" ]; then
                kill $gauge_pid 2>/dev/null
                wait $gauge_pid 2>/dev/null
            fi

            # Show confirmation for multi-node environments (only if node was newly selected, not from cache)
            if [ -n "$TARGET_NODE" ] && [ "$had_cached_node" = false ]; then
                debug_log "Target node selected in configure_basic_vm: $TARGET_NODE"
                # Brief notification (only shown if node was selected)
                ui_msg "Target Node" "VM will be created on node: $TARGET_NODE"
            fi
        fi
    fi

    pop_navigation_history
    return 0
}

# Enhanced Hardware configuration with navigation
configure_hardware() {
    push_navigation_history "hardware_config"
    RAM="${RAM:-$DEFAULT_RAM}"
    CPUCORES="${CPUCORES:-$DEFAULT_CPUCORES}"
    DISK_SIZE="${DISK_SIZE:-$DEFAULT_DISK_SIZE}"
    STORAGE="${STORAGE:-$DEFAULT_STORAGE}"

    while true; do
        # RAM
        local input_ram
        input_ram=$(ui_input "Hardware Configuration - Step 2/7" "Enter RAM size (MB):\n\nNavigation: ESC to go back" "$RAM")
        local exit_code=$?

        # Only update RAM if user didn't cancel (exit_code == 0)
        if [ $exit_code -ne 0 ]; then
            pop_navigation_history
            return 1
        fi
        RAM="$input_ram"

        rm -f "$temp_file"

        # Validate RAM
        if ! [[ "$RAM" =~ ^[0-9]+$ ]] || [ "$RAM" -lt 512 ]; then
            ui_msg "" "Error: RAM must be a number >= 512 MB. Please try again."
            continue
        fi
        break
    done

    while true; do
        # CPU Cores
        local input_cores
        input_cores=$(ui_input "Hardware Configuration - Step 2/7" "Enter number of CPU cores:\n\nNavigation: ESC to go back" "$CPUCORES")
        local exit_code=$?

        # Only update CPUCORES if user didn't cancel (exit_code == 0)
        if [ $exit_code -ne 0 ]; then
            pop_navigation_history
            return 1
        fi
        CPUCORES="$input_cores"

        rm -f "$temp_file"

        # Validate CPU cores
        if ! [[ "$CPUCORES" =~ ^[0-9]+$ ]] || [ "$CPUCORES" -lt 1 ]; then
            ui_msg "" "Error: CPU cores must be a number >= 1. Please try again."
            continue
        fi
        break
    done

    while true; do
        # Disk size
        local input_disk
        input_disk=$(ui_input "Hardware Configuration - Step 2/7" "Enter additional disk size (GB):\n\nNavigation: ESC to go back" "$DISK_SIZE")
        local exit_code=$?

        # Only update DISK_SIZE if user didn't cancel (exit_code == 0)
        if [ $exit_code -ne 0 ]; then
            pop_navigation_history
            return 1
        fi
        DISK_SIZE="$input_disk"

        rm -f "$temp_file"

        # Validate disk size
        if ! [[ "$DISK_SIZE" =~ ^[0-9]+$ ]] || [ "$DISK_SIZE" -lt 1 ]; then
            ui_msg "" "Error: Disk size must be a number >= 1 GB. Please try again."
            continue
        fi
        break
    done

    pop_navigation_history
    return 0
}

# Enhanced network configuration with navigation and IPv4 address support
configure_network() {
    push_navigation_history "network_config"

    local network_step="bridge"

    while true; do
        case $network_step in
            "bridge")
                # Bridge selection (detect available bridges/VNets on target node)
                BRIDGE="${BRIDGE:-$DEFAULT_BRIDGE}"
                local bridge_node="${TARGET_NODE:-$PROXMOX_NODE}"
                local bridge_menu_items=()
                if [ -n "$bridge_node" ]; then
                    local net_resp
                    net_resp=$(proxmox_api_call "GET" "/nodes/${bridge_node}/network" "type=any_bridge" 2>/dev/null)
                    if [ -n "$net_resp" ] && [ "$net_resp" != "ERROR" ]; then
                        while IFS=$'\t' read -r b_iface b_desc; do
                            [ -n "$b_iface" ] && bridge_menu_items+=("$b_iface" "${b_desc:-bridge}")
                        done < <(echo "$net_resp" | jq -r '.data[]? | "\(.iface)\t\(.type // "bridge")"' 2>/dev/null)
                    fi
                fi

                local selected_bridge="" exit_code=0
                if [ ${#bridge_menu_items[@]} -gt 0 ]; then
                    bridge_menu_items+=("custom" "Enter custom bridge name")
                    selected_bridge=$(ui_menu --default "$BRIDGE" "Network Configuration - Step 4/7" "Select network bridge on ${bridge_node}:\n\nNavigation: ESC to go back" "${bridge_menu_items[@]}")
                    exit_code=$?
                    if [ $exit_code -ne 0 ]; then
                        pop_navigation_history
                        return 1
                    fi
                else
                    selected_bridge="custom"
                fi

                if [ "$selected_bridge" = "custom" ]; then
                    local input_bridge
                    input_bridge=$(ui_input "Network Configuration - Step 4/7" "Enter network bridge:\n\nNavigation: ESC to go back" "$BRIDGE")
                    exit_code=$?
                    if [ $exit_code -ne 0 ]; then
                        pop_navigation_history
                        return 1
                    fi
                    BRIDGE="$input_bridge"
                else
                    BRIDGE="$selected_bridge"
                fi

                if [[ -z "$BRIDGE" ]]; then
                    ui_msg "" "Error: Network bridge cannot be empty. Please try again."
                    continue
                fi
                network_step="type"
                ;;

            "type")
                # Network type selection
                # Preserve current NETWORK_TYPE if user cancels

                # Determine the default menu item based on current configuration
                local default_network_menu_item
                if [[ "$NETWORK_CONFIG_MODE" == "simple_template" ]] || [[ "$NETWORK_CONFIG_MODE" == "advanced_template" ]]; then
                    default_network_menu_item="template"
                elif [[ "$NETWORK_TYPE" == "static" ]]; then
                    default_network_menu_item="static"
                else
                    default_network_menu_item="dhcp"
                fi

                # Determine current status display
                local current_status
                if [[ "$NETWORK_CONFIG_MODE" == "advanced_template" ]]; then
                    current_status="advanced_template (${NETWORK_TEMPLATE_NAME:-unknown})"
                elif [[ "$NETWORK_CONFIG_MODE" == "simple_template" ]]; then
                    current_status="simple_template (${NETWORK_TEMPLATE_NAME:-unknown})"
                else
                    current_status="${NETWORK_TYPE:-dhcp}"
                fi

                local temp_network_type
                temp_network_type=$(ui_menu --default "$default_network_menu_item" "Network Configuration - Step 4/7" "Choose network configuration type:\n\nCurrent: $current_status\n\nNavigation: ESC to go back" "dhcp" "DHCP (Automatic IP assignment)" "static" "IPv4 address configuration" "template" "Load from network template" "$NAV_BACK" "Go back to bridge selection")

                local exit_code=$?
                if [ $exit_code -ne 0 ]; then
                    # User pressed ESC - go back without changing NETWORK_TYPE
                    network_step="bridge"
                    continue
                fi

                # Handle the selection
                case $temp_network_type in
                    "$NAV_BACK")
                        network_step="bridge"
                        continue
                        ;;
                    "static")
                        NETWORK_TYPE="static"
                        network_step="static"
                        continue
                        ;;
                    "template")
                        # Don't set NETWORK_TYPE="template" - let the template loader set it
                        if load_network_template; then
                            # Template loaded successfully
                            # NETWORK_TYPE will be set by the template loader
                            network_step="vlan"
                        else
                            # If template loading fails, keep current settings
                            network_step="vlan"
                        fi
                        continue
                        ;;
                    "dhcp")
                        NETWORK_TYPE="dhcp"
                        # Only reset static variables if switching FROM static TO dhcp
                        # This preserves values if user is just navigating
                        if [[ -n "$IPV4_ADDRESS" ]]; then
                            if ui_confirm "Confirm" "Switch from static to DHCP?\n\nThis will clear IPv4 address settings."; then
                                IPV4_ADDRESS=""
                                IPV4_PREFIX="24"
                                IPV4_GATEWAY=""
                                IPV4_DNS1=""
                                IPV4_DNS2=""
                            fi
                        fi
                        network_step="vlan"
                        continue
                        ;;
                esac
                ;;

            "static")
                if configure_static_network; then
                    network_step="vlan"
                else
                    network_step="type"
                fi
                continue
                ;;

            "vlan")
                # VLAN configuration (optional) - pre-select based on current VLAN_TAG value
                local vlan_choice
                local default_vlan_choice="no"
                if [[ -n "$VLAN_TAG" ]]; then
                    default_vlan_choice="yes"
                fi

                local vlan_status="Not configured"
                if [[ -n "$VLAN_TAG" ]]; then
                    vlan_status="VLAN $VLAN_TAG ($(vlan_mode_effective) tagging)"
                fi

                vlan_choice=$(ui_menu --default "$default_vlan_choice" "VLAN Configuration" "VLAN Configuration:\n\nCurrent: $vlan_status\n\nNavigation: ESC to go back" "yes" "Configure VLAN tagging" "no" "Skip VLAN configuration" "$NAV_BACK" "Go back to network type selection")

                local exit_code=$?
                if [ $exit_code -ne 0 ]; then
                    network_step="type"
                    continue
                fi

                case $vlan_choice in
                    "$NAV_BACK")
                        network_step="type"
                        continue
                        ;;
                    "yes")
                        while true; do
                            VLAN_TAG=$(ui_input "VLAN Configuration" "Enter VLAN tag (1-4094, leave empty to skip):" "$VLAN_TAG")
                            if [[ $? -ne 0 ]]; then
                                # User cancelled VLAN input, stay in VLAN step
                                break
                            fi

                            if [[ -n "$VLAN_TAG" ]] && ! [[ "$VLAN_TAG" =~ ^[0-9]+$ ]] || [[ "$VLAN_TAG" -lt 1 ]] || [[ "$VLAN_TAG" -gt 4094 ]]; then
                                ui_msg "" "Error: VLAN tag must be a number between 1 and 4094."
                                continue
                            fi
                            break
                        done
                        # Always ask: host vs guest tagging needs a different bridge setup, never guess it.
                        if [[ -n "$VLAN_TAG" ]]; then
                            local vlan_mode_choice
                            vlan_mode_choice=$(ui_menu --default "${VLAN_MODE:-guest}" "VLAN $VLAN_TAG: where is the tag applied?" "host  = Proxmox tags the VM NIC (net0 tag=$VLAN_TAG).\n        Bridge must be VLAN-aware. Not for SDN VNets.\nguest = VM tags it: netplan vlan$VLAN_TAG sub-interface.\n        Bridge port must pass tagged frames (trunk).\n\nUsing an SDN VNet? Skip VLAN instead: the VNet already has it." "host" "Proxmox tags net0 (VLAN-aware bridge)" "guest" "Netplan VLAN inside the VM (trunk)") || { VLAN_TAG=""; VLAN_MODE=""; }
                            [[ -n "$VLAN_TAG" ]] && VLAN_MODE="$vlan_mode_choice"
                        else
                            VLAN_MODE=""
                        fi
                        ;;
                    "no")
                        VLAN_TAG=""
                        VLAN_MODE=""
                        ;;
                esac
                network_step="mac"
                continue
                ;;

            "mac")
                if configure_mac_address_with_navigation; then
                    network_step="template_save"
                else
                    network_step="vlan"
                fi
                continue
                ;;

            "template_save")
                # Option to save as network template (default to No)
                if [[ "$NETWORK_TYPE" == "static" ]] && ui_confirm --default-no "Save Network Template" "Save this network configuration as a template?"; then
                    save_network_template
                fi

                # Network configuration complete
                pop_navigation_history
                return 0
                ;;
        esac
    done
}

# Configure static network settings
configure_static_network() {
    local static_step="ip"

    while true; do
        case $static_step in
            "ip")
                # IPv4 address
                IPV4_ADDRESS=$(ui_input "IPv4 address Configuration" "Enter IPv4 address address:\n\nNavigation: ESC to go back" "$IPV4_ADDRESS")
                if [[ $? -ne 0 ]]; then
                    return 1  # Go back to network type selection
                fi

                if [[ -z "$IPV4_ADDRESS" ]]; then
                    ui_msg "" "Error: IPv4 address address cannot be empty."
                    continue
                fi

                if ! validate_ipv4 "$IPV4_ADDRESS"; then
                    ui_msg "" "Error: Invalid IP address format. Use xxx.xxx.xxx.xxx format."
                    continue
                fi
                static_step="netmask"
                ;;

            "netmask")
                # IPv4 Prefix Length
                local default_prefix="${IPV4_PREFIX:-24}"
                IPV4_PREFIX=$(ui_input "IPv4 address Configuration" "Enter IPv4 prefix length:\n\nCommon values:\n  24 = /24 (255.255.255.0)\n  16 = /16 (255.255.0.0)\n  8  = /8  (255.0.0.0)\n\nNavigation: ESC to go back" "$default_prefix")
                if [[ $? -ne 0 ]]; then
                    static_step="ip"
                    continue
                fi

                if [[ -z "$IPV4_PREFIX" ]]; then
                    ui_msg "" "Error: Prefix length cannot be empty."
                    continue
                fi

                # Validate prefix length
                if ! [[ "$IPV4_PREFIX" =~ ^[0-9]+$ ]] || [[ "$IPV4_PREFIX" -lt 1 ]] || [[ "$IPV4_PREFIX" -gt 32 ]]; then
                    ui_msg "" "Error: Prefix length must be a number between 1 and 32."
                    continue
                fi

                static_step="gateway"
                ;;

            "gateway")
                # Gateway
                IPV4_GATEWAY=$(ui_input "IPv4 address Configuration" "Enter gateway IP address:\n\nNavigation: ESC to go back" "$IPV4_GATEWAY")
                if [[ $? -ne 0 ]]; then
                    static_step="netmask"
                    continue
                fi

                if [[ -z "$IPV4_GATEWAY" ]]; then
                    ui_msg "" "Error: Gateway IP address cannot be empty."
                    continue
                fi

                if ! validate_ipv4 "$IPV4_GATEWAY"; then
                    ui_msg "" "Error: Invalid gateway IP address format."
                    continue
                fi
                static_step="dns1"
                ;;

            "dns1")
                # Primary DNS server
                IPV4_DNS1=$(ui_input "DNS Configuration" "Enter primary DNS server (leave empty for 8.8.8.8):\n\nNavigation: ESC to go back" "$IPV4_DNS1")
                if [[ $? -ne 0 ]]; then
                    static_step="gateway"
                    continue
                fi
                [[ -z "$IPV4_DNS1" ]] && IPV4_DNS1="8.8.8.8"
                if ! validate_ipv4 "$IPV4_DNS1"; then
                    ui_msg "" "Error: Invalid DNS server address."
                    continue
                fi
                static_step="dns2"
                ;;

            "dns2")
                # Secondary DNS server
                IPV4_DNS2=$(ui_input "DNS Configuration" "Enter secondary DNS server (leave empty for 8.8.4.4):\n\nNavigation: ESC to go back" "$IPV4_DNS2")
                if [[ $? -ne 0 ]]; then
                    static_step="dns1"
                    continue
                fi
                [[ -z "$IPV4_DNS2" ]] && IPV4_DNS2="8.8.4.4"
                if ! validate_ipv4 "$IPV4_DNS2"; then
                    ui_msg "" "Error: Invalid DNS server address."
                    continue
                fi
                static_step="dns_search"
                ;;

            "dns_search")
                # DNS search domain (optional)
                DNS_SEARCH=$(ui_input "DNS Search Domain" "Enter DNS search domain (optional, leave empty to skip):\n\nExample: example.com\n\nNavigation: ESC to go back" "$DNS_SEARCH")
                if [[ $? -ne 0 ]]; then
                    static_step="dns2"
                    continue
                fi
                rm -f "$temp_file"
                static_step="mtu"
                ;;

            "mtu")
                # MTU configuration (optional)
                temp_mtu=$(ui_input "MTU Configuration" "Enter MTU (Maximum Transmission Unit):\n\nDefault: 1500 (standard Ethernet)\nJumbo frames: 9000 (requires network support)\n\nNavigation: ESC to go back" "${MTU:-1500}")
                if [[ $? -ne 0 ]]; then
                    static_step="dns_search"
                    continue
                local temp_mtu
                fi
                rm -f "$temp_file"

                # Validate MTU
                if [[ -n "$temp_mtu" ]]; then
                    if ! [[ "$temp_mtu" =~ ^[0-9]+$ ]] || [[ "$temp_mtu" -lt 68 ]] || [[ "$temp_mtu" -gt 9000 ]]; then
                        ui_msg "" "Error: MTU must be a number between 68 and 9000.\n\nCommon values:\n- 1500 (standard Ethernet)\n- 9000 (jumbo frames)"
                        continue
                    fi
                    MTU="$temp_mtu"
                else
                    MTU="1500"
                fi
                static_step="ipv6_prompt"
                ;;

            "ipv6_prompt")
                # Ask if user wants to configure IPv6
                if ui_confirm "IPv6 Configuration" "Do you want to configure IPv6?\n\nChoose 'Yes' to configure static IPv6 address\nChoose 'No' for IPv4-only configuration\n\nNavigation: ESC to go back"; then
                    IPV6_ENABLED="true"
                    static_step="ipv6_address"
                else
                    IPV6_ENABLED="false"
                    return 0  # Configuration complete
                fi

                if [[ $? -ne 0 ]]; then
                    static_step="mtu"
                    continue
                fi
                ;;

            "ipv6_address")
                # IPv6 Address
                STATIC_IP_TEMP="$IPV6_ADDRESS"
                IPV6_ADDRESS=$(ui_input "IPv6 Configuration" "Enter IPv6 address:\n\nExample: 2001:db8::1\n\nLeave empty to use DHCPv6/SLAAC\n\nNavigation: ESC to go back" "$IPV6_ADDRESS")
                if [[ $? -ne 0 ]]; then
                    static_step="ipv6_prompt"
                    continue
                fi

                # If empty, enable DHCPv6 and skip to DNS
                if [[ -z "$IPV6_ADDRESS" ]]; then
                    static_step="ipv6_dns1"
                else
                    # Basic IPv6 validation (simplified)
                    if ! [[ "$IPV6_ADDRESS" =~ : ]]; then
                        ui_msg "" "Error: Invalid IPv6 address format.\n\nIPv6 addresses must contain colons (:)"
                        continue
                    fi
                    static_step="ipv6_prefix"
                fi
                ;;

            "ipv6_prefix")
                # IPv6 Prefix Length
                local default_ipv6_prefix="${IPV6_PREFIX:-64}"
                IPV6_PREFIX=$(ui_input "IPv6 Configuration" "Enter IPv6 prefix length:\n\nCommon values:\n  64 = /64 (standard)\n  48 = /48 (site)\n  128 = /128 (single host)\n\nNavigation: ESC to go back" "$default_ipv6_prefix")
                if [[ $? -ne 0 ]]; then
                    static_step="ipv6_address"
                    continue
                fi

                if [[ -z "$IPV6_PREFIX" ]]; then
                    IPV6_PREFIX="64"
                fi

                # Validate prefix length
                if ! [[ "$IPV6_PREFIX" =~ ^[0-9]+$ ]] || [[ "$IPV6_PREFIX" -lt 1 ]] || [[ "$IPV6_PREFIX" -gt 128 ]]; then
                    ui_msg "" "Error: IPv6 prefix length must be a number between 1 and 128."
                    continue
                fi

                static_step="ipv6_gateway"
                ;;

            "ipv6_gateway")
                # IPv6 Gateway
                IPV6_GATEWAY=$(ui_input "IPv6 Configuration" "Enter IPv6 gateway address (optional):\n\nExample: 2001:db8::ffff\n\nLeave empty if no gateway\n\nNavigation: ESC to go back" "$IPV6_GATEWAY")
                if [[ $? -ne 0 ]]; then
                    static_step="ipv6_prefix"
                    continue
                fi

                # Validate gateway if provided
                if [[ -n "$IPV6_GATEWAY" ]] && ! [[ "$IPV6_GATEWAY" =~ : ]]; then
                    ui_msg "" "Error: Invalid IPv6 gateway format.\n\nIPv6 addresses must contain colons (:)"
                    continue
                fi

                static_step="ipv6_dns1"
                ;;

            "ipv6_dns1")
                # Primary IPv6 DNS server
                IPV6_DNS1=$(ui_input "IPv6 DNS Configuration" "Enter primary IPv6 DNS server (optional):\n\nExample: 2001:4860:4860::8888 (Google)\n\nLeave empty to skip\n\nNavigation: ESC to go back" "$IPV6_DNS1")
                if [[ $? -ne 0 ]]; then
                    if [[ -n "$IPV6_ADDRESS" ]]; then
                        static_step="ipv6_gateway"
                    else
                        static_step="ipv6_address"
                    fi
                    continue
                fi
                static_step="ipv6_dns2"
                ;;

            "ipv6_dns2")
                # Secondary IPv6 DNS server
                IPV6_DNS2=$(ui_input "IPv6 DNS Configuration" "Enter secondary IPv6 DNS server (optional):\n\nExample: 2001:4860:4860::8844 (Google)\n\nLeave empty to skip\n\nNavigation: ESC to go back" "$IPV6_DNS2")
                if [[ $? -ne 0 ]]; then
                    static_step="ipv6_dns1"
                    continue
                fi
                return 0  # Static configuration complete
                ;;
        esac
    done
}

# Configure MAC address
configure_mac_address() {
    if ui_confirm "MAC Address Configuration" "Do you want to specify a custom MAC address?\n(Choose 'No' for random MAC)"; then
        while true; do
            VMMAC=$(ui_input "MAC Address Configuration" "Enter MAC address (format: xx:xx:xx:xx:xx:xx)\nLeave empty to use random MAC:" "$VMMAC")

            # If user cancels, ask if they want to skip MAC configuration
            if [[ $? -ne 0 ]]; then
                if ui_confirm "Skip MAC Configuration" "Do you want to skip MAC address configuration and use random MAC?"; then
                    VMMAC=""
                    break
                else
                    continue
                fi
            fi

            # Allow empty MAC for random generation
            if [[ -z "$VMMAC" ]]; then
                break
            fi

            # Validate MAC address format
            if ! [[ "$VMMAC" =~ ^([a-fA-F0-9]{2}:){5}[a-fA-F0-9]{2}$ ]]; then
                ui_msg "" "Error: Invalid MAC address format. Use xx:xx:xx:xx:xx:xx format. Please try again."
                continue
            fi
            break
        done
    else
        VMMAC=""
    fi
}

# Configure MAC address with navigation support
configure_mac_address_with_navigation() {
    local mac_choice

    # Pre-select based on current VMMAC value
    local default_mac_choice="random"
    if [[ -n "$VMMAC" ]]; then
        default_mac_choice="custom"
    fi

    mac_choice=$(ui_menu --default "$default_mac_choice" "MAC Address Configuration" "MAC Address Configuration:\n\nCurrent: ${VMMAC:-Random}\n\nNavigation: ESC to go back" "custom" "Specify custom MAC address" "random" "Use random MAC address" "$NAV_BACK" "Go back to VLAN configuration")

    local exit_code=$?
    if [ $exit_code -ne 0 ]; then
        return 1  # Go back to previous step
    fi

    case $mac_choice in
        "$NAV_BACK")
            return 1  # Go back to previous step
            ;;
        "random")
            VMMAC=""
            return 0  # Success, proceed to next step
            ;;
        "custom")
            while true; do
                VMMAC=$(ui_input "MAC Address Configuration" "Enter MAC address (format: xx:xx:xx:xx:xx:xx)\nLeave empty to use random MAC:" "$VMMAC")

                # If user cancels, go back to MAC choice menu
                if [[ $? -ne 0 ]]; then
                    return 1
                fi

                # Allow empty MAC for random generation
                if [[ -z "$VMMAC" ]]; then
                    return 0  # Success with random MAC
                fi

                # Validate MAC address format
                if ! [[ "$VMMAC" =~ ^([a-fA-F0-9]{2}:){5}[a-fA-F0-9]{2}$ ]]; then
                    ui_msg "" "Error: Invalid MAC address format. Use xx:xx:xx:xx:xx:xx format. Please try again."
                    continue
                fi
                return 0  # Success with custom MAC
            done
            ;;
    esac
}

# Enhanced Template Management Menu with better navigation
template_management_menu() {
    push_navigation_history "template_management"

    while true; do
        local choice
        choice=$(ui_menu "Template Management" "Choose template operation:\n\nTemplates are stored in: ~/.pmx-wizard/templates/\n\nNavigation: Use ESC or Cancel to go back" 1 "📁 Browse & Load Templates" 2 "💾 Save Current Config as Template" 3 "🔄 Rename Existing Template" 4 "🗑️  Delete Template" 5 "📄 View Template Details" 6 "$NAV_MAIN_MENU" 7 "$NAV_EXIT")

        local exit_code=$?

        # Handle ESC/Cancel
        if [ $exit_code -ne 0 ]; then
            pop_navigation_history
            return 0
        fi

        case $choice in
            1) load_vm_template ;;  # Combined browse and load
            2) save_vm_template ;;
            3) rename_vm_template ;;
            4) delete_vm_template ;;
            5) view_template_details ;;
            6)
                pop_navigation_history
                return 0
                ;;
            7)
                confirm_exit_with_save "Exit Wizard" "Exit the wizard completely?"
                local exit_choice=$?
                case $exit_choice in
                    0) exit 0 ;;        # Exit completely
                    1) continue ;;      # Stay in template menu
                    2)
                        pop_navigation_history
                        return 0        # Return to main menu
                        ;;
                esac
                ;;
        esac
    done
}

# Browse available VM templates
browse_vm_templates() {
    local templates=()
    local template_info=""

    if [[ -d "$TEMPLATE_DIR" ]]; then
        while IFS= read -r -d '' file; do
            local basename=$(basename "$file" .conf)
            local created=""
            if [[ -f "$file" ]]; then
                created=$(grep "^# Created:" "$file" 2>/dev/null | cut -d':' -f2- | xargs)
                [[ -z "$created" ]] && created="Unknown"
            fi
            templates+=("$basename" "Created: $created")
        done < <(find "$TEMPLATE_DIR" -name "*.conf" -print0 2>/dev/null)
    fi

    if [[ ${#templates[@]} -eq 0 ]]; then
        ui_msg "No Templates" "No VM templates found.\n\nCreate templates by saving your VM configurations after setup."
        return 0
    fi

    selected_template=$(ui_menu "Available VM Templates" "Select a template to view details:" "${templates[@]}")
}

# Save current configuration as template (interactive)
save_vm_template() {
    # Check if we have a valid configuration
    if [[ -z "$VMNAME" ]] || [[ -z "$VMID" ]]; then
        ui_msg "No Configuration" "No VM configuration loaded.\n\nPlease configure a VM first before saving as template."
        return 1
    fi

    local template_name
    template_name=$(ui_input "Save VM Template" "Enter template name:\n\n(Will be saved to ~/.pmx-wizard/templates/)")
    [[ $? -ne 0 ]] && return 1

    if [[ -z "$template_name" ]]; then
        ui_msg "" "Error: Template name cannot be empty."
        return 1
    fi

    # Use the helper function to save
    save_vm_template_to_file "$template_name"

    local template_file="$TEMPLATE_DIR/${template_name}.conf"

    ui_msg "Template Saved" "VM template '$template_name' saved successfully!\n\nLocation: $template_file\n\nYou can use this template from:\n• Main menu → Create VM from template (direct)\n• Main menu → Template Management → Load Template"
}

# Load VM template
load_vm_template() {
    local templates=()
    local template_files=()

    if [[ -d "$TEMPLATE_DIR" ]]; then
        while IFS= read -r -d '' file; do
            local basename=$(basename "$file" .conf)
            local vm_info=""
            if [[ -f "$file" ]]; then
                local vm_name=$(grep "^VMNAME=" "$file" 2>/dev/null | cut -d'"' -f2)
                local vm_arch=$(grep "^ARCH=" "$file" 2>/dev/null | cut -d'"' -f2)
                vm_info="$vm_name ($vm_arch)"
            fi
            templates+=("$basename" "$vm_info")
            template_files+=("$file")
        done < <(find "$TEMPLATE_DIR" -name "*.conf" -print0 2>/dev/null)
    fi

    if [[ ${#templates[@]} -eq 0 ]]; then
        ui_msg "" "No VM templates found."
        return 1
    fi

    local selected_template
    selected_template=$(ui_menu "Load VM Template" "Choose a VM template:" "${templates[@]}")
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
        # Clear VMID to force new assignment
        local saved_vmid="$VMID"
        load_kv_config "$template_file"
        if [[ -n "$SSH_KEY" ]] && ! validate_ssh_public_key "$SSH_KEY"; then
            warn_log "SSH key in template is not a public key: $template_file (cleared)"
            SSH_KEY=""
        fi
        VMID=""  # Force user to assign new VMID

        # Ensure AUTO_START_VM has a value (for backward compatibility with old templates)
        if [[ -z "$AUTO_START_VM" ]]; then
            AUTO_START_VM="$DEFAULT_AUTO_START_VM"
            debug_log "Template loaded without AUTO_START_VM, using default: $AUTO_START_VM"
        else
            debug_log "Template loaded with AUTO_START_VM=$AUTO_START_VM"
        fi

        # Backward compatibility: Handle old templates that don't have network template variables
        if [[ -z "$NETWORK_CONFIG_MODE" ]]; then
            NETWORK_CONFIG_MODE="manual"
            debug_log "Old template detected (no NETWORK_CONFIG_MODE), defaulting to 'manual'"
        fi

        # Backward compatibility: Fix old templates that have NETWORK_TYPE="template"
        if [[ "$NETWORK_TYPE" == "template" ]]; then
            NETWORK_TYPE="dhcp"
            debug_log "Old template detected (NETWORK_TYPE='template'), defaulting to 'dhcp'"
        fi

        # Restore network template configuration if it was used
        if [[ -n "$NETWORK_CONFIG_MODE" ]] && [[ "$NETWORK_CONFIG_MODE" != "manual" ]]; then
            debug_log "Template uses network template: mode=$NETWORK_CONFIG_MODE, name=$NETWORK_TEMPLATE_NAME, type=$NETWORK_TEMPLATE_TYPE"

            # If advanced template was used, restore the network-config.yaml
            if [[ "$NETWORK_CONFIG_MODE" == "advanced_template" ]] && [[ -n "$NETWORK_TEMPLATE_NAME" ]]; then
                local network_template_file="$NETWORK_TEMPLATE_ADVANCED_DIR/${NETWORK_TEMPLATE_NAME}.yaml"
                if [[ -f "$network_template_file" ]]; then
                    cp "$network_template_file" network-config.yaml
                    debug_log "Restored advanced network template: $NETWORK_TEMPLATE_NAME"
                else
                    debug_log "WARNING: Advanced network template file not found: $network_template_file"
                fi
            fi
            # Note: Simple templates just load variables, which are already loaded via load_kv_config
        else
            debug_log "Template uses manual network configuration"
        fi

        # SCENARIO 2: Check if template architecture is compatible with cached node
        # This handles the case where user loads a template with different architecture than cached node
        if [ -n "$CACHED_TARGET_NODE" ] && [ -n "$ARCH" ]; then
            debug_log "Template loaded with ARCH=$ARCH, checking compatibility with cached node $CACHED_TARGET_NODE"

            # Detect cached node's architecture
            local cached_node_arch=$(detect_node_architecture "$CACHED_TARGET_NODE")
            debug_log "Cached node $CACHED_TARGET_NODE has architecture: $cached_node_arch"

            # Check if architectures are compatible
            if ! check_architecture_compatibility "$ARCH" "$cached_node_arch"; then
                # Incompatible - inform user and clear cache
                debug_log "Template architecture $ARCH is incompatible with cached node $CACHED_TARGET_NODE ($cached_node_arch)"

                local incompat_msg="The previously selected node $CACHED_TARGET_NODE ($cached_node_arch)\nis not compatible with the template's architecture ($ARCH).\n\n"
                incompat_msg+="You must select a compatible node when creating the VM."

                ui_msg "Architecture Incompatibility" "$incompat_msg"

                # Clear cached node
                debug_log "Clearing incompatible cached node after template load"
                CACHED_TARGET_NODE=""
                TARGET_NODE=""
            else
                debug_log "Template architecture $ARCH is compatible with cached node $CACHED_TARGET_NODE ($cached_node_arch)"
            fi
        fi

        # Build success message with network template info
        local success_msg="VM template '$selected_template' loaded successfully!\n\n"
        success_msg+="VM Name: $VMNAME\n"
        success_msg+="Architecture: $ARCH\n"
        success_msg+="RAM: ${RAM}MB\n"
        success_msg+="CPU: $CPUCORES cores\n"

        # Add network template information if available
        if [[ -n "$NETWORK_CONFIG_MODE" ]] && [[ "$NETWORK_CONFIG_MODE" != "manual" ]]; then
            success_msg+="\nNetwork Template:\n"
            if [[ "$NETWORK_CONFIG_MODE" == "advanced_template" ]]; then
                success_msg+="  Type: Advanced (Direct YAML)\n"
                success_msg+="  Name: $NETWORK_TEMPLATE_NAME"
            elif [[ "$NETWORK_CONFIG_MODE" == "simple_template" ]]; then
                success_msg+="  Type: Simple (Wizard-based)\n"
                success_msg+="  Name: $NETWORK_TEMPLATE_NAME"
            fi
        fi

        success_msg+="\n\nNote: You'll need to assign a new VM ID."

        ui_msg "Template Loaded" "$success_msg"

        # Set template mode flag
        TEMPLATE_MODE=true
    else
        ui_msg "" "Error: Template file not found."
        return 1
    fi
}

# Load template and create VM directly (without wizard)
load_template_and_create_vm() {
    debug_log "=== load_template_and_create_vm() FUNCTION CALLED ==="

    local templates=()
    local template_files=()

    if [[ -d "$TEMPLATE_DIR" ]]; then
        while IFS= read -r -d '' file; do
            local basename=$(basename "$file" .conf)
            local vm_info=""
            if [[ -f "$file" ]]; then
                local vm_name=$(grep "^VMNAME=" "$file" 2>/dev/null | cut -d'"' -f2)
                local vm_arch=$(grep "^ARCH=" "$file" 2>/dev/null | cut -d'"' -f2)
                local vm_ram=$(grep "^RAM=" "$file" 2>/dev/null | cut -d'"' -f2)
                local vm_cores=$(grep "^CPUCORES=" "$file" 2>/dev/null | cut -d'"' -f2)
                vm_info="$vm_name | $vm_arch | ${vm_ram}MB | ${vm_cores} cores"
            fi
            templates+=("$basename" "$vm_info")
            template_files+=("$file")
        done < <(find "$TEMPLATE_DIR" -name "*.conf" -print0 2>/dev/null)
    fi

    if [[ ${#templates[@]} -eq 0 ]]; then
        ui_msg "" "No VM templates found.\n\nPlease create a template first by:\n1. Creating a VM through the wizard\n2. Saving it as a template"
        return 1
    fi

    # Select template
    debug_log "Showing template selection dialog"
    local selected_template
    selected_template=$(ui_menu "Create VM from Template" "Choose a template to create VM from:\n\nAll settings will be loaded from the template." "${templates[@]}")

    if [[ $? -ne 0 ]]; then
        debug_log "Template selection cancelled by user"
        return 1
    fi

    debug_log "Template selected: $selected_template"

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

    # Load all settings from template
    debug_log "Loading template file: $template_file"
    load_kv_config "$template_file"
    if [[ -n "$SSH_KEY" ]] && ! validate_ssh_public_key "$SSH_KEY"; then
        warn_log "SSH key in template is not a public key: $template_file (cleared)"
        SSH_KEY=""
    fi
    debug_log "Template loaded - VMNAME=$VMNAME, ARCH=$ARCH"

    # Note: PASSWORD_HASH is automatically unquoted by bash when sourcing
    # No manual decoding needed with printf %q approach

    # Ensure AUTO_START_VM has a value (for backward compatibility with old templates)
    if [[ -z "$AUTO_START_VM" ]]; then
        AUTO_START_VM="$DEFAULT_AUTO_START_VM"
        debug_log "Template loaded without AUTO_START_VM, using default: $AUTO_START_VM"
    else
        debug_log "Template loaded with AUTO_START_VM=$AUTO_START_VM"
    fi

    # Restore network template configuration if it was used
    if [[ -n "$NETWORK_CONFIG_MODE" ]] && [[ "$NETWORK_CONFIG_MODE" != "manual" ]]; then
        debug_log "Template uses network template: mode=$NETWORK_CONFIG_MODE, name=$NETWORK_TEMPLATE_NAME, type=$NETWORK_TEMPLATE_TYPE"

        # If advanced template was used, restore the network-config.yaml
        if [[ "$NETWORK_CONFIG_MODE" == "advanced_template" ]] && [[ -n "$NETWORK_TEMPLATE_NAME" ]]; then
            local network_template_file="$NETWORK_TEMPLATE_ADVANCED_DIR/${NETWORK_TEMPLATE_NAME}.yaml"
            if [[ -f "$network_template_file" ]]; then
                cp "$network_template_file" network-config.yaml
                debug_log "Restored advanced network template: $NETWORK_TEMPLATE_NAME"
            else
                debug_log "WARNING: Advanced network template file not found: $network_template_file"
            fi
        fi
        # Note: Simple templates just load variables, which are already loaded via load_kv_config
    else
        debug_log "Template uses manual network configuration"
    fi

    # SCENARIO 2: Check if template architecture is compatible with cached node (for direct template creation)
    # This handles the case where user loads a template with different architecture than cached node
    if [ -n "$CACHED_TARGET_NODE" ] && [ -n "$ARCH" ]; then
        debug_log "Template loaded (direct creation) with ARCH=$ARCH, checking compatibility with cached node $CACHED_TARGET_NODE"

        # Detect cached node's architecture
        local cached_node_arch=$(detect_node_architecture "$CACHED_TARGET_NODE")
        debug_log "Cached node $CACHED_TARGET_NODE has architecture: $cached_node_arch"

        # Check if architectures are compatible
        if ! check_architecture_compatibility "$ARCH" "$cached_node_arch"; then
            # Incompatible - inform user and clear cache
            debug_log "Template architecture $ARCH is incompatible with cached node $CACHED_TARGET_NODE ($cached_node_arch)"

            local incompat_msg="The previously selected node $CACHED_TARGET_NODE ($cached_node_arch)\nis not compatible with the template's architecture ($ARCH).\n\n"
            incompat_msg+="You must select a compatible node when creating the VM."

            ui_msg "Architecture Incompatibility" "$incompat_msg"

            # Clear cached node
            debug_log "Clearing incompatible cached node after template load (direct creation)"
            CACHED_TARGET_NODE=""
            TARGET_NODE=""
        else
            debug_log "Template architecture $ARCH is compatible with cached node $CACHED_TARGET_NODE ($cached_node_arch)"
        fi
    fi

    # Show template summary and ask for VMID
    debug_log "Showing template settings dialog and asking for VMID"

    # Build template summary with network template info
    local template_summary="Template: $selected_template\n\n"
    template_summary+="VM Name: $VMNAME\n"
    template_summary+="Architecture: $ARCH\n"
    template_summary+="RAM: ${RAM}MB\n"
    template_summary+="CPU: $CPUCORES cores\n"
    template_summary+="Storage: $STORAGE\n"
    template_summary+="Disk Size: $DISK_SIZE\n"
    template_summary+="Bridge: $BRIDGE\n"
    template_summary+="Network: $NETWORK_TYPE\n"

    # Add network template info if available
    if [[ -n "$NETWORK_CONFIG_MODE" ]] && [[ "$NETWORK_CONFIG_MODE" != "manual" ]]; then
        if [[ "$NETWORK_CONFIG_MODE" == "advanced_template" ]]; then
            template_summary+="Network Template: $NETWORK_TEMPLATE_NAME (Advanced)\n"
        elif [[ "$NETWORK_CONFIG_MODE" == "simple_template" ]]; then
            template_summary+="Network Template: $NETWORK_TEMPLATE_NAME (Simple)\n"
        fi
    fi

    template_summary+="Username: $USERNAME\n"
    template_summary+="\nEnter VM ID for new VM:"
    local new_vmid
    new_vmid=$(ui_input "Template Settings" "$template_summary")

    local dialog_exit_code=$?
    rm -f "$temp_file"

    debug_log "VMID input dialog result: exit_code=$dialog_exit_code, new_vmid=$new_vmid"

    if [ $dialog_exit_code -ne 0 ] || [ -z "$new_vmid" ]; then
        debug_log "VMID input cancelled or empty"
        ui_msg "" "VM creation cancelled."
        return 1
    fi

    # Validate VMID
    if ! validate_number "$new_vmid" "VMID"; then
        ui_msg "" "Invalid VM ID: $new_vmid\n\nVM ID must be a number between 100 and 999999999."
        return 1
    fi

    VMID="$new_vmid"

    # Ask if user wants to change the VM name/hostname
    debug_log "Asking if user wants to change VM name from template default: $VMNAME"
    if ui_confirm "VM Name/Hostname" "The template has VM Name/Hostname set to: $VMNAME\n\nDo you want to change it for this VM?"; then
        local new_vmname
        new_vmname=$(ui_input "VM Name/Hostname" "Enter new VM Name/Hostname:\n\n(This will be used as both the VM name and the hostname inside the VM)" "$VMNAME")

        local dialog_exit_code=$?
        rm -f "$temp_file"

        if [ $dialog_exit_code -eq 0 ] && [ -n "$new_vmname" ]; then
            debug_log "User changed VM name from '$VMNAME' to '$new_vmname'"
            VMNAME="$new_vmname"
        else
            debug_log "User cancelled VM name change or entered empty name, keeping: $VMNAME"
        fi
    else
        debug_log "User chose to keep template VM name: $VMNAME"
    fi

    debug_log "=== TEMPLATE CREATION FLOW START ==="
    debug_log "Template: $selected_template"
    debug_log "New VMID: $VMID"
    debug_log "VM NAME: $VMNAME"
    debug_log "About to show 'Checking VM ID' dialog"

    # CRITICAL: Check for VM ID conflicts BEFORE final confirmation
    # Show a dialog to indicate we're checking (since echo won't be visible in dialog mode)
    (
        echo "50"
        echo "# Checking if VM ID $VMID already exists..."
        sleep 1
        echo "100"
    ) | ui_gauge "Checking VM ID"

    debug_log "After 'Checking VM ID' dialog"
    debug_log "Template creation: Calling vm_conflict_resolution for VMID=$VMID, VMNAME=$VMNAME"

    if ! vm_conflict_resolution "$VMID" "$VMNAME"; then
        # User cancelled or chose to exit
        debug_log "Template creation: vm_conflict_resolution returned failure"
        ui_msg "" "VM creation cancelled."
        return 1
    fi

    debug_log "Template creation: vm_conflict_resolution passed, proceeding to final confirmation"

    # Final confirmation
    if ui_confirm "🚀 Create VM from Template" "Ready to create VM from template '$selected_template'?\n\nVM ID: $VMID\nVM Name: $VMNAME\nArchitecture: $ARCH\nRAM: ${RAM}MB\nCPU: $CPUCORES cores\nStorage: $STORAGE\nDisk: $DISK_SIZE\nBridge: $BRIDGE\nNetwork: $NETWORK_TYPE\n\nThis will:\n• Download cloud image if needed\n• Create and configure the VM\n• Start the VM\n\nProceed?"; then

        echo "🔧 Creating VM from template '$selected_template'..."

        # Create VM with progress tracking
        if create_vm_with_progress; then
            # Determine execution mode
            local execution_mode=$(detect_execution_mode)

            # Show success message
            if [ "$execution_mode" = "local" ]; then
                ui_msg "🎉 Success!" "VM '$VMNAME' (ID: $VMID) created successfully from template!\n\n🖥️  Console: qm terminal $VMID\n🔌 Exit console: Ctrl+O\n📊 Status: qm status $VMID"
            else
                local template_success_msg="VM '$VMNAME' (ID: $VMID) created successfully from template!\n\n"
                template_success_msg+="📊 Status and console: Proxmox web interface\n\n"
                template_success_msg+="Note: Console access requires local execution or SSH to the Proxmox node."
                ui_msg "🎉 Success!" "$template_success_msg"
            fi

            # Offer to return to main menu
            if ui_confirm "Next Action" "Would you like to return to the main menu?\n\n(No will exit the wizard)"; then
                clear
                # Return to main menu by restarting the wizard
                exec "$0" "$@"
            else
                exit 0
            fi
        else
            ui_msg "❌ Error" "VM creation failed. Please check:\n\n• Console output for error details\n• Storage availability\n• Network configuration\n• Permissions"
            return 1
        fi
    else
        ui_msg "" "VM creation cancelled."
        return 1
    fi
}

# Delete VM template
delete_vm_template() {
    local templates=()
    local template_files=()

    if [[ -d "$TEMPLATE_DIR" ]]; then
        while IFS= read -r -d '' file; do
            local basename=$(basename "$file" .conf)
            templates+=("$basename" "VM template")
            template_files+=("$file")
        done < <(find "$TEMPLATE_DIR" -name "*.conf" -print0 2>/dev/null)
    fi

    if [[ ${#templates[@]} -eq 0 ]]; then
        ui_msg "" "No VM templates found to delete."
        return 1
    fi

    local selected_template
    selected_template=$(ui_menu "Delete VM Template" "Choose template to delete:" "${templates[@]}")
    [[ $? -ne 0 ]] && return 1

    if ui_confirm "Confirm Deletion" "Are you sure you want to delete template '$selected_template'?\n\nThis action cannot be undone."; then

        # Find and delete the file
        for i in "${!templates[@]}"; do
            if [[ "${templates[$i]}" == "$selected_template" ]]; then
                local file_index=$((i / 2))
                local template_file="${template_files[$file_index]}"
                if [[ -f "$template_file" ]]; then
                    rm "$template_file"
                    ui_msg "Template Deleted" "Template '$selected_template' deleted successfully."
                else
                    ui_msg "" "Error: Template file not found."
                fi
                break
            fi
        done
    fi
}

# View template details
view_template_details() {
    local templates=()
    local template_files=()

    if [[ -d "$TEMPLATE_DIR" ]]; then
        while IFS= read -r -d '' file; do
            local basename=$(basename "$file" .conf)
            templates+=("$basename" "VM template")
            template_files+=("$file")
        done < <(find "$TEMPLATE_DIR" -name "*.conf" -print0 2>/dev/null)
    fi

    if [[ ${#templates[@]} -eq 0 ]]; then
        ui_msg "" "No VM templates found."
        return 1
    fi

    local selected_template
    selected_template=$(ui_menu "View Template Details" "Choose template to view:" "${templates[@]}")
    [[ $? -ne 0 ]] && return 1

    # Find and display the file
    for i in "${!templates[@]}"; do
        if [[ "${templates[$i]}" == "$selected_template" ]]; then
            local file_index=$((i / 2))
            local template_file="${template_files[$file_index]}"
            if [[ -f "$template_file" ]]; then
                # Create a temporary file with combined template details
                local temp_details=$(mktemp)

                # Add VM template configuration
                echo "========================================" > "$temp_details"
                echo "VM TEMPLATE CONFIGURATION" >> "$temp_details"
                echo "========================================" >> "$temp_details"
                cat "$template_file" >> "$temp_details"

                # Check if template references a cloud-init template
                local cloudinit_template=$(grep "^CLOUDINIT_TEMPLATE=" "$template_file" | cut -d'"' -f2)

                if [[ -n "$cloudinit_template" ]]; then
                    # CLOUDINIT_TEMPLATE can be either a full path or just a name
                    local cloudinit_file=""
                    local cloudinit_name=""

                    if [[ "$cloudinit_template" == /* ]]; then
                        # It's a full path
                        cloudinit_file="$cloudinit_template"
                        cloudinit_name=$(basename "$cloudinit_template" .yaml)
                    else
                        # It's just a name, construct the full path
                        cloudinit_file="$CLOUDINIT_TEMPLATE_DIR/${cloudinit_template}.yaml"
                        cloudinit_name="$cloudinit_template"
                    fi

                    if [[ -f "$cloudinit_file" ]]; then
                        echo "" >> "$temp_details"
                        echo "" >> "$temp_details"
                        echo "========================================" >> "$temp_details"
                        echo "CLOUD-INIT TEMPLATE: $cloudinit_name" >> "$temp_details"
                        echo "========================================" >> "$temp_details"
                        cat "$cloudinit_file" >> "$temp_details"
                    else
                        echo "" >> "$temp_details"
                        echo "" >> "$temp_details"
                        echo "========================================" >> "$temp_details"
                        echo "CLOUD-INIT TEMPLATE: $cloudinit_name" >> "$temp_details"
                        echo "========================================" >> "$temp_details"
                        echo "⚠️  Cloud-init template file not found: $cloudinit_file" >> "$temp_details"
                    fi
                else
                    echo "" >> "$temp_details"
                    echo "" >> "$temp_details"
                    echo "========================================" >> "$temp_details"
                    echo "CLOUD-INIT TEMPLATE" >> "$temp_details"
                    echo "========================================" >> "$temp_details"
                    echo "No cloud-init template specified." >> "$temp_details"
                    echo "Default cloud-init configuration will be used." >> "$temp_details"
                fi

                # Check if template references a network template
                local network_config_mode=$(grep "^NETWORK_CONFIG_MODE=" "$template_file" | cut -d'"' -f2)
                local network_template_name=$(grep "^NETWORK_TEMPLATE_NAME=" "$template_file" | cut -d'"' -f2)
                local network_template_type=$(grep "^NETWORK_TEMPLATE_TYPE=" "$template_file" | cut -d'"' -f2)

                echo "" >> "$temp_details"
                echo "" >> "$temp_details"
                echo "========================================" >> "$temp_details"
                echo "NETWORK TEMPLATE" >> "$temp_details"
                echo "========================================" >> "$temp_details"

                if [[ "$network_config_mode" == "advanced_template" ]] && [[ -n "$network_template_name" ]]; then
                    # Advanced network template was used
                    local network_file="$NETWORK_TEMPLATE_ADVANCED_DIR/${network_template_name}.yaml"

                    echo "Type: Advanced Template (Direct YAML)" >> "$temp_details"
                    echo "Template Name: $network_template_name" >> "$temp_details"
                    echo "" >> "$temp_details"

                    if [[ -f "$network_file" ]]; then
                        echo "Template Content:" >> "$temp_details"
                        echo "----------------------------------------" >> "$temp_details"
                        cat "$network_file" >> "$temp_details"
                    else
                        echo "⚠️  Network template file not found: $network_file" >> "$temp_details"
                    fi

                elif [[ "$network_config_mode" == "simple_template" ]] && [[ -n "$network_template_name" ]]; then
                    # Simple network template was used
                    local network_file="$NETWORK_TEMPLATE_SIMPLE_DIR/${network_template_name}.conf"

                    echo "Type: Simple Template (Wizard-based)" >> "$temp_details"
                    echo "Template Name: $network_template_name" >> "$temp_details"
                    echo "" >> "$temp_details"

                    if [[ -f "$network_file" ]]; then
                        echo "Template Variables:" >> "$temp_details"
                        echo "----------------------------------------" >> "$temp_details"
                        cat "$network_file" >> "$temp_details"
                    else
                        echo "⚠️  Network template file not found: $network_file" >> "$temp_details"
                    fi

                else
                    # Manual network configuration
                    echo "Type: Manual Configuration" >> "$temp_details"
                    echo "" >> "$temp_details"
                    echo "Network settings were configured manually" >> "$temp_details"
                    echo "through the wizard (no template used)." >> "$temp_details"
                fi

                # Display the combined details
                ui_pager "Template Details: $selected_template" "$temp_details"

                # Clean up
                rm -f "$temp_details"
            else
                ui_msg "" "Error: Template file not found."
            fi
            break
        fi
    done
}

# Rename existing template
rename_vm_template() {
    local templates=()
    local template_files=()

    if [[ -d "$TEMPLATE_DIR" ]]; then
        while IFS= read -r -d '' file; do
            local basename=$(basename "$file" .conf)
            templates+=("$basename" "VM template")
            template_files+=("$file")
        done < <(find "$TEMPLATE_DIR" -name "*.conf" -print0 2>/dev/null)
    fi

    if [[ ${#templates[@]} -eq 0 ]]; then
        ui_msg "" "No VM templates found to rename."
        return 1
    fi

    # Select template to rename
    local selected_template
    selected_template=$(ui_menu "Rename Template" "Choose template to rename:" "${templates[@]}")
    [[ $? -ne 0 ]] && return 1

    # Find the template file
    local old_template_file=""
    for i in "${!templates[@]}"; do
        if [[ "${templates[$i]}" == "$selected_template" ]]; then
            local file_index=$((i / 2))
            old_template_file="${template_files[$file_index]}"
            break
        fi
    done

    if [[ -z "$old_template_file" ]] || [[ ! -f "$old_template_file" ]]; then
        ui_msg "" "Error: Template file not found."
        return 1
    fi

    # Prompt for new name
    local new_template_name
    new_template_name=$(ui_input "Rename Template" "Current name: $selected_template\n\nEnter new template name:" "$selected_template")
    local dialog_exit_code=$?
    rm -f "$temp_file"

    if [ $dialog_exit_code -ne 0 ] || [ -z "$new_template_name" ]; then
        ui_msg "" "Rename cancelled."
        return 1
    fi

    # Check if new name is the same as old name
    if [[ "$new_template_name" == "$selected_template" ]]; then
        ui_msg "" "New name is the same as the current name.\n\nNo changes made."
        return 1
    fi

    # Check if new template name already exists
    local new_template_file="$TEMPLATE_DIR/${new_template_name}.conf"
    if [[ -f "$new_template_file" ]]; then
        ui_msg "" "Error: A template named '$new_template_name' already exists.\n\nPlease choose a different name."
        return 1
    fi

    # Confirm rename
    if ui_confirm "Confirm Rename" "Rename template:\n\nFrom: $selected_template\nTo: $new_template_name\n\nProceed?"; then

        # Rename the file
        if mv "$old_template_file" "$new_template_file"; then
            ui_msg "Template Renamed" "Template successfully renamed!\n\nOld name: $selected_template\nNew name: $new_template_name\n\nLocation: $new_template_file"
            return 0
        else
            ui_msg "" "Error: Failed to rename template.\n\nPlease check file permissions."
            return 1
        fi
    else
        ui_msg "" "Rename cancelled."
        return 1
    fi
}

# Enhanced Batch Deployment Menu with better navigation
batch_deployment_menu() {
    push_navigation_history "batch_deployment"

    while true; do
        local choice
        choice=$(ui_menu "Batch VM Deployment" "Choose batch operation:\n\nNavigation: Use ESC or Cancel to go back" 1 "📄 Import from CSV file" 2 "🔢 Create multiple VMs interactively" 3 "📋 Create multiple VMs from template" 4 "📋 View batch examples" 5 "$NAV_MAIN_MENU" 6 "$NAV_EXIT")

        local exit_code=$?

        # Handle ESC/Cancel
        if [ $exit_code -ne 0 ]; then
            pop_navigation_history
            return 0
        fi

        case $choice in
            1) batch_import_csv ;;
            2) batch_create_interactive ;;
            3) batch_create_from_template ;;
            4) show_batch_examples ;;
            5)
                pop_navigation_history
                return 0
                ;;
            6)
                confirm_exit_with_save "Exit Wizard" "Exit the wizard completely?"
                local exit_choice=$?
                case $exit_choice in
                    0) exit 0 ;;        # Exit completely
                    1) continue ;;      # Stay in batch menu
                    2)
                        pop_navigation_history
                        return 0        # Return to main menu
                        ;;
                esac
                ;;
        esac
    done
}

# Batch create from template (dedicated function)
batch_create_from_template() {
    debug_log "=== batch_create_from_template() FUNCTION CALLED ==="

    # Select template first
    local templates=()
    local template_files=()

    if [[ -d "$TEMPLATE_DIR" ]]; then
        while IFS= read -r -d '' file; do
            local basename=$(basename "$file" .conf)
            local vm_info=""
            if [[ -f "$file" ]]; then
                local vm_name=$(grep "^VMNAME=" "$file" 2>/dev/null | cut -d'"' -f2)
                local vm_arch=$(grep "^ARCH=" "$file" 2>/dev/null | cut -d'"' -f2)
                local vm_ram=$(grep "^RAM=" "$file" 2>/dev/null | cut -d'"' -f2)
                local vm_cores=$(grep "^CPUCORES=" "$file" 2>/dev/null | cut -d'"' -f2)
                vm_info="$vm_name | $vm_arch | ${vm_ram}MB | ${vm_cores} cores"
            fi
            templates+=("$basename" "$vm_info")
            template_files+=("$file")
        done < <(find "$TEMPLATE_DIR" -name "*.conf" -print0 2>/dev/null)
    fi

    if [[ ${#templates[@]} -eq 0 ]]; then
        ui_msg "" "No VM templates found.\n\nPlease create a template first by:\n1. Creating a VM through the wizard\n2. Saving it as a template"
        return 1
    fi

    # Select template
    local selected_template
    selected_template=$(ui_menu "Select Template for Batch Creation" "Choose a template to create multiple VMs from:\n\nAll VMs will use this template's configuration." "${templates[@]}")

    if [[ $? -ne 0 ]]; then
        debug_log "Template selection cancelled by user"
        return 1
    fi

    debug_log "Template selected for batch: $selected_template"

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

    # Load template settings
    debug_log "Loading template file: $template_file"
    load_kv_config "$template_file"
    if [[ -n "$SSH_KEY" ]] && ! validate_ssh_public_key "$SSH_KEY"; then
        warn_log "SSH key in template is not a public key: $template_file (cleared)"
        SSH_KEY=""
    fi
    debug_log "Template loaded - VMNAME=$VMNAME, ARCH=$ARCH, RAM=$RAM, CPUCORES=$CPUCORES"

    # Get base name for VMs
    local base_name
    base_name=$(ui_input "Batch Creation from Template" "Enter base VM name (will be numbered):\n\nExample: web-server → web-server-01, web-server-02, etc." "$VMNAME")
    [[ $? -ne 0 ]] && return 1

    # Get starting VM ID
    local start_id
    start_id=$(ui_input "Batch Creation from Template" "Enter starting VM ID:")
    [[ $? -ne 0 ]] && return 1

    # Get number of VMs to create
    local count
    count=$(ui_input "Batch Creation from Template" "Enter number of VMs to create:")
    [[ $? -ne 0 ]] && return 1

    # Validate inputs
    if ! [[ "$start_id" =~ ^[0-9]+$ ]] || ! [[ "$count" =~ ^[0-9]+$ ]]; then
        ui_msg "" "Error: VM ID and count must be numbers."
        return 1
    fi

    if [[ $count -gt 20 ]]; then
        ui_msg "" "Error: Maximum 20 VMs can be created in batch mode."
        return 1
    fi

    if [[ $count -lt 1 ]]; then
        ui_msg "" "Error: Count must be at least 1."
        return 1
    fi

    # Check if template uses advanced network template with IP override support
    local use_ip_increment="false"
    local base_ipv4=""
    local base_ipv6=""
    local ipv4_start_octet=""
    local ipv6_start_segment=""

    if [[ "$NETWORK_CONFIG_MODE" == "advanced_template" ]] && [[ -n "$NETWORK_TEMPLATE_FILE" ]]; then
        # Check if template has IP placeholders
        if grep -q '\${IPV4_ADDRESS}' "$NETWORK_TEMPLATE_FILE" || grep -q '\${IPV6_ADDRESS}' "$NETWORK_TEMPLATE_FILE"; then
            if ui_confirm "IP Address Incrementation" "This template supports IP address override.\n\nDo you want to use automatic IP incrementation?\n\nThis will assign sequential IP addresses to each VM:\n• VM 1: 192.168.1.100\n• VM 2: 192.168.1.101\n• VM 3: 192.168.1.102\n• etc.\n\nChoose 'Yes' to configure IP incrementation\nChoose 'No' to use template defaults"; then

                use_ip_increment="true"

                # Ask for base IPv4 if template has IPv4 placeholder
                if grep -q '\${IPV4_ADDRESS}' "$NETWORK_TEMPLATE_FILE"; then
                    while true; do
                        base_ipv4=$(ui_input "IPv4 Base Address" "Enter starting IPv4 address:\n\nExample: 192.168.1.100\n\nEach VM will increment the last octet:\n• VM 1: 192.168.1.100\n• VM 2: 192.168.1.101\n• VM 3: 192.168.1.102")

                        if [[ $? -ne 0 ]]; then
                            use_ip_increment="false"
                            break
                        fi

                        # Validate IPv4 format
                        if [[ "$base_ipv4" =~ ^([0-9]{1,3})\.([0-9]{1,3})\.([0-9]{1,3})\.([0-9]{1,3})$ ]]; then
                            ipv4_start_octet="${BASH_REMATCH[4]}"
                            break
                        else
                            ui_msg "" "Error: Invalid IPv4 address format.\n\nUse xxx.xxx.xxx.xxx format."
                        fi
                    done
                fi

                # Ask for base IPv6 if template has IPv6 placeholder
                if [[ "$use_ip_increment" == "true" ]] && grep -q '\${IPV6_ADDRESS}' "$NETWORK_TEMPLATE_FILE"; then
                    while true; do
                        base_ipv6=$(ui_input "IPv6 Base Address" "Enter starting IPv6 address:\n\nExample: 2001:db8::100\n\nEach VM will increment the last segment:\n• VM 1: 2001:db8::100\n• VM 2: 2001:db8::101\n• VM 3: 2001:db8::102")

                        if [[ $? -ne 0 ]]; then
                            base_ipv6=""
                            break
                        fi

                        # Basic IPv6 validation
                        if [[ "$base_ipv6" =~ : ]]; then
                            # Extract last segment for :: notation
                            if [[ "$base_ipv6" =~ ::([0-9a-fA-F]+)$ ]]; then
                                ipv6_start_segment="${BASH_REMATCH[1]}"
                            fi
                            break
                        else
                            ui_msg "" "Error: Invalid IPv6 address format.\n\nIPv6 addresses must contain colons (:)"
                        fi
                    done
                fi
            fi
        fi
    fi

    # Show confirmation with template details
    local ending_id=$((start_id + count - 1))
    local confirmation_msg="Create $count VMs from template?\n\nTemplate: $selected_template\nBase name: $base_name\nStarting ID: $start_id\nEnding ID: $ending_id\n\nTemplate Settings:\n• RAM: ${RAM}MB\n• CPU: $CPUCORES cores\n• Storage: $STORAGE\n• Disk: $DISK_SIZE\n• Bridge: $BRIDGE"

    # Add IP range information if using IP incrementation
    if [[ "$use_ip_increment" == "true" ]]; then
        confirmation_msg="${confirmation_msg}\n\nIP Incrementation:"
        if [[ -n "$base_ipv4" ]]; then
            local ipv4_base_prefix="${base_ipv4%.*}"
            local ipv4_end_octet=$((ipv4_start_octet + count - 1))
            confirmation_msg="${confirmation_msg}\n• IPv4: ${base_ipv4} - ${ipv4_base_prefix}.${ipv4_end_octet}"
        fi
        if [[ -n "$base_ipv6" ]]; then
            local ipv6_prefix="${base_ipv6%::*}"
            local ipv6_end_decimal=$((16#$ipv6_start_segment + count - 1))
            local ipv6_end_hex=$(printf "%x" $ipv6_end_decimal)
            confirmation_msg="${confirmation_msg}\n• IPv6: ${base_ipv6} - ${ipv6_prefix}::${ipv6_end_hex}"
        fi
    fi

    confirmation_msg="${confirmation_msg}\n\nProceed?"

    if ! ui_confirm "Confirm Batch Creation" "$confirmation_msg"; then
        return 1
    fi

    local -a planned_ips=()
    local i
    for ((i=0; i<count; i++)); do
        if [[ "$use_ip_increment" == "true" && -n "$base_ipv4" ]]; then
            planned_ips+=("${base_ipv4%.*}.$((ipv4_start_octet + i))")
        elif [[ "$NETWORK_TYPE" == "static" && -n "$IPV4_ADDRESS" ]]; then
            planned_ips+=("$IPV4_ADDRESS")
        fi
    done
    batch_reject_duplicate_ips "${planned_ips[@]}" || return 1

    debug_log "Starting batch creation: $count VMs from template $selected_template"

    # Create VMs (keep wizard mode for consistent GUI experience)
    local success_count=0
    local error_count=0
    local errors=""
    local created_vms=""

    for ((i=0; i<count; i++)); do
        local current_id=$((start_id + i))
        local current_name="${base_name}-$(printf "%02d" $((i + 1)))"

        # Reload template for each VM to ensure clean state
        debug_log "Batch creation: Reloading template for VM $current_id"
        load_kv_config "$template_file"
        if [[ -n "$SSH_KEY" ]] && ! validate_ssh_public_key "$SSH_KEY"; then
            warn_log "SSH key in template is not a public key: $template_file (cleared)"
            SSH_KEY=""
        fi
        debug_log "Batch creation: Template reloaded, original VMNAME=$VMNAME"

        # Set variables for this VM (override template values)
        VMID="$current_id"
        VMNAME="$current_name"

        # Apply IP incrementation if enabled
        if [[ "$use_ip_increment" == "true" ]]; then
            if [[ -n "$base_ipv4" ]]; then
                # Increment IPv4 last octet
                local ipv4_base_prefix="${base_ipv4%.*}"
                local current_ipv4_octet=$((ipv4_start_octet + i))
                IPV4_ADDRESS="${ipv4_base_prefix}.${current_ipv4_octet}"
                IPV4_ADDRESS_OVERRIDE="true"
                debug_log "Batch creation: Set IPv4 for VM $VMID: $IPV4_ADDRESS"
            fi

            if [[ -n "$base_ipv6" ]]; then
                # Increment IPv6 last segment
                local ipv6_prefix="${base_ipv6%::*}"
                local current_ipv6_decimal=$((16#$ipv6_start_segment + i))
                local current_ipv6_hex=$(printf "%x" $current_ipv6_decimal)
                IPV6_ADDRESS="${ipv6_prefix}::${current_ipv6_hex}"
                IPV6_ENABLED="true"
                debug_log "Batch creation: Set IPv6 for VM $VMID: $IPV6_ADDRESS"
            fi
        fi

        # Apply defaults for any missing values (same as run_cli_mode)
        debug_log "Batch creation: Applying defaults for missing values"
        apply_defaults

        # Process network template CLI parameters (if provided)
        process_network_template_cli

        # Set network type default if not specified
        if [ -z "$NETWORK_TYPE" ]; then
            NETWORK_TYPE="dhcp"
            debug_log "Batch creation: Set NETWORK_TYPE to dhcp (default)"
        fi

        # Detect and select target node (non-interactive)
        debug_log "Batch creation: Detecting target node for VM $VMID"
        if ! detect_and_select_target_node "true"; then
            debug_log "Batch creation: Failed to detect target node for VM $VMID"
            ((error_count++))
            errors="${errors}❌ VM $current_id ($current_name): Failed to detect target node\n"
            continue
        fi
        debug_log "Batch creation: Target node selected: $TARGET_NODE"

        # Load cloud-init template if specified in template file
        if [ -n "$CLOUDINIT_TEMPLATE_NAME" ]; then
            local cloudinit_template_file="$CONFIG_DIR/cloud-init-templates/${CLOUDINIT_TEMPLATE_NAME}.yaml"
            if [ -f "$cloudinit_template_file" ]; then
                CLOUDINIT_TEMPLATE="$cloudinit_template_file"
                debug_log "Batch creation: Using cloud-init template: $CLOUDINIT_TEMPLATE_NAME"
            else
                debug_log "Batch creation: Cloud-init template not found: $cloudinit_template_file"
            fi
        fi

        debug_log "Batch creation: Creating VM $VMID ($VMNAME) from template $selected_template"
        debug_log "Batch creation: VM config - RAM=$RAM, CPU=$CPUCORES, STORAGE=$STORAGE, BRIDGE=$BRIDGE, NETWORK_TYPE=$NETWORK_TYPE, TARGET_NODE=$TARGET_NODE"

        # Set custom progress title for this VM in batch
        local progress_title="Batch: VM $((i + 1)) of $count - $VMNAME"
        if [[ "$use_ip_increment" == "true" ]] && [[ -n "$IPV4_ADDRESS" ]]; then
            progress_title="${progress_title} (${IPV4_ADDRESS})"
        fi
        export PROGRESS_TITLE="$progress_title"
        debug_log "Batch creation: Set PROGRESS_TITLE to: $PROGRESS_TITLE"

        # Set flag to indicate we're in batch deployment
        # This prevents the interactive summary dialog after each VM
        export IN_BATCH_DEPLOYMENT="true"
        debug_log "Batch creation: Set IN_BATCH_DEPLOYMENT flag"

        # Show progress header in CLI mode only
        if [ "$OUTPUT_MODE" = "cli" ]; then
            echo ""
            echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
            echo "📦 Batch Creation: VM $((i + 1)) of $count"
            echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
            echo "   VM ID: $VMID"
            echo "   VM Name: $VMNAME"
            echo "   Target Node: $TARGET_NODE"
            if [[ "$use_ip_increment" == "true" ]]; then
                [[ -n "$IPV4_ADDRESS" ]] && echo "   IPv4: $IPV4_ADDRESS"
                [[ -n "$IPV6_ADDRESS" ]] && echo "   IPv6: $IPV6_ADDRESS"
            fi
            echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
            echo ""
        fi

        # Create VM with full progress tracking (includes network and cloud-init)
        # In wizard mode: uses dialog gauge with custom title
        # In CLI mode: uses text output
        if create_vm_with_progress; then
            ((success_count++))
            local vm_info="✅ VM $current_id ($current_name)"
            if [[ "$use_ip_increment" == "true" ]]; then
                [[ -n "$IPV4_ADDRESS" ]] && vm_info="${vm_info} - IPv4: $IPV4_ADDRESS"
                [[ -n "$IPV6_ADDRESS" ]] && vm_info="${vm_info} / IPv6: $IPV6_ADDRESS"
            fi
            created_vms="${created_vms}${vm_info}\n"
            debug_log "Batch creation: VM $VMID created successfully"

            # Show success message in CLI mode only
            if [ "$OUTPUT_MODE" = "cli" ]; then
                echo ""
                echo "✅ VM $VMID ($VMNAME) created successfully!"
                if [[ "$use_ip_increment" == "true" ]]; then
                    [[ -n "$IPV4_ADDRESS" ]] && echo "   IPv4: $IPV4_ADDRESS"
                    [[ -n "$IPV6_ADDRESS" ]] && echo "   IPv6: $IPV6_ADDRESS"
                fi
                echo ""
            fi
        else
            ((error_count++))
            errors="${errors}❌ VM $current_id ($current_name): Creation failed\n"
            debug_log "Batch creation: VM $VMID creation failed"

            # Show error message in CLI mode only
            if [ "$OUTPUT_MODE" = "cli" ]; then
                echo ""
                echo "❌ VM $VMID ($VMNAME) creation failed!"
                echo ""
            fi
        fi

        # Clear custom progress title and batch flag for next VM
        unset PROGRESS_TITLE
        unset IN_BATCH_DEPLOYMENT
    done

    # Show detailed results
    local result_msg="Batch creation from template completed!\n\n"
    result_msg="${result_msg}Template: $selected_template\n"
    result_msg="${result_msg}Total VMs: $count\n"
    result_msg="${result_msg}Successful: $success_count\n"
    result_msg="${result_msg}Failed: $error_count\n\n"

    if [ $success_count -gt 0 ]; then
        result_msg="${result_msg}Created VMs:\n$created_vms\n"
    fi

    if [ -n "$errors" ]; then
        result_msg="${result_msg}Errors:\n$errors"
    fi

    ui_msg "Batch Creation Complete" "$result_msg"

    debug_log "Batch creation complete: $success_count successful, $error_count failed"
}

# Reject a batch if any non-empty IP appears more than once. Call before creating anything.
batch_reject_duplicate_ips() {
    local ip
    local -A seen_ips=()
    for ip in "$@"; do
        [[ -z "$ip" ]] && continue
        if [[ -n "${seen_ips[$ip]:-}" ]]; then
            ui_msg "Duplicate static IP" \
                "Batch would assign $ip to more than one VM.\n\nEach VM must get its own address. Nothing was created."
            return 1
        fi
        seen_ips[$ip]=1
    done
    return 0
}

# Batch import from CSV
batch_import_csv() {
    local csv_file
    csv_file=$(ui_file "Select CSV File" "$HOME/")
    [[ $? -ne 0 ]] && return 1

    if [[ ! -f "$csv_file" ]]; then
        ui_msg "" "Error: File not found: $csv_file"
        return 1
    fi

    # Show CSV preview
    local preview=$(head -10 "$csv_file")
    if ! ui_confirm "CSV Preview" "CSV File: $csv_file\n\nPreview:\n$preview\n\nProceed with batch deployment?"; then
        return 1
    fi

    # First pass: collect rows and reject duplicate static IPs before creating anything
    local line_count=0
    local success_count=0
    local error_count=0
    local errors=""
    local -a csv_vmids=() csv_names=() csv_rams=() csv_cores=() csv_disks=()
    local -a csv_bridges=() csv_users=() csv_archs=() csv_ips=()
    local -a planned_ips=()
    local vmid vmname ram cpucores disk_size bridge username arch ipv4_address

    while IFS=',' read -r vmid vmname ram cpucores disk_size bridge username arch ipv4_address \
            || [[ -n "$vmid" ]]; do
        ((line_count++))
        [[ $line_count -eq 1 && "$vmid" == "vmid" ]] && continue
        [[ -z "$vmid" ]] && continue
        ipv4_address="${ipv4_address:-$IPV4_ADDRESS}"
        csv_vmids+=("$vmid")
        csv_names+=("$vmname")
        csv_rams+=("${ram:-$DEFAULT_RAM}")
        csv_cores+=("${cpucores:-$DEFAULT_CPUCORES}")
        csv_disks+=("${disk_size:-$DEFAULT_DISK_SIZE}")
        csv_bridges+=("${bridge:-$DEFAULT_BRIDGE}")
        csv_users+=("${username:-$DEFAULT_USERNAME}")
        csv_archs+=("${arch:-$DEFAULT_ARCH}")
        csv_ips+=("$ipv4_address")
        if [[ "$NETWORK_TYPE" == "static" || -n "$ipv4_address" ]]; then
            planned_ips+=("$ipv4_address")
        fi
    done < "$csv_file"

    batch_reject_duplicate_ips "${planned_ips[@]}" || return 1

    local idx errf
    for idx in "${!csv_vmids[@]}"; do
        vmid="${csv_vmids[$idx]}"
        vmname="${csv_names[$idx]}"
        printf "%s\n# %s\n" $(( (idx + 1) * 100 / ${#csv_vmids[@]} )) \
            "Processing VM: $vmname (ID: $vmid)" | ui_gauge "Batch Deployment"

        VMID="$vmid"
        VMNAME="$vmname"
        RAM="${csv_rams[$idx]}"
        CPUCORES="${csv_cores[$idx]}"
        DISK_SIZE="${csv_disks[$idx]}"
        BRIDGE="${csv_bridges[$idx]}"
        USERNAME="${csv_users[$idx]}"
        ARCH="${csv_archs[$idx]}"
        [[ -n "${csv_ips[$idx]}" ]] && IPV4_ADDRESS="${csv_ips[$idx]}"

        errf=$(mktemp)
        if OUTPUT_MODE=cli create_vm_with_progress >"$errf" 2>&1; then
            ((success_count++))
        else
            ((error_count++))
            errors+="VM $vmid ($vmname): Creation failed\n"
            debug_log "CSV batch: VM $vmid failed: $(tail -c 500 "$errf")"
        fi
        rm -f "$errf"
    done

    # Show results
    ui_msg "Batch Deployment Complete" "Batch deployment finished!\n\nTotal processed: $line_count\nSuccessful: $success_count\nFailed: $error_count\n\nErrors:\n$errors"
}

# Interactive batch creation
batch_create_interactive() {
    debug_log "=== batch_create_interactive() FUNCTION CALLED ==="

    # Ask if user wants to use a template
    local use_template=false
    if ui_confirm "Batch Creation Method" "Do you want to create VMs from a template?\n\nYes = Use template (faster, consistent)\nNo = Use current configuration"; then
        use_template=true
        debug_log "Batch interactive: User chose to use template"
    else
        debug_log "Batch interactive: User chose to use current configuration"
    fi

    # If using template, select it first
    local template_file=""
    local selected_template=""
    if [ "$use_template" = true ]; then
        local templates=()
        local template_files=()

        if [[ -d "$TEMPLATE_DIR" ]]; then
            while IFS= read -r -d '' file; do
                local basename=$(basename "$file" .conf)
                local vm_info=""
                if [[ -f "$file" ]]; then
                    local vm_name=$(grep "^VMNAME=" "$file" 2>/dev/null | cut -d'"' -f2)
                    local vm_arch=$(grep "^ARCH=" "$file" 2>/dev/null | cut -d'"' -f2)
                    local vm_ram=$(grep "^RAM=" "$file" 2>/dev/null | cut -d'"' -f2)
                    local vm_cores=$(grep "^CPUCORES=" "$file" 2>/dev/null | cut -d'"' -f2)
                    vm_info="$vm_name | $vm_arch | ${vm_ram}MB | ${vm_cores} cores"
                fi
                templates+=("$basename" "$vm_info")
                template_files+=("$file")
            done < <(find "$TEMPLATE_DIR" -name "*.conf" -print0 2>/dev/null)
        fi

        if [[ ${#templates[@]} -eq 0 ]]; then
            ui_msg "" "No VM templates found.\n\nPlease create a template first."
            return 1
        fi

        # Select template
        selected_template=$(ui_menu "Select Template for Batch Creation" "Choose a template:" "${templates[@]}")

        if [[ $? -ne 0 ]]; then
            return 1
        fi

        # Find the corresponding file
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

        # Load template settings (but don't override VMID and VMNAME yet)
        debug_log "Loading template for batch creation: $template_file"
        load_kv_config "$template_file"
        if [[ -n "$SSH_KEY" ]] && ! validate_ssh_public_key "$SSH_KEY"; then
            warn_log "SSH key in template is not a public key: $template_file (cleared)"
            SSH_KEY=""
        fi
        debug_log "Template loaded for batch creation"
    fi

    local base_name
    base_name=$(ui_input "Batch Creation" "Enter base VM name (will be numbered):")
    [[ $? -ne 0 ]] && return 1

    local start_id
    start_id=$(ui_input "Batch Creation" "Enter starting VM ID:")
    [[ $? -ne 0 ]] && return 1

    local count
    count=$(ui_input "Batch Creation" "Enter number of VMs to create:")
    [[ $? -ne 0 ]] && return 1

    # Validate inputs
    if ! [[ "$start_id" =~ ^[0-9]+$ ]] || ! [[ "$count" =~ ^[0-9]+$ ]]; then
        ui_msg "" "Error: VM ID and count must be numbers."
        return 1
    fi

    if [[ $count -gt 20 ]]; then
        ui_msg "" "Error: Maximum 20 VMs can be created in batch mode."
        return 1
    fi

    local -a planned_ips=()
    local i
    for ((i=0; i<count; i++)); do
        if [[ "$NETWORK_TYPE" == "static" && -n "$IPV4_ADDRESS" ]]; then
            planned_ips+=("$IPV4_ADDRESS")
        fi
    done
    batch_reject_duplicate_ips "${planned_ips[@]}" || return 1

    # Confirm creation
    local confirm_msg="Create $count VMs?\n\nBase name: $base_name\nStarting ID: $start_id\nEnding ID: $((start_id + count - 1))"
    if [ "$use_template" = true ]; then
        confirm_msg="$confirm_msg\n\nTemplate: $selected_template"
    fi

    if ! ui_confirm "Confirm Batch Creation" "$confirm_msg"; then
        return 1
    fi

    # Save current output mode and switch to CLI for batch creation
    local saved_output_mode="$OUTPUT_MODE"
    OUTPUT_MODE="cli"
    debug_log "Switched to CLI output mode for batch creation"

    # Create VMs
    local success_count=0
    local error_count=0
    local errors=""

    for ((i=0; i<count; i++)); do
        local current_id=$((start_id + i))
        local current_name="${base_name}-$(printf "%02d" $((i + 1)))"

        # If using template, reload it for each VM
        if [ "$use_template" = true ]; then
            debug_log "Batch creation: Reloading template for VM $current_id"
            load_kv_config "$template_file"
            if [[ -n "$SSH_KEY" ]] && ! validate_ssh_public_key "$SSH_KEY"; then
                warn_log "SSH key in template is not a public key: $template_file (cleared)"
                SSH_KEY=""
            fi
        fi

        # Set variables for this VM (override template values)
        VMID="$current_id"
        VMNAME="$current_name"

        # Process --image-id parameter if provided (takes precedence)
        if [ -n "$CLI_IMAGE_ID" ]; then
            debug_log "Batch creation: Processing image ID: $CLI_IMAGE_ID"
            if get_image_by_id "$CLI_IMAGE_ID"; then
                debug_log "Batch creation: Image found: $SELECTED_IMAGE_NAME"
            else
                debug_log "Batch creation: Image ID not found: $CLI_IMAGE_ID"
                ((error_count++))
                errors="${errors}❌ VM $current_id ($current_name): Image ID not found: $CLI_IMAGE_ID\n"
                continue
            fi
        fi

        # Apply defaults for any missing values (same as run_cli_mode)
        debug_log "Batch creation: Applying defaults for missing values"
        apply_defaults

        # Process network template CLI parameters (if provided)
        process_network_template_cli

        # Set network type default if not specified
        if [ -z "$NETWORK_TYPE" ]; then
            NETWORK_TYPE="dhcp"
            debug_log "Batch creation: Set NETWORK_TYPE to dhcp (default)"
        fi

        # Detect and select target node (non-interactive)
        debug_log "Batch creation: Detecting target node for VM $VMID"
        if ! detect_and_select_target_node "true"; then
            debug_log "Batch creation: Failed to detect target node for VM $VMID"
            ((error_count++))
            errors="${errors}VM $current_id ($current_name): Failed to detect target node\n"
            continue
        fi
        debug_log "Batch creation: Target node selected: $TARGET_NODE"

        # Load cloud-init template if specified
        if [ -n "$CLOUDINIT_TEMPLATE_NAME" ]; then
            local cloudinit_template_file="$CONFIG_DIR/cloud-init-templates/${CLOUDINIT_TEMPLATE_NAME}.yaml"
            if [ -f "$cloudinit_template_file" ]; then
                CLOUDINIT_TEMPLATE="$cloudinit_template_file"
                debug_log "Batch creation: Using cloud-init template: $CLOUDINIT_TEMPLATE_NAME"
            else
                debug_log "Batch creation: Cloud-init template not found: $cloudinit_template_file"
            fi
        fi

        # Create VM with full progress tracking (includes network and cloud-init)
        debug_log "Batch creation: Creating VM $VMID ($VMNAME)"
        debug_log "Batch creation: VM config - RAM=$RAM, CPU=$CPUCORES, STORAGE=$STORAGE, BRIDGE=$BRIDGE, NETWORK_TYPE=$NETWORK_TYPE, TARGET_NODE=$TARGET_NODE"

        # Show progress in terminal
        echo ""
        echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
        echo "📦 Batch Creation: VM $((i + 1)) of $count"
        echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
        echo "   VM ID: $VMID"
        echo "   VM Name: $VMNAME"
        echo "   Target Node: $TARGET_NODE"
        echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
        echo ""

        # Create VM - output goes to terminal so user can see progress
        if create_vm_with_progress; then
            ((success_count++))
            debug_log "Batch creation: VM $VMID created successfully"
            echo ""
            echo "✅ VM $VMID ($VMNAME) created successfully!"
            echo ""
        else
            ((error_count++))
            errors="${errors}VM $current_id ($current_name): Creation failed (see output above)\n"
            debug_log "Batch creation: VM $VMID creation failed"
            echo ""
            echo "❌ VM $VMID ($VMNAME) creation failed!"
            echo ""
        fi
    done

    # Restore output mode
    OUTPUT_MODE="$saved_output_mode"
    debug_log "Restored output mode to: $OUTPUT_MODE"

    # Show results
    local result_msg="Batch creation finished!\n\nSuccessful: $success_count\nFailed: $error_count"
    if [ "$use_template" = true ]; then
        result_msg="$result_msg\n\nTemplate used: $selected_template"
    fi
    if [ -n "$errors" ]; then
        result_msg="$result_msg\n\nErrors:\n$errors"
    fi

    ui_msg "Batch Creation Complete" "$result_msg"
}

# Show batch examples
show_batch_examples() {
    local example_csv="vmid,vmname,ram,cpucores,disk_size,bridge,username,arch
1001,web-server-01,2048,2,20,vmbr0,webuser,amd64
1002,web-server-02,2048,2,20,vmbr0,webuser,amd64
1003,db-server-01,4096,4,50,vmbr0,dbuser,amd64"

    ui_msg "Batch Deployment Examples" "CSV Format Example:\n\n$example_csv\n\nRequired fields: vmid, vmname\nOptional fields: ram, cpucores, disk_size, bridge, username, arch\n\nEmpty optional fields will use default values."
}

# Enhanced VM Management Menu with better navigation
vm_management_menu() {
    push_navigation_history "vm_management"

    while true; do
        local choice
        choice=$(ui_menu "VM/LXC Management" "Choose VM/LXC management operation:\n\nNavigation: Use ESC or Cancel to go back" 1 "📋 List Managed VMs/LXCs" 2 "⚙️  Manage VMs/LXCs" 3 "📊 Show VM/LXC Status" 4 "🖥️  Connect to VM/LXC Console" 5 "$NAV_MAIN_MENU" 6 "$NAV_EXIT")

        local exit_code=$?

        # Handle ESC/Cancel
        if [ $exit_code -ne 0 ]; then
            pop_navigation_history
            return 0
        fi

        case $choice in
            1) list_managed_vms ;;
            2) start_stop_vms ;;
            3) show_vm_status ;;
            4) connect_vm_console ;;
            5)
                pop_navigation_history
                return 0
                ;;
            6)
                confirm_exit_with_save "Exit Wizard" "Exit the wizard completely?"
                local exit_choice=$?
                case $exit_choice in
                    0) exit 0 ;;        # Exit completely
                    1) continue ;;      # Stay in VM management menu
                    2)
                        pop_navigation_history
                        return 0        # Return to main menu
                        ;;
                esac
                ;;
        esac
    done
}

# List managed VMs
list_managed_vms() {
    debug_log "=== Starting VM Detection with Progress ==="

    # Check if connection is available
    if [ -z "$AUTH_METHOD" ]; then
        ui_msg "Connection Required" "Cannot list VMs: No Proxmox connection available.\n\nPlease configure:\n• PROXMOX_HOST, PROXMOX_USER, PROXMOX_PASSWORD\n• Or PROXMOX_TOKEN_ID, PROXMOX_TOKEN_SECRET\n• Or run on a Proxmox VE node"
        return 1
    fi

    # Fetch VM list with progress indicator
    local vm_list=""
    local temp_vm_file=$(mktemp)

    # Fetch VMs in background and show progress
    (
        fetch_vm_list_with_progress "false" > "$temp_vm_file"
    ) &
    local fetch_pid=$!

    # Show progress dialog while fetching
    (
        echo "10"
        echo "# Scanning for VMs and containers..."
        sleep 0.5
        echo "50"
        echo "# Processing VM list..."

        # Wait for fetch to complete
        while kill -0 $fetch_pid 2>/dev/null; do
            sleep 0.2
        done

        echo "100"
        echo "# Scan complete"
        sleep 0.3
    ) | ui_gauge "Scanning for VMs/LXCs"

    # Wait for background process
    wait $fetch_pid 2>/dev/null

    # Read the VM list from temp file
    vm_list=$(cat "$temp_vm_file")
    rm -f "$temp_vm_file"

    if [[ -z "$vm_list" ]] || [[ "$vm_list" =~ ^[[:space:]]*$ ]]; then
        debug_log "VM list is empty. Auth method: $AUTH_METHOD, Node: $PROXMOX_NODE"

        local error_msg="No VMs or containers found.\n\n"
        error_msg+="Environment Details:\n"
        error_msg+="• Authentication: $([ -n "$AUTH_METHOD" ] && echo "$AUTH_METHOD" || echo "Not authenticated")\n"
        error_msg+="• Target Node: $([ -n "$PROXMOX_NODE" ] && echo "$PROXMOX_NODE" || echo "Not detected")\n"
        error_msg+="• Host: $PROXMOX_HOST\n\n"

        error_msg+="Troubleshooting:\n"
        if [ -z "$AUTH_METHOD" ]; then
            error_msg+="• Configure Proxmox connection first\n"
        elif [ -z "$PROXMOX_NODE" ]; then
            error_msg+="• Node name not detected - check PROXMOX_NODE\n"
        else
            error_msg+="• Check if VMs exist on the Proxmox environment\n"
            error_msg+="• Verify API token has VM read permissions\n"
            error_msg+="• Try setting PROXMOX_NODE to correct node name\n"
        fi

        ui_msg "VM Detection Issue" "$error_msg"
        return 0
    fi

    # Create temporary file for dialog display with proper formatting
    local temp_file
    temp_file=$(mktemp) || return 1
    {
        echo "Managed VMs and LXC Containers"
        echo "==============================="
        echo ""
        printf "%-6s %-20s %-10s %-8s %-12s %-6s %-12s\n" "VMID" "NAME" "STATUS" "MEM(MB)" "DISK(GB)" "TYPE" "NODE"
        printf "%-6s %-20s %-10s %-8s %-12s %-6s %-12s\n" "----" "----" "------" "-------" "--------" "----" "----"

        # Format each VM/container line properly (sorted by VMID for consistency)
        local sorted_vm_list=$(echo "$vm_list" | sort -n -k1)
        while IFS= read -r line; do
            if [[ -n "$line" ]]; then
                local vmid=$(echo "$line" | awk '{print $1}')
                local name=$(echo "$line" | awk '{print $2}')
                local status=$(echo "$line" | awk '{print $3}')
                local mem=$(echo "$line" | awk '{print $4}')
                local disk=$(echo "$line" | awk '{print $5}')
                local vm_type=$(echo "$line" | awk '{print $6}')
                local node=$(echo "$line" | awk '{print $7}')

                # Add status indicator
                local status_indicator="⚪"
                case "$status" in
                    "running") status_indicator="🟢" ;;
                    "stopped") status_indicator="🔴" ;;
                    "paused") status_indicator="🟡" ;;
                    *) status_indicator="⚪" ;;
                esac

                # Truncate long names to fit
                if [ ${#name} -gt 20 ]; then
                    name="${name:0:17}..."
                fi

                # Convert disk from bytes to GB if needed
                if [ "$disk" -gt 1000000000 ] 2>/dev/null; then
                    disk=$((disk / 1024 / 1024 / 1024))
                fi

                printf "%s %-6s %-20s %-10s %-8s %-12s %-6s %-12s\n" "$status_indicator" "$vmid" "$name" "$status" "$mem" "$disk" "$vm_type" "$node"
            fi
        done <<< "$sorted_vm_list"

        echo ""
        echo "Summary:"
        echo "--------"
        local total_count=$(echo "$vm_list" | wc -l)
        local qemu_count=$(echo "$vm_list" | grep -c "qemu" || echo "0")
        local lxc_count=$(echo "$vm_list" | grep -c "lxc" || echo "0")

        echo "Total VMs/Containers: $total_count"
        echo "  QEMU VMs: $qemu_count"
        echo "  LXC Containers: $lxc_count"

        if [ "$cluster_mode" = true ]; then
            echo "  Scanning mode: Cluster-wide"

            # Show per-node breakdown
            echo ""
            echo "Per-Node Breakdown:"
            echo "$vm_list" | awk '{print $7}' | sort | uniq -c | while read count node; do
                echo "  $node: $count VMs/containers"
            done
        else
            echo "  Scanning mode: Single node ($PROXMOX_NODE)"
        fi
    } > "$temp_file"

    ui_pager "Managed VMs and LXC Containers" "$temp_file"

    rm -f "$temp_file"
}

# Start/Stop VMs and LXC Containers
start_stop_vms() {
    # Ensure we have a valid node name for API calls
    ensure_proxmox_node

    local vms=()

    # Fetch VM list with progress indicator
    local vm_list=""
    if [ -n "$AUTH_METHOD" ]; then
        local temp_vm_file=$(mktemp)

        # Fetch VMs in background and show progress
        (
            fetch_vm_list_with_progress "false" > "$temp_vm_file"
        ) &
        local fetch_pid=$!

        # Show progress dialog while fetching
        (
            echo "10"
            echo "# Scanning for VMs and containers..."
            sleep 0.5
            echo "50"
            echo "# Processing VM list..."

            # Wait for fetch to complete
            while kill -0 $fetch_pid 2>/dev/null; do
                sleep 0.2
            done

            echo "100"
            echo "# Scan complete"
            sleep 0.3
        ) | ui_gauge "Loading VMs/LXCs"

        # Wait for background process
        wait $fetch_pid 2>/dev/null

        # Read the VM list from temp file
        vm_list=$(cat "$temp_vm_file")
        rm -f "$temp_vm_file"
    else
        ui_msg "Connection Required" "Cannot list VMs: No Proxmox connection available.\n\nPlease configure Proxmox connection first."
        return 1
    fi

    # Process VM list and build menu array
    if [[ -n "$vm_list" ]]; then
        while IFS= read -r line; do
            if [[ -n "$line" ]]; then
                local vmid=$(echo "$line" | awk '{print $1}')
                local name=$(echo "$line" | awk '{print $2}')
                local status=$(echo "$line" | awk '{print $3}')
                local vm_type=$(echo "$line" | awk '{print $6}')
                local node=$(echo "$line" | awk '{print $7}')

                # Convert type to user-friendly label
                local type_label="VM"
                if [[ "$vm_type" == "lxc" ]]; then
                    type_label="LXC"
                fi

                # Add status indicator
                local status_indicator="⚪"
                case "$status" in
                    "running") status_indicator="🟢" ;;
                    "stopped") status_indicator="🔴" ;;
                    "paused") status_indicator="🟡" ;;
                    *) status_indicator="⚪" ;;
                esac

                vms+=("$vmid" "$status_indicator $name ($status) [$type_label] on $node")
            fi
        done <<< "$vm_list"
    fi

    if [[ ${#vms[@]} -eq 0 ]]; then
        ui_msg "" "No VMs or containers found."
        return 0
    fi

    local selected_vm
    selected_vm=$(ui_menu "Select VM/Container" "Choose VM or container to manage:" "${vms[@]}")
    [[ $? -ne 0 ]] && return 1

    # Extract VM type and node from selection
    # The selected_vm variable contains only the VMID, we need to find the corresponding description
    local vm_type="qemu"
    local vm_node="$PROXMOX_NODE"
    local selected_description=""

    # Find the description for the selected VMID in the vms array
    for ((i=0; i<${#vms[@]}; i+=2)); do
        if [[ "${vms[$i]}" == "$selected_vm" ]]; then
            selected_description="${vms[$i+1]}"
            debug_log "Found description for VMID $selected_vm: $selected_description"
            break
        fi
    done

    # Check for LXC type in the description
    if [[ "$selected_description" =~ \[LXC\] ]]; then
        vm_type="lxc"
        debug_log "Detected LXC container: $selected_vm"
    else
        vm_type="qemu"
        debug_log "Detected QEMU VM: $selected_vm"
    fi

    # Extract node name from description if present
    if [[ "$selected_description" =~ on\ ([^\ ]+) ]]; then
        vm_node="${BASH_REMATCH[1]}"
        debug_log "Extracted node from selection for operation: $vm_node"
    fi

    # Determine friendly type name for display
    local type_display="VM"
    if [[ "$vm_type" == "lxc" ]]; then
        type_display="LXC"
    fi

    # Build menu options based on VM type
    # For VMs: include delete option
    # For LXC: exclude delete option (as per requirements)
    local action
    if [[ "$vm_type" == "lxc" ]]; then
        # LXC menu - no delete option
        action=$(ui_menu "VM/LXC Action" "Choose action for [$type_display] $selected_vm on $vm_node:" "start" "▶️  Start $type_display (immediate)" "stop" "⏹️  Stop $type_display (force stop)" "shutdown" "⏸️  Shutdown $type_display (graceful)" "restart" "🔄 Restart $type_display (force)" "reboot" "🔁 Reboot $type_display (graceful)")
    else
        # VM menu - includes delete option
        action=$(ui_menu "VM/LXC Action" "Choose action for [$type_display] $selected_vm on $vm_node:" "start" "▶️  Start $type_display (immediate)" "stop" "⏹️  Stop $type_display (force stop)" "shutdown" "⏸️  Shutdown $type_display (graceful)" "restart" "🔄 Restart $type_display (force)" "reboot" "🔁 Reboot $type_display (graceful)" "delete" "🗑️  Delete this $type_display (destructive)")
    fi
    [[ $? -ne 0 ]] && return 1

    # Check if connection is available
    if [ -z "$AUTH_METHOD" ]; then
        ui_msg "Connection Required" "Cannot perform VM/LXC operations: No Proxmox connection available.\n\nPlease configure:\n• PROXMOX_HOST, PROXMOX_USER, PROXMOX_PASSWORD\n• Or PROXMOX_TOKEN_ID, PROXMOX_TOKEN_SECRET\n• Or run on a Proxmox VE node"
        return 1
    fi

    # Special handling for delete action
    if [[ "$action" == "delete" ]]; then
        # Call the delete wizard function for VMs
        delete_vm_wizard "$selected_vm" "$vm_node"
        return $?
    fi

    # Get current status before operation (using the correct node)
    debug_log "Getting current status for $vm_type $selected_vm on node $vm_node"
    local current_status=""
    if [ -n "$AUTH_METHOD" ]; then
        local status_response=$(proxmox_api_call "GET" "/nodes/$vm_node/$vm_type/$selected_vm/status/current" 2>/dev/null)
        if [[ "$status_response" != "ERROR" ]]; then
            current_status=$(echo "$status_response" | jq -r '.data.status // "unknown"' 2>/dev/null)
        else
            current_status="unknown"
        fi
    else
        current_status=$(get_vm_current_status "$selected_vm" "$vm_type")
    fi

    # Show confirmation dialog with current status (use friendly type label)
    if ! ui_confirm "Confirm Action" "Current status: $current_status\n\nAre you sure you want to $action $type_display $selected_vm?"; then
        return 0
    fi

    # Log the operation details for debugging
    debug_log "=== VM/LXC Operation Details ==="
    debug_log "Action: $action"
    debug_log "VMID: $selected_vm"
    debug_log "Type: $vm_type (Display: $type_display)"
    debug_log "Node: $vm_node"
    debug_log "Expected command: $([ "$vm_type" = "lxc" ] && echo "pct" || echo "qm") $action $selected_vm"
    debug_log "================================"

    # Show progress dialog. The gauge body is a subshell: a retry failure is flagged through a temp file, and the
    # reason retry_vm_operation logged (proxmox_last_error) is shown once the gauge has closed.
    local op_failed
    op_failed=$(mktemp) || return 1
    (
        echo "10"
        echo "# Preparing to $action $type_display $selected_vm..."
        sleep 1

        echo "30"
        echo "# Executing $action operation..."

        # Execute action with retry logic
        if retry_vm_operation "$action" "$selected_vm" "$vm_type" "$vm_node"; then
            echo "50"
            echo "# Operation command completed, waiting for state transition..."
            sleep 5

            echo "65"
            echo "# Verifying operation status (first check)..."
            local first_status=$(get_vm_current_status "$selected_vm" "$vm_type" "$vm_node")
            debug_log "First status check: $first_status"
            sleep 5

            echo "85"
            echo "# Verifying operation status (second check)..."
            local second_status=$(get_vm_current_status "$selected_vm" "$vm_type" "$vm_node")
            debug_log "Second status check: $second_status"
            sleep 2

            echo "100"
            echo "# Operation completed. Final status: $second_status"
            sleep 1
        else
            echo 1 > "$op_failed"
            echo "100"
            echo "# Operation failed after multiple attempts"
            sleep 1
        fi
    ) | ui_gauge "$type_display Operation Progress"
    if [ -s "$op_failed" ]; then
        rm -f "$op_failed"
        ui_msg "Operation Failed" "❌ Could not $action $type_display $selected_vm on $vm_node.\n\n$(proxmox_last_error)"
        return 1
    fi
    rm -f "$op_failed"

    # Get final status with one more check (third verification)
    debug_log "Performing final status verification..."
    sleep 2
    local final_status=$(get_vm_current_status "$selected_vm" "$vm_type" "$vm_node")
    debug_log "Final status: $final_status"

    # Determine if operation was successful based on expected status
    local expected_status=""
    case "$action" in
        "start") expected_status="running" ;;
        "stop") expected_status="stopped" ;;
        "shutdown") expected_status="stopped" ;;
        "restart") expected_status="running" ;;
        "reboot") expected_status="running" ;;
    esac

    # Enhanced success determination
    local operation_successful=false
    if [[ "$final_status" == "$expected_status" ]]; then
        operation_successful=true
    elif [[ "$action" == "restart" || "$action" == "reboot" ]] && [[ "$final_status" == "running" ]]; then
        operation_successful=true
    elif [[ "$action" == "shutdown" ]] && [[ "$final_status" == "stopped" ]]; then
        operation_successful=true
    fi

    if [[ "$operation_successful" == true ]]; then
        ui_msg "Operation Successful" "✅ $type_display $selected_vm ${action}ed successfully!\n\nFinal status: $final_status\n\nOperation completed with retry logic and triple status verification."
    else
        ui_msg "Operation Status" "⚠️  $action operation completed but status verification inconclusive.\n\nCurrent status: $final_status\nExpected status: $expected_status\n\nNote: Some operations (like shutdown/reboot) may take longer.\nPlease check $type_display status manually if needed."
    fi
}

# Show VM/LXC status
show_vm_status() {
    # Ensure we have a valid node name for API calls
    ensure_proxmox_node

    local vms=()

    # Fetch VM list with progress indicator
    local vm_list=""
    if [ -n "$AUTH_METHOD" ]; then
        local temp_vm_file=$(mktemp)

        # Fetch VMs in background and show progress
        (
            fetch_vm_list_with_progress "false" > "$temp_vm_file"
        ) &
        local fetch_pid=$!

        # Show progress dialog while fetching
        (
            echo "10"
            echo "# Scanning for VMs and containers..."
            sleep 0.5
            echo "50"
            echo "# Processing VM list..."

            # Wait for fetch to complete
            while kill -0 $fetch_pid 2>/dev/null; do
                sleep 0.2
            done

            echo "100"
            echo "# Scan complete"
            sleep 0.3
        ) | ui_gauge "Loading VMs/LXCs"

        # Wait for background process
        wait $fetch_pid 2>/dev/null

        # Read the VM list from temp file
        vm_list=$(cat "$temp_vm_file")
        rm -f "$temp_vm_file"
    else
        ui_msg "Connection Required" "Cannot list VMs: No Proxmox connection available.\n\nPlease configure Proxmox connection first."
        return 1
    fi

    # Process VM list and build menu array
    if [[ -n "$vm_list" ]]; then
        while IFS= read -r line; do
            if [[ -n "$line" ]]; then
                local vmid=$(echo "$line" | awk '{print $1}')
                local name=$(echo "$line" | awk '{print $2}')
                local status=$(echo "$line" | awk '{print $3}')
                local vm_type=$(echo "$line" | awk '{print $6}')
                local node=$(echo "$line" | awk '{print $7}')

                # Convert type to user-friendly label
                local type_label="VM"
                if [[ "$vm_type" == "lxc" ]]; then
                    type_label="LXC"
                fi

                # Add status indicator
                local status_indicator="⚪"
                case "$status" in
                    "running") status_indicator="🟢" ;;
                    "stopped") status_indicator="🔴" ;;
                    "paused") status_indicator="🟡" ;;
                    *) status_indicator="⚪" ;;
                esac

                vms+=("$vmid" "$status_indicator $name ($status) [$type_label] on $node")
            fi
        done <<< "$vm_list"
    fi

    if [[ ${#vms[@]} -eq 0 ]]; then
        ui_msg "" "No VMs or containers found."
        return 0
    fi

    local selected_vm
    selected_vm=$(ui_menu "Select VM/Container" "Choose VM or container to view status:" "${vms[@]}")
    [[ $? -ne 0 ]] && return 1

    # Extract VM type and node from selection
    # The selected_vm variable contains only the VMID, we need to find the corresponding description
    local vm_type="qemu"
    local vm_node="$PROXMOX_NODE"
    local selected_description=""

    # Find the description for the selected VMID in the vms array
    for ((i=0; i<${#vms[@]}; i+=2)); do
        if [[ "${vms[$i]}" == "$selected_vm" ]]; then
            selected_description="${vms[$i+1]}"
            debug_log "Found description for VMID $selected_vm: $selected_description"
            break
        fi
    done

    # Check for LXC type in the description
    if [[ "$selected_description" =~ \[LXC\] ]]; then
        vm_type="lxc"
        debug_log "Detected LXC container for status: $selected_vm"
    else
        vm_type="qemu"
        debug_log "Detected QEMU VM for status: $selected_vm"
    fi

    # Extract node name from description if present
    if [[ "$selected_description" =~ on\ ([^\ ]+) ]]; then
        vm_node="${BASH_REMATCH[1]}"
        debug_log "Extracted node from selection: $vm_node"
    fi

    local status_info=""
    local config_info=""

    debug_log "Getting status for $vm_type $selected_vm on node $vm_node"

    # Get status and config using API calls (most reliable for cluster environments)
    if [ -n "$AUTH_METHOD" ]; then
        debug_log "Using API calls for $vm_type $selected_vm status on node $vm_node"

        local status_response=$(proxmox_api_call "GET" "/nodes/$vm_node/$vm_type/$selected_vm/status/current" 2>/dev/null)
        local config_response=$(proxmox_api_call "GET" "/nodes/$vm_node/$vm_type/$selected_vm/config" 2>/dev/null)

        if [[ "$status_response" != "ERROR" ]] && [[ -n "$status_response" ]]; then
            debug_log "Status API call successful"
            status_info=$(echo "$status_response" | jq -r '.data | to_entries[] | "\(.key): \(.value)"' 2>/dev/null)

            # Add node information to status
            if [ -n "$status_info" ]; then
                status_info="node: $vm_node"$'\n'"$status_info"
            else
                status_info="node: $vm_node"$'\n'"Status: Unable to parse response"
            fi
        else
            debug_log "Status API call failed for $vm_type $selected_vm on node $vm_node"
            status_info="node: $vm_node"$'\n'"Status: API call failed"
        fi

        if [[ "$config_response" != "ERROR" ]] && [[ -n "$config_response" ]]; then
            debug_log "Config API call successful"
            config_info=$(echo "$config_response" | jq -r '.data | to_entries[] | "\(.key): \(.value)"' 2>/dev/null)

            if [ -z "$config_info" ]; then
                config_info="Configuration: Unable to parse response"
            fi
        else
            debug_log "Config API call failed for $vm_type $selected_vm on node $vm_node"
            config_info="Configuration: API call failed"
        fi

    else
        status_info="node: $vm_node"$'\n'"No connection method available"
        config_info="No connection method available"
    fi

    # Create temporary file for status display
    local temp_file
    temp_file=$(mktemp) || return 1
    {
        echo "=== STATUS ==="
        echo "$status_info"
        echo ""
        echo "=== CONFIGURATION ==="
        echo "$config_info"
    } > "$temp_file"

    ui_pager "$(echo $vm_type | tr '[:lower:]' '[:upper:]') $selected_vm Status on $vm_node" "$temp_file"

    rm -f "$temp_file"
}

# Connect to VM/LXC console
connect_vm_console() {
    # Check if we're running locally on a Proxmox node
    local is_local=false
    if command -v qm &> /dev/null && command -v pct &> /dev/null && [ -f /etc/pve/local/pve-ssl.pem ]; then
        is_local=true
    fi

    # If not local, show error message
    if [ "$is_local" = false ]; then
        ui_msg "Console Connection Not Available" "Console/terminal access is only available when running directly on a Proxmox VE node.\n\nCurrent execution mode: Remote (via API)\n\nTo access VM/LXC consoles:\n• Run this wizard directly on the Proxmox VE node\n• Or use the Proxmox web interface (https://$PROXMOX_HOST:8006)\n• Or SSH directly to the Proxmox node and use:\n  - 'qm terminal <vmid>' for VMs\n  - 'pct enter <vmid>' for LXC containers"
        return 1
    fi

    local vms=()

    # Get both QEMU VMs and LXC containers
    # Get QEMU VMs
    while IFS= read -r line; do
        if [[ -n "$line" ]]; then
            local vmid=$(echo "$line" | awk '{print $1}')
            local name=$(echo "$line" | awk '{print $2}')
            local status=$(echo "$line" | awk '{print $3}')

            # Add status indicator
            local status_indicator="⚪"
            case "$status" in
                "running") status_indicator="🟢" ;;
                "stopped") status_indicator="🔴" ;;
                "paused") status_indicator="🟡" ;;
                *) status_indicator="⚪" ;;
            esac

            vms+=("$vmid" "$status_indicator $name ($status) [VM]")
        fi
    done < <(scan_single_node_vms "${HOSTNAME%%.*}" | awk '$6 == "qemu"')

    # Get LXC containers
    while IFS= read -r line; do
        if [[ -n "$line" ]]; then
            local vmid=$(echo "$line" | awk '{print $1}')
            local name=$(echo "$line" | awk '{print $2}')
            local status=$(echo "$line" | awk '{print $3}')

            # Add status indicator
            local status_indicator="⚪"
            case "$status" in
                "running") status_indicator="🟢" ;;
                "stopped") status_indicator="🔴" ;;
                "paused") status_indicator="🟡" ;;
                *) status_indicator="⚪" ;;
            esac

            vms+=("$vmid" "$status_indicator $name ($status) [LXC]")
        fi
    done < <(scan_single_node_vms "${HOSTNAME%%.*}" | awk '$6 == "lxc"')

    if [[ ${#vms[@]} -eq 0 ]]; then
        ui_msg "" "No VMs or LXC containers found."
        return 0
    fi

    local selected_vm
    selected_vm=$(ui_menu "Select VM/LXC for Console" "Choose VM or LXC container to connect:\n\nNote: VMs use 'qm terminal', LXC uses 'pct enter'" "${vms[@]}")
    [[ $? -ne 0 ]] && return 1

    # Determine if it's a VM or LXC based on the selection
    local vm_type="qemu"
    local connection_cmd="qm terminal"
    local exit_key="Ctrl+O"

    # Check if selection contains [LXC]
    local selected_entry=""
    for ((i=0; i<${#vms[@]}; i+=2)); do
        if [[ "${vms[$i]}" == "$selected_vm" ]]; then
            selected_entry="${vms[$i+1]}"
            break
        fi
    done

    if [[ "$selected_entry" =~ \[LXC\] ]]; then
        vm_type="lxc"
        connection_cmd="pct enter"
        exit_key="Ctrl+D or type 'exit'"
    fi

    # Show connection message
    if [ "$vm_type" = "qemu" ]; then
        ui_msg "VM Console Connection" "Connecting to VM $selected_vm console...\n\nConnection method: qm terminal\n\nPress $exit_key to exit the console and return to the wizard.\n\nPress Enter to continue."

        # Connect to VM console
        qm terminal "$selected_vm"
    else
        ui_msg "LXC Console Connection" "Connecting to LXC container $selected_vm...\n\nConnection method: pct enter\n\nPress $exit_key to exit the container and return to the wizard.\n\nPress Enter to continue."

        # Connect to LXC container
        pct enter "$selected_vm"
    fi
}

# Cloud-init template selection
select_cloudinit_template() {
    # Initialize templates
    initialize_cloudinit_templates

    local templates=()
    templates+=("default" "Standard cloud-init configuration")

    # Add custom templates
    if [[ -d "$CLOUDINIT_TEMPLATE_DIR" ]]; then
        while IFS= read -r -d '' file; do
            local basename=$(basename "$file" .yaml)
            local description=$(grep "^# " "$file" | head -1 | cut -c3- || echo "Custom template")
            templates+=("$basename" "$description")
        done < <(find "$CLOUDINIT_TEMPLATE_DIR" -name "*.yaml" -print0 2>/dev/null)
    fi

    # Pre-select current template if one is loaded
    local default_template="default"
    if [[ -n "$CLOUDINIT_TEMPLATE" ]]; then
        default_template=$(basename "$CLOUDINIT_TEMPLATE" .yaml)
    fi

    local selected_template
    selected_template=$(ui_menu --default "$default_template" "Cloud-Init Template" "Choose a cloud-init template:" "${templates[@]}")
    [[ $? -ne 0 ]] && return 1

    if [[ "$selected_template" != "default" ]]; then
        local template_file="$CLOUDINIT_TEMPLATE_DIR/${selected_template}.yaml"
        if [[ -f "$template_file" ]]; then
            # Preview template
            if ui_confirm "Template Preview" "Template: $selected_template\n\n$(head -20 "$template_file")"; then
                CLOUDINIT_TEMPLATE="$template_file"
                return 0
            fi
        fi
    fi

    CLOUDINIT_TEMPLATE=""
    return 0
}

# User configuration
configure_user() {
    while true; do
        # Username
        local temp_username
        temp_username=$(ui_input "User Configuration" "Enter username for the VM:" "$USERNAME")
        local dialog_exit_code=$?

        # Only update USERNAME if user didn't cancel
        if [ $dialog_exit_code -ne 0 ]; then
            return 1
        fi

        if [[ -z "$temp_username" ]]; then
            ui_msg "" "Error: Username cannot be empty. Please try again."
            continue
        fi

        USERNAME="$temp_username"
        break
    done

    # Password configuration - pre-select based on whether password is already loaded
    local password_default="--default-no"
    if [[ -n "$PASSWORD_HASH" ]]; then
        password_default=""
    fi

    local password_status="Not configured"
    if [[ -n "$PASSWORD_HASH" ]]; then
        # Check if it's the default placeholder password
        if [[ "$PASSWORD_HASH" == "$DEFAULT_PASSWORD_HASH" ]]; then
            password_status="Not configured (using placeholder)"
        else
            password_status="Configured (loaded from config)"
        fi
    fi

    if ui_confirm $password_default "User Configuration" "Do you want to set up password authentication?\n\nCurrent: $password_status"; then

        # Pre-select menu option based on current state
        # If PASSWORD_HASH is empty (new VM), default to option 1 (Enter plain password)
        # If PASSWORD_HASH is the default placeholder, default to option 1 (Enter plain password)
        # If PASSWORD_HASH is populated with real hash (loaded from template), default to option 4 (Keep current)
        local default_password_choice="1"
        if [[ -n "$PASSWORD_HASH" ]] && [[ "$PASSWORD_HASH" != "$DEFAULT_PASSWORD_HASH" ]]; then
            default_password_choice="4"
        fi

        while true; do
            # Check if user wants to enter password or hash
            choice=$(ui_menu --default "$default_password_choice" "Password Setup" "Choose password method:\n\nCurrent: $password_status" 1 "Enter plain password (will be hashed)" 2 "Enter pre-computed hash" 3 "Skip password setup" 4 "Keep current password (if loaded)")
            [[ $? -ne 0 ]] && return 1

            case $choice in
                1)
                    # Get plain password and hash it
                    password=$(ui_password "Password Setup" "Enter password:")
                    local dialog_exit_code=$?
                    rm -f "$temp_file"
                    [[ $dialog_exit_code -ne 0 ]] && continue

                    if [[ -z "$password" ]]; then
                        ui_msg "" "Error: Password cannot be empty. Please try again."
                        continue
                    fi

                    if command -v mkpasswd &> /dev/null; then
                        PASSWORD_HASH=$(echo "$password" | mkpasswd -m sha-512 -s)
                        if [[ $? -ne 0 ]]; then
                            ui_msg "" "Error: Failed to hash password. Please try again."
                            continue
                        fi
                        break
                    else
                        ui_msg "" "Error: mkpasswd not found. Please install 'whois' package or enter hash manually."
                        continue
                    fi
                    ;;
                2)
                    # Never pass the stored hash as the field default: dialog, whiptail and gum
                    # all put that argument on screen and in process argv.
                    local existing_hash="$PASSWORD_HASH"
                    local hash_input_default=""
                    local entered_hash=""
                    if [[ -n "$existing_hash" ]] && [[ "$existing_hash" != "$DEFAULT_PASSWORD_HASH" ]]; then
                        hash_input_default="(unchanged)"
                    fi
                    entered_hash=$(ui_input "Password Setup" "Enter password hash (e.g., from mkpasswd -m sha-512):" "$hash_input_default")
                    local dialog_exit_code=$?
                    rm -f "$temp_file"
                    [[ $dialog_exit_code -ne 0 ]] && continue

                    if [[ -z "$entered_hash" ]] || [[ "$entered_hash" == "(unchanged)" ]]; then
                        if [[ -n "$existing_hash" ]] && [[ "$existing_hash" != "$DEFAULT_PASSWORD_HASH" ]]; then
                            PASSWORD_HASH="$existing_hash"
                            break
                        fi
                        ui_msg "" "Error: Password hash cannot be empty. Please try again."
                        continue
                    fi

                    if ! validate_password_hash "$entered_hash"; then
                        ui_msg "" "Error: Password hash format is invalid.\n\n Expected format: \$6\$salt\$hash (SHA-512)\nQuotes and whitespace are not allowed."
                        continue
                    fi
                    PASSWORD_HASH="$entered_hash"
                    break
                    ;;
                3)
                    PASSWORD_HASH=""
                    break
                    ;;
                4)
                    # Keep current password - just break
                    if [[ -z "$PASSWORD_HASH" ]]; then
                        ui_msg "" "No password currently loaded. Please choose another option."
                        continue
                    fi
                    break
                    ;;
            esac
        done
    else
        # User chose not to set up password - only clear if not already set
        if [[ -z "$PASSWORD_HASH" ]]; then
            PASSWORD_HASH=""
        fi
    fi

    # SSH key configuration - discard any invalid value before displaying defaults
    if [[ -n "$SSH_KEY" ]] && ! validate_ssh_public_key "$SSH_KEY"; then
        warn_log "Discarding invalid SSH_KEY before SSH key setup (not a public key)"
        SSH_KEY=""
    fi

    # Pre-select based on whether SSH key is already loaded
    local ssh_key_default="--default-no"
    if [[ -n "$SSH_KEY" ]]; then
        ssh_key_default=""
    fi

    local ssh_key_status="Not configured"
    if [[ -n "$SSH_KEY" ]]; then
        # Show first 50 characters of SSH key
        ssh_key_status="Configured (${SSH_KEY:0:50}...)"
    fi

    if ui_confirm $ssh_key_default "User Configuration" "Do you want to configure SSH key authentication?\n\nCurrent: $ssh_key_status"; then

        # Pre-select menu option based on current state
        local default_ssh_choice="3"
        if [[ -n "$SSH_KEY" ]]; then
            default_ssh_choice="1"
        fi

        while true; do
            choice=$(ui_menu --default "$default_ssh_choice" "SSH Key Setup" "Choose SSH key method:\n\nCurrent: $ssh_key_status" 1 "Enter SSH public key manually" 2 "Load from file" 3 "Skip SSH key setup")
            [[ $? -ne 0 ]] && return 1

            case $choice in
                1)
                    local entered_key
                    entered_key=$(ui_input "SSH Key Setup" "Enter SSH public key:" "$SSH_KEY")
                    local dialog_exit_code=$?
                    rm -f "$temp_file"
                    [[ $dialog_exit_code -ne 0 ]] && continue

                    if [[ -n "$entered_key" ]] && ! validate_ssh_public_key "$entered_key"; then
                        ui_msg "Invalid SSH Key" "The entered value is not a public key. Please try again."
                        continue
                    fi
                    SSH_KEY="${entered_key%$'\n'}"
                    SSH_KEY="${SSH_KEY%$'\r'}"
                    break
                    ;;
                2)
                    local keyfile ssh_key_raw
                    keyfile=$(ui_file "SSH Key Setup" "$HOME/.ssh/")
                    [[ $? -ne 0 ]] && continue

                    if [[ -f "$keyfile" ]]; then
                        if ! ssh_key_raw=$(cat "$keyfile" 2>/dev/null && printf x); then
                            ui_msg "" "Error: Could not read file: $keyfile. Please try again."
                            continue
                        fi
                        ssh_key_raw="${ssh_key_raw%x}"
                        if ! validate_ssh_public_key "$ssh_key_raw"; then
                            error_log "SSH key file is not a public key: $keyfile"
                            ui_msg "Invalid SSH Key" \
                                "File is not a public key: $keyfile\n\nPlease select a public key file (e.g. *.pub)."
                            continue
                        fi
                        SSH_KEY="${ssh_key_raw%$'\n'}"
                        SSH_KEY="${SSH_KEY%$'\r'}"
                        break
                    else
                        ui_msg "" "Error: File not found: $keyfile. Please try again."
                        continue
                    fi
                    ;;
                3)
                    SSH_KEY=""
                    break
                    ;;
            esac
        done
    else
        SSH_KEY=""
    fi

    # Validate that at least one authentication method is configured
    if [[ -z "$PASSWORD_HASH" ]] && [[ -z "$SSH_KEY" ]]; then
        ui_msg "Warning" "No authentication method configured!\nYou may not be able to log into the VM.\n\nConsider configuring either a password or SSH key."
    fi

    # Cloud-init template selection - pre-select based on whether template is loaded
    local cloudinit_default="--default-no"
    if [[ -n "$CLOUDINIT_TEMPLATE" ]]; then
        cloudinit_default=""
    fi

    local cloudinit_status="Not configured"
    if [[ -n "$CLOUDINIT_TEMPLATE" ]]; then
        local template_name=$(basename "$CLOUDINIT_TEMPLATE" .yaml)
        cloudinit_status="Template: $template_name"
    fi

    if ui_confirm $cloudinit_default "Cloud-Init Templates" "Would you like to use a pre-configured cloud-init template?\n\nTemplates include pre-installed software for specific use cases.\n\nCurrent: $cloudinit_status"; then
        select_cloudinit_template
    else
        # User chose not to use template - only clear if not already set
        if [[ -z "$CLOUDINIT_TEMPLATE" ]]; then
            CLOUDINIT_TEMPLATE=""
        fi
    fi

    return 0
}

# Auto-start configuration
configure_autostart() {
    local choice
    local default_item="1"

    # Set default based on current value
    if [ "$AUTO_START_VM" = "true" ]; then
        default_item="1"
    elif [ "$AUTO_START_VM" = "false" ]; then
        default_item="2"
    fi

    choice=$(ui_menu --default "$default_item" "VM Auto-Start Configuration" "Should the VM be automatically started after creation?\n\nThis setting controls whether the VM will boot immediately after being created." 1 "Yes - Auto-start VM after creation" 2 "No - Leave VM stopped after creation")

    local exit_code=$?
    if [ $exit_code -ne 0 ]; then
        return 1
    fi

    case $choice in
        1)
            AUTO_START_VM="true"
            debug_log "Auto-start enabled: VM will start after creation"
            ;;
        2)
            AUTO_START_VM="false"
            debug_log "Auto-start disabled: VM will remain stopped after creation"
            ;;
    esac

    return 0
}

# Advanced configuration
configure_advanced() {
    # Package URL
    PACKAGES_URL=$(ui_input "Advanced Configuration" "Enter package repository URL (leave empty for default):" "$PACKAGES_URL")
    local dialog_exit_code=$?
    rm -f "$temp_file"
    [[ $dialog_exit_code -ne 0 ]] && return 1

    return 0
}

# Enhanced review and confirm configuration with better navigation
review_configuration() {
    push_navigation_history "review_config"

    while true; do
        local config_text="🔍 VM Configuration Review - Step 7/7



📋 VM Configuration Review:

Basic Settings:
  VM ID: $VMID
  VM Name: $VMNAME
  Architecture: $ARCH

Hardware:
  RAM: ${RAM}MB
  CPU Cores: $CPUCORES
  Additional Disk Size: ${DISK_SIZE}GB

Network:
  Bridge: $BRIDGE"

        if [[ -n "$VMMAC" ]]; then
            config_text="$config_text
  MAC Address: $VMMAC"
        else
            config_text="$config_text
  MAC Address: Random"
        fi

        config_text="$config_text

Storage:
  Storage Device: $STORAGE
  Cloud Image: $VMCLOUDINITURL
  Force Download: $FORCE_DOWNLOAD

User Account:
  Username: $USERNAME"

        if [[ -n "$PASSWORD_HASH" ]]; then
            config_text="$config_text
  Password: Configured"
        else
            config_text="$config_text
  Password: Not configured"
        fi

        if [[ -n "$SSH_KEY" ]]; then
            config_text="$config_text
  SSH Key: Configured"
        else
            config_text="$config_text
  SSH Key: Not configured"
        fi

        if [[ -n "$PACKAGES_URL" ]]; then
            config_text="$config_text

Advanced:
  Package URL: $PACKAGES_URL"
        fi

        # Add auto-start configuration to review
        config_text="$config_text

VM Startup:
  Auto-start after creation: "
        if [[ "$AUTO_START_VM" = "true" ]]; then
            config_text="${config_text}Yes"
        else
            config_text="${config_text}No"
        fi

        # Show configuration with enhanced navigation options
        local choice
        choice=$(ui_menu "Configuration Review - Final Step" "$config_text\n\nChoose an action:\n\nNavigation: ESC to go back, or select an option" 1 "🚀 Create VM with this configuration" 2 "📝 Modify Basic Settings (Step 1)" 3 "🖥️  Modify Hardware Settings (Step 2)" 4 "🌐 Modify Network Settings (Step 3)" 5 "💾 Modify Storage Settings (Step 4)" 6 "👤 Modify User Settings (Step 5)" 7 "⚙️  Modify Advanced Settings (Step 6)" 8 "▶️  Modify Auto-Start Settings (Step 7)" 9 "💾 Save Configuration" 10 "📋 Save as Template" 11 "$NAV_BACK" 12 "$NAV_MAIN_MENU" 13 "$NAV_EXIT")

        local exit_code=$?
        if [ $exit_code -ne 0 ]; then
            pop_navigation_history
            return 1
        fi

        case $choice in
            1)
                pop_navigation_history
                return 0  # Proceed with VM creation
                ;;
            2|3|4|5|6|7|8)
                # Return the step number to go back to (mktemp, never a fixed /tmp path)
                WIZARD_NAV_FILE=$(mktemp)
                echo "$choice" > "$WIZARD_NAV_FILE"
                pop_navigation_history
                return 1
                ;;
            9)
                save_config
                continue
                ;;
            10)
                # Save as template
                local template_name
                template_name=$(ui_input "Save as Template" "Enter template name:")
                local dialog_exit_code=$?
                rm -f "$temp_file"

                if [ $dialog_exit_code -eq 0 ] && [ -n "$template_name" ]; then
                    save_as_template "$template_name"
                    ui_msg "Template Saved" "Configuration saved as template: $template_name\n\nYou can load this template from the main menu."
                fi
                continue
                ;;
            11) # Back
                pop_navigation_history
                return 1
                ;;
            12) # Main menu
                pop_navigation_history
                return 2
                ;;
            13) # Exit
                confirm_exit_with_save "Exit Wizard" "Exit the wizard completely?"
                local exit_choice=$?
                case $exit_choice in
                    0) exit 0 ;;        # Exit completely
                    1) continue ;;      # Stay in review
                    2)
                        pop_navigation_history
                        return 2        # Return to main menu
                        ;;
                esac
                ;;
            *) continue ;;
        esac
    done
}

# Navigation menu for wizard steps
show_navigation_menu() {
    local current_step="$1"
    local steps=(
        "1" "Basic VM Configuration"
        "2" "Hardware Configuration"
        "3" "Network Configuration"
        "4" "Storage Configuration"
        "5" "User Configuration"
        "6" "Advanced Configuration"
        "7" "Review & Create VM"
        "8" "Save Configuration"
        "9" "Main Menu"
    )
    local choice
    choice=$(ui_menu "Configuration Navigation - Current: $current_step" "Choose a configuration step:" "${steps[@]}")

    local exit_code=$?
    if [ $exit_code -ne 0 ]; then
        return 1
    fi

    echo "$choice"
    return 0
}

# Main wizard flow with navigation
run_wizard() {
    # Set default values ONLY if variables are not already set
    # This preserves values from previous wizard runs in the same session
    : ${VMCLOUDINITURL:="$DEFAULT_VMCLOUDINITURL"}
    : ${RAM:="$DEFAULT_RAM"}
    : ${CPUCORES:="$DEFAULT_CPUCORES"}
    : ${STORAGE:="$DEFAULT_STORAGE"}
    : ${DISK_SIZE:="$DEFAULT_DISK_SIZE"}
    : ${BRIDGE:="$DEFAULT_BRIDGE"}
    : ${ARCH:="$DEFAULT_ARCH"}
    : ${PACKAGES_URL:="$DEFAULT_PACKAGES_URL"}
    : ${USERNAME:="$DEFAULT_USERNAME"}
    : ${PASSWORD_HASH:="$DEFAULT_PASSWORD_HASH"}
    if [[ -n "$SSH_KEY" ]] && ! validate_ssh_public_key "$SSH_KEY"; then
        warn_log "Discarding invalid SSH_KEY (not a public key)"
        SSH_KEY=""
    fi
    : ${NETWORK_TYPE:="dhcp"}
    : ${CLOUDINIT_TEMPLATE:=""}
    : ${AUTO_START_VM:="$DEFAULT_AUTO_START_VM"}

    # Debug: Log current values
    debug_log "run_wizard() starting with values:"
    debug_log "  VMID=$VMID, VMNAME=$VMNAME"
    debug_log "  RAM=$RAM, CPUCORES=$CPUCORES"
    debug_log "  STORAGE=$STORAGE, DISK_SIZE=$DISK_SIZE"
    debug_log "  BRIDGE=$BRIDGE, NETWORK_TYPE=$NETWORK_TYPE"
    debug_log "  USERNAME=$USERNAME"
    debug_log "  CLOUDINIT_TEMPLATE=$CLOUDINIT_TEMPLATE"

    # Welcome screen
    if ! show_welcome; then
        return 1
    fi

    local current_step=1
    local max_completed_step=0

    while true; do
        case $current_step in
            1)
                if configure_basic_vm; then
                    max_completed_step=$((max_completed_step > 1 ? max_completed_step : 1))
                    current_step=2
                else
                    # User cancelled or error occurred
                    if ui_confirm "Navigation" "Go back to main menu?"; then
                        return 1
                    fi
                fi
                ;;
            2)
                if configure_hardware; then
                    max_completed_step=$((max_completed_step > 2 ? max_completed_step : 2))
                    current_step=3
                else
                    current_step=1
                fi
                ;;
            3)
                if configure_network; then
                    max_completed_step=$((max_completed_step > 3 ? max_completed_step : 3))
                    current_step=4
                else
                    current_step=2
                fi
                ;;
            4)
                if configure_storage; then
                    max_completed_step=$((max_completed_step > 4 ? max_completed_step : 4))
                    current_step=5
                else
                    current_step=3
                fi
                ;;
            5)
                if configure_user; then
                    max_completed_step=$((max_completed_step > 5 ? max_completed_step : 5))
                    current_step=6
                else
                    current_step=4
                fi
                ;;
            6)
                if configure_advanced; then
                    max_completed_step=$((max_completed_step > 6 ? max_completed_step : 6))
                    current_step=7
                else
                    current_step=5
                fi
                ;;
            7)
                if configure_autostart; then
                    max_completed_step=$((max_completed_step > 7 ? max_completed_step : 7))
                    current_step=8
                else
                    current_step=6
                fi
                ;;
            8)
                local review_result
                review_configuration
                review_result=$?

                if [ $review_result -eq 0 ]; then
                    # User confirmed, proceed to VM creation
                    return 0
                elif [ $review_result -eq 2 ]; then
                    # User selected "Main Menu" - exit wizard and return to main menu
                    return 1
                else
                    # User cancelled or selected a specific section to modify
                    # Check if user selected a specific section to modify
                    if [[ -n "${WIZARD_NAV_FILE:-}" && -f "$WIZARD_NAV_FILE" ]]; then
                        local nav_choice
                        nav_choice=$(cat "$WIZARD_NAV_FILE")
                        rm -f "$WIZARD_NAV_FILE"
                        unset WIZARD_NAV_FILE
                        case $nav_choice in
                            2) current_step=1 ;;  # Basic settings
                            3) current_step=2 ;;  # Hardware
                            4) current_step=3 ;;  # Network (menu tag 4)
                            5) current_step=4 ;;  # Storage (menu tag 5)
                            6) current_step=5 ;;  # User
                            7) current_step=6 ;;  # Advanced
                            8) current_step=7 ;;  # Auto-start
                            *) current_step=7 ;;
                        esac
                    else
                        # User cancelled review - go back to previous step
                        current_step=7
                    fi
                fi
                ;;
            9)
                save_config
                current_step=8
                ;;
            *)
                current_step=1
                ;;
        esac
    done
}

# Delete VM wizard - Interactive deletion from within the wizard
# This function provides a dialog-based interface for deleting VMs
# Usage: delete_vm_wizard <vmid> <node>
delete_vm_wizard() {
    local vmid="$1"
    local vm_node="${2:-$PROXMOX_NODE}"

    debug_log "delete_vm_wizard: Starting deletion wizard for VM $vmid on node $vm_node"

    # Get VM details
    local vm_name=$(get_vm_name "$vmid")
    if [ -z "$vm_name" ]; then
        vm_name="Unknown"
    fi

    # Show warning dialog with VM details
    local warning_msg="⚠️  WARNING: This action cannot be undone!\n\n"
    warning_msg+="VM Details:\n"
    warning_msg+="  • VM ID: $vmid\n"
    warning_msg+="  • VM Name: $vm_name\n"
    warning_msg+="  • Node: $vm_node\n\n"
    warning_msg+="All data, disks, and configuration will be permanently deleted.\n\n"
    warning_msg+="Are you absolutely sure you want to delete this VM?"

    if ! ui_confirm --default-no "🗑️  Confirm VM Deletion" "$warning_msg"; then
        ui_msg "Deletion Cancelled" "VM deletion cancelled. No changes were made."
        return 0
    fi

    # Second confirmation - require typing CONFIRM
    local confirmation
    confirmation=$(ui_input "🗑️  Final Confirmation Required" "To proceed with deletion, type CONFIRM in all uppercase:\n\n(This is your last chance to cancel)")
    local dialog_exit_code=$?
    rm -f "$temp_file"

    if [ $dialog_exit_code -ne 0 ] || [ "$confirmation" != "CONFIRM" ]; then
        ui_msg "Deletion Cancelled" "VM deletion cancelled.\n\nYou must type exactly 'CONFIRM' (all uppercase) to proceed.\nYou typed: '$confirmation'"
        return 0
    fi

    # Confirmed - proceed with deletion
    debug_log "delete_vm_wizard: User confirmed deletion of VM $vmid"

    # Show progress dialog during deletion
    (
        echo "10"
        echo "# Preparing to delete VM $vmid..."
        sleep 1

        echo "30"
        echo "# Stopping VM if running..."
        sleep 1

        echo "50"
        echo "# Removing VM configuration and disks..."

        # Call the delete_vm function
        if delete_vm "$vmid" >/dev/null 2>&1; then
            echo "90"
            echo "# Verifying deletion..."
            sleep 1
            echo "100"
            echo "# Deletion complete!"
            sleep 1
        else
            echo "100"
            echo "# Deletion encountered issues..."
            sleep 1
        fi
    ) | ui_gauge "Deleting VM $vmid"

    # Check if deletion was successful
    local deletion_result=0
    check_vm_exists "$vmid"
    deletion_result=$?

    if [ $deletion_result -eq 1 ]; then
        # VM does not exist - deletion successful
        ui_msg "✅ Deletion Successful" "VM $vmid ($vm_name) has been successfully deleted!\n\nAll data, disks, and configuration have been removed."
        return 0
    else
        # VM still exists or cannot determine - deletion may have failed
        local delete_status_msg="VM deletion completed, but verification is inconclusive.\n\n"
        delete_status_msg+="Please check the VM status manually:\n"
        delete_status_msg+="  • Web interface: Check if VM $vmid still exists\n\n"
        delete_status_msg+="If the VM still exists, you may need to delete it manually."
        ui_msg "⚠️  Deletion Status" "$delete_status_msg"
        return 1
    fi
}

# Interactive node selection for multi-node clusters
# Now supports architecture filtering based on selected VM architecture
select_target_node_interactive() {
    local nodes_response="$1"
    local filter_arch="${2:-}"  # Optional: filter by architecture (amd64, arm64)
    local nodes=()
    local incompatible_nodes=()

    while IFS= read -r node_info; do
        [ -z "$node_info" ] && continue
        local node=$(echo "$node_info" | jq -r '.node' 2>/dev/null)
        local status=$(echo "$node_info" | jq -r '.status' 2>/dev/null)
        local online=$(echo "$node_info" | jq -r '.online' 2>/dev/null)

        if [ "$status" = "online" ]; then
            # Detect node architecture
            local node_arch=$(detect_node_architecture "$node")
            debug_log "Node $node architecture: $node_arch"

            # Compatibility probe is read-only: a node that answers GET /nodes/$node/status with valid
            # JSON is considered able to host VMs. (Phase 1 review M1: the old probe really created and
            # deleted VM 999999 as root on every online node - in local mode once pvesh writes worked,
            # and in remote/token mode all along, where the async DELETE could also race the create lock.)
            debug_log "Testing VM creation compatibility on node $node"
            local is_compatible=false
            local test_response
            if test_response=$(proxmox_api_call "GET" "/nodes/$node/status" 2>/dev/null) \
                && echo "$test_response" | jq . >/dev/null 2>&1; then
                is_compatible=true
            fi

            if [ "$is_compatible" = true ]; then
                local cpu_pct=$(echo "$node_info" | jq -r '(.cpu * 100) | floor' 2>/dev/null)
                local mem_used=$(echo "$node_info" | jq -r '(.mem / 1024 / 1024 / 1024) | floor' 2>/dev/null)
                local mem_total=$(echo "$node_info" | jq -r '(.maxmem / 1024 / 1024 / 1024) | floor' 2>/dev/null)

                # Check if node architecture matches filter (if specified)
                local arch_match=true
                local arch_warning=""

                if [ -n "$filter_arch" ] && [ "$filter_arch" != "custom" ]; then
                    # Architecture filtering rules:
                    # 1. amd64 VM -> only amd64 nodes (block unknown and arm64)
                    # 2. arm64 VM -> arm64 nodes or unknown nodes (block amd64)
                    # 3. unknown nodes are likely PXVIRT (ARM-based port versions)

                    if [ "$filter_arch" = "amd64" ]; then
                        # AMD64 VMs can only run on AMD64 nodes
                        if [ "$node_arch" != "amd64" ]; then
                            arch_match=false
                        fi
                    elif [ "$filter_arch" = "arm64" ]; then
                        # ARM64 VMs can run on ARM64 or unknown nodes (likely PXVIRT)
                        if [ "$node_arch" = "amd64" ]; then
                            arch_match=false
                        elif [ "$node_arch" = "unknown" ]; then
                            # Allow but add warning
                            arch_warning=" ⚠️  (likely PXVIRT)"
                        fi
                    fi
                fi

                if [ "$arch_match" = true ]; then
                    # Compatible and matches architecture
                    if [ -n "$arch_warning" ]; then
                        # Selectable but with warning (e.g., unknown arch for ARM64)
                        nodes+=("$node" "✅ ($node_arch)$arch_warning - CPU: ${cpu_pct}%, RAM: ${mem_used}GB/${mem_total}GB")
                    else
                        # Fully compatible
                        nodes+=("$node" "✅ ($node_arch) CPU: ${cpu_pct}%, RAM: ${mem_used}GB/${mem_total}GB")
                    fi
                    debug_log "Node $node is compatible for VM creation (arch: $node_arch)"
                else
                    # Show but mark as incompatible due to architecture mismatch
                    nodes+=("$node" "❌ ($node_arch) Incompatible architecture - CPU: ${cpu_pct}%, RAM: ${mem_used}GB/${mem_total}GB")
                    incompatible_nodes+=("$node")
                    debug_log "Node $node has incompatible architecture: $node_arch (need: $filter_arch)"
                fi
            else
                incompatible_nodes+=("$node")
                debug_log "Node $node is incompatible for VM creation (likely ARM/port version)"
            fi
        fi
    done <<< "$(echo "$nodes_response" | jq -c '.data[]' 2>/dev/null)"

    if [ ${#nodes[@]} -eq 0 ]; then
        echo "ERROR: No online nodes available"
        return 1
    fi

    # Sort nodes alphabetically by node name
    # Create a temporary array to hold node pairs for sorting
    local sorted_nodes=()
    local temp_nodes=()

    # Extract node names and their descriptions into a temporary array
    for ((i=0; i<${#nodes[@]}; i+=2)); do
        temp_nodes+=("${nodes[i]}|${nodes[i+1]}")
    done

    # Sort the temporary array alphabetically
    IFS=$'\n' sorted_temp=($(sort <<<"${temp_nodes[*]}"))
    unset IFS

    # Rebuild the nodes array from sorted data
    for item in "${sorted_temp[@]}"; do
        sorted_nodes+=("${item%%|*}")  # Node name
        sorted_nodes+=("${item#*|}")   # Description
    done

    # Prepare dialog message
    local dialog_msg="Choose the node where the VM will be created:"
    if [ -n "$filter_arch" ]; then
        dialog_msg+="\n\nFiltering for architecture: $filter_arch"

        if [ "$filter_arch" = "arm64" ]; then
            dialog_msg+="\n\nNote: Unknown arch nodes (likely PXVIRT) are allowed for ARM64 VMs"
        fi
    fi
    if [ ${#incompatible_nodes[@]} -gt 0 ]; then
        dialog_msg+="\n\n✅ = Compatible and selectable"
        dialog_msg+="\n❌ = Incompatible architecture (cannot be selected)"
    fi

    # Loop until user selects a compatible node or cancels
    while true; do
        local selected_node=""

        # Capture node selection
        selected_node=$(ui_menu "Select Target Node for VM Creation" "$dialog_msg" "${sorted_nodes[@]}")

        local dialog_exit_code=$?

        # User cancelled
        if [ $dialog_exit_code -ne 0 ]; then
            debug_log "Node selection cancelled by user"
            return 1
        fi

        # Check if selection is empty
        if [ -z "$selected_node" ]; then
            debug_log "Empty node selection, treating as cancel"
            return 1
        fi

        # Strip any potential escape sequences or control characters
        selected_node=$(echo "$selected_node" | tr -cd '[:alnum:]._-')

        # Check if selected node is in incompatible list
        local is_incompatible=false
        for incomp_node in "${incompatible_nodes[@]}"; do
            if [ "$selected_node" = "$incomp_node" ]; then
                is_incompatible=true
                break
            fi
        done

        if [ "$is_incompatible" = true ]; then
            # Show generic error without node name
            local arch_msg="the VM architecture"
            if [ -n "$filter_arch" ]; then
                arch_msg="$filter_arch architecture"
            fi

            debug_log "User selected incompatible node: $selected_node"

            # Show error dialog
            ui_msg "Incompatible Architecture" "The selected node has an incompatible architecture.\n\nPlease select a node marked with ✅ that matches $arch_msg."

            # Wait a moment for dialog to fully close and terminal to reset
            sleep 0.1

            # Explicitly clear the selection variable
            unset selected_node
            selected_node=""

            # Continue to next iteration
            continue
        fi

        # Valid selection - verify it's clean
        if [ -n "$selected_node" ]; then
            debug_log "User selected compatible node: $selected_node"
            echo "$selected_node"
            return 0
        else
            debug_log "Selected node became empty after validation"
            return 1
        fi
    done
}

# Select or confirm cloud image (with template support)
# This function checks if an image is already selected (from template) and offers to keep or change it
select_or_confirm_cloud_image() {
    debug_log "select_or_confirm_cloud_image() called - VMCLOUDINITURL=${VMCLOUDINITURL:-not set}"

    # Check if we already have a cloud image URL (from template or previous selection)
    if [ -n "$VMCLOUDINITURL" ]; then
        debug_log "Cloud image URL already set from template: $VMCLOUDINITURL"

        # Extract image name from URL for display
        local image_name=$(basename "$VMCLOUDINITURL")
        local image_display="$image_name"

        # Try to get more details from catalog if this is a known image
        if [ -n "$SELECTED_IMAGE_NAME" ]; then
            image_display="$SELECTED_IMAGE_NAME ($image_name)"
        fi

        # Show current selection and offer to keep or change
        local msg="Cloud image is already configured from template:\n\n"
        msg+="Image: $image_display\n"
        msg+="URL: $VMCLOUDINITURL\n\n"
        msg+="Do you want to keep this image or select a different one?"

        if ui_confirm --yes "Keep current image" --no "Select different image" "Cloud Image Selection" "$msg"; then
            # User wants to keep the current image
            debug_log "User chose to keep template cloud image: $VMCLOUDINITURL"
            return 0
        else
            # User wants to select a different image
            debug_log "User chose to select a different cloud image"
            # Clear current selection
            VMCLOUDINITURL=""
            VMCLOUDINITIMAGE=""
            SELECTED_IMAGE_ID=""
            SELECTED_IMAGE_NAME=""
            SELECTED_IMAGE_OS=""
            SELECTED_IMAGE_VERSION=""
            SELECTED_IMAGE_ARCH=""
            SELECTED_IMAGE_CHECKSUM=""
            SELECTED_IMAGE_DESCRIPTION=""
        fi
    fi

    # No image selected or user wants to change - show selection menu
    debug_log "Showing cloud image selection menu"
    if ! select_image_method; then
        return 1
    fi

    # Verify we have a URL after selection
    if [ -z "$VMCLOUDINITURL" ]; then
        ui_msg "" "Error: No image selected. Please try again."
        return 1
    fi

    debug_log "Cloud image selected: $VMCLOUDINITURL"
    return 0
}

# Select image selection method (catalog, custom URL, or cached)
select_image_method() {
    local choice

    choice=$(ui_menu "Cloud Image Selection" "How would you like to select a cloud image?" 1 "📚 Browse image catalog (recommended)" 2 "🔗 Enter custom URL" 3 "💾 Use previously downloaded image" 4 "🔙 Back")

    local exit_code=$?
    if [ $exit_code -ne 0 ]; then
        return 1
    fi

    case $choice in
        1)
            IMAGE_SELECTION_METHOD="catalog"
            browse_image_catalog
            return $?
            ;;
        2)
            IMAGE_SELECTION_METHOD="custom"
            enter_custom_image_url
            return $?
            ;;
        3)
            IMAGE_SELECTION_METHOD="cached"
            ui_msg "Feature Coming Soon" "Cached image selection will be available in a future update.\n\nFor now, please use the catalog or enter a custom URL."
            select_image_method  # Return to menu
            return $?
            ;;
        4)
            return 1
            ;;
    esac
}

# Enter custom image URL (existing behavior)
enter_custom_image_url() {
    while true; do
        VMCLOUDINITURL=$(ui_input "Custom Cloud Image URL" "Enter cloud image URL:" "$VMCLOUDINITURL")
        local dialog_exit_code=$?
        rm -f "$temp_file"
        [[ $dialog_exit_code -ne 0 ]] && return 1

        if [[ -z "$VMCLOUDINITURL" ]]; then
            ui_msg "" "Error: Cloud image URL cannot be empty. Please try again."
            continue
        fi

        # Basic URL validation
        if ! [[ "$VMCLOUDINITURL" =~ ^https?:// ]]; then
            if ! ui_confirm "URL Warning" "URL doesn't start with http:// or https://. Continue anyway?"; then
                continue
            fi
        fi

        # Clear image catalog selection since using custom URL
        SELECTED_IMAGE_ID=""
        SELECTED_IMAGE_NAME="Custom URL"

        debug_log "Custom URL selected: $VMCLOUDINITURL"
        return 0
    done
}

# Browse and select from image catalog
browse_image_catalog() {
    # Load catalog with architecture filter (if VM arch is set)
    local filter_arch="${ARCH:-}"

    debug_log "Browsing image catalog with arch filter: ${filter_arch:-none}"

    # Load images from catalog
    filter_images_by_criteria "$filter_arch" ""

    if [ ${#IMAGE_CATALOG_IDS[@]} -eq 0 ]; then
        ui_msg "No Images Found" "No images found matching your criteria.\n\nArchitecture: ${filter_arch:-any}\n\nPlease add custom images or use a custom URL."
        return 1
    fi

    # Build menu items for dialog
    local menu_items=()
    for image_id in "${IMAGE_CATALOG_IDS[@]}"; do
        local name="${IMAGE_CATALOG_DATA[${image_id}_name]}"
        local arch="${IMAGE_CATALOG_DATA[${image_id}_arch]}"
        local os="${IMAGE_CATALOG_DATA[${image_id}_os_family]}"

        # Add icon based on OS family
        local icon="📦"
        case "$os" in
            ubuntu) icon="🟠" ;;
            debian) icon="🔴" ;;
            rocky|alma|centos|rhel) icon="🟢" ;;
            fedora) icon="🔵" ;;
            alpine) icon="⚪" ;;
            opensuse|suse) icon="🦎" ;;
            arch|archlinux) icon="🏹" ;;
            amazon|amazonlinux) icon="📦" ;;
        esac

        menu_items+=("$image_id" "$icon $name [$arch]")
    done

    # Add options for custom image and back
    menu_items+=("" "")  # Separator
    menu_items+=("custom" "➕ Add custom image to catalog")
    menu_items+=("back" "🔙 Back to selection method")

    # Show selection dialog
    local selected_id
    selected_id=$(ui_menu "Select Cloud Image (${#IMAGE_CATALOG_IDS[@]} available)" "Choose an image${filter_arch:+ (filtered by: $filter_arch)}:" "${menu_items[@]}")

    local exit_code=$?
    if [ $exit_code -ne 0 ]; then
        return 1
    fi

    case $selected_id in
        "custom")
            add_custom_image
            return $?
            ;;
        "back")
            return 1
            ;;
        "")
            # Empty selection (separator), show catalog again
            browse_image_catalog
            return $?
            ;;
        *)
            # Show image details and confirm
            show_image_details "$selected_id"
            return $?
            ;;
    esac
}

# Show detailed information about an image and confirm selection
show_image_details() {
    local image_id="$1"

    # Get image data from catalog
    local name="${IMAGE_CATALOG_DATA[${image_id}_name]}"
    local os_family="${IMAGE_CATALOG_DATA[${image_id}_os_family]}"
    local version="${IMAGE_CATALOG_DATA[${image_id}_version]}"
    local arch="${IMAGE_CATALOG_DATA[${image_id}_arch]}"
    local url="${IMAGE_CATALOG_DATA[${image_id}_url]}"
    local description="${IMAGE_CATALOG_DATA[${image_id}_description]}"
    local checksum="${IMAGE_CATALOG_DATA[${image_id}_checksum]}"

    # Check architecture compatibility
    local compat_status="✓ Compatible"
    local compat_color=""
    if [ -n "$ARCH" ] && [ "$arch" != "$ARCH" ] && [ "$ARCH" != "custom" ]; then
        compat_status="⚠️  Warning: Image arch ($arch) differs from VM arch ($ARCH)"
        compat_color="\n\nThis may cause issues during VM creation."
    fi

    # Build details message
    local details="Image Details:\n\n"
    details+="Name:         $name\n"
    details+="OS Family:    $os_family\n"
    details+="Version:      $version\n"
    details+="Architecture: $arch\n"
    details+="Description:  $description\n\n"
    details+="Download URL:\n$(echo "$url" | fold -w 70 -s)\n\n"
    details+="Checksum:     $checksum\n\n"
    details+="Compatibility:\n$compat_status$compat_color\n\n"
    details+="Select this image?"

    if ui_confirm "Image Details: $name" "$details"; then
        # User confirmed selection
        if get_image_by_id "$image_id"; then
            debug_log "Image selected from catalog: $SELECTED_IMAGE_NAME (ID: $image_id)"
            return 0
        else
            ui_msg "" "Error: Failed to load image data."
            browse_image_catalog
            return $?
        fi
    else
        # User cancelled, go back to catalog
        browse_image_catalog
        return $?
    fi
}

# Add a custom image to the catalog
add_custom_image() {
    local image_id name os_family version arch url description

    # Get image ID
    image_id=$(ui_input "Add Custom Image - Step 1/7" "Enter a unique image ID (lowercase, alphanumeric, hyphens):\n\nExample: custom-myimage-amd64" "custom-")
    [ $? -ne 0 ] && return 1

    # Validate ID format
    if ! [[ "$image_id" =~ ^[a-z0-9-]+$ ]]; then
        ui_msg "" "Invalid image ID. Use only lowercase letters, numbers, and hyphens."
        add_custom_image  # Retry
        return $?
    fi

    # Check if ID already exists in either catalog
    if grep -q "^${image_id}|" "$IMAGE_CATALOG_FILE" 2>/dev/null || \
       grep -q "^${image_id}|" "$CUSTOM_IMAGES_FILE" 2>/dev/null; then
        ui_msg "" "Image ID already exists. Please choose a different ID."
        add_custom_image  # Retry
        return $?
    fi

    # Get image name
    name=$(ui_input "Add Custom Image - Step 2/7" "Enter image display name:\n\nExample: Ubuntu 24.04 Hardened")
    [ $? -ne 0 ] && return 1

    # Get OS family
    os_family=$(ui_menu "Add Custom Image - Step 3/7" "Select OS family:" "ubuntu" "Ubuntu" "debian" "Debian" "rocky" "Rocky Linux" "alma" "AlmaLinux" "centos" "CentOS" "fedora" "Fedora" "opensuse" "openSUSE" "arch" "Arch Linux" "amazon" "Amazon Linux" "alpine" "Alpine Linux" "custom" "Other/Custom")
    [ $? -ne 0 ] && return 1

    # Get version
    version=$(ui_input "Add Custom Image - Step 4/7" "Enter OS version:\n\nExample: 24.04")
    [ $? -ne 0 ] && return 1

    # Get architecture
    arch=$(ui_menu "Add Custom Image - Step 5/7" "Select architecture:" "amd64" "AMD64/x86_64" "arm64" "ARM64/aarch64" "custom" "Other")
    [ $? -ne 0 ] && return 1

    # Get URL
    url=$(ui_input "Add Custom Image - Step 6/7" "Enter image download URL:\n\nMust start with http:// or https://")
    [ $? -ne 0 ] && return 1

    # Validate URL
    if ! [[ "$url" =~ ^https?:// ]]; then
        ui_msg "" "Invalid URL. Must start with http:// or https://"
        add_custom_image  # Retry
        return $?
    fi

    # Get description
    description=$(ui_input "Add Custom Image - Step 7/7" "Enter description:")
    [ $? -ne 0 ] && return 1

    # Confirm and save
    local confirm_msg="Add this custom image to your catalog?\n\n"
    confirm_msg+="ID:          $image_id\n"
    confirm_msg+="Name:        $name\n"
    confirm_msg+="OS:          $os_family $version\n"
    confirm_msg+="Arch:        $arch\n"
    confirm_msg+="URL:         $(echo "$url" | cut -c1-60)...\n"
    confirm_msg+="Description: $description"

    if ui_confirm "Confirm Custom Image" "$confirm_msg"; then
        # Append to custom images file
        echo "${image_id}|${name}|${os_family}|${version}|${arch}|${url}|auto|${description}" >> "$CUSTOM_IMAGES_FILE"

        ui_msg "" "✅ Custom image added successfully!\n\nYou can now select it from the catalog."

        # Reload catalog and select the new image
        filter_images_by_criteria "${ARCH:-}" ""
        if get_image_by_id "$image_id"; then
            debug_log "Custom image added and selected: $image_id"
            return 0
        else
            # If selection fails, return to catalog
            browse_image_catalog
            return $?
        fi
    else
        # User cancelled, return to catalog
        browse_image_catalog
        return $?
    fi
}

# Storage configuration
configure_storage() {
    push_navigation_history "storage_config"

    STORAGE="${STORAGE:-$DEFAULT_STORAGE}"

    while true; do
        # Storage device
        local input_storage
        input_storage=$(ui_input "Storage Configuration" "Enter storage device name:" "$STORAGE")
        local dialog_exit_code=$?

        # Only update STORAGE if user didn't cancel (exit_code == 0)
        if [ $dialog_exit_code -ne 0 ]; then
            pop_navigation_history
            return 1
        fi
        STORAGE="$input_storage"

        rm -f "$temp_file"

        if [[ -z "$STORAGE" ]]; then
            ui_msg "" "Error: Storage device name cannot be empty. Please try again."
            continue
        fi
        break
    done

    # Image selection with template support (auto-select from template or prompt for selection)
    if ! select_or_confirm_cloud_image; then
        pop_navigation_history
        return 1
    fi

    # Force download option - pre-select based on current value
    local force_download_default="--default-no"
    if [ "$FORCE_DOWNLOAD" = true ]; then
        force_download_default=""
    fi

    if ui_confirm $force_download_default "Storage Configuration" "Force download image even if it exists?\n\nCurrent: ${FORCE_DOWNLOAD:-false}"; then
        FORCE_DOWNLOAD=true
    else
        FORCE_DOWNLOAD=false
    fi

    pop_navigation_history
    return 0
}

