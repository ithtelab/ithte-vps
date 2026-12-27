#!/usr/bin/env bash
# 收藏、最近、搜索。只使用临时目录和目录样本，tool_run 仅记下参数。
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export VPSDAZI_TEST_MODE=1 VPSDAZI_STATE_DIR="$work/state" VPSDAZI_HOME="$PWD"
export CATALOG_FILE="$work/tools.tsv" LOCKS_FILE="$work/locks.tsv" NO_COLOR=1 COLUMNS=40
mkdir -m 700 "$VPSDAZI_STATE_DIR"
fav="$VPSDAZI_STATE_DIR/favorites.txt"
recent="$VPSDAZI_STATE_DIR/recent.txt"
. core/state.sh
. core/ui.sh
. core/toolbox.sh

fail() { printf 'FAIL - %s\n' "$1" >&2; exit 1; }
eq() { [ "$1" = "$2" ] || fail "$3（期望 [$1]，实际 [$2]）"; }
has() { grep -Fq -- "$1" "$work/out" || fail "缺少 $1"; }

# 单个 ID 不能注入多行，已有软链接不能写穿或被替换。
if state_add_favorite $'overview\nncdu' >/dev/null 2>&1; then fail '接受多行收藏'; fi
if state_record_recent $'overview\nncdu'; then fail '接受多行最近记录'; fi
printf 'outside\n' > "$work/outside"
ln -s "$work/outside" "$fav"
if state_add_favorite overview >/dev/null 2>&1; then fail '写入软链接'; fi
if state_remove_saved fav outside; then fail '移除软链接'; fi
[ -L "$fav" ] || fail '替换了软链接'
eq outside "$(cat "$work/outside")" '软链接目标有变化'
rm -- "$fav"

. core/tools-library.sh
# 与真实目录使用相同的状态和登记门禁，限制样本集以固定结果顺序。
awk -F '\t' '$1=="overview" || $1=="ncdu" || $1=="tcpfit" || $1=="dd-reinstall"' \
  catalog/tools.tsv > "$CATALOG_FILE"
awk -F '\t' '$1=="tcpfit"' catalog/locks.tsv > "$LOCKS_FILE"
tool_run() { printf '%s %s\n' "$#" "$1" >> "$work/run"; }
menu_tool_row() { ui_tool_item "$1" "$2${3:-}" ''; }
menu_tool_detail() { printf '详情 %s\n' "$1"; }
menu_number() { [[ "$1" =~ ^[0-9]{1,3}$ ]] && printf '%d\n' "$((10#$1))"; }
session() {
  : > "$work/run"
  menu_tool_library "$1" > "$work/out" 2>&1 <<< "$2"
}

session fav $'\n0'
has 暂无收藏
session recent $'\n0'
has 暂无记录
session search $'\n0'
[[ ! -s $work/run && ! -e $fav && ! -e $recent ]] || fail '空输入修改状态'
session search $'硬盘满\nF01\n01\n0'
eq ncdu "$(state_favorites)" '按别名搜索及收藏'
eq '1 ncdu' "$(cat "$work/run")" '只把选中 ID 传给 tool_run'
has 已收藏
session search $'ncdu\nf1\ns\ntcpfit\n1\n0'
eq '' "$(state_favorites)" '再次收藏时取消'
eq '1 tcpfit' "$(cat "$work/run")" '受限项仍走统一入口'
: > "$LOCKS_FILE"
session search $'tcpfit\n1\nF1\n0'
eq '' "$(cat "$work/run")" '缺少来源登记不能运行'
eq '' "$(state_favorites)" '缺少来源登记不能收藏'
session search $'dd-reinstall\n1\nf1\n0'
eq '' "$(cat "$work/run")" '搜索未开放项不能执行'
eq '' "$(state_favorites)" '搜索未开放项不能收藏'

printf 'gone\ndd-reinstall\noverview\noverview\n' > "$fav"
session fav $'1\n2\n3\n0'
has 已下架
has 未开放
eq '1 overview' "$(cat "$work/run")" '失效记录保留原位置'
session fav $'f1\nF1\n0'
eq overview "$(state_favorites)" '清理已下架与已禁用收藏'
printf 'gone\noverview\nncdu\n\noverview\n' > "$recent"
session recent $'d1\nf1\nD2\n1\n0'
eq '1 overview' "$(cat "$work/run")" '清理后重绘最近列表'
eq overview "$(state_recent)" '只移除指定最近记录'
eq '' "$(state_favorites)" '最近列表取消收藏'
session recent $'F1\n0'
eq overview "$(state_favorites)" '最近列表加入收藏'
if state_remove_saved '../outside' outside; then fail '允许指定记录路径'; fi
(
  # shellcheck disable=SC2317,SC2329 # 由 _state_saved_write_locked 间接调用
  mv() { return 1; }
  if state_remove_saved recent overview; then fail '替换失败被当成移除成功'; fi
)
eq overview "$(state_recent)" '替换失败保留原记录'
for i in {1..12} 9; do state_record_recent "tool-$i"; done
eq 'tool-9,tool-12,tool-11,tool-10,tool-8,tool-7,tool-6,tool-5,tool-4,tool-3' \
  "$(state_recent | paste -sd, -)" '最近十项去重并按使用时间排序'

# 含控制符、反斜线、命令替换和算术表达式的记录或输入都不可执行。
payload="\$(touch $work/unexpected)"
printf '%s\n' "$payload" '\157verview' $'\033[31m' overview > "$fav"
session fav $'1\n2\n3\n999\n1+3\nf0\n0'
eq '' "$(cat "$work/run")" '损坏记录不能转成另一个 ID'
if grep -Fq $'\033' "$work/out"; then fail '输出包含记录中的控制符'; fi
session fav $'f1\nF1\nf1\n0'
eq overview "$(state_favorites)" '按原文移除损坏记录'
session search "$payload"$'\n1\n0'
eq '' "$(cat "$work/run")" '搜索词不作为命令'
[ ! -e "$work/unexpected" ] || fail '执行了输入内容'

# 选中时目录可能已变更，不复用展示时的放行结论。
printf 'overview\nncdu\n' > "$fav"
ui_prompt() { sed -i '/^overview[[:space:]]/d' "$CATALOG_FILE"; }
session fav $'1\n0'
eq '' "$(cat "$work/run")" '下架后按原 ID 拦截'
echo 'ok - 收藏、最近与搜索菜单'
