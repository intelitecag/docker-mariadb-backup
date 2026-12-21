#!/bin/sh
# Healthcheck: crond muss laufen, und die letzte gelungene Sicherung darf nicht aelter
# als BACKUP_MAX_AGE_HOURS sein. Gibt es noch keine, gilt dieselbe Frist ab Containerstart.
set -eu

MAX_AGE_HOURS="${BACKUP_MAX_AGE_HOURS:-26}"
STATUS_FILE="/backup/.last_success"
START_FILE="/tmp/container_started"

if ! pgrep -f "crond -f" >/dev/null; then
    echo "unhealthy: crond is not running"
    exit 1
fi

case "${MAX_AGE_HOURS}" in
    ''|*[!0-9]*)
        echo "unhealthy: BACKUP_MAX_AGE_HOURS must be a whole number of hours, got '${MAX_AGE_HOURS}'"
        exit 1
        ;;
esac

NOW="$(date +%s)"
MAX_AGE=$((MAX_AGE_HOURS * 3600))

if [ -f "${STATUS_FILE}" ]; then
    AGE=$((NOW - $(stat -c %Y "${STATUS_FILE}")))
    if [ "${AGE}" -gt "${MAX_AGE}" ]; then
        echo "unhealthy: last successful backup is $((AGE / 3600)) h old (limit ${MAX_AGE_HOURS} h)"
        exit 1
    fi
    echo "healthy: last successful backup $((AGE / 3600)) h ago"
    exit 0
fi

STARTED="$(cat "${START_FILE}" 2>/dev/null || echo "${NOW}")"
AGE=$((NOW - STARTED))
if [ "${AGE}" -gt "${MAX_AGE}" ]; then
    echo "unhealthy: no successful backup since container start $((AGE / 3600)) h ago (limit ${MAX_AGE_HOURS} h)"
    exit 1
fi
echo "healthy: no successful backup yet, container started $((AGE / 3600)) h ago"
exit 0
