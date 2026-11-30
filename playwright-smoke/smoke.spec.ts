import AxeBuilder from '@axe-core/playwright';
import { expect, test, type Request } from '@playwright/test';

const lines = (name: string, fallback: string[] = []) => {
    const values = (process.env[name] ?? '').split('\n').map((line) => line.trim()).filter(Boolean);
    return values.length > 0 ? values : fallback;
};

const baseUrls = lines('SMOKE_BASE_URLS');
const paths = lines('SMOKE_PATHS', ['/']);
const expectedTexts = lines('SMOKE_EXPECTED_TEXTS');
const blockingImpacts = ['serious', 'critical'];
const headerName = process.env.SMOKE_HEADER_NAME ?? '';
const headerValue = process.env.SMOKE_HEADER_VALUE ?? '';
const baseOrigins = new Set(baseUrls.map((baseUrl) => new URL(baseUrl).origin));

const inBase = (requestUrl: string) => baseOrigins.has(new URL(requestUrl).origin);

const redirectChain = (request: Request) => {
    const urls = [request.url()];
    for (let hop = request.redirectedFrom(); hop; hop = hop.redirectedFrom()) urls.push(hop.url());
    return urls;
};

for (const baseUrl of baseUrls) {
    for (const path of paths) {
        const url = new URL(path, baseUrl).href;

        test(url, async ({ page }) => {
            const problems: string[] = [];
            if (headerName && headerValue) {
                await page.route('**/*', async (route) => {
                    const request = route.request();
                    const chain = redirectChain(request);
                    if (!chain.some(inBase)) return route.continue();
                    if (!chain.every(inBase)) {
                        problems.push(`redirect left the checked origins: ${chain.join(' <- ')}`);
                        return route.abort();
                    }
                    const response = await route.fetch({
                        headers: { ...request.headers(), [headerName]: headerValue },
                        maxRedirects: 0,
                    });
                    return route.fulfill({ response });
                });
            }
            page.on('console', (message) => {
                if (message.type() === 'error') problems.push(`console: ${message.text()}`);
            });
            page.on('pageerror', (error) => problems.push(`uncaught: ${error.message}`));
            await page.addInitScript(() => {
                document.addEventListener('securitypolicyviolation', (event) => {
                    console.error(`csp: ${event.violatedDirective} blocked ${event.blockedURI}`);
                });
            });

            const response = await page.goto(url).catch((error: unknown) => {
                expect(problems, String(error)).toEqual([]);
                throw error;
            });
            expect(new URL(page.url()).origin, 'final origin').toBe(new URL(url).origin);
            expect(response?.status(), 'HTTP status').toBe(200);
            await page.waitForLoadState('networkidle');

            for (const text of expectedTexts) {
                await expect(page.getByText(text).first(), `text "${text}"`).toBeVisible();
            }

            const { violations } = await new AxeBuilder({ page }).analyze();
            const blocking = violations.filter((violation) => blockingImpacts.includes(violation.impact ?? ''));
            expect(blocking.map((violation) => `${violation.id}: ${violation.help}`), 'axe violations').toEqual([]);
            expect(problems, 'console errors and CSP violations').toEqual([]);
        });
    }
}
