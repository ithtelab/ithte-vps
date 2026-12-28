# shellcheck shell=bash
# iThte VPS 主菜单。系统变更、工具分发与恢复仍经原有门禁。
VP_COMPACT=0
_vp_palette() {
  VP_ICE='' VP_BOLD='' VP_FAINT='' VP_GREEN='' VP_WARM='' VP_END=''
  if ui_color_ok; then
    VP_ICE=$'\033[1;38;5;81m'
    VP_BOLD=$'\033[1;97m'
    VP_FAINT=$'\033[38;5;110m'
    VP_GREEN=$'\033[38;5;120m'
    VP_WARM=$'\033[38;5;215m'
    VP_END=$'\033[0m'
  fi
}

_vp_brand() {
  if (( VP_COMPACT == 0 && VP_WIDTH >= 76 )); then
    printf '  %s%s%s  %s%s%s\n' "$VP_ICE" '  ⡠⠔⠒⠒⠢⢄           ' "$VP_END" "$VP_FAINT" "iThte VPS  /  v$VPSDAZI_VERSION" "$VP_END"
    printf '  %s%s%s  %s%s%s  %s%s%s\n' "$VP_ICE" '⢀⣰⡁⡡⠔⢢ ⠈⡆          ' "$VP_END" "$VP_BOLD" '▀▀ ██████ ██     ██        ' "$VP_END" "$VP_ICE" '██  ██ ██▀▀█▄ ▄█▀▀▀▀' "$VP_END"
    printf '  %s%s%s  %s%s%s  %s%s%s\n' "$VP_ICE" '⠉⠉⠉ ⡠⠊ ⡰⠁    ⣀⡠⠤⡲⠁ ' "$VP_END" "$VP_BOLD" '██   ██   ██▀█▄ ▀██▀▀ ▄███▄' "$VP_END" "$VP_ICE" '██  ██ ██▀▀▀   ▀▀▀█▄' "$VP_END"
    printf '  %s%s%s  %s%s%s  %s%s%s\n' "$VP_ICE" '  ⡔⠉ ⡠⢊⡠⠔⠒⠊⠉⠉⣀⠤⠪⠔⢪⠃' "$VP_END" "$VP_BOLD" '██   ██   ██ ██  ▀█▄▄ ▀█▄▄▄' "$VP_END" "$VP_ICE" ' ▀██▀  ██     ▄▄▄▄█▀' "$VP_END"
    printf '  %s%s%s\n' "$VP_ICE" ' ⠸⡀  ⠋⠁   ⠐⠊⣉⡠⠤⢒⠕⠁ ' "$VP_END"
    printf '  %s%s%s  %s%s%s\n' "$VP_ICE" '⠠⠤⠵⠦⠤⠤⠤⠤⠤⠤⠤⠤⠤⠲⠮⠥⠤⠤ ' "$VP_END" "$VP_FAINT" "github.com/ithtelab/ithte-vps" "$VP_END"
  elif (( VP_COMPACT == 0 && VP_WIDTH >= 36 )); then
    printf '%s  ⢀⠴⠒⢦%s      %siThte %sVPS%s\n' "$VP_ICE" "$VP_END" "$VP_BOLD" "$VP_ICE" "$VP_END"
    printf '%s  ⠛⠋⢠⠎ ⣠⠤⠒⡲%s  %s黑天鹅  /  v%s%s\n' "$VP_ICE" "$VP_END" "$VP_FAINT" "$VPSDAZI_VERSION" "$VP_END"
    printf '%s  ⠠⠤⠷⠤⠯⠤⠴⠋%s\n' "$VP_ICE" "$VP_END"
  else
    printf '  %siThte %sVPS%s\n' "$VP_BOLD" "$VP_ICE" "$VP_END"
  fi
}

_vp_section() {
  local n=$((VP_WIDTH-12)) line
  printf -v line '%*s' "$n" ''
  printf '  %s%s%s %s%s%s\n' "$VP_ICE" "$1" "$VP_END" "$VP_FAINT" "${line// /─}" "$VP_END"
}

_vp_cpu_sample() {
  LC_ALL=C awk '$1=="cpu" && NF>=9 {
    total=0
    for (i=2;i<=9;i++) total+=$i
    printf "%.0f %.0f\n", total, $5+$6; exit
  }' /proc/stat 2>/dev/null
}

_vp_cpu_percent() {
  local total0 idle0 total1 idle1 elapsed idle
  read -r total0 idle0 <<< "$1"
  read -r total1 idle1 <<< "$2"
  [[ $total0 =~ ^[0-9]+$ && $total1 =~ ^[0-9]+$ && $idle0 =~ ^[0-9]+$ && $idle1 =~ ^[0-9]+$ ]] || return 1
  elapsed=$((total1-total0))
  idle=$((idle1-idle0))
  (( elapsed>0 && idle>=0 && idle<=elapsed )) || return 1
  echo $(( (100*(elapsed-idle)+elapsed/2)/elapsed ))
}

_vp_meter() {
  local name=$1 percent=$2 detail=$3 color=$VP_ICE width=0 used=0 on='' off='' value='  --'
  if (( VP_WIDTH >= 62 )); then
    width=24
  elif (( VP_WIDTH >= 27 )); then
    width=$((VP_WIDTH-18))
  fi
  if [[ $percent =~ ^[0-9]{1,3}$ ]] && (( 10#$percent <= 100 )); then
    used=$(( (10#$percent*width+50)/100 ))
    printf -v value '%3d%%' "$((10#$percent))"
    if (( 10#$percent >= 90 )); then color=$VP_WARM; fi
  fi
  printf '  %s%s%s  ' "$VP_BOLD" "$name" "$VP_END"
  if (( width>0 )); then
    printf -v on '%*s' "$used" ''
    printf -v off '%*s' "$((width-used))" ''
    printf '%s%s%s%s%s  ' "$color" "${on// /█}" "$VP_FAINT" "${off// /░}" "$VP_END"
  fi
  printf '%s%s%s' "$color" "$value" "$VP_END"
  if (( VP_WIDTH >= 62 )); then printf '   %s' "$detail"; fi
  echo
}

_vp_collect() {
  local first='' last='' days hours secs
  VP_CPU_PCT=unknown VP_UPTIME='' VP_ADDR=''
  detect_collect
  if [[ ${VPSDAZI_TEST_MODE:-} != 1 ]]; then
    # 检测进程退出后再采样，避免把开屏时的系统探测计入 CPU 图表。
    first=$(_vp_cpu_sample)
    sleep 0.2
    last=$(_vp_cpu_sample)
    VP_CPU_PCT=$(_vp_cpu_percent "$first" "$last") || VP_CPU_PCT=unknown
    if read -r secs _ < /proc/uptime && [[ $secs =~ ^[0-9]+[.][0-9]+$ ]]; then
      secs=${secs%.*}
      days=$((secs/86400)); hours=$((secs/3600%24))
      if (( days>0 )); then VP_UPTIME="运行 $days 天 $hours 小时"
      else VP_UPTIME="运行 $hours 小时 $((secs/60%60)) 分"; fi
    fi
    VP_ADDR=$(ip -4 -o addr show scope global 2>/dev/null | awk 'NR==1 {split($4,a,"/"); print a[1]}')
  fi
}

_vp_overview() {
  local host platform brand virt='' ipv6='未知' bbr='未知' state_color=$VP_FAINT
  local cpu='' mem='' disk='' used pct=unknown ipv4='未知'
  [[ -n $VP_ADDR ]] && ipv4='已配置'
  host=${D_HOSTNAME:-unknown}
  [[ $host == unknown || ! $host =~ ^[a-zA-Z0-9._-]+$ ]] && host='本机'
  brand=''
  if [[ ${D_CLOUD_PROVIDER:-unknown} != unknown ]]; then brand="$(detect_cloud_provider_zh)  "; fi
  if [[ ${D_VIRT:-unknown} != unknown ]]; then virt="  ${D_VIRT}"; fi
  platform=$(printf '%s' "${brand}${D_OS_PRETTY:-未知系统}$virt" | LC_ALL=C tr -d '[:cntrl:]')
  _vp_section '主机概览'
  ui_wrap_text "$host${VP_UPTIME:+   $VP_UPTIME}" 2
  ui_wrap_text "$platform" 2
  case "${D_IPV6_GLOBAL:-}" in yes) ipv6='有地址' ;; no) ipv6='无地址' ;; esac
  case "${D_BBR:-unknown}" in bbr) bbr='已开启'; state_color=$VP_GREEN ;; unknown|'') ;; *) bbr='未开启' ;; esac
  if (( VP_WIDTH >= 48 )); then
    printf '  IPv4 %s    IPv6 %s    BBR %s%s%s\n' "$ipv4" "$ipv6" "$state_color" "$bbr" "$VP_END"
  else
    ui_wrap_text "IPv6 $ipv6   BBR $bbr" 2
  fi
  [[ ${D_CPU:-} =~ ^[0-9]{1,6}$ ]] && cpu="$D_CPU 核"
  if [[ ${D_MEM_MB:-} =~ ^[0-9]{1,10}$ && ${D_MEM_AVAIL_MB:-} =~ ^[0-9]{1,10}$ ]] &&
     (( D_MEM_MB>0 && D_MEM_MB>=D_MEM_AVAIL_MB )); then
    used=$((D_MEM_MB-D_MEM_AVAIL_MB))
    pct=$(((used*100+D_MEM_MB/2)/D_MEM_MB))
    mem=$(LC_ALL=C awk -v u="$used" -v t="$D_MEM_MB" 'BEGIN{printf "%.1f / %.1f GiB", u/1024, t/1024}')
  fi
  if [[ ${D_DISK_TOTAL:-} =~ ^[0-9.]{1,9}[KMGTPE]?$ ]]; then disk="总计 $D_DISK_TOTAL"; fi
  _vp_meter 'CPU ' "$VP_CPU_PCT" "$cpu"
  _vp_meter '内存' "$pct" "$mem"
  _vp_meter '磁盘' "${D_DISK_USED_PCT:-unknown}" "$disk"
}

_vp_home() {
  local i right n columns pad
  local -a items=('' 新机初始化 常用脚本 日常运维 网络检测 应用部署 安全管理 备份与恢复 工具箱设置)
  local -a hints=('' '九步配置' '收藏 · 最近' '服务 · 日志' 'IP · 回程' 'Docker · 面板' 'SSH · 防火墙' '数据 · 配置' '显示 · 更新')
  VP_WIDTH=$(ui_width)
  _vp_palette
  _vp_brand
  _vp_overview
  _vp_section '主要菜单'
  if (( VP_WIDTH >= 60 )); then
    columns=$((VP_WIDTH/2))
    for i in 1 3 5 7; do
      right=$((i+1))
      n=$(ui_text_width "[$i] ${items[i]}")
      printf -v pad '%*s' "$((columns-n))" ''
      printf '  %s[%s]%s %s%s %s[%s]%s %s%s\n' "$VP_ICE" "$i" "$VP_BOLD" "${items[i]}" "$pad" "$VP_ICE" "$right" "$VP_BOLD" "${items[right]}" "$VP_END"
    done
  else
    for i in {1..8}; do
      printf '  %s[%s]%s %s%s' "$VP_ICE" "$i" "$VP_BOLD" "${items[i]}" "$VP_END"
      if (( VP_WIDTH >= 36 )); then
        n=$(ui_text_width "  [$i] ${items[i]}${hints[i]}")
        printf -v pad '%*s' "$((VP_WIDTH-n-2))" ''
        printf '%s%s%s%s' "$pad" "$VP_FAINT" "${hints[i]}" "$VP_END"
      fi
      echo
    done
  fi
  ui_rule "$((VP_WIDTH-3))" 2
  if (( VP_WIDTH >= 60 )); then
    printf '  %s[D]%s 主机详情           %s[R]%s 刷新状态           %s[0]%s 退出%s\n' \
      "$VP_ICE" "$VP_FAINT" "$VP_ICE" "$VP_FAINT" "$VP_ICE" "$VP_FAINT" "$VP_END"
  else
    ui_wrap_text '[D] 详情  [R] 刷新  [0] 退出' 2
  fi
}

_vp_detail() {
  ui_clear
  ui_title_compact '主机详情'
  ui_wrap_text "本机 IPv4 地址　${VP_ADDR:-无法确认}" 2
  ui_wrap_text '本机地址不一定是公网出口地址。' 2
  ui_wrap_text "云厂商　$(detect_cloud_provider_zh)" 2
  tool_readonly_overview
  ui_pause
}

_vp_backup_menu() {
  local input
  while true; do
    ui_clear
    ui_title_compact '备份与恢复'
    ui_menu_item 1 '备份与数据迁移工具' '含 Docker 数据卷备份'
    ui_menu_item 2 '查看本机配置备份' '只列出备份'
    ui_menu_item 3 '历史记录与恢复' '恢复配置前逐项确认'
    ui_menu_item 0 '返回首页'
    ui_prompt '请选择：'; IFS= read -r input || return 0
    case "$input" in
      1|01) menu_toolbox_cat 18 '返回备份与恢复' ;;
      2|02) tool_run backup-local || true; ui_pause ;;
      3|03) main history; ui_pause ;;
      0|00) return 0 ;;
      *) ui_notice '请输入 0 到 3。'; ui_pause ;;
    esac
  done
}

_vp_settings() {
  local input
  while true; do
    ui_clear
    ui_title_compact '工具箱设置'
    ui_wrap_text "iThte VPS  v$VPSDAZI_VERSION" 2
    ui_menu_item 1 '切换彩色与纯文本'
    ui_menu_item 2 '切换完整与精简标题'
    ui_menu_item 3 '运行程序自检'
    ui_menu_item 4 '检查更新' '只查看版本'
    if [[ -n $VP_INSTALL_PREFIX ]]; then
      ui_menu_item 5 '更新 iThte VPS' '确认后安装'
      ui_menu_item 6 '回退到上一版' '本地校验'
    fi
    ui_menu_item 0 '返回首页'
    ui_prompt '请选择：'; IFS= read -r input || return 0
    case "$input" in
      1|01)
        if [[ -n ${NO_COLOR+x} ]]; then unset NO_COLOR; else export NO_COLOR=1; fi ;;
      2|02) VP_COMPACT=$((1-VP_COMPACT)) ;;
      3|03) cmd_doctor; ui_pause ;;
      4|04) vp_manage update --check; ui_pause ;;
      5|05|6|06)
        if [[ $input == *5 ]]; then vp_manage update; else vp_manage rollback; fi
        if [[ -n $VP_INSTALL_PREFIX && ! $VPSDAZI_HOME -ef $VP_INSTALL_PREFIX/lib/ithte-vps/current ]]; then
          echo '当前会话已结束，请重新输入 vp。'
          exit 0
        fi
        ui_pause ;;
      0|00) return 0 ;;
      *) ui_notice '请输入菜单中的编号。'; ui_pause ;;
    esac
  done
}

_vp_main_menu() {
  local input
  if [[ ${VPSDAZI_TEST_MODE:-} != 1 && $EUID != 0 ]]; then
    echo '交互菜单需要 root，请先执行 sudo -i。查看工具目录可直接运行 vp toolbox。' >&2
    return 1
  fi
  tool_state_logs_trim || true
  while true; do
    ui_clear
    _vp_collect
    _vp_home
    while true; do
      printf '  %svp%s › 请选择 ' "$VP_ICE" "$VP_END"
      IFS= read -r input || return 0
      case "$input" in
        '') continue ;;
        0|00) return 0 ;;
        1|01) vp_init_menu ;;
        2|02) menu_toolbox ;;
        3|03) vpscmd_menu ;;
        4|04) menu_toolbox_cat 12 '返回首页' ;;
        5|05) menu_toolbox_cat 15 '返回首页' ;;
        6|06) menu_toolbox_cat 14 '返回首页' ;;
        7|07) _vp_backup_menu ;;
        8|08) _vp_settings ;;
        d|D) _vp_detail ;;
        r|R) ;;
        *) ui_notice '输入 1 到 8、D、R 或 0。'; continue ;;
      esac
      break
    done
  done
}

vp_main() {
  case "${1:-}" in
    '') _vp_main_menu ;;
    --version|-V|version) echo "iThte VPS $VPSDAZI_VERSION" ;;
    update|uninstall|rollback) vp_manage "$@" ;;
    --help|-h|help)
      echo "iThte VPS  v$VPSDAZI_VERSION"
      cat <<'EOF'
  vp                        打开主菜单
  vp toolbox                查看精选与完整分类
  vp toolbox 11             查看系统工具
  vp toolbox search 带宽    查找工具
  vp toolbox detail tmux    查看工具说明
  vp run tmux               启动工具，缺少依赖时先确认
  vp cloud                  只读识别云厂商和性能监控插件
  vp check --plan           查看云监控预检和初始化方案
  vp check                  逐步执行新机初始化
  vp commands               日常运维
  vp status                 查看主机状态
  vp history --raw          只看历史
  vp doctor                 程序自检
  vp update --check         只查询独立发行版本
  vp update                 确认后安装新版本
  vp rollback               校验并回退到上一版
  vp uninstall              卸载程序，保留配置与备份
  vp --version              查看版本
EOF
      ;;
    toolbox)
      if [[ $# == 1 && -t 0 && -t 1 && $EUID == 0 ]]; then menu_toolbox
      else main "$@"; fi ;;
    cloud|check|commands|run|doctor|history|status|wizard|diagnose|ports|report) main "$@" ;;
    *) echo '未识别的命令。运行 vp --help 查看用法。' >&2; return 2 ;;
  esac
}
