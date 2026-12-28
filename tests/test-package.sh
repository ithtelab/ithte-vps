#!/usr/bin/env bash
# 发布提交专用。在私有前缀内用固定 Git 提交重放管道安装，不依赖远端缓存。
set -euo pipefail
unset BASH_ENV ENV CDPATH VPSDAZI_SOURCE_DIR VPSDAZI_TARBALL_URL VPSDAZI_TEST_MODE VPSDAZI_INSTALL_PREFIX
cd "$(dirname "$0")/.."
IFS=$'\t' read -r version pin digest < release.tsv
[[ $pin =~ ^[a-f0-9]{40}$ && $digest == "$(sha256sum install.sh | cut -d' ' -f1)" ]] ||
  { echo '请先用完整发布记录运行 bash scripts/check-release.sh .' >&2; exit 1; }
test_dir=$(mktemp -d)
trap 'rm -rf -- "$test_dir"' EXIT
prefix="$test_dir/prefix"
mkdir -p "$prefix/bin"
printf 'original\n' > "$prefix/bin/vpsdazi"
git archive --format=tar.gz --prefix="ithte-vps-$pin/" -o "$test_dir/package.tar.gz" "$pin"
install_archive() {
  env VPSDAZI_TEST_MODE=1 VPSDAZI_TARBALL_URL="file://$test_dir/package.tar.gz" \
    VPSDAZI_STATE_DIR="$test_dir/state" VPSDAZI_INSTALL_PREFIX="$prefix" /bin/bash
}
# 以 stdin 按公开命令的方式运行，文件未传完时不得先执行。
if sed '$d' install.sh | install_archive > "$test_dir/rejected" 2>&1; then
  echo '安装器不完整时仍返回成功。' >&2
  exit 1
fi
[[ ! -e $prefix/lib && ! -L $prefix/bin/vp ]]
install_archive < install.sh
install_archive < install.sh > "$test_dir/repeated"
grep -Fq '已是当前版本' "$test_dir/repeated"
[[ $(readlink "$prefix/lib/ithte-vps/current") == "versions/$version" ]]
[[ ! -L $prefix/lib/ithte-vps/previous && $(cat "$prefix/bin/vpsdazi") == original ]]
(
  cd "$test_dir"
  export PATH="$prefix/bin:$PATH"
  [[ $(command -v vp) == "$prefix/bin/vp" && $(vp --version) == "iThte VPS $version" ]]
  vp doctor > doctor.log
  grep -Fq '自检完成' doctor.log
  if grep -Fq '：缺失' doctor.log; then exit 1; fi
)
echo "ok - 发行包 $version 的安装、复装、全局启动与自检"
