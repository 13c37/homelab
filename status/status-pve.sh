#!/bin/sh
# Read-only status of the Proxmox host for the daily report.
# Run by homelab-report.sh; installed by hand, see CONTRIBUTING.md.
DUMP=/mnt/hdd/backups/dump
# bytes -> "12,3 GB" (decimal comma, like windows explorer)
SIZE='function f(b,  v,u,s){ v=b/1073741824; u="GB"; if(v>=1000){v/=1024; u="TB"}
  s=sprintf(v>=100?"%.0f":(v>=10?"%.1f":"%.2f"), v); sub(/\./, ",", s); return s " " u }'
# a stopped container only counts as a problem if it should start on boot
pct list | awk 'NR>1 { print $1, $2, $NF }' | while read -r id state name; do
  if [ "$state" = running ]; then echo "✅ CT $id $name: running"
  elif pct config "$id" | grep -q '^onboot: 1'; then echo "⚠️ CT $id $name: $state"
  else echo "✅ CT $id $name: $state on purpose"
  fi
done
# only the archive counts: a failed run leaves a .log with the same name behind
for id in $(pct list | awk 'NR>1 {print $1}'); do
  if [ -n "$(find "$DUMP" -name "vzdump-lxc-$id-*.tar.zst" -mtime -1 2>/dev/null | head -n1)" ]; then
    echo "✅ backup CT $id: within 24 h"
  else
    echo "⚠️ backup CT $id: none in the last 24 h"
  fi
done
echo "💾 Devices and drives"
df -P -B1 / | awk "$SIZE"'
  NR>1 { p=$5+0; printf "%s Proxmox system (/): %s free of %s\n", (p>=80?"⚠️":"✅"), f($4), f($2) }'
lvs --noheadings --units b --nosuffix -o lv_size,data_percent pve/data | awk "$SIZE"'
  { p=$2+0; printf "%s SSD pool (containers): %s free of %s\n", (p>=80?"⚠️":"✅"), f($1*(100-p)/100), f($1) }'
df -P -B1 /mnt/hdd | awk "$SIZE"'
  NR>1 { p=$5+0; printf "%s HDD (media + backups): %s free of %s\n", (p>=80?"⚠️":"✅"), f($4), f($2) }'
# smart health per disk: ⚠️ on a failed self-assessment or any reallocated, pending or uncorrectable sectors
lsblk -dno NAME,TYPE,ROTA | while read -r d t rota; do
  [ "$t" = disk ] || continue
  smartctl -H -A "/dev/$d" 2>/dev/null | awk -v d="$d" -v k="$([ "$rota" = 1 ] && echo HDD || echo SSD)" '
    /overall-health/ { h=$NF }
    $1 ~ /^(5|187|197|198)$/ { split($10, r, "/"); bad+=r[1] }
    $1 == 194 { t=$10 }
    $1 == 231 { life=$4+0 }
    END { printf "%s %s %s: %s%s%s%s\n", (h=="PASSED" && bad==0 ? "✅" : "⚠️"), k, d,
            (h=="" ? "no smart data" : "smart " tolower(h)), (bad ? ", " bad " bad sectors/errors" : ""),
            (t ? ", " t " °C" : ""), (life ? ", " life " % life left" : "") }'
done
n=$(apt list --upgradable 2>/dev/null | tail -n +2 | wc -l)
echo "📦 Proxmox updates pending: $n"
