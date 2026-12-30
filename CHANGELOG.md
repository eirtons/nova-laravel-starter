# Changelog

本文件记录 Starter 每个版本的变更。`composer create-project` 取 Packagist 上最新 tag，
Starter 有改动就要打 tag，否则新项目拿不到。版本主号与 `inova/nova-admin` 对齐。

## [2.9.1] - 2026-12-30

- 升级 `inova/nova-admin` 至 `v2.18.4`（约束 `"^2.18.4"`）：修复 `RecordsGoneOnDelete::isLiveForUrlGovernance()` 对 PHP 原生 `\BackedEnum` 的兼容解包。
- 升级 `inova/nova-rewrite` 至 `v2.5.0`（约束 `"^2.5.0"`）：内置 3 态 `ArticleStatus`（草稿/已发布/已下线）、6 态 `WorkStatus`、`HasArticleStatus` Trait，以及 `content:doctor --strict/--check-db` 状态契约校验与 v2.3–v2.4 事件匹配/6KB 提示缓存增强。

## [2.9.0] - 2026-12-28

- 接入并升级 `inova/nova-rewrite` 至 `v2.2.0`（约束 `"^2.2.0"`），挂载后台「内容引擎」设置页插件，提供统一网关请求与提示缓存、局部修订、分阶段统计、`SourceQuota`、`RevisionBudget`、`WriteSchedule` 等核心能力。
- 升级 `inova/nova-admin` 至 `v2.18.3`（约束 `"^2.18.3"`）；补齐 `composer dev:link-rewrite` / `dev:unlink-rewrite` 联调脚本并支持本地包路径自动探测。
- `config/nova-rewrite.php` 保持差异写法并补充扩展插槽与 `site_profile` 占位说明；`.env.example` 与 `AGENTS.md` 补齐 5 个网关/图库环境变量约定与 `content:doctor` 自检说明；`AdTemplateContractTest` 补充 `content:doctor`、`RuleSet::catalog()` 与设置页冒烟校验。
- 安全：`guzzlehttp/guzzle` 7.18.0 → 7.19.2、`kirschbaum-development/eloquent-power-joins` 4.3.4 → 4.4.1、`league/commonmark` 2.10.12 → 2.11.5、`nesbot/carbon` 3.15.2 → 3.17.0、`nette/php-generator` 4.2.2 → 4.2.5、`symfony/{error-handler,html-sanitizer,http-foundation,http-kernel,mailer,mime,routing,translation}` 升至 7.4.27，37 条 `composer audit` 告警清零 36 条（仅余 Filament 传递依赖 `openspout/openspout <=4.33.0` 因修复版 4.33.1 需 PHP 8.3+ 受 `php ~8.2.0` 约束暂不可升）。

## [2.8.0] - 2026-12-15

- 新站 Web 监听地址只由 `compose.yaml` 默认提供（全部 IPv4 网卡），不再将 `APP_BIND` 自动写入 `.env`。保留已有 Docker 配置，按 Compose 项目标签及发布端口识别自身容器，避免重跑 `init.sh` 误换端口。
- `init.sh` 完成前调用独立的 `check-lan.sh`：核对本机网卡、运行中的 Web / MySQL / Vite 映射，从宿主机实测回环和内网地址的首页及构建后的 CSS、JS。失败时非零退出；明确只需本机时可用 `--skip-lan` 跳过内网检查，该参数不改变监听范围。新增 `bash tests/lan.sh` 回归测试。
- 更新依赖锁文件：Laravel 12.77.0、Filament 5.12.6、Vite 7.3.8 等；发版前 Composer 和 npm 审计无告警。

## [2.7.0] - 2026-12-11

- `compose.yaml` 中本地 Sail Web 端口的 `APP_BIND` 兜底值由 `127.0.0.1` 改为 `0.0.0.0`，即使 `.env` 漏配 `APP_BIND` 也默认允许内网访问；仅需本机访问时可在 `.env` 显式设 `APP_BIND=127.0.0.1`
- `inova/nova-admin` 升至 2.12.0（约束 `^2.12.0`）：支持 `static_pages.frontend.except`（允许个别静态页如带表单的 `contact` 自建 `web` 路由而不覆盖其余缓存法务页）

## [2.6.1] - 2026-12-01

- 本地 Sail 的 Web 端口监听地址改读 `APP_BIND`（`compose.yaml` 兜底 `127.0.0.1`），`init.sh` 生成的 `.env` 默认 `APP_BIND=0.0.0.0`，
  内网同事可直接访问；只想本机访问改为 `127.0.0.1`。WSL mirrored 模式下还需在 Hyper-V 防火墙放行 `8010-8099`

## [2.6.0] - 2026-11-25

- `inova/nova-admin` 升至 2.10.1（约束 `^2.10.1`）：静态页占位符改为输出时按当前站点设置替换并附迁移（2.9.0–2.9.2）、
  清空广告位同步清请求内与边缘缓存（2.9.3）、Sitemap 支持优先级排序（法务静态页置后）、`X-Robots-Tag: noindex`、
  带锁重建命令 `nova-admin:build-sitemap`、5 万条 / 50MB 协议上限保护与静态页缓存联动（2.10.0–2.10.1）
- 安全：`laravel/framework` 12.69.3 → 12.74.0、`livewire/livewire` 4.4.7 → 4.4.10、
  `symfony/{html-sanitizer,http-foundation,http-kernel,mime,routing,yaml}` 升至 7.4.22 / 7.4.23，依赖随之升级；`composer audit` 无告警

## [2.5.1] - 2026-10-14

- 修复静态页 `meta_description` 为空时 `@section('description', null)` 被 Blade 当成块级 section、`ob_start` 永不关闭
  （seed 用 `WithoutModelEvents`，新站每个法务页都会命中）；`FrontendSmokeTest` 补回归用例
- `inova/nova-admin` 升至 2.8.1（约束 `^2.8.1`）：默认隐私政策补 `policies.google.com/technologies/ads` 链接；`composer audit` 无告警

## [2.5.0] - 2026-10-14

- `inova/nova-admin` 升至 2.8.0（约束 `^2.8`）：建站预设 `site_presets` 与 `nova-admin:export-site-presets`（2.6）、
  webdeploy 站点配置下发命令 `nova-admin:site-ops`（2.7）、内容位广告的固定宽度素材与 GPT 容器居中（2.8，`ad-slot` 包装加 `class="ad"`）
- `config/nova-admin.php` 增加 `site_presets` 注释示例；`composer audit` 无告警

## [2.4.0] - 2026-10-09

- `inova/nova-admin` 升至 2.5.1（约束 `^2.5.1`）：新增通用内容位 `category_banner1` / `category_banner2`
  （分类页 Banner，协议键 `category_banner_1/2` 与 webdeploy 对齐，未放渲染点只在 doctor 里警告）；
  `<x-nova-seo />` 默认 canonical 保留分页参数（`/?page=2` 不再指回首页）；`composer audit` 无告警

## [2.3.1] - 2026-10-08

- `inova/nova-admin` 升至 2.4.2：静态页标题与自动摘要解码 HTML 实体，修复含 `&`、`'` 的页面双重转义；
  测试广告按 webdeploy 默认尺寸生成（Banner 300×250，Anchor 贴底 320×50，Interstitial 全屏 320×480）；`composer audit` 无告警

## [2.3.0] - 2026-10-08

- `inova/nova-admin` 升至 2.4.0（约束 `^2.4`）：`<x-nova-seo />` 支持页面级 `keywords` / `robots` / `og_type`，
  补齐 `twitter:title` / `twitter:description` / `twitter:image`；AGENTS.md 同步可覆盖的 section 列表；`composer audit` 无告警

## [2.2.0] - 2026-10-07

- `inova/nova-admin` 升至 2.3.0：后台改动后自动清 Cloudflare 边缘缓存；`.env.example` 新增 `CLOUDFLARE_API_TOKEN`
- 安全：`filament/filament` 5.7.6 → 5.10.1（MFA 管理操作未要求重新验证密码，中危）、`laravel/framework` 12.65.0 → 12.69.3
  （调试页 XSS，低危）、`league/flysystem` 3.35.2 → 3.36.0（路径控制字符检查绕过，低危），依赖随之升级；`composer audit` 无告警
- `init.sh` 端口全局统一分配：扫描 `~/project`、`~/project_archive`、`~/novacode` 下其他项目 `.env` 登记的端口，
  取最小空位 n，整组写入 `APP_PORT=8010+n` / `VITE_PORT=5183+n` / `FORWARD_DB_PORT=33071+n`；
  修复只看监听表、把已停容器的端口当空闲导致的重复分配。已有 `.env` 冲突时同样整组顺延
- `init.sh` 结尾 MySQL 连接命令改读 `.env` 中的账号密码
- `compose.yaml` 兜底端口改为 8010 / 5183 / 33071，MySQL 关闭 `performance_schema` 降低内存占用
- AGENTS.md 增加全局端口分配约定

## [2.1.4] - 2026-09-23

- 测试基类调用 `withoutVite()`：`create-project` 后或 CI 里未构建前端时，`FrontendSmokeTest` 不再因缺少 Vite manifest 失败

## [2.1.3] - 2026-09-23

- 安全：`league/commonmark` 2.9.0 → 2.10.3（修复 4 个高危：3 个拒绝服务、1 个 AttributesExtension `on*` 过滤绕过导致的 XSS），
  依赖 `nette/schema` 随之 v1.3.5 → v1.3.6；`composer audit` 无告警
- README 发版约定补充：打 tag 前先跑 `composer audit`

## [2.1.2] - 2026-09-23

- `.env.example` 末尾的「Docker（Sail）本地开发」区改为固定格式（仍是注释，生产直接 `cp` 不受影响）；
  `init.sh` 生成 `.env` 时在同一区取消注释并填写，两边位置、格式一致，方便对照
- `init.sh` 就地填写：模板副本（含 `create-project`）保留已生成的 `APP_KEY`、不再产生 `.env.bak`；
  有自定义内容的 `.env` 先备份再补 Docker 区；已启用 Docker 区的保留
- `compose.yaml` 去掉 `name:` 兜底，项目名未设置时取目录名，避免多个项目共用同一组容器

## [2.1.1] - 2026-09-23

- `.env.example` 末尾以注释列出 Sail 专属键及默认值，说明由 `init.sh` 自动生成（只看模板找不到 Docker 配置）

## [2.1.0] - 2026-09-23

- 依赖升至 `inova/nova-admin` ^2.2；布局改用 `<x-nova-seo />`，后台「站点设置」的标题模板、描述、关键词、
  Favicon、Logo、副标题、版权在前台生效（此前只用了站点名）；页面只写 `@section('title', '页面标题')`
- env 模板合并为 `.env.example` 一份，`init.sh` 生成 `.env` 时补 Sail 专属键；删除 `.env.docker.example` 与 `EnvTemplateContractTest`
- 前端去掉未使用的 axios、`resources/js/bootstrap.js`、concurrently 与未加载的 Instrument Sans 字体声明
- 去掉与 `init.sh` 重复且假设宿主机环境的 composer `setup` / `dev` 脚本，以及 inspire 示例命令
- `ExampleTest` 改为 `FrontendSmokeTest`：首页 SEO 与 404 模板
- README 与 AGENTS.md 去重：README 讲启动与部署，AGENTS.md 讲约定

## [2.0.0] - 2026-09-23

Starter 收敛为「Laravel + nova-admin + 前台薄骨架」，通用逻辑全部由 `inova/nova-admin` ^2.1 提供。

- 依赖升至 `inova/nova-admin` ^2.1；`config/nova-admin.php` 改为差异写法，包新增配置升级即得
- 删除前台缓存、HSTS 中间件与 `config/page-cache.php`，public 路由改挂包提供的 `nova.public`
- 删除 `is_admin` 迁移与手写的 `canAccessPanel`，User 改用包的 `HasNovaAdminAccess`
- `AppServiceProvider` 清空：`$footerPages` 与静态页 / 404 关广告由包注入
- 布局改用 `<x-ad-layout-head/body />`，包新增浮层位升级即生效
- `AdminPanelProvider` 去掉被插件覆盖的主色与 `login()`
- 测试收敛：广告契约改为断言 `nova-admin:doctor` 通过；删去与包重复或无实际断言的用例
- 新增 `composer dev:link` / `dev:unlink` 联调同级 nova-admin
- env 模板去掉 `NOVA_STATIC_FRONTEND`（包默认已开启）
