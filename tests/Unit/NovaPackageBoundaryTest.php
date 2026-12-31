<?php

namespace Tests\Unit;

use Inova\NovaAdmin\Testing\PackageBoundary;
use PHPUnit\Framework\TestCase;

class NovaPackageBoundaryTest extends TestCase
{
    public function test_host_does_not_duplicate_nova_package_rules(): void
    {
        $issues = PackageBoundary::violations(dirname(__DIR__, 2));

        $this->assertSame([], $issues, implode("\n", $issues));
    }
}
