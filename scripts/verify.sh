#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "${SCRIPT_DIR}/lib.sh"

setup_dbus

GNOME_MAJOR="$(gnome_major_version)"
EXT_DIR="${HOME}/.local/share/gnome-shell/extensions"
failures=0

ok()   { printf '  [PASS] %s\n' "$*"; }
fail() { printf '  [FAIL] %s\n' "$*" >&2; failures=$((failures + 1)); }
info() { printf '  [INFO] %s\n' "$*"; }

log "1. Checking installed GNOME ${GNOME_MAJOR} extensions..."
while IFS= read -r uuid; do
  dir="${EXT_DIR}/${uuid}"
  if [[ -f "${dir}/metadata.json" ]]; then
    if python3 - "${dir}/metadata.json" "${GNOME_MAJOR}" <<'PY'
import json, sys
meta = json.load(open(sys.argv[1], encoding="utf-8"))
sv = [str(v) for v in meta.get("shell-version", [])]
sys.exit(0 if sys.argv[2] in sv else 1)
PY
    then
      ok "${uuid} installed (supports GNOME ${GNOME_MAJOR})"
    else
      fail "${uuid} metadata.json does not declare GNOME ${GNOME_MAJOR}"
    fi
  else
    fail "${uuid} missing ${dir}/metadata.json"
  fi
  if [[ -d "${dir}/schemas" ]]; then
    if [[ -f "${dir}/schemas/gschemas.compiled" ]]; then
      ok "${uuid} schemas compiled"
    else
      fail "${uuid} missing schemas/gschemas.compiled"
    fi
  fi
done < <(read_extension_uuids)

log "2. Checking icon theme..."
cur_icon="$(gsettings get org.gnome.desktop.interface icon-theme)"
if [[ "${cur_icon}" == "'MacTahoe'" && -f "${HOME}/.local/share/icons/MacTahoe/index.theme" ]]; then
  ok "icon-theme is 'MacTahoe' and installed in ~/.local/share/icons/MacTahoe"
elif [[ "${cur_icon}" == "'WhiteSur'" && -f "${HOME}/.local/share/icons/WhiteSur/index.theme" ]]; then
  ok "icon-theme is 'WhiteSur' (fallback) and installed in ~/.local/share/icons/WhiteSur"
else
  fail "icon-theme is ${cur_icon} or theme directory missing"
fi

log "3. Checking desktop / window / keybinding settings..."
awm="$(gsettings get org.gnome.desktop.wm.keybindings activate-window-menu)"
if [[ "${awm}" == "@as []" ]]; then
  ok "activate-window-menu cleared (${awm})"
else
  fail "activate-window-menu expected @as [], got ${awm}"
fi

sp_sc="$(dconf read /org/gnome/shell/extensions/spotlight/toggle-shortcut || true)"
if [[ "${sp_sc}" == "['<Alt>space']" ]]; then
  ok "spotlight toggle-shortcut is ${sp_sc}"
else
  fail "spotlight toggle-shortcut expected ['<Alt>space'], got ${sp_sc:-<unset>}"
fi

bl="$(gsettings get org.gnome.desktop.wm.preferences button-layout)"
if [[ "${bl}" == "'close,minimize,maximize:'" ]]; then
  ok "button-layout is ${bl}"
else
  fail "button-layout expected 'close,minimize,maximize:', got ${bl}"
fi

log "4. Checking enabled / disabled extensions in dconf..."
disabled_list="$(dconf read /org/gnome/shell/disabled-extensions || true)"
enabled_list="$(dconf read /org/gnome/shell/enabled-extensions || true)"
for ext in ding@rastersoft.com ubuntu-dock@ubuntu.com; do
  if [[ "${disabled_list}" == *"'${ext}'"* ]]; then
    ok "${ext} is in disabled-extensions"
  else
    fail "${ext} missing from disabled-extensions (${disabled_list})"
  fi
done
while IFS= read -r uuid; do
  if [[ "${enabled_list}" == *"'${uuid}'"* ]]; then
    ok "${uuid} is in enabled-extensions"
  else
    fail "${uuid} missing from enabled-extensions (${enabled_list})"
  fi
done < <(read_extension_uuids)

log "5. Checking static wallpaper (no dynamic wallpaper)..."
pic="$(gsettings get org.gnome.desktop.background picture-uri)"
pic_dark="$(gsettings get org.gnome.desktop.background picture-uri-dark)"
info "picture-uri=${pic}"
info "picture-uri-dark=${pic_dark}"

log "6. Checking live GNOME Shell registration & status..."
registered="$(gnome-extensions list 2>/dev/null || true)"
active="$(gnome-extensions list --enabled 2>/dev/null || true)"
pending=0
while IFS= read -r uuid; do
  if printf '%s\n' "${registered}" | grep -Fxq "${uuid}"; then
    if printf '%s\n' "${active}" | grep -Fxq "${uuid}"; then
      ok "${uuid} is active in running GNOME Shell"
    else
      info "${uuid} registered but not currently active"
      pending=1
    fi
  else
    info "${uuid} pending Wayland logout/re-login to register in running GNOME Shell"
    pending=1
  fi
done < <(read_extension_uuids)

log "7. Checking recent GNOME Shell journal logs for extension errors..."
journal_hits="$(journalctl --user -u org.gnome.Shell@wayland.service --since '5 minutes ago' --no-pager 2>/dev/null | grep -iE "dash2dock|kiwi|blur-my-shell|spotlight|magic-lamp|JS ERROR" || true)"
if [[ -n "${journal_hits}" ]]; then
  warn "Recent GNOME Shell log hits:"
  printf '%s\n' "${journal_hits}"
else
  ok "No extension JS errors in recent GNOME Shell logs"
fi

if (( pending != 0 )); then
  warn "One or more extensions are pending Wayland logout/re-login to become active."
fi

if (( failures != 0 )); then
  err "Verification failed with ${failures} issue(s)."
  exit 1
fi

log "Verification passed."
