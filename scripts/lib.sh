#!/usr/bin/env bash
# Shared helper functions for customize-ubuntu scripts.

log()  { printf '[customize-ubuntu] %s\n' "$*"; }
warn() { printf '[customize-ubuntu][WARN] %s\n' "$*" >&2; }
err()  { printf '[customize-ubuntu][ERROR] %s\n' "$*" >&2; }

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export REPO_ROOT

setup_dbus() {
  if [[ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ]]; then
    local bus="/run/user/$(id -u)/bus"
    if [[ -S "$bus" ]]; then
      export DBUS_SESSION_BUS_ADDRESS="unix:path=${bus}"
    fi
  fi
}

setup_proxy() {
  if [[ -z "${HTTP_PROXY:-}" && -z "${HTTPS_PROXY:-}" && -z "${http_proxy:-}" && -z "${https_proxy:-}" ]]; then
    if python3 -c 'import socket; s=socket.create_connection(("127.0.0.1",7892),1); s.close()' >/dev/null 2>&1; then
      export HTTP_PROXY="http://127.0.0.1:7892"
      export HTTPS_PROXY="http://127.0.0.1:7892"
      export http_proxy="$HTTP_PROXY"
      export https_proxy="$HTTPS_PROXY"
      log "Using detected local proxy http://127.0.0.1:7892"
    fi
  fi
}

gnome_major_version() {
  local raw
  raw="$(gnome-shell --version 2>/dev/null || true)"
  if [[ "$raw" =~ ([0-9]+) ]]; then
    printf '%s\n' "${BASH_REMATCH[1]}"
    return 0
  fi
  return 1
}

read_extension_uuids() {
  local file="${REPO_ROOT}/config/extensions.txt"
  while IFS= read -r line || [[ -n "$line" ]]; do
    line="${line%%#*}"
    line="$(printf '%s' "$line" | xargs)"
    [[ -n "$line" ]] && printf '%s\n' "$line"
  done < "$file"
}
