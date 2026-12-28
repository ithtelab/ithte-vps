# iThte VPS 维护规范

本项目面向 Debian 和 Ubuntu 的 SSH 终端。目标是让用户知道每一步将改变什么、如何确认生效，以及失败后如何恢复。

[首页与范围](.github/README.md) · [菜单与收录计划](planning/TOOLBOX.md) · [已有工程约束](AGENTS.md) · [安全反馈](SECURITY.md)

## 1. 先定位变更

| 任务 | 主要文件 | 同步检查 |
| --- | --- | --- |
| 菜单、编号、命令 | `bin/vp`、`core/vp.sh`、`bin/vpsdazi`、`core/ui.sh` | 交互菜单、CLI、帮助、窄屏、无色模式、终端样张 |
| 检测与推荐 | `core/detect.sh`、`core/rules.sh` | 预览与执行依据、未知状态、已有业务保护 |
| 云监控预检 | `core/cloud.sh`、`core/cloud-maintenance.sh`、`scripts/cloud-state.sh`、`catalog/cloudmonitor.tsv` | [支持范围](planning/CLOUD.md)、厂商与插件证据、阿里云官方包文件指纹、单项确认、备份与恢复 |
| 初始化、恢复、记录 | `core/exec.sh`、`core/state.sh` | 进度键、事务锁、备份、恢复确认、断点续跑 |
| 常用脚本 | `catalog/tools.tsv`、`catalog/locks.tsv`、`core/toolbox.sh`、`core/tools-*.sh` | 来源、分类、权限、平台、运行限制、搜索与收藏 |
| 日常运维、诊断 | `core/commands.sh`、`core/diagnostics.sh` | 只读边界、参数检查、影响预览、错误反馈 |
| 安装与升级 | `scripts/install-engine.sh`、`scripts/build-installer.sh`、`core/release.sh`、`scripts/check-release.sh` | 版本、固定提交、文件清单、`install.sh` 与 `release.tsv`、更新确认、回退、卸载范围 |

### 仓库与提交

- `origin` 指向 [ithtelab/ithte-vps](https://github.com/ithtelab/ithte-vps)，`upstream` 指向 [johnnyliat/vpsdazi](https://github.com/johnnyliat/vpsdazi)。需要的上游修复单独引入，提交说明记录来源提交及兼容性验证，保留 MIT 署名。
- 从 `main` 建短期分支。建议使用 `feat/主题`、`fix/主题`、`docs/主题`，示例为 `feat/traffic-by-process`。一次提交只解决一个问题，标题写清动作与对象，例如“工具箱：增加进程流量入口”。功能变更、批量排版、发布清单分开提交。
- 文件使用 UTF-8、LF。TSV 保留真实制表符和空字段。文档写明已实现、计划中、尚未验证的边界。不要提交密钥、订阅链接、个人 IP、原始日志和未经脱敏的截图。
- 项目首页用 `.github/README.md`，完整说明在根 `README.md`。开发时用 `./bin/vp`，安装后用 `vp`。勿将源码目录加入全局 `PATH`。开发构建的固定提交标记为 `UNPUBLISHED`，只允许本地安装与测试。
- 安装版命令为 `/usr/local/bin/vp`，程序目录为 `/usr/local/lib/ithte-vps`，root 状态目录为 `/var/lib/ithte-vps/state`。保护同名程序、上游安装和旧状态，不自动迁移或合并记录。卸载时保留状态与备份，不能删除还存放 Gatus 配置和卷归档的 `/var/lib/ithte-vps`。

## 2. 收录一个新工具

1. 用[工具提案](.github/ISSUE_TEMPLATE/tool.md)说明使用场景和现有功能差异。给出官方仓库、文档、许可、维护情况、支持的系统和架构。已有系统命令能完成时优先复用。
2. 核对下载域名、更新方式、额外下载、依赖、管理员权限、外发数据、流量、写盘、端口和服务影响。涉及第三方程序时区分“链接到上游”“下载并执行”和“复制源码”，核对对应许可证。评估无法完成时保留在提案中。
3. 分配稳定的英文工具 ID，不以菜单序号作为主键。按 `catalog/tools.tsv` 表头填写 22 列，核对第 16 列执行状态和第 19 列排序。外部入口按 `catalog/locks.tsv` 的 10 列登记来源与架构。原有 `latest` 条目沿用原有入口限制。新增独立程序按平台登记官方 URL 和 SHA-256，容器镜像按标签和官方多架构索引摘要登记。不要用同名标签替代摘要。
4. 在统一执行入口处理依赖、权限、确认、返回码和结果复核。首页快捷方式、分类、搜索、收藏、最近使用、CLI 都引用同一 ID。未知或禁用条目不得执行，受限项保留相同确认。取消、输入结束、权限不足时均不修改系统。
5. 在 `tests/fixtures/catalog.tsv` 独立登记预期 ID、分类、排序与状态。运行 `bash tests/test-catalog.sh` 并核对新增工具的锁定规则、启动测试和交互退出路径。更新 `planning/TOOLBOX.md` 及用户帮助。

下架时保留旧 ID 的解释，清理失效入口，验证旧收藏和历史记录可正常显示。不得复用已退役 ID 指代另一款工具。

## 3. 交互与系统变更

- 延续黑天鹅、冰蓝色和冷白字的终端风格。窄屏可缩短说明，保留编号与状态。无彩色时仍能区分成功、未确认、跳过和失败。
- 首页 `0` 始终退出，子菜单 `0` 返回来源页。常用脚本的 `01–10` 与 `11–18` 分别留给精选和分类，同义数字输入行为一致。快捷入口不能跳过原有确认。
- [云监控预检](docs/beginner-guide.md#云监控预检)在九步方案之前运行。厂商与性能监控插件分开判断，只读本机证据，不联网探测。`vp cloud`、`vp check --plan` 和交互预检共用判断逻辑，预检不改变九步编号、快照和进度。
- 交互维护仅限阿里云标准 CloudMonitor C++ 插件。须由当前正式安装的 `vp` 在 root 交互终端发起，同时核对平台、官方包指纹、安装目录、服务和本机状态。证据不足、有定制任务、正在安装、已有续跑进度或待恢复任务时保留现状。腾讯云、华为云、DigitalOcean 仅提供本机检测、官方指引和重新检测，不执行维护。主机安全、云助手、共享管理组件与 cloud-init 不在操作范围内。
- 回车保留插件，卸载需单独确认并备份，执行后复核，失败时尝试恢复并验证。未核实完成的 `cloud-backups/*/pending` 由 `vp doctor` 提示，暂停九步写入并保留只读入口。不可自动清除标记或将私有备份、执行日志写入公开材料。详见[恢复指南](docs/recovery-guide.md#云监控插件的备份与恢复)。
- 初始化的展示步号、内部步骤 ID 和结果键分开维护。涉及步骤改动时同步检查 [设计文档](docs/ONECLICK_DESIGN.md) 和 [实现记录](docs/V6_HANDOFF.md)，旧进度未经复核不能直接跳过。
- 写操作按“读现状 → 显示影响 → 明确确认 → 备份 → 执行 → 复核 → 记录”处理。失败时说明恢复情况和剩余人工动作。SSH 与防火墙变更保留独立连接验证、超时保护及重启恢复，不能只依赖命令退出码。

## 4. 验证与合并

按需工具的专项测试、交互验收步骤与未测范围见[九项工具验收记录](planning/VALIDATION.md)。

按受影响范围记录结果，使用[变更模板](.github/PULL_REQUEST_TEMPLATE.md)。每次修复尽量先用回归测试重现问题。缺少的验证明确标为未测。

| 范围 | 至少检查 |
| --- | --- |
| 文档 | 站内链接、官方资料、键位和工具 ID、当前状态、敏感信息、`git diff --check` |
| Bash 与目录 | 按 [CI](.github/workflows/ci.yml) 对脚本执行语法检查及 ShellCheck，在隔离 Linux 环境运行 `bash tests/run.sh`，覆盖成功、取消、缺依赖、权限不足、异常和重复运行 |
| 终端交互 | 80、60、40 列和更窄的手机终端，含无色、非交互、中文宽度、返回路径、快捷键及同名 CLI |
| 云监控预检 | `bash tests/test-cloud.sh` 和 `bash tests/test-cloud-maintenance.sh`。复核厂商冲突、只读路径、重新检测、取消、续跑和中断、备份权限、卸载与恢复结果。涉及指纹时用 `tests/verify-cloudmonitor.py` 离线核对官方包。单独记录模拟样本和实机验证范围 |
| 跨系统 | [集成测试](.github/workflows/integration.yml) 的 Debian 12/13 和 Ubuntu 22.04/24.04 分别记录，不把模拟结果写成实机通过 |
| SSH、防火墙、系统恢复 | 在可救援的测试 VPS 验证新旧连接、失败回滚、超时与重启。参考 [测试矩阵](docs/TEST_MATRIX.md)，记录实际系统与未测场景 |

上游入口的[定期巡检](.github/workflows/upstream-check.yml)只说明链接可访问性。入口发生变化时复核维护方、版本说明和实际行为，再决定是否更新。

## 5. 独立发布清单

iThte VPS 从 `1.0.0` 开始独立编号。安装器与发行记录由脚本生成，不手改。每次发布保留两个提交，**A** 是用户安装的程序源码，**B** 是固定到 A 的安装器与发行记录。

### 准备源码 A

1. 在 `bin/vpsdazi` 设置三段数字版本号，并同步 `CHANGELOG.md`、帮助、首页、使用指南及测试。新版本号须高于上次发布。保留上游许可及署名。
2. 修改安装逻辑时编辑 `scripts/install-engine.sh`。更新检查和交互入口见 `core/release.sh`。启动时不自动安装更新，`vp update --check` 只读取发行信息，`vp update` 安装新版前需明确确认。
3. 在仓库根目录运行 `bash scripts/build-installer.sh --dev .`。用隔离环境执行第 4 节检查，提交源码 A，确认 `bin/vp` 在 Git 中的模式为 `100755`。

### 生成发布提交 B

在含完整历史、工作树干净且 `HEAD` 为 A 的 Linux 检出中运行以下命令。

```bash
bash scripts/build-installer.sh "$(git rev-parse HEAD)" .
git diff --stat
```

生成器调用 `scripts/gen-manifest.sh`，比对工作树与 A 中的文件集合和 SHA-256。范围包括 `bin/`、`core/`、`catalog/`、`docs/`、`scripts/`、根 `README.md` 和 `LICENSE`。意外文件、换行差异或文件内容变化都可能导致检查失败。需要修改这些内容时，请重新定版 A。

只将下列两个文件提交为 B。

| 文件 | 必须核对 |
| --- | --- |
| `install.sh` | 独立版本号、A 的完整 40 位提交号、文件清单和安装逻辑 |
| `release.tsv` | 仅一行，无表头。按顺序写入版本号、A 的提交号和 `install.sh` 的 SHA-256，用制表符分隔 |

提交 B 后执行 `bash scripts/check-release.sh .`。检查会用 A 重建并比对两个文件。再执行 `bash tests/test-package.sh`，用 A 的 Git 压缩包在独立临时目录验证管道安装和复装。合并时保留 A 的原始提交号及祖先关系，不得压缩合并或变基改写 A。将 A、B 一起推送，避免在 `main` 暴露中间的开发构建。

### 验证用户实际可用的版本

- 推送前，在隔离环境复核全新安装、重复安装、重新登录后直接运行 `vp`、同名命令冲突、原版共存、升级及取消、离线回退、故障恢复与卸载。确认校验失败不会切换版本，未完成的恢复事务不会因程序变更而丢失。
- 推送后检查 `main` 的 CI 与跨系统集成结果。核实远端可下载 A，公开 `install.sh`、`release.tsv` 与 B 的内容一致。从新环境按公开命令安装，再核对 `vp --version`、`vp doctor` 和 `vp update --check`。
- 记录实际测试版本、平台、结果及未验证项。版本标记应指向 B，发布说明列出变更、使用方式和回退条件。
