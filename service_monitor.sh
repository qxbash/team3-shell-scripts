sudo tee /usr/local/bin/team3-monitor/service_monitor.sh >/dev/null <<'EOF'
#!/bin/bash
# service_monitor.sh - checks agreed services, restarts them if allowed, alerts on failure.
. "$(dirname "$(readlink -f "$0")")/common.sh"

FAILED=(); RESTARTED=(); STILL_DOWN=()
log_message "Checking service status"

for def in "${SERVICES[@]}"; do
    name="${def%%:*}"
    flag="${def##*:}"

    # Configured but not installed on this host: a config problem, not an outage.
    if ! systemctl cat "$name" >/dev/null 2>&1; then
        log_message "$name: unit not found (check SERVICES in monitor.conf)"
        log_trouble "$name is listed in SERVICES but no such unit exists on this host"
        continue
    fi

    if systemctl is-active --quiet "$name"; then
        log_message "$name is running"
        continue
    fi

    log_message "$name is NOT running"
    FAILED+=("$name")

    result=$(systemctl show -p Result --value "$name")
    code=$(systemctl show -p ExecMainCode --value "$name")
    status=$(systemctl show -p ExecMainStatus --value "$name")
    restarts=$(systemctl show -p NRestarts --value "$name")
    log_message "$name details: result=$result exec_main_code=$code exec_main_status=$status auto_restarts=$restarts"

    if [ "$flag" = "1" ]; then
        log_message "Attempting to restart $name"
        systemctl restart "$name"
        sleep 2
        if systemctl is-active --quiet "$name"; then
            log_message "$name successfully restarted"
            RESTARTED+=("$name")
        else
            log_message "Failed to restart $name"
            STILL_DOWN+=("$name")
        fi
    else
        log_message "Restart disabled for $name (flag=0)"
        STILL_DOWN+=("$name")
    fi
done

if [ "${#FAILED[@]}" -gt 0 ]; then
    log_trouble "Detected not running: ${FAILED[*]}"
    [ "${#RESTARTED[@]}" -gt 0 ] && log_trouble "Automatically restarted: ${RESTARTED[*]}"
fi
for s in "${STILL_DOWN[@]}"; do
    log_alert CRITICAL "Service $s is not running and was not recovered. Please check it manually."
done
for s in "${RESTARTED[@]}"; do
    log_alert WARNING "Service $s was down and was automatically restarted. Please investigate the cause."
done

heartbeat
EOF
