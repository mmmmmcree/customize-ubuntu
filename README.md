# customize-ubuntu

用于管理 `slave-ubuntu`（Ubuntu 26.04.1 LTS / GNOME Shell 50.1 / Wayland）macOS 风格桌面美化的纯用户态 Git 仓库（无需 `sudo`）。

## 目标效果与组件映射

| 需求 | 实现方案 |
| :--- | :--- |
| **MyDock（底部悬浮、常态隐藏、柔和放大）** | Ubuntu 26.04 原生 `ubuntu-dock@ubuntu.com`（`dock-position='BOTTOM'`、`extend-height=false`、`dock-fixed=false`、`autohide=true`、`intellihide=false`、`show-mounts=false` 隐藏外接盘、`click-action='focus-minimize-or-previews'`、`middle-click-action='launch'`、`scroll-action='cycle-windows'`）+ `kiwi@kemma` 原生 Dock 毛玻璃/下载栈/最小化缩略图 + `magnific-launcher@gilsonf`（配合 `scripts/patch-magnific-launcher.py` 连续 Hann 波浪缩放补丁，`zoom-pixels=8`，未缩放坐标采样 + `cursorTracker` 追踪，消除抖动与突变） |
| **MyFinder（顶栏、常态隐藏、可靠触顶显示）** | `hidetopbar@mathieu.bidon.ca` v129（`enable-intellihide=false`、`mouse-sensitive=true`、`pressure-threshold=0`）+ `scripts/patch-hidetopbar.py` 顶边悬停补丁（解决 `dflink` 绝对坐标与轻触无法稳定触发 `Meta.Barrier` 的问题）+ `kiwi@kemma`（窗口标题/图标、右侧时钟、电池百分比；`show-window-controls=false` 保留窗口左上角红黄绿按钮）+ `kiwimenu@kemma`（左上角 Apple 图标快捷菜单） |
| **毛玻璃质感** | `blur-my-shell@aunetx`（顶栏、概览、弹窗/快捷设置/日历/OSD；与 `hidetopbar` 原生兼容，关闭 `dash-to-dock` 模糊避免与 `kiwi` 重复模糊） |
| **桌面无图标** | 禁用 `ding@rastersoft.com` |
| **Alt + 空格 聚焦搜索** | `spotlight@nin` 绑定 `['<Alt>space']`，同时清空冲突的 `activate-window-menu` |
| **图标主题** | 用户级安装 `MacTahoe`（失败时自动回退至 `WhiteSur`）至 `~/.local/share/icons/` |
| **静态壁纸** | 保持系统原有静态壁纸，不安装任何动态壁纸组件 |

> 已移除在 GNOME Shell 50.1 上存在兼容性 Bug 的 `dash2dock-lite@icedman.github.com`（右键报错/高频抖动）与 `compiz-alike-magic-lamp-effect@hermes83.github.com`（最小化时 `firstIcon.icon is null`）。

## 目录结构

```text
customize-ubuntu/
├── apply.sh                     # 一键备份、安装、打补丁、应用并校验
├── backup.sh                    # 导出当前 dconf/扩展快照到 backups/<timestamp>/
├── restore.sh                   # 从指定备份目录或恢复默认 Ubuntu 设置
├── config/
│   ├── extensions.txt           # GNOME Shell 50 用户级扩展 UUID 清单（6 个）
│   └── dconf/                   # ubuntu-dock、hidetopbar、magnific-launcher 及各扩展与桌面的声明式配置
└── scripts/
    ├── lib.sh                   # D-Bus、本地代理探测与公共函数
    ├── install-icons.sh         # 安装 MacTahoe（或 WhiteSur）图标主题
    ├── install-extensions.sh    # 安装扩展（优先复用 cache/，传 --force-download 强制重下）并应用补丁
    ├── patch-hidetopbar.py      # 幂等补丁：监听光标位置使顶栏在绝对坐标/轻触下稳定出现
    ├── patch-magnific-launcher.py # 幂等补丁：连续 Hann 波浪 + 未缩放坐标追踪，消除 Dock 抖动与突变
    ├── apply-dconf.sh           # 加载 dconf、清理旧扩展并启用/禁用扩展
    └── verify.sh                # 校验安装、补丁语法、schema、GTK CSS、Dock/Finder 与 JS ERROR 日志
```

> `cache/` 与 `backups/` 已在 `.gitignore` 中忽略，不会污染 Git 仓库。

## 常用命令

```bash
# 一键应用全部美化（复用本地 cache/ 扩展包，数秒完成）
./apply.sh

# 强制重新从 extensions.gnome.org 下载最新扩展包
./scripts/install-extensions.sh --force-download

# 仅校验当前状态
./scripts/verify.sh

# 手动备份当前设置
./backup.sh

# 从某次备份恢复
./restore.sh backups/<YYYYMMDD-HHMMSS>

# 恢复默认 Ubuntu 外观（重新启用桌面图标和重置 Ubuntu Dock）
./restore.sh
```

## Wayland 生效说明

在 Ubuntu 26.04（Wayland）下，通过命令行新安装的用户级扩展或刚修改的扩展 JS 补丁需要 **登出并重新登录一次** 才能加载生效（`Alt+F2 -> r` 在 Wayland 下不可用）。

- 若 `./scripts/verify.sh` 提示新扩展处于 `pending Wayland logout/re-login`，或刚刚应用了 `hidetopbar` 补丁，只需登出后重新登录一次即可。
