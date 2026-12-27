#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib.sh
source "${SCRIPT_DIR}/scripts/lib.sh"

setup_dbus

ts="$(date +%Y%m%d-%H%M%S)"
dest="${REPO_ROOT}/backups/${ts}"
mkdir -p "${dest}"

log "Saving GNOME configuration snapshot to ${dest}..."
dconf dump /org/gnome/shell/ > "${dest}/shell.ini"
dconf dump /org/gnome/desktop/interface/ > "${dest}/interface.ini"
dconf dump /org/gnome/desktop/wm/ > "${dest}/wm.ini"
dconf dump /org/gnome/desktop/background/ > "${dest}/background.ini"
gnome-extensions list --enabled > "${dest}/enabled-extensions.txt" 2>/dev/null || true
gnome-extensions list --disabled > "${dest}/disabled-extensions.txt" 2>/dev/null || true

log "Backup complete: ${dest}"
