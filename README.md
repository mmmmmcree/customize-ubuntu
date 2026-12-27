# customize-ubuntu

用于管理 `slave-ubuntu`（Ubuntu 26.04.1 LTS / GNOME Shell 50.1 / Wayland）macOS 风格桌面美化的纯用户态 Git 仓库（无需 `sudo`）。

## 目标效果与组件映射

| 需求 | 实现方案 |
| :--- | :--- |
| **MyDock（底部悬浮放大 Dock）** | `dash2dock-lite@icedman.github.com`（禁用默认 `ubuntu-dock@ubuntu.com`） |
| **MyFinder（顶部状态栏与全局应用信息）** | `kiwi@kemma`（窗口标题/图标、右侧时钟、左上角红黄绿窗口按钮）+ `kiwimenu@kemma`（左上角快捷菜单） |
| **毛玻璃质感** | `blur-my-shell@aunetx`（顶部栏、概览、弹窗/快捷设置/日历/OSD；关闭 `dash-to-dock` 模糊避免与 `dash2dock-lite` 冲突） |
| **桌面无图标** | 禁用 `ding@rastersoft.com` |
| **Alt + 空格 聚焦搜索** | `spotlight@nin` 绑定 `['<Alt>space']`，同时清空冲突的 `activate-window-menu` |
| **最小化神奇灯动画** | `compiz-alike-magic-lamp-effect@hermes83.github.com`（关闭 `dash2dock-lite` 自带 lamp 避免重复） |
| **图标主题** | 用户级安装 `MacTahoe`（失败时自动回退至 `WhiteSur`）至 `~/.local/share/icons/` |
| **静态壁纸** | 保持系统原有静态壁纸，不安装任何动态壁纸组件 |

## 目录结构

```text
customize-ubuntu/
├── apply.sh                     # 一键备份、安装、应用并校验
├── backup.sh                    # 导出当前 dconf/扩展快照到 backups/<timestamp>/
├── restore.sh                   # 从指定备份目录或恢复默认 Ubuntu 设置
├── config/
│   ├── extensions.txt           # GNOME Shell 50 扩展 UUID 清单
│   └── dconf/                   # 各扩展与桌面的声明式 dconf 配置
└── scripts/
    ├── lib.sh                   # D-Bus、本地代理探测与公共函数
    ├── install-icons.sh         # 安装 MacTahoe（或 WhiteSur）图标主题
    ├── install-extensions.sh    # 从 extensions.gnome.org 下载并安装扩展
    ├── apply-dconf.sh           # 加载 dconf 并启用/禁用扩展
    └── verify.sh                # 校验安装、schema、键位、图标与日志
```

> `cache/` 与 `backups/` 已在 `.gitignore` 中忽略，不会污染 Git 仓库。

## 常用命令

```bash
# 一键应用全部美化
./apply.sh

# 仅校验当前状态
./scripts/verify.sh

# 手动备份当前设置
./backup.sh

# 从某次备份恢复
./restore.sh backups/<YYYYMMDD-HHMMSS>

# 恢复默认 Ubuntu 外观（重新启用桌面图标和 Ubuntu Dock）
./restore.sh
```

## Wayland 生效说明

在 Ubuntu 26.04（Wayland）下，通过命令行新解压安装的用户级 GNOME Shell 扩展无法在不结束会话的情况下热注册（`Alt+F2 -> r` 在 Wayland 下不可用）。

- 若 `./scripts/verify.sh` 提示扩展处于 `pending Wayland logout/re-login`，说明所有文件、Schema 和 `dconf` 预启用配置都已就绪。
- 只需在 Ubuntu 桌面**注销并重新登录一次**，扩展便会自动加载并按配置生效。

## 常见问题

- **网络下载缓慢或失败**：`scripts/lib.sh` 会在未显式设置代理环境变量且 `127.0.0.1:7892` 可连接时自动使用本地代理；也可手动传入 `HTTPS_PROXY=... ./apply.sh`。
- **查看扩展运行日志**：
  ```bash
  journalctl --user -u org.gnome.Shell@wayland.service --since "10 minutes ago"
  ```
- **手动微调后重新固化**：修改设置后可使用 `dconf dump` 更新 `config/dconf/` 中对应文件并提交 Git。
