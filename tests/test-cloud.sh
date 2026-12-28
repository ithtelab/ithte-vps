#!/usr/bin/env bash
# 只通过公开入口检查云预检。模拟目录里所有脚本都是哨兵，执行任何一个均视为失败。
set -euo pipefail
unset BASH_ENV ENV CDPATH VPSDAZI_NO_PAUSE VPSDAZI_SKIP_DANGER_CONFIRM
cd "$(dirname "$0")/.."
work=$(mktemp -d -- "${TMPDIR:-/tmp}/ithte-cloud-cli.XXXXXXXX")
[[ -d $work && ! -L $work && $work == /*/ithte-cloud-cli.???????? ]] || exit 1
trap 'rm -rf -- "$work"' EXIT
box="$work/sandbox"
mkdir "$box"
export LC_ALL=C.UTF-8 NO_COLOR=1 TERM=dumb COLUMNS=80 SHELL=/bin/bash
export VPSDAZI_TEST_MODE=1 VPSDAZI_FIXTURE_DIR="$box/fixture" VPSDAZI_SYSROOT="$box/root"
export VPSDAZI_STATE_DIR="$box/state" HOME="$box/home" XDG_STATE_HOME="$box/xdg"
export VP_CLOUD_CALLS="$work/calls"
cp -a tests/fixtures/debian13-new "$VPSDAZI_FIXTURE_DIR"
mkdir -p "$VPSDAZI_SYSROOT" "$HOME"
out="$work/output"
fail() {
  printf 'FAIL - 云监控预检 %s\n' "$1" >&2
  if [[ -s $out ]]; then tail -n 30 "$out" >&2; fi
  exit 1
}
has() { grep -Fq -- "$1" "$out" || fail "缺少 $1"; }
absent() { if grep -Fq -- "$1" "$out"; then fail "不应出现 $1"; fi; }
curl() { echo curl >> "$VP_CLOUD_CALLS"; return 1; }
wget() { echo wget >> "$VP_CLOUD_CALLS"; return 1; }
export -f curl wget

# 只读还包括不建锁、不迁移旧进度、不隔离损坏文件，比较文件内容及目录项。
snapshot() {
  find "$box" -printf '%y %p %m %T@ %l\n' | sort
  find "$box" -type f -exec sha256sum -- {} + | sort
}
assert_unchanged() {
  [[ ! -e $VP_CLOUD_CALLS ]] || fail '预检执行了组件或发起下载'
  snapshot > "$work/after"
  diff -u "$work/before" "$work/after" || fail '预检修改了模拟系统或状态'
  absent $'\033'
}
run_vp() {
  local want=$1 input=$2 rc=0
  shift 2
  snapshot > "$work/before"
  printf '%s' "$input" | timeout 25 bash bin/vp "$@" > "$out" 2>&1 || rc=$?
  [[ $rc == "$want" ]] || fail "vp $* 返回 $rc，预期 $want"
  assert_unchanged
}
tty_check() {
  local want=$1 input=$2 rc=0 command
  shift 2
  printf -v command '%q ' "$@" bash bin/vp check
  snapshot > "$work/before"
  printf '%s' "$input" | timeout 25 script -qec "$command" /dev/null > "$out" 2>&1 || rc=$?
  [[ $rc == "$want" ]] || fail "终端预检返回 $rc，预期 $want"
  assert_unchanged
}
check_width() {
  local width
  width=$(wc -L < "$out")
  (( width <= COLUMNS )) || fail "$COLUMNS 列溢出，最长 $width 列"
}
check_plan() {
  # 切到云预检以后，原方案必须仍从 1 开始，依次到 9。
  awk '
    /云监控预检/ { cloud++; at=NR }
    /1\. 系统时间与时区/ { first=NR }
    first && $1 ~ /^[0-9]+\.$/ { steps=steps $1 }
    END { exit !(cloud == 1 && at < first && steps == "1.2.3.4.5.6.7.8.9.") }
  ' "$out" || fail '预检必须只出现一次并位于原九步方案之前'
  has '9. SSH 防爆破保护'
}
evidence() {
  grep -Eq "($1).*($2)" "$out" || fail "$1 的判定缺少 $2"
}
provider() { printf '%s\n' "$1" > "$VPSDAZI_FIXTURE_DIR/cloud_provider"; }
sentinel() {
  local file
  for file in "$@"; do
    mkdir -p "${file%/*}"
    cat > "$file" <<'PROBE'
#!/bin/sh
echo invoked >> "$VP_CLOUD_CALLS"
exit 97
PROBE
    chmod 755 "$file"
  done
}
local_dir="$VPSDAZI_SYSROOT/usr/local"
cms="$local_dir/cloudmonitor"
barad="$local_dir/qcloud/monitor/barad"
ces_new="$local_dir/uniagent/extension/install/telescope/bin/telescope"
ces_old="$local_dir/telescope/bin/telescope"
found='已检测到|已安装|已识别'

# 厂商由独立证据决定。没有任何插件时，已知云平台本身不能作为安装证据。
run_vp 0 '' --help
has 'vp cloud'
provider aliyun
run_vp 0 '' cloud
has '云监控预检'
evidence '厂商|云平台' '阿里云'
if grep -Eq "(CloudMonitor|BaradAgent|CES).*($found)" "$out"; then fail '凭厂商判定插件已安装'; fi
run_vp 2 '' cloud --remove
run_vp 2 '' cloud --remove aliyun
run_vp 2 '' cloud --yes
run_vp 2 '' check --plan extra

sentinel "$cms/cloudmonitorCtl.sh"
run_vp 0 '' cloud
evidence CloudMonitor '无法确认'
sentinel "$box/outside"
mkdir -p "$cms/bin"
ln -s "$box/outside" "$cms/bin/argusagent"
run_vp 0 '' cloud
evidence CloudMonitor '无法确认'
rm -- "$cms/bin/argusagent"
sentinel "$cms/bin/argusagent"
sentinel "$cms/wrapper/bin/cloudmonitor.sh"
run_vp 0 '' cloud
evidence CloudMonitor '旧版'
tty_check 2 $'0\n'
absent '核对卸载条件'
rm -- "$cms/wrapper/bin/cloudmonitor.sh"
provider tencent
run_vp 0 '' cloud
evidence '厂商|云平台' '腾讯云'
evidence CloudMonitor "$found"

sentinel "$box/external/barad/bin/barad_agent" "$box/external/barad/admin/"{uninstall,stop,trystart}.sh
mkdir -p "$local_dir/qcloud"
ln -s "$box/external" "$local_dir/qcloud/monitor"
run_vp 0 '' cloud
evidence BaradAgent '无法确认'
rm -- "$local_dir/qcloud/monitor"
sentinel "$barad/bin/barad_agent" "$barad/admin/stop.sh" "$barad/admin/trystart.sh"
run_vp 0 '' cloud
evidence BaradAgent '无法确认'
sentinel "$barad/admin/uninstall.sh"
mv "$barad/bin/barad_agent" "$box/other-binary"
run_vp 0 '' cloud
evidence BaradAgent '发现维护文件'
evidence BaradAgent '无法确认'
mv "$box/other-binary" "$barad/bin/barad_agent"
provider aliyun
run_vp 0 $'2\ny\n' cloud
evidence '厂商|云平台' '阿里云'
evidence CloudMonitor "$found"
evidence BaradAgent "$found"

provider tencent
tty_check 2 $'3\n2\n0\n'
absent '核对卸载条件'
has '腾讯云'
has '官方卸载指引'
has '重新检测本机组件'
has '本机复查'
has 'https://cloud.tencent.com'
absent '1. 系统时间与时区'

# DigitalOcean 仅识别可选 do-agent，不能从共享目录、网页控制台组件或单文件推断已安装。
provider digitalocean
do_root="$VPSDAZI_SYSROOT/opt/digitalocean"
do_unit="$VPSDAZI_SYSROOT/etc/systemd/system/do-agent.service"
dpkg_root="$VPSDAZI_SYSROOT/var/lib/dpkg"
sentinel "$do_root/bin/droplet-agent"
run_vp 0 '' cloud
absent 'do-agent'
sentinel "$do_root/bin/do-agent"
run_vp 0 '' cloud
evidence do-agent '无法确认'
sentinel "$do_unit"
run_vp 0 '' cloud
evidence do-agent '无法确认'
mkdir -p "$dpkg_root/info" "$dpkg_root/updates"
printf 'Package: do-agent\nStatus: install ok installed\nArchitecture: all\nVersion: 1.0\nMaintainer: tests\nDescription: fixture\n\n' > "$dpkg_root/status"
printf '/opt/digitalocean/bin/droplet-agent\n' > "$dpkg_root/info/do-agent.list"
run_vp 0 '' cloud
evidence do-agent '无法确认'
printf '/opt/digitalocean/bin/do-agent\n/etc/systemd/system/do-agent.service\n' > "$dpkg_root/info/do-agent.list"
run_vp 0 '' cloud
evidence do-agent "$found"
tty_check 2 $'4\n0\n'
has 'docs.digitalocean.com'
absent '核对卸载条件'
rm -- "$do_unit" "$do_root/bin/do-agent"

provider unknown
for telescope in "$ces_new" "$ces_old"; do
  sentinel "$telescope"
  run_vp 0 '' cloud
  evidence '厂商|云平台' '无法确认'
  evidence CES "$found"
  rm -- "$telescope"
  rmdir "${telescope%/*}" "${telescope%/bin/*}"
done
provider aliyun
sentinel "$ces_new"
(
  unset VPSDAZI_SYSROOT
  run_vp 0 '' cloud
  has '无法确认'
  absent 'CloudMonitor'
)
for COLUMNS in 40 60 80; do
  run_vp 0 '' cloud
  has '云监控预检'
  check_width
  run_vp 0 '' check --plan
  check_plan
  check_width
  has '只读预览'
done

# 非交互管道中的数字与 y 不是用户确认。即使已有旧进度，预检也不迁移它。
mkdir -m 700 "$VPSDAZI_STATE_DIR"
progress="$VPSDAZI_STATE_DIR/oneclick-progress.txt"
printf 'started_at=2026-01-01 10:00:00\nmode=new\nstep1=keep\nstep2=partial\n' > "$progress"
run_vp 1 $'2\ny\n' check
check_plan
has '没有交互终端'
for first in 1 01; do
  run_vp 0 "$first"$'\n0\n'
  check_plan
  has '没有交互终端'
done
tty_check 2 $'0\n'
has '已有初始化进度'
absent '核对卸载条件'
absent '1. 系统时间与时区'
tty_check 2 $'d\n0\n'
has '识别依据'
absent '1. 系统时间与时区'
tty_check 2 $'\004'
has '云监控预检'
absent '1. 系统时间与时区'
printf 'damaged\n' > "$progress"
run_vp 0 '' check --plan
check_plan
tty_check 2 $'0\n'
has '云监控预检'
rm -- "$progress"
mkdir -p "$VPSDAZI_STATE_DIR/cloud-backups/mock"
pending="$VPSDAZI_STATE_DIR/cloud-backups/mock/pending"
printf 'pending\n' > "$pending"
tty_check 2 $'0\n'
has '有待核对的恢复任务'
absent '核对卸载条件'
run_vp 0 '' doctor
has '插件维护待核对'
tty_check 1 $'\n'
has '仅可预览'
absent '是否开始'
rm -- "$pending"
ln -s "$box/external" "$pending"
tty_check 2 $'0\n'
has '有待核对的恢复任务'
rm -- "$pending"
tty_check 2 $'d\n0\n'
has '识别依据'
evidence '查看官方维护说明' 'CloudMonitor'
absent '核对卸载条件'
evidence '查看官方维护说明' 'BaradAgent'
absent '1. 系统时间与时区'
# 测试、源码与非标准安装不提供卸载入口。官方地址保留单行，便于复制。
tty_check 2 $'2\n0\n'
has 'https://help.aliyun.com/zh/cms/cloudmonitor-1-0/user-guide/install-and-uninstall-the-cloudmonitor-agent-for-cpp/'
absent '1. 系统时间与时区'
tty_check 2 $'3\n0\n'
has 'https://cloud.tencent.com'
absent '1. 系统时间与时区'
# 回车只选择保留插件。下一次 n 在原方案页退出，不得提前创建进度或触碰插件。
if (( EUID == 0 )); then
  : > "$VPSDAZI_STATE_DIR/.mutation.lock"
  tty_check 2 $'\nn\n'
  check_plan
  has '开始逐项优化'
  has '已取消，未修改系统'
  absent '输入 y 才执行'
else
  tty_check 1 $'0\n' env -u VPSDAZI_TEST_MODE
  has 'sudo -i'
fi
echo 'ok - 云监控预检、独立识别、只读预览、终端取消、进度保留与九步入口'
