# shellcheck shell=bash
# 收藏、最近、搜索共用一份编号快照。只传工具 ID 给统一入口，
# 不从记录读取命令或参数，也不在选择后按变化过的列表重新解释编号。

_library_available() {
  state_tool_id_valid "$1" && tool_front_available "$1"
}

_library_unavailable_row() {
  local n="$1" id="$2" line
  if ! state_tool_id_valid "$id"; then
    ui_tool_item "$n" '记录格式异常' '不能运行'
  elif ! line=$(tool_catalog_line "$id") || [ -z "$line" ]; then
    ui_tool_item "$n" "$id" '已下架或目录不可读'
  else
    ui_tool_item "$n" "$(cut -f3 <<< "$line")" '当前未开放'
  fi
}

_library_footer() {
  local kind="$1" count="$2"
  if [ "$count" -gt 0 ]; then
    ui_dim '输入编号运行工具'
    if [ "$kind" = fav ]; then
      ui_menu_item F '加编号取消收藏，如 F2'
    else
      ui_menu_item F '加编号收藏或取消，如 F2'
    fi
    if [ "$kind" = recent ]; then ui_menu_item D '加编号移除最近记录，如 D2'; fi
  else
    case "$kind" in
      fav) ui_dim '暂无收藏。在搜索结果或最近使用中输入 F 加编号即可收藏。' ;;
      recent) ui_dim '暂无记录。运行过的工具会出现在这里。' ;;
      search) ui_dim '没有搜到工具，换个关键词试试。' ;;
    esac
  fi
  if [ "$kind" = search ]; then ui_menu_item S '重新搜索'; fi
  ui_menu_item 0 '返回脚本合集'
}

menu_tool_library() {
  local kind="${1:-}" title q='' input op n i id raw fav mark rc message=''
  local -a ids=() saved=() available=()
  case "$kind" in
    fav) title='我的收藏' ;;
    recent) title='最近使用' ;;
    search) title='搜索工具' ;;
    *) return 2 ;;
  esac
  while true; do
    ui_clear
    ui_title_compact "$title"
    if [ "$kind" = search ] && [ -z "$q" ]; then
      ui_dim '输入中文名、英文名或关键词，0 返回。'
      ui_prompt '关键词：'
      IFS= read -r q || return 0
      [ "$q" != 0 ] || return 0
      [[ "$q" =~ [^[:space:]] ]] || { q=''; continue; }
    fi
    if ! fav=$(state_favorites); then
      ui_error '无法读取收藏，请检查记录文件。'
      ui_pause; return 1
    fi
    case "$kind" in
      fav) raw="$fav" ;;
      recent) raw=$(state_recent) || { ui_error '无法读取最近记录。'; ui_pause; return 1; } ;;
      search) raw=$(ui_search_ids "$q") || { ui_error '无法读取工具目录。'; ui_pause; return 1; } ;;
    esac
    mapfile -t ids < <(awk 'length && !seen[$0]++' <<< "$raw")
    for i in "${!ids[@]}"; do
      id="${ids[i]}"; n=$((i+1)); mark=''
      saved[i]=0; available[i]=0
      if [[ $'\n'"$fav"$'\n' == *$'\n'"$id"$'\n'* ]]; then
        saved[i]=1
        [ "$kind" = fav ] || mark=' · 已收藏'
      fi
      if _library_available "$id"; then
        available[i]=1
        menu_tool_row "$n" "$id" "$mark"
      else
        _library_unavailable_row "$n" "$id"
      fi
    done
    echo
    _library_footer "$kind" "${#ids[@]}"
    if [ -n "$message" ]; then ui_dim "$message"; message=''; fi
    while true; do
      ui_prompt '请选择：'
      IFS= read -r input || return 0
      case "$input" in
        '') continue ;;
        [sS]) if [ "$kind" = search ]; then q=''; break; fi ;;
      esac
      op=run
      case "$input" in
        [fF]*) op=fav; input=${input:1} ;;
        [dD]*) if [ "$kind" = recent ]; then op=remove; input=${input:1}; fi ;;
      esac
      n=$(menu_number "$input") || n=-1
      if [ "$op" = run ] && [ "$n" = 0 ]; then return 0; fi
      if ((n<1 || n>${#ids[@]})); then ui_notice '请输入本页编号或快捷键。'; continue; fi
      i=$((n-1)); id="${ids[i]}"
      if [ "$op" = remove ]; then
        if state_remove_saved recent "$id"; then message='已移除最近记录。'
        else message='移除失败，请核对最近记录。'; fi
      elif [ "$op" = fav ] && [ "${saved[i]}" = 1 ]; then
        if state_remove_saved fav "$id"; then message='已取消收藏。'
        else message='取消失败，请核对收藏。'; fi
      elif [ "${available[i]}" != 1 ] || ! _library_available "$id"; then
        ui_notice '此项当前不可用，不能运行或加入收藏。'
        continue
      elif [ "$op" = fav ]; then
        if state_add_favorite "$id" >/dev/null; then message="已收藏 $id。"
        else message='收藏失败，请检查记录文件。'; fi
      else
        menu_tool_detail "$id"
        rc=0
        tool_run "$id" || rc=$?
        case "$rc" in 0|2) ;; *) ui_notice '工具未正常完成，请查看上方提示。' ;; esac
        ui_pause
      fi
      break
    done
  done
}
