sudo tee /usr/local/bin/team3-monitor/check_disk.sh >/dev/null <<'EOF'
#!/bin/bash
# check_disk.sh - disk space and inode usage against warning/critical thresholds.
# Run with --deep for the weekly storage review (report only, no alerts).
. "$(dirname "$(readlink -f "$0")")/common.sh"

if [ "$1" = "--deep" ]; then
    log_message "Weekly storage review: largest items under /var/log"
    du -xk --max-depth=1 /var/log 2>/dev/null | sort -rn | head -10 | while read -r kb path; do
        log_message "  ${kb} KB  $path"
    done
    log_message "Journal usage: $(journalctl --disk-usage 2>/dev/null)"
    heartbeat check_disk_deep
    exit 0
fi

evaluate() {   # $1=mount  $2=what  $3=percent
    local mount="$1" what="$2" pct="$3"
    if [ "$pct" -ge "$DISK_CRIT" ]; then
        log_message "$mount $what at ${pct}% (CRITICAL, limit ${DISK_CRIT}%)"
        log_alert CRITICAL "$mount $what usage is ${pct}% (critical threshold ${DISK_CRIT}%)"
    elif [ "$pct" -ge "$DISK_WARN" ]; then
        log_message "$mount $what at ${pct}% (WARNING, limit ${DISK_WARN}%)"
        log_alert WARNING "$mount $what usage is ${pct}% (warning threshold ${DISK_WARN}%)"
    else
        log_message "$mount $what at ${pct}% (ok)"
    fi
}

for m in "${DISK_MOUNTS[@]}"; do
    if [ ! -d "$m" ]; then
        log_message "$m does not exist, skipped"
        log_trouble "Disk check path $m does not exist on this host"
        continue
    fi
    pct=$(df --output=pcent "$m" 2>/dev/null | tail -n 1 | tr -dc '0-9')
    ipct=$(df --output=ipcent "$m" 2>/dev/null | tail -n 1 | tr -dc '0-9')
    [ -n "$pct" ]  && evaluate "$m" "space" "$pct"
    [ -n "$ipct" ] && evaluate "$m" "inode" "$ipct"   # some filesystems report no inode %
done

heartbeat
EOF