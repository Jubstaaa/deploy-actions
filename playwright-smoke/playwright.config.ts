import { defineConfig, devices } from '@playwright/test';

const env = process.env;
const lines = (value: string | undefined) =>
    (value ?? '').split('\n').map((line) => line.trim()).filter(Boolean);

const defaultDevices = ['Desktop Chrome', 'Desktop Firefox', 'Desktop Safari', 'Pixel 7', 'iPhone 15'];
const deviceNames = lines(env.SMOKE_DEVICES);
const unknown = deviceNames.filter((name) => !(name in devices));
if (unknown.length > 0) throw new Error(`unknown Playwright devices: ${unknown.join(', ')}`);

const [firstBaseUrl] = lines(env.SMOKE_BASE_URLS);

export default defineConfig({
    testDir: '.',
    testMatch: 'smoke.spec.ts',
    forbidOnly: true,
    fullyParallel: true,
    retries: 2,
    reporter: [['list'], ['html', { open: 'never' }]],
    use: { screenshot: 'off', video: 'off', trace: 'off' },
    projects: (deviceNames.length > 0 ? deviceNames : defaultDevices).map((name) => ({
        name,
        use: { ...devices[name] },
    })),
    webServer: env.SMOKE_START_COMMAND
        ? {
              command: env.SMOKE_START_COMMAND,
              cwd: env.SMOKE_START_DIRECTORY,
              url: firstBaseUrl,
              reuseExistingServer: false,
              timeout: 120_000,
          }
        : undefined,
});
