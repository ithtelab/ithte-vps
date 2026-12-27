#!/usr/bin/env bash
# 离线检查目录与下载入口。新增/调整工具时同步评审 fixtures/catalog.tsv。
# 固定下载的实际摘要只存于 locks.tsv，这里检查格式、来源、版本和架构对应关系。
set -eu
cd "$(dirname "$0")/.." || exit 1

LC_ALL=C awk -F '\t' '
function fail(msg) {
  print FILENAME ":" FNR " " $1 ": " msg > "/dev/stderr"
  failed=1
}
function expect_asset(id, kind) {
  kinds[id]=kind
  if (kind=="binary") {
    required[id,"x86_64"]=1
    required[id,"aarch64"]=1
  } else required[id,"any"]=1
}
BEGIN {
  repo["lazydocker"]="jesseduffield/lazydocker"
  repo["regctl"]="regclient/regclient"
  repo["dockcheck"]="mag37/dockcheck"
  repo["gatus"]="TwiN/gatus"
  repo["docker-volume-backup"]="offen/docker-volume-backup"
  image["gatus"]="ghcr.io/twin/gatus"
  image["docker-volume-backup"]="offen/docker-volume-backup"
  args["ipquality"]="-I"
  args["netquality"]="-N"
  args["hardwarequality"]="-H"
  # Dockcheck 的辅助程序不单列工具卡。
  expect_asset("regctl","binary")
}
/^#/ {next}
FILENAME==ARGV[1] {
  if (NF!=6 || $1 !~ /^[a-z0-9-]+$/ || $1=="regctl" || $1 in expected) fail("工具契约格式或 ID 错误")
  expected[$1]=$2 FS $3 FS $4 FS $5
  if ($6!="-") {
    if ($6 !~ /^(0[1-9]|10)$/ || shortcuts[$6]++ || $4=="disabled") fail("精选编号无效或重复")
    shortcut_count++
  }
  if ($3=="external" && ($4=="reviewed" || $4=="restricted")) {
    if ($1 ~ /^(nexttrace|speedtest|ecs|caddy|nezha|ddns|restic|rclone|lazydocker)$/) expect_asset($1,"binary")
    else if ($1 in image) expect_asset($1,"image")
    else expect_asset($1,"script")
  }
  next
}
FILENAME==ARGV[2] {
  if (NF!=22) fail("工具卡应有 22 列")
  for (i=1;i<=22;i++) if ($i=="") fail("工具卡缺少字段 " i)
  if (tools[$1]++ || !($1 in expected)) fail("重复或未登记的工具")
  if (expected[$1] != ($2 FS $15 FS $16 FS $19)) fail("分类、类型、开放状态或优先级不符")
  next
}
{
  id=$1; arch=$10; key=id SUBSEP arch
  if (NF!=10 || !(key in required) || seen[key]++ || $2!=kinds[id]) fail("入口列数、类型或架构错误，或重复登记 " arch)
  if ($3=="" || ($7 "")!=(args[id] "") || $8!="" || $9=="") fail("来源、参数、环境变量或影响说明错误")
  if (!(id in repo)) {
    if ($4!="latest" || $6!="") fail("原有入口须沿用 latest，摘要留空")
    if (id=="docker") {
      if ($3!="docker" || $5!="install.sh") fail("Docker 须走官方 apt 源")
    } else if ($5 !~ /^https:\/\/[^[:space:]]+$/) fail("官方入口须为 HTTPS")
    next
  }
  if ($3!=repo[id] || $4 !~ /^v[0-9]+\.[0-9]+\.[0-9]+$/) fail("固定版本或仓库错误")
  if (id in version && version[id]!=$4) fail("不同架构版本不一致")
  version[id]=$4
  if (length($6)!=64 || $6 !~ /^[0-9a-f]+$/ || $6 ~ /^0+$/ || hashes[$6]++) fail("SHA-256 格式错误或重复")
  if (id in image) {
    if ($5!=(image[id] ":" $4)) fail("镜像名或固定标签错误")
    next
  }
  if (id=="dockcheck") {
    split($5,part,"/")
    if (length(part[6])!=40 || part[6] !~ /^[0-9a-f]+$/ ||
        $5!=("https://raw.githubusercontent.com/" repo[id] "/" part[6] "/dockcheck.sh")) fail("Dockcheck 须使用官方固定提交")
  } else {
    if (id=="lazydocker") asset="lazydocker_" substr($4,2) "_Linux_" (arch=="x86_64" ? "x86_64" : "arm64") ".tar.gz"
    else asset="regctl-linux-" (arch=="x86_64" ? "amd64" : "arm64")
    if ($5!=("https://github.com/" repo[id] "/releases/download/" $4 "/" asset)) fail("下载地址与版本或架构不符")
  }
}
END {
  if (shortcut_count!=10) fail("应有十个精选编号")
  for (id in expected) if (!(id in tools)) fail("缺少工具 " id)
  for (key in required) if (!(key in seen)) {
    split(key,part,SUBSEP)
    fail("缺少入口 " part[1] " " part[2])
  }
  if (failed) exit 1
}
' tests/fixtures/catalog.tsv catalog/tools.tsv catalog/locks.tsv
