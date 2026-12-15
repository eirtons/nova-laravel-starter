#!/usr/bin/env bash

set -e

PROJECT_NAME=""
RESET=false
LAN_OPTIONS=()
for arg in "$@"; do
    case "$arg" in
        --reset) RESET=true ;;
        --skip-lan) LAN_OPTIONS+=(--skip-lan) ;;
        -*) echo "未知选项: $arg" >&2; exit 1 ;;
        *) [[ -z $PROJECT_NAME ]] || { echo "只能指定一个项目名" >&2; exit 1; }
           PROJECT_NAME="$arg" ;;
    esac
done
PROJECT_NAME="${PROJECT_NAME:-$(basename "$(pwd)")}"
DOCKER_PROJECT_NAME="$(printf '%s' "$PROJECT_NAME" | tr '[:upper:]' '[:lower:]')"

echo "🚀 正在初始化项目: $PROJECT_NAME"
echo ""

# 如需清理已有容器与数据卷，必须显式传入 --reset
if $RESET && [ -x "vendor/bin/sail" ]; then
    echo "🧹 正在清理容器和数据卷..."
    ./vendor/bin/sail down -v
    echo "✅ 清理完成"
    echo ""
fi

# 在一次性容器里执行命令，避免宿主机必须装 PHP / Node
run_in() {
    local image="$1"; shift
    docker run --rm \
        -u "$(id -u):$(id -g)" \
        -v "$(pwd):/srv/$(basename "$(pwd)")" \
        -w "/srv/$(basename "$(pwd)")" \
        "$image" "$@"
}

# 1. 安装 Composer 依赖
if [ ! -x "vendor/bin/sail" ]; then
    echo "📦 安装 Composer 依赖..."
    run_in laravelsail/php82-composer:latest composer install --ignore-platform-reqs
    echo "✅ Composer 依赖安装完成"
else
    echo "⏭️  vendor/ 已存在，跳过 composer install"
fi

# 2. 安装 Node 依赖
if [ -f "package.json" ] && [ ! -d "node_modules" ]; then
    echo ""
    echo "📦 安装 Node 依赖..."
    run_in node:24-bookworm-slim npm install
    echo "✅ Node 依赖安装完成"
else
    echo "⏭️  跳过 npm install"
fi

# 2.1 构建前端资源（缺少产物会导致页面 500）
# Vite 项目看 public/build/manifest.json，Laravel Mix 项目看 public/mix-manifest.json
if [ -f "package.json" ]; then
    if grep -q '"build"' package.json; then
        BUILD_SCRIPT=build
        BUILD_MANIFEST=public/build/manifest.json
    elif grep -q '"production"' package.json; then
        BUILD_SCRIPT=production
        BUILD_MANIFEST=public/mix-manifest.json
    else
        BUILD_SCRIPT=""
    fi

    if [ -n "$BUILD_SCRIPT" ] && [ ! -f "$BUILD_MANIFEST" ]; then
        echo ""
        echo "🎨 构建前端资源（npm run $BUILD_SCRIPT）..."
        run_in node:24-bookworm-slim npm run "$BUILD_SCRIPT"
        echo "✅ 前端资源构建完成"
    else
        echo "⏭️  跳过前端构建"
    fi
fi

# 端口占用探测。多个 Starter 项目并存时端口最容易撞，而 compose 撞了以后仍会把容器
# 建出来（只是没有宿主映射、网络也是半成品），随后卡在「等待 MySQL 就绪」空转 30 次，
# 报错完全指不到真正的原因。所以在 up 之前就要判掉。
SS_BIN="$(command -v ss || true)"

if [[ "$OSTYPE" == "darwin"* ]]; then
    SED_INPLACE=(-i '')
else
    SED_INPLACE=(-i)
fi

# 优先读监听表：瞬时返回。WSL2 下对未监听端口的 connect 会被丢包而不是 RST，
# 纯 /dev/tcp 探测每个空闲端口都要挂到超时，所以 /dev/tcp 只作兜底且必须带 timeout。
port_in_use() {
    if [ -n "$SS_BIN" ]; then
        "$SS_BIN" -ltn 2>/dev/null | grep -qE "[:.]$1[[:space:]]"
        return $?
    fi
    timeout 1 bash -c "(exec 3<>/dev/tcp/127.0.0.1/$1)" 2>/dev/null
}

# 端口被本项目自己的容器占着是正常的（重复执行 init.sh），只有被别人占才算冲突。
port_taken_by_others() {
    port_in_use "$1" || return 1
    # 按 Compose 标签认领，兼容全网卡、单 IP 和多地址映射。
    docker ps --filter "label=com.docker.compose.project=$DOCKER_PROJECT_NAME" --format '{{.Ports}}' \
        | grep -Fq ":$1->" && return 1
    return 0
}

# 端口在 ~/project、~/project_archive（及 ~/novacode 下的 starter 等）全局统一分配：APP=8010+n、VITE=5183+n、DB=33071+n。
# 只看监听表会把已停容器的端口当成空闲，两个项目同时跑时就撞了，所以还要看其他项目 .env 里登记的端口。
allocated_app_ports() {
    local f
    for f in "$HOME"/project/*/.env "$HOME"/project_archive/*/.env "$HOME"/novacode/*/.env; do
        [ -f "$f" ] && [ "$(cd "$(dirname "$f")" && pwd)" != "$(pwd)" ] || continue
        grep -E '^APP_PORT=' "$f" | tail -1 | cut -d= -f2
    done
}

# 取最小的 n：APP 端口没被其他项目登记，三个端口也都没在监听
next_port_slot() {
    local taken n=0
    taken=" $(allocated_app_ports | tr '\n' ' ') "
    while [[ "$taken" == *" $((8010 + n)) "* ]] \
        || port_in_use $((8010 + n)) || port_in_use $((5183 + n)) || port_in_use $((33071 + n)); do
        n=$((n + 1))
    done
    echo "$n"
}

# 按 next_port_slot 写入一组端口，APP_URL 跟着 APP_PORT 走
assign_ports() {
    local n
    n="$(next_port_slot)"
    APP_PORT=$((8010 + n))
    VITE_PORT=$((5183 + n))
    DB_PORT_HOST=$((33071 + n))
    set_env APP_PORT "$APP_PORT"
    set_env VITE_PORT "$VITE_PORT"
    set_env FORWARD_DB_PORT "$DB_PORT_HOST"
    set_env APP_URL "http://127.0.0.1:$APP_PORT"
}

# 3. 准备 .env（绝不静默覆盖已有配置）
# .env.example 是唯一模板，主体按生产（LNMP）写，生产直接 cp 使用；
# 末尾「Docker（Sail）本地开发」区在模板里是注释，这里在 .env 中取消注释并填好。
DOCKER_SECTION='# ---- Docker（Sail）本地开发 ----'

get_env() {
    grep -E "^$1=" .env | tail -1 | cut -d= -f2-
}

set_env() {
    if grep -qE "^$1=" .env; then
        sed "${SED_INPLACE[@]}" "s#^$1=.*#$1=$2#" .env
    else
        printf '%s=%s\n' "$1" "$2" >> .env
    fi
}

# 让 .env 带上生效的 Docker 区：有注释版（来自模板）就地取消注释，没有就从模板补一份
enable_docker_section() {
    if ! grep -qxF "$DOCKER_SECTION" .env; then
        printf '\n' >> .env
        sed -n "/^$DOCKER_SECTION\$/,\$p" .env.example >> .env
    fi
    sed -E "${SED_INPLACE[@]}" "/^$DOCKER_SECTION\$/,\$ s/^# ?([A-Z_]+=)/\1/" .env
}

fill_env() {
    enable_docker_section

    set_env COMPOSE_PROJECT_NAME "$DOCKER_PROJECT_NAME"
    assign_ports
    set_env WWWUSER "$(id -u)"
    set_env WWWGROUP "$(id -g)"
    # 主体里的应用配置改成本地 Sail 的值
    set_env APP_NAME "$PROJECT_NAME"
    set_env DB_HOST mysql
    set_env DB_DATABASE "$(printf '%s' "$PROJECT_NAME" | tr '[:upper:]-' '[:lower:]_')"
    set_env DB_USERNAME sail
    set_env DB_PASSWORD sail

    echo "✅ .env 已按本项目填写（项目名: $PROJECT_NAME，端口: $APP_PORT / $VITE_PORT / $DB_PORT_HOST）"
}

echo ""
if [ ! -f ".env" ]; then
    echo "📝 由 .env.example 生成 .env..."
    cp .env.example .env
    fill_env
elif [ -n "$(get_env COMPOSE_PROJECT_NAME || true)" ]; then
    DOCKER_PROJECT_NAME="$(get_env COMPOSE_PROJECT_NAME)"
    echo "⏭️  已存在配置好的 .env，保留现有配置"
elif diff -q <(grep -v '^APP_KEY=' .env) <(grep -v '^APP_KEY=' .env.example) >/dev/null; then
    # 与模板一致（仅 APP_KEY 不同），如 composer create-project 刚复制出来的：就地填写，保留 APP_KEY
    echo "📝 .env 为模板副本，就地填写..."
    fill_env
else
    # 有自定义内容的非 Docker .env：备份后再改，其余配置原样保留
    ENV_BACKUP=".env.bak.$(date +%Y%m%d%H%M%S)"
    cp .env "$ENV_BACKUP"
    echo "📝 现有 .env 未启用 Docker 区，补上并填写..."
    fill_env
    echo "⚠️  原 .env 已备份为 $ENV_BACKUP（APP_URL、DB_HOST 与数据库账号已改为本地 Sail 的值）"
fi

# 读取端口配置，供后续提示使用
APP_PORT="$(grep -E '^APP_PORT=' .env | tail -1 | cut -d= -f2)"
VITE_PORT="$(grep -E '^VITE_PORT=' .env | tail -1 | cut -d= -f2)"
DB_PORT_HOST="$(grep -E '^FORWARD_DB_PORT=' .env | tail -1 | cut -d= -f2)"
DB_DATABASE="$(grep -E '^DB_DATABASE=' .env | tail -1 | cut -d= -f2)"
DB_USERNAME="$(grep -E '^DB_USERNAME=' .env | tail -1 | cut -d= -f2)"
DB_PASSWORD="$(grep -E '^DB_PASSWORD=' .env | tail -1 | cut -d= -f2)"

# 3.1 起容器前先判端口。沿用现有 .env 的项目（如从别的项目复制过来的）最容易在这里
# 撞车：.env 里有 APP_PORT，上面的分支就判定「保留现有配置」，端口冲突被原样留着。
CONFLICT=""
if [[ " $(allocated_app_ports | tr '\n' ' ') " == *" $APP_PORT "* ]]; then
    CONFLICT="APP_PORT=$APP_PORT 已登记在其他项目的 .env 里"
else
    for pair in "APP_PORT:$APP_PORT" "VITE_PORT:$VITE_PORT" "FORWARD_DB_PORT:$DB_PORT_HOST"; do
        PORT="${pair#*:}"
        if port_taken_by_others "$PORT"; then
            OWNER="$(docker ps --format '{{.Names}} {{.Ports}}' 2>/dev/null | grep -F ":$PORT->" | cut -d' ' -f1)"
            CONFLICT="${pair%%:*}=$PORT 被 ${OWNER:-非容器进程} 占用"
            break
        fi
    done
fi

if [ -n "$CONFLICT" ]; then
    echo ""
    echo "🔌 检测到端口冲突（$CONFLICT），整组改用下一个空闲端口："
    assign_ports
    echo "   APP_PORT / VITE_PORT / FORWARD_DB_PORT = $APP_PORT / $VITE_PORT / $DB_PORT_HOST，APP_URL 已同步"
    echo "   （端口只在 .env 里配；compose.yaml 的 \${APP_PORT:-8010} 只是兜底默认值，改它无效）"
fi

# 4. 启动 Docker 容器
echo ""
echo "🐳 启动 Docker 容器..."
./vendor/bin/sail up -d

# 等待 MySQL 就绪
echo ""
echo "⏳ 等待 MySQL 就绪..."
# 冷启动建数据目录通常十几秒，超过 5 次（10 秒）多半不是「还没起来」而是真出了问题，
# 这时候把诊断信息摆出来，别让人对着计数器干等到 30。
MAX_ATTEMPTS=15
HINT_AT=5
ATTEMPT=0
until ./vendor/bin/sail artisan db:show >/dev/null 2>&1 || [ $ATTEMPT -eq $MAX_ATTEMPTS ]; do
    ATTEMPT=$((ATTEMPT + 1))
    echo "   MySQL 尚未就绪，等待中... ($ATTEMPT/$MAX_ATTEMPTS)"

    if [ $ATTEMPT -eq $HINT_AT ]; then
        echo ""
        echo "   ⚠️  已等待 $((HINT_AT * 2)) 秒仍未连上，先看一眼容器端口映射："
        docker ps --format '      {{.Names}}  {{.Status}}  {{.Ports}}' 2>/dev/null \
            | grep -F "${DOCKER_PROJECT_NAME}-" || echo "      （没有本项目的容器在跑）"
        echo ""
        echo "      对照 .env 检查 Web 和 MySQL 的实际端口映射；修改映射后运行 ./vendor/bin/sail up -d。"
        echo "      其他情况看日志：./vendor/bin/sail logs mysql"
        echo ""
    fi

    sleep 2
done

if [ $ATTEMPT -eq $MAX_ATTEMPTS ]; then
    echo "❌ MySQL 启动超时（已等 $((MAX_ATTEMPTS * 2)) 秒）。按上面的提示排查，"
    echo "   检查端口冲突及 MySQL 日志，不要删除已有数据卷。"
    exit 1
fi
echo "✅ MySQL 已就绪"

# 5. 生成 APP_KEY
echo ""
if grep -qE '^APP_KEY=.+$' .env; then
    echo "⏭️  APP_KEY 已存在，跳过生成"
else
    echo "🔑 生成应用密钥..."
    ./vendor/bin/sail artisan key:generate
fi

# 6. 迁移与填充（seeder 多不幂等，重复初始化时失败不阻断）
echo ""
echo "🗄️  初始化数据库..."
./vendor/bin/sail artisan migrate --force
./vendor/bin/sail artisan db:seed --force || echo "⚠️  seeder 执行失败（通常是已初始化过），已跳过"

echo ""
bash ./check-lan.sh "${LAN_OPTIONS[@]}"
echo "✨ 初始化完成！"
echo ""
echo "🗄️  MySQL 连接（宿主机）:"
echo "   mysql -h 127.0.0.1 -P ${DB_PORT_HOST} -u ${DB_USERNAME} -p${DB_PASSWORD} ${DB_DATABASE}"
echo ""
echo "📋 常用命令:"
echo "   ./vendor/bin/sail up -d                       # 启动"
echo "   ./vendor/bin/sail down                        # 停止"
echo "   ./vendor/bin/sail artisan <cmd>               # Artisan"
echo "   ./vendor/bin/sail npm run dev                 # 前端热更新"
echo "   ./vendor/bin/sail logs -f                     # 日志"
echo "   ./vendor/bin/sail --profile queue up -d       # 附带队列 worker"
echo "   ./vendor/bin/sail --profile scheduled up -d   # 附带调度器"
