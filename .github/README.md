# iThte VPS

[![CI](https://github.com/ithtelab/ithte-vps/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/ithtelab/ithte-vps/actions/workflows/ci.yml)
[![Integration](https://github.com/ithtelab/ithte-vps/actions/workflows/integration.yml/badge.svg?branch=main)](https://github.com/ithtelab/ithte-vps/actions/workflows/integration.yml)

面向 Debian 和 Ubuntu 的中文 SSH 工具箱。保留九步新机初始化，加入主机概览、工具搜索、收藏和最近使用。用一个短命令 `vp` 进入。

[使用说明](../README.md) · [完整工具目录](../planning/TOOLBOX.md) · [新手指南](../docs/beginner-guide.md) · [维护规范](../CONTRIBUTING.md) · [安全反馈](../SECURITY.md)

## 从源码运行

当前为**开发版**，独立的一键安装和自动更新尚未开放。交互主菜单需 root。在自己的 VPS 上选择 root 独占目录，确认来源和代码后运行。

```bash
git clone https://github.com/ithtelab/ithte-vps.git
cd ithte-vps
./bin/vp
```

在仓库根目录执行 `export PATH="$PWD/bin:$PATH"`，本次会话就能直接使用 `vp`。源码与原版共用 `/var/lib/vpsdazi` 的兼容状态和配置备份，已有原版安装时请避免交替操作。

## 黑天鹅主菜单

桌面双列、手机单列。按 `D` 看主机详情，`R` 刷新，`0` 退出。

```text
  主要菜单 ───────────────────────────────────────────
  [1] 新机初始化                [2] 常用脚本
  [3] 日常运维                  [4] 网络检测
  [5] 应用部署                  [6] 安全管理
  [7] 备份与恢复                [8] 工具箱设置
```

## 这次新增的九项工具

| 想做什么 | 进入常用脚本后选择 | 可用入口 |
| --- | --- | --- |
| 接回 SSH 会话、看资源或合并日志 | 11 系统状态与磁盘 | tmux、btop、lnav |
| 看谁占带宽、排查网站慢 | 12 网络检测与测速 | NetHogs、HTTP 分段计时 |
| 管理容器、查看更新、监测网站 | 15 面板与应用安装 | Lazydocker、Dockcheck、Gatus |
| 备份一个本机数据卷 | 18 备份与数据迁移 | docker-volume-backup |

目录共 53 项，含 51 项可按条件运行的工具及 2 项隔离说明。精选 `05` 为 Docker，`06` 为 vnStat，tcpfit 和 WARP 在调优分类。按 `F` 看收藏、`R` 看最近使用、`S` 搜索。

```bash
vp toolbox search 带宽
vp toolbox detail gatus
vp run http-timing
```

新增入口缺少依赖时先提示，确认后才安装。Docker 工具只使用本机默认引擎。Dockcheck 只报告更新，Gatus 需要常驻容器，数据卷归档保存在本机。详细限制与恢复注意事项见[工具目录](../planning/TOOLBOX.md)。

## 来源与许可

由 [ithtelab](https://github.com/ithtelab) 维护，基于 johnnyliat 的 [vpsdazi 7.0.7 · 336821c](https://github.com/johnnyliat/vpsdazi/tree/336821c0711bd57c85e498050a4c7f7c90db281a) 独立开发。保留原始提交历史及 [MIT 许可](../LICENSE)。第三方工具遵循各自的许可证。
