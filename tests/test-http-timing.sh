#!/usr/bin/env bash
# shellcheck disable=SC2317,SC2329 # 桩函数由 core/commands.sh 间接调用
# 网站计时与旧网站检查共用的请求逻辑。所有网络与装包入口均由桩替代。
set -u
cd "$(dirname "$0")/.." || exit 1
. core/commands.sh

calls=$(mktemp) || exit 1
trap 'rm -f -- "$calls"' EXIT
unset http_proxy https_proxy HTTPS_PROXY ALL_PROXY all_proxy
out="" deps_rc=0 have_curl=1 have_wget=1 curl_rc=0
reply='200 0.011000 0.033000 0.066000 0.110000 0.165000'
ui_notice() { printf '%s\n' "$1"; }
ui_prompt() { printf '%s' "$1"; }
vpscmd_have() {
  case "$1" in curl) [ "$have_curl" = 1 ] ;; wget) [ "$have_wget" = 1 ] ;; *) return 1 ;; esac
}
tool_require_commands() {
  printf '安装检查 %s\n' "$*" >> "$calls"
  return "$deps_rc"
}
curl() {
  echo curl >> "$calls"
  # -q 必须排第一。只允许一个 URL，不跟随重定向、不读取用户配置或扩展 URL。
  [[ $1 == -q && ${*: -2:1} == -- && ${!#} == "$target" ]] || return 91
  [[ " $* " == *' -g '* && " $* " == *' --proto =http,https '* && " $* " == *' -m 10 '* ]] || return 92
  [[ " $* " != *' -L '* && " $* " != *' --location '* && " $* " != *' -k '* ]] || return 93
  [[ "$*" == *'%{time_namelookup} %{time_connect} %{time_appconnect} %{time_starttransfer} %{time_total}'* ]] || return 94
  printf '上游可能在错误中回显敏感内容 %s\n' "$target" >&2
  printf '%s' "$reply"
  return "$curl_rc"
}
timeout() {
  [[ $2 == wget && ${!#} == "$target" ]] || return 98
  echo wget >> "$calls"
  echo '  HTTP/1.1 204 No Content'
}

fail() { printf '失败：%s\n%s\n' "$1" "$out" >&2; exit 1; }
expect_rc() {
  local expected=$1 rc=0
  shift
  : > "$calls"
  out=$("$@" 2>&1) || rc=$?
  [ "$rc" -eq "$expected" ] || fail "期望退出码 $expected，实际 $rc"
  [[ $out != *SECRET* ]] || fail '输出包含敏感内容'
}
contains() { [[ $out == *"$1"* ]] || fail "缺少 $1"; }
no_calls() { [ ! -s "$calls" ] || fail '不应发起请求或检查安装'; }

# 原检查入口必须在访问前拦截含凭据的 URL。
target='https://user:SECRET@example.org/'
expect_rc 0 vpscmd_net_website <<< "$target"
contains '网址不合法'
no_calls

for target in '' 'ftp://example.org' 'http://' 'https://:443/' 'https://user:SECRET@example.org/' \
  'https://example.org:65536' 'https://example.org:0' 'http://example.org:80:443' \
  'https://example.org/;id' "https://example.org/\$(id)" 'http://example.org/ text' \
  $'https://example.org/\e[31m' $'http://example.org/\nhttp://other.test/'; do
  expect_rc 2 tool_http_timing "$target"
  no_calls
done
expect_rc 2 tool_http_timing </dev/null
no_calls
expect_rc 2 tool_http_timing 'https://example.org/' --location
no_calls

target='https://example.org:443/check/{1,2}?token=SECRET'
expect_rc 0 tool_http_timing "$target"
[[ $(<"$calls") == $'安装检查 curl ca-certificates\ncurl' ]] || fail '每次只运行一次 curl'
contains 'HTTP 200'
contains 'DNS 解析  11.00 ms'
contains 'TCP 建连  22.00 ms'
contains 'TLS 握手  33.00 ms'
contains '请求等待  44.00 ms'
contains '响应传输  55.00 ms'
contains '首字节    110.00 ms'
contains '总耗时    165.00 ms'

target='http://[::1]:8080/path?x=[1-4]'
reply='302 0.001 0.003 0.000 0.010 0.021'
expect_rc 0 tool_http_timing <<< "$target"
[[ $(<"$calls") == $'安装检查 curl\ncurl' ]] || fail '普通 HTTP 仅使用 curl'
contains 'HTTP 302'
contains 'TLS 握手  未使用'
contains '请求等待  7.00 ms'
contains '首字节    10.00 ms'
target='https://example.org?token=SECRET'
reply='404 0.010 0.030 0.070 0.100 0.120'
HTTPS_PROXY='https://proxy:SECRET@proxy.invalid' expect_rc 0 tool_http_timing "$target"
contains 'HTTP 404'
contains '代理'
contains '总耗时    120.00 ms'

# 即使收到响应头，传输异常也不能报成功。计时缺失、乱序时不能编造分段。
curl_rc=28
reply='200 0.010 0.030 0.070 0.100 10.000'
expect_rc 1 tool_http_timing "$target"
contains '访问失败'
contains '超时'
[[ $out != *'网站可以访问'* ]] || fail '未完成的请求不能报成功'
curl_rc=0
for reply in '000 0 0 0 0 0' '200 0.020 0.010 0.030 0.040 0.060' \
  '200 0 0.01 0 0.03 0.04' '200 0 0.01 0.02 0.03 nan' '200 0.012' \
  $'200 0.01 0.02 0.03 0.04 0.05\n200 0.01 0.02 0.03 0.04 0.05'; do
  expect_rc 1 tool_http_timing "$target"
  [[ $out != *'TCP 建连'* ]] || fail '无效计时不能展示分段'
done
deps_rc=2
expect_rc 2 tool_http_timing "$target"
[[ $(<"$calls") == '安装检查 curl ca-certificates' ]] || fail '取消安装后不应联网'
deps_rc=1
expect_rc 1 tool_http_timing "$target"
[[ $(<"$calls") == '安装检查 curl ca-certificates' ]] || fail '缺少依赖不能运行'

# 日常运维不装包，缺 curl 时保持 wget 降级。
reply='503 0.001 0.002 0.003 0.004 0.005'
expect_rc 0 vpscmd_net_website <<< "$target"
contains 'HTTP 503'
contains '总耗时    5.00 ms'
[[ $(<"$calls") == 'curl' ]] || fail '运维入口不应触发安装'
have_curl=0
expect_rc 0 vpscmd_net_website <<< "$target"
contains 'HTTP 204'
[[ $(<"$calls") == 'wget' ]] || fail '缺少 curl 时未降级'
have_wget=0
expect_rc 0 vpscmd_net_website <<< "$target"
contains '不会自动安装'
no_calls
echo '通过：网站计时、输入校验、请求边界、依赖与运维入口'
