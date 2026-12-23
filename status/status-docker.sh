#!/bin/sh
# Read-only status of the Docker LXC for the daily report: ok|section|name|value, warn|... for a problem.
# Run by homelab-report.sh from the proxmox host.
docker ps -a --format '{{.Names}}|{{.Status}}' | sort | while IFS='|' read -r n s; do
  case "$s" in
    *unhealthy*) m=warn ;;
    Up*Paused*) m=warn ;;
    Up*) m=ok ;;
    *) m=warn ;;
  esac
  echo "$m|containers|$n|$s"
done
df -P -B1 / | awk 'function f(b,  v,u,s){ v=b/1073741824; u="gb"; if(v>=1000){v/=1024; u="tb"}
  s=sprintf(v>=100?"%.0f":(v>=10?"%.1f":"%.2f"), v); sub(/\./, ",", s); return s " " u }
  NR>1 { p=$5+0; printf "%s|storage|docker|%s|%d %%\n", (p>=80?"warn":"ok"), f($4), p }'
if systemctl is-failed -q homelab-deploy.service; then
  echo "warn|deploys|auto-deploy|failed (journalctl -u homelab-deploy)"
else
  echo "ok|deploys|homelab|$(git -C /opt/homelab log -1 --format='%h %s')"
fi
if systemctl is-failed -q lain-sync.service; then
  echo "warn|deploys|lain auto-deploy|failed (journalctl -u lain-sync)"
else
  echo "ok|deploys|lain|$(git -C /opt/lain log -1 --format='%h %s')"
fi
failed=$(systemctl --failed --no-legend --plain | awk '{printf "%s%s", s, $1; s=" "}')
if [ -n "$failed" ]; then
  echo "warn|system|failed units|$failed"
else
  echo "ok|system|failed units|none"
fi
db=/opt/homelab/stacks/lain/data/lavamusic-pgdata   # files only: never open the pglite db from a second process
if [ -f "$db/PG_VERSION" ]; then
  echo "ok|system|lain db|$(du -sh "$db" | cut -f1)"
else
  echo "warn|system|lain db|missing ($db)"
fi
bw=/media/backups/bitwarden          # weekly export from the pc, see bitwarden/export.ps1
last=$(find "$bw" -maxdepth 1 -name 'bitwarden-*.json' 2>/dev/null | sort | tail -1)
if [ -n "$last" ] && [ -n "$(find "$last" -mtime -8)" ]; then
  echo "ok|backups|bitwarden|$(date -d "$(basename "$last" .json | cut -d- -f2-)" '+%a %d %b' | tr 'A-Z' 'a-z')"
else
  echo "warn|backups|bitwarden|${last:+last $(basename "$last" .json | cut -d- -f2-), }none in 8 days"
fi
mark=/media/backups/server-copy/last-ok.txt   # written by the pc after a good copy, see backup/pull.ps1
if [ -n "$(find "$mark" -mtime -8 2>/dev/null)" ]; then
  echo "ok|backups|copy on the pc|$(date -r "$mark" '+%a %d %b' | tr 'A-Z' 'a-z')"
else
  echo "warn|backups|copy on the pc|none in 8 days"
fi
n=$(apt list --upgradable 2>/dev/null | tail -n +2 | wc -l)
echo "ok|updates|docker lxc|$n"
