#!/usr/bin/env bash
# Pull the private site repo and copy its web files into the site stack's www/.
# Runs every minute via site-sync.timer. Logs: journalctl -u site-sync
# The checkout and its remote (read-only deploy key) exist only on the server.
# Caddy serves www/ live from a bind mount, so no container restart is needed;
# files are replaced in place (never the directory itself, that would detach the mount).
set -euo pipefail

SRC=/opt/site                              # checkout of the private site repo
DST=/opt/homelab/stacks/site/www           # gitignored in this repo, served as /srv
STATE=/var/lib/site-sync/synced            # last commit copied without errors
SERVE='\.(html|css|js|svg|png|jpe?g|webp|mp4|gif|ico|woff2?)$'  # allowlist: readme, ci, renovate.json, notes stay private
mkdir -p "$(dirname "$STATE")"
cd "$SRC"

git fetch -q origin main
git merge -q --ff-only origin/main         # refuses if someone edited files in the checkout
NEW=$(git rev-parse HEAD)
[ "$(cat "$STATE" 2>/dev/null)" = "$NEW" ] && exit 0

# files of the commit itself (not the working tree), no dot-files or dot-dirs
mapfile -t files < <(git ls-tree -r --name-only "$NEW" | grep -Ev '(^|/)\.' | grep -Ei "$SERVE")
[ "${#files[@]}" -gt 0 ] && printf '%s\n' "${files[@]}" | grep -qx index.html \
  || { echo "FAILED: no index.html in $NEW, not touching $DST" >&2; exit 1; }

changed=0
for f in "${files[@]}"; do
  git show "$NEW:$f" | cmp -s - "$DST/$f" && continue
  mkdir -p "$DST/$(dirname "$f")"
  git show "$NEW:$f" > "$DST/$f.sync-tmp"
  chown root:root "$DST/$f.sync-tmp"; chmod 644 "$DST/$f.sync-tmp"
  mv -f "$DST/$f.sync-tmp" "$DST/$f"       # atomic per file: no half-written page
  echo "updated $f"; changed=1
done

# remove files that are no longer in the repo
while IFS= read -r -d '' f; do
  f=${f#"$DST"/}
  printf '%s\n' "${files[@]}" | grep -qxF "$f" && continue
  rm -f "$DST/$f"; echo "removed $f"; changed=1
done < <(find "$DST" -type f -print0)

[ "$changed" = 1 ] && echo "synced site to $NEW"
echo "$NEW" > "$STATE"
