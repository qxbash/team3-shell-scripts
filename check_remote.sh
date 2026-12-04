sudo tee /usr/local/bin/team3-monitor/check_remote.sh >/dev/null <<'EOF'
#!/bin/bash
# check_remote.sh - represented remote-access check (planned Team 1 integration).
# Port checks use bash /dev/tcp, so no extra packages are needed.
. "$(dirname "$(readlink -f "$0")")/common.sh"

if [ "$REMOTE_ENABLED" != "1" ]; then
    log_message "Remote checks skipped (REMOTE_ENABLED=0; no network path to the target yet)"
    heartbeat
    exit 0
fi

for def in "${REMOTE_CHECKS[@]}"; do
    name="${def%%:*}"
    rest="${def#*:}"
    host="${rest%%:*}"
    port="${rest##*:}"

    if timeout "$REMOTE_TIMEOUT" bash -c "exec 3<>/dev/tcp/$host/$port" 2>/dev/null; then
        log_message "$name: $host:$port is reachable"
    else
        log_message "$name: $host:$port is NOT reachable"
        log_alert CRITICAL "Remote check $name failed: $host:$port is not reachable"
    fi
done

# Optional: key-based login test with the non-privileged monitoring account
if [ -n "$REMOTE_SSH_TARGET" ]; then
    if ssh -i "$REMOTE_SSH_KEY" -o BatchMode=yes -o ConnectTimeout="$REMOTE_TIMEOUT" \
           -o UserKnownHostsFile="$REMOTE_KNOWN_HOSTS" -o StrictHostKeyChecking=accept-new \
           "$REMOTE_SSH_TARGET" true 2>/dev/null; then
        log_message "ssh login test to $REMOTE_SSH_TARGET succeeded"
    else
        log_message "ssh login test to $REMOTE_SSH_TARGET FAILED"
        log_alert CRITICAL "SSH login test failed for $REMOTE_SSH_TARGET"
    fi
fi

heartbeat
EOF