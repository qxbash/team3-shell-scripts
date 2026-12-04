sudo tee /usr/local/bin/team3-monitor/check_backup.sh >/dev/null <<'EOF'
#!/bin/bash
# check_backup.sh - applies Team 2's backup alert rules (planned integration).
# Rules: alert if the latest result is FAILED, if there is no SUCCESS within
# BACKUP_MAX_AGE_HOURS, or if the backup unit is in a failed state.
. "$(dirname "$(readlink -f "$0")")/common.sh"

if [ "$BACKUP_ENABLED" != "1" ]; then
    log_message "Backup checks skipped (BACKUP_ENABLED=0; no access to Team 2's journal yet)"
    heartbeat
    exit 0
fi

run_target() {
    if [ -n "$BACKUP_SSH_TARGET" ]; then
        ssh -o BatchMode=yes -o ConnectTimeout=5 "$BACKUP_SSH_TARGET" "$@"
    else
        "$@"
    fi
}

ENTRIES=$(run_target journalctl -t "$BACKUP_TAG" --since="-${BACKUP_MAX_AGE_HOURS}h" -o cat 2>/dev/null)
RC=$?
if [ "$RC" -ne 0 ]; then
    log_message "Could not read the $BACKUP_TAG journal (exit $RC)"
    log_alert CRITICAL "Backup check could not read the backup log (access problem?)"
    heartbeat
    exit 0
fi

LATEST=$(echo "$ENTRIES" | grep -E '^(SUCCESS|FAILED)' | tail -n 1)
if [ -z "$LATEST" ]; then
    log_message "No backup result in the last ${BACKUP_MAX_AGE_HOURS}h"
    log_alert CRITICAL "No backup SUCCESS recorded in the last ${BACKUP_MAX_AGE_HOURS} hours"
elif echo "$LATEST" | grep -q '^FAILED'; then
    log_message "Latest backup result: $LATEST"
    log_alert CRITICAL "Latest backup failed: $LATEST"
else
    log_message "Latest backup result: $LATEST"
    if echo "$ENTRIES" | grep -q '^FAILED'; then
        log_trouble "A backup FAILED earlier in the last ${BACKUP_MAX_AGE_HOURS}h but the latest succeeded"
    fi
fi

if run_target systemctl is-failed --quiet "$BACKUP_UNIT"; then
    log_message "$BACKUP_UNIT is in failed state"
    log_alert CRITICAL "$BACKUP_UNIT is in a failed state"
fi

heartbeat
EOF
