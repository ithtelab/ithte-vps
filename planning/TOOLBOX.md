# 常用脚本与工具收录计划

[项目首页](../.github/README.md) · [贡献与验证规范](../CONTRIBUTING.md) · [现有目录](../catalog/tools.tsv)

这是 `iThte VPS` 的菜单设计稿。下面的编号从首页 `2 常用脚本` 进入后生效。仓库中的运行入口仍为上游版本。新增项目只核对了公开文档或源码，尚未集成、安装或实机验收。

## 01–10　常用精选

保留八个熟悉的键位。把需要谨慎确认的 tcpfit 和 WARP 移到调优分类，腾出的两个位置放 Docker 和 vnStat，方便部署应用和查流量。精选是指向目录的快捷方式，收藏和最近使用不改变编号。

| 编号 | 工具 | 使用场景 | 工具 ID |
| --- | --- | --- | --- |
| 01 | 3x-ui | 安装或打开已有面板 | `xui` |
| 02 | IPQuality | 查出口 IP 的地区、类型和信誉 | `ipquality` |
| 03 | TcpQuality | 看三网回程 | `tcpquality` |
| 04 | NodeQuality | 新机整机测评，运行前提示流量消耗和报告上传 | `nodequality` |
| 05 | Docker | 检查容器运行环境，按需安装或启动 | `docker` |
| 06 | vnStat | 看本机按日、按月累计的流量 | `vnstat` |
| 07 | 流媒体解锁检测 | 检查服务可用性 | `unlock-media` |
| 08 | NextTrace | 查看目标路由经过哪些节点 | `nexttrace` |
| 09 | Speedtest CLI | 测公网带宽，提示流量消耗 | `speedtest` |
| 10 | acme.sh | 申请证书与管理续期 | `acme` |

## 11–18　完整分类

按上游 7.0.7 核对，共 44 条记录。其中 21 项内置、5 项已审核外部工具、16 项受限外部工具，共 42 项具备菜单入口资格。实际能否执行仍取决于系统、架构、依赖、权限与确认结果。

| 编号 | 分类 | 数量 | 目录内容 |
| --- | --- | ---: | --- |
| 11 | 系统与磁盘 | 9 | 本机概览、端口监听、htop、ncdu、失败服务、APT 诊断、基础组件、时区同步、日志限额 |
| 12 | 网络与 IP | 10 | IPQuality、流媒体解锁检测、TcpQuality、NetQuality、NextTrace、MTR、iperf3、vnStat、Speedtest CLI、NAT 与 IPv6 检查 |
| 13 | 整机测评 | 4 | NodeQuality、HardwareQuality、YABS、融合怪 ECS |
| 14 | SSH 与安全 | 3 | SSH 公钥、防火墙与暴露检查、Fail2ban |
| 15 | 面板与应用 | 5 | 3x-ui、s-ui、Docker、Caddy、哪吒监控 |
| 16 | 内存与网络调优 | 4 | Swap、BBR、tcpfit、Cloudflare WARP |
| 17 | 域名与证书 | 3 | acme.sh、DNS 与证书检查、ddns-go |
| 18 | 备份与迁移 | 4 | 本机配置备份列表、rsync、restic、rclone |

**隔离的两项**保留说明，不放入可运行菜单。DD 重装可能覆盖系统盘和数据。更换第三方内核可能造成启动失败、驱动不兼容或网络失联。两项都不能通过收藏、搜索或命令行绕过限制。

### 导航约定

- `F` 打开收藏，`R` 查看最近使用，`S` 按中文名、英文名或关键词搜索，`0` 返回上一级。底栏显示当前页按键含义，首页的 `R` 仍为刷新。
- 原版分类会过滤精选。新设计在完整分类中保留精选，并标出它的快捷编号，避免找不到工具。每个工具共用同一个 ID 和执行入口。
- 首页 `4`、`5`、`6`、`7` 分别直达网络、应用、安全、备份相关功能。按 `0` 回到进入前的页面。历史恢复与查看备份列表分开显示。
- 收藏或最近使用中的工具如果已下架，显示原因并允许移除记录。不能让旧编号自动指向另一个工具。

## 候选工具

### 第一批建议

优先补齐现有工具无法回答的问题，按需启动，避免在新机初始化时一次装齐。表中链接指向项目和发行版资料。

| 使用问题 | 工具或功能 | 建议入口 | 选择依据与验收重点 |
| --- | --- | --- | --- |
| SSH 断了，怎么回到正在跑的任务？ | [tmux](https://github.com/tmux/tmux) · [Ubuntu 22.04](https://packages.ubuntu.com/jammy/tmux) | 11 系统 | 原版已有可选安装项。增加新建、列出和接回本人会话，区分 SSH 断开与主机重启。 |
| 现在是谁占满带宽？ | [NetHogs](https://github.com/raboof/nethogs) · [Ubuntu 22.04](https://packages.ubuntu.com/jammy/nethogs) | 12 网络 | vnStat 看累计流量，NetHogs 看进程。验证网卡选择、权限不足、退出后进程清理。 |
| 多个服务同一时刻发生了什么？ | [lnav](https://github.com/tstack/lnav) · [Debian 12](https://packages.debian.org/bookworm/lnav) | 11 系统 | 将选定日志按时间合并。默认限制范围，检查日志轮转、大文件和敏感内容遮挡。 |
| 网站慢在哪个阶段？ | [curl 计时](https://curl.se/docs/manpage.html#-w) · [httpstat](https://github.com/reorx/httpstat) | 12 网络 | 扩展已有 HTTP 检查，显示 DNS、连接、TLS、首字节、总耗时。优先复用 curl，累计时间点不能直接相加。拒绝在历史记录保存带凭据的 URL。 |

### 第二批建议

这些工具需要 Docker、持续运行或更多终端空间，先验证使用条件。

| 工具 | 建议入口 | 适用场景与边界 |
| --- | --- | --- |
| [Lazydocker](https://github.com/jesseduffield/lazydocker/blob/v0.25.2/README.md#requirements) | 15 应用 | 在终端集中看容器日志和资源。v0.25.2 文档要求 Docker 29 以上，检查引擎版本及权限，不为适配工具自动升级。 |
| [Dockcheck](https://github.com/mag37/dockcheck) | 15 应用 | 按需检查容器镜像是否有更新。先核对 Compose、jq、regctl 等依赖，默认只报告，不拉起更新或重建业务。 |
| [Gatus](https://github.com/TwiN/gatus) | 15 应用 | 持续检查自有服务与 TLS 证书到期时间。说明常驻开销和通知凭据管理，整机离线检测应从另一台主机执行。 |
| [docker-volume-backup](https://github.com/offen/docker-volume-backup) | 18 备份 | 适合数据卷备份。涉及[暂停服务](https://offen.github.io/docker-volume-backup/how-tos/stop-containers-during-backup.html)需单独确认，用临时卷[演练恢复](https://offen.github.io/docker-volume-backup/how-tos/restore-volumes-from-backup.html)后再标记可用。 |
| [btop](https://github.com/aristocratos/btop) | 11 系统 | 宽屏展示资源趋势。保留 htop，检查窄屏、字符集和资源占用后按需提供。 |

## 从提案到可用

以“按进程看带宽”为例，先确认 NetHogs 能补足整机统计，再验证 Debian 和 Ubuntu 上的包来源、权限、流量显示和退出行为。只有完成登记、实现、测试和文档更新才计入可运行目录。后续调整精选时单独评估，不挤占既有键位。
