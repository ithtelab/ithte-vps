#!/usr/bin/env bash
# shellcheck disable=SC2317
# 只模拟 Docker API 和回环 HTTP。使用临时卷目录及真实的 gzip/tar 校验。
set -uo pipefail
export VPSDAZI_TEST_MODE=1
VPSDAZI_HOME=$(cd "$(dirname "$0")/.." && pwd) || exit 1
container_test_dir=$(mktemp -d) || exit 1
[[ -d "$container_test_dir" && ! -L "$container_test_dir" && "$container_test_dir" == /*/tmp.?????????? ]] || exit 1
trap 'rm -rf -- "$container_test_dir"' EXIT
export VPSDAZI_SYSROOT="$container_test_dir/root"
mock_base="$VPSDAZI_SYSROOT/var/lib/ithte-vps"
mock_volume="$container_test_dir/volumes/site_data/_data"
calls="$container_test_dir/calls"
# 模拟系统目录采用固定权限，避免调用方的 umask 让正常路径变成共享可写。
mkdir -p "$VPSDAZI_SYSROOT/var/lib" "$mock_volume" || exit 1
chmod 755 "$VPSDAZI_SYSROOT/var" "$VPSDAZI_SYSROOT/var/lib" || exit 1
# shellcheck source=core/toolbox.sh
. "$VPSDAZI_HOME/core/toolbox.sh"
# shellcheck source=core/tools-containers.sh
. "$VPSDAZI_HOME/core/tools-containers.sh"

bad() { printf '失败：%s\n' "$1" >&2; cat "$container_test_dir/output" "$calls" >&2; exit 1; }
test_digest=$(printf 'a%.0s' {1..64})
tool_lock_field() {
  if [[ $2 == sha256 ]]; then echo "${mock_digest-$test_digest}"; return 0; fi
  [[ $2 == path ]] || return 1
  case "$1" in
    gatus) echo "${mock_image-ghcr.io/twin/gatus:v5.0.1}" ;;
    docker-volume-backup) echo 'offen/docker-volume-backup:v2.0.3' ;;
    *) return 1 ;;
  esac
}
tool_confirm_action() { local a; IFS= read -r a && [[ $a == y ]] || return 2; }
tool_local_docker() { return "${engine_rc:-0}"; }
tool_require_commands() { printf 'require %s\n' "$*" >> "$calls"; return "${dep_rc:-0}"; }
curl() {
  printf 'curl %s\n' "$*" >> "$calls"
  [[ ${!#} == http://127.0.0.1:18080/health ]] || return 1
  printf '%s' "${health-}"
}
sleep() { :; }
df() {
  if [[ ${failure:-} == space ]]; then printf 'Avail\n72\n'; else command df "$@"; fi
}

# Docker 的文件状态跨 $(...)、子进程和连续调用保留。
mock_cid=$(printf '%064d' 7)
mock_nid=$(printf '%064d' 9)
docker() {
  local arg name='' out='' owner='' peers=''
  printf 'docker %s\n' "$*" >> "$calls"
  case "$1 $2" in
    'version --format') echo "${mock_server:-28.0.1}" ;;
    'network create')
      [[ ${failure:-} != network && ! -e $container_test_dir/net ]] || return 1
      [[ $3 == --driver && $4 == bridge && $5 == --label && $6 == io.ithtelab.gatus.dir="$mock_base"/gatus.* ]] || return 1
      [[ $7 == "ithte-vps-gatus-${6##*.}" && $# == 7 ]] || return 1
      printf '%s' "${6#*=}" > "$container_test_dir/net"
      echo "$mock_nid" ;;
    'network inspect')
      [[ -f $container_test_dir/net && ${!#} == "$mock_nid" ]] || return 1
      owner=$(cat "$container_test_dir/net")
      name="ithte-vps-gatus-${owner##*.}"
      if [[ ${failure:-} == foreign ]]; then owner=/not-owned; fi
      if [[ -f $container_test_dir/state && $(cat "$container_test_dir/state") == running ]]; then peers=$mock_cid; fi
      if [[ ${failure:-} == busy ]]; then peers+="other"; fi
      printf '%s|%s|bridge|false|%s|%s\n' "$mock_nid" "$name" "$owner" "$peers" ;;
    'network rm')
      [[ $3 == "$mock_nid" && ! -e $container_test_dir/state && ${failure:-} != net-rm ]] || return 1
      if [[ ${failure:-} != net-stale ]]; then rm "$container_test_dir/net"; fi ;;
    'network ls') if [[ -f $container_test_dir/net ]]; then echo "$mock_nid"; fi ;;
    'container ls')
      if [[ -f $container_test_dir/state ]]; then echo "$mock_cid"; fi
      if [[ ${!#} == network=* && ${failure:-} == stopped-peer ]]; then echo other; fi ;;
    'container create')
      [[ -f $container_test_dir/net && " $* " == *" --network $mock_nid "* && " $* " == *" --pull=never "* ]] || return 1
      while [[ $# -gt 0 ]]; do
        case "$1" in --cidfile) out=$2 ;; --name) name=$2 ;; esac
        shift
      done
      [[ $name == ithte-vps-gatus && $out == "$mock_base"/gatus.*/id && ! -e $out ]] || return 1
      [[ ${failure:-} != create ]] || return 1
      printf '%s' "$mock_cid" > "$out"
      printf '%s' "${out%/*}" > "$container_test_dir/dir"
      echo created > "$container_test_dir/state" ;;
    'container inspect')
      [[ -f $container_test_dir/state && ${!#} == "$mock_cid" ]] || return 1
      if [[ $4 == '{{.State.Status}}' ]]; then
        cat "$container_test_dir/state"
      elif [[ $4 == *'.NetworkSettings.Networks'* ]]; then
        owner=$(cat "$container_test_dir/net") || return 1
        if [[ $(cat "$container_test_dir/state") == running ]]; then out=$mock_nid; fi
        printf 'ithte-vps-gatus-%s|%s,' "${owner##*.}" "$out"
        if [[ ${failure:-} == multinet ]]; then printf 'bridge|extra,'; fi
      else
        printf '/ithte-vps-gatus|%s|ghcr.io/twin/gatus:v5.0.1@sha256:%s|%s\n' "$(cat "$container_test_dir/dir")" "$test_digest" "$(cat "$container_test_dir/state")"
      fi ;;
    'container start')
      [[ $3 == "$mock_cid" && ${failure:-} != start ]] || return 1
      echo running > "$container_test_dir/state" ;;
    'container port') echo "${binding:-127.0.0.1:18080}" ;;
    'container stop') [[ $3 == "$mock_cid" ]] || return 1; echo exited > "$container_test_dir/state" ;;
    'container rm') [[ ${!#} == "$mock_cid" && ${failure:-} != rm ]] || return 1; rm "$container_test_dir/state" ;;
    'image inspect')
      [[ ${failure:-} != pull && ${failure:-} != pulled-empty ]] || return 1
      echo "sha256:$test_digest" ;;
    'pull --quiet') [[ ${failure:-} != pull ]] ;;
    'volume ls') echo site_data ;;
    'volume inspect')
      [[ ${!#} == site_data ]] || return 1
      printf 'site_data|local|local|%s|2026-01-02|%s\n' "${volume_opts:-}" "$mock_volume"
      if [[ ${failure:-} == partial && $(grep -c 'volume inspect' "$calls") -gt 1 ]]; then return 1; fi ;;
    'run --rm')
      for arg in "$@"; do
        if [[ $arg == type=bind,source=*,target=/archive ]]; then
          out=${arg#type=bind,source=}; out=${out%,target=/archive}
        fi
      done
      [[ $out == "$mock_base"/backup.* && -d $out ]] || return 1
      case "${failure:-}" in
        run) return 1 ;;
        lost) tar -czf "$out/data.tar.gz" --transform='s|^entry$|backup/data/replaced|' -C "$mock_volume" entry ;;
        stale) tar -czf "$out/data.tar.gz" --transform='s|^entry$|backup/data/entry|' -C "$mock_volume" entry
               echo 'changed during backup' > "$mock_volume/entry" ;;
        short) tar -czf "$out/data.tar.gz" --transform='s|^entry$|backup/data/entry|' -C "$mock_volume" entry ;;
        missing) return 0 ;;
        corrupt) echo broken > "$out/data.tar.gz" ;;
        empty) tar -czf "$out/data.tar.gz" --files-from /dev/null ;;
        outside) tar -czf "$out/data.tar.gz" -C "$mock_volume" entry ;;
        traversal) tar -czf "$out/data.tar.gz" --transform='s|^entry$|backup/data/../bad|' -C "$mock_volume" entry ;;
        *) tar -czf "$out/data.tar.gz" --transform='s|^entry$|backup/data/entry|' -C "$mock_volume" entry ;;
      esac ;;
    *) return 1 ;;
  esac
}
count=0
check() {
  local expected=$1 answer=$2 rc=0
  shift 2
  : > "$calls"
  tool_container_app "$@" > "$container_test_dir/output" 2>&1 <<< "$answer" || rc=$?
  [[ $rc == "$expected" ]] || bad "$* 返回 $rc，预期 $expected"
  count=$((count+1))
}

check 2 '' gatus extra
check 2 '' docker-volume-backup extra
check 2 '' unknown
engine_rc=2 check 2 '' gatus
engine_rc=1 check 1 '' docker-volume-backup
[[ ! -s $calls ]] || bad '引擎检查失败仍访问 Docker'
mock_image=untrusted/gatus:v5.0.1 check 1 '' gatus
mock_image=ghcr.io/twin/gatus:latest check 1 '' gatus
mock_digest='' check 1 '' gatus
mock_digest=abc check 1 '' docker-volume-backup
check 2 '' gatus
check 2 $'https://user:pass@example.org/test\n\ny' gatus
check 2 $'example.org?token=test\n\ny' gatus
check 2 $'*.example.org\n\ny' gatus
check 2 $'example.org\n80\ny' gatus
check 2 $'example.org\n\nn' gatus
if grep -Eq 'network create|container create|docker pull' "$calls"; then bad '取消部署后仍有改动'; fi
deploy=$'https://example.org/health\n\ny'
dep_rc=2 check 2 "$deploy" gatus
mock_server=27.5.1 check 1 "$deploy" gatus
[[ ! -e $mock_base ]] || bad '取消或拦截后写入了配置'
for parent in "$VPSDAZI_SYSROOT/var" "$VPSDAZI_SYSROOT/var/lib"; do
  chmod 775 "$parent" || exit 1
  check 1 "$deploy" gatus
  [[ ! -e $mock_base ]] || bad '共享可写的上级目录仍创建了配置'
  grep -q '无法安全创建 Gatus 数据目录' "$container_test_dir/output" || bad '未提示目录权限问题'
  chmod 755 "$parent" || exit 1
done
echo running > "$container_test_dir/state"; echo /not-owned > "$container_test_dir/dir"
check 1 $'1\ny' gatus
[[ $(cat "$container_test_dir/state") == running ]] || bad '误动同名外部服务'
rm "$container_test_dir/state"
health='{"status":"UP"}:200'
failure=pull check 1 "$deploy" gatus
[[ ! -e $mock_base ]] || bad '镜像拉取失败仍创建目录'
if grep -Fq 'network create' "$calls"; then bad '镜像拉取失败仍创建网络'; fi
failure=network check 1 "$deploy" gatus
if grep -Eq 'network rm|container create' "$calls"; then bad '创建网络失败仍有改动'; fi
[[ ! -e $container_test_dir/net && -z $(find "$mock_base" -mindepth 1 -print -quit) ]] || bad '创建网络失败未回滚'
echo unrelated > "$container_test_dir/net"
check 1 "$deploy" gatus
[[ $(cat "$container_test_dir/net") == unrelated ]] || bad '同名网络冲突时误动已有网络'
if grep -Eq 'network rm|container create' "$calls"; then bad '同名网络冲突时仍有改动'; fi
rm "$container_test_dir/net"
failure=create check 1 "$deploy" gatus
[[ ! -e $container_test_dir/net ]] || bad '创建容器失败时未移除空网络'
failure=start check 1 "$deploy" gatus
failure=multinet check 1 "$deploy" gatus
health='{"status":"DOWN"}:200' check 1 "$deploy" gatus
binding='0.0.0.0:18080' check 1 "$deploy" gatus
[[ ! -e $container_test_dir/state && ! -e $container_test_dir/net && -z $(find "$mock_base" -mindepth 1 -print -quit) ]] || bad '部署失败未回滚'
check 0 "$deploy" gatus
dir=$(cat "$container_test_dir/dir")
[[ $(cat "$container_test_dir/net") == "$dir" && $(cat "$dir/network-id") == "$mock_nid" ]] || bad '未记录专属网络'
grep -Fq -- "--network $mock_nid" "$calls" || bad '没有使用专属网络'
grep -Fq 'https://example.org/health' "$dir/config.yaml" || bad '站点未写入'
grep -Fq "ghcr.io/twin/gatus:v5.0.1@sha256:$test_digest" "$calls" || bad '未限制 Gatus 镜像摘要'
grep -Fq '127.0.0.1:18080:8080' "$calls" || bad '没有限制回环端口'
grep -Fq 'target=/config/config.yaml,readonly' "$calls" || bad '配置未只读挂载'
check 2 '' gatus
check 2 $'1\nn' gatus
[[ $(cat "$container_test_dir/state") == running ]] || bad '取消操作影响服务'
check 0 $'1\ny' gatus
[[ $(cat "$container_test_dir/state") == exited && -f $container_test_dir/net ]] || bad '未停止服务或误删网络'
for issue in foreign busy multinet; do
  failure=$issue check 1 $'1\ny' gatus
  if grep -Eq 'container start|network rm' "$calls"; then bad '网络异常仍启动或删除网络'; fi
done
printf '%064d' 8 > "$dir/network-id"
check 1 $'1\ny' gatus
[[ $(cat "$container_test_dir/state") == exited && -f $container_test_dir/net ]] || bad '网络 ID 不符仍启动服务'
printf '%s' "$mock_nid" > "$dir/network-id"
health='bad:200' check 1 $'1\ny' gatus
[[ $(cat "$container_test_dir/state") == exited ]] || bad '启动后校验失败未恢复停止状态'
check 0 $'1\ny' gatus
check 0 $'1\ny' gatus
printf '%064d' 8 > "$dir/id"
check 1 $'2\ny' gatus
[[ -f $container_test_dir/state ]] || bad '容器归属不符仍删除'
printf '%s' "$mock_cid" > "$dir/id"
check 2 $'2\nn' gatus
[[ -e $container_test_dir/state && -e $container_test_dir/net ]] || bad '取消移除后仍删除了容器或网络'
check 0 $'2\ny' gatus
[[ ! -e $container_test_dir/state && ! -e $container_test_dir/net && -s $dir/config.yaml && -d $dir/data ]] || bad '移除容器时未清理网络或未保留资料'
for issue in foreign busy stopped-peer net-rm net-stale; do
  check 0 "$deploy" gatus
  check 0 $'1\ny' gatus
  failure=$issue check 1 $'2\ny' gatus
  [[ ! -e $container_test_dir/state && -f $container_test_dir/net ]] || bad '移除时误删异常或非空网络'
  if [[ $issue != net-* ]] && grep -Fq 'network rm' "$calls"; then bad '尝试删除归属异常或非空网络'; fi
  grep -Fq 'network-id' "$container_test_dir/output" || bad '网络未清理却没有提示'
  rm "$container_test_dir/net"
done
for issue in foreign busy; do
  failure=$issue check 1 "$deploy" gatus
  [[ -e $container_test_dir/net && -f $(cat "$container_test_dir/net")/network-id ]] || bad '部署时网络异常未保留排查信息'
  if grep -Eq 'network rm|container create' "$calls"; then bad '部署时仍使用或删除异常网络'; fi
  grep -Fq 'network-id' "$container_test_dir/output" || bad '回滚网络未清理却没有提示'
  rm "$container_test_dir/net"
done

backup=$'site_data\ny'
check 2 '' docker-volume-backup
check 2 $'../bad\ny' docker-volume-backup
check 1 "$backup" docker-volume-backup
echo demo > "$mock_volume/entry"
volume_opts=custom check 1 "$backup" docker-volume-backup
check 2 $'site_data\nn' docker-volume-backup
dep_rc=2 check 2 "$backup" docker-volume-backup
[[ ! -e "$container_test_dir/state" && -z $(find "$mock_base" -name 'backup.*' -print -quit) ]] || bad '取消后启动容器或写入'
for failure in partial space pull pulled-empty; do
  check 1 "$backup" docker-volume-backup
  if grep -Fq 'docker run' "$calls"; then bad '卷复核异常或空间不足时仍然启动备份'; fi
done
for failure in run missing corrupt empty outside traversal lost stale; do
  check 1 "$backup" docker-volume-backup
  [[ -z $(find "$mock_base" -name 'backup.*' -print -quit) ]] || bad '备份失败后残留目录'
done
echo another > "$mock_volume/second"
failure=short check 1 "$backup" docker-volume-backup
rm "$mock_volume/second"
unset failure
check 0 "$backup" docker-volume-backup
check 0 "$backup" docker-volume-backup
[[ $(find "$mock_base" -name data.tar.gz | wc -l) -eq 2 ]] || bad '备份同名覆盖'
grep -Fq "offen/docker-volume-backup:v2.0.3@sha256:$test_digest" "$calls" || bad '未限制备份镜像摘要'
grep -Fq 'source=site_data,target=/backup/data,readonly,volume-nocopy' "$calls" || bad '源卷未只读挂载'
grep -Fq -- '--pull=never' "$calls" || bad '在卷复核后仍可能拉取镜像'
grep -Fq 'target=/tmp' "$calls" || bad '未将中间归档限制到预检的分区'
grep -Fq -- '--network none' "$calls" || bad '备份未关闭容器网络'
if grep -Eq 'docker.sock|container stop' "$calls"; then bad '备份应当不挂控制接口、不停服务'; fi
if [[ $OSTYPE == linux* ]]; then
  ln -s "$container_test_dir" "$mock_volume/link" || bad '准备卷链接校验'
  check 1 "$backup" docker-volume-backup
  rm "$mock_volume/link"
  mv "$mock_base" "$mock_base.saved"
  ln -s "$mock_base.saved" "$mock_base" || bad '准备路径校验'
  check 1 "$backup" docker-volume-backup
  check 1 "$deploy" gatus
  [[ $(find "$mock_base.saved" -name data.tar.gz | wc -l) -eq 2 ]] || bad '目录链接写穿'
fi
printf '容器工具隔离检查通过 %s 项\n' "$count"
