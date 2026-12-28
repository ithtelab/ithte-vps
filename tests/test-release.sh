#!/usr/bin/env bash
# 用独立小仓库复现「源码 A → 发布文件 B」，不联网、不执行真实安装。
set -euo pipefail
unset CDPATH GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
root=$(cd -- "$(dirname -- "$0")/.." && pwd -P)
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
repo="$tmp/repo"
mkdir -p "$repo"/{bin,core,catalog,docs,scripts}
cp "$root"/scripts/{gen-manifest,build-installer,check-release}.sh "$repo/scripts/"
cd "$repo"
fail() { printf 'FAIL - %s\n' "$*" >&2; exit 1; }
reject() {
  local reason=$1
  shift
  if "$@" >"$tmp/err" 2>&1; then fail "意外放行：$reason"; fi
  grep -Fq "$reason" "$tmp/err" || { cat "$tmp/err" >&2; fail "未说明原因：$reason"; }
}
commit() { git add -A; git commit -qm "$1"; }
build() { bash scripts/build-installer.sh "$@"; }
check() { bash scripts/check-release.sh .; }
record() {
  printf '1.2.3\t%s\t%s\n' "$pin" "$(sha256sum install.sh | cut -d' ' -f1)"
}

git init -q
git config user.name 'Release test'
git config user.email 'release@example.invalid'
git config core.autocrlf false
printf 'iThte VPS 1.2.3\n' > README.md
printf '## 1.2.3\n' > CHANGELOG.md
printf 'MIT\n' > LICENSE
printf '#!/bin/bash\nVPSDAZI_VERSION="1.2.3"\n' > bin/vpsdazi
printf '#!/bin/bash\nexit 0\n' > bin/vp
chmod 755 bin/vp
printf '# core\n' > core/vp.sh
printf 'test\n' > catalog/tools.tsv
printf 'test\n' > docs/guide.md
cat > scripts/install-engine.sh <<'ENGINE'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$VPSDAZI_RELEASE_VERSION" "$VPSDAZI_PIN_COMMIT" > "$1"
grep -q '^bin/vp ' <<< "$MANIFEST_TEXT"
ENGINE

# 开发态允许未提交的源码，不能拿开发态标记冒充发布。
build
pin=UNPUBLISHED
record | cmp - release.tsv
cp bin/vpsdazi "$tmp/version"
printf 'VPSDAZI_VERSION="1.2.4"\n' >> bin/vpsdazi
reject '三段数字版本号' build --dev
cp "$tmp/version" bin/vpsdazi
[[ $(tail -n 1 install.sh) == '}' ]] || fail '缺少外层命令组'
sed '$d' install.sh > "$tmp/cut.sh"
if bash "$tmp/cut.sh" "$tmp/started" 2>/dev/null; then fail '截断脚本返回成功'; fi
[[ ! -e "$tmp/started" ]] || fail '安装器截断时执行了部分逻辑'
# 组装清单发生在引擎设置 PATH 前，不能使用 PATH 上同名的外部命令。
printf '#!/bin/bash\nexit 1\n' > "$tmp/cat"
chmod 755 "$tmp/cat"
PATH="$tmp:$PATH" bash install.sh "$tmp/started"
printf '1.2.3\nUNPUBLISHED\n' | cmp - "$tmp/started"
git add -A
git update-index --chmod=+x bin/vp
git commit -qm '源码 A'
pin=$(git rev-parse HEAD)
reject 'PIN' check
reject 'PIN' build main
reject '本地没有 PIN' build 0000000000000000000000000000000000000000
printf 'dirty\n' > note
reject '工作树' build "$pin"
rm note

# 发布只换根目录的两个文件，重复构建必须逐字节一致。
build "$pin"
record | cmp - release.tsv
bash install.sh "$tmp/started"
printf '1.2.3\n%s\n' "$pin" | cmp - "$tmp/started"
bash scripts/gen-manifest.sh . > "$tmp/manifest"
sed -n '/^__MANIFEST_BEGIN__$/,/^__MANIFEST_END__$/p' install.sh | sed '1d;$d' | cmp - "$tmp/manifest"
commit '发布 B'
check
build "$pin" .
[[ -z $(git status --porcelain) ]] || fail '重新生成后工作树变动'
cp install.sh release.tsv "$tmp/"

# 即使同步更新 release.tsv 的摘要，也必须能检出安装器逻辑或内嵌清单的改动。
printf '1.2.3\t%s\t%064d\n' "$pin" 0 > release.tsv
commit '错误摘要'
reject 'release.tsv' check
cp "$tmp/release.tsv" .
printf '\n' >> release.tsv
commit '多余空行'
reject 'release.tsv' check
cp "$tmp/release.tsv" .
sed -i 's/^set -euo pipefail$/set -eu/' install.sh
record > release.tsv
commit '安装器发生额外修改'
reject 'install.sh' check
sed '/^bin\/vp /d' "$tmp/install.sh" > install.sh
record > release.tsv
commit '少登记一项'
reject 'install.sh' check
cp "$tmp"/{install.sh,release.tsv} .
printf '## 1.2.4\n' > CHANGELOG.md
commit '更新记录版本错误'
reject 'CHANGELOG.md' check
printf '## 1.2.3\n' > CHANGELOG.md
commit '修正版本'
check

# 同一棵树的旁支提交不能作为 PIN；Git 文件模式变化即使字节相同也拒绝。
other=$(git commit-tree -m '孤立提交' "$pin^{tree}")
reject '祖先' build "$other"
chmod 644 bin/vp
git update-index --chmod=-x bin/vp
git commit -qm '入口丢失执行位'
reject '安装范围' check
reject '100755' build "$(git rev-parse HEAD)"
chmod 755 bin/vp
git update-index --chmod=+x bin/vp
printf 'new\n' >> core/vp.sh
commit '源码已改变'
reject '安装范围' check
reject '安装范围' build "$pin"

# Git 忽略的额外安装文件也不能混入 A；开发态拒绝特殊路径和链接。
printf '/docs/ignored\n' >> .git/info/exclude
touch docs/ignored
reject '清单' build "$(git rev-parse HEAD)"
rm docs/ignored
touch 'docs/a b'
reject '路径' build --dev
rm 'docs/a b'
case "$(uname -s)" in
  Linux)
    ln -s ../LICENSE docs/link
    reject '普通文件' build --dev
    rm docs/link
    ln -s docs/guide.md release-link
    mv -T release-link release.tsv
    reject 'release.tsv' build --dev
    [[ $(cat docs/guide.md) == test ]] || fail '生成时写穿了链接' ;;
esac
echo 'ok - 独立发布、清单、版本、入口模式、截断保护和可重复构建'
