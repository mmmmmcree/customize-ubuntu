#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "${SCRIPT_DIR}/lib.sh"

setup_dbus

INSTALL_PKG=0
for arg in "$@"; do
  case "${arg}" in
    --install-pkg) INSTALL_PKG=1 ;;
    *)
      err "Unknown argument: ${arg}"
      exit 1
      ;;
  esac
done

if ! dpkg -s python3-nautilus >/dev/null 2>&1; then
  if (( INSTALL_PKG == 1 )); then
    log "Installing python3-nautilus..."
    if command -v pkexec >/dev/null 2>&1; then
      pkexec --disable-internal-agent apt-get install -y python3-nautilus
    else
      sudo apt-get install -y python3-nautilus
    fi
  else
    warn "python3-nautilus is not installed; top-level Nautilus right-click menu requires it."
    warn "Run './scripts/install-nautilus-vscode.sh --install-pkg' or 'sudo apt-get install -y python3-nautilus'."
  fi
fi

SRC_EXT="${REPO_ROOT}/config/nautilus/open-in-vscode.py"
EXT_DIR="${HOME}/.local/share/nautilus-python/extensions"
DST_EXT="${EXT_DIR}/open-in-vscode.py"

if [[ ! -f "${SRC_EXT}" ]]; then
  err "Missing Nautilus extension source: ${SRC_EXT}"
  exit 1
fi

log "Installing Nautilus extension to ${DST_EXT}..."
mkdir -p "${EXT_DIR}"
install -m 0644 "${SRC_EXT}" "${DST_EXT}"

CODE_DESKTOP="${HOME}/.local/share/applications/code.desktop"
if [[ -f "${CODE_DESKTOP}" ]]; then
  log "Updating MimeType in ${CODE_DESKTOP}..."
  python3 - "${CODE_DESKTOP}" <<'PY'
import pathlib
import sys

path = pathlib.Path(sys.argv[1])
content = path.read_text(encoding="utf-8")
lines = content.splitlines(keepends=True)

required = [
    "text/plain",
    "inode/directory",
    "application/x-code-workspace",
]

out = []
in_entry = False
updated = False
seen_entry = False

def merge_mime(existing_val: str) -> str:
    items = [part.strip() for part in existing_val.split(";") if part.strip()]
    for mime in required:
        if mime not in items:
            items.append(mime)
    return ";".join(items) + ";"

for line in lines:
    stripped = line.strip()
    if stripped.startswith("[") and stripped.endswith("]"):
        if in_entry and not updated:
            out.append(f"MimeType={';'.join(required)};\n")
            updated = True
        in_entry = stripped == "[Desktop Entry]"
        if in_entry:
            seen_entry = True
        out.append(line)
        continue

    if in_entry and stripped.startswith("MimeType="):
        eol = "\n" if line.endswith("\n") else ""
        if line.endswith("\r\n"):
            eol = "\r\n"
        existing_val = line.split("=", 1)[1].strip()
        out.append(f"MimeType={merge_mime(existing_val)}{eol}")
        updated = True
    else:
        out.append(line)

if seen_entry and in_entry and not updated:
    if out and not out[-1].endswith("\n"):
        out[-1] += "\n"
    out.append(f"MimeType={';'.join(required)};\n")

new_content = "".join(out)
if new_content != content:
    path.write_text(new_content, encoding="utf-8")
PY

  if command -v desktop-file-validate >/dev/null 2>&1; then
    desktop-file-validate "${CODE_DESKTOP}"
  fi
  if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "${HOME}/.local/share/applications"
  fi
else
  warn "${CODE_DESKTOP} not found; skipped MimeType update."
fi

if command -v nautilus >/dev/null 2>&1; then
  log "Reloading Nautilus..."
  nautilus -q >/dev/null 2>&1 || true
fi

log "Nautilus 'Open with VS Code' integration installed."
