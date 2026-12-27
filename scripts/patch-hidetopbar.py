#!/usr/bin/env python3
"""Idempotently patch hidetopbar so top-edge hover works reliably with absolute
pointers (such as dflink / remote KVM) and gentle touchpad motion."""

import pathlib
import sys

MARKER = "/* customize-ubuntu: edge-hover */"
TARGET = (
    pathlib.Path.home()
    / ".local/share/gnome-shell/extensions/hidetopbar@mathieu.bidon.ca/panelVisibilityManager.js"
)

DISABLE_ANCHOR = "    _disablePressureBarrier() {\n        this._stopWatchingPointer();\n"
DISABLE_REPLACE = (
    "    _disablePressureBarrier() {\n"
    "        this._stopWatchingPointer();\n"
    '        this._signalsHandler.disconnectWithLabel("panelEdgeHover");\n'
)

INIT_ANCHOR = "        this._panelPressure.addBarrier(this._panelBarrier);\n"
INIT_REPLACE = """        this._panelPressure.addBarrier(this._panelBarrier);
        /* customize-ubuntu: edge-hover */
        this._signalsHandler.addWithLabel(
            "panelEdgeHover",
            [
                this._cursorTracker,
                'position-invalidated',
                () => {
                    if (this._animationActive || Main.overview.visible) return;
                    if (PanelBox.visible && PanelBox.y >= this._base_y - 1) return;
                    if (
                        Main.layoutManager.primaryMonitor?.inFullscreen
                        && !this._settings.get_boolean('mouse-sensitive-fullscreen-window')
                    ) {
                        return;
                    }
                    const [x, y] = global.get_pointer();
                    const hasBox = this._staticBox.x2 > this._staticBox.x1;
                    const mon = Main.layoutManager.primaryMonitor;
                    const x1 = hasBox ? this._staticBox.x1 : (mon?.x ?? 0);
                    const x2 = hasBox ? this._staticBox.x2 : (mon ? mon.x + mon.width : 0);
                    const edgeY = hasBox ? this._staticBox.y1 : (mon?.y ?? 0);
                    if (x >= x1 && x < x2 && y >= edgeY && y <= edgeY + 3) {
                        this.show(
                            this._settings.get_double('animation-time-autohide'),
                            "mouse-enter"
                        );
                    }
                },
            ],
        );
"""


def main() -> int:
    if not TARGET.is_file():
        print(f"[customize-ubuntu][ERROR] Missing target file: {TARGET}", file=sys.stderr)
        return 1

    content = TARGET.read_text(encoding="utf-8")
    if MARKER in content:
        print(f"[customize-ubuntu] hidetopbar edge-hover patch already applied: {TARGET}")
        return 0

    if content.count(DISABLE_ANCHOR) != 1:
        print(
            "[customize-ubuntu][ERROR] Expected exactly 1 _disablePressureBarrier anchor.",
            file=sys.stderr,
        )
        return 1
    if content.count(INIT_ANCHOR) != 1:
        print(
            "[customize-ubuntu][ERROR] Expected exactly 1 _initPressureBarrier anchor.",
            file=sys.stderr,
        )
        return 1

    updated = content.replace(DISABLE_ANCHOR, DISABLE_REPLACE, 1).replace(
        INIT_ANCHOR, INIT_REPLACE, 1
    )
    TARGET.write_text(updated, encoding="utf-8")
    print(f"[customize-ubuntu] Applied hidetopbar edge-hover patch: {TARGET}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
