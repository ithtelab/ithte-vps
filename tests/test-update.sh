#!/usr/bin/env bash
# 使用自建发行包和临时前缀。仅临时副本替换 curl，不允许生产入口接受测试地址。
set -euo pipefail
cd "$(dirname "$0")/.."
unset BASH_ENV ENV VPSDAZI_TEST_MODE VPSDAZI_SOURCE_DIR VPSDAZI_TARBALL_URL VPSDAZI_INSTALL_PREFIX
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export NO_COLOR=1 TERM=dumb
base="$work/prefix"
vp="$base/bin/vp"
lib="$base/lib/ithte-vps"
state="$base/var/lib/ithte-vps/state"
pin=0123456789abcdef0123456789abcdef01234567
log="$work/requests"
out="$work/output"
fail() { echo "FAIL - $*" >&2; if [[ -s $out ]]; then tail -n 20 "$out" >&2; fi; exit 1; }
has() { grep -Fq -- "$1" "$out" || fail "未报告 $1"; }
version() { [[ $("$vp" --version) == "iThte VPS $1" ]] || fail "当前版本应为 $1"; }
run() {
  local rc=0 want=$1
  shift
  "$@" </dev/null >"$out" 2>&1 || rc=$?
  [[ $rc == "$want" ]] || fail "$* 应返回 $want，实际 $rc"
}
pty() {
  local input=$1 want=$2 rc=0 cmd
  shift 2
  printf -v cmd '%q ' "$vp" "$@"
  printf '%s\n' "$input" | timeout 50 script -qec "$cmd" /dev/null >"$out" 2>&1 || rc=$?
  [[ $rc == "$want" ]] || fail "$* 终端返回 $rc，期望 $want"
}
[[ -f core/release.sh && -f scripts/install-engine.sh ]] || fail '缺少独立更新模块'
# shellcheck source=core/release.sh
. core/release.sh
# 精简系统缺 curl 时应直接提示所缺命令，且不得把本地依赖问题归因于网络。
(
  PATH="$work" VP_INSTALL_PREFIX="$base" VPSDAZI_VERSION=1.9.0
  if _vp_update 1; then exit 1; fi
) > "$out" 2>&1 || fail '缺少 curl 时未拒绝'
has 'curl'
_vp_newer 1.10.0 1.9.99 || fail '版本应按数字分段比较'
if _vp_newer 1.0.0 1.0.0 || _vp_newer 1.1.0 2.0.0; then fail '相同或旧版本不升级'; fi
mkdir -p "$base/bin"
printf 'original\n' > "$base/bin/vpsdazi"
cat > "$work/fetch" <<'FETCH'
#!/usr/bin/env bash
set -eu
work=$(dirname "$0")
[[ $1 == -q* ]] || exit 91
[[ " $* " == *" --proto =https "* && " $* " == *" --proto-redir =https "* ]] || exit 92
url= dest=
while (($#)); do
  case $1 in
    -o|--output) dest=$2; shift ;;
    https://*) url=$1 ;;
  esac
  shift
done
echo "$url" >> "$work/requests"
case $url in
  https://raw.githubusercontent.com/ithtelab/ithte-vps/main/release.tsv) src=release.tsv ;;
  https://raw.githubusercontent.com/ithtelab/ithte-vps/main/install.sh) src=install.sh ;;
  https://codeload.github.com/ithtelab/ithte-vps/tar.gz/0123456789abcdef0123456789abcdef01234567) src=payload.tgz ;;
  *) exit 93 ;;
esac
[[ ! -e $work/offline ]] || exit 28
cp "$work/$src" "$dest"
FETCH
chmod 755 "$work/fetch"
src="$work/ithte-vps-$pin"
mkdir "$src"
cp -a bin core catalog docs scripts README.md LICENSE install.sh "$src/"
# 沙盒改写后再生成清单，保持真实校验和安装主流程。
sed -i "s|command curl -q|$work/fetch -q|g" "$src/core/release.sh" "$src/scripts/install-engine.sh"
build() {
  sed -i "s/^VPSDAZI_VERSION=.*/VPSDAZI_VERSION=\"$1\"/" "$src/bin/vpsdazi"
  bash "$src/scripts/build-installer.sh" --dev "$src" > "$out" 2>&1 || fail '生成沙盒安装器失败'
  sed "s/^VPSDAZI_PIN_COMMIT=.*/VPSDAZI_PIN_COMMIT=\"$pin\"/" "$src/install.sh" > "$work/install.sh"
  printf '%s\t%s\t%s\n' "$1" "$pin" "$(sha256sum "$work/install.sh" | cut -d' ' -f1)" > "$work/release.tsv"
}
build 1.9.0
if (( EUID )); then
  run 1 env VPSDAZI_INSTALL_PREFIX="$base" bash "$src/install.sh" --no-run --local
  has 'sudo -i'
  run 0 env VPSDAZI_TEST_MODE=1 VPSDAZI_STATE_DIR="$state" VPSDAZI_INSTALL_PREFIX="$base" bash "$src/install.sh" --no-run --local
else
  run 0 env VPSDAZI_INSTALL_PREFIX="$base" bash "$src/install.sh" --no-run --local
fi
version 1.9.0
run 0 "$vp" doctor
has '自检完成'
[[ ! -s $log ]] || fail '启动或自检联网'
build 1.10.0
mkdir -p "$src/notes"
printf 'extra\n' > "$src/notes/说明 file.md"
tar -czf "$work/payload.tgz" -C "$work" "ithte-vps-$pin"
cp "$work/release.tsv" "$work/good"
run 0 "$vp" update --check
has '1.10.0'
[[ $(wc -l < "$log") == 1 && $(cat "$log") == */release.tsv ]] || fail '--check 下载了版本信息以外的内容'
version 1.9.0
for bad in '1.20' '01.1.1' '-1.0.0' 'v1.0.0' '1.2.3;id' '1.2.3-beta'; do
  sed "s/^1\.10\.0/$bad/" "$work/good" > "$work/release.tsv"
  run 1 "$vp" update --check
  has '版本信息'
done
for mode in add-line truncate nul double-tab; do
  case "$mode" in
    add-line) { cat "$work/good"; echo "touch '$work/executed'"; } > "$work/release.tsv" ;;
    truncate) head -c -2 "$work/good" > "$work/release.tsv" ;;
    nul) { printf '\0'; cat "$work/good"; } > "$work/release.tsv" ;;
    double-tab) sed 's/\t/\t\t/' "$work/good" > "$work/release.tsv" ;;
  esac
  run 1 "$vp" update --check
  [[ ! -e $work/executed ]] || fail '执行了远端元数据'
done
touch "$work/offline"
run 1 "$vp" update --check
has '无法'
rm "$work/offline"
cp "$work/good" "$work/release.tsv"
run 1 "$vp" update
if (( EUID )); then
  has 'sudo -i'
  for action in rollback uninstall; do run 1 env VPSDAZI_TEST_MODE=1 "$vp" "$action"; has 'sudo -i'; done
  echo 'ok - 更新查询、解析、来源与非 root 拦截。安装版交互切换与卸载需隔离 root 环境。'
  exit 0
fi
has '交互终端'
pty '' 0 update
has '取消'
if grep -Fq '/install.sh' "$log"; then fail '未同意即下载更新程序'; fi
cp "$work/install.sh" "$work/good-sh"
echo "touch '$work/executed'" >> "$work/install.sh"
pty y 1 update
has '校验'
[[ ! -e $work/executed ]] || fail '执行了损坏的安装器'
cp "$work/good-sh" "$work/install.sh"
sed 's/^1\.10\.0/1.10.1/' "$work/good" > "$work/release.tsv"
pty y 1 update
has '校验'
version 1.9.0
cp "$work/good" "$work/release.tsv"
mkdir -p "$state/backups"
echo keep > "$state/backups/keep"
pty y 0 update
version 1.10.0
[[ $(readlink "$lib/previous") == versions/1.9.0 ]] || fail '上一版本登记不正确'
run 0 "$vp" update
has '最新'
sed 's/^1\.10\.0/1.9.0/' "$work/good" > "$work/release.tsv"
run 0 "$vp" update
has '降级'
version 1.10.0
touch "$work/offline"
calls=$(wc -l < "$log")
pty n 0 rollback
version 1.10.0
# 旧版可能无法识别插件维护中的恢复标记。回退或卸载不能让这类记录失去保护。
cloud_state="$state/cloud-backups/example"
mkdir -p "$cloud_state"
printf 'pending\n' > "$cloud_state/pending"
for action in rollback uninstall; do
  pty y 1 "$action"
  has '插件维护待核对'
  version 1.10.0
  [[ -f $cloud_state/pending && $(readlink "$lib/previous") == versions/1.9.0 ]] || fail '恢复标记或回退目标被改动'
done
mv "$cloud_state/pending" "$cloud_state/verified"
ln -s "$cloud_state/verified" "$cloud_state/pending"
pty y 1 rollback
has '插件维护待核对'
version 1.10.0
rm "$cloud_state/pending"
# 当前版本损坏时仍可退回健康版本，但不能承诺能再次切回损坏版本。
cp "$lib/versions/1.10.0/README.md" "$work/clean-doc"
echo damaged >> "$lib/versions/1.10.0/README.md"
pty y 0 rollback
version 1.9.0
has '无法自动切回'
pty y 1 rollback
has '完整性校验没过'
version 1.9.0
cp "$work/clean-doc" "$lib/versions/1.10.0/README.md"
pty y 0 rollback
version 1.10.0
[[ $(wc -l < "$log") == "$calls" ]] || fail '离线回退触发联网'
pty '' 0 uninstall
version 1.10.0
touch "$state/ssh-restore-snapshot.state"
pty y 1 uninstall
has '安全网'
rm "$state/ssh-restore-snapshot.state"
(
  exec 7>>"$state/.mutation.lock"
  flock -n 7
  pty y 1 uninstall
  has '正在'
)
version 1.10.0
pty y 0 uninstall
[[ ! -e $vp && ! -L $vp && ! -e $lib/current && ! -L $lib/current && ! -e $lib/versions/1.10.0 ]] || fail '自有程序未清理'
[[ $(cat "$base/bin/vpsdazi") == original && $(cat "$state/backups/keep") == keep ]] || fail '误删原版或备份'
echo 'ok - 安装版更新、确认、离线回退、拒绝降级、卸载与数据隔离'
