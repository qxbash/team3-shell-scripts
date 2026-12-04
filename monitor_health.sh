sudo tee /usr/local/bin/team3-monitor/monitor_health.sh >/dev/null <<'EOF'
#!/bin/bash
# monitor_health.sh - daily check that the monitoring itself is operating.
# Confirms each check ran recently and its systemd timer is active.
. "$(dirname "$(readlink -f "$0")")/common.sh"

NOW=$(date +%s)
PROBLEMS=0

for def in "${HEALTH_CHECKS[@]}"; do
    name="${def%%:*}"
    max_age="${def##*:}"
    timer="team3-${name//_/-}.timer"

    if ! systemctl is-active --quiet "$timer"; then
        log_alert CRITICAL "Monitoring problem: timer $timer is not active"
        PROBLEMS=$((PROBLEMS + 1))
    fi

    hb="$STATE_DIR/$name.last"
    if [ ! -r "$hb" ]; then
        log_alert CRITICAL "Monitoring problem: $name has never completed a run"
        PROBLEMS=$((PROBLEMS + 1))
        continue
    fi
    last=$(cat "$hb")
    age=$((NOW - last))
    if [ "$age" -gt "$max_age" ]; then
        log_alert CRITICAL "Monitoring problem: $name last ran ${age}s ago (limit ${max_age}s)"
        PROBLEMS=$((PROBLEMS + 1))
    else
        log_message "$name last ran ${age}s ago (ok)"
    fi
done

if [ "$PROBLEMS" -eq 0 ]; then
    log_message "HEALTH OK: all ${#HEALTH_CHECKS[@]} monitoring checks ran on schedule"
else
    log_message "HEALTH FAILED: $PROBLEMS problem(s), see alert.log"
fi

heartbeat
EOF