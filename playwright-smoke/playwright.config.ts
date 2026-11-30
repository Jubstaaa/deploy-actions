import { defineConfig } from '@playwright/test';

export default defineConfig({
    testDir: '.',
    testMatch: 'smoke.spec.ts',
    retries: 2,
    reporter: [['list'], ['html', { open: 'never' }]],
    use: { browserName: 'chromium' },
});
