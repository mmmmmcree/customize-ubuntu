#!/usr/bin/env python3
"""Idempotently patch upstream dash-to-dock@micxgx.gmail.com/docking.js so
fullscreen autohide mirrors hidetopbar's proven Wayland behavior:
  - disable compositor unredirect while revealing over fullscreen windows
  - hide the dock actor when fully collapsed and re-enable unredirect
  - release unredirect cleanly on destroy
  - use a 4px bottom trigger zone gated on State.HIDDEN
"""

import pathlib
import sys

MARKER = "/* customize-ubuntu: fullscreen-stability */"
TARGET = (
    pathlib.Path.home()
    / ".local/share/gnome-shell/extensions/dash-to-dock@micxgx.gmail.com/docking.js"
)

PATCHES = [
    (
        "_onDestroy",
        "        this._removeDockWatch();\n"
        "        this._cancelDockDwell();\n",
        "        this._removeDockWatch();\n"
        "        this._cancelDockDwell();\n"
        "        this._setUnredirectDisabled(false);\n",
    ),
    (
        "_animateIn",
        "    _animateIn(time, delay) {\n"
        "        if (this.dockState === State.SHOWN)\n"
        "            return;\n"
        "\n"
        "        this.dockState = State.SHOWING;\n",
        "    /* customize-ubuntu: fullscreen-stability */\n"
        "    _setUnredirectDisabled(disabled) {\n"
        "        if (disabled === Boolean(this._unredirectDisabled))\n"
        "            return;\n"
        "        if (global.compositor?.disable_unredirect !== undefined) {\n"
        "            if (disabled)\n"
        "                global.compositor.disable_unredirect();\n"
        "            else\n"
        "                global.compositor.enable_unredirect();\n"
        "        }\n"
        "        this._unredirectDisabled = disabled;\n"
        "    }\n"
        "\n"
        "    _animateIn(time, delay) {\n"
        "        if (this.dockState === State.SHOWN && this.visible)\n"
        "            return;\n"
        "\n"
        "        this._setUnredirectDisabled(true);\n"
        "        this.show();\n"
        "        this.dockState = State.SHOWING;\n",
    ),
    (
        "_animateOut",
        "            onComplete: () => {\n"
        "                this.dockState = State.HIDDEN;\n"
        "\n"
        "                // Remove queued barrier removal timeout if any\n",
        "            onComplete: () => {\n"
        "                this.dockState = State.HIDDEN;\n"
        "                if (this.autohideEnabled && !DockManager.settings.dockFixed && !Main.overview.visible)\n"
        "                    this.hide();\n"
        "                this._setUnredirectDisabled(false);\n"
        "\n"
        "                // Remove queued barrier removal timeout if any\n",
    ),
    (
        "_checkDockDwellNow",
        "        } else if (this._position === St.Side.BOTTOM) {\n"
        "            shouldDwell = (y === this._monitor.y + this._monitor.height - 1) &&\n"
        "                (x > workArea.x) && (x < workArea.x + workArea.width);\n"
        "        }\n",
        "        } else if (this._position === St.Side.BOTTOM) {\n"
        "            shouldDwell = (this.dockState === State.HIDDEN) &&\n"
        "                (y >= this._monitor.y + this._monitor.height - 4) &&\n"
        "                (x > workArea.x) && (x < workArea.x + workArea.width);\n"
        "        }\n",
    ),
]


def main() -> int:
    if not TARGET.is_file():
        print(f"[customize-ubuntu][ERROR] Missing target file: {TARGET}", file=sys.stderr)
        return 1

    content = TARGET.read_text(encoding="utf-8")
    if MARKER in content:
        print(f"[customize-ubuntu] dash-to-dock fullscreen patch already applied: {TARGET}")
        return 0

    for name, anchor, _ in PATCHES:
        cnt = content.count(anchor)
        if cnt != 1:
            print(
                f"[customize-ubuntu][ERROR] Anchor {name} matched {cnt} times (expected 1).",
                file=sys.stderr,
            )
            return 1

    updated = content
    for _, anchor, replacement in PATCHES:
        updated = updated.replace(anchor, replacement, 1)

    TARGET.write_text(updated, encoding="utf-8")
    print(f"[customize-ubuntu] Applied dash-to-dock fullscreen patch: {TARGET}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
