#!/usr/bin/env bash
# 按需安装和固定版本下载。只在用户选择工具后调用，回车、EOF 和非终端均不授权。
tool_confirm_action() {
  local answer
  tool_is_tty || { echo '需要交互终端确认，本次未执行。' >&2; return 2; }
  _tool_prompt "$1 [y/N] "
  IFS= read -r answer || answer=''
  case "${answer,,}" in
    y|yes|是) return 0 ;;
    *) echo '已取消。'; return 2 ;;
  esac
}

_tool_install_missing() {
  local rc=0 owned=0
  # 新会话和交互查看器可能长期运行。锁只覆盖 APT 事务，避免子进程继承锁。
  if [[ -z ${_MUTATION_LOCK_FD:-}${_MUTATION_LOCK_DIR:-} ]]; then
    state_mutation_lock || return 1
    owned=1
    if ! _exec_safety_net_gate block; then
      state_mutation_unlock
      return 2
    fi
  fi
  tool_apt_install_silent "$@" || rc=$?
  if (( owned )); then state_mutation_unlock; fi
  return "$rc"
}

_tool_dependency_ready() {
  if [[ $1 == ca-certificates ]]; then
    local bundle="${CURL_CA_BUNDLE:-${SSL_CERT_FILE:-}}"
    if [[ -z $bundle ]]; then bundle=$(tool_sysroot_path /etc/ssl/certs/ca-certificates.crt); fi
    [[ -f $bundle && -s $bundle && -r $bundle ]]
  else
    tool_dep_present "$1"
  fi
}

tool_require_commands() {
  local IFS=' ' cmd pkg
  local -a commands=() packages=()
  for cmd in "$@"; do
    case "$cmd" in
      curl|jq|tmux|lnav|btop|nethogs|gzip|tar|ca-certificates) pkg=$cmd ;;
      xargs) pkg=findutils ;;
      *) echo '未登记的依赖，已取消安装。' >&2; return 2 ;;
    esac
    _tool_dependency_ready "$cmd" && continue
    if [[ $cmd == ca-certificates && -n ${CURL_CA_BUNDLE:-}${SSL_CERT_FILE:-} ]]; then
      echo '自定义证书文件不可读，请检查 CURL_CA_BUNDLE 或 SSL_CERT_FILE。' >&2
      return 2
    fi
    [[ " ${packages[*]} " == *" $pkg "* ]] && continue
    commands+=("$cmd")
    packages+=("$pkg")
  done
  (( ${#packages[@]} )) || return 0
  tool_write_gate || return 2
  echo "缺少依赖 ${commands[*]}。将刷新 APT 软件源并安装 ${packages[*]} 和必要依赖。"
  tool_confirm_action '确认安装后继续？' || return $?
  _tool_install_missing "${packages[@]}" || return $?
  for cmd in "${commands[@]}"; do
    _tool_dependency_ready "$cmd" || { echo "安装后仍找不到 $cmd，已停止。" >&2; return 1; }
  done
}

# 按架构精确选择一个资产。通用项和架构项重叠、重复登记、缺散列都拒绝。
tool_artifact_field() {
  local id=$1 key=$2 arch="${D_ARCH:-}" col
  case "$id" in lazydocker|dockcheck|regctl) ;; *) return 1 ;; esac
  case "$key" in path) col=5 ;; version) col=4 ;; sha256) col=6 ;; *) return 1 ;; esac
  if [[ -z $arch ]]; then arch=$(uname -m) || return 1; fi
  case "$arch" in
    amd64|x86_64) arch=x86_64 ;;
    arm64|aarch64) arch=aarch64 ;;
    *) echo '没有可验证的本机架构下载项，仅支持 amd64 和 arm64。' >&2; return 1 ;;
  esac
  awk -F'\t' -v id="$id" -v arch="$arch" -v col="$col" '
    $1==id && ($10==arch || $10=="any") {
      n++
      if (NF!=10 || $4!~/^v[0-9]+\.[0-9]+\.[0-9]+$/ ||
          length($6)!=64 || $6!~/^[0-9a-f]+$/ || $7!="" || $8!="") bad=1
      if (id=="dockcheck") {
        if ($2!="script" || $3!="mag37/dockcheck" || $10!="any" ||
            $5!~/^https:\/\/raw\.githubusercontent\.com\/mag37\/dockcheck\/[0-9a-f]+\/dockcheck\.sh$/ ||
            length($5)!=length("https://raw.githubusercontent.com/mag37/dockcheck//dockcheck.sh")+40) bad=1
      } else {
        if ($2!="binary" || $10!=arch) bad=1
        if (id=="lazydocker") {
          if ($3!="jesseduffield/lazydocker") bad=1
          file="lazydocker_" substr($4,2) "_Linux_" (arch=="x86_64"?"x86_64":"arm64") ".tar.gz"
        } else {
          if ($3!="regclient/regclient") bad=1
          file="regctl-linux-" (arch=="x86_64"?"amd64":"arm64")
        }
        if ($5!="https://github.com/" $3 "/releases/download/" $4 "/" file) bad=1
      }
      value=$col
    }
    END { if (bad || n!=1) exit 1; print value }
  ' "$LOCKS_FILE"
}

# 调用方传入刚创建的私有目录中的新文件，校验通过后才允许解包或运行。
tool_fetch_verified() (
  local id=$1 dest=$2 url expected actual
  umask 077
  [[ $dest == /* && -d ${dest%/*} && ! -L ${dest%/*} && ! -e $dest && ! -L $dest ]] || return 1
  if ! url=$(tool_artifact_field "$id" path) || ! expected=$(tool_artifact_field "$id" sha256); then
    echo "$id 的固定下载信息不完整，已停止。" >&2; return 1
  fi
  if ! curl -q --proto '=https' --proto-redir '=https' -fsSL --connect-timeout 10 \
      --max-time 120 --max-filesize 67108864 -o "$dest" "$url"; then
    rm -f -- "$dest"
    echo "$id 下载失败，未执行。" >&2; return 1
  fi
  actual=$(tool_sha256_of "$dest")
  if [[ ! -s $dest || -L $dest || $actual != "$expected" ]]; then
    rm -f -- "$dest"
    echo "$id 的 SHA-256 校验失败，未执行。" >&2; return 1
  fi
)

# 调用方用子 shell 或局部变量限定环境。先核实端点，拒绝连接远端或非默认套接字。
tool_local_docker() {
  local host="${DOCKER_HOST:-}" missing=0 server
  if [[ -n ${DOCKER_CONTEXT:-} && $DOCKER_CONTEXT != default ]]; then
    echo '仅支持本机默认 Docker 上下文，请先检查 docker context。' >&2
    return 2
  fi
  if ! tool_dep_present docker; then
    missing=1
  elif [[ -z $host ]]; then
    host=$(docker context inspect --format '{{(index .Endpoints "docker").Host}}' 2>/dev/null) || {
      echo '无法确认 Docker 上下文，未连接引擎。' >&2; return 2
    }
    [[ -n $host ]] || { echo '无法确认 Docker 端点。' >&2; return 2; }
  fi
  case "$host" in
    ''|unix:///var/run/docker.sock|unix:///run/docker.sock) ;;
    *) echo '仅支持本机默认 Docker 套接字，已取消。' >&2; return 2 ;;
  esac
  export DOCKER_HOST=unix:///var/run/docker.sock DOCKER_CONTEXT=''
  if (( missing )); then
    if [[ -S $(tool_sysroot_path /var/run/docker.sock) ]] || tool_dep_present dockerd; then
      echo '检测到已有 Docker 引擎但缺少客户端，请先修复客户端。' >&2
      return 2
    fi
    echo '未找到 Docker。以下安装会添加官方软件源、安装并启动本机引擎。'
    tool_docker || return $?
  fi
  if ! server=$(docker info --format '{{.ServerVersion}}' 2>/dev/null) ||
     [[ ! $server =~ ^[0-9]+\.[0-9]+\.[0-9]+([-+~][a-zA-Z0-9._+~-]+)?$ ]]; then
    echo '无法访问本机 Docker 引擎，请先检查服务和权限。没有自动重启或升级。' >&2
    return 2
  fi
}
