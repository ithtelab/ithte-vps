# shellcheck shell=bash
# 两个容器工具都只操作本机 Docker。权限、TTY、互斥锁由工具箱分发入口检查。
# 本文件不用 Compose，不映射 Docker socket。服务数据和归档独立于程序卸载目录。

_vp_image_ready() {
  # 引擎按完整仓库地址与摘要查找。先拉取再复核资源，启动时不再隐式拉取。
  local image=$1 id
  if ! id=$(docker image inspect --format '{{.Id}}' "$image" 2>/dev/null); then
    docker pull --quiet "$image" || { echo '无法获取指定摘要的镜像。' >&2; return 1; }
    id=$(docker image inspect --format '{{.Id}}' "$image") || return 1
  fi
  [[ $id =~ ^sha256:[0-9a-f]{64}$ ]] || { echo '无法核实本机镜像。' >&2; return 1; }
}

_vp_private_dir() {
  [[ -d $1 && ! -L $1 && -O $1 && $(stat -c %a -- "$1") == 700 ]]
}

_vp_app_cleanup_trap() {
  local cleanup
  # 函数子 shell 返回时局部变量可能先于 EXIT 失效，注册时固化独占目录。
  printf -v cleanup '%s %q' "$1" "$2"
  # shellcheck disable=SC2064
  trap "$cleanup" EXIT
  trap 'exit 1' INT HUP TERM
}

_vp_app_store() {
  local parent mode
  parent=${1%/*}
  [[ $1 == */var/lib/ithte-vps && $(realpath -m -- "$1") == "$1" ]] || return 1
  for parent in "${parent%/*}" "$parent"; do
    [[ -d $parent && -O $parent ]] || return 1
    mode=$(stat -c %a -- "$parent") || return 1
    (( (8#$mode & 0022) == 0 )) || return 1
  done
  if [[ ! -e $1 ]]; then mkdir -- "$1" || return 1; fi
  _vp_private_dir "$1"
}

_vp_gatus_own() {
  # 只用完整容器 ID 操作，容器标签、同名服务和本机私有目录内的 ID 必须一致。
  local cid=$1 base=$2 meta name dir image state
  [[ $cid =~ ^[a-f0-9]{64}$ ]] || return 1
  meta=$(docker container inspect --format '{{.Name}}|{{index .Config.Labels "io.ithtelab.gatus.dir"}}|{{.Config.Image}}|{{.State.Status}}' "$cid") || return 1
  IFS='|' read -r name dir image state <<< "$meta"
  [[ $name == /ithte-vps-gatus && $image =~ ^ghcr\.io/twin/gatus(:v[0-9]+\.[0-9]+\.[0-9]+)?@sha256:[a-f0-9]{64}$ ]] || return 1
  [[ ${dir%/*} == "$base" && ${dir##*/} =~ ^gatus\.[a-zA-Z0-9]{8}$ ]] || return 1
  _vp_private_dir "$base" && _vp_private_dir "$dir" || return 1
  [[ -f $dir/id && ! -L $dir/id && -O $dir/id && $(cat "$dir/id") == "$cid" ]] || return 1
  printf '%s|%s\n' "$dir" "$state"
}

_vp_gatus_network() {
  # 未启动的容器可能还没有 NetworkID。检查配置时用名称，运行后同时核对 ID 和唯一端点。
  local dir=$1 cid=${2:-} name="ithte-vps-gatus-${1##*.}" nid active='' meta users links
  [[ -f $dir/network-id && ! -L $dir/network-id && -O $dir/network-id ]] || return 1
  nid=$(cat "$dir/network-id") && [[ $nid =~ ^[a-f0-9]{64}$ ]] || return 1
  if [[ ${3:-} == running ]]; then active=$cid; fi
  meta=$(docker network inspect --format '{{.ID}}|{{.Name}}|{{.Driver}}|{{.Internal}}|{{index .Labels "io.ithtelab.gatus.dir"}}|{{range $id, $_ := .Containers}}{{$id}}{{end}}' "$nid") || return 1
  [[ $meta == "$nid|$name|bridge|false|$dir|$active" ]] || return 1
  # 仅查活动端点会漏掉仍引用此网络的已停止容器。
  users=$(docker container ls -aq --no-trunc --filter "network=$name") || return 1
  [[ $users == "$cid" ]] || return 1
  if [[ -n $cid ]]; then
    links=$(docker container inspect --format '{{range $name, $net := .NetworkSettings.Networks}}{{$name}}|{{$net.NetworkID}},{{end}}' "$cid") || return 1
    [[ $links == "$name|$nid," || ( -z $active && $links == "$name|," ) ]] || return 1
  fi
  printf '%s\n' "$nid"
}

_vp_gatus_remove_network() {
  local nid left
  if ! nid=$(_vp_gatus_network "$1"); then
    echo "无法确认网络归属或仍有其他容器使用，未删除网络。请核对 $1/network-id。" >&2
    return 1
  fi
  if ! docker network rm "$nid" >/dev/null ||
     ! left=$(docker network ls -q --no-trunc --filter "id=$nid") || [[ -n $left ]]; then
    echo "未能确认专属网络已移除。请核对 $1/network-id。" >&2
    return 1
  fi
}

_vp_gatus_health() {
  local cid=$1 tries=$2 dir=$3 binding result state
  _vp_gatus_network "$dir" "$cid" running >/dev/null || {
    echo '未能确认 Gatus 只使用专属网络，请检查网络归属和连接的容器。' >&2
    return 1
  }
  while (( tries > 0 )); do
    if state=$(docker container inspect --format '{{.State.Status}}' "$cid") && [[ $state == running ]] &&
       binding=$(docker container port "$cid" 8080/tcp) &&
       [[ $binding =~ ^127\.0\.0\.1:[0-9]{1,5}$ ]] &&
       result=$(curl --disable --silent --fail --noproxy '*' --max-time 2 --write-out ':%{http_code}' "http://$binding/health") &&
       [[ $result == '{"status":"UP"}:200' ]]; then
      echo "Gatus 已就绪，可用 SSH 隧道查看 http://$binding 。被监测网站的状态请看面板。"
      return 0
    fi
    tries=$((tries-1))
    if (( tries )); then sleep 1; fi
  done
  echo '未能确认 Gatus 本地端口和健康状态。' >&2
  return 1
}

_vp_gatus_remove() {
  local cid=$1 others
  shift
  docker container rm "$@" "$cid" >/dev/null || return 1
  others=$(docker container ls -aq --no-trunc --filter "id=$cid") || return 1
  [[ -z $others ]]
}

_vp_gatus_rollback() {
  local dir=$1 cid
  if [[ -s $dir/id ]]; then
    if ! cid=$(cat "$dir/id") || ! _vp_gatus_own "$cid" "${dir%/*}" >/dev/null ||
       ! _vp_gatus_remove "$cid" -f; then
      echo "未能确认新容器已移除，请检查 ithte-vps-gatus。保留 $dir" >&2
      return 1
    fi
  fi
  if [[ -s $dir/network-id ]]; then _vp_gatus_remove_network "$dir" || return 1; fi
  # 此目录由本次部署独占。只清理已知文件，保留任何意外内容。
  if ! rm -f -- "$dir/id" "$dir/network-id" "$dir/config.yaml" "$dir/data"/gatus.db{,-wal,-shm,-journal} ||
     ! rmdir -- "$dir/data" "$dir"; then
    echo "未能清理全部临时文件，请检查 $dir" >&2
  fi
}

_vp_gatus_install() (
  local base=$1 image=$2 server url site host port dir cid nid
  server=$(docker version --format '{{.Server.Version}}') || return 1
  if [[ ! $server =~ ^([0-9]+)\. ]] || (( 10#${BASH_REMATCH[1]} < 28 )); then
    echo '无法确认 Docker 引擎为 28 以上。旧版回环端口可能被同网段主机访问，未部署。' >&2
    return 1
  fi
  _tool_prompt '本人网站的 HTTPS 域名或网址，可带路径，回车取消：'
  IFS= read -r url && [[ -n $url ]] || return 2
  site=${url#https://}
  host=${site%%/*}
  if [[ ! $site =~ ^[a-zA-Z0-9.-]+(/[a-zA-Z0-9._~/-]*)?$ || ${#site} -gt 1024 ]] ||
     ! tool_acme_valid_domain "$host"; then
    echo '仅支持 HTTPS 域名和普通路径，请去掉账号、参数、端口及片段。' >&2
    return 2
  fi
  _tool_prompt '本机访问端口 [18080]：'
  IFS= read -r port || return 2
  port=${port:-18080}
  if [[ ! $port =~ ^[1-9][0-9]{3,4}$ ]] || (( port < 1024 || port > 65535 )); then
    echo '端口须为 1024 至 65535。' >&2
    return 2
  fi
  echo "将按需下载 $image 并创建专属 Docker 桥接网络，常驻监听 127.0.0.1:$port，数据留在 $base 下。"
  echo "每分钟请求 https://$site，检查响应和证书有效期。只在本机面板显示，不发送通知。"
  tool_confirm_action '确认创建并启动 Gatus？' || return $?
  tool_require_commands curl || return $?
  _vp_image_ready "$image" || return 1
  _vp_app_store "$base" || { echo '无法安全创建 Gatus 数据目录。' >&2; return 1; }
  dir=$(mktemp -d "$base/gatus.XXXXXXXX") || return 1
  mkdir "$dir/data" || { rmdir "$dir"; return 1; }
  _vp_app_cleanup_trap _vp_gatus_rollback "$dir"
  cat > "$dir/config.yaml" <<EOF || return 1
storage:
  type: sqlite
  path: /data/gatus.db
endpoints:
  - name: "$host"
    url: "https://$site"
    interval: 60s
    client:
      ignore-redirect: true
    conditions:
      - "[STATUS] >= 200"
      - "[STATUS] < 400"
      - "[CERTIFICATE_EXPIRATION] > 168h"
EOF
  if ! docker network create --driver bridge --label "io.ithtelab.gatus.dir=$dir" \
       "ithte-vps-gatus-${dir##*.}" > "$dir/network-id"; then
    echo "专属网络创建失败，未部署。请检查 ithte-vps-gatus-${dir##*.}。" >&2
    return 1
  fi
  nid=$(_vp_gatus_network "$dir") || { echo '无法确认专属网络已创建，未部署。' >&2; return 1; }
  docker container create --pull=never --network "$nid" --name ithte-vps-gatus --cidfile "$dir/id" \
    --label "io.ithtelab.gatus.dir=$dir" --restart unless-stopped \
    --read-only --cap-drop ALL --security-opt no-new-privileges \
    --mount "type=bind,source=$dir/config.yaml,target=/config/config.yaml,readonly" \
    --mount "type=bind,source=$dir/data,target=/data" \
    --publish "127.0.0.1:$port:8080" "$image" >/dev/null || return 1
  cid=$(cat "$dir/id") || return 1
  _vp_gatus_own "$cid" "$base" >/dev/null || return 1
  docker container start "$cid" >/dev/null && _vp_gatus_health "$cid" 8 "$dir" || return 1
  trap - EXIT INT HUP TERM
  echo "配置和历史记录：$dir"
)

_vp_gatus_stop() {
  local state
  docker container stop "$1" >/dev/null || return 1
  state=$(docker container inspect --format '{{.State.Status}}' "$1") || return 1
  [[ $state == exited ]]
}

_vp_gatus() {
  local cid meta dir state choice
  cid=$(docker container ls -aq --no-trunc --filter 'name=^/ithte-vps-gatus$') || return 1
  if [[ -z $cid ]]; then _vp_gatus_install "$@"; return $?; fi
  meta=$(_vp_gatus_own "$cid" "$1") || { echo '同名容器归属无法确认，已保留原状。' >&2; return 1; }
  IFS='|' read -r dir state <<< "$meta"
  echo "Gatus · $state · $dir"
  case "$state" in
    running)
      if ! _vp_gatus_health "$cid" 1 "$dir"; then echo '可先查看容器日志。'; fi
      _tool_option 1 '停止监测' ;;
    created|exited)
      _tool_option 1 '启动监测'
      _tool_option 2 '移除容器和空闲专属网络，保留配置和数据' danger ;;
    *) echo '容器状态异常，未执行操作。' >&2; return 1 ;;
  esac
  _tool_option 0 '返回' recommended
  _tool_prompt '请选择，回车返回：'
  IFS= read -r choice || return 2
  case "$state/$choice" in
    running/1)
      tool_confirm_action '停止后将不再监测，确认停止？' || return $?
      _vp_gatus_stop "$cid" || { echo '未能确认服务已停止。' >&2; return 1; }
      echo 'Gatus 已停止。' ;;
    created/1|exited/1)
      if [[ ! -f $dir/config.yaml || -L $dir/config.yaml || ! -O $dir/config.yaml ]] ||
         ! _vp_private_dir "$dir/data"; then
        echo '原有配置或数据目录异常，未启动。' >&2
        return 1
      fi
      tool_confirm_action '使用原配置继续监测，确认启动？' || return $?
      tool_require_commands curl || return $?
      _vp_gatus_network "$dir" "$cid" >/dev/null || { echo '专属网络归属或连接异常，未启动。' >&2; return 1; }
      if ! docker container start "$cid" >/dev/null || ! _vp_gatus_health "$cid" 8 "$dir"; then
        if _vp_gatus_stop "$cid"; then echo '启动未通过检查，已恢复停止状态。'
        else echo '启动异常，未能确认已恢复停止状态。' >&2; fi
        return 1
      fi ;;
    created/2|exited/2)
      tool_confirm_action '确认移除已停止的 Gatus 容器和空闲专属网络？再次部署会使用新目录。' || return $?
      _vp_gatus_remove "$cid" || { echo '未能确认容器已移除。' >&2; return 1; }
      echo "Gatus 容器已移除。保留原配置和数据：$dir"
      _vp_gatus_remove_network "$dir" || return 1
      echo '专属网络已移除。' ;;
    *) return 2 ;;
  esac
}

_vp_volume_meta() {
  docker volume inspect --format '{{.Name}}|{{.Driver}}|{{.Scope}}|{{if .Options}}custom{{end}}|{{.CreatedAt}}|{{.Mountpoint}}' "$1"
}

_vp_volume_same() {
  local reading
  reading=$(_vp_volume_meta "$1") && [[ $reading == "$2" ]]
}

_vp_volume_space() {
  # 临时归档与最终副本均定向到备份盘，避免误按 Docker 数据目录的分区估算。
  local src=$1 dst=$2 size required free
  if [[ ! -d $dst ]]; then dst=${dst%/*}; fi
  size=$(du -skx --apparent-size -- "$src") || return 1
  size=${size%%[[:space:]]*}
  [[ $size =~ ^[0-9]{1,16}$ ]] || return 1
  required=$((2*size+65536))
  free=$(df -k --output=avail -- "$dst" | awk 'NR==2 && $1~/^[0-9]+$/ {print $1}') || return 1
  [[ $free =~ ^[0-9]{1,16}$ ]] || return 1
  echo "数据约 $size KiB，临时文件、归档与余量估算共需 $required KiB，备份盘可用 $free KiB。"
  (( free > required ))
}

_vp_inventory_hash() {
  # 只比较相对路径和文件大小。这里不承诺数据库或修改中的文件一致性。
  LC_ALL=C sort | sha256sum | cut -d' ' -f1
}

_vp_volume_inventory() {
  local src=$1 invalid
  # 文件清单用制表符和换行分隔，拒绝控制字符和链接，不把文件名当命令参数。
  invalid=$(LC_ALL=C find "$src" -xdev \( -name '*[[:cntrl:]]*' -o \
    \( ! -type d \( ! -type f -o ! -links 1 \) \) \) -print -quit) || return 1
  [[ -z $invalid ]] || return 1
  LC_ALL=C find "$src" -xdev -type f -printf '%s\t%P\n' | _vp_inventory_hash
}

_vp_archive_verify() {
  local file=$1 expected=$2 actual
  [[ -f $file && ! -L $file && -O $file && -s $file && $(stat -c %h -- "$file") == 1 ]] || return 1
  # 只列目录，绝不把外部归档原样解到宿主机。管道任一环节失败均阻断。
  gzip -t -- "$file" || return 1
  actual=$(LC_ALL=C tar --numeric-owner --quoting-style=literal -Ptzvf "$file" |
    LC_ALL=C awk '{
      kind=substr($1,1,1)
      size=$3
      for (i=1; i<=5; i++) sub(/^[^[:space:]]+[[:space:]]+/, "")
      if (kind != "-" && kind != "d") bad=1
      if ($0 !~ /^\/?backup(\/data(\/.*)?)?\/?$/ || $0 ~ /(^|\/)\.\.(\/|$)|[[:cntrl:]]/) bad=1
      if (kind == "-") {
        if (!sub(/^\/?backup\/data\//, "") || $0=="" || size!~/^[0-9]+$/) bad=1
        if (size > 0) files++
        printf "%s\t%s\n", size, $0
      }
    } END {exit (bad || !files)}' | _vp_inventory_hash) || return 1
  [[ $expected =~ ^[a-f0-9]{64}$ && $actual == "$expected" ]]
}

_vp_archive_clean() {
  rm -f -- "$1/data.tar.gz" "$1/work/data.tar.gz"
  if [[ -d $1/work ]]; then rmdir -- "$1/work" || echo "请检查未清理的临时目录 $1/work" >&2; fi
  rmdir -- "$1" || echo "请检查未清理的目录 $1" >&2
}

_vp_volume_backup() (
  local base=$1 image=$2 names volume meta name driver scope opts created src inventory verified entry dir
  names=$(docker volume ls --filter driver=local --format '{{.Name}}') || return 1
  if [[ -z $names ]]; then echo '没有本地 Docker 数据卷。'; return 2; fi
  printf '本地数据卷：\n%s\n' "$names"
  _tool_prompt '要备份的卷名，回车取消：'
  IFS= read -r volume && [[ -n $volume ]] || return 2
  if [[ ! $volume =~ ^[a-zA-Z0-9][a-zA-Z0-9_.-]+$ ]] || ! grep -Fxq -- "$volume" <<< "$names"; then
    echo '请输入列表中的完整卷名。' >&2; return 2
  fi
  meta=$(_vp_volume_meta "$volume") || return 1
  IFS='|' read -r name driver scope opts created src <<< "$meta"
  if [[ $name != "$volume" || $driver != local || $scope != local || -n $opts || -z $created ||
        $src != /*/volumes/"$name"/_data || ! -d $src || $(realpath -e "$src") != "$src" ]]; then
    echo '只支持普通本地数据卷。无法确认来源、绑定目录及远程卷均跳过。' >&2
    return 1
  fi
  entry=$(find "$src" -xdev -type f -size +0c -print -quit) || return 1
  if [[ -z $entry ]] || ! inventory=$(_vp_volume_inventory "$src"); then
    echo '卷为空、含链接、控制字符或特殊文件，未备份。' >&2
    return 1
  fi
  _vp_volume_space "$src" "$base" || { echo '空间不足或无法确定余量，未启动备份。' >&2; return 1; }
  echo "将按需下载 $image，只读挂载 $volume，单次归档到 $base 下的独立目录。"
  echo '请预留临时文件和归档空间。不会停服务。运行中的数据库请先做一致性导出。'
  tool_confirm_action '确认在本机保存一份未加密的数据卷归档？' || return $?
  tool_require_commands tar gzip || return $?
  _vp_image_ready "$image" || return 1
  _vp_app_store "$base" || { echo '无法安全建立备份目录。' >&2; return 1; }
  _vp_volume_same "$volume" "$meta" || { echo '卷在确认后变更或无法复核，已取消。' >&2; return 1; }
  _vp_volume_space "$src" "$base" >/dev/null || { echo '加载镜像后备份盘空间不足或无法核实。' >&2; return 1; }
  dir=$(mktemp -d "$base/backup.$volume.XXXXXXXX") || return 1
  _vp_app_cleanup_trap _vp_archive_clean "$dir"
  mkdir "$dir/work" || return 1
  if ! docker run --rm --pull=never --network none --cap-drop ALL --cap-add DAC_OVERRIDE --security-opt no-new-privileges \
       --mount "type=volume,source=$volume,target=/backup/data,readonly,volume-nocopy" \
       --mount "type=bind,source=$dir/work,target=/tmp" \
       --mount "type=bind,source=$dir,target=/archive" \
       --env BACKUP_FILENAME=data.tar.gz --entrypoint backup "$image" ||
     ! _vp_volume_same "$volume" "$meta" ||
     ! verified=$(_vp_volume_inventory "$src") || [[ $verified != "$inventory" ]] ||
     ! _vp_archive_verify "$dir/data.tar.gz" "$inventory"; then
    echo '卷备份失败、源文件清单发生变化或归档未通过检查。' >&2
    return 1
  fi
  rmdir -- "$dir/work" || return 1
  chmod 600 "$dir/data.tar.gz" || return 1
  trap - EXIT INT HUP TERM
  echo "归档已通过压缩和文件清单检查：$dir/data.tar.gz"
  echo '此结果不保证应用数据一致。请在空白测试卷上演练恢复。'
)

tool_container_app() (
  local image base digest
  umask 077
  set -o pipefail
  unset TAR_OPTIONS GZIP
  [[ $# == 1 ]] || { echo '请从交互菜单操作，不接受额外参数。' >&2; return 2; }
  case "$1" in gatus|docker-volume-backup) ;; *) return 2 ;; esac
  image=$(tool_lock_field "$1" path) || return 1
  if ! { [[ $1 == gatus && $image =~ ^ghcr\.io/twin/gatus:v[0-9]+\.[0-9]+\.[0-9]+$ ]] ||
          [[ $1 == docker-volume-backup && $image =~ ^offen/docker-volume-backup:v[0-9]+\.[0-9]+\.[0-9]+$ ]]; }; then
    echo '缺少有效的官方镜像和固定版本，操作已取消。' >&2
    return 1
  fi
  digest=$(tool_lock_field "$1" sha256) || return 1
  if [[ ! $digest =~ ^[0-9a-f]{64}$ ]]; then
    echo '缺少有效的官方镜像摘要，操作已取消。' >&2
    return 1
  fi
  image="$image@sha256:$digest"
  tool_local_docker || return $?
  base=$(tool_sysroot_path /var/lib/ithte-vps) || return 1
  if [[ $base != */var/lib/ithte-vps || $base == *,* || $(realpath -m -- "$base") != "$base" ]]; then
    echo '数据路径异常，操作已取消。' >&2; return 1
  fi
  case "$1" in
    gatus) _vp_gatus "$base" "$image" ;;
    docker-volume-backup) _vp_volume_backup "$base" "$image" ;;
  esac
)
