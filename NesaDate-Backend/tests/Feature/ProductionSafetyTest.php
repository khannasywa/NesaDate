<?php

namespace Tests\Feature;

use Illuminate\Support\Facades\Route;
use RuntimeException;
use Symfony\Component\Process\Process;
use Tests\TestCase;

class ProductionSafetyTest extends TestCase
{
    public function test_env_example_contains_only_placeholders(): void
    {
        $content = file_get_contents(base_path('.env.example'));
        $this->assertNotFalse($content);

        foreach (explode("\n", $content) as $line) {
            $line = trim($line);
            if ($line === '' || str_starts_with($line, '#') || ! str_contains($line, '=')) {
                continue;
            }

            [$key, $value] = explode('=', $line, 2);
            $key = trim($key);
            $value = trim($value);

            if (in_array($key, ['APP_KEY', 'DB_PASSWORD', 'AWS_SECRET_ACCESS_KEY'], true)) {
                $this->assertSame('', $value, "{$key} must be an empty placeholder in .env.example");
            }

            if (in_array($key, ['MAIL_PASSWORD', 'REDIS_PASSWORD'], true)) {
                $this->assertContains($value, ['', 'null'], "{$key} must be a null/empty placeholder in .env.example");
            }
        }

        // No generated app key or long secret-shaped tokens in the template.
        $this->assertSame(0, preg_match('/base64:[A-Za-z0-9+\/=]{20,}/', $content));
    }

    public function test_env_files_are_gitignored(): void
    {
        $gitignore = file_get_contents(base_path('.gitignore'));
        $this->assertNotFalse($gitignore);

        $lines = array_map('trim', explode("\n", $gitignore));
        $this->assertContains('.env', $lines);
        $this->assertContains('.env.backup', $lines);
        $this->assertContains('.env.production', $lines);
    }

    public function test_env_file_is_not_tracked_by_git(): void
    {
        $process = new Process([
            'git', '-C', base_path(), 'ls-files', '--', '.env', '.env.backup', '.env.production',
        ]);
        $process->run();

        if (! $process->isSuccessful()) {
            $this->markTestSkipped('git unavailable in this environment.');
        }

        $this->assertSame('', trim($process->getOutput()), 'Populated env files must never be tracked by Git.');
    }

    public function test_debug_defaults_to_false_in_config(): void
    {
        $config = file_get_contents(config_path('app.php'));
        $this->assertStringContainsString("'debug' => (bool) env('APP_DEBUG', false)", $config);
    }

    public function test_production_errors_do_not_leak_stack_traces(): void
    {
        Route::get('/api/__test-boom', function (): void {
            throw new RuntimeException('deliberate test explosion marker-xyz');
        });

        config(['app.debug' => false]);

        $response = $this->getJson('/api/__test-boom');
        $response->assertStatus(500);
        $body = (string) $response->getContent();
        $this->assertStringNotContainsString('RuntimeException', $body);
        $this->assertStringNotContainsString('deliberate test explosion marker-xyz', $body);
        $this->assertStringNotContainsString('vendor/laravel', $body);
    }

    public function test_no_debug_tooling_in_production_dependencies(): void
    {
        $composer = json_decode((string) file_get_contents(base_path('composer.json')), true);

        $production = array_keys($composer['require'] ?? []);
        $this->assertNotContains('barryvdh/laravel-debugbar', $production);
        $this->assertNotContains('laravel/boost', $production, 'Boost (browser-logs route) must stay a dev-only dependency');
        $this->assertContains('laravel/boost', array_keys($composer['require-dev'] ?? []));
    }

    public function test_no_hardcoded_credentials_in_application_code(): void
    {
        $pattern = "/(password|secret|api_key)\\s*['\"]?\\s*=>\\s*['\"](?!hashed['\"])[^'\"]+['\"]/i";
        $offenders = [];

        $files = array_merge(
            glob(app_path('*.php')) ?: [],
            glob(app_path('*/*.php')) ?: [],
            glob(app_path('*/*/*.php')) ?: [],
            glob(config_path('*.php')) ?: [],
            glob(base_path('routes/*.php')) ?: [],
        );

        foreach ($files as $file) {
            $content = (string) file_get_contents($file);
            if (preg_match($pattern, $content) === 1) {
                $offenders[] = basename($file);
            }
        }

        $this->assertSame([], $offenders, 'Possible hardcoded credential literals in: '.implode(', ', $offenders));
    }
}
