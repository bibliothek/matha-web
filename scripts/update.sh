#!/usr/bin/env bash
# Fast-forwards the checkout to pick up tag bumps in images.yml, pulls those
# images and recreates the services whose image changed; the rest keep running.
# Safe to run from cron.
set -euo pipefail

cd "$(dirname "$0")/.."

echo "=== $(date '+%Y-%m-%dT%H:%M:%S%z')"
finished() {
  local rc=$?
  echo "=== finished $(date '+%Y-%m-%dT%H:%M:%S%z') (exit $rc, ${SECONDS}s)"
}
trap finished EXIT

# Pull as the checkout's owner: git refuses a repo owned by another user.
as_owner=()
[ "$(id -u)" -eq 0 ] && as_owner=(runuser -u "$(stat -c %U .)" --)
"${as_owner[@]}" git pull -q --ff-only
docker compose pull -q --ignore-pull-failures
# Ownership must match the uids in docker-compose.yml before containers start.
[ "$(id -u)" -eq 0 ] && ./scripts/init-dirs.sh >/dev/null
docker compose up -d
docker image prune -f
