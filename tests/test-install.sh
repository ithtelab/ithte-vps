#!/usr/bin/env bash
# install.sh 独立测试：全在临时目录，不联网、不改仓库、不碰真实安装。
# 做法：复制仓库到临时来源目录，用 gen-manifest.sh 生成清单并填入
# 临时 install.sh 副本（仓库里的占位符不动），再用测试模式模拟
# 首次安装 / 同版本升级 / 校验失败 / 回滚 / 非测试模式来源不可覆盖。
# 用法：bash tests/test-install.sh（退出码 0 全过，1 有失败）
set -u
unset BASH_ENV ENV

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
REPO_DIR=$(cd "$SCRIPT_DIR/.." && pwd)
PIN="0123456789abcdef0123456789abcdef01234567"

PASS=0
FAIL=0
ok() {
  PASS=$((PASS + 1))
  echo "通过：$1"
}
bad() {
  FAIL=$((FAIL + 1))
  echo "失败：$1"
}
assert_eq() {
  # $1 说明 $2 期望 $3 实际
  if [ "$2" = "$3" ]; then
    ok "$1"
  else
    bad "$1（期望 [$2]，实际 [$3]）"
  fi
}
assert_refused() {
  # 不能把超时、程序不存在或进程被杀当成主动拒绝。
  if [ "$2" -gt 0 ] && [ "$2" -lt 124 ]; then
    ok "$1"
  else
    bad "$1（退出码 $2）"
  fi
}
assert_absent() {
  if [ -e "$2" ] || [ -L "$2" ]; then bad "$1（残留 $2）"; else ok "$1"; fi
}
assert_contains() {
  # $1 说明 $2 全文 $3 应含片段
  case "$2" in
    *"$3"*) ok "$1" ;;
    *) bad "$1（输出里没有 [$3]）" ;;
  esac
}
assert_not_contains() {
  case "$2" in
    *"$3"*) bad "$1（输出里不该有 [$3]）" ;;
    *) ok "$1" ;;
  esac
}
assert_file_contains() {
  # $1 说明 $2 文件 $3 应含片段
  if [ -f "$2" ] && grep -qF "$3" "$2"; then
    ok "$1"
  else
    bad "$1（$2 里没有 [$3]）"
  fi
}
assert_file_not_contains() {
  if [ -f "$2" ] && ! grep -qF "$3" "$2"; then
    ok "$1"
  else
    bad "$1（$2 里不该有 [$3]）"
  fi
}

TMP=$(mktemp -d) || exit 1
trap 'rm -rf "$TMP"' EXIT
export HOME="$TMP/home"
export VPSDAZI_STATE_DIR="$TMP/state" VPSDAZI_SYSROOT="$TMP/sysroot"
mkdir -p "$HOME" "$VPSDAZI_STATE_DIR" "$VPSDAZI_SYSROOT"
unset VPSDAZI_TEST_MODE VPSDAZI_SOURCE_DIR VPSDAZI_TARBALL_URL VPSDAZI_INSTALL_PREFIX

# 在副本中固定起始版本，独立模拟升级和回滚，不动仓库。
make_source() {
  dest="$1"
  mkdir -p "$dest"
  for d in bin core catalog docs scripts; do
    if [ -d "$REPO_DIR/$d" ]; then
      cp -a "$REPO_DIR/$d" "$dest/"
    fi
  done
  for f in README.md LICENSE install.sh; do
    cp -a "$REPO_DIR/$f" "$dest/"
  done
  sed -i 's/VPSDAZI_VERSION="[^"]*"/VPSDAZI_VERSION="1.0.0"/' "$dest/bin/vpsdazi"
  chmod +x "$dest/bin/vp"
}

# 用 gen-manifest.sh 对来源树生成清单，填入临时 install.sh 副本，
# 并把 PIN 占位换成假的 40 位 commit（非测试模式用例靠它拼下载地址）。
make_installer() {
  # $1 来源树 $2 输出的 install.sh 副本路径
  bash "$REPO_DIR/scripts/gen-manifest.sh" "$1" > "$2.manifest" 2> "$2.gen.log" || {
    cat "$2.gen.log" >&2
    exit 1
  }
  awk -v mf="$2.manifest" '
    BEGIN { while ((getline line < mf) > 0) m = m line "\n" }
    $0 == "__MANIFEST_BEGIN__" { print; printf "%s", m; skip = 1; next }
    $0 == "__MANIFEST_END__" { skip = 0 }
    !skip
  ' "$REPO_DIR/install.sh" > "$2.filled"
  sed "s/^VPSDAZI_PIN_COMMIT=.*/VPSDAZI_PIN_COMMIT=\"$PIN\"/" "$2.filled" > "$2"
  # 安装器版本与来源树 bin 版本对齐（仓库升版时测试不用改）
  src_ver=$(sed -n 's/^VPSDAZI_VERSION="\(.*\)"/\1/p' "$1/bin/vpsdazi" | head -n 1)
  if [ -n "$src_ver" ]; then
    sed -i "s/^VPSDAZI_RELEASE_VERSION=.*/VPSDAZI_RELEASE_VERSION=\"$src_ver\"/" "$2"
  fi
  chmod +x "$2"
}

# ---------- gen-manifest 本身 ----------
SRC1="$TMP/src1"
make_source "$SRC1"
INST1="$TMP/install1.sh"
make_installer "$SRC1" "$INST1"
assert_contains "gen-manifest 清单含 bin/vp" "$(cat "$INST1.manifest")" "bin/vp "
assert_contains "gen-manifest 清单含 bin/vpsdazi" "$(cat "$INST1.manifest")" "bin/vpsdazi "
assert_not_contains "gen-manifest 清单不含 install.sh 自身" "$(cat "$INST1.manifest")" "install.sh "
assert_not_contains "gen-manifest 清单不含 tests/" "$(cat "$INST1.manifest")" "tests/"
if cut -d' ' -f1 "$INST1.manifest" | LC_ALL=C sort -c 2>/dev/null; then
ok "gen-manifest 清单确定性排序"
else
bad "gen-manifest 清单确定性排序"
fi
if bash -n "$INST1"; then
ok "填入清单后的 install.sh 语法正常"
else
bad "填入清单后的 install.sh 语法正常"
fi

# ---------- 首次安装 ----------
PREFIX="$TMP/prefix"
LIB="$PREFIX/lib/ithte-vps"
mkdir -p "$PREFIX/bin" "$PREFIX/lib/vpsdazi"
printf 'upstream command\n' > "$PREFIX/bin/vpsdazi"
printf 'upstream installation\n' > "$PREFIX/lib/vpsdazi/marker"
OUT=$(env VPSDAZI_TEST_MODE=1 VPSDAZI_SOURCE_DIR="$SRC1" \
VPSDAZI_INSTALL_PREFIX="$PREFIX" bash "$INST1" --no-run 2>&1)
RC=$?
assert_eq "首次安装退出码 0" "0" "$RC"
assert_contains "首次安装打印测试模式横幅" "$OUT" "VPSDAZI_TEST_MODE=1"
assert_contains "首次安装打印未安装到目标版本" "$OUT" "未安装 → iThte VPS 1.0.0"
assert_contains "首次安装文案区分首次" "$OUT" "首次安装"
assert_contains "首次安装说明日常启动不用重跑" "$OUT" "日常敲 vp 打开菜单，不用再敲这一行"
assert_contains "只安装模式打印日常启动命令" "$OUT" "日常启动："
assert_contains "只安装模式打印更新命令" "$OUT" "vp update"
assert_contains "首次安装打印校验通过" "$OUT" "校验通过"
assert_eq "current 指向 versions/1.0.0" "versions/1.0.0" \
"$(readlink "$LIB/current")"
assert_eq "bin 链接是相对链接指向 current" "../lib/ithte-vps/current/bin/vp" \
"$(readlink "$PREFIX/bin/vp")"
if [ -x "$LIB/versions/1.0.0/bin/vp" ]; then
ok "版本目录里命令可执行"
else
bad "版本目录里命令可执行"
fi
if [ ! -e "$LIB/previous" ] && [ ! -L "$LIB/previous" ]; then
ok "首次安装没有 previous"
else
bad "首次安装没有 previous"
fi
ROLLBACK_OUT=$(env VPSDAZI_TEST_MODE=1 VPSDAZI_INSTALL_PREFIX="$PREFIX" bash "$INST1" --rollback 2>&1)
assert_refused "已安装但无 previous 时回滚报错" "$?"
assert_contains "无 previous 时说明原因" "$ROLLBACK_OUT" "没有可回滚的上一版本"
assert_eq "无 previous 时 current 不变" "versions/1.0.0" "$(readlink "$LIB/current")"
assert_file_contains "首次安装登记版本校验清单" "$LIB/manifests/1.0.0.manifest" "bin/vpsdazi "
assert_file_contains "首次安装登记 vp 校验清单" "$LIB/manifests/1.0.0.manifest" "bin/vp "
assert_file_contains "安装状态文件 format=1" "$LIB/install-state" "format=1"
assert_file_contains "安装状态文件记 current" "$LIB/install-state" "current=versions/1.0.0"
VER=$("$PREFIX/bin/vp" --version 2>/dev/null)
RC=$?
assert_eq "装好的命令 --version 退出码 0" "0" "$RC"
assert_eq "装好的命令报完整版本" "iThte VPS 1.0.0" "$VER"
# 从源码目录以外打开干净的 shell，不加载用户配置，也不用 bash 包裹入口。
VP_PATH="$PREFIX/bin:$PATH"
RESOLVED=$(cd "$HOME" && PATH="$VP_PATH" bash --noprofile --norc -c 'command -v vp')
assert_eq "PATH 中直接找到安装后的 vp" "$PREFIX/bin/vp" "$RESOLVED"
if [ "$RESOLVED" = "$PREFIX/bin/vp" ]; then
  VER=$(cd "$HOME" && PATH="$VP_PATH" bash --noprofile --norc -c 'vp --version')
  assert_eq "直接敲 vp --version 可用" "iThte VPS 1.0.0" "$VER"
  # 安装版忽略测试模式覆盖，非 root 不能借此跳过交互菜单门禁。
  MENU=$(cd "$HOME" && printf '0\n' | env PATH="$VP_PATH" VPSDAZI_TEST_MODE=1 \
    NO_COLOR=1 COLUMNS=80 timeout 20 bash --noprofile --norc -c 'vp' 2>&1)
  RC=$?
  if [ "$EUID" -eq 0 ]; then
    assert_eq "直接敲 vp 可打开并退出菜单" "0" "$RC"
    assert_contains "菜单来自 iThte VPS" "$MENU" "iThte VPS"
    assert_contains "菜单含新机初始化" "$MENU" "[1] 新机初始化"
  else
    assert_eq "安装版 vp 非 root 不打开交互菜单" "1" "$RC"
    assert_contains "安装版 vp 提示 sudo -i" "$MENU" "sudo -i"
    assert_not_contains "非 root 未进入菜单" "$MENU" "[1] 新机初始化"
  fi
fi
assert_contains "PATH 不在时给完整路径" "$OUT" "$PREFIX/bin/vp"
assert_contains "PATH 不在时给加入 PATH 提示" "$OUT" "可自行将该目录加入 PATH"
assert_contains "PATH 提示不擅改 shell 配置" "$OUT" "不修改 shell 配置"
assert_absent "不生成 shell 启动配置" "$HOME/.bashrc"
assert_absent "不生成 profile" "$HOME/.profile"
case "$OUT" in *"不要 sudo 家目录"*) ok "sudo 不推荐家目录脚本" ;; *) bad "sudo 不推荐家目录脚本" ;; esac
(cd "$LIB/versions/1.0.0" && find . -type f -print | sed 's|^\./||' | LC_ALL=C sort) > "$TMP/installed-files.txt"
cut -d' ' -f1 "$INST1.manifest" > "$TMP/manifest-files.txt"
if cmp -s "$TMP/manifest-files.txt" "$TMP/installed-files.txt"; then
ok "安装文件集合与清单完全一致"
else
bad "安装文件集合与清单完全一致"
fi

# ---------- 同版本重装：校验一致报已是当前版本，不生成 .old ----------
OUT=$(env VPSDAZI_TEST_MODE=1 VPSDAZI_SOURCE_DIR="$SRC1" \
VPSDAZI_INSTALL_PREFIX="$PREFIX" bash "$INST1" --no-run 2>&1)
RC=$?
assert_eq "同版本重装退出码 0" "0" "$RC"
assert_contains "同版本重装报已是当前版本" "$OUT" "已是当前版本"
assert_contains "同版本重装说明日常命令" "$OUT" "日常启动："
assert_contains "同版本重装说明更新命令" "$OUT" "vp update"
OLD_DIRS=$(find "$LIB/versions" -maxdepth 1 -name '*.old-*' -print)
assert_eq "同版本重装不生成 .old 副本" "" "$OLD_DIRS"
assert_eq "文件相同不生成修复目录" "" \
  "$(find "$LIB/versions" -maxdepth 1 -name '*.repair-*' -print)"
assert_eq "同版本重装 current 不变" "versions/1.0.0" \
"$(readlink "$LIB/current")"
if [ ! -e "$LIB/previous" ] && [ ! -L "$LIB/previous" ]; then
ok "同版本重装不造 previous"
else
bad "同版本重装不造 previous"
fi

# ---------- 同版本内容已更新：独立修复目录切换，旧目录保留为 previous ----------
SRC2="$TMP/src2"
make_source "$SRC2"
echo "same-version-marker" >> "$SRC2/README.md"
INST2="$TMP/install2.sh"
make_installer "$SRC2" "$INST2"
OUT=$(env VPSDAZI_TEST_MODE=1 VPSDAZI_SOURCE_DIR="$SRC2" \
VPSDAZI_INSTALL_PREFIX="$PREFIX" bash "$INST2" --no-run 2>&1)
RC=$?
assert_eq "同版本内容更新安装退出码 0" "0" "$RC"
assert_contains "同版本更新明确说明独立目录" "$OUT" "同版本内容不一致，已装入独立目录并切换修复"
CUR_REL=$(readlink "$LIB/current")
case "$CUR_REL" in
  versions/1.0.0.repair-*) ok "同版本更新 current 指向独立修复目录" ;;
  *) bad "同版本更新 current 指向独立修复目录（实际 $CUR_REL）" ;;
esac
assert_eq "同版本更新 previous 保留旧目录" "versions/1.0.0" \
"$(readlink "$LIB/previous")"
assert_file_contains "同版本更新后 current 是新内容" \
"$LIB/current/README.md" "same-version-marker"
assert_file_not_contains "previous 旧目录原样保留旧内容" \
"$LIB/versions/1.0.0/README.md" "same-version-marker"
assert_file_contains "修复目录登记了校验清单" \
"$LIB/manifests/$(basename "$CUR_REL").manifest" "bin/vpsdazi "
OLD_DIRS=$(find "$LIB/versions" -maxdepth 1 -name '*.old-*' -print)
assert_eq "同版本更新不生成 .old 副本" "" "$OLD_DIRS"
OUT=$(env VPSDAZI_TEST_MODE=1 VPSDAZI_SOURCE_DIR="$SRC2" \
  VPSDAZI_INSTALL_PREFIX="$PREFIX" bash "$INST2" --no-run 2>&1)
assert_eq "修复版重装成功" "0" "$?"
assert_contains "修复版重装报告当前版本" "$OUT" "已是当前版本"
assert_eq "相同修复版复用原目录" "$CUR_REL" "$(readlink "$LIB/current")"
assert_eq "重装修复版后上一版本不变" "versions/1.0.0" "$(readlink "$LIB/previous")"
assert_eq "重装修复版不多建目录" "1" \
  "$(find "$LIB/versions" -maxdepth 1 -name '*.repair-*' -printf . | wc -c)"
# 同版本修复后回滚：回到旧内容，再回滚切回修复版
OUT=$(env VPSDAZI_TEST_MODE=1 VPSDAZI_INSTALL_PREFIX="$PREFIX" bash "$INST2" --rollback 2>&1)
RC=$?
assert_eq "同版本修复后回滚退出码 0" "0" "$RC"
assert_eq "回滚后 current 回旧目录" "versions/1.0.0" "$(readlink "$LIB/current")"
assert_file_not_contains "回滚后内容是旧版" "$LIB/current/README.md" "same-version-marker"
OUT=$(env VPSDAZI_TEST_MODE=1 VPSDAZI_INSTALL_PREFIX="$PREFIX" bash "$INST2" --rollback 2>&1)
RC=$?
assert_eq "再次回滚退出码 0" "0" "$RC"
assert_file_contains "再次回滚后内容是修复版" "$LIB/current/README.md" "same-version-marker"

# ---------- 真升级（版本号变）：previous 保留旧版 ----------
SRC_UP="$TMP/src-up"
make_source "$SRC_UP"
echo "upgrade-marker-v2" >> "$SRC_UP/README.md"
sed -i 's/VPSDAZI_VERSION="1.0.0"/VPSDAZI_VERSION="1.0.1"/' "$SRC_UP/bin/vpsdazi"
INST_UP="$TMP/install-up.sh"
make_installer "$SRC_UP" "$INST_UP"
sed -i 's/^VPSDAZI_RELEASE_VERSION=.*/VPSDAZI_RELEASE_VERSION="1.0.1"/' "$INST_UP"
OUT=$(env VPSDAZI_TEST_MODE=1 VPSDAZI_SOURCE_DIR="$SRC_UP" \
VPSDAZI_INSTALL_PREFIX="$PREFIX" bash "$INST_UP" --no-run 2>&1)
RC=$?
assert_eq "升级安装退出码 0" "0" "$RC"
assert_contains "升级打印旧版本到新版本" "$OUT" "iThte VPS 1.0.0 → iThte VPS 1.0.1"
assert_contains "升级说明旧版保留可回滚" "$OUT" "保留为上一版本"
assert_contains "升级文案区分更新安装" "$OUT" "更新安装"
assert_contains "升级后打印日常启动命令" "$OUT" "日常启动："
assert_eq "升级后 current 指向 versions/1.0.1" "versions/1.0.1" \
"$(readlink "$LIB/current")"
PREV_TARGET=$(readlink "$LIB/previous")
case "$PREV_TARGET" in
  versions/1.0.0.repair-*) ok "升级后 previous 指向旧版目录（修复目录）" ;;
  *) bad "升级后 previous 指向旧版目录（实际 $PREV_TARGET）" ;;
esac
assert_file_contains "升级后 current 是新内容" \
"$LIB/current/README.md" "upgrade-marker-v2"
assert_file_not_contains "previous 保留旧内容" \
"$LIB/$PREV_TARGET/README.md" "upgrade-marker-v2"
VER=$("$PREFIX/bin/vp" --version 2>/dev/null)
assert_contains "升级后命令仍可运行" "$VER" "1.0.1"
OLD_DIRS=$(find "$LIB/versions" -maxdepth 1 -name '*.old-*' -print)
assert_eq "真升级也不生成 .old 副本" "" "$OLD_DIRS"

# 单独的回滚操作允许返回已登记的旧版，直接重跑旧安装器不能降级。
OUT=$(env VPSDAZI_TEST_MODE=1 VPSDAZI_SOURCE_DIR="$SRC1" \
  VPSDAZI_INSTALL_PREFIX="$PREFIX" bash "$INST1" --no-run 2>&1)
assert_refused "拒绝直接降级" "$?"
assert_contains "直接降级说明原因" "$OUT" "降级"
assert_eq "降级拒绝后 current 不变" "versions/1.0.1" "$(readlink "$LIB/current")"
assert_eq "降级拒绝后 previous 不变" "$PREV_TARGET" "$(readlink "$LIB/previous")"
assert_eq "降级拒绝后 vp 可执行" "iThte VPS 1.0.1" "$("$PREFIX/bin/vp" --version)"

# ---------- 校验失败：中止且旧版不动 ----------
SRC3="$TMP/src3"
make_source "$SRC3"
echo "upgrade-marker-v2" >> "$SRC3/README.md"
sed -i 's/VPSDAZI_VERSION="1.0.0"/VPSDAZI_VERSION="1.0.1"/' "$SRC3/bin/vpsdazi"
INST3="$TMP/install3.sh"
make_installer "$SRC3" "$INST3"
sed -i 's/^VPSDAZI_RELEASE_VERSION=.*/VPSDAZI_RELEASE_VERSION="1.0.1"/' "$INST3"
# 清单生成之后篡改来源文件，哈希必然对不上
echo "tampered-content" >> "$SRC3/README.md"
CUR_BEFORE=$(readlink "$LIB/current")
PREV_BEFORE=$(readlink "$LIB/previous")
OUT=$(env VPSDAZI_TEST_MODE=1 VPSDAZI_SOURCE_DIR="$SRC3" \
  VPSDAZI_INSTALL_PREFIX="$PREFIX" bash "$INST3" --no-run 2>&1)
RC=$?
if [ "$RC" -ne 0 ]; then
  ok "校验失败退出码非 0"
else
  bad "校验失败退出码非 0"
fi
assert_contains "校验失败明确报错" "$OUT" "校验失败"
assert_eq "校验失败后 current 不变" "$CUR_BEFORE" \
  "$(readlink "$LIB/current")"
assert_eq "校验失败后 previous 不变" "$PREV_BEFORE" \
  "$(readlink "$LIB/previous")"
assert_file_contains "校验失败后旧版内容还在" \
  "$LIB/current/README.md" "upgrade-marker-v2"
assert_file_not_contains "篡改内容没有装进去" \
  "$LIB/current/README.md" "tampered-content"
LEFTOVER=$(find "$LIB/versions" -maxdepth 1 -name '.tmp-*' -print)
assert_eq "校验失败后无 staging 残留" "" "$LEFTOVER"
VER=$("$PREFIX/bin/vp" --version 2>/dev/null)
assert_contains "校验失败后旧命令仍可运行" "$VER" "1.0.1"

# MANIFEST 占位/为空：拒绝安装，绝不跳过校验
awk '
  $0 == "__MANIFEST_BEGIN__" { print; skip = 1; next }
  $0 == "__MANIFEST_END__" { skip = 0 }
  !skip
' "$INST1" > "$TMP/install-placeholder.sh"
OUT=$(env VPSDAZI_TEST_MODE=1 VPSDAZI_SOURCE_DIR="$SRC1" \
  VPSDAZI_INSTALL_PREFIX="$TMP/prefix-placeholder" \
  bash "$TMP/install-placeholder.sh" --no-run 2>&1)
RC=$?
if [ "$RC" -ne 0 ]; then
  ok "MANIFEST 为空时拒绝安装"
else
  bad "MANIFEST 为空时拒绝安装"
fi
assert_contains "MANIFEST 为空时说明原因" "$OUT" "校验清单（MANIFEST）为空"
if [ ! -e "$TMP/prefix-placeholder/lib/ithte-vps/current" ]; then
  ok "MANIFEST 为空时没有装出 current"
else
  bad "MANIFEST 为空时没有装出 current"
fi

# ---------- --rollback：显式回滚，校验旧版完整性后互换 ----------
OUT=$(env VPSDAZI_TEST_MODE=1 VPSDAZI_INSTALL_PREFIX="$PREFIX" bash "$INST_UP" --rollback 2>&1)
RC=$?
assert_eq "显式回滚退出码 0" "0" "$RC"
assert_contains "回滚说明校验与自检通过" "$OUT" "完整性校验与自检均通过"
assert_eq "回滚后 current 指向旧版" "$PREV_BEFORE" \
  "$(readlink "$LIB/current")"
assert_eq "回滚后 previous 指向被换下的版本" "versions/1.0.1" \
  "$(readlink "$LIB/previous")"
assert_file_not_contains "回滚后内容是旧版" \
  "$LIB/current/README.md" "upgrade-marker-v2"
VER=$("$PREFIX/bin/vp" --version 2>/dev/null)
assert_contains "回滚后命令可运行" "$VER" "1.0.0"
OUT=$(env VPSDAZI_TEST_MODE=1 VPSDAZI_INSTALL_PREFIX="$PREFIX" bash "$INST_UP" --rollback 2>&1)
RC=$?
assert_eq "再次回滚退出码 0（互换回来）" "0" "$RC"
assert_file_contains "再次回滚后内容是新版" \
  "$LIB/current/README.md" "upgrade-marker-v2"

# 外部篡改 previous 后回滚必须拒绝，current 不变
echo "externally-tampered" >> "$LIB/$PREV_BEFORE/README.md"
OUT=$(env VPSDAZI_TEST_MODE=1 VPSDAZI_INSTALL_PREFIX="$PREFIX" bash "$INST_UP" --rollback 2>&1)
RC=$?
if [ "$RC" -ne 0 ]; then ok "篡改 previous 后回滚拒绝"; else bad "篡改 previous 后回滚拒绝"; fi
assert_contains "篡改回滚拒绝说明完整性" "$OUT" "完整性校验没过"
assert_eq "篡改回滚拒绝后 current 不变" "versions/1.0.1" "$(readlink "$LIB/current")"
# 还原篡改（删掉追加行），后续用例继续用这棵 previous
sed -i '$d' "$LIB/$PREV_BEFORE/README.md"

# 没有登记清单的旧版（本功能之前的安装）拒绝自动回滚
mv "$LIB/manifests/$(basename "$PREV_BEFORE").manifest" "$TMP/saved-manifest"
OUT=$(env VPSDAZI_TEST_MODE=1 VPSDAZI_INSTALL_PREFIX="$PREFIX" bash "$INST_UP" --rollback 2>&1)
RC=$?
if [ "$RC" -ne 0 ]; then ok "无登记清单回滚拒绝"; else bad "无登记清单回滚拒绝"; fi
assert_contains "无登记清单说明原因" "$OUT" "没有登记的校验清单"
assert_eq "无登记清单拒绝后 current 不变" "versions/1.0.1" "$(readlink "$LIB/current")"
mv "$TMP/saved-manifest" "$LIB/manifests/$(basename "$PREV_BEFORE").manifest"

# ---------- 正在修改系统、有待恢复事务或目录不可信时，升级和回滚均不得切换 ----------
GUARD_PREFIX="$TMP/guard-prefix"
GUARD_LIB="$GUARD_PREFIX/lib/ithte-vps"
GUARD_STATE="$TMP/guard-state"
cp -a "$PREFIX" "$GUARD_PREFIX" || exit 1
cp "$GUARD_LIB/install-state" "$TMP/guard-before" || exit 1
mkdir -p "$GUARD_STATE"
GUARD_SRC="$TMP/guard-src"
GUARD_INST="$TMP/guard-install.sh"
make_source "$GUARD_SRC"
sed -i 's/^VPSDAZI_VERSION=.*/VPSDAZI_VERSION="1.0.2"/' "$GUARD_SRC/bin/vpsdazi"
make_installer "$GUARD_SRC" "$GUARD_INST"
assert_guarded_switch() {
  local label=$1 action rc
  for action in --no-run --rollback; do
    env VPSDAZI_TEST_MODE=1 VPSDAZI_STATE_DIR="$GUARD_STATE" VPSDAZI_SOURCE_DIR="$GUARD_SRC" \
      VPSDAZI_INSTALL_PREFIX="$GUARD_PREFIX" timeout 15 bash "$GUARD_INST" "$action" \
      8>&- > "$TMP/guard.log" 2>&1
    rc=$?
    assert_refused "$label 拒绝 $action" "$rc"
    assert_eq "$label $action 保留 current" "versions/1.0.1" "$(readlink "$GUARD_LIB/current")"
    assert_eq "$label $action 保留 previous" "$PREV_BEFORE" "$(readlink "$GUARD_LIB/previous")"
    if cmp -s "$GUARD_LIB/install-state" "$TMP/guard-before"; then
      ok "$label $action 版本登记不变"
    else bad "$label $action 版本登记不变"; fi
  done
}
for marker in ssh-restore-port.state ssh-restore-password.state ssh-restore-snapshot.state ufw-disable.state ufw-ipv6-guard.state; do
  printf 'unit=unverified\n' > "$GUARD_STATE/$marker"
  assert_guarded_switch "$marker 待恢复"
  assert_eq "保留待恢复记录 $marker" "unit=unverified" "$(cat "$GUARD_STATE/$marker")"
  rm "$GUARD_STATE/$marker"
done
exec 8>"$GUARD_STATE/.mutation.lock" || exit 1
flock -n 8 || exit 1
assert_guarded_switch "全局修改锁被占用"
exec 8>&-
mkdir "$GUARD_STATE/.mutation.lock.d"
assert_guarded_switch "目录修改锁未清理"
rmdir "$GUARD_STATE/.mutation.lock.d" || exit 1
printf 'do not truncate\n' > "$TMP/lock-victim"
ln -sfn "$TMP/lock-victim" "$GUARD_STATE/.mutation.lock"
assert_guarded_switch "全局修改锁是软链接"
assert_eq "全局锁不写穿软链接" "do not truncate" "$(cat "$TMP/lock-victim")"
rm "$GUARD_STATE/.mutation.lock"
rm "$GUARD_LIB/.install.lock"
mkfifo "$GUARD_LIB/.install.lock" || exit 1
assert_guarded_switch "安装锁是命名管道"
rm "$GUARD_LIB/.install.lock"
# 只有目录本身被换成软链接，内部文件和校验清单完全相符，仍应拦住。
mv "$GUARD_LIB/versions/1.0.1" "$TMP/external-version" || exit 1
ln -s "$TMP/external-version" "$GUARD_LIB/versions/1.0.1"
assert_guarded_switch "当前版本链接到目录外"
rm "$GUARD_LIB/versions/1.0.1"
mv "$TMP/external-version" "$GUARD_LIB/versions/1.0.1" || exit 1
# 同一安装在解除阻断后确实可升级，避免错误测试数据让拒绝用例假通过。
env VPSDAZI_TEST_MODE=1 VPSDAZI_STATE_DIR="$GUARD_STATE" VPSDAZI_SOURCE_DIR="$GUARD_SRC" \
  VPSDAZI_INSTALL_PREFIX="$GUARD_PREFIX" bash "$GUARD_INST" --no-run > "$TMP/guard.log" 2>&1
assert_eq "解除阻断后可升级" "0" "$?"
assert_eq "解除阻断后升级结果" "iThte VPS 1.0.2" "$("$GUARD_PREFIX/bin/vp" --version)"
env VPSDAZI_TEST_MODE=1 VPSDAZI_STATE_DIR="$GUARD_STATE" VPSDAZI_INSTALL_PREFIX="$GUARD_PREFIX" \
  bash "$GUARD_INST" --rollback > "$TMP/guard.log" 2>&1
assert_eq "解除阻断后可回滚" "0" "$?"
assert_eq "解除阻断后回滚结果" "iThte VPS 1.0.1" "$("$GUARD_PREFIX/bin/vp" --version)"

# ---------- 自检失败：自动切回旧版并报告，不假成功 ----------
SRC_BAD="$TMP/src-bad"
make_source "$SRC_BAD"
sed -i 's/VPSDAZI_VERSION="1.0.0"/VPSDAZI_VERSION="1.0.2"/' "$SRC_BAD/bin/vpsdazi"
# doctor 模拟失败：--version 正常、清单校验能过，切换后自检必须拦下
sed -i 's/echo "自检完成：以上只读，没有改动。"/echo "自检模拟失败"; return 1/' "$SRC_BAD/bin/vpsdazi"
assert_file_contains "已成功注入 doctor 故障" "$SRC_BAD/bin/vpsdazi" "自检模拟失败"
INST_BAD="$TMP/install-bad.sh"
make_installer "$SRC_BAD" "$INST_BAD"
sed -i 's/^VPSDAZI_RELEASE_VERSION=.*/VPSDAZI_RELEASE_VERSION="1.0.2"/' "$INST_BAD"
CUR_BEFORE=$(readlink "$LIB/current")
PREV_BEFORE2=$(readlink "$LIB/previous")
OUT=$(env VPSDAZI_TEST_MODE=1 VPSDAZI_SOURCE_DIR="$SRC_BAD" \
  VPSDAZI_INSTALL_PREFIX="$PREFIX" bash "$INST_BAD" --no-run 2>&1)
RC=$?
if [ "$RC" -ne 0 ]; then ok "自检失败安装退出码非 0"; else bad "自检失败安装退出码非 0"; fi
assert_contains "自检失败明确报告" "$OUT" "自检失败"
assert_contains "自检失败报告已自动切回" "$OUT" "已自动切回旧版"
assert_eq "自检失败后 current 切回旧版" "$CUR_BEFORE" "$(readlink "$LIB/current")"
assert_eq "自检失败后 previous 恢复" "$PREV_BEFORE2" "$(readlink "$LIB/previous")"
VER=$("$PREFIX/bin/vp" --version 2>/dev/null)
assert_contains "自检失败后旧命令仍可运行" "$VER" "1.0.1"
if [ -d "$LIB/versions/1.0.2" ]; then ok "自检失败新版本目录保留未启用"; else bad "自检失败新版本目录保留未启用"; fi
assert_file_contains "自检失败后安装状态仍记旧版" "$LIB/install-state" "current=$CUR_BEFORE"

# 首次安装自检失败：撤销 current/命令链接，不留半成品
OUT=$(env VPSDAZI_TEST_MODE=1 VPSDAZI_SOURCE_DIR="$SRC_BAD" \
  VPSDAZI_INSTALL_PREFIX="$TMP/prefix-bad-first" bash "$INST_BAD" --no-run 2>&1)
RC=$?
if [ "$RC" -ne 0 ]; then ok "首次自检失败退出码非 0"; else bad "首次自检失败退出码非 0"; fi
assert_contains "首次自检失败报告撤销" "$OUT" "已撤销 current 与命令链接"
if [ ! -e "$TMP/prefix-bad-first/lib/ithte-vps/current" ] && [ ! -L "$TMP/prefix-bad-first/lib/ithte-vps/current" ]; then
  ok "首次自检失败无 current 残留"
else
  bad "首次自检失败无 current 残留"
fi
if [ ! -e "$TMP/prefix-bad-first/bin/vp" ] && [ ! -L "$TMP/prefix-bad-first/bin/vp" ]; then
  ok "首次自检失败无命令链接残留"
else
  bad "首次自检失败无命令链接残留"
fi

# ---------- 状态格式协调：不兼容拒绝切换不丢，兼容原样保留 ----------
STATE_TMP="$TMP/state-fmt"
mkdir -p "$STATE_TMP"
printf 'version=99\nstarted_at=2026-01-01T00:00:00Z\nmode=new\nstep.1.state=success_verified\n' > "$STATE_TMP/oneclick-progress.txt"
cp "$STATE_TMP/oneclick-progress.txt" "$TMP/progress-before.txt"
CUR_BEFORE=$(readlink "$LIB/current")
OUT=$(env VPSDAZI_TEST_MODE=1 VPSDAZI_SOURCE_DIR="$SRC_UP" VPSDAZI_STATE_DIR="$STATE_TMP" \
  VPSDAZI_INSTALL_PREFIX="$PREFIX" bash "$INST_UP" --no-run 2>&1)
RC=$?
if [ "$RC" -ne 0 ]; then ok "未来状态格式拒绝切换"; else bad "未来状态格式拒绝切换"; fi
assert_contains "未来状态格式说明不兼容" "$OUT" "状态格式不兼容"
assert_eq "未来状态格式 current 不变" "$CUR_BEFORE" "$(readlink "$LIB/current")"
if cmp -s "$TMP/progress-before.txt" "$STATE_TMP/oneclick-progress.txt"; then
  ok "未来状态格式进度文件原样保留不丢"
else
  bad "未来状态格式进度文件原样保留不丢"
fi
# 回滚同样受状态格式协调约束（上一版本登记支持到 v2，v99 拒绝）
OUT=$(env VPSDAZI_TEST_MODE=1 VPSDAZI_STATE_DIR="$STATE_TMP" \
  VPSDAZI_INSTALL_PREFIX="$PREFIX" bash "$INST_UP" --rollback 2>&1)
RC=$?
if [ "$RC" -ne 0 ]; then ok "未来状态格式回滚拒绝"; else bad "未来状态格式回滚拒绝"; fi
assert_eq "未来状态格式回滚拒绝 current 不变" "$CUR_BEFORE" "$(readlink "$LIB/current")"
# v2 兼容：切换成功且进度原样保留，切换前快照留存
printf 'version=2\nstarted_at=2026-01-01T00:00:00Z\nmode=new\nsnapshot=none\nbiz_listeners=unknown\nbiz_services=\nstep.1.state=success_verified\nend=1\n' > "$STATE_TMP/oneclick-progress.txt"
cp "$STATE_TMP/oneclick-progress.txt" "$TMP/progress-v2.txt"
OUT=$(env VPSDAZI_TEST_MODE=1 VPSDAZI_SOURCE_DIR="$SRC_UP" VPSDAZI_STATE_DIR="$STATE_TMP" \
  VPSDAZI_INSTALL_PREFIX="$PREFIX" bash "$INST_UP" --no-run 2>&1)
RC=$?
assert_eq "v2 状态格式切换成功" "0" "$RC"
if cmp -s "$TMP/progress-v2.txt" "$STATE_TMP/oneclick-progress.txt"; then
  ok "v2 进度切换后原样保留"
else
  bad "v2 进度切换后原样保留"
fi
SNAP=$(find "$LIB/state-snapshots" -name oneclick-progress.txt -print 2>/dev/null | head -n 1)
if [ -n "$SNAP" ] && cmp -s "$SNAP" "$TMP/progress-v2.txt"; then
  ok "切换前状态快照留存且内容一致"
else
  bad "切换前状态快照留存且内容一致"
fi
assert_file_contains "版本登记状态格式支持" \
  "$LIB/manifests/1.0.1.state-format" "state_format_max=2"

# 从未安装与已安装但没有上一版本分别报告。
OUT=$(env VPSDAZI_TEST_MODE=1 VPSDAZI_INSTALL_PREFIX="$TMP/prefix-empty" bash "$INST_UP" --rollback 2>&1)
assert_refused "未安装时回滚报错" "$?"
assert_contains "未安装时回滚说明原因" "$OUT" "未找到当前安装"
assert_absent "未安装时回滚不创建前缀" "$TMP/prefix-empty"

# ---------- 测试模式 tarball 来源 ----------
mkdir -p "$TMP/pkg/ithte-vps-$PIN"
cp -a "$SRC_UP"/. "$TMP/pkg/ithte-vps-$PIN/"
tar -czf "$TMP/pkg.tar.gz" -C "$TMP/pkg" "ithte-vps-$PIN"
OUT=$(env VPSDAZI_TEST_MODE=1 VPSDAZI_TARBALL_URL="file://$TMP/pkg.tar.gz" \
VPSDAZI_INSTALL_PREFIX="$TMP/prefix-tarball" bash "$INST_UP" --no-run 2>&1)
RC=$?
assert_eq "测试模式 tarball 安装退出码 0" "0" "$RC"
assert_eq "tarball 安装 current 正确" "versions/1.0.1" \
"$(readlink "$TMP/prefix-tarball/lib/ithte-vps/current")"

# 多个顶层目录、伪造目录以及特殊文件都不能混入安装包。
assert_bad_archive() {
  local name=$1 prefix="$TMP/bad-archive-$1" rc
  shift
  tar -czf "$TMP/bad.tar.gz" -C "$TMP/pkg" "$@" || exit 1
  env VPSDAZI_TEST_MODE=1 VPSDAZI_TARBALL_URL="file://$TMP/bad.tar.gz" \
    VPSDAZI_INSTALL_PREFIX="$prefix" timeout 20 bash "$INST_UP" --no-run > "$TMP/$name.log" 2>&1
  rc=$?
  assert_refused "$name 安装包被拒绝" "$rc"
  assert_absent "$name 不产生 current" "$prefix/lib/ithte-vps/current"
  assert_absent "$name 不产生 vp" "$prefix/bin/vp"
}
mkdir "$TMP/pkg/.extra"
assert_bad_archive 多顶层 "ithte-vps-$PIN" .extra
assert_bad_archive 伪造目录 --transform="s/ithte-vps-$PIN/ithte-vps-main/" "ithte-vps-$PIN"
assert_bad_archive 上游包 --transform="s/ithte-vps-$PIN/vpsdazi-$PIN/" "ithte-vps-$PIN"
mkfifo "$TMP/pkg/ithte-vps-$PIN/core/pipe" || exit 1
assert_bad_archive FIFO "ithte-vps-$PIN"
rm "$TMP/pkg/ithte-vps-$PIN/core/pipe"
ln -s ../../outside "$TMP/pkg/ithte-vps-$PIN/bin/ext"
assert_bad_archive 软链接 "ithte-vps-$PIN"

# ---------- 下载来源与本地安装 ----------
# curl 只记录参数，固定返回下载失败。root 容器验证正式通道不接受来源覆盖，
# 普通 CI 账号用没有来源覆盖的测试模式走相同固定下载分支，并单独验证 root 门禁。
STUB="$TMP/stubbin"
mkdir -p "$STUB"
cat > "$STUB/curl" <<'STUB_EOF'
#!/usr/bin/env bash
printf '%s\n' "$@" >> "$CURL_LOG"
exit 22
STUB_EOF
chmod +x "$STUB/curl"
CUR_BEFORE=$(readlink "$LIB/current")
chmod go-w "$PREFIX" "$PREFIX/lib" "$LIB" "$LIB/versions" "$PREFIX/bin"
# 即使安装器改用绝对路径，正式模式模拟也不能写系统目录。
sed -e "s|/var/lib/ithte-vps|$TMP/production-state|g" -e "s|/usr/local|$TMP/production-prefix|g" \
  -e "s|command curl -q|\"$STUB/curl\" -q|g" \
  "$INST_UP" > "$TMP/production.sh"
if ! grep -qF "$STUB/curl" "$TMP/production.sh"; then
  bad "未替换正式下载命令，中止离线测试"
  exit 1
fi
if [ "$EUID" -eq 0 ]; then
  download_mode=(-u VPSDAZI_TEST_MODE VPSDAZI_SOURCE_DIR="$SRC_UP" \
    VPSDAZI_TARBALL_URL=https://example.invalid/evil.tar.gz)
else
  download_mode=(VPSDAZI_TEST_MODE=1)
fi
OUT=$(env "${download_mode[@]}" VPSDAZI_INSTALL_PREFIX="$PREFIX" \
  CURL_LOG="$TMP/curl.log" PATH="$STUB:$PATH" bash "$TMP/production.sh" --no-run 2>&1)
RC=$?
assert_refused "固定版本下载失败时安装中止" "$RC"
URL="https://codeload.github.com/ithtelab/ithte-vps/tar.gz/$PIN"
assert_contains "打印写死的固定地址" "$OUT" "$URL"
if [ "$EUID" -eq 0 ]; then
  assert_contains "非测试模式说明已忽略 SOURCE_DIR" "$OUT" "已忽略 VPSDAZI_SOURCE_DIR"
  assert_contains "非测试模式说明已忽略 TARBALL_URL" "$OUT" "已忽略 VPSDAZI_TARBALL_URL"
  assert_not_contains "非测试模式不打印测试横幅" "$OUT" "VPSDAZI_TEST_MODE=1"
fi
assert_eq "curl 实际收到唯一固定下载地址" "$URL" "$(grep -E '^https?://' "$TMP/curl.log")"
assert_not_contains "curl 没收到环境变量里的地址" "$(cat "$TMP/curl.log")" "example.invalid"
assert_eq "下载失败后 current 不变" "$CUR_BEFORE" "$(readlink "$LIB/current")"

# 未发布候选禁止远程安装，仍能离线 --local 逐文件校验。
sed 's/^VPSDAZI_PIN_COMMIT=.*/VPSDAZI_PIN_COMMIT="UNPUBLISHED"/' "$TMP/production.sh" > "$TMP/install-nopin.sh"
OUT=$(env "${download_mode[@]}" VPSDAZI_INSTALL_PREFIX="$TMP/prefix-nopin" \
  CURL_LOG="$TMP/curl-nopin.log" PATH="$STUB:$PATH" bash "$TMP/install-nopin.sh" --no-run 2>&1)
RC=$?
assert_refused "PIN 占位时拒绝远程安装" "$RC"
assert_contains "PIN 占位时说明原因" "$OUT" "固定提交号尚未填入"
assert_absent "PIN 占位时没有尝试下载" "$TMP/curl-nopin.log"
cp "$TMP/install-nopin.sh" "$SRC_UP/install.sh"
OUT=$(env VPSDAZI_TEST_MODE=1 VPSDAZI_INSTALL_PREFIX="$TMP/prefix-local" \
  CURL_LOG="$TMP/curl-local.log" PATH="$STUB:$PATH" bash "$SRC_UP/install.sh" --local --no-run 2>&1)
RC=$?
assert_eq "--local 可安装未发布候选" "0" "$RC"
assert_absent "--local 不联网" "$TMP/curl-local.log"
assert_eq "--local 安装后 vp 可执行" "iThte VPS 1.0.1" "$("$TMP/prefix-local/bin/vp" --version)"

# ---------- 必须 root：默认和自定义安装位置均不得绕过 ----------
# 从标准输入喂入安装器副本，nobody 无须访问仓库或打开测试目录。
NONROOT=()
if [ "$EUID" -eq 0 ]; then NONROOT=(runuser -u nobody --); fi
if [ "$EUID" -ne 0 ] || { command -v runuser >/dev/null && runuser -u nobody -- id -u >/dev/null 2>&1; }; then
  for gate in default custom local rollback; do
    gate_env=(-u VPSDAZI_TEST_MODE -u VPSDAZI_INSTALL_PREFIX)
    gate_args=(--no-run)
    if [ "$gate" != default ]; then gate_env+=(VPSDAZI_INSTALL_PREFIX="$TMP/prefix-denied"); fi
    case "$gate" in local) gate_args+=(--local) ;; rollback) gate_args=(--rollback) ;; esac
    OUT=$("${NONROOT[@]}" env "${gate_env[@]}" HOME="$TMP/home" \
      bash -s -- "${gate_args[@]}" < "$TMP/install-nopin.sh" 2>&1)
    RC=$?
    assert_eq "非 root $gate 退出码 1" "1" "$RC"
    assert_contains "非 root $gate 直接提示 sudo -i" "$OUT" "[错误] 必须以 root 用户运行此脚本！请先执行 sudo -i"
    assert_not_contains "非 root $gate 不下载" "$OUT" "下载固定版本"
  done
  assert_absent "非 root 自定义前缀不写入" "$TMP/prefix-denied"
else
  echo "跳过：当前环境无法以非 root 身份运行安装器，root 门禁只查文案"
fi
assert_file_contains "安装器含 root 门禁文案" "$REPO_DIR/install.sh" "[错误] 必须以 root 用户运行此脚本！请先执行 sudo -i"
assert_file_contains "主菜单含 root 门禁文案" "$REPO_DIR/bin/vpsdazi" "[错误] 必须以 root 用户运行此脚本！请先执行 sudo -i"

# ---------- --help ----------
OUT=$(bash "$REPO_DIR/install.sh" --help 2>&1)
RC=$?
assert_eq "--help 退出码 0" "0" "$RC"
assert_contains "--help 说明 --local" "$OUT" "--local"
assert_contains "--help 说明 --no-run" "$OUT" "--no-run"
assert_contains "--help 说明 --rollback" "$OUT" "--rollback"


# 独立安装不得给上游 5.1.1 补登记或据此回滚。全历史克隆额外验证真实旧树。
LEGACY_PREFIX="$TMP/prefix-legacy"
cp -a "$PREFIX" "$LEGACY_PREFIX" || exit 1
LEGACY_LIB="$LEGACY_PREFIX/lib/ithte-vps"
LEGACY_TREE="$LEGACY_LIB/versions/5.1.1"
mkdir -p "$LEGACY_TREE/bin"
# shellcheck disable=SC2016 # 未登记入口只有被错误调用时才展开变量
printf '#!/bin/sh\n: > "$VPSDAZI_INSTALL_PREFIX/called"\necho vpsdazi 5.1.1\n' > "$LEGACY_TREE/bin/vpsdazi"
cp "$LEGACY_TREE/bin/vpsdazi" "$LEGACY_TREE/bin/vp"
chmod +x "$LEGACY_TREE/bin/vpsdazi" "$LEGACY_TREE/bin/vp"
ln -sfn versions/5.1.1 "$LEGACY_LIB/previous"
reject_legacy_rollback() {
  local rc
  env VPSDAZI_TEST_MODE=1 VPSDAZI_INSTALL_PREFIX="$LEGACY_PREFIX" \
    bash "$INST_UP" --rollback > "$TMP/legacy.log" 2>&1
  rc=$?
  assert_refused "$1 拒绝导入上游版本" "$rc"
  assert_absent "$1 不补登记旧清单" "$LEGACY_LIB/manifests/5.1.1.manifest"
  assert_absent "$1 不执行未登记的旧入口" "$LEGACY_PREFIX/called"
  assert_eq "$1 保留当前版本" "versions/1.0.1" "$(readlink "$LEGACY_LIB/current")"
  assert_eq "$1 保留旧版本链接" "versions/5.1.1" "$(readlink "$LEGACY_LIB/previous")"
}
reject_legacy_rollback "伪造 5.1.1"
LEGACY_COMMIT=aeb0068fb38e8b5f14a13155f7732f2e83aae1ac
if GIT_NO_LAZY_FETCH=1 git -C "$REPO_DIR" cat-file -e "$LEGACY_COMMIT^{commit}" 2>/dev/null; then
  mv "$LEGACY_TREE" "$TMP/legacy-synthetic" || exit 1
  mkdir "$LEGACY_TREE"
  git -C "$REPO_DIR" archive "$LEGACY_COMMIT" -- bin core catalog docs scripts README.md LICENSE \
    > "$TMP/legacy.tar" || exit 1
  tar -xf "$TMP/legacy.tar" -C "$LEGACY_TREE" || exit 1
  reject_legacy_rollback "上游原版 5.1.1"
fi

# 安装锁并发：父进程确保持锁，子进程不继承描述符，不靠 sleep 碰时序。
LOCK_TMP="$TMP/lock-prefix"
mkdir -p "$LOCK_TMP/lib/ithte-vps"
exec 9>"$LOCK_TMP/lib/ithte-vps/.install.lock" || exit 1
flock -n 9 || exit 1
OUT=$(VPSDAZI_TEST_MODE=1 VPSDAZI_INSTALL_PREFIX="$LOCK_TMP" \
  timeout 20 bash "$SRC_UP/install.sh" --local --no-run 9>&- 2>&1); RC=$?
exec 9>&-
assert_refused "安装锁并发拒绝" "$RC"
assert_contains "安装锁说明原因" "$OUT" "另一安装正在进行"
assert_absent "安装锁冲突时不切换版本" "$LOCK_TMP/lib/ithte-vps/current"

# ---------- 7.0.1 回归：F1 执行权限 / C9 清理规范化 / C10 锁软链接 ----------
# F1：入口丢 +x 后同版本重装应恢复执行权限并直接执行自检
V701_PREFIX="$TMP/prefix-v701"
OUT=$(env VPSDAZI_TEST_MODE=1 VPSDAZI_SOURCE_DIR="$SRC1" \
  VPSDAZI_INSTALL_PREFIX="$V701_PREFIX" bash "$INST1" --no-run 2>&1); RC=$?
assert_eq "F1 首次安装退出码 0" "0" "$RC"
chmod -x "$V701_PREFIX/lib/ithte-vps/versions/1.0.0/bin/vp"
OUT=$(env VPSDAZI_TEST_MODE=1 VPSDAZI_SOURCE_DIR="$SRC1" \
  VPSDAZI_INSTALL_PREFIX="$V701_PREFIX" bash "$INST1" --no-run 2>&1); RC=$?
assert_eq "F1 丢+x同版本重装退出码 0" "0" "$RC"
if [ -x "$V701_PREFIX/lib/ithte-vps/versions/1.0.0/bin/vp" ]; then
  ok "F1 内容验过后恢复执行权限"
else bad "F1 内容验过后恢复执行权限"; fi
VER=$("$V701_PREFIX/bin/vp" --version 2>/dev/null); RC=$?
assert_eq "F1 装好命令可直接执行" "0" "$RC"
assert_contains "F1 直接执行报版本" "$VER" "1.0.0"
# 自检不用 bash 绕执行权限（静态断言：self_check/verify 无 bash 入口）
# shellcheck disable=SC2016 # 字面匹配源码
if sed -n '/^verify_tree()/,/^switch_current()/p' "$REPO_DIR/install.sh" | grep -Eq 'bash "\$(vdir|dir)/bin/vp"'; then
  bad "F1 自检直接执行不绕+x"
else ok "F1 自检直接执行不绕+x"; fi
assert_eq "F1 恢复执行权限不产生修复目录" "" \
  "$(find "$V701_PREFIX/lib/ithte-vps/versions" -maxdepth 1 -name '*.repair-*' -print)"
# C9：通过真实安装连续生成两份已登记修复版，并检查清理边界。
C9_LIB="$V701_PREFIX/lib/ithte-vps"
C9_SRC="$TMP/src-c9"
C9_INST="$TMP/install-c9.sh"
make_source "$C9_SRC"
printf 'second-repair\n' >> "$C9_SRC/README.md"
make_installer "$C9_SRC" "$C9_INST"
install_c9() {
  env VPSDAZI_TEST_MODE=1 VPSDAZI_SOURCE_DIR="$1" VPSDAZI_INSTALL_PREFIX="$V701_PREFIX" \
    bash "$2" --no-run > "$TMP/c9.log" 2>&1
}
install_c9 "$SRC2" "$INST2"
assert_eq "C9 生成第一份已登记修复版" "0" "$?"
C9_OLD=$(readlink "$C9_LIB/current")
install_c9 "$C9_SRC" "$C9_INST"
assert_eq "C9 生成第二份已登记修复版" "0" "$?"
C9_KEEP=$(readlink "$C9_LIB/current")
for rel in "$C9_OLD" "$C9_KEEP"; do
  case "$rel" in
    versions/1.0.0.repair-*) ok "C9 修复目录 $rel 已生成" ;;
    *) bad "C9 修复目录名不正确，实际 $rel"; exit 1 ;;
  esac
  assert_file_contains "C9 $rel 的清单包含 vp" "$C9_LIB/manifests/${rel#versions/}.manifest" "bin/vp "
done
assert_eq "C9 第一个修复版在升级前仍是 previous" "$C9_OLD" "$(readlink "$C9_LIB/previous")"
assert_file_contains "C9 第一个修复版内容可用" "$C9_LIB/$C9_OLD/README.md" "same-version-marker"
C9_UNKNOWN="$C9_LIB/versions/0.9.0.repair-aaaaaaaaaaaa"
mkdir -p "$C9_UNKNOWN"
printf 'not registered\n' > "$C9_UNKNOWN/marker"
# 与 current 形式相近但路径越界的链接，不能触发清理或激活。
ln -sfn "versions/../$C9_KEEP" "$C9_LIB/current"
install_c9 "$SRC_UP" "$INST_UP"
assert_refused "C9 不能规范化 current 时拒绝升级" "$?"
assert_eq "C9 拒绝时不重写 current" "versions/../$C9_KEEP" "$(readlink "$C9_LIB/current")"
assert_file_contains "C9 拒绝时不清理 previous" "$C9_LIB/$C9_OLD/README.md" "same-version-marker"
# 正常的 ./ 和尾斜杠则可规范化，清理只移除已不在用且内容一致的登记目录。
ln -sfn "versions/./${C9_KEEP#versions/}/" "$C9_LIB/current"
install_c9 "$SRC_UP" "$INST_UP"
assert_eq "C9 versions/./x/ 升级成功" "0" "$?"
assert_eq "C9 previous 规范化为 versions/x" "$C9_KEEP" "$(readlink "$C9_LIB/previous")"
assert_file_contains "C9 清理保留 previous 修复版" "$C9_LIB/$C9_KEEP/README.md" "second-repair"
assert_absent "C9 清理已登记且完整的历史修复版" "$C9_LIB/$C9_OLD"
assert_file_contains "C9 清理保留未登记的同名目录" "$C9_UNKNOWN/marker" "not registered"
assert_eq "C9 清理后新版可用" "iThte VPS 1.0.1" "$("$V701_PREFIX/bin/vp" --version)"

# C10：安装目录链软链接抢锁前拒绝，不在链接目标建锁（安装+回滚）
V701_LINK_PREFIX="$TMP/prefix-v701-link"
V701_LINK_TARGET="$TMP/prefix-v701-target"
mkdir -p "$V701_LINK_PREFIX" "$V701_LINK_TARGET"
ln -s "$V701_LINK_TARGET" "$V701_LINK_PREFIX/lib"
OUT=$(env VPSDAZI_TEST_MODE=1 VPSDAZI_SOURCE_DIR="$SRC1" \
  VPSDAZI_INSTALL_PREFIX="$V701_LINK_PREFIX" bash "$INST1" --no-run 2>&1); RC=$?
if [ "$RC" -ne 0 ]; then ok "C10 目录链软链接拒绝安装"; else bad "C10 目录链软链接拒绝安装"; fi
assert_contains "C10 软链接拒绝明说" "$OUT" "软链接"
if [ -e "$V701_LINK_TARGET/ithte-vps/.install.lock" ]; then
  bad "C10 不穿透软链接建锁"
else ok "C10 不穿透软链接建锁"; fi
OUT=$(env VPSDAZI_TEST_MODE=1 VPSDAZI_INSTALL_PREFIX="$V701_LINK_PREFIX" bash "$INST1" --rollback 2>&1); RC=$?
if [ "$RC" -ne 0 ]; then ok "C10 回滚路径软链接拒绝"; else bad "C10 回滚路径软链接拒绝"; fi
if [ -e "$V701_LINK_TARGET/ithte-vps/.install.lock" ]; then
  bad "C10 回滚不穿透软链接建锁"
else ok "C10 回滚不穿透软链接建锁"; fi
# C10：锁文件本身是软链接拒绝且不写穿目标
V701_LOCK_PREFIX="$TMP/prefix-v701-locklink"
mkdir -p "$V701_LOCK_PREFIX/lib/ithte-vps"
printf 'victim\n' > "$TMP/v701-victim.txt"
ln -s "$TMP/v701-victim.txt" "$V701_LOCK_PREFIX/lib/ithte-vps/.install.lock"
OUT=$(env VPSDAZI_TEST_MODE=1 VPSDAZI_SOURCE_DIR="$SRC1" \
  VPSDAZI_INSTALL_PREFIX="$V701_LOCK_PREFIX" bash "$INST1" --no-run 2>&1); RC=$?
if [ "$RC" -ne 0 ]; then ok "C10 锁软链接拒绝"; else bad "C10 锁软链接拒绝"; fi
assert_eq "C10 锁软链接不写穿目标" "victim" "$(cat "$TMP/v701-victim.txt")"

# 同名 vp 属于用户时，不执行、不替换，断开的软链接也属于冲突。
for occupant in regular symlink dangling fifo; do
  conflict="$TMP/conflict-$occupant"
  mkdir -p "$conflict/bin"
  # shellcheck disable=SC2016 # 在占位命令被误执行时才展开
  printf '#!/bin/sh\n: > "$VPSDAZI_INSTALL_PREFIX/called"\necho iThte VPS 1.0.0\n' > "$conflict/user-vp"
  chmod +x "$conflict/user-vp"
  cp "$conflict/user-vp" "$conflict/original"
  case "$occupant" in
    regular) cp -p "$conflict/user-vp" "$conflict/bin/vp" ;;
    symlink) ln -s ../user-vp "$conflict/bin/vp" ;;
    dangling) ln -s ../missing "$conflict/bin/vp" ;;
    fifo) mkfifo "$conflict/bin/vp" ;;
  esac
  inode=$(stat -c '%d:%i:%f' "$conflict/bin/vp") || exit 1
  env VPSDAZI_TEST_MODE=1 VPSDAZI_INSTALL_PREFIX="$conflict" VPSDAZI_SOURCE_DIR="$SRC1" \
    timeout 15 bash "$INST1" --no-run > "$TMP/conflict.log" 2>&1
  assert_refused "入口冲突 $occupant 拒绝安装" "$?"
  assert_eq "入口冲突 $occupant 保留已有对象" "$inode" "$(stat -c '%d:%i:%f' "$conflict/bin/vp")"
  assert_absent "入口冲突 $occupant 不执行未知入口" "$conflict/called"
  assert_absent "入口冲突 $occupant 不切换版本" "$conflict/lib/ithte-vps/current"
  if cmp -s "$conflict/original" "$conflict/user-vp" &&
     { [ "$occupant" != regular ] || cmp -s "$conflict/original" "$conflict/bin/vp"; }; then
    ok "入口冲突 $occupant 保留原文件内容"
  else bad "入口冲突 $occupant 保留原文件内容"; fi
done

# 来源内的脚本是链接时，不能在校验前 chmod 写穿外部文件。
cp -a "$SRC1" "$TMP/source-link" || exit 1
printf 'outside\n' > "$TMP/external-script"
chmod 600 "$TMP/external-script"
ln -s "$TMP/external-script" "$TMP/source-link/scripts/extra.sh"
env VPSDAZI_TEST_MODE=1 VPSDAZI_INSTALL_PREFIX="$TMP/source-link-prefix" \
  VPSDAZI_SOURCE_DIR="$TMP/source-link" bash "$INST1" --no-run > "$TMP/source-link.log" 2>&1
assert_refused "来源脚本软链接拒绝" "$?"
assert_eq "来源脚本软链接不写穿权限" "600" "$(stat -c '%a' "$TMP/external-script")"
assert_eq "来源脚本软链接不写穿内容" "outside" "$(cat "$TMP/external-script")"
assert_absent "来源脚本软链接不切换版本" "$TMP/source-link-prefix/lib/ithte-vps/current"
assert_eq "原版命令在安装、修复和回滚后不变" "upstream command" "$(cat "$PREFIX/bin/vpsdazi")"
assert_eq "原版目录在安装、修复和回滚后不变" "upstream installation" "$(cat "$PREFIX/lib/vpsdazi/marker")"

echo "----------------------------------------"
echo "test-install：通过 $PASS，失败 $FAIL"
if [ "$FAIL" -eq 0 ]; then
exit 0
fi
exit 1
