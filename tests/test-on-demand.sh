#!/usr/bin/env bash
# 走实际分发和依赖流程。替换进程、网络和软件包调用，整个测试不需要 root。
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
on_demand_dir=$(mktemp -d)
trap 'rm -rf -- "$on_demand_dir"' EXIT
export VPSDAZI_TEST_MODE=1 VPSDAZI_HOME="$root" VPSDAZI_STATE_DIR="$on_demand_dir/state" VPSDAZI_SYSROOT="$on_demand_dir"
export CATALOG_FILE="$root/catalog/tools.tsv" LOCKS_FILE="$root/catalog/locks.tsv" VPSDAZI_NO_PAUSE=1
# shellcheck source=core/detect.sh
. "$root/core/detect.sh"
# shellcheck source=core/state.sh
. "$root/core/state.sh"
# shellcheck source=core/toolbox.sh
. "$root/core/toolbox.sh"
# shellcheck source=core/tools-runtime.sh
. "$root/core/tools-runtime.sh"
# shellcheck source=core/ui.sh
. "$root/core/ui.sh"

fail() { echo "按需安装测试失败：$*" >&2; exit 1; }
expect_rc() {
  local expect=$1 rc=0
  shift
  "$@" >"$on_demand_dir/out" 2>&1 || rc=$?
  if [[ $rc != "$expect" ]]; then cat "$on_demand_dir/out" >&2; fail "$* 期望 $expect 得到 $rc"; fi
}
check_no_files() { [[ ! -s $on_demand_dir/calls ]] || { cat "$on_demand_dir/calls" >&2; fail '意外执行操作'; }; }
tool_is_tty() { [[ ${tty_ok:-1} = 1 ]]; }
tool_write_gate() { [[ ${allow:-1} = 1 ]]; }
tool_dep_present() { [[ -e $on_demand_dir/installed-$1 ]]; }
state_mutation_lock() { echo lock >> "$on_demand_dir/calls"; _MUTATION_LOCK_FD=42; }
state_mutation_unlock() { echo unlock >> "$on_demand_dir/calls"; _MUTATION_LOCK_FD=''; }
_exec_safety_net_gate() { [[ $1 = block && ${unsafe:-0} != 1 ]]; }
tool_apt_install_silent() {
  local package
  echo "apt $*" >> "$on_demand_dir/calls"
  case "${simulate:-ok}" in fail) return 1 ;; absent) return 0 ;; esac
  for package in "$@"; do
    [[ $package != findutils ]] || package="xargs"
    if [[ $package == ca-certificates ]]; then
      mkdir -p "$on_demand_dir/etc/ssl/certs"
      echo ca > "$on_demand_dir/etc/ssl/certs/ca-certificates.crt"
    fi
    touch "$on_demand_dir/installed-$package"
  done
}
# 即使 APT 自身未返回失败，也不能接受删除或升级计划。
for preview in 'Remv libdemo [1]' 'Purg libdemo [1]' 'Inst libdemo [1] (2 stable [amd64])'; do
  if _tool_apt_plan_safe "$preview"; then fail "预检放过 $preview"; fi
done
_tool_apt_plan_safe 'Inst tmux (3.3a stable [amd64])' || fail '错误阻断只安装缺少的软件包'
# 取消、无终端、未经登记的参数、无权限均不取锁或调用 APT。
expect_rc 2 tool_require_commands btop <<< ''
expect_rc 2 tool_require_commands btop </dev/null
expect_rc 2 tool_require_commands btop <<< 'no'
tty_ok=0 expect_rc 2 tool_require_commands btop <<< y
allow=0 expect_rc 2 tool_require_commands btop <<< y
expect_rc 2 tool_require_commands --allow-unauthenticated <<< y
check_no_files
unsafe=1 expect_rc 2 tool_require_commands btop <<< y
[[ $(cat "$on_demand_dir/calls") == $'lock\nunlock' ]] || fail '安全网阻断时不安装并归还锁'
: > "$on_demand_dir/calls"
simulate=absent expect_rc 1 tool_require_commands jq <<< y
simulate=fail expect_rc 1 tool_require_commands jq <<< y
[[ -z ${_MUTATION_LOCK_FD:-} ]] || fail '失败未释放锁'
: > "$on_demand_dir/calls"
touch "$on_demand_dir/installed-curl"
expect_rc 0 tool_require_commands curl jq xargs jq <<< YES
[[ $(cat "$on_demand_dir/calls") == $'lock\napt jq findutils\nunlock' ]] || fail '仅装缺失包，按包去重'
: > "$on_demand_dir/calls"
expect_rc 0 tool_require_commands curl jq xargs </dev/null
check_no_files
(
  unset CURL_CA_BUNDLE SSL_CERT_FILE
  expect_rc 2 tool_require_commands curl ca-certificates <<< ''
  check_no_files
  expect_rc 0 tool_require_commands curl ca-certificates <<< y
  [[ $(cat "$on_demand_dir/calls") == $'lock\napt ca-certificates\nunlock' ]] || fail '未补齐缺失的 TLS 信任根'
  mv "$on_demand_dir/etc/ssl/certs/ca-certificates.crt" "$on_demand_dir/custom.pem"
  : > "$on_demand_dir/calls"
  CURL_CA_BUNDLE="$on_demand_dir/custom.pem" expect_rc 0 tool_require_commands curl ca-certificates </dev/null
  check_no_files
)
_MUTATION_LOCK_FD=21
expect_rc 0 tool_require_commands tmux <<< y
[[ $(cat "$on_demand_dir/calls") == 'apt tmux' && $_MUTATION_LOCK_FD = 21 ]] || fail '错误释放外层锁'
_MUTATION_LOCK_FD=''

# 实际锁表按架构选择，同一个工具绝不能按文件中的第一条将就使用。
for arch in amd64 x86_64 arm64 aarch64; do
  export D_ARCH=$arch
  case "$arch" in
    amd64|x86_64) lazy=x86_64; reg=amd64 ;;
    *) lazy=arm64; reg=arm64 ;;
  esac
  [[ $(tool_artifact_field lazydocker path) == *"_Linux_$lazy.tar.gz" ]] || fail 'lazydocker 架构'
  [[ $(tool_artifact_field regctl path) == *"regctl-linux-$reg" ]] || fail 'regctl 架构'
  [[ $(tool_artifact_field dockcheck sha256) =~ ^[0-9a-f]{64}$ ]] || fail '脚本散列'
done
D_ARCH=riscv64 expect_rc 1 tool_artifact_field lazydocker path
D_ARCH=amd64
expect_rc 1 tool_artifact_field docker path
expect_rc 1 tool_artifact_field lazydocker args
cp "$LOCKS_FILE" "$on_demand_dir/duplicate"
grep '^dockcheck' "$LOCKS_FILE" >> "$on_demand_dir/duplicate"
LOCKS_FILE="$on_demand_dir/duplicate" expect_rc 1 tool_artifact_field dockcheck version
sed 's|https://github.com/regclient/|https://example.invalid/regclient/|' "$LOCKS_FILE" > "$on_demand_dir/bad"
LOCKS_FILE="$on_demand_dir/bad" expect_rc 1 tool_artifact_field regctl path
curl() {
  [[ $1 == -q && " $* " == *' --proto =https --proto-redir =https '* ]] || fail '下载必须使用 HTTPS'
  while [[ $# -gt 0 && $1 != -o ]]; do shift; done
  [[ $# == 3 ]] || return 1
  printf 'fixture' > "$2"
  return "${download_rc:-0}"
}
expect_rc 1 tool_fetch_verified dockcheck "$on_demand_dir/item"
[[ ! -e $on_demand_dir/item ]] || fail '未移除错误散列文件'
download_rc=18 expect_rc 1 tool_fetch_verified dockcheck "$on_demand_dir/item"
[[ ! -e $on_demand_dir/item ]] || fail '未移除中断下载'
digest=$(printf 'fixture' | sha256sum | cut -d' ' -f1)
awk -F'\t' -v OFS='\t' -v digest="$digest" '$1=="dockcheck"{$6=digest} {print}' "$LOCKS_FILE" > "$on_demand_dir/verified"
LOCKS_FILE="$on_demand_dir/verified" expect_rc 0 tool_fetch_verified dockcheck "$on_demand_dir/item"
[[ $(cat "$on_demand_dir/item") == fixture ]] || fail '正确散列被拦截'
printf 'old' > "$on_demand_dir/keep"
ln -s "$on_demand_dir/keep" "$on_demand_dir/link"
expect_rc 1 tool_fetch_verified dockcheck "$on_demand_dir/keep"
expect_rc 1 tool_fetch_verified dockcheck "$on_demand_dir/link"
[[ $(cat "$on_demand_dir/keep") == old ]] || fail '改写了既有文件'

(
  # shellcheck disable=SC2317,SC2329 # 由 tool_tmp_base 调用。
  state_ensure_dir() { echo "$on_demand_dir/workdir"; }
  mkdir "$on_demand_dir/workdir" "$on_demand_dir/untouched"
  chmod 755 "$on_demand_dir/untouched"
  ln -s "$on_demand_dir/untouched" "$on_demand_dir/workdir/tmp"
  expect_rc 1 tool_tmp_base lazydocker
  [[ $(stat -c %a "$on_demand_dir/untouched") == 755 ]] || fail '临时目录权限写穿了软链接'
)
# 读取本机端口时即使用户配置了远端引擎，也只可查询本机套接字。
(
  export DOCKER_HOST=ssh://host DOCKER_CONTEXT=remote
  # shellcheck disable=SC2317,SC2329 # 被检测和 Docker 菜单间接调用。
  docker() {
    if [[ $DOCKER_HOST != unix:///var/run/docker.sock || -n ${DOCKER_CONTEXT:-} ]]; then
      echo remote >> "$on_demand_dir/wrong-engine"
    fi
    [[ $1 != ps ]] || echo '127.0.0.1:8080->80/tcp'
  }
  detect_docker_published
  [[ ! -s $on_demand_dir/wrong-engine && $D_DOCKER_PUBLISHED == 127.0.0.1:8080 ]] || fail '主机检测查询了远端引擎'
  expect_rc 0 tool_docker
  [[ ! -s $on_demand_dir/wrong-engine && $DOCKER_HOST == ssh://host && $DOCKER_CONTEXT == remote ]] || fail 'Docker 快捷入口的上下文处理不正确'
  # 环境、当前上下文和引擎分别核对。无论已配置什么，工具都不能操作远端引擎。
  unset DOCKER_HOST DOCKER_CONTEXT
  touch "$on_demand_dir/installed-docker"
  : > "$on_demand_dir/calls"
  # shellcheck disable=SC2317,SC2329 # 由 tool_local_docker 间接调用。
  docker() {
    echo "docker $1" >> "$on_demand_dir/calls"
    case "$1" in
      context) printf '%s\n' "${endpoint:-unix:///var/run/docker.sock}" ;;
      info)
        [[ $DOCKER_HOST == unix:///var/run/docker.sock && -z $DOCKER_CONTEXT && ${stopped:-0} == 0 ]] || return 1
        echo "${daemon_version-29.0.1}" ;;
      *) fail '非预期 Docker 命令' ;;
    esac
  }
  # shellcheck disable=SC2317,SC2329 # 由 tool_local_docker 间接调用。
  tool_docker() { echo 'install docker' >> "$on_demand_dir/calls"; return 2; }
  DOCKER_HOST=tcp://example.invalid:2376 expect_rc 2 tool_local_docker
  DOCKER_CONTEXT=remote expect_rc 2 tool_local_docker
  DOCKER_HOST=unix:///tmp/other.sock expect_rc 2 tool_local_docker
  check_no_files
  endpoint=ssh://host expect_rc 2 tool_local_docker
  [[ $(cat "$on_demand_dir/calls") == 'docker context' ]] || fail '接触了非本机引擎'
  : > "$on_demand_dir/calls"
  stopped=1 expect_rc 2 tool_local_docker
  [[ $(cat "$on_demand_dir/calls") == $'docker context\ndocker info' ]] || fail '已有引擎异常时自动安装或启动了 Docker'
  daemon_version='' expect_rc 2 tool_local_docker
  daemon_version=unknown expect_rc 2 tool_local_docker
  expect_rc 0 tool_local_docker
  [[ $DOCKER_HOST == unix:///var/run/docker.sock ]] || fail '没有固定本机端点'
  rm "$on_demand_dir/installed-docker"
  : > "$on_demand_dir/calls"
  touch "$on_demand_dir/installed-dockerd"
  expect_rc 2 tool_local_docker
  check_no_files
  rm "$on_demand_dir/installed-dockerd"
  expect_rc 2 tool_local_docker
  [[ $(cat "$on_demand_dir/calls") == 'install docker' ]] || fail '未安装 Docker 时未提供安装确认，或用户取消后继续探测'
)

# 所有入口走同一分发器，非法参数和禁用项目均无法落入通用外部下载流程。
tool_terminal_app() { [[ -z ${_MUTATION_LOCK_FD:-} ]] || fail '查看器占用了系统锁'; echo "$1" > "$on_demand_dir/run"; }
tool_container_app() { echo "$1" > "$on_demand_dir/run"; }
tool_docker_cli_app() { echo "$1" > "$on_demand_dir/run"; }
tool_http_timing() { [[ $1 = 'https://example.invalid/' ]] || fail 'URL 未原样传入'; echo http-timing > "$on_demand_dir/run"; }
tool_run_external() { fail '错误进入通用下载器'; }
export D_MEM_AVAIL_MB=1024 D_DISK_FREE_GB=20 D_DISK_USED_PCT=10
for id in tmux btop nethogs lnav lazydocker dockcheck gatus docker-volume-backup; do
  : > "$on_demand_dir/run"
  tty_ok=0 expect_rc 2 tool_run "$id"
  expect_rc 2 tool_run "$id" --unexpected
  [[ ! -s $on_demand_dir/run ]] || fail "$id 非交互或参数未拦截"
  expect_rc 0 tool_run "$id"
  [[ $(cat "$on_demand_dir/run") == "$id" ]] || fail "$id 分发不正确"
done
expect_rc 0 tool_run http-timing 'https://example.invalid/'
[[ $(cat "$on_demand_dir/run") == http-timing ]] || fail '计时分发不正确'
for id in dd-reinstall kernel-change unknown 'tm\165x'; do
  expect_rc 2 tool_run "$id"
done
[[ $(ui_search_ids '占带宽' | head -1) == nethogs ]] || fail '按带宽搜索'
[[ $(ui_search_ids 'TmUX' | head -1) == tmux ]] || fail '英文混合大小写搜索'
[[ -z $(ui_search_ids 'tm\165x') ]] || fail '搜索误展开转义'
[[ $(ui_search_ids '测速' | head -1) == iperf3 ]] || fail '已有测速排序变更'
[[ -s $on_demand_dir/state/recent.txt ]] || fail "缺少最近记录"
if grep -Fq 'example.invalid' "$on_demand_dir/state/recent.txt"; then fail '记录了请求地址'; fi
echo '通过：按需确认、依赖复核、事务锁、固定资产、Docker 本机端点、分发与搜索'
