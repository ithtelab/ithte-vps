<p align="center"><strong>简体中文</strong>　·　<a href="README.en.md">English</a></p>

<a href="#快速开始"><picture><source media="(prefers-color-scheme: dark)" srcset="../assets/readme/cover-zh-dark.png"><img src="../assets/readme/cover-zh.png" alt="黑天鹅 · iThte VPS，从首次登录到日常运维" width="100%"></picture></a>

<div align="center">

## iThte VPS · 中文 SSH 工具箱

登录 Debian 或 Ubuntu 服务器，输入 `vp` 查看主机状态。<br>从配置新机、排查带宽占用，到备份 Docker 数据卷，都可以在这里完成。

**[快速开始](#快速开始)**　**[工具目录](../planning/TOOLBOX.md)**　**[常用命令](../README.md#常用命令)**　**[更新记录](../CHANGELOG.md)**

[![CI](https://github.com/ithtelab/ithte-vps/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/ithtelab/ithte-vps/actions/workflows/ci.yml) &nbsp; [![Integration](https://github.com/ithtelab/ithte-vps/actions/workflows/integration.yml/badge.svg?branch=main)](https://github.com/ithtelab/ithte-vps/actions/workflows/integration.yml)

</div>

<a href="../assets/readme/terminal-home.png"><picture><source media="(max-width: 540px)" srcset="../assets/readme/terminal-compact.png"><img src="../assets/readme/terminal-home.png" alt="vp 首页，查看 CPU、内存、磁盘和八个菜单入口" width="100%"></picture></a>

<p align="center"><kbd>D</kbd> 主机详情　 ·　 <kbd>R</kbd> 刷新　 ·　 <kbd>0</kbd> 退出　 ·　 <a href="../assets/readme/terminal-compact.png">手机窄屏预览</a></p>

## 快速开始

### 一键安装

用 root 登录你的 Debian 或 Ubuntu 服务器，或先运行 `sudo -i`。确认已装好 curl，核对[安装脚本](../install.sh)后，在 Bash 中执行。

```bash
(set -o pipefail; curl -qfsSL --proto '=https' https://raw.githubusercontent.com/ithtelab/ithte-vps/main/install.sh | bash)
```

**装好一次，以后输入 `vp`。** 换目录、重新登录后都能用。安装只部署工具箱，九步初始化和常用脚本按需执行。

```bash
vp
```

| 查看版本 | 检查更新 | 确认升级 | 回退上一版 |
| :---: | :---: | :---: | :---: |
| `vp --version` | `vp update --check` | `vp update` | `vp rollback` |

更新来自本仓库，启动时不会自动更新。也可在 **8 工具箱设置** 里检查更新、升级或离线回退。[查看安装与恢复说明](../README.md#更新与卸载)

<details>
<summary>已有原版，或想直接从源码运行？</summary>

`vp` 与原版 `vpsdazi` 分开安装。iThte VPS 使用 `/var/lib/ithte-vps/state` 存放记录和备份，原版数据留在原处。避免同时修改同一台服务器的系统配置。

如果只想查看源码，可在仅限 root 写入的目录核对后运行。源码入口不会管理全局安装。

```bash
git clone https://github.com/ithtelab/ithte-vps.git &&
cd ithte-vps &&
./bin/vp
```

</details>

## 新机到手，哪些设置需要改？

用 `vp cloud` 在本机查看云厂商和性能监控插件，全程不联网。首页选 **1 新机初始化** 时也会先做[云监控预检](../docs/beginner-guide.md#云监控预检)。按回车保留插件，继续查看九步方案。

只有通过校验的阿里云标准 CloudMonitor 插件可在工具箱内确认卸载。腾讯云、华为云和 DigitalOcean 提供官方维护说明，手动处理后可在说明页按 `2` 重新检测。

`vp check --plan` 可以一起查看预检摘要和配置建议。下图是测试机的前两步。它已经有 Swap，系统时间还没同步。

[![九步初始化的前两步，逐项对照时区、时间同步、Swap 和 BBR 的当前状态与建议](../assets/readme/terminal-plan.png)](../assets/readme/terminal-plan.png)

九个步骤都可以查看详情或跳过。改 SSH 密钥、端口或防火墙时，保留原登录窗口，按提示另开连接验证。[查看全部九步](../README.md#三大功能)

## 谁在占带宽？

在 **2 常用脚本** 里按 <kbd>S</kbd>，搜「带宽」。看进程选 **NetHogs**，测两台机器之间的速度选 **iperf3**，查公网速度选 **Speedtest CLI**。

[![搜索带宽得到三个工具，输入 F1 把 NetHogs 加入收藏](../assets/readme/terminal-search.png)](../assets/readme/terminal-search.png)

输入 `F1` 收藏第一项。下次回到常用脚本，按 <kbd>F</kbd> 就能找到它，按 <kbd>R</kbd> 可以查看最近用过的工具。也可以直接浏览 [10 个精选入口和 8 个分类](../assets/readme/terminal-tools.png)。

## 网站打开慢，时间花在哪？

运行 `vp run http-timing`，输入自己的网站地址。它发一次 GET 请求，分别列出 DNS 解析、TCP 建连、TLS 握手、等待和传输时间，遇到跳转就停在当前响应。

[![本机 HTTPS 测试，TLS 握手用了 2.82 毫秒，总耗时 3.64 毫秒](../assets/readme/terminal-timing.png)](../assets/readme/terminal-timing.png)

这次本机测试里，TLS 握手占了大部分时间。换成自己的网站，可以先看哪一步耗时最长。请求等待还包含网络往返时间，不能直接当成服务端处理时间。

## 把常用工具留在手边

浏览目录不会安装软件。使用下列九项工具时，如果缺少依赖，先看包名再决定是否安装，直接回车即可取消。

| 想做什么 | 运行命令 | 用完以后 |
| --- | --- | --- |
| 断开 SSH 后继续任务 | `vp run tmux` | 按 `Ctrl+B` 再按 `D` 暂离，再次运行可接回 |
| 看 CPU、内存和进程 | `vp run btop` | 按 `Q` 退出 |
| 合并查看多份日志 | `vp run lnav` | 按 `Q` 退出，分享日志前先脱敏 |
| 按进程看实时流量 | `vp run nethogs` | 退出即停止统计 |
| 排查网站响应慢 | `vp run http-timing` | 单次请求完成后返回 |
| 管理本机容器 | `vp run lazydocker` | 容器操作会保留，退出前核对状态 |
| 查镜像更新 | `vp run dockcheck` | 只报告结果，不重建容器 |
| 持续检查网站和证书 | `vp run gatus` | 容器常驻，再次运行可管理，面板默认仅本机访问 |
| 备份一个本地数据卷 | `vp run docker-volume-backup` | 归档留在本机，建议恢复到空卷验证 |

[查看 53 项目录及运行限制](../planning/TOOLBOX.md) · [Docker 版本和访问限制](../planning/TOOLBOX.md#docker-工具) · [验收记录](../planning/VALIDATION.md)

---

由 [黑天鹅](https://github.com/ithtelab) 维护，基于 [johnnyliat/vpsdazi 7.0.7](https://github.com/johnnyliat/vpsdazi/tree/336821c0711bd57c85e498050a4c7f7c90db281a) 开发，保留原始提交历史和 [MIT 许可](../LICENSE)。第三方工具遵循各自的许可。

[完整使用说明](../README.md)　·　[新手指南](../docs/beginner-guide.md)　·　[备份与恢复](../docs/recovery-guide.md)　·　[反馈问题](https://github.com/ithtelab/ithte-vps/issues)　·　[安全反馈](../SECURITY.md)

<details>
<summary>开发者资料</summary>

[维护规范](../CONTRIBUTING.md) · [工具清单](../catalog/tools.tsv) · [下载来源与校验值](../catalog/locks.tsv) · [测试矩阵](../docs/TEST_MATRIX.md)

终端图取自 Debian 12 隔离环境的实际输出。封面沿用 [Swan UI](https://github.com/ithtelab/swan-ui) 的天鹅标识。

</details>
