<?php

namespace Tests\Feature;

use Illuminate\Foundation\Testing\RefreshDatabase;
use Inova\NovaAdmin\Models\UrlRule;
use Tests\TestCase;

class UrlGovernanceContractTest extends TestCase
{
    use RefreshDatabase;

    /**
     * URL 治理与 Sitemap 基线契约：
     * 301 / 410 规则自动从 /sitemap.xml 排除；301 单跳且对齐 trailing_slash；
     * 410 返回 410 Gone 与 X-Robots-Tag: noindex。
     */
    public function test_url_rules_redirect_gone_and_sitemap_exclusion_contract(): void
    {
        $this->seed();

        UrlRule::query()->create([
            'source_path' => '/faq',
            'status_code' => UrlRule::STATUS_REDIRECT,
            'target_path' => '/about',
            'reason' => 'contract-301',
        ]);

        UrlRule::query()->create([
            'source_path' => '/dmca',
            'status_code' => UrlRule::STATUS_GONE,
            'target_path' => null,
            'reason' => 'contract-410',
        ]);

        // 1. /sitemap.xml 保留目标页，自动排除 301 与 410 源路径
        $sitemap = $this->get('/sitemap.xml')->assertOk();
        $sitemap->assertSee(url('/about').'</loc>', false);
        $sitemap->assertDontSee(url('/faq').'</loc>', false);
        $sitemap->assertDontSee(url('/dmca').'</loc>', false);

        // 2. 301 单跳且目标路径符合 url_governance.trailing_slash 配置
        $expectedTarget = (string) UrlRule::normalizePath('/about');
        $expectedLocation = rtrim(url('/'), '/').$expectedTarget;
        $this->assertSame(
            (bool) config('nova-admin.url_governance.trailing_slash', false),
            str_ends_with($expectedLocation, '/'),
        );

        $redirect = $this->get('/faq')
            ->assertStatus(301)
            ->assertHeader('Location', $expectedLocation);

        $this->get((string) $redirect->headers->get('Location'))->assertOk();

        // 3. 410 返回 HTTP 410 与 X-Robots-Tag: noindex
        $this->get('/dmca')
            ->assertStatus(410)
            ->assertHeader('X-Robots-Tag', 'noindex');
    }

    /**
     * 自检门禁基线：URL 治理与 Sitemap 接线校验通过（不因配置漂移漏配）。
     */
    public function test_doctor_url_governance_and_sitemap_check_passes(): void
    {
        $this->artisan('nova-admin:doctor')
            ->expectsOutputToContain('URL 治理与 Sitemap 接线配置一致')
            ->assertExitCode(0);
    }
}
