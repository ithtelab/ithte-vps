# shellcheck shell=bash
# 初始化之前的本机预检。平台识别、文件证据和能否维护分开判断。
# 目录来自固定清单，禁止从环境、配置或用户输入拼接组件路径。
_VP_CLOUD_FOUND=()
declare -A _VP_CLOUD_STATE=()
_VP_CLOUD_BLOCK=''
_VP_CLOUD_BASE=''

_vp_cloud_item() {
  case "$1" in
    aliyun)
      _VP_CLOUD_NAME='阿里云 CloudMonitor'
      _VP_CLOUD_DIR=/usr/local/cloudmonitor
      _VP_CLOUD_FILES=(cloudmonitorCtl.sh bin/argusagent)
      _VP_CLOUD_GUIDE='https://help.aliyun.com/zh/cms/cloudmonitor-1-0/user-guide/install-and-uninstall-the-cloudmonitor-agent-for-cpp/'
      ;;
    tencent)
      _VP_CLOUD_NAME='腾讯云 BaradAgent'
      _VP_CLOUD_DIR=/usr/local/qcloud/monitor/barad
      _VP_CLOUD_FILES=(admin/uninstall.sh admin/stop.sh admin/trystart.sh bin/barad_agent)
      _VP_CLOUD_GUIDE='https://cloud.tencent.com/document/product/248/53584'
      ;;
    digitalocean)
      _VP_CLOUD_NAME='DigitalOcean do-agent'
      _VP_CLOUD_DIR=/opt/digitalocean/bin
      _VP_CLOUD_FILES=(do-agent)
      _VP_CLOUD_GUIDE='https://docs.digitalocean.com/products/insights/how-to/uninstall-metrics-agent/'
      ;;
    ces|telescope)
      _VP_CLOUD_NAME='华为云 CES 扩展'
      _VP_CLOUD_DIR=/usr/local/uniagent/extension/install/telescope
      if [[ $1 == telescope ]]; then
        _VP_CLOUD_NAME='华为云 CES 旧版'
        _VP_CLOUD_DIR=/usr/local/telescope
      fi
      _VP_CLOUD_FILES=(bin/telescope)
      _VP_CLOUD_GUIDE='https://support.huaweicloud.com/usermanual-ces/ces_01_0035.html'
      ;;
    *) return 1 ;;
  esac
}

# 先逐层查看目录，避免穿过链接探测另一个目录。1 表示缺失，2 表示不可判断。
_vp_cloud_path() {
  local path=$_VP_CLOUD_BASE part
  local -a parts
  IFS=/ read -ra parts <<< "$1"
  for part in "${parts[@]}"; do
    [[ -n $part ]] || continue
    [[ -d $path/ && -x $path/ ]] || return 2
    path="$path/$part"
    [[ ! -L $path ]] || return 2
    [[ -e $path ]] || return 1
  done
  if [[ $2 == dir ]]; then
    [[ -d $path && -x $path && -r $path ]] || return 2
  else
    [[ -f $path && -r $path && -s $path ]] || return 2
  fi
}

# do-agent 与网页控制台共用上级目录。仅凭目录、脚本或残留文件不足以断定安装。
_vp_cloud_do_probe() {
  local program="$_VP_CLOUD_DIR/do-agent" unit=/etc/systemd/system/do-agent.service
  local adm="$_VP_CLOUD_BASE/var/lib/dpkg" a=0 b=0 status paths
  _vp_cloud_path "$program" file || a=$?
  _vp_cloud_path "$unit" file || b=$?
  if (( a == 1 && b == 1 )); then _VP_CLOUD_OBS=absent; return 0; fi
  (( a == 0 && b == 0 )) || return 0
  _vp_cloud_path /var/lib/dpkg/status file && _vp_cloud_path /var/lib/dpkg/info/do-agent.list file || return 0
  status=$(LC_ALL=C dpkg-query --admindir="$adm" -W -f='${Status}' do-agent 2>/dev/null) || return 0
  [[ $status == 'install ok installed' || $status == 'hold ok installed' ]] || return 0
  paths=$(LC_ALL=C dpkg-query --admindir="$adm" -L do-agent 2>/dev/null) || return 0
  if grep -Fxq -- "$program" <<< "$paths" && grep -Fxq -- "$unit" <<< "$paths"; then
    _VP_CLOUD_OBS=present
  fi
}

_vp_cloud_probe() {
  local id=$1 marker rc
  _vp_cloud_item "$id" || return 1
  _VP_CLOUD_OBS=uncertain
  if [[ $id == digitalocean ]]; then _vp_cloud_do_probe; return; fi
  if _vp_cloud_path "$_VP_CLOUD_DIR" dir; then
    if [[ $id == aliyun ]] && _vp_cloud_path "$_VP_CLOUD_DIR/wrapper/bin/cloudmonitor.sh" file; then
      _VP_CLOUD_OBS=legacy
      return 0
    fi
    for marker in "${_VP_CLOUD_FILES[@]}"; do
      if ! _vp_cloud_path "$_VP_CLOUD_DIR/$marker" file; then
        # 腾讯云的维护入口固定，主程序可能位于其他位置。不能据此断言已安装。
        if [[ $id == tencent && $marker == bin/barad_agent ]]; then _VP_CLOUD_OBS=maintenance; fi
        return 0
      fi
    done
    _VP_CLOUD_OBS=present
  else
    rc=$?
    [[ $rc != 1 ]] || _VP_CLOUD_OBS=absent
  fi
  return 0
}

_vp_cloud_local_provider() {
  if [[ ${VPSDAZI_TEST_MODE:-} != 1 ]]; then detect_virtualization; fi
  detect_cloud_provider >/dev/null
}

_vp_cloud_collect() {
  local id progress
  _VP_CLOUD_FOUND=()
  _VP_CLOUD_STATE=()
  _VP_CLOUD_BLOCK=''
  _VP_CLOUD_BASE=''
  if [[ ${VPSDAZI_TEST_MODE:-} == 1 ]]; then
    # 夹具缺少文件树也不能转去查宿主机。
    if ! exec_test_mode || [[ ! -d $VPSDAZI_SYSROOT || $(readlink -e -- "$VPSDAZI_SYSROOT") != "$VPSDAZI_SYSROOT" ]]; then
      _VP_CLOUD_BLOCK='测试环境没有可核对的独立文件树。'
      return 0
    fi
    _VP_CLOUD_BASE=$VPSDAZI_SYSROOT
  fi
  for id in aliyun tencent ces telescope digitalocean; do
    _vp_cloud_probe "$id" || return 1
    [[ $_VP_CLOUD_OBS != absent ]] || continue
    _VP_CLOUD_FOUND+=("$id")
    _VP_CLOUD_STATE[$id]=$_VP_CLOUD_OBS
  done
  progress=$(oneclick_progress_path) || return 1
  if _vp_cloud_unresolved; then
    _VP_CLOUD_BLOCK='插件维护有待核对的恢复任务，九步方案仅可预览。请运行 vp doctor。'
  elif [[ -e $progress || -L $progress ]]; then
    _VP_CLOUD_BLOCK='已有初始化进度，先完成或处理上次的任务。本次仅查看。'
  elif _vp_cloud_pending; then
    _VP_CLOUD_BLOCK='有待核对的恢复任务，本次仅查看。可运行 vp doctor 检查。'
  fi
}

_vp_cloud_unresolved() {
  local state
  state=$(state_dir) || return 0
  vp_cloud_needs_review "$state"
}

_vp_cloud_pending() {
  local state path
  state=$(state_dir) || return 0
  for path in "$state"/ssh-restore*.state "$state"/ufw-*.state; do
    [[ ! -e $path && ! -L $path ]] || return 0
  done
  return 1
}

_vp_cloud_summary() {
  local id label
  ui_title_compact "${1:-新机初始化 · 云监控预检}"
  _exec_print_label_line '云厂商　' "$(detect_cloud_provider_zh)" 2
  if (( ${#_VP_CLOUD_FOUND[@]} )); then
    for id in "${_VP_CLOUD_FOUND[@]}"; do
      _vp_cloud_item "$id" || return 1
      case ${_VP_CLOUD_STATE[$id]} in
        legacy) label='已检测到旧版 · 仅查看' ;;
        maintenance) label='发现维护文件 · 安装状态无法确认' ;;
        present) label=已检测到
          if ! _vp_cloud_candidate "$id"; then label+=' · 仅查看'; fi ;;
        *) label='无法确认 · 文件不全或路径不可核对' ;;
      esac
      ui_wrap_text "$_VP_CLOUD_NAME · $label" 2
    done
    ui_dim '移除插件可能导致性能图表缺数、相关告警失效。平台仍可提供部分基础指标。' 2
  elif [[ ${VPSDAZI_TEST_MODE:-} == 1 && -z $_VP_CLOUD_BASE ]]; then
    ui_dim '性能插件 · 无法确认' 2
  else
    ui_wrap_text '性能插件 · 在检查范围内未检测到' 2
  fi
  ui_dim '检查范围　阿里云、腾讯云、华为云、DigitalOcean 的常见性能插件' 2
  if [[ -n $_VP_CLOUD_BLOCK ]]; then ui_notice "$_VP_CLOUD_BLOCK"; fi
}

_vp_cloud_details() {
  local id
  _exec_print_labeled '识别依据' "${D_CLOUD_EVIDENCE:-本地硬件标识与 cloud-init 记录}。插件按本机文件单独识别，不据此推断厂商或上报状态。"
  for id in "${_VP_CLOUD_FOUND[@]}"; do
    _vp_cloud_item "$id" || return 1
    if [[ $id == digitalocean ]]; then
      _exec_print_labeled "$_VP_CLOUD_NAME" "$_VP_CLOUD_DIR/do-agent"
    else
      _exec_print_labeled "$_VP_CLOUD_NAME" "$_VP_CLOUD_DIR"
    fi
  done
  ui_dim '预检只读，不查询云端。不处理云助手、主机安全、共享管理组件或 cloud-init。' 2
  if [[ ${_VP_CLOUD_STATE[aliyun]:-} == present ]]; then
    ui_dim '工具箱内卸载会单独备份。退出九步初始化或执行 vp rollback 不会恢复插件。' 2
  fi
}

vp_cloud_preview() {
  [[ ${1:-} == collected ]] || _vp_cloud_local_provider || return 1
  _vp_cloud_collect || return 1
  _vp_cloud_summary
  if [[ ${1:-} != collected ]]; then
    _vp_cloud_details
    if (( ${#_VP_CLOUD_FOUND[@]} )) && [[ -z $_VP_CLOUD_BLOCK ]]; then
      ui_dim '运行 vp check 进入预检，选择单个组件核对维护方式。' 2
    fi
  fi
}

_vp_cloud_installed() {
  [[ ${VPSDAZI_TEST_MODE:-} != 1 && ${VP_INSTALL_PREFIX:-} == /usr/local &&
     -L /usr/local/lib/ithte-vps/current && $VPSDAZI_HOME -ef /usr/local/lib/ithte-vps/current ]]
}

_vp_cloud_candidate() {
  [[ -z $_VP_CLOUD_BLOCK && $1 == aliyun &&
     ${D_CLOUD_PROVIDER:-unknown} == "$1" && ${_VP_CLOUD_STATE[$1]:-} == present ]] && _vp_cloud_installed
}

_vp_cloud_help() {
  local id=$1
  _vp_cloud_item "$id" || return 1
  if [[ -n ${2:-} ]]; then ui_notice "$2"; fi
  case "$id" in
    tencent) ui_dim '请先核对所用指标。按腾讯云官方卸载指引只处理 BaradAgent，保留其他管理组件。' 2 ;;
    digitalocean) ui_dim '官方卸载指引仅针对 do-agent。移除后请确认增强指标和相关告警的影响。' 2 ;;
    ces|telescope) ui_dim 'CES 新旧版的管理方式不同。请按华为云指引维护单项插件，保留共享宿主。' 2 ;;
    *) ui_dim '请先在厂商控制台核对安装来源及所用指标。不要删除整套云管理目录。' 2 ;;
  esac
  ui_dim '官方说明（可复制下方网址）' 2
  ui_command_box "$_VP_CLOUD_GUIDE"
  ui_dim '按官方指引处理后可在这里复查，也可以稍后运行 vp cloud。' 2
}

# 本页不使用九步 slot。每次只允许明确选择一个对象再单独确认。
vp_cloud_preflight() {
  local id action
  local -a labels
  if [[ ! -t 0 || ! -t 1 ]]; then
    ui_plan_preview
    echo '没有交互终端：只打印方案，不执行任何写入。'
    if (( EUID != 0 )); then echo '执行修改请先运行 sudo -i。'; fi
    return 1
  fi
  if (( EUID != 0 )) && [[ ${VPSDAZI_TEST_MODE:-} != 1 ]]; then
    echo '新机初始化需要 root，请先执行 sudo -i。只读预检可用 vp cloud。'
    return 1
  fi
  _vp_cloud_local_provider || return 1
  _vp_cloud_collect || return 1
  labels=('保留现状，继续查看九步方案')
  if [[ -z $_VP_CLOUD_BLOCK ]]; then
    for id in "${_VP_CLOUD_FOUND[@]}"; do
      _vp_cloud_item "$id" || return 1
      if _vp_cloud_candidate "$id"; then
        action='核对卸载条件'
      else
        action='查看官方维护说明'
      fi
      labels+=("$action · $_VP_CLOUD_NAME")
    done
  fi
  _exec_choose cloud '' 0 "${labels[@]}"
  case $_EXEC_CHOICE in
    0) return 2 ;;
    1) if _vp_cloud_unresolved; then ui_plan_preview; return 1; fi
       return 0 ;;
  esac
  id=${_VP_CLOUD_FOUND[_EXEC_CHOICE-2]}
  _vp_cloud_item "$id" || return 1
  if _vp_cloud_candidate "$id"; then
    _vp_cloud_maintain "$id" || return $?
  else
    case $id in
      aliyun) _vp_cloud_help "$id" '此项只供查看。工具箱内卸载需要当前标准安装版、匹配的云厂商和完整组件。' ;;
      *) _vp_cloud_help "$id" '此项提供官方指引，工具箱不会执行卸载。' ;;
    esac
  fi
  _exec_choose cloud-next '' 0 '继续查看九步方案' '重新检测本机组件'
  if [[ $_EXEC_CHOICE == 2 ]]; then
    _vp_cloud_local_provider && _vp_cloud_collect || return 1
    _vp_cloud_summary '本机复查 · 云监控预检'
    if [[ -z ${_VP_CLOUD_STATE[$id]:-} ]]; then
      _vp_cloud_item "$id" || return 1
      ui_dim "$_VP_CLOUD_NAME 的标准文件未检出。请在控制台核对指标和告警。" 2
    fi
    _exec_choose cloud-next '' 0 '继续查看九步方案'
  fi
  [[ $_EXEC_CHOICE == 1 ]] || return 2
  if _vp_cloud_unresolved; then ui_plan_preview; return 1; fi
  return 0
}
