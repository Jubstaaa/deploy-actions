import { defineConfig, devices } from '@playwright/test';

const env = process.env;
const lines = (value: string | undefined) =>
    (value ?? '').split('\n').map((line) => line.trim()).filter(Boolean);

const defaultDevices = ['Desktop Chrome', 'Desktop Firefox', 'Desktop Safari', 'Pixel 7', 'iPhone 15'];
const deviceNames = lines(env.SMOKE_DEVICES);
const unknown = deviceNames.filter((name) => !(name in devices));
if (unknown.length > 0) throw new Error(`unknown Playwright devices: ${unknown.join(', ')}`);

const [firstBaseUrl] = lines(env.SMOKE_BASE_URLS);
const startUrl = env.SMOKE_START_URL ?? '';
const startTimeout = 120_000;

// With start-url, start-command serves plain HTTP there and Caddy serves it over
// HTTPS at the first base-url with a self-signed certificate, so only local runs
// ignore certificate errors.
const localServers = env.SMOKE_START_COMMAND
    ? [
          {
              command: env.SMOKE_START_COMMAND,
              cwd: env.SMOKE_START_DIRECTORY,
              url: startUrl || firstBaseUrl,
              reuseExistingServer: false,
              timeout: startTimeout,
          },
          ...(startUrl
              ? [
                    {
                        command: 'caddy run --adapter caddyfile --config Caddyfile',
                        env: { SMOKE_TLS_ORIGIN: new URL(firstBaseUrl ?? '').origin },
                        url: firstBaseUrl,
                        ignoreHTTPSErrors: true,
                        reuseExistingServer: false,
                        timeout: startTimeout,
                    },
                ]
              : []),
      ]
    : undefined;

export default defineConfig({
    testDir: '.',
    testMatch: 'smoke.spec.ts',
    forbidOnly: true,
    fullyParallel: true,
    retries: 2,
    reporter: [['list'], ['html', { open: 'never' }]],
    use: { screenshot: 'off', video: 'off', trace: 'off', ignoreHTTPSErrors: startUrl !== '' },
    projects: (deviceNames.length > 0 ? deviceNames : defaultDevices).map((name) => ({
        name,
        use: { ...devices[name] },
    })),
    webServer: localServers,
});
