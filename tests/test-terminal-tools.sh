#!/usr/bin/env bash
# 仅在临时目录模拟工具、日志和网卡，绝不装包或进入真实 TUI。
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
test_dir=$(mktemp -d)
trap 'rm -rf -- "$test_dir"' EXIT
export VPSDAZI_TEST_MODE=1 VPSDAZI_SYSROOT="$test_dir"
unset TMUX TMUX_PANE LNAVSECURE
# shellcheck source=core/toolbox.sh
. "$root/core/toolbox.sh"
# shellcheck source=core/tools-terminal.sh
. "$root/core/tools-terminal.sh"

fail() { printf '失败：%s\n' "$*" >&2; exit 1; }
tty_ok=yes width=100 stub_require=0 stub_run=0 stub_listing='' list_rc=0
net="$test_dir/sys/class/net" logs="$test_dir/var/log"
mkdir -p "$net" "$logs"
tool_is_tty() { [[ $tty_ok == yes ]]; }
ui_width() { echo "$width"; }
ui_wrap_text() { echo "$1"; }
tool_require_commands() {
  [[ $# == 1 ]] || fail '只补本次工具'
  echo "$1" >>"$test_dir/packages"
  if [[ ${drop_log:-no} == yes ]]; then mv "$logs/syslog" "$logs/syslog.1"; fi
  if [[ ${drop_nic:-no} == yes ]]; then rmdir "$net/ens3"; fi
  return "$stub_require"
}
tmux() {
  [[ $1 == list-sessions ]] || fail '交互命令必须经 tool_run_tty 执行'
  printf '%s\n' "$stub_listing"
  return "$list_rc"
}
tool_run_tty() {
  [[ $1 != lnav || ${LNAVSECURE:-} == 1 ]] || fail 'lnav 未启用安全模式'
  printf '%s\n' "$@" >>"$test_dir/argv"
  return "$stub_run"
}

check() {
  local want=$1 input=$2 rc=0
  shift 2
  : >"$test_dir/argv"
  : >"$test_dir/packages"
  tool_terminal_app "$@" <<<"$input" >"$test_dir/output" 2>&1 || rc=$?
  if [[ $rc != "$want" ]]; then
    cat "$test_dir/output" >&2
    fail "$* 预期返回 $want，实际 $rc"
  fi
  if [[ $want == 2 && -s $test_dir/argv ]]; then fail "$* 拒绝后仍执行"; fi
}
no_package() { [[ ! -s $test_dir/packages ]] || fail '取消或拒绝时申请安装'; }
invoked() {
  [[ $(<"$test_dir/packages") == "$1" ]] || fail "$1 依赖检查不正确"
  [[ $(<"$test_dir/argv") == "$(printf '%s\n' "$@")" ]] || fail "$1 调用不符"
}

check 2 '' unknown
for id in tmux btop lnav nethogs; do
  check 2 '' "$id" --help
  no_package
  tty_ok=no check 2 1 "$id"
  no_package
done

TMUX=active check 2 1 tmux
no_package
stub_listing='no server running on /tmp/tmux-0/default' list_rc=1
check 0 $'1\nwork-2' tmux
invoked tmux new-session -s work-2
check 0 $'1\n' tmux
invoked tmux new-session
stub_listing='error connecting to /tmp/tmux-0/default (No such file or directory)' check 0 $'1\n' tmux
invoked tmux new-session
check 2 '1' tmux  # 名称提示收到 EOF，不能当作按回车。
check 2 $'1\n-n' tmux
check 2 $'1\nbad;name' tmux
stub_listing='permission denied' check 1 1 tmux
[[ ! -s $test_dir/argv ]] || fail '读不到会话时仍然启动'
list_rc=0 stub_listing=$'$3 0 job\n$12 1 job-production'
check 0 3 tmux
invoked tmux attach-session -t "\$12"
grep -q 'job-production' "$test_dir/output" || fail '没有显示会话名'
check 2 4 tmux
check 2 0 tmux
stub_listing=$'$8 0 \033[2Jbad' check 0 2 tmux
! grep -q $'\033' "$test_dir/output" || fail '会话名注入控制符'

width=40 check 2 '' btop
no_package
width=40 check 0 1 btop
invoked btop
stub_require=2 check 2 '' btop
stub_require=1 check 1 '' btop
[[ ! -s $test_dir/argv ]] || fail '依赖失败后仍执行'
stub_run=7 check 7 '' btop
invoked btop

mkdir -p "$net/lo" "$net/ens3" "$net/-p" "$net/eth 0"
check 0 1 nethogs
invoked nethogs
check 0 2 nethogs
invoked nethogs ens3
check 2 3 nethogs
no_package
check 2 '-p' nethogs
check 2 '' nethogs
drop_nic=yes check 1 2 nethogs
[[ ! -s $test_dir/argv ]] || fail '网卡消失后仍执行'

echo 'secret-placeholder' >"$logs/private.log"
check 2 1 lnav
no_package
echo 'secret-placeholder' >"$logs/syslog"
echo 'secret-placeholder' >"$logs/auth.log"
check 0 '1 2' lnav
invoked lnav "$logs/syslog" "$logs/auth.log"
! grep -q secret-placeholder "$test_dir/output" || fail '泄露日志'
[[ -z ${LNAVSECURE+x} ]] || fail '污染后续进程环境'
check 2 '1 3' lnav
no_package
check 2 '1 1' lnav
check 2 '01 1' lnav
check 2 '1 /etc/shadow' lnav
check 2 '0' lnav
drop_log=yes check 1 1 lnav
[[ ! -s $test_dir/argv ]] || fail '日志已轮转仍执行'
ln "$logs/private.log" "$logs/kern.log"
if [[ $(uname -s) == Linux ]]; then
  ln -s "$logs/private.log" "$logs/syslog"
fi
check 0 1 lnav
invoked lnav "$logs/auth.log"
check 2 2 lnav
# tmux 需要真实设备名，不能把 /dev/tty 别名作为它的终端。
if [[ $(uname -s) == Linux ]] && command -v script >/dev/null 2>&1; then
  mkdir "$test_dir/mock"
  cat > "$test_dir/mock/tmux" <<'EOF'
#!/bin/bash
[[ $(tty) == /dev/pts/* ]] || exit 9
EOF
  chmod 700 "$test_dir/mock/tmux"
  export TTY_MOCK="$test_dir/mock" TTY_CORE="$root/core/toolbox.sh"
  # shellcheck disable=SC2016 # 路径由伪终端的子 shell 展开。
  script -qec 'bash -c ". \"\$TTY_CORE\"; PATH=\"\$TTY_MOCK:\$PATH\" tool_run_tty tmux"' /dev/null \
    </dev/null >/dev/null || fail 'tmux 未接到实际伪终端'
fi
echo '终端工具测试通过'
