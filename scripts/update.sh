#!/usr/bin/env bash
# Fast-forwards the checkout to pick up image bumps in images.yml, pulls those
# images and recreates the services whose image changed; the rest keep running.
# Safe to run from cron.
set -euo pipefail

. "$(dirname "$0")/common.sh"
cd "$repo_dir"

echo "=== $(date '+%Y-%m-%dT%H:%M:%S%z')"
finished() {
  local rc=$?
  echo "=== finished $(date '+%Y-%m-%dT%H:%M:%S%z') (exit $rc, ${SECONDS}s)"
}
trap finished EXIT

# Only image bumps deploy unattended. Everything else in this repo decides what
# runs as root on this host, so it waits for a reviewed, manual `git pull`.
pin='    image: (mthaller/[a-z]+:[0-9a-f]{40}|cloudflare/cloudflared:[0-9.]+)@sha256:[0-9a-f]{64}'
# images.yml with the image references blanked: must not change in a bump.
skeleton() { git show "$1:images.yml" | sed -E 's/^(    image: ).*/\1/'; }

# Run git as the checkout's owner: git refuses a repo owned by another user.
as_owner=(command)
[ "$(id -u)" -eq 0 ] && as_owner=(runuser -u "$(stat -c %U .)" --)
git() { "${as_owner[@]}" git "$@"; }

git fetch -q
incoming="$(git diff --no-renames --name-only 'HEAD...@{u}')"
if [ -n "$incoming" ]; then
  unpinned="$(git show '@{u}:images.yml' | grep -E '^    image: ' | grep -vE "^$pin\$" || true)"
  if [ "$incoming" != images.yml ] || [ -n "$unpinned" ] ||
     [ "$(skeleton HEAD)" != "$(skeleton '@{u}')" ]; then
    echo "upstream changes more than image pins; review them, then git pull by hand:" >&2
    git diff --no-renames --stat 'HEAD...@{u}' >&2
    exit 1
  fi
  git merge -q --ff-only '@{u}'
fi

docker compose pull -q --ignore-pull-failures
# Ownership must match the uids in docker-compose.yml before containers start.
[ "$(id -u)" -eq 0 ] && ./scripts/init-dirs.sh >/dev/null
docker compose up -d
docker image prune -f
