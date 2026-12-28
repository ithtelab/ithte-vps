#!/usr/bin/env bash
# 输出「相对路径 SHA-256」。本地检查读文件，发布检查从 Git 对象独立计算。
# install.sh 与 release.tsv 是生成结果，不进入清单，避免自引用。
set -euo pipefail
unset CDPATH
export LC_ALL=C GIT_NO_REPLACE_OBJECTS=1 GIT_NO_LAZY_FETCH=1

fail() { printf '%s\n' "$*" >&2; exit 1; }
pin=
case ${1:-} in
  -h|--help)
    echo '用法：bash scripts/gen-manifest.sh [--pin <完整提交号>] [仓库目录]'
    echo '生成安装器请用 bash scripts/build-installer.sh --help。'
    exit 0 ;;
  --pin)
    [[ ${2:-} =~ ^[0-9a-f]{40}$ ]] || fail 'PIN 需要 40 位小写提交号。'
    pin=$2
    shift 2 ;;
esac
(( $# <= 1 )) || fail '参数过多，请查看 --help。'
cd -- "${1:-.}"
scope=(bin core catalog docs scripts README.md LICENSE)

# 用 NUL 分隔路径，先拒绝换行、空格等无法写入清单的名字。
check_path() {
  [[ $1 =~ ^[A-Za-z0-9._/-]+$ && $1 != /* && $1 != *..* ]] ||
    fail "清单路径含不支持的字符：$1"
}

if [[ -n $pin ]]; then
  # 还要比较文件模式。单独核对哈希看不出入口丢失执行位。
  git diff --quiet --no-ext-diff "$pin" HEAD -- "${scope[@]}" ||
    fail '当前提交与 PIN 在安装范围内有差异，请先定版源码再生成安装器。'
  git ls-tree -rz "$pin" -- "${scope[@]}" |
    while IFS= read -r -d '' entry; do
      path=${entry#*$'\t'}
      check_path "$path"
      read -r mode type oid <<< "${entry%%$'\t'*}"
      [[ $type == blob && ( $mode == 100644 || $mode == 100755 ) ]] ||
        fail "PIN 中只允许普通文件：$path ($mode)"
      [[ $path != bin/vp || $mode == 100755 ]] || fail 'bin/vp 的 Git 模式必须为 100755。'
      hash=$(git cat-file blob "$oid" | sha256sum)
      printf '%s %s\n' "$path" "${hash%% *}"
    done | sort
else
  for dir in bin core catalog docs scripts; do
    [[ -d $dir && ! -L $dir ]] || fail "清单需要普通目录：$dir"
  done
  for path in bin/vp bin/vpsdazi scripts/install-engine.sh README.md LICENSE; do
    [[ -f $path && ! -L $path ]] || fail "清单需要普通文件：$path"
  done
  find "${scope[@]}" ! -type d -print0 | sort -z |
    while IFS= read -r -d '' path; do
      check_path "$path"
      [[ -f $path && ! -L $path ]] || fail "清单只接受普通文件：$path"
      hash=$(sha256sum -- "$path")
      printf '%s %s\n' "$path" "${hash%% *}"
    done
fi
