#!/usr/bin/env bash
# Pull the private lain repo (the bot's build context) and rebuild the bot when it changed.
# Runs every 5 minutes via lain-sync.timer. Logs: journalctl -u lain-sync
# The checkout and its remote (read-only deploy key) exist only on the server.
set -euo pipefail

SRC=/opt/lain                              # checkout of the private lain repo
STACK=/opt/homelab/stacks/lain             # the stack, whose compose file builds from $SRC
STATE=/var/lib/lain-sync/built             # last commit that built and started without errors
mkdir -p "$(dirname "$STATE")"
cd "$SRC"

git fetch -q origin main
git merge -q --ff-only origin/main         # refuses if someone edited files in the checkout
NEW=$(git rev-parse HEAD)
[ "$(cat "$STATE" 2>/dev/null)" = "$NEW" ] && exit 0

cd "$STACK"
docker compose up -d --build lavamusic     # unchanged layers come from the cache, no restart then
echo "built lain at $NEW"
echo "$NEW" > "$STATE"
# each rebuild leaves build cache and an untagged old image behind; keep the disk from filling up
docker builder prune -f --max-used-space 3gb >/dev/null || echo "build cache prune failed"
docker image prune -f >/dev/null || echo "image prune failed"
