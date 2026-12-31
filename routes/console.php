<?php

use Illuminate\Support\Facades\Schedule;

/*
|--------------------------------------------------------------------------
| Console Routes
|--------------------------------------------------------------------------
| 闭包命令与定时任务写在这里，例如：
|   Schedule::command('app:your-command')->daily();
*/

// 单文件站定时预热包内 Sitemap 缓存并单点清理 Cloudflare /sitemap.xml
Schedule::command('nova-admin:build-sitemap')->hourly()->withoutOverlapping();
