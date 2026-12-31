<?php

namespace Tests\Feature;

use Filament\Facades\Filament;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Inova\NovaRewrite\Filament\Pages\ContentEngineSettingsPage;
use Inova\NovaRewrite\Rules\RuleSet;
use Tests\TestCase;

class AdTemplateContractTest extends TestCase
{
    // content:doctor 经 SiteConfigService 读取 site_configs 表
    use RefreshDatabase;

    /**
     * 广告契约由 nova-admin:doctor 统一检查（配置侧 + 模板侧）：
     * 协议映射目标必须启用；内容位 head/body 成对；position 必须是字面量且已启用。
     * 后台填了代码、协议也下发了，模板漏投一半照样不展示，这类漏配没有任何报错。
     */
    public function test_nova_admin_doctor_passes(): void
    {
        $this->artisan('nova-admin:doctor')->assertExitCode(0);
    }

    /**
     * 内容引擎基线冒烟：自检命令正常退出、规则目录完整、后台设置页已挂载。
     */
    public function test_nova_rewrite_contract_smoke(): void
    {
        $this->artisan('content:doctor --strict')->assertExitCode(0);

        $this->assertCount(23, app(RuleSet::class)->catalog());

        $pages = Filament::getPanel('admin')->getPages();
        $this->assertContains(ContentEngineSettingsPage::class, $pages);
    }
}
