#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "${SCRIPT_DIR}/lib.sh"

setup_dbus
setup_proxy

FORCE_DOWNLOAD=0
if [[ "${1:-}" == "--force-download" ]]; then
  FORCE_DOWNLOAD=1
fi

GNOME_MAJOR="$(gnome_major_version)"
log "Detected GNOME Shell major version: ${GNOME_MAJOR}"

CACHE_DIR="${REPO_ROOT}/cache/extensions"
EXT_DIR="${HOME}/.local/share/gnome-shell/extensions"
mkdir -p "${CACHE_DIR}" "${EXT_DIR}"

failed=0
while IFS= read -r uuid; do
  zip_path="${CACHE_DIR}/${uuid}.shell-extension.zip"
  if (( FORCE_DOWNLOAD == 0 )) && [[ -s "${zip_path}" ]]; then
    log "Using cached archive for ${uuid}: ${zip_path}"
  else
    log "Fetching metadata for ${uuid} (GNOME ${GNOME_MAJOR})..."
    if ! python3 - "${uuid}" "${GNOME_MAJOR}" "${zip_path}" <<'PY'
import json
import sys
import urllib.parse
import urllib.request

uuid, major, dest = sys.argv[1], sys.argv[2], sys.argv[3]
query = urllib.parse.urlencode({"uuid": uuid, "shell_version": major})
info_url = f"https://extensions.gnome.org/extension-info/?{query}"

with urllib.request.urlopen(info_url, timeout=30) as resp:
    info = json.loads(resp.read().decode("utf-8"))

dl_rel = info.get("download_url")
ver = info.get("version")
if not dl_rel:
    raise RuntimeError(f"No download_url for {uuid} on GNOME {major}")

dl_url = f"https://extensions.gnome.org{dl_rel}"
print(f"[customize-ubuntu] Downloading {uuid} v{ver} from {dl_url}")
with urllib.request.urlopen(dl_url, timeout=90) as resp:
    data = resp.read()

with open(dest, "wb") as f:
    f.write(data)
print(f"[customize-ubuntu] Saved {len(data)} bytes -> {dest}")
PY
    then
      err "Failed to download ${uuid}"
      failed=1
      continue
    fi
  fi

  log "Installing ${uuid}..."
  if ! gnome-extensions install --force "${zip_path}"; then
    err "gnome-extensions install failed for ${uuid}"
    failed=1
    continue
  fi

  target_dir="${EXT_DIR}/${uuid}"
  if [[ ! -f "${target_dir}/metadata.json" ]]; then
    err "Missing metadata.json after installing ${uuid}"
    failed=1
    continue
  fi

  if [[ -d "${target_dir}/schemas" && ! -f "${target_dir}/schemas/gschemas.compiled" ]]; then
    log "Compiling schemas for ${uuid}..."
    glib-compile-schemas "${target_dir}/schemas"
  fi
done < <(read_extension_uuids)

if (( failed != 0 )); then
  err "One or more extensions failed to install."
  exit 1
fi

log "Applying dash-to-dock fullscreen stability patch..."
python3 "${SCRIPT_DIR}/patch-dash-to-dock.py"

log "Applying hidetopbar top-edge hover patch..."
python3 "${SCRIPT_DIR}/patch-hidetopbar.py"

log "Applying kiwi dock hover highlight patch..."
python3 "${SCRIPT_DIR}/patch-kiwi-dock-hover.py"

log "All extensions installed successfully."
