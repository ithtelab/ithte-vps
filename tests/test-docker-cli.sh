#!/usr/bin/env bash
# 只操作临时目录和本地产生的测试包，不联网、不调用真实 Docker 或上游程序。
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
mkdir "$scratch/work" "$scratch/mock"
printf '本机已有程序\n' > "$scratch/mock/regctl"
printf '测试包内容\n' > "$scratch/mock/lazydocker"
export PATH="$scratch/mock:$PATH"
export AutoSelfUpdate=true AutoPrune=true BackupForDays=2 DOCKER_CONFIG="$scratch/mock"
export DOCKER_HOST=original DOCKER_CONTEXT=default
# shellcheck source=core/tools-docker-cli.sh
. "$root/core/tools-docker-cli.sh"

fail() { printf '失败：%s\n' "$*" >&2; exit 1; }
tool_is_tty() { [[ ${tty_ok:-yes} == yes ]]; }
tool_local_docker() {
  echo engine >> "$scratch/calls"
  export DOCKER_CONTEXT='' DOCKER_HOST=unix:///var/run/docker.sock
  return "${local_rc:-0}"
}
tool_artifact_field() {
  [[ $2 == version && $1 != "${unlocked:-}" ]] || return 1
  echo v1
}
tool_confirm_action() { echo confirm >> "$scratch/calls"; return "${confirm_rc:-0}"; }
tool_require_commands() { echo "require $*" >> "$scratch/calls"; return "${deps_rc:-0}"; }
tool_private_tmpdir() { mktemp -d "$scratch/work/ithte-vps-tool.XXXXXXXX"; }
tool_history() { echo "$*" >> "$scratch/calls"; }
docker() {
  [[ -z $DOCKER_CONTEXT && $DOCKER_HOST == unix:///var/run/docker.sock ]] || fail '未绑定本机 Docker'
  case "$1" in
    version) echo "${mock_versions-29.0.0 29.1.1-ce 1.24 1.52}"; return "${version_rc:-0}" ;;
    ps) [[ $* == 'ps --format {{.Names}}' ]] || return 1
        printf '%s\n' "${running-$'web-1\ndb.app'}"; return "${ps_rc:-0}" ;;
    compose) return "${compose_rc:-0}" ;;
    *) fail "不允许调用 docker $*" ;;
  esac
}
docker-compose() { return 1; }
tool_fetch_verified() {
  [[ $2 == "$scratch"/work/ithte-vps-tool.*/* && ! -e $2 ]] || fail '未使用独立临时文件'
  echo "fetch $1" >> "$scratch/calls"
  [[ $1 != "${bad_hash:-}" ]] || return 1
  if [[ $1 == lazydocker && ${broken_tgz:-no} != yes ]]; then
    tar -czf "$2" -C "$scratch/mock" lazydocker
  else
    printf 'stub-%s\n' "$1" > "$2"
  fi
}
tool_run_tty() {
  local work=$4
  [[ $1 == env && $2 == -i && $3 == -C && $work == "$scratch"/work/ithte-vps-tool.* ]] || fail '未隔离配置'
  [[ $5 == "PATH=$work:$PATH" && $6 == "HOME=$work" && $7 == LANG=C.UTF-8 &&
     $8 == DOCKER_HOST=unix:///var/run/docker.sock ]] || fail '未隔离环境或 Docker 目标'
  shift 8
  if [[ $1 == /bin/bash ]]; then
    [[ $2 == "$work/dockcheck.sh" && $(<"$2") == stub-dockcheck ]] || fail '脚本来源不符'
    [[ -x $work/regctl && $(<"$work/regctl") == stub-regctl ]] || fail '未使用校验后的 regctl'
    shift 2
    [[ $# == 4 && $* == '-C -n -r -m' ]] || fail '只允许跳过配置、只查更新、含普通容器、纯文本'
    echo 'exec dockcheck' >> "$scratch/calls"
    printf '%s\n' "${report-$'Containers on latest version:\nweb-1\n\nContainers with updates available:\ndb.app'}"
  else
    [[ $# == 2 && $1 == TERM=?* && $2 == "$work/lazydocker" && -x $2 ]] || fail 'Lazydocker 调用不符'
    cmp -s "$scratch/mock/lazydocker" "$2" || fail '未执行已核验包内的指定文件'
    echo 'exec lazydocker' >> "$scratch/calls"
  fi
  return "${upstream_rc:-0}"
}

check() {
  local expected=$1 actual=0
  shift
  : > "$scratch/calls"
  tool_docker_cli_app "$@" > "$scratch/output" 2>&1 || actual=$?
  if [[ $actual != "$expected" ]]; then
    cat "$scratch/output" "$scratch/calls" >&2
    fail "$* 预期 $expected，实际 $actual"
  fi
  [[ -z $(find "$scratch/work" -mindepth 1 -print -quit) ]] || fail '留下临时文件'
  [[ $(<"$scratch/mock/regctl") == 本机已有程序 ]] || fail '覆盖了已有程序'
  [[ ${DOCKER_HOST:-} == original && ${DOCKER_CONTEXT:-} == default ]] || fail '污染了后续工具的 Docker 环境'
}
absent() { ! grep -Eq "^($1)" "$scratch/calls" || fail "不应调用 $1"; }
called() { grep -Fxq "$1" "$scratch/calls" || fail "缺少调用 $1"; }

check 2 unknown
for id in lazydocker dockcheck; do
  check 2 "$id" -u
  absent 'confirm|require|fetch|exec'
  tty_ok=no check 2 "$id"
  absent 'confirm|require|fetch|exec'
  local_rc=2 check 2 "$id"
  absent 'confirm|require|fetch|exec'
  confirm_rc=2 check 2 "$id"
  called confirm
  absent 'require|fetch|exec'
  deps_rc=2 check 2 "$id"
  absent 'fetch|exec'
  bad_hash=$id check 1 "$id"
  absent exec
done

for v in '28.5.1 29.0.0 1.51 1.52' '29.0.0 28.0.0 1.52 1.51' '29.0.0 29.0.0 1.23 1.52' \
         '29.0.0 29.0.0 1.52 1.09' '29.0.0 unknown 1.52 1.52' '29.0.0 29.0.0 1.52' ''; do
  mock_versions=$v check 2 lazydocker
  absent 'confirm|require|fetch|exec'
done
version_rc=1 check 2 lazydocker
broken_tgz=yes check 1 lazydocker
absent exec
check 0 lazydocker
called 'require curl tar gzip ca-certificates'
called 'exec lazydocker'
upstream_rc=7 check 7 lazydocker
called 'run lazydocker exit=7'

running='' check 0 dockcheck
absent 'confirm|require|fetch|exec'
ps_rc=1 check 1 dockcheck
absent 'confirm|require|fetch|exec'
unlocked=regctl check 2 dockcheck
absent 'engine|confirm|require|fetch|exec'
unlocked=lazydocker check 2 lazydocker
absent 'engine|confirm|require|fetch|exec'
bad_hash=regctl check 1 dockcheck
absent exec
compose_rc=1 check 0 dockcheck
called 'require curl jq xargs ca-certificates'
called 'exec dockcheck'
grep -Fq 'db.app' "$scratch/output" || fail '未显示可更新的容器'
upstream_rc=2 check 2 dockcheck
called 'run dockcheck exit=2'
report=$'Containers on latest version:\nweb-1\ndbXapp\nNo updates available.' check 1 dockcheck
! grep -Fq 'No updates available.' "$scratch/output" || fail '容器名字缺失时误报无需更新'
report=$'Containers on latest version:\nweb-1\n\nContainers with errors, won\x27t get updated:\ndb.app - unauthorized\nNo updates available.' check 1 dockcheck
! grep -Fq 'No updates available.' "$scratch/output" || fail '查询失败后误报无需更新'
report=$'Containers on latest version:\nweb-1\ndb.app\n\nNo updates available.' check 0 dockcheck
grep -Fq 'No updates available.' "$scratch/output" || fail '缺失完整报告'
echo 'Docker 终端工具测试通过'
