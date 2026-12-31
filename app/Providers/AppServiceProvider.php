<?php

namespace App\Providers;

use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    /**
     * Register any application services.
     */
    public function register(): void
    {
        //
    }

    /**
     * Bootstrap any application services.
     */
    public function boot(): void
    {
        // 页脚法务链接（$footerPages）与静态页 / 404 / 410 关广告由 nova-admin 注入，
        // 见 nova-admin.static_pages.footer_views 与 nova-admin.ad_disabled_views。

        // 业务内容表标准接线样板（单文件站走包内 SitemapService，模型挂 RecordsGoneOnDelete）：
        // \Inova\NovaAdmin\Facades\Sitemap::register(fn () => Article::published()->cursor()
        //     ->map(fn (Article $a) => ['loc' => route('articles.show', $a), 'lastmod' => $a->updated_at]));
        // \Inova\NovaAdmin\Facades\UrlGovernance::registerEloquent(
        //     model: Article::class,
        //     findByPath: fn (string $path) => Article::where('slug', ltrim($path, '/'))->first(),
        //     isLive: fn (Article $a) => $a->isLive(),
        //     retire: fn (Article $a) => $a->markAsArchived(),
        //     restore: fn (Article $a) => $a->markAsPublished(),
        //     htmlColumn: 'body_html',
        //     afterLinkRewrite: fn (array $ids) => ArticleCache::forget($ids),
        // );
        // 公开内容模型使用 \Inova\NovaAdmin\Concerns\RecordsGoneOnDelete 并实现 urlGovernancePath(): ?string。
    }
}
