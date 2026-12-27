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
for legacy_ext in dash2dock-lite@icedman.github.com compiz-alike-magic-lamp-effect@hermes83.github.com magnific-launcher@gilsonf; do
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

log "1d. Checking kiwi dock glass hover highlight patch..."
kiwi_css="${EXT_DIR}/kiwi@kemma/stylesheet.css"
if [[ -f "${kiwi_css}" ]] && grep -q "customize-ubuntu: dock-hover-highlight" "${kiwi_css}"; then
  ok "kiwi dock hover highlight patch marker present"
else
  fail "kiwi dock hover highlight patch missing in ${kiwi_css}"
fi

log "1e. Checking dash-to-dock fullscreen stability patch..."
dtd_js="${EXT_DIR}/dash-to-dock@micxgx.gmail.com/docking.js"
if [[ -f "${dtd_js}" ]] && grep -q "customize-ubuntu: fullscreen-stability" "${dtd_js}"; then
  ok "dash-to-dock fullscreen-stability patch marker present"
  if command -v node >/dev/null 2>&1; then
    if node --input-type=module --check < "${dtd_js}" >/dev/null 2>&1; then
      ok "dash-to-dock docking.js syntax valid"
    else
      fail "dash-to-dock docking.js syntax check failed"
    fi
  else
    info "node not installed; skipped JS syntax check"
  fi
else
  fail "dash-to-dock fullscreen-stability patch missing in ${dtd_js}"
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

log "4. Checking Dock & Finder dconf settings..."
for pair in \
  "/org/gnome/shell/extensions/dash-to-dock/dock-position:'BOTTOM'" \
  "/org/gnome/shell/extensions/dash-to-dock/extend-height:false" \
  "/org/gnome/shell/extensions/dash-to-dock/dock-fixed:false" \
  "/org/gnome/shell/extensions/dash-to-dock/autohide:true" \
  "/org/gnome/shell/extensions/dash-to-dock/intellihide:false" \
  "/org/gnome/shell/extensions/dash-to-dock/show-mounts:false" \
  "/org/gnome/shell/extensions/dash-to-dock/show-dock-urgent-notify:false" \
  "/org/gnome/shell/extensions/dash-to-dock/dance-urgent-applications:false" \
  "/org/gnome/shell/extensions/dash-to-dock/click-action:'focus-minimize-or-previews'" \
  "/org/gnome/shell/extensions/dash-to-dock/middle-click-action:'launch'" \
  "/org/gnome/shell/extensions/dash-to-dock/scroll-action:'cycle-windows'" \
  "/org/gnome/shell/extensions/kiwi/move-window-to-new-workspace:false" \
  "/org/gnome/shell/extensions/kiwimenu/icon:8" \
  "/org/gnome/shell/extensions/hidetopbar/enable-intellihide:false" \
  "/org/gnome/shell/extensions/hidetopbar/mouse-sensitive:true" \
  "/org/gnome/shell/extensions/hidetopbar/pressure-threshold:0"; do
  key="${pair%%:*}"
  expected="${pair#*:}"
  actual="$(dconf read "${key}" || true)"
  if [[ "${actual}" == "${expected}" ]]; then
    ok "${key} = ${actual}"
  else
    fail "${key} expected ${expected}, got ${actual:-<unset>}"
  fi
done

sd="$(dconf read /org/gnome/shell/extensions/dash-to-dock/show-delay || true)"
if [[ "${sd}" == 0.12* ]]; then
  ok "/org/gnome/shell/extensions/dash-to-dock/show-delay = ${sd}"
else
  fail "/org/gnome/shell/extensions/dash-to-dock/show-delay expected 0.12*, got ${sd:-<unset>}"
fi

log "5. Checking enabled / disabled extensions in dconf..."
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

log "6. Checking static wallpaper (no dynamic wallpaper)..."
pic="$(gsettings get org.gnome.desktop.background picture-uri)"
pic_dark="$(gsettings get org.gnome.desktop.background picture-uri-dark)"
info "picture-uri=${pic}"
info "picture-uri-dark=${pic_dark}"

log "7. Checking live GNOME Shell registration & status..."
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

log "8. Checking recent GNOME Shell journal logs for JS errors..."
journal_hits="$(journalctl --user -b -t gnome-shell --since '2 minutes ago' --no-pager 2>/dev/null | grep -i "JS ERROR" || true)"
if [[ -n "${journal_hits}" ]]; then
  fail "Recent GNOME Shell JS ERROR entries detected:"
  printf '%s\n' "${journal_hits}" >&2
else
  ok "No JS ERROR entries in recent GNOME Shell logs"
fi

log "9. Checking Nautilus 'Open with VS Code' integration..."
if dpkg -s python3-nautilus >/dev/null 2>&1; then
  ok "python3-nautilus package installed"
else
  fail "python3-nautilus package not installed"
fi

nautilus_ext="${HOME}/.local/share/nautilus-python/extensions/open-in-vscode.py"
if [[ -f "${nautilus_ext}" ]]; then
  if python3 -m py_compile "${nautilus_ext}" >/dev/null 2>&1; then
    ok "open-in-vscode.py installed and passes py_compile"
  else
    fail "open-in-vscode.py failed python3 -m py_compile"
  fi
  if PATH="/usr/bin:/bin" python3 - "${nautilus_ext}" <<'PY'
import importlib.util
import os
import sys
from gi.repository import Gio

ext_path = sys.argv[1]
spec = importlib.util.spec_from_file_location("open_in_vscode", ext_path)
assert spec is not None and spec.loader is not None
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)

class FakeFileInfo:
    def __init__(self, uri: str):
        self._uri = uri
        self._loc = Gio.File.new_for_uri(uri)

    def get_location(self):
        return self._loc

    def get_uri(self):
        return self._uri

    def get_uri_scheme(self):
        return self._uri.split(":", 1)[0]

code_bin = mod._find_code_bin()
assert code_bin and os.path.isfile(code_bin) and os.access(code_bin, os.X_OK), f"Invalid code bin: {code_bin!r}"

ext = mod.OpenInVSCodeExtension()
home_info = FakeFileInfo(Gio.File.new_for_path(os.path.expanduser("~")).get_uri())
file_items = ext.get_file_items([home_info])
bg_items = ext.get_background_items(home_info)
assert len(file_items) == 1 and isinstance(file_items[0], mod.Nautilus.MenuItem)
assert file_items[0].props.label == "用 VS Code 打开"
assert len(bg_items) == 1 and isinstance(bg_items[0], mod.Nautilus.MenuItem)
assert bg_items[0].props.label == "用 VS Code 打开"

unicode_info = FakeFileInfo(Gio.File.new_for_path("/tmp/测试 空格").get_uri())
assert mod._get_local_path(unicode_info) == "/tmp/测试 空格"

trash_info = FakeFileInfo("trash:///")
assert ext.get_file_items([trash_info]) == []
assert ext.get_background_items(trash_info) == []
PY
  then
    ok "open-in-vscode.py smoke test passed (minimal PATH, file/background/trash)"
  else
    fail "open-in-vscode.py smoke test failed"
  fi
else
  fail "missing ${nautilus_ext}"
fi

code_desktop="${HOME}/.local/share/applications/code.desktop"
if [[ -f "${code_desktop}" ]]; then
  if command -v desktop-file-validate >/dev/null 2>&1; then
    if desktop-file-validate "${code_desktop}" >/dev/null 2>&1; then
      ok "code.desktop passes desktop-file-validate"
    else
      fail "code.desktop failed desktop-file-validate"
    fi
  else
    info "desktop-file-validate not installed; skipped validation"
  fi
  if python3 - "${code_desktop}" <<'PY'
import pathlib, sys
text = pathlib.Path(sys.argv[1]).read_text(encoding="utf-8")
mimes = set()
in_entry = False
for line in text.splitlines():
    s = line.strip()
    if s.startswith("[") and s.endswith("]"):
        in_entry = s == "[Desktop Entry]"
        continue
    if in_entry and s.startswith("MimeType="):
        mimes.update(p.strip() for p in s.split("=", 1)[1].split(";") if p.strip())
sys.exit(0 if {"inode/directory", "text/plain"}.issubset(mimes) else 1)
PY
  then
    ok "code.desktop MimeType includes inode/directory and text/plain"
  else
    fail "code.desktop MimeType missing inode/directory or text/plain"
  fi
else
  fail "missing ${code_desktop}"
fi

if command -v xdg-mime >/dev/null 2>&1; then
  dir_handler="$(xdg-mime query default inode/directory 2>/dev/null || true)"
  if [[ "${dir_handler}" == "org.gnome.Nautilus.desktop" ]]; then
    ok "default handler for inode/directory is ${dir_handler}"
  else
    fail "default handler for inode/directory expected org.gnome.Nautilus.desktop, got ${dir_handler:-<unset>}"
  fi
else
  info "xdg-mime not installed; skipped inode/directory default check"
fi

if (( pending != 0 )); then
  warn "One or more extensions are pending Wayland logout/re-login to become active."
fi

if (( failures != 0 )); then
  err "Verification failed with ${failures} issue(s)."
  exit 1
fi

log "Verification passed."
