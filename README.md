# Nova Laravel Starter

投放广告的英文内容站起始模板：Laravel 12 + PHP 8.2 + MySQL 5.7 + `inova/nova-admin` + `inova/nova-rewrite`（`^1.4.1`）。
本地用 Sail，生产用 PHP-FPM + Nginx + Supervisor。

后台、广告、站点设置、SEO、静态页、前台缓存等通用能力都在 `inova/nova-admin` 包里，内容改写内核与质量门禁在 `inova/nova-rewrite` 包里，
**所有站点通用的改动改包、发版，项目 `composer update` 即得**。本 Starter 只放每站都要改的前台骨架。

**开发约定见 [AGENTS.md](AGENTS.md)**，动模板和配置前先读。

## 开新项目

```bash
composer create-project inova/nova-laravel-starter myhub
cd myhub
./init.sh myhub        # 依赖 + .env + 前端构建 + 起容器 + migrate + seed
```

脚本从宿主机检查本机与局域网地址的首页、CSS 和 JS，全部通过后才报告初始化完成；后台 `/admin`，本地账号固定 `nova` / `nova`。然后：

1. **先定广告位**：通用位由包提供，本站专属位在 `config/nova-admin.php` 追加，改完跑
   `sail artisan nova-admin:doctor`。
2. **写页面**：照 `resources/views/home.blade.php` 抄，页面只写 `@section('title', ...)` 和内容，
   SEO 与布局级广告由布局统一输出。`sail artisan ad:seed` 填测试广告看排版，`--off` 关掉。
3. **后台「站点设置」**填站点名、副标题、SEO、Favicon / Logo，前台即时生效；「静态页面」填法务页。
4. **内容引擎**（`inova/nova-rewrite ^1.4.1`）：`config/nova-rewrite.php` 只填本站差异插槽（`site_profile` 为新站占位）。
   5 个网关/图库环境变量（`REWRITE_API_URL` / `REWRITE_API_KEY` / `REWRITE_MODEL` / `IMAGE_API_URL` / `IMAGE_API_KEY`）由 `webdeploy` 统一注入，运行 `sail artisan content:doctor` 排查来源。
   后台「内容引擎」设置页仅调单站运行态参数（`fast_fill` 默认关闭，开启仅跳过节奏配额、不跳过质量门禁；`SourceQuota` 默认同栏 `1` / 全站 `2`）。
5. **上线前**导入广告代码与 ads.txt：`sail artisan ads:import-site-ad-config <webdeploy下发的.json>`。

## 本地开发（Sail）

```bash
alias sail='sh $([ -f sail ] && echo sail || echo vendor/bin/sail)'   # 建议加进 ~/.bashrc

sail up -d / sail down          # 启停（down -v 连数据卷一起删）
sail artisan test               # 测试
sail npm run dev                # Vite 热更新
sail --profile queue up -d      # 需要时加队列 worker（scheduled 同理）
```

**init.sh**：`./init.sh [项目名] [--reset] [--skip-lan]`，项目名默认取目录名，`--reset` 会删数据卷重来。

- `.env.example` 是唯一模板：主体按生产（LNMP）写，末尾「Docker（Sail）本地开发」区在模板里是注释。
  init.sh 生成 `.env` 时把该区取消注释并填好（项目名、端口、uid/gid），同时把 `APP_NAME`、`APP_URL`、
  `DB_HOST=mysql`、`DB_DATABASE`、数据库账号改成本地 Sail 的值。**绝不静默覆盖**：
  没有 `.env` 或是模板副本（含 `create-project`）就地填写；有自定义内容的先备份成 `.env.bak.*`；已启用 Docker 区的保留。
- 端口全局统一分配：`APP_PORT` / `VITE_PORT` / `FORWARD_DB_PORT` = `8010+n` / `5183+n` / `33071+n`，
  n 取 `~/project`、`~/project_archive`、`~/novacode` 下其他项目 `.env` 未登记、且未被监听的最小值；冲突时整组顺延，
  `APP_URL` 同步。重跑时按 Compose 项目标签与实际发布端口识别自身容器，不因监听地址不同换号。

**数据库**：容器内 `mysql:3306`；宿主机 `mysql -h 127.0.0.1 -P ${FORWARD_DB_PORT} -u ${DB_USERNAME} -p${DB_PASSWORD} ${DB_DATABASE}`。

### 局域网访问与检查

- Web 默认监听全部 IPv4 网卡（唯一默认值在 `compose.yaml` 中），MySQL 和 Vite 只绑定 `127.0.0.1`。仅在可信网络开放开发站，注意其他网卡、调试页和开发后台；脚本不改防火墙。
- 重跑检查：在项目根目录执行 `./check-lan.sh`（宿主机需 Bash、curl、Docker Compose v2+）。Linux/WSL 使用 `ip`，macOS 使用默认接口。多网卡可用 `LAN_IP=本机内网IPv4 ./check-lan.sh`。旧站可复制这个文件单独运行，不改配置或数据。
- 旧站仅监听回环：确认需要对外开放后移除本地 `.env` 中的 `APP_BIND=127.0.0.1`（旧版 Compose 兜底为回环时改成 `APP_BIND=0.0.0.0`）。执行 `vendor/bin/sail up -d` 使端口映射生效，再跑检查。只执行 restart 不会更新映射，无需删卷。
- 只允许本机访问：在 `.env` 显式设置 `APP_BIND=127.0.0.1`，并检查没有额外的 LAN 映射。使用 `./init.sh --skip-lan` 或 `./check-lan.sh --skip-lan`；这个参数只跳过局域网检查，**不会替你限制监听范围**。
- 验收使用 Vite 构建产物。停掉热更新，确认没有残留的 `public/hot`，运行 `vendor/bin/sail npm run build`。本机自测不代表跨设备连通；换网络或防火墙策略后，请用同网设备再试，WSL mirrored 模式同时检查 Hyper-V 防火墙。
- Starter 回归：运行 `bash tests/lan.sh`。使用隔离的模拟命令，不访问网络或更改 Docker。

## 生产部署（LNMP）

不使用 `compose.yaml` 与 `init.sh`，直接复制模板（末尾 Docker 区是注释，不用管）。
webdeploy 部署会自动复制并覆盖 `DB_*`、`APP_NAME`、`APP_URL`、`APP_ENV`、`APP_DEBUG`；手动部署：

```bash
composer install --no-dev --optimize-autoloader
cp .env.example .env    # 填域名、数据库等；APP_ENV=production、APP_DEBUG=false
php artisan key:generate
php artisan migrate --force
php artisan nova-admin:create-admin    # 用 NOVA_ADMIN_NAME / EMAIL / PASSWORD 覆盖默认凭据
php artisan optimize
```

Supervisor 跑 `php artisan queue:work`，crontab 或 Supervisor 跑 `php artisan schedule:work`。

## 维护 Starter

- **来源**：`laravel new` + `composer require inova/nova-admin` + `php artisan nova-admin:install` + 前台骨架
  （`resources/`、`routes/public.php`、`bootstrap/app.php` 的 nova.public 路由组、`.env.example`、`init.sh`、`AGENTS.md`）。
  Laravel 升大版本时按此重新生成，再把前台骨架拷回来。
- **发版**：`composer create-project` 取 Packagist 最新 tag，Starter 有改动就打 tag（主版本号与 nova-admin 对齐），记入 `CHANGELOG.md`。
  **打 tag 前先跑 `composer audit`**：新项目原样继承本仓库的 `composer.lock`，有漏洞就 `composer update <包> --with-dependencies` 升到修复版。
- **联调 nova-admin / nova-rewrite**：`composer dev:link` 把 `nova-admin` 切到本地 `../nova-admin`（或 `../../novacode/nova-admin`）软链，`composer dev:link-rewrite` 把 `nova-rewrite` 切到本地 `../nova-rewrite`（或 `../../novacode/nova-rewrite`）软链（本地包声明为 `2.99.99` 以满足 `^2.x`），
  改包即时生效；包发版后分别用 `composer dev:unlink` / `composer dev:unlink-rewrite` 切回，**提交前必须 unlink**。软链在 Sail 容器内不可见，联调用宿主机 `php artisan test`。
