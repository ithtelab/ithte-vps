#!/usr/bin/env bash
# 安装器和发行记录只在这里生成。check-release.sh 共用同一套构建规则。
set -euo pipefail
unset CDPATH
export LC_ALL=C GIT_NO_REPLACE_OBJECTS=1 GIT_NO_LAZY_FETCH=1
release_scripts=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)

release_fail() { printf '%s\n' "$*" >&2; exit 1; }

release_usage() {
  cat <<'HELP'
用法：bash scripts/build-installer.sh [--dev|<40 位小写提交号>] [仓库目录]
默认使用当前目录，以 UNPUBLISHED 生成开发版，仅供本地安装和测试。

发布步骤
1. 运行 bash scripts/build-installer.sh --dev，测试完毕后提交源码 A。
2. 在干净检出运行 bash scripts/build-installer.sh "$(git rev-parse HEAD)"。
3. 只将根目录 install.sh 和 release.tsv 提交为 B，不压缩合并 A。
4. 运行 bash scripts/check-release.sh .，确保推送时保留 A 与 B 的历史。
HELP
}

release_version() {
  local line number='(0|[1-9][0-9]*)'
  line=$(grep '^VPSDAZI_VERSION=' bin/vpsdazi) || release_fail '缺少 bin/vpsdazi 版本号。'
  [[ $line =~ ^VPSDAZI_VERSION=\"($number\.$number\.$number)\"$ ]] ||
    release_fail 'bin/vpsdazi 需要唯一的三段数字版本号。'
  printf '%s\n' "${BASH_REMATCH[1]}"
}

release_require_pin() {
  local pin=$1 status
  [[ $pin =~ ^[0-9a-f]{40}$ ]] || release_fail 'PIN 必须是完整的 40 位小写提交号。'
  [[ $(git rev-parse --is-inside-work-tree) == true && -z $(git rev-parse --show-prefix) ]] ||
    release_fail '请在 Git 仓库根目录生成和检查发布文件。'
  status=$(git status --porcelain --untracked-files=all) || release_fail '无法确认 Git 工作树状态。'
  [[ -z $status ]] || release_fail '工作树不干净，请先提交或清理改动。'
  [[ $(git cat-file -t "$pin" 2>/dev/null) == commit ]] ||
    release_fail "本地没有 PIN 提交 $pin，请使用包含该提交的完整检出。"
  git merge-base --is-ancestor "$pin" HEAD || release_fail 'PIN 必须是当前提交或其祖先。'
}

# 在独立临时目录内生成完整的两个文件，所有检查通过后才替换目标文件。
release_render() {
  local pin=$1 output=$2 manifest pinned version hash
  manifest=$(bash "$release_scripts/gen-manifest.sh" .)
  if [[ $pin != UNPUBLISHED ]]; then
    pinned=$(bash "$release_scripts/gen-manifest.sh" --pin "$pin" .)
    [[ $manifest == "$pinned" ]] ||
      release_fail '工作区清单与 PIN 文件集合或 SHA-256 不一致，请检查忽略文件和换行符。'
  fi
  version=$(release_version)
  bash -n scripts/install-engine.sh
  {
    cat <<'HEADER'
#!/usr/bin/env bash
# iThte VPS · 由 scripts/build-installer.sh 生成。修改安装逻辑请编辑 scripts/install-engine.sh。
# 首次安装信任从 GitHub 经 HTTPS 获取的本文件。固定提交和内嵌 SHA-256 清单
# 用来核对安装内容。更新时 release.tsv 还会校验安装器本身。两者来自同一仓库，
# 未提供独立签名，无法防范仓库或发布账号失陷。
# 最外层命令组完整解析后才执行，避免下载不完整时提前修改机器。
{
HEADER
    printf 'VPSDAZI_RELEASE_VERSION="%s"\nVPSDAZI_PIN_COMMIT="%s"\n' "$version" "$pin"
    cat <<'START'
MANIFEST_TEXT=$(/bin/cat <<'__VPSDAZI_MANIFEST_EOF__'
__MANIFEST_BEGIN__
START
    printf '%s\n' "$manifest"
    cat <<'END'
__MANIFEST_END__
__VPSDAZI_MANIFEST_EOF__
) || exit 1

END
    # 离线管理加载相邻模块。一行安装必须自包含，不能从运行目录读取代码。
    local line
    while IFS= read -r line || [[ -n $line ]]; do
      case "$line" in
        '# shellcheck source=scripts/cloud-state.sh') continue ;;
        *' # embed-cloud-state') cat scripts/cloud-state.sh ;;
        *) printf '%s\n' "$line" ;;
      esac
    done < scripts/install-engine.sh
    printf '\n}\n'
  } > "$output/install.sh"
  bash -n "$output/install.sh"
  hash=$(sha256sum < "$output/install.sh")
  printf '%s\t%s\t%s\n' "$version" "$pin" "${hash%% *}" > "$output/release.tsv"
  chmod 644 "$output/install.sh" "$output/release.tsv"
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
  case ${1:-} in
    -h|--help) release_usage; exit 0 ;;
    --dev) pin=UNPUBLISHED; shift ;;
    '') pin=UNPUBLISHED ;;
    *)
      if [[ $# == 1 && -d $1 ]]; then pin=UNPUBLISHED
      else pin=$1; shift; [[ $pin =~ ^[0-9a-f]{40}$ ]] || release_fail 'PIN 必须是 40 位小写提交号。'; fi ;;
  esac
  (( $# <= 1 )) || { release_usage >&2; exit 2; }
  cd -- "${1:-.}"
  for target in install.sh release.tsv; do
    [[ ! -L $target && ( ! -e $target || -f $target ) ]] || release_fail "拒绝覆盖非普通文件：$target"
  done
  if [[ $pin != UNPUBLISHED ]]; then release_require_pin "$pin"; fi
  temp=$(mktemp -d ./.installer.XXXXXXXX)
  trap 'rm -rf -- "$temp"' EXIT
  release_render "$pin" "$temp"
  mv -fT -- "$temp/install.sh" install.sh
  mv -fT -- "$temp/release.tsv" release.tsv
  printf '已生成 install.sh 和 release.tsv，PIN=%s\n' "$pin"
fi
