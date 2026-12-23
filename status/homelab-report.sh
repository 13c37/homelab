#!/bin/sh
# daily status report, sent to telegram. runs on the proxmox host (deploy/homelab-report.timer),
# which can read both halves itself: no ssh keys, no agent. install: CONTRIBUTING.md.
# homelab-report --print shows the report without sending it.
report() {
  echo "🏠 homelab · $(date '+%a %d.%m. %H:%M')"
  echo; echo "— docker —"
  timeout 60 pct exec 100 -- sh /opt/homelab/status/status-docker.sh 2>/dev/null || echo "⚠️ docker LXC unreachable"
  echo; echo "— proxmox —"
  /usr/local/bin/homelab-status 2>/dev/null || echo "⚠️ host status script failed"
  n=$(curl -fsS --max-time 10 'https://api.github.com/search/issues?q=repo:13c37/homelab+is:pr+is:open+author:app/renovate' \
    | sed -n 's/.*"total_count": *\([0-9]*\).*/\1/p')
  echo; echo "🔀 open Renovate PRs: ${n:-?}"
}

text=$(report)
[ "$1" = "--print" ] && { echo "$text"; exit 0; }

# TELEGRAM_CHAT_ID comes from the unit's env file, the bot token from its credential.
token=$(tr -d "\"' \r\n" < "${CREDENTIALS_DIRECTORY:?run through systemd}/token")
[ -n "$token" ] || { echo "bot token is empty" >&2; exit 1; }
# the url goes in through stdin, so the token never shows up in the process list
printf 'url = "https://api.telegram.org/bot%s/sendMessage"\n' "$token" \
  | curl -fsS --max-time 20 --retry 3 -o /dev/null -K - \
      --data-urlencode "chat_id=${TELEGRAM_CHAT_ID:?}" --data-urlencode "text=$text"
