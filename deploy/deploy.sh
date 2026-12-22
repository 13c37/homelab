#!/usr/bin/env bash
# Pull main and redeploy every stack whose files changed since the last successful deploy.
# Runs every 5 minutes via homelab-deploy.timer. Logs: journalctl -u homelab-deploy
set -euo pipefail

REPO=/opt/homelab
STATE=/var/lib/homelab-deploy/deployed     # last commit that was deployed
FAILED=/var/lib/homelab-deploy/failed      # one file per stack that failed: the commit it still runs
LOCK=/run/lock/homelab-compose.lock        # shared with lain-sync.sh, both run compose on the lain stack
mkdir -p "$FAILED"
cd "$REPO"

git fetch -q origin main
git merge -q --ff-only origin/main         # refuses if someone edited files on the server
NEW=$(git rev-parse HEAD)
LAST=$(cat "$STATE" 2>/dev/null || echo "$NEW")
[ "$LAST" = "$NEW" ] && [ -z "$(ls "$FAILED")" ] && { echo "$NEW" > "$STATE"; exit 0; }

# after a history rewrite the last deployed commit no longer exists; the files are the same,
# so there is nothing to redeploy
if ! git cat-file -e "$LAST^{commit}" 2>/dev/null; then
  echo "last deployed commit $LAST is gone, taking $NEW as deployed"
  echo "$NEW" > "$STATE"; exit 0
fi

exec 9>"$LOCK"
flock -w 1800 9 || { echo "FAILED: another compose run still holds the lock" >&2; exit 1; }

# compose does not notice a changed config file behind a bind mount. prints the services
# that have to be recreated for the changed files on stdin (site: always the whole stack, see below)
stale_services() {
  while read -r f; do
    case "$f" in
      stacks/lain/Lavalink/application.yml) echo lavalink ;;
      stacks/lain/searxng/settings.yml) echo searxng ;;
    esac
  done
}

fail=0
for s in $( { git diff --name-only "$LAST" "$NEW" -- stacks/ | cut -d/ -f2; ls "$FAILED"; } | sort -u); do
  if [ ! -f "stacks/$s/compose.yaml" ]; then
    echo "skipping $s: no compose.yaml any more, containers it had keep running until removed by hand"
    rm -f "$FAILED/$s"; continue
  fi
  from=$(cat "$FAILED/$s" 2>/dev/null || echo "$LAST")
  echo "deploying $s ($from -> $NEW)"
  # a failed stack's commit can be gone after a history rewrite: treat all its files as changed then
  stale=$( { git diff --name-only "$from" "$NEW" -- "stacks/$s/" 2>/dev/null || git ls-files "stacks/$s/"; } | stale_services)
  extra=""
  [ "$s" = site ] && extra="--force-recreate"   # a changed Caddyfile alone would not restart caddy
  if (cd "stacks/$s" && docker compose pull -q && docker compose up -d --remove-orphans $extra \
      && { [ -z "$stale" ] || docker compose up -d --no-deps --force-recreate $stale; }); then
    rm -f "$FAILED/$s"
  else
    echo "FAILED: $s" >&2; fail=1
    echo "$from" > "$FAILED/$s"               # only this stack is retried on the next run
  fi
done

echo "$NEW" > "$STATE"
exit "$fail"
