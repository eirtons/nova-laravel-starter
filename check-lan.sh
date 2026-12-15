#!/usr/bin/env bash
# 在项目根目录运行；只读检查，不修改项目、网络或防火墙。
set -eo pipefail

fail() { echo "❌ $*" >&2; exit 1; }
[[ $# == 0 || ($# == 1 && $1 == --skip-lan) ]] || fail "用法：./check-lan.sh [--skip-lan]"
command -v curl >/dev/null || fail "需要在宿主机安装 curl"
env_port() {
    awk -F= -v key="$1" '$1==key {p=$2} END{if (p ~ /^[0-9]+$/) print p; else exit 1}' .env
}
port=$(env_port APP_PORT) || fail "请检查 .env 中的 APP_PORT"
vite=$(env_port VITE_PORT) || fail "请检查 .env 中的 VITE_PORT"
db=$(env_port FORWARD_DB_PORT) || fail "请检查 .env 中的 FORWARD_DB_PORT"

# 读取运行中的容器而不是 compose 配置，避免修改 .env 但尚未重建时误报。
ids=$(docker compose ps -q laravel.test mysql)
[[ -n $ids ]] || fail "没有运行中的 Sail 服务，请先执行 ./vendor/bin/sail up -d"
bindings=$(docker inspect --format '{{range $port, $bindings := .NetworkSettings.Ports}}{{range $bindings}}{{println $port .HostIp .HostPort}}{{end}}{{end}}' $ids)
web_ips=$(awk -v p="$port" '$1=="80/tcp" && $3==p {print $2}' <<< "$bindings")
grep -Fxq -e 0.0.0.0 -e 127.0.0.1 <<< "$web_ips" || fail "Web 未映射到 127.0.0.1:$port，请执行 ./vendor/bin/sail up -d"
grep -Fxq "3306/tcp 127.0.0.1 $db" <<< "$bindings" || fail "MySQL 未映射到 127.0.0.1:$db"
grep -Fxq "$vite/tcp 127.0.0.1 $vite" <<< "$bindings" || fail "Vite 未映射到 127.0.0.1:$vite"
if awk 'NF && $1!="80/tcp" && $2!="127.0.0.1" && $2!="::1" {bad=1} END{exit !bad}' <<< "$bindings"; then
    fail "检测到非 Web 端口对外开放，请将 MySQL、Vite 绑定到 127.0.0.1"
fi

check_site() {
    local base="http://$1:$port" html asset url result css=false js=false
    html=$(curl --noproxy '*' -fsS --connect-timeout 3 --max-time 10 -w '\n%{http_code}' "$base/") || fail "首页不可达：$base/"
    [[ ${html##*$'\n'} == 200 ]] || fail "首页未返回 200：$base/"
    while read -r asset; do
        case "$asset" in
            /build/*) url="$base$asset" ;;
            "$base"/build/*) url="$asset" ;;
            *) fail "首页资源使用了其他地址：$asset，请检查 ASSET_URL 和 Vite 配置" ;;
        esac
        result=$(curl --noproxy '*' -fsS --connect-timeout 3 --max-time 10 -o /dev/null -w '%{http_code} %{content_type}' "$url") || fail "资源不可达：$url"
        case "$asset $result" in
            *.css" 200 text/css"*) css=true ;;
            *.js" 200 "*javascript*) js=true ;;
            *) fail "资源响应异常：$result $url" ;;
        esac
    done < <(grep -Eo '(src|href)="[^"]*/build/[^"]+\.(css|js)"' <<< "$html" | cut -d'"' -f2 | sort -u)
    $css && $js || fail "未找到构建后的 CSS 和 JS：$base/。请停止 Vite 热更新并运行 ./vendor/bin/sail npm run build"
    echo "✅ $base/  首页、CSS、JS 均可访问"
}

check_site 127.0.0.1
if [[ ${1:-} == --skip-lan ]]; then
    echo "⚠️ 已显式跳过局域网检查，未验证局域网访问"
    exit 0
fi

# 使用默认路由选源地址，不向外发送数据；多网卡时可以手工指定。
if [[ -z ${LAN_IP:-} ]]; then
    if [[ $OSTYPE == darwin* ]]; then
        LAN_IP=$(ipconfig getifaddr "$(route -n get default | awk '/interface:/{print $2}')" || true)
    elif command -v ip >/dev/null; then
        LAN_IP=$(ip -4 route get 1.1.1.1 | awk '{for (i=1;i<NF;i++) if ($i=="src") print $(i+1)}' || true)
    fi
fi
[[ ${LAN_IP:-} =~ ^[0-9]+(\.[0-9]+){3}$ && $LAN_IP != 127.* && $LAN_IP != 0.* ]] || fail "无法确定局域网 IPv4，请用 LAN_IP=本机内网IP ./check-lan.sh"
if [[ $OSTYPE == darwin* ]]; then
    addresses=$(ifconfig | awk '$1=="inet" {print $2}')
elif command -v ip >/dev/null; then
    addresses=$(ip -o -4 addr show scope global | awk -F'[ /]+' '{print $4}')
else
    addresses=$(hostname -I | tr ' ' '\n')
fi
grep -Fxq "$LAN_IP" <<< "$addresses" || fail "$LAN_IP 不是本机网卡的 IPv4 地址，请检查 LAN_IP"
if ! grep -Fxq -e 0.0.0.0 -e "$LAN_IP" <<< "$web_ips"; then
    fail "Web 未监听 $LAN_IP:$port。请检查 APP_BIND 和 Compose 覆盖文件，执行 ./vendor/bin/sail up -d 后重试。仅本机开发可加 --skip-lan"
fi
check_site "$LAN_IP"
echo "以上是本机自测；其他设备仍无法连接时，请检查防火墙及网络隔离。"
