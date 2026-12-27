"""Nautilus context menu extension: Open with VS Code."""

import os
import shutil
import subprocess
from typing import List, Optional
from urllib.parse import unquote, urlparse

import gi

for _ver in ("4.1", "4.0"):
    try:
        gi.require_version("Nautilus", _ver)
        break
    except ValueError:
        continue

from gi.repository import GObject, Nautilus

MENU_LABEL = "用 VS Code 打开"


def _find_code_bin() -> Optional[str]:
    candidates = [
        os.path.expanduser("~/.local/bin/code"),
        shutil.which("code"),
        "/usr/bin/code",
        "/usr/local/bin/code",
        "/snap/bin/code",
    ]
    for candidate in candidates:
        if candidate and os.path.isfile(candidate) and os.access(candidate, os.X_OK):
            return candidate
    return None


def _get_local_path(file_info: Nautilus.FileInfo) -> Optional[str]:
    location = file_info.get_location()
    path = location.get_path() if location is not None else None
    if path is None and file_info.get_uri_scheme() == "file":
        parsed = urlparse(file_info.get_uri())
        path = unquote(parsed.path)
    if not path:
        return None
    return os.path.abspath(path)


def _launch_vscode(paths: List[str]) -> None:
    code_bin = _find_code_bin()
    if code_bin is None or not paths:
        return

    env = os.environ.copy()
    local_bin = os.path.expanduser("~/.local/bin")
    path_parts = [p for p in env.get("PATH", "").split(os.pathsep) if p]
    if local_bin not in path_parts:
        env["PATH"] = os.pathsep.join([local_bin, *path_parts])

    subprocess.Popen(
        [code_bin, *paths],
        env=env,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        start_new_session=True,
    )


class OpenInVSCodeExtension(GObject.GObject, Nautilus.MenuProvider):
    """Adds a top-level 'Open with VS Code' item to Nautilus menus."""

    def _on_activate(
        self,
        _menu: Nautilus.MenuItem,
        paths: List[str],
    ) -> None:
        _launch_vscode(paths)

    def get_file_items(
        self,
        files: List[Nautilus.FileInfo],
    ) -> List[Nautilus.MenuItem]:
        if _find_code_bin() is None:
            return []

        paths: List[str] = []
        seen = set()
        for file_info in files:
            path = _get_local_path(file_info)
            if path and path not in seen:
                seen.add(path)
                paths.append(path)

        if not paths:
            return []

        item = Nautilus.MenuItem(
            name="CustomizeUbuntu::OpenInVSCodeFile",
            label=MENU_LABEL,
            tip="使用 Visual Studio Code 打开所选项目",
        )
        item.connect("activate", self._on_activate, paths)
        return [item]

    def get_background_items(
        self,
        current_folder: Optional[Nautilus.FileInfo],
    ) -> List[Nautilus.MenuItem]:
        if _find_code_bin() is None or current_folder is None:
            return []

        path = _get_local_path(current_folder)
        if not path:
            return []

        item = Nautilus.MenuItem(
            name="CustomizeUbuntu::OpenInVSCodeBackground",
            label=MENU_LABEL,
            tip="使用 Visual Studio Code 打开当前文件夹",
        )
        item.connect("activate", self._on_activate, [path])
        return [item]
