#!/usr/bin/env bash
# iThte VPS · 由 scripts/build-installer.sh 生成。修改安装逻辑请编辑 scripts/install-engine.sh。
# 首次安装信任从 GitHub 经 HTTPS 获取的本文件。固定提交和内嵌 SHA-256 清单
# 用来核对安装内容。更新时 release.tsv 还会校验安装器本身。两者来自同一仓库，
# 未提供独立签名，无法防范仓库或发布账号失陷。
# 最外层命令组完整解析后才执行，避免下载不完整时提前修改机器。
{
VPSDAZI_RELEASE_VERSION="1.1.0"
VPSDAZI_PIN_COMMIT="430181374a925221c1c9d7832bdfd447a5182ac5"
MANIFEST_TEXT=$(/bin/cat <<'__VPSDAZI_MANIFEST_EOF__'
__MANIFEST_BEGIN__
LICENSE 2fb99e49d877c23706f49c270297f9e3429089c61b93043ef4f4a9cd0cfc7cf7
README.md 72d5f95d79f8d00f67e40df75a8b51599a60d54848d9ddef94930b479fd02c87
bin/vp 9a3705c2285d342c839a55856baa65484c8db4cf22368bc5a89b8b4b6e1b6829
bin/vpsdazi 3b8868d7b9c14131d7c6d8fd00bad8198456e48611960bb85119c932685dde78
catalog/cloudmonitor.tsv e1180dfa81c68535f2805f5a7aee9a9e640c0a9b04539cfc7c72e87136988712
catalog/locks.tsv 56c301931f0c0bd9df3901b9bff0464ff4f9d8e93ca8bf5e6e81f556eb2ee863
catalog/tools.tsv be00478865a726fc208dd2a64649321aee0c9d46a4b448d102205e9625ec6e91
core/cloud-maintenance.sh 7d738d6b7fc85c9d9f76850686d7e2606ab928dbc2f8f421a08ea2d427899ed8
core/cloud.sh 70a3fdbf969e997ce5950453d4697cb2ce765ca7eb422bead03a89943046aec9
core/commands.sh e1f936f06ac552eb4009fe0b7a3e7a17995ec7b1362d986880240a2e90df2751
core/detect.sh 464ac85e64dd8e2f5b80f4b040aa7c9f5f24f0204d2d4ab69555f2df2c044310
core/diagnostics.sh 2ddcd4412a77b89943093259a57585c0f8f292bcce37b94c07a3740110a0a70b
core/exec.sh 1e534d48e6adbe4b0550a314185ee355e4088a1b96a22b5d0a7cfcd44adae98b
core/release.sh 6419970fc884cf5a8513c6634010034ac7c15284716d7c1d6af168957b4c76dc
core/rules.sh b8e45b1b0efe576cdc7b0c66bb349214b5a3fc87d0b4d99b74cfb89025b8f911
core/state.sh bc409a91858be5a0d36f7722601f67df6d90f0a3e043b57a6bb6417040cd1f8a
core/toolbox.sh 4920c102410e233165f2971e329d18684ab805b4a222802524bf4851fe052974
core/tools-containers.sh ebeb1326402ecc38fe526d463d516e5b3d928eef32be424b8e6c8d782c36794f
core/tools-docker-cli.sh 84da9dcd8ab7a15b5c7f4cb782d7889fa9c6d7efb6b3e5b7db0f914186432f5e
core/tools-library.sh 41800073bd0b37621658e650abf7a58f2ef3351d090bdf18a2f7856d2f4149d8
core/tools-runtime.sh 9162c9b0d83d12be9258349c4c51ea873dbdfd6be53786a746db7c98b452e1fe
core/tools-terminal.sh 73e056fc631edf95acd07d8b6c40bfea6936a4d261628279492080434f48e40d
core/ui.sh 6b1f18911cd98cd637402a3be812df4fa307fcd878fdf5778c29cca733871247
core/vp.sh 58263d4843560c9abc7f3ee4a769ddb5797da8aa6d6dd879c3ad429560059072
docs/ONECLICK_DESIGN.md 04c865a94cfd73fb9383b8fe6f4d5eb2e972012f2f2d8aeba87beb3799df8874
docs/TEST_MATRIX.md 7fafdd1900298079ea8529f60950912a9175cd5af398dd1339c063408b383230
docs/V6_HANDOFF.md d0b1f9062ea641f16511318660a6054439fefb7f629b8d929dd484aae7d176ea
docs/beginner-guide.md a3c6c24a0701f33a2429ea654b6ff427cea36d6a083481cc7c6c207b314d8207
docs/history/audit-v201.md e245237a8ebeb8de9bf7b578789a37fcc101436834c4e85ef420cd8bafb21a86
docs/history/handoff.md 5907fd3c971ed54b218b67bd0f46b25c38854d682d8a098b416279e0e69d4ef3
docs/history/roadmap.md 487b9570c122c683504dc189c2ad4e8a399b33c07ed9e8d7f8deb8b3ccd9d99f
docs/history/security-model.md 94ce544c338a0e1cd36264e25de0f38c86b1d5824884c6b10a7d0c458427090f
docs/history/tool-selection.md ba389e07fa4e9d371567fbfee31946a22fa8fe45e74e89283d2bf7711de62c97
docs/history/tool-source-audit.md 588612548bf27079a19a6920c7c3895da66ef716edb89ea330fe4ffaf17687fb
docs/recovery-guide.md 1b9215187e5ddfc28ff16cc29f98d0e8d64c47b8797846af069f9b11b4bd5ced
scripts/build-installer.sh 21b6eda00f4cba5d9114e52f2187d8617333e92b638d47eb0a6016803cad475d
scripts/check-release.sh ac2fc88ad3dccf90104635bddd6f430f39af1fd1ef9c3f0f2c3b8923c008121d
scripts/check-upstreams.sh b13970c6fccf14047578db768bf236ce621e60dff6694e5f1e2b4ae4976ed114
scripts/cloud-state.sh 2878535723b12bab449346905d8b1011775ffae7edf69d498c9504b1966408a5
scripts/gen-manifest.sh 8d5247099a2da4f667f8f569e75d32c7b8bdcbe332b21ae763488d463a5b7641
scripts/install-engine.sh e165a5f2642ef7685eb78428d6daa1bb2824eed2aa9cf81883d9916d53be9b0c
scripts/test-safety-net.sh 91906cf2cdb7a82e84c1bad13e4d3b97d3b3293cd9358b3449951f13f16041d0
__MANIFEST_END__
__VPSDAZI_MANIFEST_EOF__
) || exit 1

#!/usr/bin/env bash
# iThte VPS 安装事务。安装时由 build-installer.sh 嵌入发行记录和逐文件清单。
# 本机 vp rollback / uninstall 复用此文件，离线管理不依赖网络或原始下载脚本。
set -euo pipefail
unset BASH_ENV ENV CDPATH GLOBIGNORE TAR_OPTIONS
umask 022
die() { printf '%s\n' "$1" >&2; exit 1; }
TEST_MODE=0
CALLER_PATH=${PATH:-}
if [[ ${VPSDAZI_TEST_MODE:-} == 1 ]]; then
  TEST_MODE=1
else
  export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
  unset TMPDIR
fi
ACTION=install
LOCAL_INSTALL=0
FROM=""
for arg in "$@"; do
  case "$arg" in
    --no-run) ;; # 默认安装完成后返回当前 shell
    --local) LOCAL_INSTALL=1 ;;
    --rollback|--uninstall)
      [[ $ACTION == install ]] || die '不能同时指定多个管理操作。'
      ACTION=${arg#--} ;;
    --from=*) FROM=${arg#--from=} ;;
    --help|-h)
      cat <<'HELP'
iThte VPS  ·  安装与维护
  bash install.sh             下载固定版本，核对清单并安装，完成后输入 vp
  bash install.sh --local     使用当前发行包，离线校验并安装
  bash install.sh --no-run    兼容参数，默认安装后不自动进入菜单
  bash install.sh --rollback  核验本机上一版本，确认后回退
  日常管理  vp update --check / vp update / vp rollback / vp uninstall
安装目录 /usr/local/lib/ithte-vps，启动命令 /usr/local/bin/vp。请先执行 sudo -i。
HELP
      exit 0 ;;
    *) echo "不认识的参数：$arg。使用 --help 查看用法。" >&2; exit 2 ;;
  esac
done
if (( TEST_MODE == 0 && EUID != 0 )); then
  die '[错误] 必须以 root 用户运行此脚本！请先执行 sudo -i'
fi
require_commands() {
  local dep
  for dep in "$@"; do
    command -v "$dep" >/dev/null 2>&1 || die "缺少命令 $dep，请先安装对应软件包。"
  done
}
require_commands realpath readlink sha256sum cmp flock mktemp stat find sort grep sed awk
PREFIX=${VPSDAZI_INSTALL_PREFIX:-/usr/local}
if (( TEST_MODE )); then
  [[ $PREFIX != /usr/local && $PREFIX != /usr ]] || die '测试模式只允许使用独立的临时前缀。'
  echo 'VPSDAZI_TEST_MODE=1：使用隔离前缀和测试来源，仍逐文件校验。'
fi
[[ $PREFIX == /* && $PREFIX != / && $PREFIX != *$'\n'* && $PREFIX == "$(realpath -ms -- "$PREFIX")" ]] ||
  die '安装前缀必须是规范的绝对路径。'
LIB_DIR="$PREFIX/lib/ithte-vps"
BIN_DIR="$PREFIX/bin"
BIN_LINK="$BIN_DIR/vp"
COMMAND_TARGET='../lib/ithte-vps/current/bin/vp'
MANIFEST_DIR="$LIB_DIR/manifests"
if (( TEST_MODE )) && [[ -n ${VPSDAZI_STATE_DIR:-} ]]; then
  STATE_DIR=$VPSDAZI_STATE_DIR
elif [[ $PREFIX == /usr/local ]]; then
  STATE_DIR=/var/lib/ithte-vps/state
else
  STATE_DIR="$PREFIX/var/lib/ithte-vps/state"
fi
if [[ $ACTION == install ]]; then
  [[ ${VPSDAZI_RELEASE_VERSION:-} =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && -n ${MANIFEST_TEXT:-} ]] ||
    die '缺少安装清单，请使用根目录生成的 install.sh。'
  VERSION_DIR="$LIB_DIR/versions/$VPSDAZI_RELEASE_VERSION"
elif (( LOCAL_INSTALL )); then
  die '--local 仅用于安装。'
fi
TMP=""
STAGING=""
SWITCH_PENDING=0
OLD_CURRENT_REL=""
OLD_PREVIOUS_REL=""
OLD_BIN=""
cleanup() {
  local rc=$?
  trap - EXIT
  if (( SWITCH_PENDING )); then
    if ! restore_links "$OLD_CURRENT_REL" "$OLD_PREVIOUS_REL"; then
      echo "切换中断，未能完整恢复。请核对 $LIB_DIR/current 和 $BIN_LINK。" >&2
    fi
    rc=1
  fi
  if [[ -n $STAGING && -d $STAGING ]]; then rm -rf -- "$STAGING"; fi
  if [[ -n $TMP && -d $TMP ]]; then rm -rf -- "$TMP"; fi
  exit "$rc"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP

# 只在同一文件系统上原子替换。临时链接放在私有目录，禁止清理可预测的同名文件。
atomic_link() {
  local tmp_link
  tmp_link=$(mktemp -d -- "${2%/*}/.vp-link.XXXXXXXX") || return 1
  if ! ln -s -- "$1" "$tmp_link/link" || ! mv -fT -- "$tmp_link/link" "$2"; then
    rm -rf -- "$tmp_link"
    return 1
  fi
  rmdir -- "$tmp_link"
}

# 把 current/previous 的链接目标规范成相对 LIB_DIR 的 versions/<名>
# 形式。只接受版本目录布局内的单层目标，其他一律拒绝，避免误删
# 或误切。versions/x/、versions/./x、versions//x 与绝对路径写法
# 都规范成 versions/x，清理比对才不会把 previous 误判成历史目录。
normalize_version_target() {
  # $1 readlink 原始目标；成功时打印 versions/<名>，失败返回 1
  local rest seg name=""
  case "$1" in
    versions/*) rest="${1#versions/}" ;;
    "$LIB_DIR"/versions/*) rest="${1#"$LIB_DIR"/versions/}" ;;
    *) return 1 ;;
  esac
  while [ -n "$rest" ]; do
    case "$rest" in
      */*) seg="${rest%%/*}"; rest="${rest#*/}" ;;
      *) seg="$rest"; rest="" ;;
    esac
    case "$seg" in
      ''|.) continue ;;
      ..) return 1 ;;
    esac
    # 版本目录只有一层：versions/x/y 不是版本目录布局，拒绝
    [ -z "$name" ] || return 1
    name="$seg"
  done
  [[ $name =~ ^[0-9]+\.[0-9]+\.[0-9]+(\.(repair|bak)-[a-zA-Z0-9_-]+)?$ ]] || return 1
  printf 'versions/%s\n' "$name"
}

# 版本目录名 -> 版本号（修复/备份目录带后缀，剥掉后缀才是版本号）。
version_of_rel() {
  local b
  b=$(basename "$1")
  b=${b%%.repair-*}
  b=${b%%.bak-*}
  printf '%s\n' "$b"
}
version_label_of() {
  local v
  v=$(version_of_rel "$1")
  case "$v" in
    [0-9]*.[0-9]*.[0-9]*) printf 'iThte VPS %s\n' "$v" ;;
    *) printf '%s\n' "$(basename "$1")" ;;
  esac
}

# ---- 每版本校验清单登记与安装状态（安装器侧格式，版本化） ----
# 安装成功（或已是当前版本）时把该版本的 MANIFEST 登记到
# $LIB_DIR/manifests/<版本目录名>.manifest，之后 --rollback 靠它
# 核对旧版完整性；没有登记清单的旧版拒绝自动回滚，不假装可信。
# $LIB_DIR/install-state 记录 format=1 的 current/previous 快照，
# 只作记录与诊断，切换决策以 current/previous 软链接为准。
manifest_path_for_rel() { printf '%s/%s.manifest\n' "$MANIFEST_DIR" "$(basename "$1")"; }

ensure_manifest_dir() {
  if [ -L "$MANIFEST_DIR" ]; then
    die "$MANIFEST_DIR 是软链接，布局不认识，停止安装，没有改动现有安装。"
  fi
  (umask 022; mkdir -p "$MANIFEST_DIR") || die "无法创建清单登记目录 $MANIFEST_DIR，停止安装，现有安装未改动。"
  if [ "$(id -u)" -eq 0 ] && [ "$(stat -c %u "$MANIFEST_DIR")" != 0 ]; then
    die "清单登记目录属主不是 root（$MANIFEST_DIR），停止安装，现有安装未改动。"
  fi
}

store_manifest_for_rel() {
  # $1 版本相对路径 $2 清单文件；原子登记，失败返回 1
  local dest tmp_m
  ensure_manifest_dir
  dest=$(manifest_path_for_rel "$1")
  tmp_m=$(mktemp "$MANIFEST_DIR/.manifest.XXXXXX") || return 1
  if ! cat "$2" > "$tmp_m"; then rm -f "$tmp_m"; return 1; fi
  chmod 644 "$tmp_m" 2>/dev/null || { rm -f "$tmp_m"; return 1; }
  mv -T "$tmp_m" "$dest" || { rm -f "$tmp_m"; return 1; }
}

write_install_state() {
  # $1 current 相对路径 $2 previous 相对路径（可空）；写失败只警告，
  # 软链接才是切换的真实状态，不因记录文件失败回滚已成功的切换。
  local tmp_s
  tmp_s=$(mktemp "$LIB_DIR/.install-state.XXXXXX" 2>/dev/null) || {
    echo "警告：安装状态记录没写成（$LIB_DIR/install-state），current/previous 链接不受影响。" >&2
    return 0
  }
  {
    printf 'format=1\n'
    printf 'current=%s\n' "$1"
    printf 'previous=%s\n' "$2"
    printf 'version=%s\n' "$(version_of_rel "$1")"
    printf 'updated=%s\n' "$(date '+%Y-%m-%dT%H:%M:%S%z' 2>/dev/null || echo unknown)"
  } > "$tmp_s" || { rm -f "$tmp_s"; echo "警告：安装状态记录没写成，current/previous 链接不受影响。" >&2; return 0; }
  chmod 644 "$tmp_s" 2>/dev/null
  mv -T "$tmp_s" "$LIB_DIR/install-state" 2>/dev/null || {
    rm -f "$tmp_s"
    echo "警告：安装状态记录没写成，current/previous 链接不受影响。" >&2
  }
  return 0
}

# ---- 状态格式协调（与 core/state.sh 的进度格式版本对齐） ----
# 一条龙进度文件 oneclick-progress.txt 格式版本：v1（无 version 行）
# 与 v2（version=2）本安装器目标版本都认；更高版本是更新的程序写的，
# 切到不认它的版本会让续跑状态被隔离/误读。协调规则：
# - 切换前查进度格式：目标版本不支持就拒绝切换、留在旧版，
#   进度文件原样不动（不丢、不隔离、不改写）；
# - 切换前给进度文件拍快照存 $LIB_DIR/state-snapshots/，自检失败
#   自动切回时若进度被改动过，从快照恢复；
# - 每版本登记它支持的最高格式（manifests/<目录>.state-format），
#   回滚时按上一版本的登记值判断，老登记缺失按只认 v1 保守处理。
STATE_FORMAT_MAX=2
STATE_SNAPSHOT_FILE=""
progress_format_version() {
  local f="$STATE_DIR/oneclick-progress.txt" v
  if [[ ! -e $f && ! -L $f ]]; then echo 1; return; fi
  [[ -f $f && ! -L $f ]] || return 1
  v=$(sed -n 's/^version=//p' "$f") || return 1
  if grep -q '^version=' "$f"; then
    [[ $v =~ ^[1-9][0-9]{0,7}$ ]] || return 1
    printf '%s\n' "$v"
  else
    echo 1
  fi
}
check_state_format_compatible() {
  # $1 目标版本支持的最高格式 $2 目标说明；不兼容返回 1 并说明
  local max="$1" label="$2" cur
  cur=$(progress_format_version) || cur=""
  case "$cur" in
    ''|*[!0-9]*)
      echo "状态格式无法确认（oneclick-progress.txt 的 version=$cur），拒绝切换到$label，留在当前版本，进度文件原样保留未动。" >&2
      return 1 ;;
  esac
  if [ "$cur" -gt "$max" ]; then
    echo "状态格式不兼容：现有续跑进度是格式 v$cur，$label 只支持到 v$max。拒绝切换，留在当前版本，进度文件原样保留未动（不丢续跑状态）。请用支持 v$cur 的版本继续，或先在当前版本跑完/清理续跑进度再切换。" >&2
    return 1
  fi
  return 0
}
snapshot_state_progress() {
  # 切换前快照进度文件；无进度文件则无事可做。失败返回 1（调用方停手）
  local src dir
  STATE_SNAPSHOT_FILE=""
  src="$STATE_DIR/oneclick-progress.txt"
  [ -f "$src" ] || return 0
  [ ! -L "$src" ] || { echo "续跑进度文件是软链接，拒绝切换，留在当前版本。" >&2; return 1; }
  (umask 077; mkdir -p "$LIB_DIR/state-snapshots") || return 1
  dir=$(mktemp -d "$LIB_DIR/state-snapshots/$(date '+%Y%m%d-%H%M%S')-XXXXXXXX") || return 1
  cp -a "$src" "$dir/oneclick-progress.txt" || return 1
  STATE_SNAPSHOT_FILE="$dir/oneclick-progress.txt"
  return 0
}
restore_state_progress_snapshot() {
  # 自动切回旧版时恢复切换前进度（被改动才恢复）；无快照无事可做
  local dest tmp
  [ -n "$STATE_SNAPSHOT_FILE" ] && [ -f "$STATE_SNAPSHOT_FILE" ] || return 0
  dest="$STATE_DIR/oneclick-progress.txt"
  if [ -f "$dest" ] && cmp -s "$STATE_SNAPSHOT_FILE" "$dest"; then
    return 0
  fi
  mkdir -p "$(dirname "$dest")" || return 1
  tmp=$(mktemp "$(dirname "$dest")/.progress-restore.XXXXXX") || return 1
  if ! cat "$STATE_SNAPSHOT_FILE" > "$tmp"; then rm -f "$tmp"; return 1; fi
  chmod 600 "$tmp" 2>/dev/null
  mv -T "$tmp" "$dest" || { rm -f "$tmp"; return 1; }
  echo "续跑进度已从切换前快照恢复（$STATE_SNAPSHOT_FILE）。" >&2
  return 0
}
store_state_format_for_rel() {
  # $1 版本相对路径；登记该版本支持的最高状态格式，失败返回 1
  local dest tmp_m
  ensure_manifest_dir
  dest="$MANIFEST_DIR/$(basename "$1").state-format"
  tmp_m=$(mktemp "$MANIFEST_DIR/.state-format.XXXXXX") || return 1
  printf 'state_format_max=%s\n' "$STATE_FORMAT_MAX" > "$tmp_m" || { rm -f "$tmp_m"; return 1; }
  chmod 644 "$tmp_m" 2>/dev/null
  mv -T "$tmp_m" "$dest" || { rm -f "$tmp_m"; return 1; }
}
state_format_max_for_rel() {
  # $1 版本相对路径；无登记按只认 v1 保守返回 1
  local f v
  f="$MANIFEST_DIR/$(basename "$1").state-format"
  if [[ -f $f && ! -L $f ]]; then
    v=$(sed -n 's/^state_format_max=//p' "$f") || return 1
    if [[ $v =~ ^[1-9][0-9]{0,7}$ ]]; then printf '%s\n' "$v"; else echo 1; fi
  else
    printf '1\n'
  fi
}

# 校验和使用同一组文件。任何链接、硬链接、特殊文件、不受信任的权限均在执行前拒绝。
regular_tree() {
  local dir=$1 bad
  [[ -d $dir && ! -L $dir ]] || return 1
  bad=$(find "$dir" \( ! -type d ! -type f -o -type f -links +1 \) -print -quit) || return 1
  [[ -z $bad ]]
}

valid_record() {
  [[ -z $3 && $2 =~ ^[0-9a-f]{64}$ && $1 =~ ^((bin|core|catalog|docs|scripts)/[a-zA-Z0-9._/-]+|README\.md|LICENSE)$ &&
    $1 != *..* && $1 != *//* && $1 != */./* ]]
}

tree_matches_manifest() {
  local dir=$1 manifest=$2 rel hash extra actual bad
  [[ -f $manifest && ! -L $manifest ]] && regular_tree "$dir" || return 1
  bad=$(find "$dir" \( ! -uid "$EUID" -o -perm /6022 \) -print -quit) || return 1
  [[ -z $bad ]] || return 1
  : > "$TMP/expected" || return 1
  while IFS=' ' read -r rel hash extra; do
    case $rel in
      ''|__MANIFEST_BEGIN__|__MANIFEST_END__) continue ;;
    esac
    valid_record "$rel" "$hash" "$extra" || return 1
    [[ -f $dir/$rel ]] || { echo "校验失败：缺少文件 $rel。" >&2; return 1; }
    actual=$(sha256sum -- "$dir/$rel") || return 1
    if [[ ${actual%% *} != "$hash" ]]; then
      echo "校验失败：$rel 的 sha256 与清单不一致。" >&2
      return 1
    fi
    printf '%s\n' "$rel" >> "$TMP/expected" || return 1
  done < "$manifest"
  [[ -s $TMP/expected && -f $dir/bin/vp && -f $dir/bin/vpsdazi && -f $dir/scripts/install-engine.sh ]] || return 1
  LC_ALL=C sort -o "$TMP/expected" "$TMP/expected" || return 1
  (cd "$dir" && find . -type f -printf '%P\n' | LC_ALL=C sort) > "$TMP/actual" || return 1
  cmp -s "$TMP/expected" "$TMP/actual" || {
    echo '校验失败：文件集合与校验清单不一致（多出或缺少未登记文件）。' >&2
    return 1
  }
}

rollback_registered_for_rel() {
  local rel=${1:-} manifest
  [[ -n $rel ]] || return 1
  manifest=$(manifest_path_for_rel "$rel")
  tree_matches_manifest "$LIB_DIR/$rel" "$manifest" 2>/dev/null
}

verify_tree() {
  local vdir=$1 manifest=$2 expect_ver=$3 script version_out
  tree_matches_manifest "$vdir" "$manifest" || { echo '校验失败：安装目录或校验清单异常。' >&2; return 1; }
  while IFS= read -r script; do
    case $script in
      *.sh|bin/vp|bin/vpsdazi) /bin/bash -n "$vdir/$script" || return 1 ;;
    esac
  done < "$TMP/expected"
  chmod 755 "$vdir/bin/vp" "$vdir/bin/vpsdazi" || return 1
  version_out=$("$vdir/bin/vp" --version) || return 1
  [[ $version_out == "iThte VPS $expect_ver" ]] || {
    echo "校验失败：vp --version 与目标版本 $expect_ver 不一致。" >&2
    return 1
  }
}

# 直接执行用户即将使用的入口。程序自检是只读报告，须同时看退出码和报告。
self_check_dir() {
  local dir=$1 expected=$2 entry=${3:-$1/bin/vp} doctor_out actual
  [[ -x $entry && $entry -ef $dir/bin/vp ]] || return 1
  actual=$("$entry" --version) || return 1
  [[ $actual == "iThte VPS $expected" ]] || return 1
  if ! doctor_out=$("$entry" doctor 2>&1) ||
     [[ $doctor_out != *自检完成* || $doctor_out == *'：缺失'* ]]; then
    printf '自检失败。vp doctor 输出如下\n%s\n' "$doctor_out" >&2
    return 1
  fi
}

# 拒绝通过目录链写穿，已有目录的属主或权限异常时不主动修改。
check_dir() {
  local dir=$1 bad
  [[ ! -L $dir && $(realpath -m -- "$dir") == "$dir" ]] || die "目录链含软链接或非规范路径：$dir。"
  [[ -e $dir ]] || return 0
  [[ -d $dir ]] || die "路径不是目录：$dir。"
  if (( !TEST_MODE )); then
    bad=$(find "$dir" -maxdepth 0 \( ! -uid 0 -o -perm /002 -o \( -perm /020 ! -gid 50 \) \) -print) ||
      die "无法核对目录权限：$dir。"
    [[ -z $bad ]] || die "不安全的安装目录：$dir。"
  fi
}
check_file() {
  local f=$1
  [[ ! -L $f ]] || die "文件路径为软链接：$f。"
  [[ -e $f ]] || return 0
  [[ -f $f && $(stat -c %h "$f") == 1 && $(stat -c %u "$f") == "$EUID" ]] ||
    die "文件类型或属主异常：$f。"
  if (( !TEST_MODE )) && [[ -n $(find "$f" -maxdepth 0 -perm /022 -print) ]]; then
    die "文件权限不安全：$f。"
  fi
}
check_layout() {
  local d ptr rel target path_collision
  for d in "$PREFIX" "$PREFIX/lib" "$LIB_DIR" "$LIB_DIR/versions" "$MANIFEST_DIR" \
      "$LIB_DIR/state-snapshots" "$BIN_DIR" "${STATE_DIR%/*}" "$STATE_DIR"; do check_dir "$d"; done
  for d in "$LIB_DIR/.install.lock" "$LIB_DIR/install-state" "$STATE_DIR/.mutation.lock" \
      "$STATE_DIR/oneclick-progress.txt"; do check_file "$d"; done
  for ptr in "$LIB_DIR/current" "$LIB_DIR/previous"; do
    if [[ -L $ptr ]]; then
      rel=$(normalize_version_target "$(readlink "$ptr")") || die "$ptr 指向不认识的位置，拒绝操作。"
      check_dir "$LIB_DIR/$rel"
      check_file "$(manifest_path_for_rel "$rel")"
      check_file "$MANIFEST_DIR/${rel##*/}.state-format"
    elif [[ -e $ptr ]]; then
      die "$ptr 存在但不是软链接，拒绝操作。"
    fi
  done
  if [[ -e $BIN_LINK || -L $BIN_LINK ]]; then
    [[ -L $BIN_LINK ]] || die "$BIN_LINK 已被其他程序占用，不覆盖。"
    target=$(readlink "$BIN_LINK")
    [[ $target == "$COMMAND_TARGET" || $target == "$LIB_DIR/current/bin/vp" ]] ||
      die "$BIN_LINK 指向其他程序，不覆盖。"
  fi
  if [[ $ACTION == install && $PREFIX == /usr/local ]]; then
    path_collision=$(PATH="$CALLER_PATH" type -P vp) || path_collision=""
    if [[ -n $path_collision && $path_collision != "$BIN_LINK" ]]; then
      die "已有同名命令 $path_collision，请先核对 PATH，不覆盖。"
    fi
  fi
}

#!/usr/bin/env bash
# 预检、程序自检和安装器共用的只读判断。构建安装器时直接嵌入此函数。
# 独立于 SSH / 防火墙任务。上次中断、不可读目录和异常链接一律先核对。
vp_cloud_needs_review() {
  local state=$1 dir found
  dir="$state/cloud-backups"
  [[ ! -L $state && ! -L $dir ]] || return 0
  [[ -e $dir ]] || return 1
  [[ -d $dir && -r $dir && -x $dir ]] || return 0
  found=$(find "$dir" -mindepth 1 -maxdepth 2 \( -type l -o -name pending \) -print -quit 2>/dev/null) || return 0
  [[ -n $found ]]
}

guard_pending() {
  local marker
  if vp_cloud_needs_review "$STATE_DIR"; then
    die '插件维护待核对，请先运行 vp doctor。核实前不切换或卸载程序，版本回退无法恢复插件。'
  fi
  if [[ -e $STATE_DIR/.mutation.lock.d || -L $STATE_DIR/.mutation.lock.d ]]; then
    die '系统修改锁存在，可能正在执行其他操作，拒绝切换或卸载。'
  fi
  for marker in "$STATE_DIR"/ssh-restore-*.state "$STATE_DIR/ufw-disable.state" "$STATE_DIR/ufw-ipv6-guard.state"; do
    if [[ -e $marker || -L $marker ]]; then
      die 'SSH 或防火墙安全网仍有待恢复记录，请先用 vp history 核对，拒绝切换或卸载。'
    fi
  done
}

acquire_install_lock() {
  check_layout
  guard_pending
  if [[ $ACTION != install && ! -L $LIB_DIR/current ]]; then die '未找到当前安装，无法管理版本。'; fi
  mkdir -p -- "$LIB_DIR" || die '无法创建安装目录。'
  check_dir "$LIB_DIR"
  check_file "$LIB_DIR/.install.lock"
  exec 9>>"$LIB_DIR/.install.lock"
  flock -n 9 || die '另一安装正在进行，请等它完成再重跑。'
  (umask 077; mkdir -p -- "$STATE_DIR") || die '无法建立独立状态目录。'
  check_layout
  exec 8>>"$STATE_DIR/.mutation.lock"
  flock -n 8 || die '另一个 vp 正在修改系统，拒绝切换或卸载。'
  guard_pending
  if [[ -L $LIB_DIR/current ]]; then
    OLD_CURRENT_REL=$(normalize_version_target "$(readlink "$LIB_DIR/current")") || die 'current 布局异常。'
  fi
  if [[ -L $LIB_DIR/previous ]]; then
    OLD_PREVIOUS_REL=$(normalize_version_target "$(readlink "$LIB_DIR/previous")") || die 'previous 布局异常。'
  fi
  if [[ -L $BIN_LINK ]]; then OLD_BIN=$(readlink "$BIN_LINK"); fi
  if [[ -n $FROM && $OLD_CURRENT_REL != "versions/$FROM" ]]; then
    die '确认期间当前版本已变化，请重新运行 vp。'
  fi
}

# current 是提交点，切换失败或收到信号时按原来的三个入口恢复并复核。
switch_current() {
  atomic_link "$1" "$LIB_DIR/current" || return 1
  if [[ -n $2 ]]; then atomic_link "$2" "$LIB_DIR/previous" || return 1
  else rm -f -- "$LIB_DIR/previous" || return 1; fi
  atomic_link "$COMMAND_TARGET" "$BIN_LINK"
}
restore_one() {
  if [[ -n $1 ]]; then
    atomic_link "$1" "$2" && [[ $(readlink "$2") == "$1" ]]
  else
    rm -f -- "$2" && [[ ! -e $2 && ! -L $2 ]]
  fi
}
restore_links() {
  local rc=0
  restore_one "$1" "$LIB_DIR/current" || rc=1
  restore_one "$2" "$LIB_DIR/previous" || rc=1
  restore_one "$OLD_BIN" "$BIN_LINK" || rc=1
  restore_state_progress_snapshot || rc=1
  if [[ -n $1 && -n $OLD_BIN ]]; then
    self_check_dir "$LIB_DIR/$1" "$(version_of_rel "$1")" "$BIN_LINK" || rc=1
  fi
  return "$rc"
}
activate() {
  local target=$1 previous=$2 label=$3 reason="" old="${OLD_CURRENT_REL:-}"
  guard_pending
  snapshot_state_progress || die '切换前状态快照失败，拒绝切换。'
  SWITCH_PENDING=1
  if ! switch_current "$target" "$previous"; then
    reason="${label}切换失败"
    if [[ $label == 安装 ]]; then reason='切换到新版本失败'; fi
  elif ! self_check_dir "$LIB_DIR/$target" "$(version_of_rel "$target")" "$BIN_LINK"; then
    reason="${label}后自检失败"
  fi
  if [[ -n $reason ]]; then
    if ! restore_links "$old" "$OLD_PREVIOUS_REL"; then
      SWITCH_PENDING=0
      die "$reason，未能确认恢复结果，请核对 $LIB_DIR/current 和 $BIN_LINK。"
    fi
    SWITCH_PENDING=0
    if [[ -z $old ]]; then die "$reason，已撤销 current 与命令链接。"; fi
    die "$reason，已自动切回旧版（$(version_label_of "$old")）。"
  fi
  SWITCH_PENDING=0
  write_install_state "$target" "$previous"
}

confirm_action() {
  local answer
  if [[ ! -t 0 || ! -t 1 ]]; then die '操作需要交互终端，未执行。'; fi
  printf '%s [y/N] ' "$1"
  if IFS= read -r answer; then
    case $answer in y|Y|yes|YES) return 0 ;; esac
  fi
  echo '已取消。'
  exit 0
}

do_rollback() {
  local prev="$OLD_PREVIOUS_REL" cur="$OLD_CURRENT_REL" file ver max
  [[ -n $prev && $prev != "$cur" ]] || die '没有可回滚的上一版本。完成一次版本升级后才能回退。'
  [[ -n $cur ]] || die '当前版本链接不存在，拒绝回滚。'
  file=$(manifest_path_for_rel "$prev")
  [[ -f $file && ! -L $file ]] || die '上一版本没有登记的校验清单，拒绝回滚。'
  ver=$(version_of_rel "$prev")
  max=$(state_format_max_for_rel "$prev") || die '无法核对旧版支持的状态格式。'
  check_state_format_compatible "$max" "上一版本 $ver" || exit 1
  tree_matches_manifest "$LIB_DIR/$prev" "$file" || die '上一版本完整性校验没过，拒绝回滚。'
  printf '回退程序  %s → %s\n' "$(version_label_of "$cur")" "$(version_label_of "$prev")"
  echo '将交换本机的当前版本和上一版，系统配置、应用与备份保持原样。'
  if (( !TEST_MODE )); then confirm_action '确认回退吗？'; fi
  verify_tree "$LIB_DIR/$prev" "$file" "$ver" || die '上一版本完整性校验没过，拒绝回滚。'
  self_check_dir "$LIB_DIR/$prev" "$ver" || die '上一版本自检没过，拒绝回滚。'
  mkdir -p -- "$BIN_DIR"
  activate "$prev" "$cur" 回滚
  echo "已回滚到 iThte VPS $ver（完整性校验与自检均通过）。"
  if rollback_registered_for_rel "$cur"; then
    echo '再次输入 vp rollback 可核验并切回。'
  else
    echo '刚换下的版本未通过完整性校验，无法自动切回。' >&2
  fi
}

# 分类清理，永不整体删除 lib 或状态目录。未知、已损坏的目录和备份保留给管理员。
remove_registered_version() {
  local rel=$1
  [[ $(normalize_version_target "$rel") == "$rel" ]] && rollback_registered_for_rel "$rel" || return 1
  rm -rf --one-file-system -- "${LIB_DIR:?}/${rel:?}" || return 1
  [[ ! -e $LIB_DIR/$rel && ! -L $LIB_DIR/$rel ]] || return 1
  rm -f -- "$(manifest_path_for_rel "$rel")" "$MANIFEST_DIR/${rel##*/}.state-format"
}
do_uninstall() {
  local path rel kept=0
  [[ -n $FROM && -n $OLD_CURRENT_REL && -n $OLD_BIN ]] || die '请使用当前安装的 vp uninstall。'
  rollback_registered_for_rel "$OLD_CURRENT_REL" || die '当前版本校验失败，请先修复再卸载。'
  printf '将移除 %s 和 %s 下已登记的程序版本。\n' "$BIN_LINK" "$LIB_DIR"
  printf '保留 %s、配置、备份和单独安装的工具。\n' "$STATE_DIR"
  confirm_action '确认卸载 iThte VPS 吗？'
  check_layout
  guard_pending
  SWITCH_PENDING=1
  rm -f -- "$BIN_LINK" "$LIB_DIR/current" "$LIB_DIR/previous"
  for path in "$BIN_LINK" "$LIB_DIR/current" "$LIB_DIR/previous"; do
    [[ ! -e $path && ! -L $path ]] || die "未能移除 $path，停止卸载。"
  done
  SWITCH_PENDING=0
  for path in "$LIB_DIR"/versions/*; do
    [[ -d $path && ! -L $path ]] || continue
    rel="versions/${path##*/}"
    if ! remove_registered_version "$rel"; then
      echo "已保留未能完整核对或清理的目录 $path。" >&2
      kept=1
    fi
  done
  rm -f -- "$LIB_DIR/install-state"
  if (( kept )); then die '命令入口已移除，部分程序目录保留，请手动核对。'; fi
  echo '已卸载 iThte VPS，配置与备份已保留。'
}

# 发行记录和下载源先行检查。源码候选保留 UNPUBLISHED，不能沿用旧版的远程提交。
manifest_count=0
USE_SOURCE_DIR=""
USE_TARBALL_URL=""
prepare_release() {
  local rel hash extra
  while IFS=' ' read -r rel hash extra; do
    case $rel in
      ''|__MANIFEST_BEGIN__|__MANIFEST_END__) continue ;;
    esac
    valid_record "$rel" "$hash" "$extra" || die "校验清单（MANIFEST）格式不对或路径不安全：$rel。"
    manifest_count=$((manifest_count + 1))
  done <<< "$MANIFEST_TEXT"
  (( manifest_count > 0 )) || die '校验清单（MANIFEST）为空，拒绝安装。'
  if (( TEST_MODE )); then
    USE_SOURCE_DIR=${VPSDAZI_SOURCE_DIR:-}
    USE_TARBALL_URL=${VPSDAZI_TARBALL_URL:-}
  else
    if [[ -n ${VPSDAZI_SOURCE_DIR:-} ]]; then echo '已忽略 VPSDAZI_SOURCE_DIR。'; fi
    if [[ -n ${VPSDAZI_TARBALL_URL:-} ]]; then echo '已忽略 VPSDAZI_TARBALL_URL。'; fi
  fi
  if (( LOCAL_INSTALL )); then
    [[ -f ${BASH_SOURCE[0]:-} ]] || die '请在已解包的发行目录使用 --local。'
    USE_SOURCE_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P) || die '无法定位本地发行包。'
  fi
  if [[ -z $USE_SOURCE_DIR ]]; then
    [[ ${VPSDAZI_PIN_COMMIT:-} =~ ^[0-9a-f]{40}$ ]] || die '固定提交号尚未填入，拒绝远程安装。'
    require_commands curl tar gzip
  fi
}
fetch_source() {
  local archive="$TMP/source.tgz" top="ithte-vps-$VPSDAZI_PIN_COMMIT" url
  url="https://codeload.github.com/ithtelab/ithte-vps/tar.gz/$VPSDAZI_PIN_COMMIT"
  if [[ -n $USE_TARBALL_URL ]]; then
    command curl -qfsSL --connect-timeout 15 --max-time 60 "$USE_TARBALL_URL" -o "$archive" || die '下载测试包失败。'
  else
    echo "下载固定版本：$url"
    command curl -qfsSL --proto '=https' --proto-redir '=https' --tlsv1.2 \
      --connect-timeout 15 --retry 2 --max-time 300 --max-filesize 67108864 \
      "$url" -o "$archive" || die '下载失败，停止安装，没有改动现有安装。'
  fi
  # 检查唯一的顶层目录。只提取安装范围，其他目录中的说明或图片无需解包。
  # 安装成员要求规范路径、普通文件或目录，禁止链接、重复成员和异常总量。
  if ! LC_ALL=C tar -tzvf "$archive" --numeric-owner --quoting-style=escape |
    LC_ALL=C awk -v top="$top/" '
      index($6, top) != 1 || $6 ~ /(^|\/)\.\.?($|\/)|\/\// {exit 1}
      $6 == top {if (NF != 6 || $1 !~ /^d/) exit 1; next}
      substr($6, length(top)+1) !~ /^((bin|core|catalog|docs|scripts)(\/|$)|README\.md$|LICENSE$)/ {next}
      NF != 6 || $1 !~ /^[-d]/ || $6 !~ /^[a-zA-Z0-9._\/-]+$/ || seen[$6]++ || $3 !~ /^[0-9]+$/ {exit 1}
      {total += $3; if (total > 268435456 || NR > 20000) exit 1}
      END {if (NR == 0) exit 1}
    '; then die '下载包结构不对，包含异常路径、链接或特殊文件，停止安装。'; fi
  mkdir "$TMP/extract"
  tar --no-same-owner --no-same-permissions --no-overwrite-dir -xzf "$archive" -C "$TMP/extract" \
    "$top"/{bin,core,catalog,docs,scripts,README.md,LICENSE} ||
    die '下载包解压失败，停止安装。'
  SRC="$TMP/extract/$top"
}

# 仅清理归属已核对的历史修复目录。current / previous 必须都能规范化。
prune_repairs() {
  local current previous="" path rel
  current=$(normalize_version_target "$(readlink "$LIB_DIR/current")") || return 1
  if [[ -L $LIB_DIR/previous ]]; then
    previous=$(normalize_version_target "$(readlink "$LIB_DIR/previous")") || return 1
  elif [[ -e $LIB_DIR/previous ]]; then return 1; fi
  for path in "$LIB_DIR"/versions/*.repair-* "$LIB_DIR"/versions/*.bak-*; do
    [[ -d $path && ! -L $path ]] || continue
    rel="versions/${path##*/}"
    [[ $rel != "$current" && $rel != "$previous" ]] || continue
    if ! remove_registered_version "$rel"; then
      echo "保留未能完整核对的目录 $path。" >&2
    fi
  done
}

if [[ $ACTION == install ]]; then prepare_release; fi
acquire_install_lock
TMP=$(mktemp -d /tmp/ithte-vps-install.XXXXXXXX) || die '无法创建临时目录。'
case "$ACTION" in
  rollback) do_rollback; exit 0 ;;
  uninstall) do_uninstall; exit 0 ;;
esac

OLD_LABEL=未安装
if [[ -n $OLD_CURRENT_REL ]]; then
  OLD_LABEL=$(version_label_of "$OLD_CURRENT_REL")
  old_version=$(version_of_rel "$OLD_CURRENT_REL")
  newest=$(printf '%s\n%s\n' "$VPSDAZI_RELEASE_VERSION" "$old_version" | LC_ALL=C sort -V | tail -n 1)
  if [[ $newest != "$VPSDAZI_RELEASE_VERSION" ]]; then die '安装器版本较旧，拒绝直接降级。可使用 vp rollback。'; fi
  if [[ -n $FROM ]] && ! rollback_registered_for_rel "$OLD_CURRENT_REL"; then
    die '当前版本无法通过完整性校验，无法保留可靠回退点。请先重跑安装命令修复。'
  fi
  echo 'iThte VPS · 更新安装（仅更新程序文件）'
else
  echo 'iThte VPS · 首次安装（日常敲 vp 打开菜单，不用再敲这一行）'
fi
echo "版本：$OLD_LABEL → iThte VPS $VPSDAZI_RELEASE_VERSION"
check_state_format_compatible "$STATE_FORMAT_MAX" "iThte VPS $VPSDAZI_RELEASE_VERSION" || exit 1

SRC=$USE_SOURCE_DIR
if [[ -z $SRC ]]; then fetch_source; fi
[[ -d $SRC && ! -L $SRC ]] || die '找不到发行包来源目录。'
mkdir -p -- "$LIB_DIR/versions" "$BIN_DIR"
check_layout
STAGING=$(mktemp -d "$LIB_DIR/versions/.tmp-$VPSDAZI_RELEASE_VERSION.XXXXXXXX") || die '无法创建暂存目录。'
# 按目录整体收集后逐文件比对，缺文件和多文件都拒绝。先拒绝链接再设置执行权限。
for d in bin core catalog docs scripts README.md LICENSE; do
  [[ ! -L $SRC/$d ]] || die "校验失败：$d 是软链接。"
  cp -a -- "$SRC/$d" "$STAGING/" || die '复制安装内容失败（磁盘空间不足或来源不可读），停止安装。'
done
regular_tree "$STAGING" || die '校验失败：安装内容存在软链接、硬链接或特殊文件。'
if (( EUID == 0 )); then chown -hR root:root "$STAGING"; fi
find "$STAGING" -type d -exec chmod 00755 {} +
find "$STAGING" -type f -exec chmod 644 {} +
find "$STAGING/scripts" -type f -name '*.sh' -exec chmod 755 {} +
MANIFEST_FILE="$TMP/manifest.txt"
printf '%s\n' "$MANIFEST_TEXT" > "$MANIFEST_FILE"
verify_tree "$STAGING" "$MANIFEST_FILE" "$VPSDAZI_RELEASE_VERSION" || exit 1
echo "校验通过：$manifest_count 个文件的 SHA-256 与清单一致。"

# 同一版本重装不复制旧目录。内容不同的版本放入独立修复目录，禁止原地覆盖。
TARGET_REL="versions/$VPSDAZI_RELEASE_VERSION"
REPAIRED=0
if [[ -e $VERSION_DIR || -L $VERSION_DIR ]]; then
  check_dir "$VERSION_DIR"
  if ! tree_matches_manifest "$VERSION_DIR" "$MANIFEST_FILE" 2>/dev/null; then
    manifest_hash=$(sha256sum -- "$MANIFEST_FILE")
    TARGET_REL="versions/$VPSDAZI_RELEASE_VERSION.repair-${manifest_hash:0:12}"
    REPAIRED=1
    if [[ -e $LIB_DIR/$TARGET_REL || -L $LIB_DIR/$TARGET_REL ]]; then
      check_dir "$LIB_DIR/$TARGET_REL"
      if ! tree_matches_manifest "$LIB_DIR/$TARGET_REL" "$MANIFEST_FILE" 2>/dev/null; then
        TARGET_REL="$TARGET_REL-$$"
      fi
    fi
  fi
fi
TARGET_DIR="$LIB_DIR/$TARGET_REL"
if [[ -e $TARGET_DIR || -L $TARGET_DIR ]]; then
  check_dir "$TARGET_DIR"
  verify_tree "$TARGET_DIR" "$MANIFEST_FILE" "$VPSDAZI_RELEASE_VERSION" || die '目标目录已被占用。'
  rm -rf -- "$STAGING"
else
  mv -T -- "$STAGING" "$TARGET_DIR" || die '新版本落位失败，当前版本未切换。'
fi
STAGING=""
check_file "$(manifest_path_for_rel "$TARGET_REL")"
check_file "$MANIFEST_DIR/${TARGET_REL##*/}.state-format"
store_manifest_for_rel "$TARGET_REL" "$MANIFEST_FILE" || die '登记校验清单失败，当前版本未切换。'
store_state_format_for_rel "$TARGET_REL" || die '登记状态格式失败，当前版本未切换。'
check_layout
if [[ $OLD_CURRENT_REL == "$TARGET_REL" ]]; then
  activate "$TARGET_REL" "$OLD_PREVIOUS_REL" 安装
  echo "已是当前版本：iThte VPS $VPSDAZI_RELEASE_VERSION，校验一致且自检通过。"
else
  activate "$TARGET_REL" "$OLD_CURRENT_REL" 安装
  if (( REPAIRED )); then
    echo "同版本内容不一致，已装入独立目录并切换修复：$TARGET_REL。"
  else
    echo "安装完成：iThte VPS $VPSDAZI_RELEASE_VERSION（$BIN_LINK，自检通过）"
  fi
  if [[ -n $OLD_CURRENT_REL ]]; then
    if rollback_registered_for_rel "$OLD_CURRENT_REL"; then
      echo "$OLD_LABEL 保留为上一版本，可使用 vp rollback 回退。"
    else
      echo '旧目录未能通过完整性核对，已保留，但不可自动回滚。' >&2
    fi
  fi
  if ! prune_repairs; then echo '无法核对版本链接，已跳过历史目录清理。' >&2; fi
fi

if [[ :$CALLER_PATH: == *":$BIN_DIR:"* ]]; then
  echo '日常启动：vp    检查更新：vp update --check    更新：vp update'
else
  echo "日常启动：$BIN_LINK    更新：$BIN_LINK update（vp update）"
  echo "提示：$BIN_DIR 不在 PATH 中，可自行将该目录加入 PATH。安装器不修改 shell 配置。"
fi
if [[ $PREFIX != /usr/local ]]; then
  echo '不要 sudo 家目录里的脚本。请由管理员核验来源，安装到 /usr/local。'
fi

}
