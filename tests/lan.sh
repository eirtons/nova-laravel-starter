#!/usr/bin/env bash
# 隔离宿主端口、Docker 和 HTTP；不访问真实网络，不启动容器。
set -eo pipefail
cd "$(dirname "$0")/.."
grep -Fq '${APP_BIND:-0.0.0.0}:${APP_PORT:-' compose.yaml
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cp init.sh check-lan.sh .env.example "$tmp/"
cd "$tmp"
export HOME="$tmp" PATH="$tmp:$PATH" LAN_IP=192.0.2.10
mkdir -p vendor/bin
printf '#!/bin/sh\nexit 0\n' > vendor/bin/sail
printf '#!/bin/sh\ntest ! -f running || echo "LISTEN 0 1 0.0.0.0:8010 *:*"\n' > ss
printf '#!/bin/sh\necho "1: eth0 inet 192.0.2.10/24"\n' > ip
printf '#!/bin/sh\necho "inet 192.0.2.10"\n' > ifconfig
chmod +x vendor/bin/sail ss ip ifconfig

docker() {
    case "$1" in
        ps) [[ "$*" == *"label=com.docker.compose.project=sample "* ]] && echo '0.0.0.0:8010->80/tcp' ;;
        compose) echo 'web mysql' ;;
        inspect)
            echo "80/tcp ${BIND:-0.0.0.0} 8010"
            echo "3306/tcp ${DB_BIND:-127.0.0.1} 33071"
            echo "5183/tcp ${VITE_BIND:-127.0.0.1} 5183"
            if [[ -n $SECOND ]]; then echo "80/tcp $SECOND 8010"; fi ;;
        *) return 1 ;;
    esac
}

curl() {
    local url="${!#}"
    case "$url" in
        */) printf '<link href="/build/app.css"><script src="%s/build/app.js"></script>\n200' "${ASSET_ORIGIN:-${url%/}}" ;;
        *.css) echo '200 text/css' ;;
        *.js) echo "200 ${JS_TYPE:-text/javascript}" ;;
        *) return 1 ;;
    esac
}
export -f docker curl

must_fail() {
    if "$@" > result 2>&1 || grep -q '初始化完成' result; then
        echo "应当拦截：$*" >&2
        exit 1
    fi
}

bash init.sh sample > result
grep -q "http://$LAN_IP:8010/" result
if grep -q '^APP_BIND=' .env; then exit 1; fi
cp .env initial
touch running
bash init.sh > result
cmp initial .env
BIND=127.0.0.1 must_fail bash init.sh
grep -q '未监听' result
BIND=127.0.0.1 bash init.sh --skip-lan > result
grep -q '跳过局域网检查' result
BIND=127.0.0.1 SECOND="$LAN_IP" bash check-lan.sh
LAN_IP=192.0.2.11 must_fail bash check-lan.sh
grep -q '不是本机' result
LAN_IP=127.0.0.1 must_fail bash check-lan.sh
DB_BIND=0.0.0.0 must_fail bash check-lan.sh
VITE_BIND=0.0.0.0 must_fail bash check-lan.sh --skip-lan
ASSET_ORIGIN=http://127.0.0.1:8010 must_fail bash check-lan.sh
JS_TYPE=text/html must_fail bash check-lan.sh
echo "局域网初始化回归通过"
