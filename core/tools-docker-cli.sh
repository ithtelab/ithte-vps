# shellcheck shell=bash
# 两个 Docker 终端工具只在本次运行的私有目录展开。下载入口、版本、
# 体系结构和 SHA256 来自 catalog/locks.tsv，不调用本机同名第三方脚本。

_tool_lazydocker_compatible() {
  local versions cli daemon client_api server_api extra value
  versions=$(docker version --format '{{.Client.Version}} {{.Server.Version}} {{.Client.APIVersion}} {{.Server.APIVersion}}' 2>/dev/null) || return 1
  IFS=' ' read -r cli daemon client_api server_api extra <<< "$versions"
  [[ -z "$extra" && "$versions" != *$'\n'* ]] || return 1
  for value in "$cli" "$daemon"; do
    [[ "$value" =~ ^([1-9][0-9]{0,3})\.[0-9]+\.[0-9]+([-+~][a-zA-Z0-9._+~-]+)?$ ]] || return 1
    (( BASH_REMATCH[1] >= 29 )) || return 1
  done
  for value in "$client_api" "$server_api"; do
    [[ "$value" =~ ^([1-9][0-9]{0,2})\.([0-9]{1,3})$ ]] || return 1
    (( BASH_REMATCH[1] > 1 || 10#${BASH_REMATCH[2]} >= 24 )) || return 1
  done
  return 0
}

_tool_docker_cli_session() {
  local id="$1" names="$2" dir="$3" term rc=0
  # -C 只跳过 dockcheck.config，继承的 AutoSelfUpdate、AutoPrune 等仍
  # 会改变行为。用空环境和临时 HOME，避免沿用更新策略和私仓凭据。
  local -a clean=(env -i -C "$dir" "PATH=$dir:$PATH" "HOME=$dir" LANG=C.UTF-8 DOCKER_HOST=unix:///var/run/docker.sock)
  if [ "$id" = lazydocker ]; then
    tool_fetch_verified lazydocker "$dir/package.tgz" || return $?
    if ! TAR_OPTIONS='' GZIP='' tar -xOzf "$dir/package.tgz" -- lazydocker > "$dir/lazydocker" ||
       [ ! -s "$dir/lazydocker" ] || ! chmod 700 "$dir/lazydocker"; then
      echo 'Lazydocker 解包失败，未启动。' >&2
      return 1
    fi
    case "${TERM:-}" in ''|unknown|dumb) term=xterm-256color ;; *) term=$TERM ;; esac
    echo '按 q 退出 Lazydocker。这里的操作会直接影响本机 Docker。'
    tool_run_tty "${clean[@]}" "TERM=$term" "$dir/lazydocker"
    return $?
  fi

  tool_fetch_verified dockcheck "$dir/dockcheck.sh" || return $?
  tool_fetch_verified regctl "$dir/regctl" || return $?
  chmod 700 "$dir/regctl" || return 1
  echo '正在检查运行中的容器，私有仓库可能因未登录而无法查询。'
  # 官方 -C 忽略用户配置，-n 只查更新，-r 包括 docker run 创建的容器，
  # -m 输出纯文本，便于核对每个检查结果。禁止透传额外参数。
  tool_run_tty "${clean[@]}" /bin/bash "$dir/dockcheck.sh" -C -n -r -m > "$dir/result" || rc=$?
  # 上游遇到个别镜像查询失败仍可能返回 0 并显示 No updates available。
  # 以实际报告和运行前的容器清单复核，不能把未检查当成已是最新。
  if [ "$rc" -eq 0 ]; then
    awk '
      NR == FNR { pending[$0] = 1; next }
      /^Containers with errors,|^Error! Unexpected output/ { failed = 1 }
      /^Containers on latest version:$/ || /^Containers with updates available:$/ { listing = 1; next }
      /^$/ { listing = 0 }
      listing { delete pending[$0] }
      END { exit (failed || length(pending) > 0) }
    ' - "$dir/result" <<< "$names" || rc=1
  fi
  if [ "$rc" -ne 0 ]; then
    LC_ALL=C sed -e '/^No updates available\.$/d' -e 's/[[:cntrl:]]//g' "$dir/result"
    echo '检查未完成，请核对镜像仓库权限、网络或容器列表变化。未执行更新。' >&2
    return "$rc"
  fi
  LC_ALL=C sed 's/[[:cntrl:]]//g' "$dir/result"
}

tool_docker_cli_app() {
  local id="${1:-}" version dep_version names='' rc=0 dir
  # tool_local_docker 只在当前调用内切换到本机套接字，返回时恢复原环境。
  local DOCKER_HOST="${DOCKER_HOST:-}" DOCKER_CONTEXT="${DOCKER_CONTEXT:-}"
  if [ "$#" -ne 1 ] || ! tool_is_tty; then
    echo '请在交互终端选择工具，不接受额外参数。' >&2
    return 2
  fi
  case "$id" in lazydocker|dockcheck) ;; *) return 2 ;; esac
  version=$(tool_artifact_field "$id" version) || return 2
  [ -n "$version" ] || return 2
  if [[ $id == dockcheck ]]; then
    dep_version=$(tool_artifact_field regctl version) || return 2
    [ -n "$dep_version" ] || return 2
  fi
  tool_local_docker || return $?
  if [ "$id" = lazydocker ]; then
    if ! _tool_lazydocker_compatible; then
      echo 'Lazydocker 需要 Docker 客户端和引擎均为 29 以上，API 至少 1.24。版本不符或无法确认，请使用原生命令。未升级 Docker。' >&2
      return 2
    fi
    echo "将临时下载并校验 Lazydocker $version，打开本机容器管理界面。"
    echo '可查看日志和资源，也能停止、重启或删除容器。请留意业务影响。'
    tool_confirm_action '确认进入 Lazydocker 吗？' || return $?
    tool_require_commands curl tar gzip ca-certificates || return $?
  else
    names=$(docker ps --format '{{.Names}}') || { echo '无法读取运行中的容器。' >&2; return 1; }
    [ -n "$names" ] || { echo '没有运行中的容器，无需检查。'; return 0; }
    if ! docker compose version >/dev/null 2>&1 && ! docker-compose -v >/dev/null 2>&1; then
      echo '未检测到 Compose，将使用普通 Docker 检查镜像。'
    fi
    echo "将临时下载并校验 Dockcheck $version 和 regctl $dep_version。"
    echo '会联网查询脚本版本，并向对应仓库查询镜像名称和标签。只检查，不更新或重建容器。'
    tool_confirm_action '确认检查镜像更新吗？' || return $?
    tool_require_commands curl jq xargs ca-certificates || return $?
  fi
  # 保持 tool_run_tty 在当前 shell 内处理 Ctrl+C，并让菜单知道上游是否已运行。
  dir=$(tool_private_tmpdir "$id") || return 1
  _tool_docker_cli_session "$id" "$names" "$dir" || rc=$?
  if ! rm -rf -- "$dir"; then
    echo "临时目录未清理，请检查 $dir" >&2
    rc=1
  fi
  tool_history run "$id exit=$rc"
  return "$rc"
}
