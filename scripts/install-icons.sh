#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "${SCRIPT_DIR}/lib.sh"

setup_proxy

CACHE_DIR="${REPO_ROOT}/cache"
ICONS_DEST="${HOME}/.local/share/icons"
mkdir -p "${CACHE_DIR}" "${ICONS_DEST}"

install_repo() {
  local name="$1"
  local url="$2"
  local dest="${CACHE_DIR}/${name}-icon-theme"
  local theme_dir="${ICONS_DEST}/${name}"

  if [[ -d "${dest}/.git" ]]; then
    log "Updating ${name}-icon-theme..."
    git -C "${dest}" pull --ff-only || warn "git pull failed for ${name}-icon-theme, using cached copy"
  else
    log "Cloning ${url}..."
    rm -rf "${dest}"
    git clone --depth=1 "${url}" "${dest}"
  fi

  log "Installing ${name} icon theme to ${ICONS_DEST}..."
  (cd "${dest}" && bash ./install.sh -d "${ICONS_DEST}")

  if [[ -f "${theme_dir}/index.theme" ]]; then
    log "Verified ${theme_dir}/index.theme"
    return 0
  fi
  return 1
}

if install_repo "MacTahoe" "https://github.com/vinceliuice/MacTahoe-icon-theme.git"; then
  exit 0
fi

warn "MacTahoe icon theme failed, falling back to WhiteSur icon theme..."
if install_repo "WhiteSur" "https://github.com/vinceliuice/WhiteSur-icon-theme.git"; then
  exit 0
fi

err "Both MacTahoe and WhiteSur icon theme installations failed."
exit 1
