# Sourced by the scripts in this directory.
repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# setting NAME DEFAULT: the value from .env, else the environment, else DEFAULT.
# .env is parsed, never executed.
setting() {
  local value=""
  if [ -f "$repo_dir/.env" ]; then
    value="$(sed -n "s/^$1=//p" "$repo_dir/.env" | tail -n 1 |
      sed -E -e 's/^"(.*)"$/\1/' -e "s/^'(.*)'\$/\1/")"
  fi
  echo "${value:-${!1:-$2}}"
}
