sudo tee /usr/local/bin/team3-monitor/status.sh >/dev/null <<'EOF'
#!/bin/bash
# status.sh - quick view for the daily operator check and for screenshots.
. "$(dirname "$(readlink -f "$0")")/common.sh"
echo "== Timers =="
systemctl list-timers 'team3-*' --no-pager
echo; echo "== Last 5 alerts =="
tail -n 5 "$ALERT_FILE"
echo; echo "== Last health result =="
grep 'HEALTH' "$LOG_FILE" | tail -n 1
echo; echo "== Open follow-up items (last 5) =="
tail -n 5 "$TICKET_FILE"
EOF