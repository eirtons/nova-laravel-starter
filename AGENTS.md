# AGENTS.md

`nova-laravel-starter` 是投放广告的英文内容站起始模板（PHP `~8.2.0` + Laravel 12 + Filament 5 + `inova/nova-admin ^2.19.0` + `inova/nova-rewrite ^2.7.0` + Tailwind CSS 4 / Vite 7，本地 Sail + MySQL 5.7）。

> 凡测试与脚本已守住的契约（`ad_positions` 与 `ads_protocol.position_map` 一致性、内容位 `<x-ad-head>`/`<x-ad-body>` 字面量与成对渲染、`site-presets.json` 同步、首页/404/静态页渲染、内容引擎规则目录/设置页注册、`content:doctor` 自检、局域网与端口映射等），直接跑 `php artisan test`（或 `sail artisan test`）、`php artisan nova-admin:doctor`、`php artisan content:doctor` 与 `bash tests/lan.sh` 验证，不在此重复。

## 仅靠自动化抓不到的核心判断

1. **广告契约高于视觉美观**
   - 不靠删模板关广告（未填代码的位不输出 DOM）；页面 `@stack('ad-head')` 必须写在 `<x-ad-layout-head />` 之前（`global_head` 必须最后），浮层位交给布局组件输出且不套居中容器。
   - 停用某个广告位必须在 `config/nova-admin.php` 的 `ad_positions` 与 `ads_protocol.position_map` 同步写 `false`，否则 `webdeploy` 勾选下发时整批导入失败；`doctor --strict` 仅在所有内容位均已放置渲染点时使用。

2. **特殊页面与布局边界**
   - `pages.show` 与 `errors::404` 由包按 `ad_disabled_views` 注入 `$section->ads_enabled = false` 关广告（保留 `global_head`）；`resources/views/errors/500.blade.php` 刻意不继承 `layouts.app`（防数据库不可用时二次异常）。
   - 页眉不用 `sticky`（防遮挡顶部 `anchor` 广告），移动端页眉高度控制在 56–64px；静态页模板写 `@section('description', $page->meta_description ?? '')` 兜底空串，传 `null` 会导致 Blade 块级 `ob_start` 未闭合。

3. **无会话路由与边缘缓存**
   - 只读前台页写 `routes/public.php`（`nova.public` 无会话组），含 `@csrf` 表单 / `auth()` / `session()` / `validate()` 的页面必须留 `routes/web.php`（个别静态页如联系表单可用 `static_pages.frontend.except` 排除）。
   - 任何项目侧批量改写前台内容（切领域/主题、删文、采集、改 URL）后必须调用 `purge_edge_cache('原因')`，否则 Cloudflare 边缘缓存会留存旧页并缓存 404。

4. **配置、环境与端口规范**
   - `config/nova-admin.php` 与 `config/nova-rewrite.php` 只写与包默认不同的差异（不整段复制包词表），业务代码禁用 `env()` 一律走 `config()`；`.env.example` 主体按 LNMP 生产编写，Sail 键留在末尾注释区。
   - 内容改写包 `inova/nova-rewrite ^2.7.0` 的 5 个网关/图库环境变量（`REWRITE_API_URL` / `REWRITE_API_KEY` / `REWRITE_MODEL` / `IMAGE_API_URL` / `IMAGE_API_KEY`）统一由 `webdeploy` 注入，排查来源用 `php artisan content:doctor`（含文章模型的新站加 `--strict --check-db` 校验 3 态 `ArticleStatus` 与 `HasArticleStatus` 接入）；后台「内容引擎」设置页仅管理单站运行态参数，`fast_fill` 全环境默认关闭（开启仅跳过节奏配额，永不跳过质量门禁），`SourceQuota` 默认同栏 `1` / 全站 `2`。
   - 本地 Docker 端口在 `~/project`、`~/project_archive`、`~/novacode` 共用序列 `APP_PORT=8010+n` / `VITE_PORT=5183+n` / `FORWARD_DB_PORT=33071+n`；Web 默认监听 `0.0.0.0`（唯一默认值在 `compose.yaml`，勿写入 `.env.example` 或重复定义 `APP_BIND`），交付前跑 `./check-lan.sh`。本地默认后台账号 `nova` / `nova`。

5. **语言、包联调与发版**
   - 前台可见文案全英文（`APP_LOCALE=en`），后台与 PHP 注释用中文；后台入口 `/admin` 不挂在前台页面。
   - 通用后台/广告/SEO 逻辑改 `inova/nova-admin`、通用内容改写/门禁逻辑改 `inova/nova-rewrite` 发版升级，不在项目复制；联调用 `composer dev:link` 或 `composer dev:link-rewrite`（软链在 Sail 容器内不可见，宿主机跑测试），**提交前必须 `composer dev:unlink` / `composer dev:unlink-rewrite`**。
   - 改 Blade 或 Tailwind 类后停 dev 删 `public/hot` 并 `npm run build`；打 tag 前更新 `CHANGELOG.md` 并跑 `composer audit` 消除依赖告警，严禁提交 `.env` 或真实密钥。

6. **URL 治理、文章 3 态与 Sitemap 契约**
   - 单文件站一律走包内 `SitemapService`（`Sitemap::register()` + `nova-admin:build-sitemap`），仅多子文件分片站置 `sitemap.enabled => false` 并接 `SiteOpsPage::rebuildSitemapUsing(..., managesEdgeCache: true)` 与 `UrlGovernance::isGoverned()`。
   - 有内容表必注册 `UrlGovernance::registerEloquent(...)`（含 `retire`/`restore` 及按需 `afterLinkRewrite`）并挂 `RecordsGoneOnDelete`；无本地内容表显式设 `url_governance.expect_content_adapters => false`。
   - 文章模型经 `inova/nova-rewrite` 的 `HasArticleStatus` 收敛标准 3 态，301/410 统一走 `url_rules`，禁建第二套重定向表；覆写 `ad_disabled_views` 必保留 410 两项，业务站提交前跑 `nova-admin:doctor --strict`。
