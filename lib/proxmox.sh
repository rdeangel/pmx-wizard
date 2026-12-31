# shellcheck shell=bash
# lib/proxmox.sh — API/SSH transport, auth, nodes, storage. Sourced by pmx-wizard.sh; not executable on its own.
# Detect Proxmox environment and available commands
detect_proxmox_environment() {
    debug_log "Starting Proxmox environment detection"

    # Check if running on Proxmox node
    if [ -f "/etc/pve/local/pve-ssl.pem" ] || [ -d "/etc/pve" ]; then
        IS_PROXMOX_NODE=true
        debug_log "Detected running on Proxmox VE node"
    else
        debug_log "Not running on Proxmox VE node"
    fi

    # Check for Proxmox commands
    if command -v qm &> /dev/null && command -v pct &> /dev/null && command -v pvesh &> /dev/null; then
        HAS_PVE_COMMANDS=true
        debug_log "Proxmox commands (qm, pct, pvesh) are available"
    else
        debug_log "Proxmox commands not available"
    fi

    # Auto-detect node name if on Proxmox node
    if [ "$IS_PROXMOX_NODE" = true ] && [ -z "$PROXMOX_NODE" ]; then
        PROXMOX_NODE=$(hostname)
        debug_log "Auto-detected node name: $PROXMOX_NODE"
    fi

    # If we have API authentication but no node name, try to auto-detect from API
    if [ -z "$PROXMOX_NODE" ] && [ -n "$AUTH_METHOD" ] && [ "$AUTH_METHOD" != "local" ]; then
        debug_log "Attempting to auto-detect node name via API"
        local nodes_response=$(proxmox_api_call "GET" "/nodes" 2>/dev/null || echo "")
        if [ -n "$nodes_response" ]; then
            # Try to match PROXMOX_HOST to a specific node first
            local target_node=""
            if [ -n "$PROXMOX_HOST" ]; then
                target_node=$(find_node_by_host "$PROXMOX_HOST" "$nodes_response")
            fi

            if [ -n "$target_node" ] && [ "$target_node" != "null" ]; then
                PROXMOX_NODE="$target_node"
                debug_log "Auto-detected node name matching PROXMOX_HOST: $PROXMOX_NODE"
            else
                # Fallback to first online node only if we can't match the host
                PROXMOX_NODE=$(echo "$nodes_response" | jq -r '.data[] | select(.status == "online") | .node' 2>/dev/null | head -1)
                if [ -n "$PROXMOX_NODE" ] && [ "$PROXMOX_NODE" != "null" ]; then
                    debug_log "Auto-detected first online node as fallback: $PROXMOX_NODE"
                    warn_log "Could not match PROXMOX_HOST to specific node, using first online node: $PROXMOX_NODE"
                fi
            fi
        fi
    fi

    verbose_log "Environment detection complete: IS_PROXMOX_NODE=$IS_PROXMOX_NODE, HAS_PVE_COMMANDS=$HAS_PVE_COMMANDS, PROXMOX_NODE=$PROXMOX_NODE, AUTH_METHOD=$AUTH_METHOD"
}

# Extract a one-line reason from a PVE error body: .message plus .errors (param: reason), else the raw text.
proxmox_api_error_text() {
    local body="$1"
    local text
    text=$(jq -r '[(.message // empty | rtrimstr("\n")),
        ((.errors // {}) | objects | to_entries[] | "\(.key): \(.value)")] | join("; ")' <<< "$body" 2>/dev/null)
    [ -n "$text" ] || text="${body:0:200}"
    echo "${text:-no response body}"
}

# Build a form-encoded DATA string for proxmox_api_call: proxmox_form KEY VALUE [KEY VALUE...]
# Every value is percent-encoded (jq @uri); a pair whose value is empty is skipped (optional parameters).
proxmox_form() {
    jq -rn '$ARGS.positional | [range(0; length; 2) as $i | select(.[$i + 1] != "")
        | "\(.[$i])=\(.[$i + 1] | @uri)"] | join("&")' --args "$@"
}

# Decode one form-encoded value ('+' -> space, %XX -> byte) for pvesh, which takes values literally.
# Same rule as REST server-side: only '%' + two hex digits is an escape, any other '%' stays literal (Phase 3 N1:
# '50%' used to become '50\x'). ponytail: $(...) drops trailing newlines from decoded values.
proxmox_form_decode() {
    local v="${1//+/ }"
    v="${v//\\/\\\\}"
    printf '%b' "$(sed -E 's/%([0-9A-Fa-f]{2})/\\x\1/g' <<< "$v")"
}

# Print the most recent error_log reason. The wrapper logs failures to $LOG_FILE only, and callers run it
# inside $(...), so the log file is the one channel that carries the reason back to the create flow.
proxmox_last_error() {
    sed -n 's/^\[[^]]*\] \[ERROR\] //p' "$LOG_FILE" 2>/dev/null | tail -n 1
}

# Local-mode transport (running on a PVE node): same contract as proxmox_api_call, via pvesh.
# pvesh runs as real root@pam (F6c), prints the BARE object (F6b) -> wrapped as {"data":...} here.
# pvesh writes block until the task ends and print the task log, then the UPID (F6c) -> only the UPID is kept.
proxmox_pvesh_call() {
    local method="$1"
    local endpoint="$2"
    local data="$3"
    shift 3

    if [ $# -gt 0 ]; then
        # error_log echoes ERROR-level lines to stderr (log_message, lib/logging.sh); silence it so the
        # wrapper's stderr token stays exactly "ERROR" for callers that capture 2>&1 and compare.
        { error_log "pvesh $method $endpoint: multipart upload is not supported in local mode"; } 2>/dev/null
        echo "ERROR" >&2
        return 1
    fi

    local verb
    case "$method" in
        GET) verb="get" ;;
        POST) verb="create" ;;
        PUT) verb="set" ;;
        DELETE) verb="delete" ;;
    esac

    # Form-encoded "k=v&k=v" -> --k <decoded v>. Split at the first '=' only, as REST does, so values such as
    # net0=virtio,bridge=vmbr0 keep their own '='.
    local args=() pairs=() pair
    if [ -n "$data" ]; then
        IFS='&' read -ra pairs <<< "$data"
        for pair in "${pairs[@]}"; do
            [ -n "$pair" ] && args+=("--${pair%%=*}" "$(proxmox_form_decode "${pair#*=}")")
        done
    fi

    local errf out rc err
    errf=$(mktemp) || { echo "ERROR" >&2; return 1; }
    debug_log "pvesh $verb $endpoint ${args[*]}"
    out=$(pvesh "$verb" "$endpoint" "${args[@]}" --output-format json 2>"$errf")
    rc=$?
    err=$(tr '\n' ' ' < "$errf")
    rm -f "$errf"
    debug_api_call "$method" "$endpoint" "$out" "pvesh-exit-$rc"

    if [ $rc -ne 0 ]; then
        { error_log "pvesh $verb $endpoint failed (exit $rc): ${err:0:300}"; } 2>/dev/null
        echo "ERROR" >&2
        return 1
    fi

    if [ "$verb" = "get" ]; then
        printf '{"data":%s}\n' "${out:-null}"
        return 0
    fi

    # Writes: the last non-empty line carries the result; earlier lines are the synchronous task log.
    local last
    last=$(printf '%s\n' "$out" | sed '/^[[:space:]]*$/d' | tail -n 1)
    if [[ "$last" =~ ^\"?(UPID:[^\"]+)\"?$ ]]; then
        printf '{"data":"%s"}\n' "${BASH_REMATCH[1]}"
    else
        # ponytail: non-task write results are dropped; parse $last as JSON if a caller ever needs one
        echo '{"data":null}'
    fi
}

# Print curl config lines (curl -K syntax) for proxmox_curl: proxmox_curl_config OPTION VALUE [OPTION VALUE...]
proxmox_curl_config() {
    local value
    while [ $# -ge 2 ]; do
        value="${2//\\/\\\\}"
        value="${value//\"/\\\"}"
        value="${value//$'\n'/\\n}"
        value="${value//$'\r'/\\r}"
        printf '%s = "%s"\n' "$1" "$value"
        shift 2
    done
}

# Every curl call to the API goes through here: proxmox_curl CONFIG [CURL_ARGS...]
# CONFIG (from proxmox_curl_config) carries everything secret. It reaches curl on stdin, never in argv (visible in
# ps) or in a file; printf is a builtin, so it has no argv either.
# True for true/1/yes/on (case-insensitive), after trimming spaces and CR. Anything else is false.
tls_flag_is_true() {
    local v="${1-}"
    v="${v//$'\r'/}"
    v="${v#"${v%%[![:space:]]*}"}"
    v="${v%"${v##*[![:space:]]}"}"
    v="${v,,}"
    case "$v" in
        true|1|yes|on) return 0 ;;
        *) return 1 ;;
    esac
}

proxmox_curl() {
    local config="$1"
    shift
    local tls=(-k)
    tls_flag_is_true "$PROXMOX_VERIFY_TLS" && tls=()
    printf '%s\n' "$config" | curl -s "${tls[@]}" --connect-timeout "${PROXMOX_TIMEOUT:-10}" -K - "$@"
}

# Proxmox API call: proxmox_api_call METHOD ENDPOINT [DATA] [EXTRA_CURL_ARGS...]
# Success: REST envelope {"data":...} on stdout, return 0 (local pvesh output is normalized to the same shape).
# Failure: nothing on stdout, the literal "ERROR" on stderr (callers test == "ERROR"), reason via error_log, rc 1.
# DATA is a form-encoded "k=v&k=v" string (POST/PUT body, GET/DELETE query). Build it with proxmox_form whenever a
# value is user-controlled or may contain + % & # or spaces; fixed literals like "boot=c" may stay raw.
# EXTRA_CURL_ARGS (e.g. -F for multipart uploads) are remote-only.
proxmox_api_call() {
    local method="$1"
    local endpoint="$2"
    local data="${3:-}"
    shift $(( $# < 3 ? $# : 3 ))

    case "$method" in
        GET|POST|PUT|DELETE) ;;
        *)
            { error_log "API call: unsupported method '$method'"; } 2>/dev/null
            echo "ERROR" >&2
            return 1
            ;;
    esac

    if [ "$AUTH_METHOD" = "local" ]; then
        proxmox_pvesh_call "$method" "$endpoint" "$data" "$@"
        return $?
    fi

    local curl_opts=(-w "%{http_code}" -X "$method")
    local auth_config=""
    case "$AUTH_METHOD" in
        "password")
            auth_config=$(proxmox_curl_config header "Cookie: PVEAuthCookie=$AUTH_TICKET" \
                header "CSRFPreventionToken: $AUTH_CSRF_TOKEN")
            ;;
        "token")
            auth_config=$(proxmox_curl_config \
                header "Authorization: PVEAPIToken=$PROXMOX_TOKEN_ID=$PROXMOX_TOKEN_SECRET")
            ;;
    esac

    local url="https://$PROXMOX_HOST:8006/api2/json$endpoint"
    if [ -n "$data" ]; then
        if [ "$method" = "GET" ] || [ "$method" = "DELETE" ]; then
            url+="?$data"
        else
            curl_opts+=(-d "$data")
        fi
    fi

    debug_log "API call: $method $url"
    if [ -n "$data" ]; then
        debug_log "Request data: $data"
    fi

    local response curl_exit_code
    response=$(proxmox_curl "$auth_config" "${curl_opts[@]}" "$@" "$url" 2>/dev/null)
    curl_exit_code=$?

    if [ $curl_exit_code -ne 0 ]; then
        { error_log "API $method $endpoint: connection failed (curl exit $curl_exit_code)"; } 2>/dev/null
        debug_api_call "$method" "$endpoint" "CURL_ERROR" "FAILED"
        echo "ERROR" >&2
        return 1
    fi

    local http_code="${response: -3}"
    local body="${response%???}"

    debug_log "HTTP response code: $http_code"
    debug_log "Response body preview: ${body:0:200}..."
    debug_api_call "$method" "$endpoint" "$body" "$http_code"

    if [[ "$http_code" =~ ^2[0-9][0-9]$ ]]; then
        echo "$body"
        return 0
    fi

    { error_log "API $method $endpoint failed: HTTP $http_code: $(proxmox_api_error_text "$body")"; } 2>/dev/null
    echo "ERROR" >&2
    return 1
}

# Wait for a Proxmox task: proxmox_wait_task UPID [TIMEOUT_SECONDS]. Node is UPID field 2; UPID goes in raw
# (pvesh rejects the URL-encoded form, REST accepts raw). pvesh writes are synchronous -> first poll is "stopped".
proxmox_wait_task() {
    local upid="$1"
    local timeout="${2:-$PVE_TASK_TIMEOUT}"
    local node
    node=$(cut -d: -f2 <<< "$upid")

    # A non-integer or non-positive timeout would make the [ -ge ] test fail every pass (rc 2) and
    # the loop would poll forever; fall back to the default instead (review L2). File-only warning.
    case "$timeout" in ''|*[!0-9]*|0)
        { warn_log "proxmox_wait_task: invalid timeout '$timeout' (want positive integer); using 600s"; } 2>/dev/null
        timeout=600
        ;;
    esac

    # All error_log/warn_log calls below are stderr-silenced: log_message echoes WARN/ERROR to the
    # console, and this function's stderr contract is "silent on success, nothing but the caller's
    # own token on failure" (review L1).
    if [[ "$upid" != UPID:* ]] || [ -z "$node" ]; then
        { error_log "proxmox_wait_task: invalid UPID '$upid'"; } 2>/dev/null
        return 1
    fi

    local waited=0 response status exitstatus
    while true; do
        if ! response=$(proxmox_api_call "GET" "/nodes/$node/tasks/$upid/status" 2>/dev/null); then
            { error_log "Task $upid: status poll failed"; } 2>/dev/null
            return 1
        fi
        status=$(jq -r '.data.status // empty' <<< "$response" 2>/dev/null)
        if [ "$status" = "stopped" ]; then
            exitstatus=$(jq -r '.data.exitstatus // empty' <<< "$response" 2>/dev/null)
            case "$exitstatus" in
                OK) debug_log "Task $upid finished OK"; return 0 ;;
                WARNINGS:*) { warn_log "Task $upid finished with $exitstatus"; } 2>/dev/null; return 0 ;;
                *) { error_log "Task $upid failed: ${exitstatus:-unknown}"; } 2>/dev/null; return 1 ;;
            esac
        fi
        # ponytail: one failed poll aborts the wait; add a retry budget if transient errors show up on long tasks
        if [ "$waited" -ge "$timeout" ]; then
            { error_log "Task $upid timed out after ${timeout}s"; } 2>/dev/null
            return 1
        fi
        sleep 2
        waited=$((waited + 2))
    done
}

# Call the API and, if it returned a task UPID, wait for it (timeout: PVE_TASK_TIMEOUT).
# Same arguments and output/return contract as proxmox_api_call; prints the original response on success.
proxmox_api_call_wait() {
    local response upid
    if ! response=$(proxmox_api_call "$@" 2>/dev/null); then
        echo "ERROR" >&2
        return 1
    fi
    upid=$(jq -r 'if (.data | type) == "string" and (.data | startswith("UPID:")) then .data else empty end' \
        <<< "$response" 2>/dev/null)
    if [ -n "$upid" ] && ! proxmox_wait_task "$upid"; then
        echo "ERROR" >&2
        return 1
    fi
    echo "$response"
}

# Upload a local file to node storage (multipart, Phase 0 F3b) and wait for the copy task.
# Usage: proxmox_api_upload NODE STORAGE CONTENT FILE [REMOTE_NAME]   (CONTENT: iso | vztmpl | import)
proxmox_api_upload() {
    local node="$1"
    local storage="$2"
    local content="$3"
    local file="$4"
    local name="${5:-${4##*/}}"

    case "$content" in
        iso|vztmpl|import) ;;
        *)
            { error_log "Upload: invalid content type '$content' (expected iso, vztmpl or import)"; } 2>/dev/null
            echo "ERROR" >&2
            return 1
            ;;
    esac
    if [ ! -f "$file" ] || [[ "$file" == *[\;,\"]* ]]; then
        { error_log "Upload: local file missing or path contains ; , or \": '$file'"; } 2>/dev/null
        echo "ERROR" >&2
        return 1
    fi
    if ! [[ "$name" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; then
        { error_log "Upload: invalid remote filename '$name'"; } 2>/dev/null
        echo "ERROR" >&2
        return 1
    fi

    if [ "$AUTH_METHOD" = "local" ]; then
        # pvesh cannot stream a file. Local mode is real root on this node (F6c), so copy the file straight into
        # the storage path. ponytail: this node only; a local-mode create on another cluster node fails here.
        local path
        if [ "$node" = "${HOSTNAME%%.*}" ] && path=$(pvesm path "$storage:$content/$name" 2>/dev/null) \
                && install -D -m 0644 "$file" "$path"; then
            echo '{"data":null}'
            return 0
        fi
        { error_log "Upload (local mode): cannot copy to $storage:$content/$name on node $node"; } 2>/dev/null
        echo "ERROR" >&2
        return 1
    fi

    # Always target PROXMOX_HOST. The API is cluster-aware: POST
    # /nodes/{node}/storage/{storage}/upload on the configured host is proxied to
    # the named node. A node-name-to-IP table would send credentials to the wrong
    # machine if a user's node name matched an entry.
    local res rc
    res=$(proxmox_api_call_wait "POST" "/nodes/$node/storage/$storage/upload" "" \
        -F "content=$content" -F "filename=@$file;filename=$name")
    rc=$?
    if [ $rc -eq 0 ]; then
        echo "$res"
        return 0
    fi
    echo "ERROR" >&2
    return 1
}

# Test API connectivity
test_api_connectivity() {
    local host="$1"
    local timeout=5

    # Test basic connectivity
    if ! proxmox_curl "" --connect-timeout $timeout "https://$host:8006/api2/json/version" >/dev/null 2>&1; then
        return 1
    fi

    return 0
}

# Validate API token
validate_api_token() {
    local token_id="$1"
    local token_secret="$2"
    local host="${3:-$PROXMOX_HOST}"

    if [ -z "$token_id" ] || [ -z "$token_secret" ]; then
        return 1
    fi

    # Test token with version API call
    local response=$(proxmox_curl \
        "$(proxmox_curl_config header "Authorization: PVEAPIToken=$token_id=$token_secret")" \
        "https://$host:8006/api2/json/version" 2>/dev/null)

    if [ $? -eq 0 ] && echo "$response" | grep -q '"version"'; then
        return 0
    fi

    return 1
}

# Validate username/password authentication; on success the session is left in AUTH_TICKET and AUTH_CSRF_TOKEN
validate_user_auth() {
    local user="$1"
    local password="$2"
    local host="${3:-$PROXMOX_HOST}"

    if [ -z "$user" ] || [ -z "$password" ]; then
        return 1
    fi

    local auth_response=$(proxmox_curl \
        "$(proxmox_curl_config data-urlencode "username=$user" data-urlencode "password=$password")" \
        "https://$host:8006/api2/json/access/ticket" 2>/dev/null)

    if [ $? -eq 0 ] && echo "$auth_response" | grep -q '"ticket"'; then
        # Extract and validate ticket
        local ticket=$(echo "$auth_response" | jq -r '.data.ticket' 2>/dev/null)
        if [ -n "$ticket" ] && [ "$ticket" != "null" ]; then
            AUTH_TICKET="$ticket"
            AUTH_CSRF_TOKEN=$(echo "$auth_response" | jq -r '.data.CSRFPreventionToken' 2>/dev/null)
            return 0
        fi
    fi

    return 1
}

# Enhanced Proxmox authentication with better error handling
authenticate_proxmox() {
    local auth_attempts=0
    local max_attempts=3

    debug_log "Starting Proxmox authentication"

    # Try local authentication first (if on Proxmox node)
    if [ "$IS_PROXMOX_NODE" = true ] && [ "$HAS_PVE_COMMANDS" = true ]; then
        debug_log "Attempting local authentication"
        AUTH_METHOD="local"
        # Verify local access works
        if command -v pvesh &> /dev/null && proxmox_api_call "GET" "/version" >/dev/null 2>&1; then
            info_log "Local authentication successful"
            # For local authentication, ensure node name is set
            if [ -z "$PROXMOX_NODE" ]; then
                PROXMOX_NODE=$(hostname)
                debug_log "Set node name from hostname: $PROXMOX_NODE"
            fi
            return 0
        else
            # Local commands available but API access failed
            warn_log "Local commands available but API access failed"
            AUTH_METHOD=""
        fi
    fi

    # Try token authentication with validation
    if [ -n "$PROXMOX_TOKEN_ID" ] && [ -n "$PROXMOX_TOKEN_SECRET" ]; then
        auth_attempts=$((auth_attempts + 1))
        debug_log "Attempting API token authentication for $PROXMOX_TOKEN_ID"

        # First test basic connectivity
        if ! test_api_connectivity "$PROXMOX_HOST"; then
            warn_log "Cannot connect to Proxmox host $PROXMOX_HOST:8006"
        else
            # Test token authentication
            if validate_api_token "$PROXMOX_TOKEN_ID" "$PROXMOX_TOKEN_SECRET" "$PROXMOX_HOST"; then
                AUTH_METHOD="token"
                info_log "API token authentication successful"
                # Try to auto-detect node name after successful authentication
                if [ -z "$PROXMOX_NODE" ]; then
                    debug_log "Attempting to auto-detect node name via API"
                    local nodes_response=$(proxmox_api_call "GET" "/nodes" 2>/dev/null || echo "")
                    if [ -n "$nodes_response" ]; then
                        # Try to match PROXMOX_HOST to a specific node first
                        local target_node=""
                        if [ -n "$PROXMOX_HOST" ]; then
                            target_node=$(find_node_by_host "$PROXMOX_HOST" "$nodes_response")
                        fi

                        if [ -n "$target_node" ] && [ "$target_node" != "null" ]; then
                            PROXMOX_NODE="$target_node"
                            debug_log "Auto-detected node name matching PROXMOX_HOST: $PROXMOX_NODE"
                        else
                            # Fallback to first online node
                            PROXMOX_NODE=$(echo "$nodes_response" | jq -r '.data[] | select(.status == "online") | .node' 2>/dev/null | head -1)
                            if [ -n "$PROXMOX_NODE" ] && [ "$PROXMOX_NODE" != "null" ]; then
                                debug_log "Auto-detected first online node as fallback: $PROXMOX_NODE"
                                warn_log "Could not match PROXMOX_HOST to specific node, using first online node: $PROXMOX_NODE"
                            fi
                        fi
                    fi
                fi
                return 0
            else
                error_log "API token authentication failed for $PROXMOX_TOKEN_ID"
            fi
        fi
    fi

    # Try username/password authentication with validation
    if [ -n "$PROXMOX_USER" ] && [ -n "$PROXMOX_PASSWORD" ]; then
        auth_attempts=$((auth_attempts + 1))
        debug_log "Attempting username/password authentication for $PROXMOX_USER"

        # First test basic connectivity
        if ! test_api_connectivity "$PROXMOX_HOST"; then
            warn_log "Cannot connect to Proxmox host $PROXMOX_HOST:8006"
        else
            # Test username/password authentication
            if validate_user_auth "$PROXMOX_USER" "$PROXMOX_PASSWORD" "$PROXMOX_HOST"; then
                AUTH_METHOD="password"
                info_log "Username/password authentication successful"
                # Try to auto-detect node name after successful authentication
                if [ -z "$PROXMOX_NODE" ]; then
                    debug_log "Attempting to auto-detect node name via API"
                    local nodes_response=$(proxmox_api_call "GET" "/nodes" 2>/dev/null || echo "")
                    if [ -n "$nodes_response" ]; then
                        # Try to match PROXMOX_HOST to a specific node first
                        local target_node=""
                        if [ -n "$PROXMOX_HOST" ]; then
                            target_node=$(find_node_by_host "$PROXMOX_HOST" "$nodes_response")
                        fi

                        if [ -n "$target_node" ] && [ "$target_node" != "null" ]; then
                            PROXMOX_NODE="$target_node"
                            debug_log "Auto-detected node name matching PROXMOX_HOST: $PROXMOX_NODE"
                        else
                            # Fallback to first online node
                            PROXMOX_NODE=$(echo "$nodes_response" | jq -r '.data[] | select(.status == "online") | .node' 2>/dev/null | head -1)
                            if [ -n "$PROXMOX_NODE" ] && [ "$PROXMOX_NODE" != "null" ]; then
                                debug_log "Auto-detected first online node as fallback: $PROXMOX_NODE"
                                warn_log "Could not match PROXMOX_HOST to specific node, using first online node: $PROXMOX_NODE"
                            fi
                        fi
                    fi
                fi
                return 0
            else
                error_log "Username/password authentication failed for $PROXMOX_USER"
            fi
        fi
    fi

    # If no authentication methods were attempted, provide guidance
    if [ $auth_attempts -eq 0 ]; then
        info_log "No authentication credentials configured"
    else
        error_log "All authentication methods failed after $auth_attempts attempts"
    fi

    return 1
}

# Startup minimum-version check (decision 8): one GET /version on the API entry node; sets PVE_VERSION.
# Returns 1 only when the version is known and below MIN_PVE_VERSION; unknown version -> warn and continue.
# ponytail: mixed-version clusters are checked on the entry node only; loop /nodes/<n>/version if that matters.
check_pve_version() {
    local response
    response=$(proxmox_api_call "GET" "/version" 2>/dev/null)
    PVE_VERSION=$(jq -r '.data.version // empty' <<< "$response" 2>/dev/null)

    if [ -z "$PVE_VERSION" ]; then
        warn_log "Could not determine Proxmox VE version; skipping minimum-version check ($MIN_PVE_VERSION)"
        return 0
    fi

    debug_log "Proxmox VE version $PVE_VERSION (minimum $MIN_PVE_VERSION)"
    if [ "$(printf '%s\n' "$MIN_PVE_VERSION" "$PVE_VERSION" | sort -V | head -n 1)" != "$MIN_PVE_VERSION" ]; then
        # File-only: main() prints the single user-facing abort line (review N1 - one console line, exit 1).
        { error_log "Proxmox VE $PVE_VERSION is older than the minimum supported $MIN_PVE_VERSION"; } 2>/dev/null
        return 1
    fi
    return 0
}

# Ensure we have a valid PROXMOX_NODE for API calls
ensure_proxmox_node() {
    if [ -n "$PROXMOX_NODE" ] && [ "$PROXMOX_NODE" != "null" ]; then
        debug_log "Using existing PROXMOX_NODE: $PROXMOX_NODE"
        return 0  # Already have a valid node name
    fi

    debug_log "PROXMOX_NODE is empty, attempting to detect..."

    # Try hostname if on Proxmox node
    if [ "$IS_PROXMOX_NODE" = true ]; then
        PROXMOX_NODE=$(hostname)
        debug_log "Set node name from hostname: $PROXMOX_NODE"
        return 0
    fi

    # Try cluster-aware node detection if authenticated
    if [ -n "$AUTH_METHOD" ] && [ "$AUTH_METHOD" != "local" ]; then
        local nodes_response=$(proxmox_api_call "GET" "/nodes" 2>/dev/null || echo "")
        if [ -n "$nodes_response" ]; then
            debug_log "Retrieved cluster nodes information"

            # Try to find the node that corresponds to PROXMOX_HOST IP
            local target_node=""
            if [ -n "$PROXMOX_HOST" ]; then
                target_node=$(find_node_by_host "$PROXMOX_HOST" "$nodes_response")
            fi

            if [ -n "$target_node" ] && [ "$target_node" != "null" ]; then
                PROXMOX_NODE="$target_node"
                debug_log "Found node matching PROXMOX_HOST ($PROXMOX_HOST): $PROXMOX_NODE"
                return 0
            else
                # Fallback: use first online node
                PROXMOX_NODE=$(echo "$nodes_response" | jq -r '.data[] | select(.status == "online") | .node' 2>/dev/null | head -1)
                if [ -n "$PROXMOX_NODE" ] && [ "$PROXMOX_NODE" != "null" ]; then
                    debug_log "Using first online node as fallback: $PROXMOX_NODE"
                    warn_log "Could not match PROXMOX_HOST to specific node, using first online node: $PROXMOX_NODE"
                    return 0
                fi
            fi
        fi
    fi

    # If all else fails, try common default
    if [ -z "$PROXMOX_NODE" ]; then
        PROXMOX_NODE="pve"
        warn_log "Could not detect node name, using default: $PROXMOX_NODE"
    fi

    return 0
}

# Find the node that corresponds to a given host IP address
find_node_by_host() {
    local host_ip="$1"
    local nodes_response="$2"

    debug_log "Finding node for host IP: $host_ip"

    # Extract all nodes from the response
    local nodes=$(echo "$nodes_response" | jq -r '.data[] | .node' 2>/dev/null)

    if [ -z "$nodes" ]; then
        debug_log "No nodes found in API response"
        return 1
    fi

    # Try to resolve the host IP to compare with node IPs
    local resolved_host_ip=""
    if command -v nslookup &> /dev/null; then
        resolved_host_ip=$(nslookup "$host_ip" 2>/dev/null | grep "Address:" | tail -1 | awk '{print $2}')
    elif command -v dig &> /dev/null; then
        resolved_host_ip=$(dig +short "$host_ip" 2>/dev/null | tail -1)
    elif command -v host &> /dev/null; then
        resolved_host_ip=$(host "$host_ip" 2>/dev/null | awk '{print $4}' | head -1)
    fi

    # If we couldn't resolve, use the original host
    if [ -z "$resolved_host_ip" ]; then
        resolved_host_ip="$host_ip"
    fi

    debug_log "Resolved host IP: $resolved_host_ip"

    # Check each node to see if it matches the host IP
    while IFS= read -r node; do
        [ -z "$node" ] && continue

        debug_log "Checking node: $node"

        # Get node status which includes IP information. A least-privilege token has Sys.Audit only on its
        # target node (docs/SETUP/LLM_ACCESS.md section 4), so other nodes answer 403: skip them at debug level
        # instead of one ERROR line per node (Phase 7 A1). LOG_FILE=/dev/null only mutes the wrapper's error_log.
        # ponytail: mutes every failure class of this probe; split 403 from the rest if one ever matters here
        local node_status=$(LOG_FILE=/dev/null proxmox_api_call "GET" "/nodes/$node/status" 2>/dev/null)
        [ -z "$node_status" ] && debug_log "Node $node: status not readable, skipped for host matching"

        if [ -n "$node_status" ] && [ "$node_status" != "ERROR" ]; then
            # Try to extract IP addresses from node status
            local node_ips=$(echo "$node_status" | jq -r '.data.pveversion // empty, .data.ip // empty' 2>/dev/null)

            # Also try to resolve the node name to IP
            local node_resolved_ip=""
            if command -v nslookup &> /dev/null; then
                node_resolved_ip=$(nslookup "$node" 2>/dev/null | grep "Address:" | tail -1 | awk '{print $2}')
            elif command -v dig &> /dev/null; then
                node_resolved_ip=$(dig +short "$node" 2>/dev/null | tail -1)
            fi

            # Check if any of the IPs match
            if [ "$node" = "$host_ip" ] || [ "$node" = "$resolved_host_ip" ] ||
               [ "$node_resolved_ip" = "$resolved_host_ip" ] || [ "$node_resolved_ip" = "$host_ip" ]; then
                debug_log "Found matching node: $node"
                echo "$node"
                return 0
            fi
        fi
    done <<< "$nodes"

    debug_log "No matching node found for host: $host_ip"
    return 1
}

# Scan a single node for VMs and containers
scan_single_node_vms() {
    local node="$1"
    local vm_list=""

    debug_log "=== Scanning node '$node' for VMs and containers ==="

    # Get QEMU VMs
    debug_log "Making QEMU API call to /nodes/$node/qemu"
    local qemu_response=$(proxmox_api_call "GET" "/nodes/$node/qemu" 2>/dev/null)
    debug_log "QEMU API response status: $([ "$qemu_response" != "ERROR" ] && echo "SUCCESS" || echo "FAILED")"
    debug_log "QEMU API response length: ${#qemu_response} characters"

    if [[ -n "$qemu_response" ]] && [[ "$qemu_response" != "ERROR" ]]; then
        debug_log "QEMU API call successful for node $node"

        # Parse QEMU VMs (API returns standard .data structure)
        local qemu_count=$(echo "$qemu_response" | jq -r '.data | length' 2>/dev/null || echo "0")
        debug_log "QEMU VMs found: $qemu_count"

        local qemu_vms=$(echo "$qemu_response" | jq -r '.data[]? | "\(.vmid)    \(.name // ("VM-" + (.vmid|tostring)))    \(.status)    \(.mem // 0)    \(.disk // 0)    qemu    '"$node"'"' 2>/dev/null)

        if [[ -n "$qemu_vms" ]]; then
            vm_list="$qemu_vms"
            local vm_count=$(echo "$qemu_vms" | wc -l)
            debug_log "Successfully parsed $vm_count QEMU VMs from node $node"
            debug_log "QEMU VMs: $qemu_vms"
        else
            debug_log "No QEMU VMs found or parsing failed for node $node"
        fi
    else
        debug_log "QEMU API call failed for node $node"
    fi

    # Get LXC containers
    local lxc_response=$(proxmox_api_call "GET" "/nodes/$node/lxc" 2>/dev/null)
    debug_log "LXC API response for $node: ${lxc_response:0:200}..."

    if [[ -n "$lxc_response" ]] && [[ "$lxc_response" != "ERROR" ]]; then
        debug_log "LXC API call successful for node $node"

        # Parse LXC containers (API returns standard .data structure)
        local lxc_count=$(echo "$lxc_response" | jq -r '.data | length' 2>/dev/null || echo "0")
        debug_log "LXC containers found: $lxc_count"

        local lxc_containers=$(echo "$lxc_response" | jq -r '.data[]? | "\(.vmid)    \(.name // ("CT-" + (.vmid|tostring)))    \(.status)    \(.mem // 0)    0    lxc    '"$node"'"' 2>/dev/null)

        if [[ -n "$lxc_containers" ]]; then
            if [[ -n "$vm_list" ]]; then
                vm_list+=$'\n'"$lxc_containers"
            else
                vm_list="$lxc_containers"
            fi
            debug_log "Successfully parsed $lxc_count LXC containers from node $node"
        fi
    else
        debug_log "LXC API call failed for node $node"
    fi

    echo "$vm_list"
}

# Scan all nodes in cluster for VMs and containers (with optional progress callback)
scan_cluster_vms() {
    local nodes_response="$1"
    local progress_callback="${2:-}"  # Optional: function to call for progress updates
    local all_vms=""
    local nodes_scanned=0
    local total_vms=0

    debug_log "Starting cluster-wide VM scan"

    # Get list of all nodes
    local nodes=$(echo "$nodes_response" | jq -r '.data[] | select(.status == "online") | .node' 2>/dev/null)

    if [ -z "$nodes" ]; then
        debug_log "No online nodes found in cluster"
        return 1
    fi

    # Count total nodes for progress calculation
    local total_nodes=$(echo "$nodes" | wc -l)
    debug_log "Total online nodes to scan: $total_nodes"

    # Scan each online node
    while IFS= read -r node; do
        [ -z "$node" ] && continue

        debug_log "Scanning cluster node: $node"
        ((nodes_scanned++))

        # Call progress callback if provided
        if [ -n "$progress_callback" ] && type "$progress_callback" &>/dev/null; then
            $progress_callback "$nodes_scanned" "$total_nodes" "$node" "$total_vms"
        fi

        local node_vms=$(scan_single_node_vms "$node")

        if [[ -n "$node_vms" ]]; then
            local node_vm_count=$(echo "$node_vms" | wc -l)
            total_vms=$((total_vms + node_vm_count))

            if [[ -n "$all_vms" ]]; then
                all_vms+=$'\n'"$node_vms"
            else
                all_vms="$node_vms"
            fi

            debug_log "Node $node: found $node_vm_count VMs/containers"
        else
            debug_log "Node $node: no VMs/containers found"
        fi

    done <<< "$nodes"

    debug_log "Cluster scan complete: $nodes_scanned nodes scanned, $total_vms total VMs/containers found"

    echo "$all_vms"
}

# Print the status of a VM/LXC ("unknown" when it cannot be read): get_vm_current_status <vmid> [qemu|lxc] [node]
# API only; local mode goes through pvesh via the wrapper.
get_vm_current_status() {
    local vmid="$1"
    local vm_type="${2:-qemu}"
    local vm_node="${3:-$PROXMOX_NODE}"
    local response

    response=$(proxmox_api_call "GET" "/nodes/$vm_node/$vm_type/$vmid/status/current" 2>/dev/null)
    jq -r '.data.status // "unknown"' <<< "${response:-null}" 2>/dev/null || echo "unknown"
}

# Make the cloud image available as an 'import' volume on the node (decision 5) and print its volid.
# Downloads VMCLOUDINITURL with download-url unless the volume already exists (FORCE_DOWNLOAD=true replaces it).
# Storage: IMPORT_STORAGE, else the first active storage on the node with 'import' content.
# Usage: ensure_cloud_image <node>
ensure_cloud_image() {
    local node="$1"
    local url="$VMCLOUDINITURL"
    local storage="$IMPORT_STORAGE"
    local name="${url%%[?#]*}"
    name="${name##*/}"

    # PVE accepts only .qcow2/.raw/.vmdk/.ova names for import volumes; cloud .img files are qcow2 images.
    # ponytail: a raw-format .img would be labelled qcow2; add a format override if a catalog entry needs one.
    case "$name" in
        *.img) name="${name%.img}.qcow2" ;;
        *.qcow2|*.raw|*.vmdk) ;;
        *)
            error_log "Cloud image URL must end in .img, .qcow2, .raw or .vmdk: $url"
            return 1
            ;;
    esac
    if ! [[ "$name" =~ ^[A-Za-z0-9][A-Za-z0-9._+=-]*$ ]]; then
        error_log "Cloud image file name '$name' contains characters PVE storage does not accept"
        return 1
    fi

    if [ -z "$storage" ]; then
        storage=$(proxmox_api_call GET "/nodes/$node/storage" "$(proxmox_form content import enabled 1)" \
            2>/dev/null | jq -r '[.data[] | select(.active == 1)][0].storage // empty')
    fi
    if ! [[ "$storage" =~ ^[A-Za-z][A-Za-z0-9._-]*$ ]]; then
        error_log "No usable storage with 'import' content on node $node ('${storage}')."
        error_log "  Set IMPORT_STORAGE, or add 'import' to the content types of a storage on that node."
        return 1
    fi
    # An explicit IMPORT_STORAGE must have 'import' content (review L1): fail before the download POST.
    if [ -n "$IMPORT_STORAGE" ]; then
        local storage_list
        if ! storage_list=$(proxmox_api_call GET "/nodes/$node/storage" 2>/dev/null); then
            error_log "Cannot list storages on node $node to check IMPORT_STORAGE '$storage': $(proxmox_last_error)"
            return 1
        fi
        if ! jq -e --arg s "$storage" \
                'any(.data[]; .storage == $s and ((.content // "") | split(",") | index("import")))' \
                <<< "$storage_list" >/dev/null 2>&1; then
            error_log "IMPORT_STORAGE '$storage' has no 'import' content on node $node (or is not enabled there)"
            return 1
        fi
    fi

    local volid="$storage:import/$name"
    local listing
    if ! listing=$(proxmox_api_call GET "/nodes/$node/storage/$storage/content" \
            "$(proxmox_form content import)" 2>/dev/null); then
        error_log "Cannot list import volumes on $storage (node $node): $(proxmox_last_error)"
        return 1
    fi
    if jq -e --arg v "$volid" 'any(.data[]; .volid == $v)' <<< "$listing" >/dev/null 2>&1; then
        if [ "$FORCE_DOWNLOAD" != true ]; then
            debug_log "Cloud image already present: $volid"
            echo "$volid"
            return 0
        fi
        # Raw volid in the path (Phase 4 App. D): REST decodes %XX in paths, pvesh does not. $name and $storage passed
        # the regex checks above, so the volid holds no '%', '?', '#' or space ('+' stays literal in a REST path).
        if ! proxmox_api_call_wait DELETE "/nodes/$node/storage/$storage/content/$volid" >/dev/null 2>&1; then
            error_log "--force-download: cannot remove $volid: $(proxmox_last_error)"
            return 1
        fi
    fi

    # Images are large: the download task gets at least 30 minutes.
    local timeout="$PVE_TASK_TIMEOUT"
    [[ "$timeout" =~ ^[0-9]+$ ]] && [ "$timeout" -ge 1800 ] || timeout=1800
    if ! PVE_TASK_TIMEOUT="$timeout" proxmox_api_call_wait POST "/nodes/$node/storage/$storage/download-url" \
            "$(proxmox_form content import filename "$name" url "$url")" >/dev/null 2>&1; then
        error_log "Downloading $url to $volid failed: $(proxmox_last_error)"
        return 1
    fi
    echo "$volid"
}

# Helper function to detect execution mode
detect_execution_mode() {
    if command -v qm >/dev/null 2>&1 && [ -f /etc/pve/local/pve-ssl.pem ]; then
        echo "local"
    else
        echo "remote"
    fi
}

# Check whether a VM exists anywhere in the cluster; on success VM_FOUND_ON_NODE holds its node.
# API only (both transports). Returns 0 = exists, 1 = does not exist (GET /cluster/nextid says the VMID is free),
# 2 = cannot determine (API failure, or the VMID is in use but no visible node has a qemu config for it).
check_vm_exists() {
    local vmid="$1"
    local nodes node

    VM_FOUND_ON_NODE=""
    if ! [[ "$vmid" =~ ^[0-9]+$ ]]; then
        error_log "check_vm_exists called with invalid VMID '$vmid'"
        return 2
    fi
    # Phase 7 A2: "VMID in use" (nextid 400) and "no config on this node" (500, or 403 without VM.Audit) are
    # expected probe answers, not failures. LOG_FILE=/dev/null mutes only the wrapper's error_log (as in A1).
    # ponytail: mutes every failure class of these probes; the ambiguous outcome below carries the ERROR
    if LOG_FILE=/dev/null proxmox_api_call GET "/cluster/nextid" "vmid=$vmid" >/dev/null 2>&1; then
        debug_log "VM $vmid does not exist (VMID is free cluster-wide)"
        return 1
    fi
    nodes=$(proxmox_api_call GET "/nodes" 2>/dev/null | jq -r '.data[].node' 2>/dev/null)
    if [ -z "$nodes" ]; then
        error_log "Cannot list cluster nodes to locate VM $vmid: $(proxmox_last_error)"
        return 2
    fi
    for node in $nodes; do
        if LOG_FILE=/dev/null proxmox_api_call GET "/nodes/$node/qemu/$vmid/config" >/dev/null 2>&1; then
            VM_FOUND_ON_NODE="$node"
            debug_log "VM $vmid exists on node $node"
            return 0
        fi
        debug_log "VM $vmid: no readable qemu config on node $node"
    done
    error_log "VMID $vmid is in use, but no qemu config is visible on any node (container, or no access)"
    return 2
}

# Print the name of VM <vmid>, or an empty line when it cannot be found. API only (both transports).
# Tries VM_FOUND_ON_NODE (set by check_vm_exists) or PROXMOX_NODE first, then every cluster node.
get_vm_name() {
    local vmid="$1"
    local node name

    if [[ "$vmid" =~ ^[0-9]+$ ]]; then
        for node in ${VM_FOUND_ON_NODE:-$PROXMOX_NODE} \
                $(proxmox_api_call GET "/nodes" 2>/dev/null | jq -r '.data[].node' 2>/dev/null); do
            name=$(LOG_FILE=/dev/null proxmox_api_call GET "/nodes/$node/qemu/$vmid/config" 2>/dev/null \
                | jq -r '.data.name // empty' 2>/dev/null)
            if [ -n "$name" ]; then
                echo "$name"
                return 0
            fi
        done
    fi
    debug_log "get_vm_name: Could not find name for VM $vmid"
    echo ""
}

# Verify a storage exists on <node> and has 'snippets' content: check_storage_supports_snippets <storage> [<node>]
# Reads GET /nodes/{node}/storage?storage=<id> (needs only Datastore.Audit; GET /storage/{id} needs
# Datastore.Allocate). Strict since Phase 4: an unknown or unreadable storage is reported with the API reason, rc 1.
check_storage_supports_snippets() {
    local storage="$1" node="${2:-$PROXMOX_NODE}"
    local response content

    if ! response=$(proxmox_api_call "GET" "/nodes/$node/storage" "$(proxmox_form storage "$storage")" \
            2>/dev/null); then
        error_log "Storage '$storage' is not available on node $node: $(proxmox_last_error)"
        return 1
    fi
    content=$(jq -r '.data[0].content // empty' <<< "$response" 2>/dev/null)
    if [ -z "$content" ]; then
        error_log "Storage '$storage' is not visible on node $node (not enabled there, or no Datastore.Audit on it)"
        return 1
    fi
    if [[ ",$content," =~ ,snippets, ]]; then
        return 0
    fi
    error_log "Storage '$storage' does not have 'snippets' content enabled (content: $content)"
    error_log "  enable it through the API: PUT /storage/$storage content=$content,snippets"
    error_log "  or in the web UI: Datacenter > Storage > $storage > Content"
    error_log "  fallback on a PVE node: pvesm set $storage --content $content,snippets"
    return 1
}

# Detect and auto-select node for single-node environments or use TARGET_NODE if set
# This function is called early in the wizard flow and in CLI mode
detect_and_select_target_node() {
    local non_interactive="${1:-false}"  # true for CLI mode, false for interactive

    # If TARGET_NODE is already set (from CLI args or template), use it
    if [ -n "$TARGET_NODE" ]; then
        debug_log "Using pre-configured TARGET_NODE: $TARGET_NODE"
        CACHED_TARGET_NODE="$TARGET_NODE"
        return 0
    fi

    # If we already have a cached node, check architecture compatibility
    if [ -n "$CACHED_TARGET_NODE" ] && [ "$non_interactive" != "true" ]; then
        debug_log "Found cached target node: $CACHED_TARGET_NODE"

        # If ARCH is set, check compatibility with cached node
        if [ -n "$ARCH" ]; then
            debug_log "Checking architecture compatibility: VM arch=$ARCH, checking cached node $CACHED_TARGET_NODE"

            # Detect cached node's architecture
            local cached_node_arch=$(detect_node_architecture "$CACHED_TARGET_NODE")
            debug_log "Cached node $CACHED_TARGET_NODE has architecture: $cached_node_arch"

            # Check if architectures are compatible
            if check_architecture_compatibility "$ARCH" "$cached_node_arch"; then
                # SCENARIO 1: Compatible - offer to keep or change
                debug_log "Cached node is compatible with selected architecture"

                local compat_msg="The previously selected node $CACHED_TARGET_NODE ($cached_node_arch) is compatible\nwith the selected architecture ($ARCH).\n\n"
                compat_msg+="Do you want to keep this node or select a different one?"

                if ui_confirm --yes "Keep $CACHED_TARGET_NODE" \
                              --no "Select different node" \
                              "Node Selection" "$compat_msg"; then
                    # User wants to keep cached node
                    debug_log "User chose to keep compatible cached node: $CACHED_TARGET_NODE"
                    TARGET_NODE="$CACHED_TARGET_NODE"
                    return 0
                else
                    # User wants to select different node
                    debug_log "User chose to select a different node"
                    CACHED_TARGET_NODE=""
                    TARGET_NODE=""
                fi
            else
                # SCENARIO 2: Incompatible - inform user and force selection
                debug_log "Cached node is NOT compatible with selected architecture"

                local incompat_msg="The previously selected node $CACHED_TARGET_NODE ($cached_node_arch)\nis not compatible with the selected architecture ($ARCH).\n\n"
                incompat_msg+="You must select a compatible node."

                ui_msg "Node Selection Required" "$incompat_msg"

                # Clear cache and proceed to node selection
                debug_log "Clearing incompatible cached node, proceeding to node selection"
                CACHED_TARGET_NODE=""
                TARGET_NODE=""
            fi
        else
            # No ARCH set - use simple confirmation (backward compatibility)
            debug_log "No ARCH set, using simple node confirmation"

            if ui_confirm --default-no \
                          "Node Selection" \
                          "A node has already been selected: $CACHED_TARGET_NODE\n\nDo you want to select a different node?"; then
                # User wants to change - clear the cache and proceed with selection
                debug_log "User chose to select a different node"
                CACHED_TARGET_NODE=""
                TARGET_NODE=""
            else
                # User wants to keep current selection
                debug_log "User chose to keep cached node: $CACHED_TARGET_NODE"
                TARGET_NODE="$CACHED_TARGET_NODE"
                return 0
            fi
        fi
    elif [ -n "$CACHED_TARGET_NODE" ]; then
        # Non-interactive mode with cached node - use it
        TARGET_NODE="$CACHED_TARGET_NODE"
        debug_log "Using cached target node: $TARGET_NODE"
        return 0
    fi

    debug_log "Detecting available Proxmox nodes (non_interactive=$non_interactive)"

    # Try to get nodes via API
    local nodes_response=$(proxmox_api_call "GET" "/nodes" 2>/dev/null)

    if [[ "$nodes_response" == "ERROR" ]] || [ -z "$nodes_response" ]; then
        # API not available, try local detection
        if command -v pvesh &> /dev/null; then
            local local_node=$(hostname)
            debug_log "API not available, using local node: $local_node"
            TARGET_NODE="$local_node"
            CACHED_TARGET_NODE="$local_node"
            return 0
        else
            debug_log "Cannot detect nodes - no API and no local pvesh"
            if [ "$non_interactive" = "true" ]; then
                echo "❌ Error: Cannot detect Proxmox nodes. Please specify --node parameter."
                return 1
            fi
            # In interactive mode, we'll let it fail later with better error handling
            return 1
        fi
    fi

    local node_count=$(echo "$nodes_response" | jq -r '.data | length' 2>/dev/null)
    debug_log "Found $node_count nodes in cluster"

    if [ "$node_count" -eq 1 ]; then
        # Single node - auto-select it
        local single_node=$(echo "$nodes_response" | jq -r '.data[0].node' 2>/dev/null)
        debug_log "Single node environment detected, auto-selecting: $single_node"
        TARGET_NODE="$single_node"
        CACHED_TARGET_NODE="$single_node"

        if [ "$non_interactive" != "true" ]; then
            # In interactive mode, show a brief notification
            echo "ℹ️  Auto-selected node: $single_node (single-node environment)"
        fi
        return 0
    fi

    # Multi-node cluster
    if [ "$non_interactive" = "true" ]; then
        # CLI mode with multiple nodes - require --node parameter
        echo "❌ Error: Multiple Proxmox nodes detected. Please specify target node with --node parameter."
        echo "   Available nodes:"
        echo "$nodes_response" | jq -r '.data[] | "   - \(.node) (\(.status))"' 2>/dev/null
        return 1
    fi

    # Interactive mode with multiple nodes - prompt user
    debug_log "Multi-node cluster detected, prompting user for selection"
    # Pass ARCH if available for architecture-based filtering
    local selected_node=$(select_target_node_interactive "$nodes_response" "$ARCH")

    if [ $? -ne 0 ] || [ -z "$selected_node" ]; then
        debug_log "Node selection cancelled or failed"
        return 1
    fi

    TARGET_NODE="$selected_node"
    CACHED_TARGET_NODE="$selected_node"
    debug_log "User selected node: $TARGET_NODE"
    return 0
}

# Detect node architecture by checking CPU info
detect_node_architecture() {
    local node="$1"

    # Get node status to check CPU info
    local node_status=$(proxmox_api_call "GET" "/nodes/$node/status" 2>/dev/null)

    if [[ "$node_status" != "ERROR" ]] && echo "$node_status" | jq . >/dev/null 2>&1; then
        local cpu_model=$(echo "$node_status" | jq -r '.data.cpuinfo.model' 2>/dev/null)

        # Check CPU model for architecture indicators
        if echo "$cpu_model" | grep -qi "ARM\|aarch64\|Cortex\|Apple M"; then
            echo "arm64"
        elif echo "$cpu_model" | grep -qi "AMD\|Intel\|x86"; then
            echo "amd64"
        else
            # Try to detect from kernel version
            local kernel=$(echo "$node_status" | jq -r '.data.kversion' 2>/dev/null)
            if echo "$kernel" | grep -qi "aarch64\|arm64"; then
                echo "arm64"
            elif echo "$kernel" | grep -qi "x86_64\|amd64"; then
                echo "amd64"
            else
                echo "unknown"
            fi
        fi
    else
        echo "unknown"
    fi
}

# Check if a node architecture is compatible with a VM architecture
# Returns 0 (true) if compatible, 1 (false) if not
check_architecture_compatibility() {
    local vm_arch="$1"
    local node_arch="$2"

    # Custom architecture allows any node
    if [ "$vm_arch" = "custom" ] || [ -z "$vm_arch" ]; then
        return 0
    fi

    # AMD64 VMs can only run on AMD64 nodes
    if [ "$vm_arch" = "amd64" ]; then
        if [ "$node_arch" = "amd64" ]; then
            return 0
        else
            return 1
        fi
    fi

    # ARM64 VMs can run on ARM64 or unknown nodes (likely PXVIRT)
    if [ "$vm_arch" = "arm64" ]; then
        if [ "$node_arch" = "arm64" ] || [ "$node_arch" = "unknown" ]; then
            return 0
        else
            return 1
        fi
    fi

    # Unknown VM architecture - allow any node
    return 0
}

# Legacy function for backward compatibility - now calls detect_and_select_target_node
select_target_node_for_creation() {
    # If we already have TARGET_NODE or CACHED_TARGET_NODE, return it
    if [ -n "$TARGET_NODE" ]; then
        echo "$TARGET_NODE"
        return 0
    fi

    if [ -n "$CACHED_TARGET_NODE" ]; then
        echo "$CACHED_TARGET_NODE"
        return 0
    fi

    # Otherwise, detect and select
    if detect_and_select_target_node "false"; then
        echo "$TARGET_NODE"
        return 0
    else
        echo "ERROR: Failed to select target node"
        return 1
    fi
}

# Helper function to get VM storage for a specific node
get_node_vm_storage() {
    local node="$1"
    debug_log "Getting VM storage for node: $node"

    local storage_response=$(proxmox_api_call "GET" "/nodes/$node/storage" 2>/dev/null)

    if [[ "$storage_response" == "ERROR" ]]; then
        echo "ERROR: Cannot get storage for node $node"
        return 1
    fi

    # Find storage that supports VM images
    local vm_storage=$(echo "$storage_response" | jq -r '.data[] | select(.enabled == 1 and (.content | contains("images"))) | .storage' 2>/dev/null | head -1)

    if [ -z "$vm_storage" ]; then
        echo "ERROR: No VM storage available on node $node"
        return 1
    fi

    debug_log "Found VM storage for node $node: $vm_storage"
    echo "$vm_storage"
    return 0
}

