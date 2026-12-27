#!/usr/bin/env python3
"""Idempotently append clean macOS-style rounded glass hover/active highlight
rules for Ubuntu Dock icons to kiwi@kemma/stylesheet.css (zero layout shift)."""

import pathlib
import sys

MARKER = "/* customize-ubuntu: dock-hover-highlight */"
TARGET = (
    pathlib.Path.home()
    / ".local/share/gnome-shell/extensions/kiwi@kemma/stylesheet.css"
)

CSS_BLOCK = """
/* customize-ubuntu: dock-hover-highlight */
#dashtodockContainer.kiwi-dock-styled #dash .dash-item-container .overview-icon {
  border-radius: 12px !important;
  transition-duration: 120ms !important;
}

#dashtodockContainer.kiwi-dock-styled #dash .dash-item-container .app-well-app:hover .overview-icon,
#dashtodockContainer.kiwi-dock-styled #dash .dash-item-container .show-apps:hover .overview-icon,
#dashtodockContainer.kiwi-dock-styled #dash .dash-item-container .overview-tile:hover .overview-icon,
#dashtodockContainer.kiwi-dock-styled #dash .dash-item-container .overview-icon:hover {
  background-color: rgba(255, 255, 255, 0.24) !important;
  box-shadow: inset 0 0 0 1px rgba(255, 255, 255, 0.32) !important;
}

#dashtodockContainer.kiwi-dock-styled.kiwi-dock-light #dash .dash-item-container .app-well-app:hover .overview-icon,
#dashtodockContainer.kiwi-dock-styled.kiwi-dock-light #dash .dash-item-container .show-apps:hover .overview-icon,
#dashtodockContainer.kiwi-dock-styled.kiwi-dock-light #dash .dash-item-container .overview-tile:hover .overview-icon,
#dashtodockContainer.kiwi-dock-styled.kiwi-dock-light #dash .dash-item-container .overview-icon:hover {
  background-color: rgba(255, 255, 255, 0.45) !important;
  box-shadow: inset 0 0 0 1px rgba(0, 0, 0, 0.12) !important;
}

#dashtodockContainer.kiwi-dock-styled #dash .dash-item-container .app-well-app:active .overview-icon,
#dashtodockContainer.kiwi-dock-styled #dash .dash-item-container .show-apps:active .overview-icon,
#dashtodockContainer.kiwi-dock-styled #dash .dash-item-container .overview-tile:active .overview-icon {
  background-color: rgba(255, 255, 255, 0.34) !important;
}
"""


def main() -> int:
    if not TARGET.is_file():
        print(f"[customize-ubuntu][ERROR] Missing target file: {TARGET}", file=sys.stderr)
        return 1

    content = TARGET.read_text(encoding="utf-8")
    if MARKER in content:
        print(f"[customize-ubuntu] kiwi dock hover highlight already applied: {TARGET}")
        return 0

    TARGET.write_text(content.rstrip() + "\n" + CSS_BLOCK, encoding="utf-8")
    print(f"[customize-ubuntu] Applied kiwi dock hover highlight: {TARGET}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
