#!/usr/bin/env bash
# 安装包身份检查、用户确认及事务复核。所有组件均为合成数据。
# 只在 mktemp 目录中测试，不使用真实服务、厂商程序或软件包。
set -euo pipefail
cd "$(dirname "$0")/.."
VPSDAZI_HOME=$PWD
export VPSDAZI_HOME VPSDAZI_TEST_MODE=1
cloud_test=$(mktemp -d)
trap 'rm -rf -- "$cloud_test"' EXIT
export VPSDAZI_STATE_DIR="$cloud_test/state" VPSDAZI_SYSROOT="$cloud_test/root"
mkdir -p "$VPSDAZI_SYSROOT"
# shellcheck source=core/cloud.sh
. "$VPSDAZI_HOME/core/cloud.sh"
# shellcheck source=core/cloud-maintenance.sh
. "$VPSDAZI_HOME/core/cloud-maintenance.sh"
use_cloud_sandbox() {
  # 只替换依赖真实主机的入口。指纹、文件身份、备份、单元属性解析和事务使用正式代码。
  ui_notice() { echo "$1"; }
  ui_dim() { echo "$1"; }
  ui_title_compact() { echo "$1"; }
  _exec_print_result() { echo "$1 $2"; }
  _exec_print_label_line() { echo "$1$2"; }
  _exec_print_labeled() { echo "$1 $2"; }
  _exec_hist() { echo "$*" >> "$sandbox/records"; }
  _exec_safety_net_gate() { [[ $1 == block && $scenario != pending ]]; }
  state_dir() { echo "$sandbox/state"; }
  _state_lock_path_safe() { [[ ! -L $1 ]]; }
  confirm_danger() { [[ $scenario != cancelled ]]; }
  state_mutation_lock() {
    touch "$sandbox/lock"
    if [[ $scenario == replaced ]]; then
      cp -p "$sandbox/plugin/cloudmonitorCtl.sh" "$sandbox/replacement"
      mv "$sandbox/replacement" "$sandbox/plugin/cloudmonitorCtl.sh"
    fi
    [[ $scenario != busy ]]
  }
  state_mutation_unlock() { touch "$sandbox/unlock"; }
  _vp_cloud_owned() {
    [[ $1 == "$sandbox" || $1 == "$sandbox"/* ]] && [[ ! -L $1 && -e $1 ]]
  }
  _vp_cloud_tree_ok() {
    [[ $1 == "$sandbox"/* && -d $1 && ! -L $1 && -z $(find "$1" -type l -print -quit) ]]
  }
  _vp_cloud_layout() { [[ $scenario != conflicting || ! -e $sandbox/lock ]]; }
  _vp_cloud_service_file() { _VP_CLOUD_UNIT="$sandbox/service/cloudmonitor.service"; }
  _vp_cloud_assess() {
    [[ $1 == aliyun ]] || return 1
    _VP_CLOUD_NAME=CloudMonitor
    _VP_CLOUD_DIR="$sandbox/plugin"
    if [[ $scenario == after-backup && -d "$sandbox/state/cloud-backups" ]]; then
      printf 'new configuration\n' > "$sandbox/plugin/local_data/conf/moduleTask.json"
    fi
    _vp_cloud_identify "$1"
  }
  _vp_cloud_processes() {
    if [[ $scenario == ambiguous && -e $sandbox/stopped ]]; then return 1; fi
    if [[ -e $sandbox/running ]]; then echo 2; else echo 0; fi
  }
  _vp_cloud_cms_pids() {
    _VP_CLOUD_PIDS=''
    if [[ $1 == active/* ]]; then
      [[ $2 == 2 ]] || return 1
      _VP_CLOUD_PIDS=/20/21
      if [[ $scenario == changed-pids && -e $sandbox/lock ]]; then _VP_CLOUD_PIDS=/22/23; fi
      if [[ -e $sandbox/restarted ]]; then _VP_CLOUD_PIDS=/50/51; fi
      return 0
    fi
    [[ $2 == 0 && ! -e $sandbox/running ]]
  }
  _vp_cloud_ctl() {
    local enabled=disabled active=inactive fragment='' loaded=not-found
    [[ $sandbox == "$cloud_test/"* && $_VP_CLOUD_UNIT == "$sandbox/service/cloudmonitor.service" ]] || return 1
    case $1 in
      show)
        if [[ -e $sandbox/running ]]; then active=active; fi
        if [[ -e $_VP_CLOUD_UNIT ]]; then
          loaded=loaded
          fragment=$_VP_CLOUD_UNIT
          if [[ -e $sandbox/enabled ]]; then enabled=enabled; fi
        else
          enabled=''
          if [[ $scenario == ghost ]]; then active=active; fi
          if [[ $scenario == incomplete ]]; then printf 'LoadState=not-found\nActiveState=inactive\n'; return 0; fi
        fi
        printf 'LoadState=%s\nActiveState=%s\nFragmentPath=%s\nUnitFileState=%s\n' \
          "$loaded" "$active" "$fragment" "$enabled"
        printf 'DropInPaths=\nNeedDaemonReload=no\nRequiredBy=\nBoundBy=\nConsistsOf=\nPropagatesStopTo=\n' ;;
      daemon-reload)
        if [[ ! -e $_VP_CLOUD_UNIT ]]; then
          case "$scenario" in
            interrupt) return 1 ;;
            signal) kill -TERM "$BASHPID"; return 1 ;;
            competing) mkdir "$sandbox/plugin"; echo preserve > "$sandbox/plugin/other"; return 1 ;;
            detached-link) mv "$_VP_CLOUD_BACKUP/detached" "$sandbox/outside"
              ln -s "$sandbox/elsewhere" "$_VP_CLOUD_BACKUP/detached"; return 1 ;;
            detached-unit) mv "$_VP_CLOUD_BACKUP/detached.service" "$sandbox/outside.service"
              cp "$_VP_CLOUD_BACKUP/unit" "$_VP_CLOUD_BACKUP/detached.service"; return 1 ;;
            recreate) cp "$_VP_CLOUD_BACKUP/unit" "$_VP_CLOUD_UNIT"; return 1 ;;
          esac
        fi
        return 0 ;;
      start) [[ $2 == cloudmonitor.service ]] || return 1
        touch "$sandbox/restarted"
        if [[ $scenario != failed-recovery ]]; then touch "$sandbox/running"; fi ;;
      enable) [[ $2 == cloudmonitor.service ]] || return 1
        touch "$sandbox/enabled" ;;
      *) return 1 ;;
    esac
  }
  _vp_cloud_vendor() {
    [[ $_VP_CLOUD_DIR == "$sandbox/plugin" && $sandbox == "$cloud_test/"* ]] || return 1
    printf '%s\n' "$1" >> "$sandbox/calls"
    case "$1" in
      cms-stop)
        [[ $scenario != false-success ]] || return 0
        rm "$sandbox/running"
        touch "$sandbox/stopped"
        if [[ $scenario == lost-config ]]; then rm "$sandbox/plugin/local_data/conf/receiveTask.json"; fi
        if [[ $scenario == swapped ]]; then
          mv "$sandbox/plugin" "$sandbox/outside"
          ln -s "$sandbox/elsewhere" "$sandbox/plugin"
          return 1
        fi ;;
      cms-uninstall)
        if [[ $scenario == still-enabled ]]; then return 0; fi
        if [[ -e $sandbox/enabled ]]; then rm "$sandbox/enabled"; fi
        [[ $scenario != failed-recovery && $scenario != unregister-failed ]] ;;
      *) return 1 ;;
    esac
  }
}
fail() { printf '失败 %s\n' "$*" >&2; exit 1; }
for needed in _vp_cloud_assess _vp_cloud_transaction _vp_cloud_tree_ok _vp_cloud_do_remove; do
  declare -F "$needed" >/dev/null || fail "缺少维护函数 $needed"
done

awk -F '\t' '
  /^#/ {next}
  {
    if(NF!=6 || $1!~/^[.0-9]+$/ || $2!~/^linux-(amd64|arm64)$/ || seen[$1,$2]++) bad=1
    for(i=3;i<=5;i++) if(length($i)!=64 || $i~/[^0-9a-f]/) bad=1
    arch=($2=="linux-amd64"?"linux64":"arm64")
    if($6!="https://cms-download.aliyun.com/Argus/" $1 "/cloudmonitor_" arch ".tar.gz") bad=1
    n++
  }
  END {exit (bad || n!=6)}
' catalog/cloudmonitor.tsv || fail '安装包指纹清单损坏'
if _vp_cloud_item '../../tmp'; then fail '非法标识'; fi
if _vp_cloud_candidate telescope; then fail '共享插件允许直接卸载'; fi

# 入口及底层均禁止从测试环境触及真实系统。
if _vp_cloud_assess aliyun; then fail '测试模式被判断为生产环境'; fi
if _vp_cloud_assess tencent; then fail '测试模式被判断为生产环境'; fi
[[ ! -e $VPSDAZI_STATE_DIR ]] || fail '评估阶段创建了状态'

# PID 集合必须与两个文件都相符，不能仅数数量。
_vp_cloud_pid_pair '43 35' 35 43 || fail '进程顺序影响了身份判断'
for pair in '35 35' '1 43' '35 140' '35 43 70' '35' '35 43x' ''; do
  if _vp_cloud_pid_pair "$pair" 35 43; then fail '进程集合不匹配'; fi
done

# 同一块设备也可能有多个挂载 ID。不能让 mv 退化为跨挂载复制。
(
  findmnt() {
    case ${!#} in
      /same/*) echo 46 ;;
      /other) echo 47 ;;
      /incomplete) echo '46 47' ;;
      *) return 1 ;;
    esac
  }
  _vp_cloud_same_mount /same/a /same/b || fail '同一挂载被拒绝'
  for item in /other /incomplete /missing; do
    if _vp_cloud_same_mount /same/a "$item"; then fail '挂载 ID 不同或未知仍允许移动'; fi
  done
)

# systemd 的字段缺失、其他单元、drop-in 和待重载状态都不能当作可维护的默认服务。
(
  _VP_CLOUD_UNIT=/etc/systemd/system/cloudmonitor.service
  _vp_cloud_ctl() { printf '%s\n' "$unit_fields"; }
  active_fields=$(printf 'LoadState=loaded\nActiveState=active\nUnitFileState=enabled\nFragmentPath=%s\nDropInPaths=\nNeedDaemonReload=no' "$_VP_CLOUD_UNIT")
  extra_fields=$'\nRequiredBy=\nBoundBy=\nConsistsOf=\nPropagatesStopTo='
  active_fields+=$extra_fields
  unit_fields=$active_fields
  [[ $(_vp_cloud_unit current) == active/enabled ]] || fail '没有识别正常服务'
  for unit_fields in "${active_fields/no/yes}" "${active_fields/DropInPaths=/DropInPaths=other.conf}" \
      "${active_fields/cloudmonitor.service/other.service}" 'ActiveState=active' ''; do
    if _vp_cloud_unit current >/dev/null; then fail '未经核对的单元'; fi
    if _vp_cloud_unit absent; then fail '不完整单元被当作不存在'; fi
  done
  unit_fields=$'LoadState=not-found\nActiveState=inactive\nUnitFileState=\nFragmentPath=\nDropInPaths=\nNeedDaemonReload=no'
  unit_fields+=$extra_fields
  _vp_cloud_unit absent || fail '未正确核对已移除状态'
  absent_fields=$unit_fields
  for unit_fields in $'LoadState=not-found\nActiveState=inactive' \
      "${absent_fields/Reload=no/Reload=yes}" "${absent_fields/DropInPaths=/DropInPaths}" \
      "${absent_fields/BoundBy=/BoundBy=other.service}" "${absent_fields/DropInPaths=/DropInPaths=other}" "$absent_fields"$'\nLoadState=not-found'; do
    if _vp_cloud_unit absent; then fail '未知状态、待重载或重复字段被视为已移除'; fi
  done
)
# 核对真实的文件类型和边界，不在系统路径创建夹具。
(
  root="$cloud_test/objects"
  mkdir -m 700 "$root"
  mkdir -m 775 "$root/shared"
  mkdir -m 700 "$root/shared/nested"
  if _vp_cloud_owned "$root/shared/nested" dir; then fail '共享可写上级路径'; fi
  rmdir "$root/shared/nested" "$root/shared"
  if (( EUID == 0 )); then
    _vp_cloud_owned() { [[ $1 == "$root" ]]; }
    touch "$root/cloudmonitorCtl.sh"
    chmod 755 "$root/cloudmonitorCtl.sh"
    _vp_cloud_tree_ok "$root" || fail '普通文件'
    ln -s "$root" "$root/link"
    if _vp_cloud_tree_ok "$root"; then fail '软链接'; fi
    rm "$root/link"
    ln "$root/cloudmonitorCtl.sh" "$root/cloudmonitor.usr"
    if _vp_cloud_tree_ok "$root"; then fail '硬链接'; fi
    rm "$root/cloudmonitor.usr"
    chmod 775 "$root/cloudmonitorCtl.sh"
    if _vp_cloud_tree_ok "$root"; then fail '组可写脚本'; fi
    chmod 755 "$root/cloudmonitorCtl.sh"
    touch "$root/private.conf"
    if _vp_cloud_tree_ok "$root"; then fail '额外文件可能被一起带走'; fi
    rm "$root/private.conf"
    mkdir -p "$root/local_data/logs"
    touch "$root/local_data/logs/argusagent.log.1" "$root/agent.status"
    chmod 666 "$root/agent.status"
    _vp_cloud_tree_ok "$root" || fail '日志和不可执行的运行状态'
    chmod 777 "$root/agent.status"
    if _vp_cloud_tree_ok "$root"; then fail '运行文件可执行'; fi
    chmod 666 "$root/agent.status"
    mkfifo "$root/pipe"
    if _vp_cloud_tree_ok "$root"; then fail '特殊文件'; fi
  fi
)

use_cloud_sandbox

for scenario in cancelled busy pending replaced changed-pids conflicting after-backup backup-link \
    false-success still-enabled interrupt signal unregister-failed failed-recovery ghost incomplete \
    ambiguous swapped lost-config detached-link competing recreate detached-unit success inactive; do
  sandbox="$cloud_test/$scenario"
  mkdir -p "$sandbox"/{state,service,plugin/bin,plugin/local_data/conf,elsewhere,repo/catalog}
  VPSDAZI_HOME="$sandbox/repo"
  D_ARCH=x86_64
  for marker in "${_VP_CLOUD_FILES_FIXED[@]}"; do echo "$marker" > "$sandbox/plugin/$marker"; done
  echo synthetic > "$sandbox/service/cloudmonitor.service"
  echo keep > "$sandbox/elsewhere/config"
  chmod 755 "$sandbox/plugin/cloudmonitorCtl.sh" "$sandbox/plugin/bin/argusagent"
  if [[ $scenario != inactive ]]; then touch "$sandbox/running" "$sandbox/enabled"; fi
  : > "$sandbox/calls"
  printf '1.2.3\tlinux-amd64\t%s\t%s\t%064d\thttps://cms-download.aliyun.com/Argus/1.2.3/cloudmonitor_linux64.tar.gz\n' \
    b97ec1e494ebda4a8a8f68525033aef360a12e12fccd0b9e06b9f1a1549e362e \
    18c4f85a180cf29ddc1f8e3a3143ff54d643d1c306dbe610f4f70482632071d4 0 \
    > "$VPSDAZI_HOME/catalog/cloudmonitor.tsv"
  if [[ $scenario == backup-link ]]; then ln -s "$sandbox/elsewhere" "$sandbox/state/cloud-backups"; fi
  rc=0
  _vp_cloud_maintain aliyun > "$sandbox/output" 2>&1 || rc=$?
  [[ $(cat "$sandbox/elsewhere/config") == keep ]] || fail "$scenario 写穿链接"
  case "$scenario" in
    cancelled)
      [[ $rc == 0 && ! -e $sandbox/lock && ! -d $sandbox/state/cloud-backups && ! -s $sandbox/calls ]] ||
        fail '取消仍执行'
      continue ;;
    busy)
      [[ $rc == 1 && -e $sandbox/lock && ! -e $sandbox/unlock && ! -s $sandbox/calls ]] || fail '锁占用没有拒绝'
      continue ;;
    pending|replaced|changed-pids|conflicting|after-backup|backup-link)
      [[ $rc != 0 && ! -s $sandbox/calls && -e $sandbox/unlock && -e $sandbox/running ]] ||
        { cat "$sandbox/output"; fail "$scenario 未拦截"; }
      continue ;;
  esac
  points=("$sandbox/state/cloud-backups/"*)
  [[ ${#points[@]} == 1 && -d ${points[0]} && -e $sandbox/unlock ]] || { cat "$sandbox/output"; fail "$scenario 缺少备份"; }
  backup=${points[0]}
  [[ $(stat -c %a "$backup") == 700 && $(stat -c %a "$backup/before") == 600 &&
     $(cat "$backup/plugin/local_data/conf/moduleTask.json") == local_data/conf/moduleTask.json &&
     $(cat "$backup/unit") == synthetic ]] || fail "$scenario 备份权限或内容"
  if [[ $scenario == inactive ]]; then
    grep -q '未运行.*自启未开' "$sandbox/output" || fail '未说明未运行和自启状态'
    [[ $(cat "$sandbox/calls") == cms-uninstall ]] || fail '未运行的服务被重复停止'
  else
    grep -q '运行中.*自启已开' "$sandbox/output" || fail '未说明运行及自启状态'
    grep -qx cms-stop "$sandbox/calls" || { cat "$sandbox/output"; fail "$scenario 未调用隔离适配"; }
  fi
  case $scenario in
    success|inactive)
      [[ $rc == 0 && ! -e $sandbox/plugin && ! -e $sandbox/service/cloudmonitor.service &&
         ! -e $sandbox/running && ! -e $backup/pending && $(cat "$backup/result") == removed &&
         -f $backup/detached.service && -f $backup/detached/cloudmonitorCtl.sh ]] ||
        { cat "$sandbox/output"; fail "$scenario 未复核"; } ;;
    failed-recovery|swapped|ambiguous|lost-config|detached-link|competing|recreate|detached-unit)
      [[ $rc != 0 && -e $backup/pending && ! -e $backup/result ]] ||
        { cat "$sandbox/output"; fail "$scenario 未保留待复核标志"; }
      if [[ $scenario != failed-recovery && -e $sandbox/restarted ]]; then fail "$scenario 误重启"; fi
      case $scenario in
        competing)
          [[ $(cat "$sandbox/plugin/other") == preserve && ! -e $sandbox/service/cloudmonitor.service &&
             -f $backup/detached.service ]] || fail '目录已被其他程序占用时不应单独回移服务' ;;
        recreate|detached-unit)
          [[ ! -e $sandbox/plugin && -d $backup/detached && -f $backup/detached.service ]] ||
            fail '服务被替换时不应回移任一原件' ;;
      esac ;;
    *)
      [[ $rc != 0 && ! -e $backup/pending && $(cat "$backup/result") == restored &&
         -e $sandbox/running && -e $sandbox/enabled && $(cat "$sandbox/service/cloudmonitor.service") == synthetic ]] ||
        { cat "$sandbox/output"; fail "$scenario 恢复失败"; } ;;
  esac
done
echo 'ok - 云监控维护的权限、确认、加锁、指纹、备份、复检和异常恢复（模拟插件）'
