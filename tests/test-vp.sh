#!/usr/bin/env bash
# 源码入口回归。只用测试样本、临时状态和非交互输入，不安装或卸载软件。
set -euo pipefail
unset BASH_ENV ENV CATALOG_FILE LOCKS_FILE VPSDAZI_NO_UPDATE_CHECK
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export LC_ALL=C.UTF-8 NO_COLOR=1 TERM=dumb COLUMNS=80
export VPSDAZI_TEST_MODE=1 VPSDAZI_FIXTURE_DIR="$PWD/tests/fixtures/debian13-new"
export VPSDAZI_STATE_DIR="$work/state" VPSDAZI_SYSROOT="$work/sysroot" VPSDAZI_INSTALL_PREFIX="$work/prefix"
export VP_NETWORK_LOG="$work/network"
mkdir -p "$VPSDAZI_STATE_DIR" "$VPSDAZI_SYSROOT" "$VPSDAZI_INSTALL_PREFIX/bin"
printf 'upstream\n' > "$VPSDAZI_INSTALL_PREFIX/bin/vpsdazi"
out="$work/output"

# 入口会重置 PATH，导出函数拦截下载，同时让被吞掉的失败也能被测试发现。
curl() { echo curl >> "$VP_NETWORK_LOG"; return 1; }
wget() { echo wget >> "$VP_NETWORK_LOG"; return 1; }
export -f curl wget
fail() {
  printf 'FAIL - vp %s\n' "$1" >&2
  if [[ -f $out ]]; then tail -n 45 "$out" >&2; fi
  exit 1
}
has() { grep -Fq -- "$1" "$out" || fail "缺少 $1"; }
absent() { if grep -Fq -- "$1" "$out"; then fail "不应出现 $1"; fi; }
run_vp() { # 预期退出码、标准输入、命令参数
  local want=$1 input=$2 rc=0
  shift 2
  printf '%s' "$input" | timeout 20 bash bin/vp "$@" > "$out" 2>&1 || rc=$?
  [[ $rc == "$want" ]] || fail "命令 $* 期望退出码 $want，实际 $rc"
  [[ ! -s $VP_NETWORK_LOG ]] || fail "离线操作触发下载"
  absent $'\033'
}

run_vp 0 '' --version
has 'iThte VPS'
version=$(sed -n 's/^VPSDAZI_VERSION="\([^"]*\)"/\1/p' bin/vpsdazi)
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && $(cat "$out") == "iThte VPS $version" ]] || fail '版本格式不符'
run_vp 0 '' --help
has 'vp toolbox search'
has 'vp run'
has 'vp update --check'
has 'vp update '
has 'vp rollback'
has 'vp uninstall'

# GNU wc -L 在 UTF-8 环境按终端显示列计数，盲文和方块各占一列。
[[ $(printf '测⣿█' | wc -L) -eq 4 ]] || fail '当前环境无法正确测量终端显示宽度'
for COLUMNS in 16 24 32 40 60 76 80; do
  run_vp 0 $'0\n'
  longest=$(wc -L < "$out")
  (( longest <= COLUMNS )) || fail "首页 $COLUMNS 列溢出，最长 $longest 列"
  for name in 'iThte VPS' '主机概览' CPU 内存 磁盘 \
              '[1] 新机初始化' '[2] 常用脚本' '[3] 日常运维' '[4] 网络检测' \
              '[5] 应用部署' '[6] 安全管理' '[7] 备份与恢复' '[8] 工具箱设置' \
              '[D]' '[R]' '[0]'; do
    has "$name"
  done
done
has 'Debian GNU/Linux 13'
has '2 核'
has '0.5 / 2.0 GiB'
has '总计 40G'
grep -Eq 'CPU .*--' "$out" || fail '缺少采样时不应把 CPU 显示成 0%'
grep -Eq '内存 .*27%' "$out" || fail '内存占用比例错误'
grep -Eq '磁盘 .*20%' "$out" || fail '磁盘占用比例错误'
has '[D] 主机详情'
has '[R] 刷新状态'
has '[0] 退出'
absent 'johnnyliat'
absent 't.me/'
run_vp 0 '' # EOF 不能卡在输入循环
has '主机概览'

run_vp 0 $'D\n0\n'
has '本机 IPv4 地址'
has '本机概览（只读）'
has '6.12'
has 'x86_64'

# 等第一次渲染完成再更新隔离样本，验证 R 确实重新采集数据。
cp -a "$VPSDAZI_FIXTURE_DIR" "$work/fixture"
coproc VIEW { VPSDAZI_FIXTURE_DIR="$work/fixture" timeout 20 bash bin/vp 2>&1; }
refresh_pid=$VIEW_PID
exec {from_view}<&"${VIEW[0]}" {to_view}>&"${VIEW[1]}"
while IFS= read -rt 10 line <&"$from_view"; do
  printf '%s\n' "$line"
  if [[ $line == *'[R]'* ]]; then break; fi
done > "$out"
has '2 核'
has '[R]'
printf '7\n' > "$work/fixture/cpu"
printf 'R\n0\n' >&"$to_view"
cat <&"$from_view" > "$out"
exec {to_view}>&- {from_view}<&-
wait "$refresh_pid" || fail '刷新后无法正常退出'
has '主机概览'
has '7 核'
absent '2 核'

run_vp 0 $'1\n0\n'
has '9. SSH 防爆破保护'
has '没有交互终端：只打印方案，不执行任何写入'
run_vp 0 $'2\n0\n0\n'
has 'iThte VPS · 常用脚本'
has '常用精选'
has '[F] 收藏'
run_vp 0 $'3\n0\n0\n'
has 'VPS 日常运维命令集'
run_vp 0 $'4\n0\n0\n'
has '网络检测与测速'
has 'NetHogs'
run_vp 0 $'5\n0\n0\n'
has '面板与应用安装'
has 'Lazydocker'
run_vp 0 $'6\n0\n0\n'
has 'SSH 与安全防护'
has 'Fail2ban'
run_vp 0 $'7\n1\n0\n0\n0\n'
has '备份与数据迁移工具'
has '查看本机配置备份'
has '历史记录与恢复'
has 'docker-volume-backup'
has '返回备份与恢复'
run_vp 0 $'8\n4\n0\n0\n'
has '切换彩色与纯文本'
has '切换完整与精简标题'
has '运行程序自检'
has '检查更新'
has 'https://github.com/ithtelab/ithte-vps'

run_vp 0 '' toolbox search nethogs
has 'NetHogs'
has 'nethogs'
run_vp 0 '' run overview
has '本机概览（只读）'
has 'Debian GNU/Linux 13'
run_vp 2 '' run dns-cert 'bad_domain!'
has '域名格式不对'
run_vp 2 '' run lazydocker
has '交互终端'
run_vp 2 '' run dd-reinstall
has '高风险隔离'

run_vp 0 '' update --check
has 'https://github.com/ithtelab/ithte-vps'
has '从源码运行'
absent 'johnnyliat'
absent 'vpsdazi/main/install.sh'
run_vp 2 '' update
has 'https://github.com/ithtelab/ithte-vps'
absent 'johnnyliat'
run_vp 2 '' update --check extra
has '用法'
run_vp 2 '' update --yes
has '用法'
for action in uninstall rollback; do
  run_vp 2 '' "$action"
  has '不会卸载或回退其他安装'
  absent '卸载 VPS 搭子'
done
[[ $(cat "$VPSDAZI_INSTALL_PREFIX/bin/vpsdazi") == upstream ]] || fail '误操作上游命令'
echo 'ok - vp 源码入口、终端宽度、菜单导航、兼容命令与发行隔离'
