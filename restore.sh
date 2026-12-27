#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib.sh
source "${SCRIPT_DIR}/scripts/lib.sh"

setup_dbus

if [[ $# -ge 1 ]]; then
  src="$1"
  if [[ ! -d "${src}" ]]; then
    err "Backup directory not found: ${src}"
    exit 1
  fi
  log "Restoring GNOME settings from ${src}..."
  [[ -f "${src}/shell.ini" ]] && dconf load /org/gnome/shell/ < "${src}/shell.ini"
  [[ -f "${src}/interface.ini" ]] && dconf load /org/gnome/desktop/interface/ < "${src}/interface.ini"
  [[ -f "${src}/wm.ini" ]] && dconf load /org/gnome/desktop/wm/ < "${src}/wm.ini"
  [[ -f "${src}/background.ini" ]] && dconf load /org/gnome/desktop/background/ < "${src}/background.ini"
  log "Restore from backup complete. Log out and back in if shell extensions changed."
  exit 0
fi

log "Restoring clean Ubuntu defaults..."
while IFS= read -r uuid; do
  gnome-extensions disable "${uuid}" >/dev/null 2>&1 || true
done < <(read_extension_uuids)

dconf reset -f /org/gnome/shell/extensions/dash-to-dock/ || true
dconf reset -f /org/gnome/shell/extensions/hidetopbar/ || true

gsettings set org.gnome.shell disabled-extensions "@as []"
gsettings set org.gnome.shell enabled-extensions "@as []"
gnome-extensions enable ding@rastersoft.com >/dev/null 2>&1 || true
gnome-extensions enable ubuntu-dock@ubuntu.com >/dev/null 2>&1 || true

gsettings set org.gnome.desktop.wm.keybindings activate-window-menu "['<Alt>space']"
gsettings set org.gnome.desktop.wm.preferences button-layout 'appmenu:close'
gsettings set org.gnome.desktop.interface icon-theme 'Yaru'

rm -f "${HOME}/.local/share/nautilus-python/extensions/open-in-vscode.py"
if command -v nautilus >/dev/null 2>&1; then
  nautilus -q >/dev/null 2>&1 || true
fi

log "Clean Ubuntu defaults restored. Log out and back in if needed."
