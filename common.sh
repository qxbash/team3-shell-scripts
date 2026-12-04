sudo tee /usr/local/bin/team3-monitor/common.sh >/dev/null <<'EOF'
#!/bin/bash
# common.sh - shared settings and helper functions for the Team 3 monitoring scripts.
# This file is SOURCED by the other scripts. Do not run it directly.

SCRIPT_NAME="$(basename "$0" .sh)"

# ---- Defaults (override any of these in /etc/team3-monitor/monitor.conf) ----
CONF_FILE="${TEAM3_CONF:-/etc/team3-monitor/monitor.conf}"
LOG_DIR="${TEAM3_LOG_DIR:-/var/log/team3-monitor}"
STATE_DIR="${TEAM3_STATE_DIR:-/var/lib/team3-monitor}"

# service_monitor.sh: "unit_name:restart_flag" (1 = try to restart, 0 = alert only)
SERVICES=("sshd:1" "smb:1" "httpd:1")

# check_website.sh
WEBSITE_URL="http://localhost/"
WEBSITE_OK_CODES="200"          # space separated, e.g. "200 301"
WEBSITE_TIMEOUT=10

# check_disk.sh (PROPOSED values, pending client confirmation; matches Team 2)
DISK_WARN=80
DISK_CRIT=90
DISK_MOUNTS=("/")               # add "/srv" "/backup" after the Team 2 merge

# check_remote.sh (planned integration with Team 1; off until a network path exists)
REMOTE_ENABLED=0
REMOTE_CHECKS=("ipa1-ssh:ipa1.lab.test:22" "ipa1-https:ipa1.lab.test:443")  # name:host:port
REMOTE_TIMEOUT=5
REMOTE_SSH_TARGET=""            # e.g. team3.monitor@ipa1.lab.test (optional login check)
REMOTE_SSH_KEY="/etc/team3-monitor/id_ed25519"
REMOTE_KNOWN_HOSTS="/etc/team3-monitor/known_hosts"

# check_backup.sh (planned integration with Team 2; off until a path exists)
BACKUP_ENABLED=0
BACKUP_TAG="brookside-backup"
BACKUP_UNIT="brookside-backup.service"
BACKUP_MAX_AGE_HOURS=26
BACKUP_SSH_TARGET=""            # empty = read the local journal; else user@host

# monitor_health.sh: "script_name:max_age_seconds" of the last heartbeat
HEALTH_CHECKS=(
    "service_monitor:900"
    "check_website:900"
    "check_remote:900"
    "check_disk:93600"
    "check_disk_deep:700000"
    "check_backup:7200"
)

# ---- Load site configuration, then derive paths from it ----
[ -r "$CONF_FILE" ] && . "$CONF_FILE"
LOG_FILE="$LOG_DIR/monitor.log"          # everything the scripts do
ALERT_FILE="$LOG_DIR/alert.log"          # urgent items only (what Elliot/Dana see)
TICKET_FILE="$LOG_DIR/to_investigate.log" # non-urgent follow-up items

# ---- Must run as root (writes /var/log, restarts services) ----
if [ "$(id -u)" -ne 0 ] && [ -z "$TEAM3_TEST" ]; then
    echo "$SCRIPT_NAME: run as root (use sudo)" >&2
    exit 1
fi

mkdir -p "$LOG_DIR" "$STATE_DIR"
for f in "$LOG_FILE" "$ALERT_FILE" "$TICKET_FILE"; do
    if [ ! -f "$f" ]; then
        touch "$f"
        chmod 644 "$f"
    fi
done

timestamp() { date '+%Y-%m-%d %H:%M:%S'; }

log_message() {
    printf '%s - [%s] %s\n' "$(timestamp)" "$SCRIPT_NAME" "$1" >> "$LOG_FILE"
}

log_trouble() {
    printf '%s - [%s] %s\n' "$(timestamp)" "$SCRIPT_NAME" "$1" >> "$TICKET_FILE"
}

# usage: log_alert CRITICAL|WARNING "message"
log_alert() {
    local severity="$1"; shift
    printf '%s - %s [%s] %s\n' "$(timestamp)" "$severity" "$SCRIPT_NAME" "$*" >> "$ALERT_FILE"
    log_message "ALERT $severity: $*"
}

# Records "this check ran to completion" for monitor_health.sh
heartbeat() {
    date +%s > "$STATE_DIR/${1:-$SCRIPT_NAME}.last"
}
EOF