<p align="center"><a href="README.md">简体中文</a>　·　<strong>English</strong></p>

<a href="#quick-start"><picture><source media="(prefers-color-scheme: dark)" srcset="../assets/readme/cover-en-dark.png"><img src="../assets/readme/cover-en.png" alt="Black Swan · iThte VPS, from first login to daily maintenance" width="100%"></picture></a>

<div align="center">

## iThte VPS · An SSH toolbox for Debian and Ubuntu

Check a server, set up a new VPS, or find the process using your bandwidth.<br>The terminal interface is in Simplified Chinese.

**[Quick start](#quick-start)**　**[Bandwidth](#bandwidth)**　**[Timing](#http-timing)**　**[Tools](#on-demand-tools)**

[![CI](https://github.com/ithtelab/ithte-vps/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/ithtelab/ithte-vps/actions/workflows/ci.yml) &nbsp; [![Integration](https://github.com/ithtelab/ithte-vps/actions/workflows/integration.yml/badge.svg?branch=main)](https://github.com/ithtelab/ithte-vps/actions/workflows/integration.yml)

</div>

<a href="../assets/readme/terminal-home.png"><picture><source media="(max-width: 540px)" srcset="../assets/readme/terminal-compact.png"><img src="../assets/readme/terminal-home.png" alt="The vp home screen shows CPU, memory and disk use above eight menu entries." width="100%"></picture></a>

<p align="center"><kbd>D</kbd> Details　 ·　 <kbd>R</kbd> Refresh　 ·　 <kbd>0</kbd> Exit　 ·　 <a href="../assets/readme/terminal-compact.png">Narrow screen</a></p>

## Quick start

### Install once

Log in as root on a Debian or Ubuntu VPS you administer, or run `sudo -i`. Make sure curl is installed, review the [installer](../install.sh), then run this line in Bash.

```bash
(set -o pipefail; curl -qfsSL --proto '=https' https://raw.githubusercontent.com/ithtelab/ithte-vps/main/install.sh | bash)
```

**Type `vp` to start.** It works from any directory, including after you sign in again. You choose when to run setup or install extra tools.

```bash
vp
```

| Version | Check for updates | Review and install | Roll back offline |
| :---: | :---: | :---: | :---: |
| `vp --version` | `vp update --check` | `vp update` | `vp rollback` |

Updates come from this repository and require confirmation. Opening the menu never starts an update. Option **8** also gives you access to these controls.

<details>
<summary>Using the original vpsdazi or running from source?</summary>

iThte VPS keeps its own history and backups under `/var/lib/ithte-vps/state`. The installer leaves `vpsdazi` and its records in place. Avoid managing the same system settings with both tools at once.

To inspect the source, use a directory only root controls and review the checkout before running it. The source entry point leaves the system installation alone.

```bash
git clone https://github.com/ithtelab/ithte-vps.git &&
cd ithte-vps &&
./bin/vp
```

</details>

## First login

Run `vp cloud` to check the cloud provider and installed performance monitoring agents using local data only. Option **1 新机初始化** starts with the same [check](../docs/beginner-guide.md#云监控预检). Press Enter to keep the agents and continue to the nine-step plan.

Only verified, standard installations of Alibaba Cloud's CloudMonitor agent qualify for removal after confirmation. For Tencent Cloud, Huawei Cloud and DigitalOcean, the toolbox links to the provider's instructions. Press `2` on that screen to check again after manual maintenance.

`vp check --plan` shows both the cloud summary and the recommendations without making changes. The first two steps on this lab machine show that swap is configured and clock synchronization is still unconfirmed.

[![First two checks in the nine-step plan, covering time, clock synchronization, memory and network settings](../assets/readme/terminal-plan.png)](../assets/readme/terminal-plan.png)

Review or skip each item. Keep the original SSH session open when changing keys, ports or firewall rules. Verify access from another session when prompted.

## Bandwidth

In **2 常用脚本**, press <kbd>S</kbd> and search for `带宽`. Use NetHogs to find a busy process, iperf3 to measure throughput between two machines, or Speedtest CLI to test the public connection.

[![The three bandwidth results, with NetHogs saved as a favorite](../assets/readme/terminal-search.png)](../assets/readme/terminal-search.png)

Type `F1` to save the first result. Back in the tools menu, <kbd>F</kbd> opens favorites and <kbd>R</kbd> shows recent tools.

## HTTP timing

Run `vp run http-timing` and enter a URL you control. The tool sends one GET request and reports DNS, TCP, TLS, waiting and transfer times. It does not follow redirects.

[![A local HTTPS request took 3.64 ms in total, including a 2.82 ms TLS handshake](../assets/readme/terminal-timing.png)](../assets/readme/terminal-timing.png)

TLS took most of the time in this local example. The wait includes network round trips and server processing, so it cannot isolate backend latency on its own.

## On-demand tools

Browsing the catalog installs nothing. These nine tools ask before installing missing dependencies. Press Enter to decline.

| Command | What it does |
| --- | --- |
| `vp run tmux` | Start or resume a session. Press `Ctrl+B`, then `D` to detach. |
| `vp run btop` | Check resource use and processes. |
| `vp run lnav` | Open selected text logs together. Redact sensitive data before sharing. |
| `vp run nethogs` | Show live traffic by process on one interface. |
| `vp run http-timing` | Time one HTTP or HTTPS request. |
| `vp run lazydocker` | Manage containers on the local Docker engine. Actions can stop or delete containers. |
| `vp run dockcheck` | Report available image updates without applying them. |
| `vp run gatus` | Monitor an HTTPS endpoint and its certificate. The dashboard binds to localhost by default. |
| `vp run docker-volume-backup` | Archive a local volume without stopping containers. Test recovery on an empty volume. |

The last four tools require a local Docker engine. Gatus needs Docker 28 or later for deployment. Lazydocker needs both the client and the engine at version 29 or later. For databases, use the application's own consistent backup procedure.

---

Maintained by [ithtelab](https://github.com/ithtelab). Based on [johnnyliat/vpsdazi 7.0.7](https://github.com/johnnyliat/vpsdazi/tree/336821c0711bd57c85e498050a4c7f7c90db281a), with the original commit history and [MIT license](../LICENSE). Third-party tools retain their own licenses.

[Report an issue](https://github.com/ithtelab/ithte-vps/issues)　·　[Security](../SECURITY.md)　·　[Changelog](../CHANGELOG.md)

<details>
<summary>Further reading in Chinese</summary>

[Full guide](../README.md) · [Tool catalog](../planning/TOOLBOX.md) · [Recovery guide](../docs/recovery-guide.md) · [Validation notes](../planning/VALIDATION.md) · [Contributing](../CONTRIBUTING.md)

Terminal previews use real output from an isolated Debian 12 host. The swan mark comes from [Swan UI](https://github.com/ithtelab/swan-ui).

</details>
