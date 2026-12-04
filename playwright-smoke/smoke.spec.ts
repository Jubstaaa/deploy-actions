import AxeBuilder from '@axe-core/playwright';
import { expect, test, type Page, type Request } from '@playwright/test';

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
const ignorePlatformCsp = process.env.SMOKE_IGNORE_PLATFORM_CSP === 'true';
const platformScriptMarkers = ['__CF$cv$params', 'challenge-platform'];
const expectedStatuses = lines('SMOKE_EXPECTED_STATUSES').map((line) => {
    const separator = line.indexOf(':');
    return { status: Number(line.slice(0, separator)), pathSuffix: line.slice(separator + 1) };
});
const failedLoadStatus = /^Failed to load resource: the server responded with a status of (\d+)/;
const baseOrigins = new Set(baseUrls.map((baseUrl) => new URL(baseUrl).origin));

const inBase = (requestUrl: string) => baseOrigins.has(new URL(requestUrl).origin);

const redirectChain = (request: Request) => {
    const urls = [request.url()];
    for (let hop = request.redirectedFrom(); hop; hop = hop.redirectedFrom()) urls.push(hop.url());
    return urls;
};

type CspViolation = { directive: string; blockedUri: string };

const isInlineScriptViolation = (violation: CspViolation) =>
    violation.blockedUri === 'inline' && violation.directive.startsWith('script-src');

const countPlatformScripts = (page: Page) =>
    page.evaluate(
        (markers) =>
            [...document.scripts].filter((script) => !script.src && markers.every((marker) => script.text.includes(marker))).length,
        platformScriptMarkers,
    );

const unexplainedViolations = async (page: Page, violations: CspViolation[]) => {
    let platformScripts = ignorePlatformCsp ? await countPlatformScripts(page) : 0;
    return violations.filter((violation) => {
        if (!isInlineScriptViolation(violation) || platformScripts === 0) return true;
        platformScripts -= 1;
        return false;
    });
};

type Answer = { status: number; url: string };

const unexplainedFailedLoads = (failedLoads: { text: string; status: number }[], answers: Answer[]) => {
    const declared = answers.filter((answer) =>
        expectedStatuses.some(
            (expected) => expected.status === answer.status && new URL(answer.url).pathname.endsWith(expected.pathSuffix),
        ),
    );
    return failedLoads.filter(({ status }) => {
        const index = declared.findIndex((answer) => answer.status === status);
        if (index === -1) return true;
        declared.splice(index, 1);
        return false;
    });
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
                    const headers = { ...request.headers(), [headerName]: headerValue };
                    let response = await route.fetch({ headers, maxRedirects: 0 });
                    // The browser follows a fulfilled redirect of a navigation through this
                    // route again, but not one of a fetch or a subresource, which would then
                    // go out without the header. Those are followed here, on the checked
                    // origins only.
                    for (let hop = 0; !request.isNavigationRequest() && hop < 10; hop++) {
                        const location = response.status() >= 300 && response.status() < 400 && response.headers()['location'];
                        if (!location) break;
                        const target = new URL(location, response.url()).href;
                        if (!inBase(target)) {
                            problems.push(`redirect left the checked origins: ${target} <- ${response.url()}`);
                            return route.abort();
                        }
                        response = await route.fetch({ url: target, headers, maxRedirects: 0 });
                    }
                    return route.fulfill({ response });
                });
            }
            const cspViolations: CspViolation[] = [];
            await page.exposeFunction('reportCspViolation', (violation: CspViolation) => cspViolations.push(violation));
            const answers: Answer[] = [];
            const failedLoads: { text: string; status: number }[] = [];
            page.on('response', (answer) => answers.push({ status: answer.status(), url: answer.url() }));
            page.on('console', (message) => {
                const reportedAsViolation = message.text().includes('Content Security Policy');
                if (message.type() !== 'error' || reportedAsViolation) return;
                const failedLoad = failedLoadStatus.exec(message.text());
                if (failedLoad) failedLoads.push({ text: message.text(), status: Number(failedLoad[1]) });
                else problems.push(`console: ${message.text()}`);
            });
            page.on('pageerror', (error) => problems.push(`uncaught: ${error.message}`));
            await page.addInitScript(() => {
                document.addEventListener('securitypolicyviolation', (event) => {
                    void (window as unknown as { reportCspViolation: (violation: CspViolation) => void }).reportCspViolation({
                        directive: event.violatedDirective,
                        blockedUri: event.blockedURI,
                    });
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
            for (const failedLoad of unexplainedFailedLoads(failedLoads, answers)) problems.push(`console: ${failedLoad.text}`);
            for (const violation of await unexplainedViolations(page, cspViolations)) {
                problems.push(`csp: ${violation.directive} blocked ${violation.blockedUri}`);
            }
            expect(problems, 'console errors and CSP violations').toEqual([]);
        });
    }
}
