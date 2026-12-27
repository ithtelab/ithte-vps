# 九项按需工具的验收记录

[工具目录](TOOLBOX.md) · [维护规范](../CONTRIBUTING.md) · [系统变更测试矩阵](../docs/TEST_MATRIX.md)

## 如何复测

从干净检出开始，在隔离 Linux 环境执行下列命令。完整回归已包含下面列出的专项测试。定位问题时可单独执行相应文件。

```bash
./bin/vp --version
bash tests/test-catalog.sh
bash tests/test-vp.sh
bash tests/test-library.sh
bash tests/test-on-demand.sh
bash tests/test-terminal-tools.sh
bash tests/test-http-timing.sh
bash tests/test-docker-cli.sh
bash tests/test-container-apps.sh
bash tests/run.sh
```

专项测试使用临时目录、样本和替代命令。维护下载入口时还要核对 [locks.tsv](../catalog/locks.tsv) 中的来源、架构、版本及 SHA-256，分别在有真实终端和 Docker 引擎的可丢弃环境复验。不要使用业务数据卷。

## 开发版交互验收

本次环境为 Debian 12.15、amd64、Docker 客户端和引擎 29.10.2。隔离机使用本地软件源、预先校验的官方文件和镜像。下表记录在该环境中执行的步骤和观察结果，供后续升级逐项复核。

| 入口 | 验收步骤和结果 |
| --- | --- |
| tmux | 首次缺包时取消，确认没有安装。再次选择并同意安装，新建会话、暂离、接回并退出。 |
| btop、lnav、NetHogs | 按需安装，分别打开资源界面、选取测试日志、选择测试网卡。按 Q 正常退出。 |
| HTTP 分段计时 | 请求本机的 HTTPS 测试服务。200 显示计时，302 停在当前响应，不受信任的证书报错。工具箱历史没有写入测试 URL。 |
| Lazydocker | 经校验后启动终端界面，能看到运行中的测试容器，按 Q 退出。 |
| Dockcheck | 使用本地 HTTPS 镜像仓库样本分别返回当前摘要和不同摘要。两次均正确区分更新状态，仓库只收到 HEAD 和 GET，容器 ID 未变。无法连接时未报告为最新。 |
| Gatus | 创建、检查本机健康端点、停止、再启动、停止并移除。只发布回环端口，移除后专属网络已消失，配置与 SQLite 数据仍在。另用占用中的端口触发启动失败，原监听仍可连接，容器、网络和数据目录清单回到操作前的状态。 |
| docker-volume-backup | 用含空格和中文文件名的测试卷创建本地归档，恢复到另一个空白卷，比对目录和文件 SHA-256，内容一致。 |

## 待单独验证

- arm64 安装文件已核对散列，尚未在 arm64 系统运行。
- 隔离机未直连公网镜像仓库。Gatus 本机健康检查不代表外部目标可达。
- 数据库一致性、异地恢复和整机重装不在这次归档验收范围内。
- 未在生产 VPS 改动 SSH、UFW 或内核。相关变更另按系统测试矩阵验收。
