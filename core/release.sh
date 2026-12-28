# shellcheck shell=bash
# 只在用户主动选择时访问本项目。版本记录是数据，不能 source 或 eval。
_vp_newer() {
  local newest
  [[ $1 != "$2" ]] || return 1
  newest=$(printf '%s\n%s\n' "$1" "$2" | LC_ALL=C sort -V | tail -n 1) || return 1
  [[ $newest == "$1" ]]
}

_vp_release_fetch() {
  local file=$1 dest=$2 limit=$3
  local origin='https://raw.githubusercontent.com/ithtelab/ithte-vps/main'
  command curl -qfsSL --proto '=https' --proto-redir '=https' --tlsv1.2 \
    --connect-timeout 10 --max-time 60 --retry 1 --max-filesize "$limit" \
    "$origin/$file" -o "$dest" &&
    [[ -s $dest && $(stat -c %s "$dest") -le $limit ]]
}

_vp_release_read() {
  local record=$1 part='(0|[1-9][0-9]*)'
  # 只接受一条以 LF 结束的规范 TSV。逐字节比对可排除 NUL、多列、尾随行。
  IFS=$'\t' read -r version pin digest < "$record" &&
    [[ $version =~ ^$part\.$part\.$part$ && $pin =~ ^[0-9a-f]{40}$ && $digest =~ ^[0-9a-f]{64}$ ]] &&
    printf '%s\t%s\t%s\n' "$version" "$pin" "$digest" | cmp -s - "$record"
}

_vp_installer_matches() {
  local file=$1 hash
  hash=$(sha256sum -- "$file") &&
    [[ ${hash%% *} == "$digest" &&
       $(grep '^VPSDAZI_RELEASE_VERSION=' "$file") == "VPSDAZI_RELEASE_VERSION=\"$version\"" &&
       $(grep '^VPSDAZI_PIN_COMMIT=' "$file") == "VPSDAZI_PIN_COMMIT=\"$pin\"" ]] &&
    /bin/bash -n "$file"
}

_vp_update() (
  # 子 shell 限定临时文件、umask 和清理钩子，避免改变菜单或状态模块的 EXIT。
  local check=$1 update_tmp version pin digest entry="$VP_INSTALL_PREFIX/bin/vp"
  local dep
  for dep in curl cmp stat mktemp sort tail; do
    command -v "$dep" >/dev/null 2>&1 || { echo "缺少命令 $dep，无法检查版本。" >&2; return 1; }
  done
  if (( !check )); then
    command -v sha256sum >/dev/null 2>&1 || { echo '缺少 sha256sum，无法校验更新。' >&2; return 1; }
  fi
  umask 077
  update_tmp=$(mktemp -d /tmp/ithte-vps-update.XXXXXXXX) || return 1
  trap 'rm -rf -- "$update_tmp"' EXIT
  if ! _vp_release_fetch release.tsv "$update_tmp/release.tsv" 1024 ||
     ! _vp_release_read "$update_tmp/release.tsv"; then
    echo '无法确认 GitHub 上的版本信息，未执行更新。请检查网络后重试。' >&2
    return 1
  fi
  printf 'iThte VPS  ·  当前 v%s  ·  发行 v%s\n' "$VPSDAZI_VERSION" "$version"
  if [[ $version == "$VPSDAZI_VERSION" ]]; then
    echo '已是最新版本。'
    return 0
  fi
  if ! _vp_newer "$version" "$VPSDAZI_VERSION"; then
    echo '当前版本高于远端发行版本，已跳过降级。'
    return 0
  fi
  printf '发现新版 v%s  ·  ithtelab/ithte-vps@%.12s\n' "$version" "$pin"
  echo '更新说明  https://github.com/ithtelab/ithte-vps/blob/main/CHANGELOG.md'
  if [[ $check == 1 ]]; then
    echo '运行 vp update 可查看影响并确认安装。'
    return 0
  fi
  if [[ ! -t 0 || ! -t 1 ]]; then
    echo '更新需要交互终端，未执行更新。' >&2
    return 1
  fi
  echo '将从 GitHub 下载并校验安装器和程序文件，保留当前版本、配置与备份。'
  if ! confirm_danger "将 iThte VPS 更新到 v$version 吗？"; then
    echo '已取消更新。'
    return 0
  fi
  if ! _vp_release_fetch install.sh "$update_tmp/install.sh" 1048576 ||
     ! _vp_installer_matches "$update_tmp/install.sh"; then
    echo '安装器下载或校验失败，未切换版本。稍后可重试 vp update。' >&2
    return 1
  fi
  VPSDAZI_INSTALL_PREFIX="$VP_INSTALL_PREFIX" /bin/bash "$update_tmp/install.sh" --no-run \
    "--from=${VPSDAZI_HOME##*/}" || return 1
  if [[ $("$entry" --version) != "iThte VPS $version" ]]; then
    echo '更新后入口与预期版本不一致，请运行 vp doctor 核对。' >&2
    return 1
  fi
)

vp_manage() {
  local action=$1 check=0 lib="$VP_INSTALL_PREFIX/lib/ithte-vps"
  if [[ $action == update && $# == 2 && $2 == --check ]]; then
    check=1
  elif (( $# != 1 )); then
    echo '用法：vp update [--check] | vp rollback | vp uninstall' >&2
    return 2
  fi
  if [[ -z $VP_INSTALL_PREFIX ]]; then
    echo "iThte VPS  v$VPSDAZI_VERSION  ·  当前从源码运行"
    echo 'https://github.com/ithtelab/ithte-vps'
    echo '源码目录不会自动更新，也不会卸载或回退其他安装。'
    if (( check )); then return 0; fi
    return 2
  fi
  if (( !check && EUID != 0 )); then
    echo '管理安装需要 root，请先执行 sudo -i。' >&2
    return 1
  fi
  if [[ ! -L $lib/current || ! $VPSDAZI_HOME -ef $lib/current ]]; then
    echo '当前版本已变更或安装记录异常，请重新运行 vp。' >&2
    return 1
  fi
  case "$action" in
    update) _vp_update "$check" ;;
    rollback|uninstall)
      VPSDAZI_INSTALL_PREFIX="$VP_INSTALL_PREFIX" /bin/bash "$VPSDAZI_HOME/scripts/install-engine.sh" \
        "--$action" "--from=${VPSDAZI_HOME##*/}" ;;
    *) return 2 ;;
  esac
}
