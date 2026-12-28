<p align="center"><a href=".github/README.md">项目首页</a>　·　<a href=".github/README.en.md">English</a></p>

<a href=".github/README.md"><picture><source media="(prefers-color-scheme: dark)" srcset="assets/readme/cover-zh-dark.png"><img src="assets/readme/cover-zh.png" alt="黑天鹅 · iThte VPS，从首次登录到日常运维" width="100%"></picture></a>

<div align="center">

# iThte VPS · 使用指南

面向 Debian / Ubuntu 的中文 SSH 工具箱。按任务查菜单，按命令直达工具。

**[快速开始](#快速开始)**　**[三大功能](#三大功能)**　**[常用命令](#常用命令)**　**[更新卸载](#更新与卸载)**

[![CI](https://github.com/ithtelab/ithte-vps/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/ithtelab/ithte-vps/actions/workflows/ci.yml) &nbsp; [![Integration](https://github.com/ithtelab/ithte-vps/actions/workflows/integration.yml/badge.svg?branch=main)](https://github.com/ithtelab/ithte-vps/actions/workflows/integration.yml)

</div>

## 快速开始

**iThte VPS 1.1.0**　·　用 root 登录，或先运行 `sudo -i`。确认系统有 Bash、curl、CA 证书、tar 和 flock，核对[安装器](install.sh)来源后，在 Bash 中执行这一行。

```bash
(set -o pipefail; curl -qfsSL --proto '=https' https://raw.githubusercontent.com/ithtelab/ithte-vps/main/install.sh | bash)
```

安装完成后，在任意目录输入下面的命令。重新登录后同样有效。

```bash
vp
```

安装器只部署工具箱，启动菜单不会自动执行初始化。普通用户可运行 `vp toolbox` 或 `vp check --plan`。主菜单和更改系统的操作需要 root。

<details>
<summary>从源码运行，或检查命令位置</summary>

- 运行 `type -a vp` 检查命令位置。默认入口是 `/usr/local/bin/vp`，已有其他同名命令时安装器会提示冲突。若当前会话的 `PATH` 缺少 `/usr/local/bin`，可先用完整路径启动。
- 需要查看或调试源码时，在仅限 root 写入的目录检出并核对代码。源码入口不会管理已安装的版本。

```bash
git clone https://github.com/ithtelab/ithte-vps.git &&
cd ithte-vps &&
./bin/vp
```

</details>

<a href="assets/readme/terminal-home.png"><picture><source media="(max-width: 540px)" srcset="assets/readme/terminal-compact.png"><img src="assets/readme/terminal-home.png" alt="iThte VPS 首页，主机概览和八项菜单" width="100%"></picture></a>

<p align="center"><kbd>D</kbd> 主机详情　 ·　 <kbd>R</kbd> 刷新　 ·　 <kbd>0</kbd> 退出　 ·　 <a href="assets/readme/terminal-compact.png">查看手机窄屏</a></p>

<details>
<summary>首页的八个入口与显示设置</summary>

| 入口 | 功能 | 入口 | 功能 |
| --- | --- | --- | --- |
| 1 | 新机初始化 | 2 | 常用脚本 |
| 3 | 日常运维 | 4 | 网络检测 |
| 5 | 应用部署 | 6 | 安全管理 |
| 7 | 备份与恢复 | 8 | 工具箱设置 |

设置里的配色和精简标题只影响当前会话。主机概览只使用本机数据，无法确认的项目显示未知或 `--`。

</details>

> [!IMPORTANT]
> iThte VPS 将记录和配置备份放在 `/var/lib/ithte-vps/state`。安装器保留原版 `vpsdazi` 及其 `/var/lib/vpsdazi` 数据，不自动迁移旧备份。两套程序管理同一台机器上的系统服务，避免同时修改。

## 三大功能

### 1. 新机初始化

**先运行 `vp check --plan` 查看云监控预检摘要和九步方案。** 只想了解云厂商和本机性能监控插件时，运行 `vp cloud`。这两条命令都不会修改配置。

首页选 `1` 或运行 `vp check`，先做[云监控预检](docs/beginner-guide.md#云监控预检)。按回车保留插件，继续查看九步方案。正式安装版只支持卸载通过校验的阿里云标准 CloudMonitor C++ 插件，单独确认后先备份再处理。

腾讯云 BaradAgent、华为云 CES 和 DigitalOcean do-agent 仅提供官方维护指引。手动处理后，在说明页按 `2` 重新检测本机组件。若 `vp doctor` 提示上次维护未完成，请先[核对插件和备份](docs/recovery-guide.md#云监控插件的备份与恢复)。

预检不占用九步进度。进入方案后逐项确认，已有业务的机器会优先保留现有服务及合法配置。

[![测试机的时区、时间同步、Swap 和 BBR 状态](assets/readme/terminal-plan.png)](assets/readme/terminal-plan.png)

<details>
<summary>展开九步初始化项目与默认推荐</summary>

| 步骤 | 优化项目 | 默认推荐 |
| :---: | --- | --- |
| 01 | 系统时间与时区 | 上海时区、时间同步 |
| 02 | 内存与网络优化 | [tcpfit](https://github.com/Kylin010/tcpfit) 推荐调优、Swap、BBR |
| 03 | 软件更新与组件 | 新机补齐极简组件并升级。已有业务优先补缺 |
| 04 | 日志与磁盘保护 | 限制 systemd journal 日志容量 |
| 05 | 自动安全更新 | 安装安全补丁，不自动重启服务器 |
| 06 | SSH 密钥登录 | 设置密钥，关闭密码后只验一次新连接 |
| 07 | SSH 登录端口 | 22 推荐改为随机高位端口，验证后自动关旧端口。已有合适端口则保持 |
| 08 | 防火墙安全配置 | 四选一放行：SSH 实际端口+80/443、只 SSH、SSH+自定义、跳过。已有规则保留，已有外来默认拒绝策略时停手并保持现有防火墙不变，内核确证不支持 IPv6 时不要求 IPv6 放行 |
| 09 | SSH 防爆破保护 | [Fail2ban](https://github.com/fail2ban/fail2ban)：10 分钟内失败 10 次，封禁该 IP 访问本机全部端口 1 小时 |

</details>

每步可以查看详情、调整或跳过，结束后可查看结果与服务器交接单。中断后可重新检查并继续未完成的项目。改 SSH 或防火墙前，请保留原登录窗口，并准备好第二个连接。

### 2. 常用脚本

首页选 `2`，或运行 `vp toolbox`。10 个精选编号固定不变，8 个分类中也会标出对应的快捷编号。[完整目录](planning/TOOLBOX.md)共 53 项，其中 51 项可按条件运行。DD 重装系统和更换内核只提供风险说明。

[![常用脚本中的十个精选入口和八个分类](assets/readme/terminal-tools.png)](assets/readme/terminal-tools.png)

按 `F` 查看收藏，`R` 查看最近使用，`S` 搜索。在搜索结果输入 `F2` 收藏或取消收藏第 2 项。在最近使用输入 `D2` 移除第 2 条记录。直接输入数字仍需经过和分类相同的权限检查与确认。

<details>
<summary>常用精选 · 01 到 10</summary>

| 编号 | 常用精选 | 用途 |
| :---: | --- | --- |
| 01 | [3x-ui](https://github.com/MHSanaei/3x-ui) | 节点面板安装与管理 |
| 02 | [IPQuality](https://github.com/xykt/IPQuality) | IP 地区、类型及信誉检测 |
| 03 | [TcpQuality](https://github.com/ibsgss/TcpQuality) | 电信、联通、移动三网回程检测 |
| 04 | [NodeQuality](https://github.com/LloydAsp/NodeQuality) | VPS 综合性能与网络测评 |
| 05 | [Docker](https://docs.docker.com/engine/install/) | 检查、启动或按提示安装本机引擎 |
| 06 | [vnStat](https://github.com/vergoh/vnstat) | 汇总每日与每月流量 |
| 07 | [流媒体解锁检测](https://github.com/lmc999/RegionRestrictionCheck) | 流媒体及 AI 服务访问情况检测 |
| 08 | [NextTrace](https://github.com/nxtrace/NTrace-core) | 路由追踪 |
| 09 | [Speedtest CLI](https://www.speedtest.net/apps/cli) | 公网带宽测速 |
| 10 | [acme.sh](https://github.com/acmesh-official/acme.sh) | HTTPS 证书申请与续期 |

</details>

<details>
<summary>八大分类 · 11 到 18</summary>

| 分类 | 部分工具与功能 |
| --- | --- |
| 11 系统状态与磁盘 | tmux、btop、lnav、本机概览、[htop](https://github.com/htop-dev/htop)、[ncdu](https://dev.yorhel.nl/ncdu)、监听端口、软件源检查 |
| 12 网络检测与测速 | NetHogs、HTTP 分段计时、[NetQuality](https://github.com/xykt/NetQuality)、[MTR](https://github.com/traviscross/mtr)、[vnStat](https://github.com/vergoh/vnstat)、[iperf3](https://github.com/esnet/iperf)、NAT / IPv6 检查 |
| 13 整机与硬件测评 | [HardwareQuality](https://github.com/xykt/HardwareQuality)、[YABS](https://github.com/masonr/yet-another-bench-script)、[融合怪 ECS](https://github.com/oneclickvirt/ecs) |
| 14 SSH 与安全防护 | SSH 公钥管理、防火墙检查、[Fail2ban](https://github.com/fail2ban/fail2ban) |
| 15 面板与应用安装 | Lazydocker、Dockcheck、Gatus、[s-ui](https://github.com/alireza0/s-ui)、[Docker](https://docs.docker.com/engine/install/)、[Caddy](https://caddyserver.com)、[哪吒监控 Agent](https://github.com/nezhahq/nezha) |
| 16 内存与网络调优 | Swap、BBR、[tcpfit](https://github.com/Kylin010/tcpfit)、[Cloudflare WARP](https://gitlab.com/fscarmen/warp) |
| 17 域名与 TLS 证书 | DNS 解析、证书检查、[ddns-go](https://github.com/jeessy2/ddns-go) |
| 18 备份与数据迁移 | docker-volume-backup、[rsync](https://github.com/RsyncProject/rsync)、[restic](https://github.com/restic/restic)、[rclone](https://github.com/rclone/rclone)、本机配置备份 |

</details>

#### 九项按需工具

进入目录不会安装任何软件。新增入口缺少依赖时会列出包名，确认后才装，回车取消。原有 `latest` 入口继续按官方方式运行，保留原生菜单，不锁版本、不额外加参数（官方交互选项除外）。部分工具会自动补齐依赖或上传报告，请先查看说明。

| 命令 | 适合做什么 | 运行方式 |
| --- | --- | --- |
| `vp run tmux` | 新建、接回断线会话 | 系统包，按 Ctrl+B 再按 D 暂离 |
| `vp run btop` | 查看资源和进程 | 系统包，建议至少 80 列 |
| `vp run lnav` | 合并查看多份日志 | 只打开选定的文本日志，分享前请脱敏 |
| `vp run nethogs` | 按网卡和进程查带宽 | 需要抓包权限，退出即停 |
| `vp run http-timing` | 分析网站哪一段慢 | curl 单次 GET，区分 DNS、TCP、TLS、首字节和总耗时 |
| `vp run lazydocker` | 交互管理本机容器 | Docker 客户端和引擎均需 29 以上，可停止或删除容器 |
| `vp run dockcheck` | 查运行中容器的镜像更新 | 仅报告，不自动更新或重建容器 |
| `vp run gatus` | 持续检查自有 HTTPS 网站和证书 | 部署需 Docker 28 以上，面板默认绑定 `127.0.0.1:18080` |
| `vp run docker-volume-backup` | 备份一个普通本地卷 | 一次性容器，只读挂载源卷，不会自动停服 |

两款终端容器工具使用固定版本，每次临时下载并校验 SHA-256，退出时清理。两个镜像按版本和多架构索引摘要固定。详情见[来源登记](catalog/locks.tsv)和[使用限制](planning/TOOLBOX.md)。

### 3. 日常运维

首页选 `3`，或运行 `vp commands`。查看类操作直接运行，修改类操作按风险确认。查服务、端口和日志时优先使用本机已有的 Linux 命令。

<details>
<summary>日常运维的七类操作</summary>

| 分类 | 常用操作 |
| --- | --- |
| 服务管理 | 查看状态、启动、停止、重启服务 |
| 端口与防火墙 | 查监听端口、占用进程及 UFW 规则 |
| 服务器状态 | CPU、内存、Swap、磁盘、进程、网速 |
| 网络检测 | Ping、DNS、HTTP、TCP、IPv4 / IPv6 |
| 软件管理 | 查看更新、安装、升级、卸载软件 |
| 日志排查 | 服务日志、系统错误、内核与 OOM 记录 |
| SSH、安全与时间 | 登录记录、SSH 状态、时区、同步及重启检查 |

</details>

此菜单不额外下载第三方脚本，缺少相关系统工具时会提示。

## 常用命令

```bash
vp                       # 打开主菜单
vp status                # 查看服务器状态
vp cloud                 # 只查云厂商与本机性能监控插件
vp check --plan          # 查看云监控摘要和九步推荐方案
vp check                 # 云监控预检后进入九步初始化
vp toolbox               # 打开脚本合集
vp commands              # 打开常用命令合集
vp history               # 查看操作记录与配置恢复
```

<details>
<summary>更多快捷入口</summary>

```bash
vp run ipquality          # 直接运行 IP 检测
vp toolbox search 网络     # 搜索工具
vp toolbox detail tcpfit  # 查看工具说明
vp toolbox fav            # 收藏
vp toolbox recent         # 最近使用
vp diagnose ssh           # SSH 问题排查
vp diagnose disk          # 磁盘问题排查
vp wizard new             # 新机验收向导
vp wizard network         # 网络排查向导
vp doctor                 # 程序自检
vp update --check         # 查询最新发行版本
vp --version              # 查看版本
vp --help                 # 完整命令帮助
```

</details>

## 使用前了解这几件事

- 主要面向 Debian / Ubuntu VPS。不同内核、容器权限和网络环境可能影响部分功能。
- 改 SSH 密钥、端口或防火墙时，保留原登录窗口，按提示在自己的设备上测试新连接。本机防火墙与云安全组是两回事，外部规则需要在对应平台管理。
- 配置备份不是整机快照，不能撤销所有软件升级和第三方工具改动。测速、测评可能产生较大流量，第三方工具也可能联网提交报告。

[新手指南](docs/beginner-guide.md) · [备份与恢复指南](docs/recovery-guide.md) · [验收记录](planning/VALIDATION.md) · [更新记录](CHANGELOG.md)

## 更新与卸载

工具箱启动时不会自动更新。进入 **8 工具箱设置**，或直接用命令管理版本。

| 命令 | 设置 | 行为 |
| --- | :---: | --- |
| `vp update --check` | 4 | 只查询本仓库的发行记录，显示当前版本与可用版本 |
| `vp update` | 5 | 有新版时列出变更来源，输入 `y` 才下载并安装。回车取消 |
| `vp rollback` | 6 | 离线校验上一版，确认后切回。首次安装还没有上一版 |
| `vp uninstall` | — | 确认后移除启动命令和已登记的程序版本，保留配置、记录、备份与另装的工具 |

安装器从 [ithtelab/ithte-vps](https://github.com/ithtelab/ithte-vps) 下载固定版本，逐文件核对 SHA-256，再切换 `/usr/local/lib/ithte-vps/current`。更新时还会用 [release.tsv](release.tsv) 核对安装器。两者由同一仓库发布，完整性检查依赖仓库和 HTTPS 的可信度。

切换后会直接执行 `vp --version` 和 `vp doctor`。自检失败时尝试切回并复核，结果以终端提示为准。回退程序不撤销系统变更。若提示 SSH 或防火墙仍有恢复任务，请按[恢复指南](docs/recovery-guide.md)先处理，再管理版本。

## 来源与许可

基于 [johnnyliat/vpsdazi 7.0.7](https://github.com/johnnyliat/vpsdazi/tree/336821c0711bd57c85e498050a4c7f7c90db281a) 开发，保留原始历史和 [MIT License](LICENSE)。第三方工具由各自的项目维护，适用各自的许可证。

欢迎按自己的需求 Fork。提交改动前请阅读[维护规范](CONTRIBUTING.md)。常规问题请[提交 Issue](https://github.com/ithtelab/ithte-vps/issues)，安全问题请按[安全反馈说明](SECURITY.md)处理。
