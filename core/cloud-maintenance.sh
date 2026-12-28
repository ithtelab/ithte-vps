# shellcheck shell=bash
# 可选性能指标插件。所有写操作仅由预检页逐项进入，禁止从命令行传入路径或命令。
# 先核对，明确同意后再加锁、复核、备份。厂商程序的退出码不是完成依据。

_vp_cloud_hash() {
  local sum
  sum=$(sha256sum < "$1") && [[ ${sum%% *} =~ ^[a-f0-9]{64}$ ]] || return 1
  printf '%s' "${sum%% *}"
}

# 从根逐层核对，拒绝软链、共享写权限和非 root 所有者。文件不能有硬链接。
_vp_cloud_owned() {
  local file=$1 kind=$2 part path='' data mode
  local -a parts
  [[ $file == /* && $file != *'/../'* && $file != */.. ]] || return 1
  IFS=/ read -ra parts <<< "$file"
  for part in "${parts[@]}"; do
    [[ -n $part ]] || continue
    path="$path/$part"
    [[ ! -L $path ]] || return 1
    data=$(stat -c '%u %a %h' -- "$path") || return 1
    [[ $data =~ ^0\ ([0-7]{3,4})\ ([0-9]+)$ ]] || return 1
    mode=${BASH_REMATCH[1]}
    (( (8#$mode & 0022) == 0 )) || return 1
    if [[ $path == "$file" && $kind == file ]]; then
      [[ -f $path && ${data##* } == 1 ]] || return 1
    else
      [[ -d $path ]] || return 1
    fi
  done
  [[ $path == "$file" ]]
}

# 明确列出参与官方包指纹计算的相对文件，顺序与 catalog/cloudmonitor.tsv 一致。
_VP_CLOUD_FILES_FIXED=(
  VERSION bin/argusagent bin/dmidecode cloudmonitor.usr cloudmonitor.service.usr cloudmonitorCtl.sh
  local_data/conf/agent.properties local_data/conf/lokiTask.json local_data/conf/moduleTask.json
  local_data/conf/receiveTask.json local_data/conf/scriptTask.json
)

# 仅接收默认包目录、已知日志和不可执行的状态文件，不跨挂载点或带走无关文件。
_vp_cloud_tree_ok() {
  local LC_ALL=C dir=$1 bad records kind name file
  local -A allowed=()
  _vp_cloud_owned "$dir" dir || return 1
  [[ -r /proc/self/mountinfo ]] || return 1
  awk -v tree="$dir" '$5==tree || index($5,tree"/")==1 {bad=1} END {exit (NR==0 || bad)}' \
    /proc/self/mountinfo || return 1
  bad=$(LC_ALL=C find "$dir" -xdev \( ! -uid 0 -o ! \( -type d -o -type f \) \
    -o -name '*[!a-zA-Z0-9._-]*' -o \( -type f -links +1 \) -o -perm /6000 \
    -o \( -perm /022 ! \( -path "$dir/agent.status" -type f ! -perm /111 \) \) \
    \) -print -quit) || return 1
  [[ -z $bad ]] || return 1
  for file in "${_VP_CLOUD_FILES_FIXED[@]}"; do allowed[$file]=1; done
  records=$(find "$dir" -mindepth 1 -xdev -printf '%y %P\n') || return 1
  while read -r kind name; do
    case "$kind:$name" in
      d:bin|d:module|d:local_data|d:local_data/conf|d:local_data/logs) ;;
      f:agent.status) [[ ! -x $dir/$name ]] || return 1 ;;
      f:local_data/logs/*)
        [[ $name =~ ^local_data/logs/argusagentd?\.log([.-][0-9.-]+)?(\.gz)?$ && ! -x $dir/$name ]] || return 1 ;;
      f:*) [[ -n $name && -n ${allowed[$name]:-} ]] || return 1 ;;
      *) return 1 ;;
    esac
  done <<< "$records"
}

# 只核对所选插件的同名进程。命令失败、权限不足、进程重名或路径变化均不能判为已停止。
_vp_cloud_processes() {
  local target=$1 name=${1##*/} listing pid uid comm exe self=0 found=''
  listing=$(LC_ALL=C ps -p "$$" -C "$name" -o pid=,uid=,comm=) || return 1
  while read -r pid uid comm; do
    if [[ $pid == "$$" ]]; then self=1; continue; fi
    [[ $comm == "$name" && $uid == 0 && $pid =~ ^[1-9][0-9]*$ ]] || return 1
    exe=$(readlink -- "/proc/$pid/exe") || return 1
    [[ $exe == "$target" && /proc/$pid/exe -ef $target ]] || return 1
    found+="${found:+ }$pid"
  done <<< "$listing"
  (( self == 1 )) || return 1
  printf '%s' "${found:-0}"
}

_vp_cloud_ctl() {
  /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin LC_ALL=C \
    /usr/bin/timeout -k 5 90 /usr/bin/systemctl --no-pager --no-ask-password "$@"
}

# 一次读取全部属性。字段缺失、重复、依赖其他服务、待重载都不作已知状态。
_vp_cloud_unit() {
  local desc key value line
  local -A fields=()
  desc=$(_vp_cloud_ctl show -p LoadState -p ActiveState -p UnitFileState -p FragmentPath \
    -p DropInPaths -p NeedDaemonReload -p RequiredBy -p BoundBy -p ConsistsOf -p PropagatesStopTo \
    cloudmonitor.service 2>/dev/null) || return 1
  while IFS= read -r line; do
    [[ $line == *=* ]] || return 1
    key=${line%%=*}; value=${line#*=}
    case $key in
      LoadState|ActiveState|UnitFileState|FragmentPath|DropInPaths|NeedDaemonReload|RequiredBy|BoundBy|ConsistsOf|PropagatesStopTo) ;;
      *) return 1 ;;
    esac
    [[ ! ${fields[$key]+yes} ]] || return 1
    fields[$key]=$value
  done <<< "$desc"
  [[ ${#fields[@]} == 10 && ${fields[NeedDaemonReload]} == no &&
     -z ${fields[DropInPaths]}${fields[RequiredBy]}${fields[BoundBy]}${fields[ConsistsOf]}${fields[PropagatesStopTo]} ]] || return 1
  if [[ $1 == absent ]]; then
    [[ ${fields[LoadState]} == not-found && ${fields[ActiveState]} == inactive &&
       -z ${fields[FragmentPath]}${fields[UnitFileState]} ]]
    return
  fi
  [[ $1 == current && ${fields[LoadState]} == loaded && ${fields[FragmentPath]} == "$_VP_CLOUD_UNIT" &&
     ${fields[ActiveState]} =~ ^(active|inactive)$ && ${fields[UnitFileState]} =~ ^(enabled|disabled)$ ]] || return 1
  printf '%s/%s' "${fields[ActiveState]}" "${fields[UnitFileState]}"
}

# 拒绝 SysV、混装、非默认自启链接。旧代理若并存，不可让厂商启动逻辑接管它。
_vp_cloud_layout() {
  local status=$1 unit=$_VP_CLOUD_UNIT link entry links args
  [[ ! -e /etc/init.d/cloudmonitor && ! -L /etc/init.d/cloudmonitor &&
     $(readlink -e -- /var/run) == /run && -x /usr/bin/systemctl ]] || return 1
  for entry in /lib/systemd/system /usr/lib/systemd/system /usr/local/lib/systemd/system /run/systemd/system; do
    [[ ! -e $entry/cloudmonitor.service && ! -L $entry/cloudmonitor.service ]] || return 1
  done
  args=$(LC_ALL=C ps -eo args=) || return 1
  [[ -n $args && ! $args =~ CmsGoAgent.Linux-(amd64|arm64) ]] || return 1
  link=${unit%/*}/multi-user.target.wants/cloudmonitor.service
  links=$(find "${unit%/*}" /run/systemd/system -type l \
    \( -name cloudmonitor.service -o -lname '*/cloudmonitor.service' -o -lname cloudmonitor.service \) -print) || return 1
  if [[ $status == */enabled ]]; then
    [[ $links == "$link" && -L $link && $(readlink -e -- "$link") == "$unit" ]] || return 1
  else
    [[ -z $links && ! -e $link && ! -L $link ]] || return 1
  fi
}

_vp_cloud_manifest() {
  local listing row
  listing=$(cd -- "$1" && sha256sum -- "${_VP_CLOUD_FILES_FIXED[@]}") || return 1
  row=$(printf '%s\n' "$listing" | sha256sum) || return 1
  printf '%s' "${row%% *}"
}

# 清单只含维护者实测的官方发行包指纹。绝不下载或执行清单中的 URL。
_vp_cloud_cms_identity() {
  local manifest=$1 unit=$2 catalog="$VPSDAZI_HOME/catalog/cloudmonitor.tsv"
  local version arch expected expected_unit archive url rows=0 platform
  case ${D_ARCH:-unknown} in
    x86_64) platform=linux-amd64 ;;
    aarch64) platform=linux-arm64 ;;
    *) return 1 ;;
  esac
  _vp_cloud_owned "$catalog" file || return 1
  while IFS=$'\t' read -r version arch expected expected_unit archive url; do
    case $version in ''|'#'*) continue ;; esac
    [[ $version =~ ^[0-9]+(\.[0-9]+){2,3}$ && $arch =~ ^linux-(amd64|arm64)$ &&
       $expected =~ ^[a-f0-9]{64}$ && $expected_unit =~ ^[a-f0-9]{64}$ &&
       $archive =~ ^[a-f0-9]{64}$ && $url == "https://cms-download.aliyun.com/Argus/$version/"* ]] || return 1
    if [[ $arch == "$platform" && $expected == "$manifest" && $expected_unit == "$unit" ]]; then
      rows=$((rows + 1))
      _VP_CLOUD_EDITION="$version · $arch"
    fi
  done < "$catalog"
  [[ $rows == 1 ]]
}

# 文件内容与权限必须复原。另存的设备号和 inode 用来拦截确认前后被换掉的原件。
_vp_cloud_inventory() {
  local dir=${1:-$_VP_CLOUD_DIR} unit=${2:-$_VP_CLOUD_UNIT} file sum service metadata objects
  local -a files=()
  _VP_CLOUD_REASON='插件目录权限、文件清单或挂载点不符合标准安装。'
  _vp_cloud_tree_ok "$dir" && _vp_cloud_owned "$unit" file || return 1
  [[ -x $dir/cloudmonitorCtl.sh && -x $dir/bin/argusagent && ! -x $unit ]] || return 1
  for file in "${_VP_CLOUD_FILES_FIXED[@]}"; do
    [[ -f $dir/$file && ! -L $dir/$file ]] || return 1
    files+=("$dir/$file")
  done
  _VP_CLOUD_REASON='插件指纹、指标配置或服务文件与已核对的独立版本不一致。'
  sum=$(_vp_cloud_manifest "$dir") && service=$(_vp_cloud_hash "$unit") || return 1
  _vp_cloud_cms_identity "$sum" "$service" || return 1
  files+=("$dir" "$dir/bin" "$dir/local_data" "$dir/local_data/conf" "$unit")
  metadata=$(stat -c '%u:%g:%a' -- "${files[@]}") || return 1
  objects=$(stat -c '%d:%i' -- "${files[@]}") || return 1
  _VP_CLOUD_CONTENT=$(printf '%s\n' "$sum" "$service" "$metadata" | sha256sum) || return 1
  _VP_CLOUD_CONTENT=${_VP_CLOUD_CONTENT%% *}
  _VP_CLOUD_OBJECTS=$(printf '%s\n' "$_VP_CLOUD_CONTENT" "$objects" | sha256sum) || return 1
  _VP_CLOUD_OBJECTS=${_VP_CLOUD_OBJECTS%% *}
}

_vp_cloud_pid_pair() {
  [[ $2 != "$3" && $2 =~ ^[1-9][0-9]*$ && $3 =~ ^[1-9][0-9]*$ && $2 != 1 && $3 != 1 &&
     ( $1 == "$2 $3" || $1 == "$3 $2" ) ]]
}

# 官方控制脚本使用这两个 PID。必须和服务主进程、真实可执行文件同时匹配。
_vp_cloud_cms_pids() {
  local status=$1 members=$2 file pid main prev=''
  main=$(_vp_cloud_ctl show -p MainPID --value cloudmonitor.service) || return 1
  _VP_CLOUD_PIDS=''
  for file in /run/argusagentd-cloudmonitor.pid /run/argusagent-cloudmonitor.pid; do
    if [[ $status == inactive/* ]]; then
      [[ $main == 0 && $members == 0 && ! -e $file && ! -L $file ]] || return 1
      continue
    fi
    _vp_cloud_owned "$file" file || return 1
    pid=$(_detect_cloud_line "$file") || return 1
    [[ $pid =~ ^[1-9][0-9]*$ && $prev != "$pid" && $pid != 1 && /proc/$pid/exe -ef $_VP_CLOUD_BINARY ]] || return 1
    [[ -n $prev || $main == "$pid" ]] || return 1
    prev=$pid
    _VP_CLOUD_PIDS+="/$pid"
  done
  [[ $status == inactive/* ]] || _vp_cloud_pid_pair "$members" "$main" "$prev"
}

_vp_cloud_service_file() {
  _VP_CLOUD_UNIT=/etc/systemd/system/cloudmonitor.service
}

_vp_cloud_identify() {
  local members token
  [[ $1 == aliyun ]] || return 1
  _VP_CLOUD_CONTROL="$_VP_CLOUD_DIR/cloudmonitorCtl.sh"
  _VP_CLOUD_BINARY="$_VP_CLOUD_DIR/bin/argusagent"
  _vp_cloud_service_file
  _vp_cloud_inventory || return 1
  _VP_CLOUD_REASON='无法确认插件的系统服务、进程或自启状态。'
  _VP_CLOUD_STATUS=$(_vp_cloud_unit current) && _vp_cloud_layout "$_VP_CLOUD_STATUS" || return 1
  members=$(_vp_cloud_processes "$_VP_CLOUD_BINARY") && _vp_cloud_cms_pids "$_VP_CLOUD_STATUS" "$members" || return 1
  token=$(printf '%s\n' "$_VP_CLOUD_OBJECTS" "$_VP_CLOUD_STATUS" "$_VP_CLOUD_PIDS" | sha256sum) || return 1
  _VP_CLOUD_TOKEN=${token%% *}
  [[ $_VP_CLOUD_TOKEN =~ ^[a-f0-9]{64}$ ]]
}

_vp_cloud_assess() {
  local id=$1
  _VP_CLOUD_REASON='请在已安装的工具箱中用 root 交互核对。测试环境不允许维护真实插件。'
  [[ $id == aliyun && $EUID == 0 && -t 0 && -t 1 ]] && _vp_cloud_installed || return 1
  _VP_CLOUD_REASON='仅支持可确认的 Debian 或 Ubuntu 主机，容器中不执行。'
  detect_collect || return 1
  [[ $D_OS_ID == debian || $D_OS_ID == ubuntu ]] || return 1
  if detect_is_container_virt "$D_VIRT" || [[ $D_VIRT == unknown || -e /.dockerenv || -e /run/.containerenv ]]; then return 1; fi
  _VP_CLOUD_REASON='系统初始化或软件包管理器状态未就绪，请先检查 cloud-init 和软件包锁。'
  [[ $D_CLOUD_INIT_RUNNING == no && $D_APT_BUSY == no ]] || return 1
  _VP_CLOUD_REASON='厂商、插件、进度或恢复任务未通过复核。'
  _vp_cloud_collect && _vp_cloud_candidate "$id" && _vp_cloud_item "$id" || return 1
  _vp_cloud_identify "$id"
}

# 只调用本机已核实的厂商维护入口。不接受任意子命令，不继承用户的环境和事务锁。
_vp_cloud_vendor() (
  local action=$1
  [[ ${VPSDAZI_TEST_MODE:-} != 1 && $EUID == 0 && $_VP_CLOUD_DIR == /usr/local/cloudmonitor ]] || exit 1
  if [[ -n ${_MUTATION_LOCK_FD:-} ]]; then exec {_MUTATION_LOCK_FD}>&-; fi
  case "$action" in
    cms-stop|cms-uninstall)
      cd /usr/local/cloudmonitor || exit 1
      set -- /bin/bash /usr/local/cloudmonitor/cloudmonitorCtl.sh "${action#cms-}" ;;
    *) exit 1 ;;
  esac
  exec /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin HOME=/root LC_ALL=C \
    /usr/bin/timeout -k 10 150 "$@" </dev/null
)

# 同一设备也可能有多个挂载点，跨挂载移动可能退化为复制后删除。
_vp_cloud_same_mount() {
  local path value first=''
  for path in "$@"; do
    value=$(findmnt -nro ID --target "$path" 2>/dev/null) || return 1
    [[ $value =~ ^[1-9][0-9]*$ && ( -z $first || $value == "$first" ) ]] || return 1
    first=$value
  done
  [[ -n $first ]]
}

# 先保存原始文件并逐项比对。只在插件所在文件系统允许安全移交时维护。
_vp_cloud_backup() {
  local id=$1 state parent bytes free
  state=$(state_dir) || return 1
  _vp_cloud_owned "$state" dir || return 1
  _state_lock_path_safe "$state/history.log" || return 1
  parent="$state/cloud-backups"
  if [[ ! -e $parent && ! -L $parent ]]; then mkdir -m 700 -- "$parent" || return 1; fi
  _vp_cloud_owned "$parent" dir && [[ $(stat -c %a "$parent") == 700 ]] || return 1
  bytes=$(du -sb -- "$_VP_CLOUD_DIR") || return 1
  bytes=${bytes%%[[:space:]]*}
  free=$(df -B1 --output=avail -- "$parent") || return 1
  free=${free##*$'\n'}; free=${free//[[:space:]]/}
  [[ $free =~ ^[0-9]+$ && $bytes =~ ^[0-9]+$ ]] || return 1
  (( bytes > 0 && bytes <= 536870912 && free >= bytes * 2 + 67108864 )) || return 1
  [[ $id == aliyun ]] &&
    _vp_cloud_same_mount "$parent" "$_VP_CLOUD_DIR" "$_VP_CLOUD_UNIT" "${_VP_CLOUD_UNIT%/*}" || return 1
  _VP_CLOUD_BACKUP=$(mktemp -d -- "$parent/$id-$(date -u +%Y%m%dT%H%M%SZ).XXXXXXXX") || return 1
  ui_dim '私有备份目录（请勿公开）' 2
  printf '%s\n' "$_VP_CLOUD_BACKUP"
  cp -a --one-file-system -- "$_VP_CLOUD_DIR" "$_VP_CLOUD_BACKUP/plugin" &&
    diff -qr --no-dereference -- "$_VP_CLOUD_DIR" "$_VP_CLOUD_BACKUP/plugin" >/dev/null || return 1
  cp -a -- "$_VP_CLOUD_UNIT" "$_VP_CLOUD_BACKUP/unit" &&
    cmp -s -- "$_VP_CLOUD_UNIT" "$_VP_CLOUD_BACKUP/unit" || return 1
  printf 'component=%s\nstate=%s\ncheck=%s\n' "$id" "$_VP_CLOUD_STATUS" "$_VP_CLOUD_TOKEN" > "$_VP_CLOUD_BACKUP/before"
}

# 目录或服务文件被第三方重新创建时，绝不以 mv -n 的退出码认定已移交。
_vp_cloud_move() {
  local from=$1 to=$2 original
  [[ -e $from && ! -L $from && ! -e $to && ! -L $to ]] || return 1
  _vp_cloud_same_mount "$from" "${from%/*}" "${to%/*}" || return 1
  original=$(stat -c '%d:%i' -- "$from") || return 1
  mv -nT -- "$from" "$to" && [[ ! -e $from && ! -L $from && ! -L $to &&
    $(stat -c '%d:%i' -- "$to") == "$original" ]]
}

_vp_cloud_do_remove() {
  local id=$1 objects=$2 status
  [[ $id == aliyun ]] || return 1
  if [[ $_VP_CLOUD_STATUS == active/* ]]; then
    _vp_cloud_vendor cms-stop || return 1
  fi
  status=$(_vp_cloud_unit current) || return 1
  [[ $status == "inactive/${_VP_CLOUD_STATUS#*/}" && $(_vp_cloud_processes "$_VP_CLOUD_BINARY") == 0 ]] &&
    _vp_cloud_cms_pids "$status" 0 && _vp_cloud_layout "$status" || return 1
  _vp_cloud_inventory && [[ $_VP_CLOUD_OBJECTS == "$objects" ]] || return 1
  _vp_cloud_vendor cms-uninstall || return 1
  [[ $(_vp_cloud_unit current) == inactive/disabled && $(_vp_cloud_processes "$_VP_CLOUD_BINARY") == 0 ]] &&
    _vp_cloud_layout inactive/disabled && _vp_cloud_cms_pids inactive/disabled 0 || return 1
  _vp_cloud_inventory && [[ $_VP_CLOUD_OBJECTS == "$objects" ]] || return 1
  # 保留原件与快照。只移动核定的单元和独立目录，不递归删除文件。
  _vp_cloud_move "$_VP_CLOUD_UNIT" "$_VP_CLOUD_BACKUP/detached.service" &&
    _vp_cloud_move "$_VP_CLOUD_DIR" "$_VP_CLOUD_BACKUP/detached" && _vp_cloud_ctl daemon-reload
}

_vp_cloud_removed() {
  local dir=$_VP_CLOUD_DIR
  [[ $1 == aliyun && ! -e $dir && ! -L $dir && -x ${dir%/*} && ! -e $_VP_CLOUD_UNIT &&
     ! -L $_VP_CLOUD_UNIT && -x ${_VP_CLOUD_UNIT%/*} && $(_vp_cloud_processes "$_VP_CLOUD_BINARY") == 0 ]] &&
    _vp_cloud_unit absent && _vp_cloud_layout inactive/disabled && _vp_cloud_cms_pids inactive/disabled 0 &&
    _vp_cloud_inventory "$_VP_CLOUD_BACKUP/detached" "$_VP_CLOUD_BACKUP/detached.service" &&
    [[ $_VP_CLOUD_OBJECTS == "$2" ]]
}

# 恢复仅回移原件。遇到新文件、身份不符或未知状态时，保留现场，不强行覆盖或重启。
_vp_cloud_restore() {
  local id=$1 objects=$2 before=$3 dir=$_VP_CLOUD_DIR status attempt
  [[ $id == aliyun ]] && _vp_cloud_owned "${dir%/*}" dir &&
    _vp_cloud_owned "${_VP_CLOUD_UNIT%/*}" dir && _vp_cloud_owned "$_VP_CLOUD_BACKUP" dir || return 1
  # 事务可中断在两次移动之间。每项必须只存在于一个位置，并且两项都仍是原件。
  local source_dir=$dir source_unit=$_VP_CLOUD_UNIT
  if [[ ! -e $dir && ! -L $dir ]]; then
    source_dir="$_VP_CLOUD_BACKUP/detached"
  elif [[ -e $_VP_CLOUD_BACKUP/detached || -L $_VP_CLOUD_BACKUP/detached ]]; then
    return 1
  fi
  if [[ ! -e $_VP_CLOUD_UNIT && ! -L $_VP_CLOUD_UNIT ]]; then
    source_unit="$_VP_CLOUD_BACKUP/detached.service"
  elif [[ -e $_VP_CLOUD_BACKUP/detached.service || -L $_VP_CLOUD_BACKUP/detached.service ]]; then
    return 1
  fi
  _vp_cloud_inventory "$source_dir" "$source_unit" && [[ $_VP_CLOUD_OBJECTS == "$objects" ]] || return 1
  if [[ $source_dir != "$dir" ]]; then _vp_cloud_move "$source_dir" "$dir" || return 1; fi
  if [[ $source_unit != "$_VP_CLOUD_UNIT" ]]; then _vp_cloud_move "$source_unit" "$_VP_CLOUD_UNIT" || return 1; fi
  _vp_cloud_inventory && [[ $_VP_CLOUD_OBJECTS == "$objects" ]] || return 1
  _vp_cloud_ctl daemon-reload || return 1
  status=$(_vp_cloud_unit current) && _vp_cloud_layout "$status" || return 1
  if [[ $before == */enabled && $status == */disabled ]]; then
    _vp_cloud_ctl enable cloudmonitor.service || return 1
    status=$(_vp_cloud_unit current) && _vp_cloud_layout "$status" || return 1
  fi
  [[ ${status#*/} == "${before#*/}" ]] || return 1
  if [[ $before == active/* && $status == inactive/* ]]; then
    [[ $(_vp_cloud_processes "$_VP_CLOUD_BINARY") == 0 ]] && _vp_cloud_cms_pids "$status" 0 &&
      _vp_cloud_inventory && [[ $_VP_CLOUD_OBJECTS == "$objects" ]] || return 1
    _vp_cloud_ctl start cloudmonitor.service || return 1
  fi
  for attempt in 1 2 3; do
    if _vp_cloud_identify "$id" && [[ $_VP_CLOUD_OBJECTS == "$objects" && $_VP_CLOUD_STATUS == "$before" ]]; then return 0; fi
    if (( attempt < 3 )); then sleep 1; fi
  done
  return 1
}

_vp_cloud_done() {
  local id=$1 outcome=$2
  printf '%s\n' "$outcome" > "$_VP_CLOUD_BACKUP/result" || return 1
  rm -- "$_VP_CLOUD_BACKUP/pending" || return 1
  _exec_hist cloud-monitor "$outcome" "$id 备份 $_VP_CLOUD_BACKUP"
}

_vp_cloud_abort() {
  trap - EXIT HUP INT TERM
  if _vp_cloud_restore "$1" "$2" "$3" >>"$_VP_CLOUD_BACKUP/operation.log" 2>&1 &&
     _vp_cloud_done "$1" restored; then
    _exec_print_result '卸载失败，已恢复' '已复核安装文件和原运行状态。本次不进入初始化。' failed_restored
  else
    _exec_hist cloud-monitor unconfirmed "$1 恢复待核对 $_VP_CLOUD_BACKUP"
    _exec_print_result '恢复情况无法确认' "请先检查厂商控制台及私有备份 $_VP_CLOUD_BACKUP，暂不进入初始化。" blocked
  fi
}

# 子 shell 只包围事务，退出时不会覆盖主菜单的信号和锁处理。
_vp_cloud_transaction() (
  umask 077
  local id=$1 expected=$2 before objects
  if ! _vp_cloud_assess "$id" || [[ $_VP_CLOUD_TOKEN != "$expected" ]] ||
     ! _exec_safety_net_gate block; then
    ui_notice '插件或系统状态有变化，已停止，未运行卸载。'
    return 1
  fi
  before=$_VP_CLOUD_STATUS
  objects=$_VP_CLOUD_OBJECTS
  if ! _vp_cloud_backup "$id"; then
    ui_notice '无法建立并核对私有备份，已停止。请检查权限、文件变化和剩余空间。'
    return 1
  fi
  if ! _vp_cloud_assess "$id" || [[ $_VP_CLOUD_TOKEN != "$expected" ]]; then
    ui_notice '备份后检测到变化，已保留备份，未运行卸载。'
    return 1
  fi
  printf '%s\n' "$id" > "$_VP_CLOUD_BACKUP/pending" || return 1
  trap '_vp_cloud_abort "$id" "$objects" "$before"' EXIT
  trap 'exit 1' HUP INT TERM
  if ! _vp_cloud_do_remove "$id" "$objects" >"$_VP_CLOUD_BACKUP/operation.log" 2>&1 ||
     ! _vp_cloud_removed "$id" "$objects"; then exit 1; fi
  # 再读一次，避免把立即重建或未退出的组件报告为已卸载。
  sleep 1
  _vp_cloud_removed "$id" "$objects" || exit 1
  trap - EXIT HUP INT TERM
  if ! _vp_cloud_done "$id" removed; then
    ui_notice '已复核插件已移除，但维护记录未完成。请保留备份，先核对记录。'
    return 1
  fi
  _exec_print_result '已卸载并复核' "$_VP_CLOUD_NAME 的本机安装和运行状态已核对。请在控制台检查告警规则。" success_verified
)

_vp_cloud_maintain() {
  local id=$1 expected rc=0 status='未运行' startup='自启未开' action='使用维护脚本注销自启'
  if ! _vp_cloud_assess "$id"; then
    _vp_cloud_help "$id" "$_VP_CLOUD_REASON"
    return 0
  fi
  expected=$_VP_CLOUD_TOKEN
  ui_title_compact '核对性能插件'
  _exec_print_label_line '组件　' "$_VP_CLOUD_NAME · $_VP_CLOUD_EDITION"
  if [[ $_VP_CLOUD_STATUS == active/* ]]; then
    status='运行中'
    action='使用维护脚本停止插件并注销自启'
  fi
  if [[ $_VP_CLOUD_STATUS == */enabled ]]; then startup='自启已开'; fi
  _exec_print_label_line '状态　' "$status · $startup"
  _exec_print_labeled '本机厂商脚本' "$_VP_CLOUD_CONTROL"
  ui_dim "将$action，把标准服务文件和独立插件目录移入私有备份。" 2
  ui_dim "执行前先备份到 $(state_dir)/cloud-backups/。备份可能含凭据，请勿公开。" 2
  ui_notice '插件指标将中断，相关告警可能失效。平台基础指标仍可能保留。退出后续初始化不会撤销此操作。'
  if ! confirm_danger "确认只卸载 $_VP_CLOUD_NAME 吗？"; then
    ui_dim '已取消卸载，未改动插件。' 2
    return 0
  fi
  state_mutation_lock || return 1
  _vp_cloud_transaction "$id" "$expected" || rc=$?
  state_mutation_unlock
  return "$rc"
}
