#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "${SCRIPT_DIR}/lib.sh"

setup_dbus

DCONF_DIR="${REPO_ROOT}/config/dconf"

load_ini() {
  local path="$1"
  local file="$2"
  if [[ -f "${file}" ]]; then
    log "Loading dconf ${path} <- $(basename "${file}")"
    dconf load "${path}" < "${file}"
  else
    warn "Missing ${file}, skipping."
  fi
}

# Remove legacy incompatible extensions if still present
for legacy_ext in dash2dock-lite@icedman.github.com compiz-alike-magic-lamp-effect@hermes83.github.com magnific-launcher@gilsonf; do
  if [[ -d "${HOME}/.local/share/gnome-shell/extensions/${legacy_ext}" ]]; then
    log "Disabling and removing legacy extension ${legacy_ext}..."
    gnome-extensions disable "${legacy_ext}" >/dev/null 2>&1 || true
    gnome-extensions uninstall "${legacy_ext}" >/dev/null 2>&1 || true
    rm -rf "${HOME}/.local/share/gnome-shell/extensions/${legacy_ext}"
  else
    gnome-extensions disable "${legacy_ext}" >/dev/null 2>&1 || true
  fi
done

# Core desktop & extension state
load_ini "/org/gnome/desktop/" "${DCONF_DIR}/desktop.ini"
load_ini "/org/gnome/shell/" "${DCONF_DIR}/extensions-state.ini"

# Extension configurations (stable, always-autohide Finder + Dock, no conflicts)
load_ini "/org/gnome/shell/extensions/dash-to-dock/" "${DCONF_DIR}/ubuntu-dock.ini"
load_ini "/org/gnome/shell/extensions/kiwi/" "${DCONF_DIR}/kiwi.ini"
load_ini "/org/gnome/shell/extensions/kiwimenu/" "${DCONF_DIR}/kiwimenu.ini"
load_ini "/org/gnome/shell/extensions/blur-my-shell/" "${DCONF_DIR}/blur-my-shell.ini"
load_ini "/org/gnome/shell/extensions/spotlight/" "${DCONF_DIR}/spotlight.ini"
load_ini "/org/gnome/shell/extensions/hidetopbar/" "${DCONF_DIR}/hidetopbar.ini"

# If MacTahoe is unavailable and WhiteSur fallback is installed, switch icon-theme accordingly.
if [[ ! -f "${HOME}/.local/share/icons/MacTahoe/index.theme" && -f "${HOME}/.local/share/icons/WhiteSur/index.theme" ]]; then
  warn "MacTahoe not found; switching icon-theme to WhiteSur fallback."
  gsettings set org.gnome.desktop.interface icon-theme 'WhiteSur'
fi

# Best-effort live disable of desktop icons & stock ubuntu-dock (replaced by patched dash-to-dock)
for default_ext in ding@rastersoft.com ubuntu-dock@ubuntu.com; do
  if gnome-extensions disable "${default_ext}" >/dev/null 2>&1; then
    log "Disabled ${default_ext}"
  else
    warn "Could not disable ${default_ext} live (already disabled or will apply on next login)."
  fi
done

# Enable user extensions if already registered with GNOME Shell; otherwise notify about Wayland re-login
registered="$(gnome-extensions list 2>/dev/null || true)"
pending_relogin=0
while IFS= read -r uuid; do
  if printf '%s\n' "${registered}" | grep -Fxq "${uuid}"; then
    if gnome-extensions enable "${uuid}" >/dev/null 2>&1; then
      log "Enabled ${uuid}"
    else
      warn "gnome-extensions enable failed for ${uuid}; it is pre-enabled in dconf."
      pending_relogin=1
    fi
  else
    warn "${uuid} is installed but not yet registered by the running Wayland GNOME Shell."
    pending_relogin=1
  fi
done < <(read_extension_uuids)

if (( pending_relogin != 0 )); then
  warn "dconf has pre-enabled all extensions. On Wayland, log out and log back in once to load newly installed extensions."
fi

log "dconf configuration applied."
