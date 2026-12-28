#!/usr/bin/env bash
# 只读检查发布提交 B。既比对源码 A 的清单，也检查完整安装逻辑和发行记录。
set -euo pipefail
unset CDPATH
# shellcheck source=scripts/build-installer.sh
source "$(dirname -- "$0")/build-installer.sh"

(( $# <= 1 )) || release_fail '用法：bash scripts/check-release.sh [仓库目录]'
cd -- "${1:-.}"
for file in install.sh release.tsv CHANGELOG.md; do
  [[ -f $file && ! -L $file ]] || release_fail "缺少普通文件：$file"
done
pin=$(sed -n 's/^VPSDAZI_PIN_COMMIT="\(.*\)"$/\1/p' install.sh)
release_require_pin "$pin"
for file in install.sh release.tsv CHANGELOG.md; do
  mode=$(git ls-tree HEAD -- "$file" | cut -d' ' -f1)
  [[ $mode == 100644 || $mode == 100755 ]] || release_fail "$file 未登记为普通文件。"
  git cat-file blob "HEAD:$file" | cmp -s - "$file" || release_fail "$file 内容与 Git 记录不一致。"
done
version=$(release_version)
changelog=$(awk '/^## [0-9]/ {print $2; exit}' CHANGELOG.md)
[[ $version == "$changelog" ]] || release_fail "CHANGELOG.md 的首个发行版本与 bin/vpsdazi $version 不一致。"

temp=$(mktemp -d)
trap 'rm -rf -- "$temp"' EXIT
release_render "$pin" "$temp"
for file in install.sh release.tsv; do
  cmp -s "$temp/$file" "$file" || release_fail "$file 与 PIN 重建结果不一致，请用 scripts/build-installer.sh 重新生成。"
done
printf '发布检查通过，iThte VPS %s，PIN=%s。清单、安装器和 release.tsv 已核对。\n' "$version" "$pin"
