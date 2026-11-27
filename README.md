# Dashu Installer

Dashu 项目集一键自举安装器（macOS / Linux）。

面向开发者与未来的终端用户，提供单行命令自动化部署体验：自动检测并补齐 GitHub CLI (`gh`)，引导个人账号授权，自动克隆并同步关联项目与运行环境。

## 权限前置准备

本项目核心仓库均为私有仓库：
- 开发者**不需要也不应向任何人索取 Token/PAT**；
- 请联系项目 Owner（`dinner3000`）将你的个人 GitHub 账号添加为协作者（Collaborator）；
- 获得授权后，直接使用你自己的 GitHub 账号即可完成全流程部署。

## 快速开始

在全新空白机器的终端中直接运行：

```bash
curl -fsSL https://raw.githubusercontent.com/dinner3000/dashu-installer/main/install.sh | sh
```

### 常用选项

可以通过 `-s --` 向安装脚本传递选项：

```bash
# 指定安装目标父目录（默认当前目录）
curl -fsSL https://raw.githubusercontent.com/dinner3000/dashu-installer/main/install.sh | sh -s -- --dir ~/Projects

# 强制重新生成本机配置文件
curl -fsSL https://raw.githubusercontent.com/dinner3000/dashu-installer/main/install.sh | sh -s -- --force-config

# 仅查看部署计划，不实际执行修改
curl -fsSL https://raw.githubusercontent.com/dinner3000/dashu-installer/main/install.sh | sh -s -- --dry-run
```

## 部署流程

1. **环境预检**：检查系统架构、`git`、`curl` 及 macOS Xcode Command Line Tools；
2. **自动补齐 GitHub CLI (`gh`)**：若当前环境缺失 `gh`，自动从官方 Release 下载解压安装至 `~/.local/bin/gh`（无需 Homebrew 或 sudo 权限）；
3. **个人账号认证**：检测 `gh auth status`。若尚未登录，引导通过浏览器完成一次性设备码授权（`gh auth login --web`），并自动绑定 Git 凭据集成；
4. **拉取主仓库**：克隆 `dinner3000/AshareDashuStrategy` 至目标目录；
5. **移交部署**：调用主仓库 `install.sh`，自动同步关联兄弟仓库（`BrokerAccount`、`TushareDataDownloader`、`AshareDashuCacheBuilder`）、同步 `uv` 虚拟环境并生成本机运行配置。

## 支持平台

- macOS（Apple Silicon arm64 / Intel x86_64）
- Linux（x86_64 / arm64）
