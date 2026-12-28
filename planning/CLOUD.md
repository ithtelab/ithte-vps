# 云厂商与性能插件预检

[新手指南](../docs/beginner-guide.md#云监控预检) · [恢复说明](../docs/recovery-guide.md#云监控插件的备份与恢复) · [初始化设计](../docs/ONECLICK_DESIGN.md) · [官方包指纹](../catalog/cloudmonitor.tsv)

## 入口和默认选择

| 入口 | 行为 |
| --- | --- |
| `vp cloud` | 只读列出厂商、识别依据、本机插件和标准路径 |
| `vp check --plan` | 显示预检摘要和原有九步建议，不进入修改流程 |
| 首页 `1 新机初始化` 或 `vp check` | 先预检。回车保留，`d` 查看依据，`0` 返回。选择插件后才进入核对或说明页 |
| `vp doctor` | 检查安装文件，并提示需要人工核对的插件维护记录 |

预检不占用九步编号或结果键，不迁移、清理或续写进度文件。首次预检取消时不申请修改锁。有进度文件、SSH 或防火墙恢复任务时只展示插件信息。已有插件恢复任务时只可预览九步方案，也暂不切换或卸载工具箱。非交互输入和输入结束都不能触发插件维护。

## 两类证据

**厂商**由 [detect.sh](../core/detect.sh) 根据 DMI 与本次启动的 cloud-init 记录识别。优先读取本机 `cloud-id`。只有旧版缺少该文件且已有 Python 3 与 timeout 时，才会有界解析 `instance-data.json` 的 `v1.cloud_id` 和 `v1.cloud_name`。不请求实例元数据服务，不打印实例标识、地址或原始文件。候选数据源列表、主机名和插件名不作为厂商证据。

可识别阿里云、腾讯云、华为云、火山引擎、AWS、Oracle Cloud、Google Cloud、Azure、DigitalOcean、Vultr 和 Hetzner。Lightsail 需要额外的明确标识。容器中忽略宿主机标识，证据冲突或不足时显示无法确认。各厂商不同镜像不一定提供这些本机标识。

判断参考 [cloud-init 平台匹配规则](https://github.com/canonical/cloud-init/blob/main/tools/ds-identify)、[cloud-init 数据源字段](https://github.com/canonical/cloud-init/blob/main/cloudinit/sources/__init__.py)、[腾讯云镜像说明](https://cloud.tencent.com/document/product/213/12587) 和[火山引擎镜像说明](https://docs.volcengine.com/docs/ecs/creating-linux-images?lang=en)。

**性能插件**由 [cloud.sh](../core/cloud.sh) 独立核对固定路径。厂商未知时也显示发现的文件。路径不完整、权限受限或出现软链接时标为无法确认。检测结果仅说明本机标准位置的文件证据，不能证明云端上报状态、实际告警或自定义路径的安装情况。

| 组件与维护说明 | 文件证据 | 工具箱范围 |
| --- | --- | --- |
| [阿里云 CloudMonitor](https://help.aliyun.com/zh/cms/cloudmonitor-1-0/user-guide/install-and-uninstall-the-cloudmonitor-agent-for-cpp/) | 标准 C++ 控制脚本和主程序，另识别旧版入口 | 满足下列条件方能单项确认卸载，旧版只提供指引 |
| [腾讯云 BaradAgent](https://cloud.tencent.com/document/product/248/53584) | 独立目录内的维护文件和主程序 | 指引和复查。没有可独立核对的本机维护脚本发行指纹 |
| [华为云 CES](https://support.huaweicloud.com/usermanual-ces/ces_01_0035.html) | 分别检查扩展和旧版程序 | 指引和复查。保留共享管理宿主 |
| [DigitalOcean do-agent](https://docs.digitalocean.com/products/insights/how-to/uninstall-metrics-agent/) | dpkg 的精确包名、安装记录、程序与单元文件归属 | 指引和复查。不以共享目录或控制台组件推断已安装 |

在厂商说明页选 `2` 可重新检测。手动维护需自行核对备份、影响和厂商控制台。预检不改平台告警规则、基础指标、主机安全、审计、云助手、共享管理组件或 cloud-init。移除性能插件可能造成[操作系统指标](https://help.aliyun.com/zh/cms/cloudmonitor-1-0/user-guide/overview-of-basic-and-operating-system-monitoring)缺失。

## 阿里云维护条件

[cloud-maintenance.sh](../core/cloud-maintenance.sh) 只处理独立的标准 CloudMonitor C++ 安装。没有无人值守卸载入口。

1. 使用 `/usr/local` 当前安装版，以 root 在 Debian 或 Ubuntu 的交互终端运行。厂商证据匹配，软件包管理器空闲，cloud-init 不在运行，没有待处理的恢复任务或已有初始化进度。
2. 版本限 `3.5.12`、`3.5.12.3` 和 `4.0.0` 的 linux-amd64、linux-arm64。核对 11 个固定文件、标准服务模板、权限、目录、挂载点与可用空间。定制任务、额外文件、其他版本或不确定状态只提供指引。
3. systemd 服务需从标准路径加载，无额外覆盖配置或关联停止任务。运行时核对两个 PID 文件、实际进程集合、可执行文件和服务主进程。未运行时核对服务已停止且没有残留进程或 PID 文件。
4. 明示组件、版本、影响和备份位置。单独输入 `y` 确认后才加锁，复核身份与运行状态，建立 root 私有备份并再次复核。备份和原件须在同一挂载点。使用已校验的本机厂商控制脚本，按需停止插件并注销自启。服务文件和安装目录移入私有备份。
5. 两次独立核对原位置、进程、服务、自启和备份。失败时先核对目录与服务文件是否仍是同一组原件，再尝试回移、恢复并验证。文件冲突或结果不明时保留 `pending`，停止后续初始化。程序回退与九步快照都不会恢复插件。

## 指纹与复测

[官方安装说明](https://help.aliyun.com/zh/ens/install-cloudmonitor-agent-best-practice) 和[发行入口](https://cms-download.aliyun.com/Argus/agent_install-2.0.1.sh)仅用于核对来源。工具箱运行时不下载发行包。清单的 SHA-256 是维护者按 HTTPS 获取的官方包计算的记录，不能替代上游独立签名。

`catalog/cloudmonitor.tsv` 每行依次为版本、平台、固定文件清单摘要、替换标准安装目录后的 unit 摘要、压缩包摘要和官方地址。清单摘要使用 `_VP_CLOUD_FILES_FIXED` 的固定顺序，逐行拼接小写 SHA-256、两个空格、相对路径和 LF，再计算一次 SHA-256。新版本必须复核厂商维护脚本、文件布局、配置、服务依赖和恢复路径，不根据版本号或 URL 自动信任。

```bash
bash tests/test-detect.sh
bash tests/test-cloud.sh
bash tests/test-cloud-maintenance.sh
bash tests/test-update.sh
```

维护者可在单独目录保存清单中的全部原始包，每个版本与架构使用不同文件名。以下命令离线检查包摘要、路径、文件类型、权限、版本、固定文件清单和服务文件。文件名由维护者自定，不会写入安装目录，也不会执行归档内容。

```bash
python3 -I -B tests/verify-cloudmonitor.py /path/to/packages/*.tar.gz
```

## 验收边界

专项测试使用离线文件样本、模拟插件和伪终端，覆盖检测冲突、原有进度、确认、并发锁、文件与进程变化、挂载点、中断和恢复。

- 6 份官方归档均已通过离线核验。兼容性名单按文件指纹维护，不能只按版本字符串判断。
- 在独立的 Debian 12 虚拟机中，使用模拟的 cloud-init 记录、真实 systemd 和未运行的官方 4.0.0 linux-amd64 文件样本，检查取消、拒绝额外文件、单项确认、备份和移除。维护命令在隔离网络中运行，未启动厂商采集程序。
- 在另一组隔离测试中用本机休眠进程模拟活动服务。注入注销失败后，复查了服务重新运行、主进程变化、自启恢复和文件一致性。再走成功分支，核对进程与服务均已退出，原件完整保留。测试没有启动厂商采集程序。
- 未在付费云实例上验证运行中的厂商插件、云端告警或 ARM 主机。模拟测试不代表这些场景的实机验收。
