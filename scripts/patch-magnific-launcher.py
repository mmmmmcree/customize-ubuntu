#!/usr/bin/env python3
"""Idempotently patch magnific-launcher@gilsonf so dock magnification uses
unscaled layout coordinates, a continuous Hann wave curve, and cursorTracker
pointer polling (eliminating hit-test jitter, integer-step jumps, spurious
leave-event flicker, and offscreen_redirect texture pops)."""

import pathlib
import sys

MARKER = "/* customize-ubuntu: smooth-wave */"
ANCHOR = "// ─── Per-dock magnifier controller ───────────────────────────────────────────"
TARGET = (
    pathlib.Path.home()
    / ".local/share/gnome-shell/extensions/magnific-launcher@gilsonf/extension.js"
)

REPLACEMENT = """// ─── Per-dock magnifier controller ───────────────────────────────────────────
/* customize-ubuntu: smooth-wave */

class DockMagnifier {
    constructor(eventActor, iconsActor) {
        this.eventActor = eventActor;
        this._iconsActor = iconsActor ?? eventActor;
        this._icons = [];
        this._lastTargets = new WeakMap();
        this._pivoted = new WeakSet();
        this._signalIds = [];
        this._cursorTracker = global.backend?.get_cursor_tracker?.() ?? null;
        this._cursorSignalId = null;
        this._tracking = false;
    }

    attach() {
        if (!_isActorAlive(this.eventActor)) return;

        this._refreshIconCache();

        try {
            this._connect(this.eventActor, 'destroy', this._onEventActorDestroyed.bind(this));
            this._connect(this.eventActor, 'enter-event', this._onEnter.bind(this));
            if (!this._cursorTracker) {
                this._connect(this.eventActor, 'motion-event', this._onMotionFallback.bind(this));
                this._connect(this.eventActor, 'leave-event', this._stopTracking.bind(this));
            }
        } catch (e) {
            logError(e, '[MagnificLauncher] Failed to connect pointer events');
            return;
        }

        for (const sig of ['child-added', 'child-removed']) {
            try {
                this._connect(this._iconsActor, sig, this._refreshIconCache.bind(this));
            } catch (_) {
                // Signal not available on this container — cache stays static.
            }
        }
    }

    _connect(actor, signal, handler) {
        const id = actor.connect(signal, handler);
        this._signalIds.push({actor, id});
        return id;
    }

    detach() {
        this._stopCursorSignal();
        this._tracking = false;
        this._restoreAllImmediate();

        for (const {actor, id} of this._signalIds) {
            if (_isActorAlive(actor)) {
                try { actor.disconnect(id); } catch (_) {}
            }
        }
        this._signalIds = [];
        this._icons = [];
    }

    _onEventActorDestroyed() {
        this._stopCursorSignal();
        this._tracking = false;
        this._signalIds = [];
        this._icons = [];
    }

    _refreshIconCache() {
        if (!_isActorAlive(this._iconsActor)) return;
        this._icons = this._iconsActor.get_children().filter(child => {
            if (!_isActorAlive(child) || !child.visible) return false;
            if (child.has_style_class_name?.('dash-separator')) return false;
            const box = child.get_allocation_box?.();
            if (!box) return false;
            return (box.x2 - box.x1) >= 24;
        });
    }

    _onEnter() {
        this._refreshIconCache();
        if (this._icons.length === 0) return;

        if (!this._tracking) {
            this._tracking = true;
            if (this._cursorTracker && this._cursorSignalId === null) {
                try {
                    this._cursorSignalId = this._cursorTracker.connect(
                        'position-invalidated',
                        () => this._updateFromPointer()
                    );
                } catch (_) {
                    this._cursorSignalId = null;
                }
            }
        }
        this._updateFromPointer();
    }

    _onMotionFallback(_actor, event) {
        if (!this._tracking) this._tracking = true;
        const [stageX, stageY] = event.get_coords();
        this._applyWave(stageX, stageY);
    }

    _stopCursorSignal() {
        if (this._cursorTracker && this._cursorSignalId !== null) {
            try { this._cursorTracker.disconnect(this._cursorSignalId); } catch (_) {}
            this._cursorSignalId = null;
        }
    }

    _stopTracking() {
        this._stopCursorSignal();
        if (this._tracking) {
            this._tracking = false;
            this._restoreAll(140);
        }
    }

    _updateFromPointer() {
        if (!_isActorAlive(this.eventActor) || !this.eventActor.mapped) {
            this._stopTracking();
            return;
        }

        const [stageX, stageY] = global.get_pointer();
        const [bx, by] = this.eventActor.get_transformed_position();
        const [bw, bh] = this.eventActor.get_transformed_size();

        const topMargin = 28;
        const sideMargin = 14;
        const bottomMargin = 14;

        if (
            bw <= 0 || bh <= 0
            || stageX < bx - sideMargin
            || stageX > bx + bw + sideMargin
            || stageY < by - topMargin
            || stageY > by + bh + bottomMargin
        ) {
            this._stopTracking();
            return;
        }

        this._applyWave(stageX, stageY);
    }

    _applyWave(stageX, stageY) {
        if (!_isActorAlive(this._iconsActor)) {
            this._stopTracking();
            return;
        }

        const liveIcons = [];
        const widths = [];
        for (const icon of this._icons) {
            if (!_isActorAlive(icon) || !icon.visible) continue;
            if (icon.has_style_class_name?.('dash-separator')) continue;
            const box = icon.get_allocation_box?.();
            if (!box) continue;
            const w = box.x2 - box.x1;
            if (w < 24) continue;
            liveIcons.push({icon, cx: (box.x1 + box.x2) * 0.5});
            widths.push(w);
        }
        if (liveIcons.length === 0) return;

        const [ok, localX] = this._iconsActor.transform_stage_point(stageX, stageY);
        if (!ok) return;

        widths.sort((a, b) => a - b);
        const baseW = widths[Math.floor(widths.length / 2)] || 48;
        const zoomPx = _settings?.get_int('zoom-pixels') ?? 8;
        const maxExtra = Math.max(0, Math.min(0.35, zoomPx / baseW));
        const radius = baseW * 2.1;

        for (const {icon, cx} of liveIcons) {
            const d = Math.abs(localX - cx);
            const target = d < radius
                ? 1.0 + maxExtra * 0.5 * (1.0 + Math.cos((Math.PI * d) / radius))
                : 1.0;
            this._easeIcon(icon, target, 75);
        }
    }

    _easeIcon(icon, target, duration) {
        if (!_isActorAlive(icon)) return;
        const clamped = Math.max(1.0, Math.min(1.35, target));
        const prev = this._lastTargets.get(icon) ?? 1.0;
        if (Math.abs(clamped - prev) < 0.004) return;

        this._lastTargets.set(icon, clamped);
        try {
            if (!this._pivoted.has(icon)) {
                icon.set_pivot_point(0.5, 0.78);
                this._pivoted.add(icon);
            }
            icon.ease({
                scale_x: clamped,
                scale_y: clamped,
                duration,
                mode: Clutter.AnimationMode.EASE_OUT_QUAD,
            });
        } catch (_) {}
    }

    _restoreAll(duration = 140) {
        for (const icon of this._icons) {
            if (_isActorAlive(icon)) {
                this._easeIcon(icon, 1.0, duration);
            }
        }
    }

    _restoreAllImmediate() {
        for (const icon of this._icons) {
            if (!_isActorAlive(icon)) continue;
            this._lastTargets.set(icon, 1.0);
            try {
                icon.remove_all_transitions();
                icon.set_scale(1.0, 1.0);
            } catch (_) {}
        }
    }
}

function _isActorAlive(actor) {
    if (actor == null) return false;
    try {
        void actor.visible;
        return true;
    } catch (_) {
        return false;
    }
}
"""


def main() -> int:
    if not TARGET.is_file():
        print(f"[customize-ubuntu][ERROR] Missing target file: {TARGET}", file=sys.stderr)
        return 1

    content = TARGET.read_text(encoding="utf-8")
    if MARKER in content:
        print(f"[customize-ubuntu] magnific-launcher smooth-wave patch already applied: {TARGET}")
        return 0

    if content.count(ANCHOR) != 1:
        print(
            "[customize-ubuntu][ERROR] Expected exactly 1 DockMagnifier section anchor.",
            file=sys.stderr,
        )
        return 1

    idx = content.index(ANCHOR)
    updated = content[:idx] + REPLACEMENT
    TARGET.write_text(updated, encoding="utf-8")
    print(f"[customize-ubuntu] Applied magnific-launcher smooth-wave patch: {TARGET}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
