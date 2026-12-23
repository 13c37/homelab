#!/bin/sh
# daily status report, sent to telegram. runs on the proxmox host (deploy/homelab-report.timer),
# which can read both halves itself: no ssh keys, no agent. install: CONTRIBUTING.md.
# homelab-report --print shows the report as plain text without sending it.

# one line per fact: ok|section|name|value, or warn|... for a problem
facts() {
  timeout 60 pct exec 100 -- sh /opt/homelab/status/status-docker.sh 2>/dev/null || echo "warn|system|docker lxc|status script failed or lxc unreachable"
  /usr/local/bin/homelab-status 2>/dev/null || echo "warn|system|proxmox|status script failed"
  n=$(curl -fsS --max-time 10 'https://api.github.com/search/issues?q=repo:13c37/homelab+is:pr+is:open+author:app/renovate' \
    | sed -n 's/.*"total_count": *\([0-9]*\).*/\1/p')
  echo "ok|updates|renovate prs|${n:-?}"
}

# facts -> telegram rich message html (https://core.telegram.org/bots/api#rich-html-style).
# the first line is all a phone notification shows, so it carries the verdict. problems come next, routine facts are folded.
render() {
  awk -F'|' '
    function esc(s) { gsub(/&/, "\\&amp;", s); gsub(/</, "\\&lt;", s); gsub(/>/, "\\&gt;", s); return s }
    function cell(s) { return "<td align=\"right\">" s "</td>" }
    NF < 4 { next }
    {
      name = esc($3); val = $0; sub(/^[^|]*\|[^|]*\|[^|]*\|/, "", val); val = esc(val)
      mark = $1 == "warn" ? "⚠️ " : ""
      if ($1 == "warn") {
        warns++; v = val
        if ($2 == "storage") { sub(/\|/, " free, ", v); v = v " full" }
        problems = problems "<li><b>" name "</b>: " v "</li>"
      }
      if ($2 == "storage") { split(val, s, "|"); storage = storage "<tr><td>" mark name "</td>" cell(s[1]) cell(s[2]) "</tr>" }
      else if ($2 == "backups") backups = backups "<tr><td>" mark name "</td>" cell(val) "</tr>"
      else if ($2 == "containers") { total++; if ($1 == "ok") { up++; list = list (list ? ", " : "") name } }
      else if ($2 == "updates") { if (val != "0") updates = updates (updates ? ", " : "") val " " name }
      else if ($1 == "ok") rest = rest "<li>" name ": " val "</li>"
    }
    END {
      printf "<h3>%s</h3>", warns ? "⚠️ homelab: " warns " problem" (warns > 1 ? "s" : "") : "✅ homelab: all good"
      if (problems) printf "<ul>%s</ul>", problems
      if (storage) printf "<table compact striped><tr><th>storage</th><th align=\"right\">free</th><th align=\"right\">full</th></tr>%s</table>", storage
      if (backups) printf "<table compact striped><tr><th>backup</th><th align=\"right\">last</th></tr>%s</table>", backups
      printf "<p><b>updates:</b> %s</p>", updates ? updates : "none"
      if (total) printf "<details><summary>%d of %d containers running</summary><p>%s</p></details>", up, total, list
      if (rest) printf "<details><summary>disks, deploys, system</summary><ul>%s</ul></details>", rest
    }'
}

plain() {
  sed -e 's:</th><th[^>]*>: | :g; s:</td><td[^>]*>: | :g' -e 's:<li>:- :g' \
      -e 's:</h3>\|</tr>\|</li>\|</p>\|</summary>:\n:g' -e 's:<table[^>]*>\|<details>:\n:g' \
    | sed -e 's/<[^>]*>//g' -e 's/&lt;/</g; s/&gt;/>/g; s/&amp;/\&/g'
}

html=$(facts | render)
[ "$1" = "--print" ] && { echo "$html" | plain; exit 0; }

# TELEGRAM_CHAT_ID comes from the unit's env file, the bot token from its credential.
token=$(tr -d "\"' \r\n" < "${CREDENTIALS_DIRECTORY:?run through systemd}/token")
[ -n "$token" ] || { echo "bot token is empty" >&2; exit 1; }
# the url goes in through stdin, so the token never shows up in the process list
send() {
  method=$1; shift
  printf 'url = "https://api.telegram.org/bot%s/%s"\n' "$token" "$method" \
    | curl -fsS --max-time 20 --retry 3 -o /dev/null -K - --data-urlencode "chat_id=${TELEGRAM_CHAT_ID:?}" "$@"
}
json=$(printf '%s' "$html" | sed 's/\\/\\\\/g; s/"/\\"/g')
send sendRichMessage --data-urlencode "rich_message={\"html\":\"$json\",\"skip_entity_detection\":true}" && exit 0
echo "rich message refused, sending plain text" >&2
send sendMessage --data-urlencode "text=$(echo "$html" | plain)"
