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
