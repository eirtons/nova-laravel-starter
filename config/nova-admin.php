<?php

/*
|--------------------------------------------------------------------------
| nova-admin 站点差异配置
|--------------------------------------------------------------------------
| 包内 config/nova-admin.php 是出厂底座，这里只写本站与之不同的部分：
| 升级 inova/nova-admin 后，包新增的广告位、协议映射等配置自动继承。
|
| 合并规则：
| - 关联数组逐键合并：写一行就覆盖/追加一项；
| - 列表（如 sitemap.urls、favicon.accepted_types）整体替换；
| - 空数组等于没写；
| - 写 false 删除包内的键（包里是布尔值的键除外，那就是普通的关闭）。
|
| 完整配置项见 vendor/inova/nova-admin/config/nova-admin.php，
| 或 php artisan vendor:publish --tag=nova-admin-config 导出查看（导出后请改回差异写法）。
| 改完跑 php artisan nova-admin:doctor 自检。
*/

return [

    /*
    | 静态页用项目模板替代包内兜底模板，使法务五件套与主站共用 layouts/app.blade.php 页眉页脚。
    */
    'static_pages' => [
        'frontend' => [
            'view' => 'pages.show',
        ],
    ],

    /*
    | 不投广告的视图（列表合并为整体替换；覆写时务必保留 410 两项，防下线页违规出广告）：
    | 默认值为 ['pages.show', 'errors::404', 'errors::410', 'nova-admin::errors.410']。
    */
    // 'ad_disabled_views' => ['pages.show', 'errors::404', 'errors::410', 'nova-admin::errors.410'],

    /*
    | URL 治理（301 合并 / 410 下线）：
    | - trailing_slash：若本站全站链接带尾斜杠，同步设为 true 防 301 两跳；
    | - expect_content_adapters：默认 null（存在业务模型时提示注册 ContentAdapter）；
    |   无本地内容表的站点可显式设为 false 静音 doctor 告警。
    */
    // 'url_governance' => [
    //     'trailing_slash'          => true,
    //     'expect_content_adapters' => false,
    // ],

    /*
    | sitemap.xml：单文件站默认直接走包内 SitemapService（在 AppServiceProvider::boot 调用
    | Sitemap::register(...)）；仅多子文件分片静态站才置 enabled => false，
    | 并注册 SiteOpsPage::rebuildSitemapUsing(..., managesEdgeCache: true)。
    */
    // 'sitemap' => [
    //     'enabled' => false,
    // ],

];
