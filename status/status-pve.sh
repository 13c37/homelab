#!/bin/sh
# Read-only status of the Proxmox host for the daily report: ok|section|name|value, warn|... for a problem.
# Run by homelab-report.sh; installed by hand, see CONTRIBUTING.md.
DUMP=/mnt/hdd/backups/dump
# bytes -> "12,3 gb" (decimal comma, like windows explorer)
SIZE='function f(b,  v,u,s){ v=b/1073741824; u="gb"; if(v>=1000){v/=1024; u="tb"}
  s=sprintf(v>=100?"%.0f":(v>=10?"%.1f":"%.2f"), v); sub(/\./, ",", s); return s " " u }'
# a stopped container only counts as a problem if it should start on boot
pct list | awk 'NR>1 { print $1, $2, $NF }' | while read -r id state name; do
  if [ "$state" = running ]; then echo "ok|system|ct $id $name|running"
  elif pct config "$id" | grep -q '^onboot: 1'; then echo "warn|system|ct $id $name|$state"
  else echo "ok|system|ct $id $name|$state on purpose"
  fi
done
# only the archive counts: a failed run leaves a .log with the same name behind
pct list | awk 'NR>1 {print $1, $NF}' | while read -r id name; do
  last=$(find "$DUMP" -name "vzdump-lxc-$id-*.tar.zst" -mtime -1 2>/dev/null | sort | tail -n1)
  if [ -n "$last" ]; then
    echo "ok|backups|ct $id $name|$(date -r "$last" '+%a %d %b' | tr 'A-Z' 'a-z')"
  else
    echo "warn|backups|ct $id $name|none in 24 h"
  fi
done
df -P -B1 / | awk "$SIZE"'
  NR>1 { p=$5+0; printf "%s|storage|proxmox|%s|%d %%\n", (p>=80?"warn":"ok"), f($4), p }'
lvs --noheadings --units b --nosuffix -o lv_size,data_percent pve/data | awk "$SIZE"'
  { p=$2+0; printf "%s|storage|ssd pool|%s|%d %%\n", (p>=80?"warn":"ok"), f($1*(100-p)/100), p }'
df -P -B1 /mnt/hdd | awk "$SIZE"'
  NR>1 { p=$5+0; printf "%s|storage|hdd|%s|%d %%\n", (p>=80?"warn":"ok"), f($4), p }'
# smart health per disk: warn on a failed self-assessment or any reallocated, pending or uncorrectable sectors
lsblk -dno NAME,TYPE,ROTA | while read -r d t rota; do
  [ "$t" = disk ] || continue
  smartctl -H -A "/dev/$d" 2>/dev/null | awk -v d="$d" -v k="$([ "$rota" = 1 ] && echo hdd || echo ssd)" '
    /overall-health/ { h=$NF }
    $1 ~ /^(5|187|197|198)$/ { split($10, r, "/"); bad+=r[1] }
    $1 == 194 { t=$10 }
    $1 == 231 { life=$4+0 }
    END { printf "%s|disks|%s %s|%s%s%s%s\n", (h=="PASSED" && bad==0 ? "ok" : "warn"), k, d,
            (h=="" ? "no smart data" : "smart " tolower(h)), (bad ? ", " bad " bad sectors/errors" : ""),
            (t ? ", " t " °C" : ""), (life ? ", " life " % life left" : "") }'
done
n=$(apt list --upgradable 2>/dev/null | tail -n +2 | wc -l)
echo "ok|updates|proxmox|$n"
