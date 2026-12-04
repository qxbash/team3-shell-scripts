sudo tee /usr/local/bin/team3-monitor/check_website.sh >/dev/null <<'EOF'
#!/bin/bash
# check_website.sh - checks that the website answers with an expected HTTP status.
. "$(dirname "$(readlink -f "$0")")/common.sh"

describe_failure() {   # $1 = HTTP code, $2 = curl exit code
    if [ "$2" -ne 0 ]; then
        case "$2" in
            6)  echo "DNS lookup failed" ;;
            7)  echo "connection refused (nothing listening)" ;;
            28) echo "timed out after ${WEBSITE_TIMEOUT}s" ;;
            35|51|58|60|77) echo "TLS/certificate error (curl exit $2)" ;;
            *)  echo "curl failed (exit $2)" ;;
        esac
        return
    fi
    case "$1" in
        403) echo "403 Forbidden" ;;
        404) echo "404 Not Found" ;;
        495) echo "495 Certificate Error" ;;
        500) echo "500 Internal Server Error" ;;
        502|503|504) echo "service unavailable (HTTP $1)" ;;
        *)   echo "unexpected HTTP status $1" ;;
    esac
}

STATUS=$(curl -s -o /dev/null -w '%{http_code}' --max-time "$WEBSITE_TIMEOUT" "$WEBSITE_URL")
RC=$?

OK=0
if [ "$RC" -eq 0 ]; then
    for code in $WEBSITE_OK_CODES; do
        [ "$STATUS" = "$code" ] && OK=1
    done
fi

if [ "$OK" -eq 1 ]; then
    log_message "$WEBSITE_URL is up (HTTP $STATUS)"       # success: log only, no alert
else
    WHY=$(describe_failure "$STATUS" "$RC")
    log_message "$WEBSITE_URL check failed: $WHY"
    log_alert CRITICAL "$WEBSITE_URL check failed: $WHY"
fi

heartbeat
EOF