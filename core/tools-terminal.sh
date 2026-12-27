# shellcheck shell=bash
# 只接受菜单选择，终端参数来自已核对的会话、网卡或日志清单。
_terminal_index() {
  case "$1" in ''|0|00) return 2 ;; esac
  if [[ $1 =~ ^[0-9]{1,4}$ ]] && (( 10#$1 >= 1 && 10#$1 <= $2 )); then
    printf '%d\n' "$((10#$1 - 1))"
  else
    echo '编号无效，未运行。' >&2
    return 2
  fi
}

_terminal_tmux() {
  if [[ -n ${TMUX:-} || -n ${TMUX_PANE:-} ]]; then
    ui_wrap_text '已经在 tmux 中。按 Ctrl+b 再按 s 切换会话，或按 Ctrl+b 再按 d 暂离。' 2
    return 2
  fi
  tool_require_commands tmux || return $?
  local listing sid clients label input index name
  local -a sessions=('')
  if ! listing=$(LC_ALL=C.UTF-8 tmux list-sessions -F '#{session_id} #{session_attached} #{session_name}' 2>&1); then
    case "$listing" in
      'no server running on '*|'error connecting to '*'(No such file or directory)') listing='' ;;
      *) echo '无法读取当前用户的 tmux 会话，请检查本机套接字和权限。' >&2; return 1 ;;
    esac
  fi
  _tool_option 1 '新建会话'
  # 用 $ID 接回，避免名称前缀匹配到其他会话。已有终端保持连接。
  while IFS=' ' read -r sid clients label; do
    [[ $sid =~ ^\$[0-9]+$ && $clients =~ ^[0-9]+$ ]] || continue
    sessions+=("$sid")
    [[ -n $label && $label != *[[:cntrl:]]* ]] || label=$sid
    _tool_option "${#sessions[@]}" "接回 $label（已连接 $clients）"
  done <<<"$listing"
  _tool_option 0 '返回'
  _tool_prompt '选择会话：'
  IFS= read -r input || return 2
  index=$(_terminal_index "$input" "${#sessions[@]}") || return 2
  local -a args=(new-session)
  if (( index == 0 )); then
    _tool_prompt '会话名（回车自动命名）：'
    IFS= read -r name || return 2
    if [[ -n $name ]]; then
      if [[ ! $name =~ ^[a-zA-Z0-9_][a-zA-Z0-9_-]{0,31}$ ]]; then
        ui_wrap_text '限 1–32 位英文字母、数字、下划线或短横线，不能以短横线开头。' 2
        return 2
      fi
      args+=(-s "$name")
    fi
  else
    args=(attach-session -t "${sessions[index]}")
  fi
  ui_wrap_text '按 Ctrl+b 再按 d 暂离。SSH 断开后可接回，主机重启后会话不保留。' 2
  tool_run_tty tmux "${args[@]}"
}

_terminal_btop() {
  local reply
  if [[ $(ui_width) -lt 80 ]]; then
    ui_wrap_text 'btop 默认布局建议至少 80 列。可横屏、放大终端窗口或改用 htop。' 2
    _tool_prompt '输入 1 继续，回车返回：'
    IFS= read -r reply || return 2
    [[ $reply == 1 ]] || return 2
  fi
  tool_require_commands btop || return $?
  echo '按 q 退出。'
  LC_ALL=C.UTF-8 tool_run_tty btop
}

_terminal_nethogs() {
  local net dir name input index
  local -a interfaces=('') args=()
  net=$(tool_sysroot_path /sys/class/net)
  _tool_option 1 '自动选择运行中的非回环网卡'
  for dir in "$net"/*; do
    name=${dir##*/}
    [[ -d $dir && $name != lo && $name =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.-]{0,14}$ ]] || continue
    interfaces+=("$name")
    _tool_option "${#interfaces[@]}" "$name"
  done
  _tool_option 0 '返回'
  _tool_prompt '选择网卡：'
  IFS= read -r input || return 2
  index=$(_terminal_index "$input" "${#interfaces[@]}") || return 2
  tool_require_commands nethogs || return $?
  if (( index > 0 )); then
    name=${interfaces[index]}
    [[ -d $net/$name ]] || { echo '网卡已变化，请重新选择。' >&2; return 1; }
    args+=("$name")
  fi
  ui_wrap_text '按进程查看实时流量。按 s 看发送、r 看接收，q 退出。' 2
  tool_run_tty nethogs "${args[@]}"
}

_terminal_log_info() {
  # 不跟随路径中的软链接，不接收设备、管道或多重硬链接。
  local file=$1
  [[ -f $file && -r $file && $(readlink -f -- "$file") == "$file" ]] || return 1
  stat -c '%d:%i %s %h' -- "$file"
}

_terminal_lnav() {
  local base path file info inode bytes links item index
  local -a files=() identities=() numbers=() selected=()
  base=$(tool_sysroot_path /var/log)
  for path in syslog messages auth.log kern.log daemon.log ufw.log dpkg.log apt/history.log \
              nginx/access.log nginx/error.log apache2/access.log apache2/error.log; do
    file=$base/$path
    info=$(_terminal_log_info "$file") || continue
    read -r inode bytes links <<<"$info"
    [[ $links == 1 ]] || continue
    files+=("$file")
    identities+=("$inode")
    _tool_option "${#files[@]}" "$path（$(((bytes + 1023) / 1024)) KiB）"
  done
  if (( ${#files[@]} == 0 )); then
    ui_wrap_text '未找到可读的常用文本日志，可在日常运维中查看服务日志。' 2
    return 2
  fi
  _tool_option 0 '返回'
  ui_wrap_text '仅打开所选日志。大文件索引耗内存，建议先少选。原文可能包含敏感数据，分享前请脱敏。' 2
  _tool_prompt '输入日志编号，多个用空格分隔：'
  IFS=' ' read -r -a numbers || return 2
  (( ${#numbers[@]} > 0 )) || return 2
  for item in "${numbers[@]}"; do
    index=$(_terminal_index "$item" "${#files[@]}") || return 2
    [[ -z ${selected[index]:-} ]] || { echo '日志编号重复，未运行。' >&2; return 2; }
    selected[index]=${files[index]}
  done
  tool_require_commands lnav || return $?
  for index in "${!selected[@]}"; do
    # 依赖安装或交互期间可能已经发生了日志轮转。
    file=${selected[index]}
    if ! info=$(_terminal_log_info "$file") || [[ $info != "${identities[index]} "*' 1' ]]; then
      echo '日志文件已变化，请重新选择。' >&2
      return 1
    fi
  done
  echo '按 q 退出。'
  LNAVSECURE=1 tool_run_tty lnav "${selected[@]}"
}

tool_terminal_app() {
  if [[ $# != 1 ]] || ! tool_is_tty; then
    echo '请在交互终端选择工具，不接受额外参数。' >&2
    return 2
  fi
  case "$1" in
    tmux) _terminal_tmux ;;
    btop) _terminal_btop ;;
    nethogs) _terminal_nethogs ;;
    lnav) _terminal_lnav ;;
    *) echo '未知终端工具。' >&2; return 2 ;;
  esac
}
