# 常用脚本与工具目录

[项目首页](../.github/README.md) · [贡献与验证规范](../CONTRIBUTING.md) · [现有目录](../catalog/tools.tsv) · [验收记录](VALIDATION.md)

[安装 iThte VPS](../docs/beginner-guide.md) 后，在 `vp` 首页选择 `2 常用脚本`，或运行 `vp toolbox`。下面的编号只在脚本菜单中生效。浏览目录不安装软件，运行前先看工具说明。工具 ID 可用于 `vp run <ID>` 和 `vp toolbox detail <ID>`。

工具箱自身的版本管理在首页 `8 工具箱设置`。按 `4` 检查更新、`5` 更新程序、`6` 回退到上一版，对应 `vp update --check`、`vp update`、`vp rollback`。更新工具箱不会批量升级第三方程序或替换运行中的容器。

[云监控预检](../docs/beginner-guide.md#云监控预检)位于首页 `1 新机初始化` 的九步方案之前，不占用脚本编号。`vp cloud` 只查云厂商和本机性能监控插件，`vp check --plan` 还会显示九步建议。两条命令均只读。仅阿里云标准 CloudMonitor 在通过校验后可由安装版交互维护。其余插件请参阅官方说明，手动处理后在说明页按 `2` 重新检测。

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

当前共 53 条记录，其中 26 项内置、5 项已审核外部工具、20 项受限外部工具，共 51 项具备菜单入口资格。是否可运行取决于具体系统、架构、依赖、权限与确认结果。

| 编号 | 分类 | 数量 | 目录内容 |
| --- | --- | ---: | --- |
| 11 | 系统与磁盘 | 12 | 本机概览、端口监听、tmux、htop、btop、ncdu、lnav、失败服务、APT 诊断、基础组件、时区同步、日志限额 |
| 12 | 网络与 IP | 12 | IPQuality、流媒体解锁检测、TcpQuality、NetQuality、NextTrace、MTR、iperf3、vnStat、NetHogs、HTTP 分段计时、Speedtest CLI、NAT 与 IPv6 检查 |
| 13 | 整机测评 | 4 | NodeQuality、HardwareQuality、YABS、融合怪 ECS |
| 14 | SSH 与安全 | 3 | SSH 公钥、防火墙与暴露检查、Fail2ban |
| 15 | 面板与应用 | 8 | 3x-ui、s-ui、Docker、Caddy、哪吒监控、Lazydocker、Dockcheck、Gatus |
| 16 | 内存与网络调优 | 4 | Swap、BBR、tcpfit、Cloudflare WARP |
| 17 | 域名与证书 | 3 | acme.sh、DNS 与证书检查、ddns-go |
| 18 | 备份与迁移 | 5 | 本机配置备份列表、rsync、restic、docker-volume-backup、rclone |

**隔离的两项**保留说明，不放入可运行菜单。DD 重装可能覆盖系统盘和数据。更换第三方内核可能造成启动失败、驱动不兼容或网络失联。两项都不能通过收藏、搜索或命令行绕过限制。

### 导航

- `F` 打开收藏，`R` 查看最近十项，`S` 按名称、ID 或关键词搜索，英文不区分大小写。按 `0` 返回来源页，首页的 `R` 仍为刷新。
- 选中结果时输入编号。`F2` 收藏或取消收藏第 2 项，最近列表中 `D2` 移除第 2 条。失效记录保留说明并可移除，工具下架后不能凭历史编号执行。
- 完整分类保留精选，并标出对应的快捷编号。首页的 `4`、`5`、`6` 直达网络、应用和安全。`7` 区分数据迁移工具、本机配置备份列表与历史恢复。

## 按需运行

新增的九项不随打开菜单批量安装。工具发现依赖缺失时列出软件包，确认后刷新 APT 并模拟安装。若计划移除或升级已有包则停止，安装后复核实际命令。APT 已装好的软件包会保留。第一次使用 Docker 工具时，未检测到引擎和客户端才会提供安装入口。已有引擎不可用、版本太低或正在使用远程上下文时，新增工具不会自动重启、升级或操作远端引擎。

### 终端和网络

| 工具 ID | 使用方法 | 范围 |
| --- | --- | --- |
| [`tmux`](https://github.com/tmux/tmux) | 新建或接回当前账号的会话。按 Ctrl+B 再按 D 暂离 | 断开 SSH 后任务仍可运行，重启系统后不保留 |
| [`btop`](https://github.com/aristocratos/btop) | 查看 CPU、内存、磁盘、网络和进程，按 Q 退出 | 80 列以下会先提示。原生进程操作会影响业务 |
| [`lnav`](https://github.com/tstack/lnav) | 多个日志编号用空格分隔，按 Q 退出 | 按清单选择本机普通文本日志，使用保护模式。正文不会自动脱敏 |
| [`nethogs`](https://github.com/raboof/nethogs) | 选网卡，按进程查看流量，按 Q 退出 | 需要抓包权限。日、月累计流量请用 vnStat |
| [`http-timing`](https://curl.se/docs/manpage.html) | 输入自有 http 或 https 地址，检查 DNS、TCP、TLS、首字节和总耗时 | 单次 GET，超时 10 秒，不跟随跳转。设置 8 MiB 下载限制，旧版 curl 对未知长度响应可能无法强制限制 |

计时输出区分相邻阶段差值和从开始计算的累计值。代理可能改变解析与建连的目标。请避免把令牌或密码放进 URL。工具箱历史只记录工具 ID，直接把网址写在命令行时仍可能被终端历史保存。

### Docker 工具

| 工具 ID | 固定来源 | 运行边界 |
| --- | --- | --- |
| [`lazydocker`](https://github.com/jesseduffield/lazydocker/tree/v0.25.2) | v0.25.2，amd64 / arm64 | 客户端和引擎均需 Docker 29 以上。能管理、重启和删除容器，按 Q 退出 |
| [`dockcheck`](https://github.com/mag37/dockcheck/tree/v0.8.4) | v0.8.4 与 [regctl v0.12.1](https://github.com/regclient/regclient/releases/tag/v0.12.1)，amd64 / arm64 | 只查运行中容器。会向镜像仓库查询名称和标签，使用隔离的临时配置，私有镜像可能无法核实 |
| [`gatus`](https://github.com/TwiN/gatus/tree/v5.38.0) | ghcr.io/twin/gatus v5.38.0 | 部署需 Docker 28 以上。专属桥接网络，宿主机只绑定 127.0.0.1。每分钟检查一次目标，证书有效期阈值为 7 天 |
| [`docker-volume-backup`](https://github.com/offen/docker-volume-backup/tree/v2.52.0) | offen/docker-volume-backup v2.52.0 | 单次本地卷归档，容器禁用网络，不映射 Docker 套接字，不自动停服 |

两个终端程序每次临时下载，按 [locks.tsv](../catalog/locks.tsv) 校验 SHA-256 后才解包或执行。两个镜像同时固定版本和官方多架构索引摘要。已有相同摘要时复用缓存，不自动清理业务镜像。

### 查看 Gatus 面板

输入自有 HTTPS 域名或普通路径。默认面板端口为 18080，无需向公网开放。要从自己的电脑查看，请在本地终端建立 SSH 隧道，按实际地址和端口替换示例参数。

```bash
ssh -N -L 18080:127.0.0.1:18080 user@your-vps
```

浏览器访问 `http://127.0.0.1:18080`。本机有访问权限的用户也可以查看面板。部署后再次运行 `vp run gatus` 可查状态、停止或启动。停止后才能移除容器及空闲的专属网络，不删除 `/var/lib/ithte-vps/gatus.*` 的配置和历史。当前不配置通知，整机离线检查应从其他主机进行。

### 备份与恢复

只支持 Docker 默认本地驱动、无自定义挂载选项的卷。跳过空卷、链接、特殊文件和含控制字符的文件名。镜像就绪后再次检查源卷，按只读方式挂载，同时预估临时文件和最终归档的空间。完成后核对 gzip、归档路径、文件名和大小，并与备份前后的源清单对照。

归档路径为 `/var/lib/ithte-vps/backup.<卷名>.<随机串>/data.tar.gz`，文件权限为 `600`。本机归档未经加密。在线复制无法保证应用事务一致，也无法识别全部同大小内容变化。数据库应使用自身工具做一致性导出。将备份恢复到空白测试卷并验证后再考虑切换，详见[恢复指南](../docs/recovery-guide.md)。
