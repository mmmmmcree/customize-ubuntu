#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib.sh
source "${SCRIPT_DIR}/scripts/lib.sh"

setup_dbus
setup_proxy

log "=== Step 1/6: Backup current GNOME settings ==="
bash "${REPO_ROOT}/backup.sh"

log "=== Step 2/6: Install macOS-style icon theme (user-space) ==="
bash "${REPO_ROOT}/scripts/install-icons.sh"

log "=== Step 3/6: Install GNOME Shell extensions ==="
bash "${REPO_ROOT}/scripts/install-extensions.sh"

log "=== Step 4/6: Apply dconf configuration ==="
bash "${REPO_ROOT}/scripts/apply-dconf.sh"

log "=== Step 5/6: Install Nautilus VS Code context menu ==="
bash "${REPO_ROOT}/scripts/install-nautilus-vscode.sh"

log "=== Step 6/6: Verify configuration ==="
bash "${REPO_ROOT}/scripts/verify.sh"
