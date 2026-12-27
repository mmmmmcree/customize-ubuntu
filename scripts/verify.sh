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

log "1. Checking installed GNOME ${GNOME_MAJOR} user extensions..."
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

log "1b. Checking legacy buggy extensions are removed..."
for legacy_ext in dash2dock-lite@icedman.github.com compiz-alike-magic-lamp-effect@hermes83.github.com; do
  if [[ ! -d "${EXT_DIR}/${legacy_ext}" ]]; then
    ok "${legacy_ext} removed"
  else
    fail "${legacy_ext} still present in ${EXT_DIR}"
  fi
done

log "1c. Checking hidetopbar top-edge hover patch..."
htb_pvm="${EXT_DIR}/hidetopbar@mathieu.bidon.ca/panelVisibilityManager.js"
if [[ -f "${htb_pvm}" ]] && grep -q "customize-ubuntu: edge-hover" "${htb_pvm}"; then
  ok "hidetopbar edge-hover patch marker present"
  if command -v node >/dev/null 2>&1; then
    if node --input-type=module --check < "${htb_pvm}" >/dev/null 2>&1; then
      ok "hidetopbar panelVisibilityManager.js syntax valid"
    else
      fail "hidetopbar panelVisibilityManager.js syntax check failed"
    fi
  else
    info "node not installed; skipped JS syntax check"
  fi
else
  fail "hidetopbar edge-hover patch missing in ${htb_pvm}"
fi

log "1d. Checking magnific-launcher smooth-wave patch..."
ml_ext="${EXT_DIR}/magnific-launcher@gilsonf/extension.js"
if [[ -f "${ml_ext}" ]] && grep -q "customize-ubuntu: smooth-wave" "${ml_ext}"; then
  ok "magnific-launcher smooth-wave patch marker present"
  if command -v node >/dev/null 2>&1; then
    if node --input-type=module --check < "${ml_ext}" >/dev/null 2>&1; then
      ok "magnific-launcher extension.js syntax valid"
    else
      fail "magnific-launcher extension.js syntax check failed"
    fi
  else
    info "node not installed; skipped JS syntax check"
  fi
else
  fail "magnific-launcher smooth-wave patch missing in ${ml_ext}"
fi

log "2. Checking icon theme..."
cur_icon="$(gsettings get org.gnome.desktop.interface icon-theme)"
if [[ "${cur_icon}" == "'MacTahoe'" && -f "${HOME}/.local/share/icons/MacTahoe/index.theme" ]]; then
  ok "icon-theme is 'MacTahoe' and installed in ~/.local/share/icons/MacTahoe"
elif [[ "${cur_icon}" == "'WhiteSur'" && -f "${HOME}/.local/share/icons/WhiteSur/index.theme" ]]; then
  ok "icon-theme is 'WhiteSur' (fallback) and installed in ~/.local/share/icons/WhiteSur"
else
  fail "icon-theme is ${cur_icon} or theme directory missing"
fi

log "3. Checking desktop / window / keybinding / GTK CSS settings..."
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

kiwi_swc="$(dconf read /org/gnome/shell/extensions/kiwi/show-window-controls || true)"
if [[ "${kiwi_swc}" == "false" ]]; then
  ok "kiwi show-window-controls is false"
else
  fail "kiwi show-window-controls expected false, got ${kiwi_swc:-<unset>}"
fi

for gtk_css in "${HOME}/.config/gtk-3.0/gtk.css" "${HOME}/.config/gtk-4.0/gtk.css"; do
  if [[ -f "${gtk_css}" ]] && grep -q "hide-titlebar" "${gtk_css}"; then
    fail "${gtk_css} still references hide-titlebar"
  else
    ok "${gtk_css} does not contain hide-titlebar"
  fi
done

log "4. Checking Dock, Finder & magnification dconf settings..."
for pair in \
  "/org/gnome/shell/extensions/dash-to-dock/dock-position:'BOTTOM'" \
  "/org/gnome/shell/extensions/dash-to-dock/extend-height:false" \
  "/org/gnome/shell/extensions/dash-to-dock/dock-fixed:false" \
  "/org/gnome/shell/extensions/dash-to-dock/autohide:true" \
  "/org/gnome/shell/extensions/dash-to-dock/intellihide:false" \
  "/org/gnome/shell/extensions/dash-to-dock/show-mounts:false" \
  "/org/gnome/shell/extensions/dash-to-dock/click-action:'focus-minimize-or-previews'" \
  "/org/gnome/shell/extensions/dash-to-dock/middle-click-action:'launch'" \
  "/org/gnome/shell/extensions/dash-to-dock/scroll-action:'cycle-windows'" \
  "/org/gnome/shell/extensions/hidetopbar/enable-intellihide:false" \
  "/org/gnome/shell/extensions/hidetopbar/mouse-sensitive:true" \
  "/org/gnome/shell/extensions/hidetopbar/pressure-threshold:0" \
  "/org/gnome/shell/extensions/magnific-launcher/zoom-pixels:8"; do
  key="${pair%%:*}"
  expected="${pair#*:}"
  actual="$(dconf read "${key}" || true)"
  if [[ "${actual}" == "${expected}" ]]; then
    ok "${key} = ${actual}"
  else
    fail "${key} expected ${expected}, got ${actual:-<unset>}"
  fi
done

log "5. Checking enabled / disabled extensions in dconf..."
disabled_list="$(dconf read /org/gnome/shell/disabled-extensions || true)"
enabled_list="$(dconf read /org/gnome/shell/enabled-extensions || true)"
if [[ "${disabled_list}" == *"'ding@rastersoft.com'"* ]]; then
  ok "ding@rastersoft.com is in disabled-extensions"
else
  fail "ding@rastersoft.com missing from disabled-extensions (${disabled_list})"
fi
if [[ "${enabled_list}" == *"'ubuntu-dock@ubuntu.com'"* ]]; then
  ok "ubuntu-dock@ubuntu.com is in enabled-extensions"
else
  fail "ubuntu-dock@ubuntu.com missing from enabled-extensions (${enabled_list})"
fi
while IFS= read -r uuid; do
  if [[ "${enabled_list}" == *"'${uuid}'"* ]]; then
    ok "${uuid} is in enabled-extensions"
  else
    fail "${uuid} missing from enabled-extensions (${enabled_list})"
  fi
done < <(read_extension_uuids)

log "6. Checking static wallpaper (no dynamic wallpaper)..."
pic="$(gsettings get org.gnome.desktop.background picture-uri)"
pic_dark="$(gsettings get org.gnome.desktop.background picture-uri-dark)"
info "picture-uri=${pic}"
info "picture-uri-dark=${pic_dark}"

log "7. Checking live GNOME Shell registration & status..."
registered="$(gnome-extensions list 2>/dev/null || true)"
active="$(gnome-extensions list --enabled 2>/dev/null || true)"
if printf '%s\n' "${active}" | grep -Fxq "ubuntu-dock@ubuntu.com"; then
  ok "ubuntu-dock@ubuntu.com is active in running GNOME Shell"
else
  fail "ubuntu-dock@ubuntu.com is NOT active in running GNOME Shell"
fi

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

log "8. Checking recent GNOME Shell journal logs for JS errors..."
journal_hits="$(journalctl --user -b -t gnome-shell --since '2 minutes ago' --no-pager 2>/dev/null | grep -i "JS ERROR" || true)"
if [[ -n "${journal_hits}" ]]; then
  fail "Recent GNOME Shell JS ERROR entries detected:"
  printf '%s\n' "${journal_hits}" >&2
else
  ok "No JS ERROR entries in recent GNOME Shell logs"
fi

if (( pending != 0 )); then
  warn "One or more extensions are pending Wayland logout/re-login to become active."
fi

if (( failures != 0 )); then
  err "Verification failed with ${failures} issue(s)."
  exit 1
fi

log "Verification passed."
