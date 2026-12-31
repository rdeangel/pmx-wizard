# Development Guidelines

This document provides guidelines for developing and maintaining PMX Wizard.

## 📋 Table of Contents

- [Getting Started](#getting-started)
- [Development Setup](#development-setup)
- [Coding Standards](#coding-standards)
- [Testing](#testing)
- [Documentation](#documentation)

---

## Getting Started

### Prerequisites

- Bash 4.0+
- Git
- Proxmox VE 8.3+ (for testing)
- Basic understanding of shell scripting
- Familiarity with cloud-init (helpful but not required)

### Clone Repository

```bash
git clone https://github.com/rdeangel/pmx-wizard.git
cd pmx-wizard
```

---

## Development Setup

### Install Dependencies

```bash
sudo apt-get update
sudo apt-get install -y dialog cloud-image-utils whois curl qemu-utils jq ovmf
```

### Configure Proxmox Connection

```bash
export PROXMOX_HOST="your-proxmox-host"
export PROXMOX_TOKEN_ID="user@realm!token-name"
export PROXMOX_TOKEN_SECRET="your-token-secret"
```

### Enable Debug Mode

```bash
export DEBUG=true
export DEBUG_FILE=true
```

---

## Coding Standards

### Shell Script Style

#### General Guidelines

- Use bash, not sh
- Use 4 spaces for indentation (no tabs)
- Maximum line length: 120 characters
- Use meaningful variable names
- Add comments for complex logic

#### Naming Conventions

```bash
# Variables: UPPERCASE for globals, lowercase for locals
GLOBAL_VARIABLE="value"
local local_variable="value"

# Functions: lowercase with underscores
function_name() {
    local param="$1"
    # function body
}

# Constants: UPPERCASE
readonly MAX_RETRIES=3
```

#### Function Structure

```bash
# Function documentation
# Description: What the function does
# Arguments:
#   $1 - First argument description
#   $2 - Second argument description
# Returns:
#   0 on success, 1 on failure
function_name() {
    local arg1="$1"
    local arg2="$2"
    
    # Validate arguments
    if [ -z "$arg1" ]; then
        error_log "Missing required argument"
        return 1
    fi
    
    # Function logic
    debug_log "Processing: $arg1"
    
    # Return value
    return 0
}
```

#### Error Handling

```bash
# Always check return codes
if ! some_command; then
    error_log "Command failed"
    return 1
fi

# Use set -e for critical sections
set -e
critical_operation
set +e

# Provide meaningful error messages
error_log "Failed to create VM: Invalid VM ID"
```

#### Logging

```bash
# Use appropriate log levels
debug_log "Detailed information for debugging"
info_log "General information"
warn_log "Warning message"
error_log "Error message"
```

### Code Organization

#### File Structure

```bash
#!/bin/bash

# Script header with description
# Author, version, etc.

# Global variables
GLOBAL_VAR="value"

# Helper functions
helper_function() {
    # ...
}

# Main functions
main_function() {
    # ...
}

# Main execution
main "$@"
```

#### Function Order

1. Debug and logging functions
2. Utility functions
3. Configuration functions
4. Core functionality functions
5. UI functions (dialog-based)
6. Main execution logic

---

## Testing

### Manual Testing

Before submitting changes:

1. **Syntax check:**
   ```bash
   for f in pmx-wizard.sh lib/*.sh build.sh; do bash -n "$f"; done
   ```

2. **Test wizard mode:**
   ```bash
   ./pmx-wizard.sh
   ```

3. **Test CLI mode:**
   ```bash
   ./pmx-wizard.sh --vmid 999 --vmname test-vm --debug
   ```

4. **Test your specific changes:**
   - Create test VMs
   - Verify expected behavior
   - Check for regressions

### Test Checklist

- [ ] Syntax is valid
- [ ] Wizard mode works
- [ ] CLI mode works
- [ ] No errors in debug logs
- [ ] Feature works as expected
- [ ] No regressions in existing features
- [ ] Documentation updated

### Test VMs

Use VM IDs 900-999 for testing to avoid conflicts:

```bash
./pmx-wizard.sh --vmid 999 --vmname test-vm --debug
```

Clean up test VMs:

```bash
./pmx-wizard.sh --delete-only --vmid 999
```

---

## Documentation

### Documentation Requirements

All contributions should include appropriate documentation:

#### Code Documentation

- Add comments for complex logic
- Document function parameters and return values
- Update inline help text if applicable

#### User Documentation

For new features, update:
- `docs/FEATURES/` - User-facing area pages (`cli.md` points at `docs/reference/CLI_ARGUMENTS.md`)
- `docs/reference/` - Reference documentation
- `README.md` - If it's a major feature
- `CHANGELOG.md` - Add entry for the change

### Documentation Style

- Use clear, concise language
- Include code examples
- Add screenshots for UI changes
- Use proper markdown formatting
- Test all code examples

---

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

---

## Questions?

For questions about development:
- Review existing documentation
- Check the [FAQ](docs/TROUBLESHOOTING/FAQ.md)
- Open an issue or discussion
