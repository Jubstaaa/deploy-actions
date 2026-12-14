import AxeBuilder from '@axe-core/playwright';
import { expect, test, type APIRequestContext, type ConsoleMessage, type Page, type Request } from '@playwright/test';
import pLimit from 'p-limit';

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
const ignoreChallengeFrames = process.env.SMOKE_IGNORE_CHALLENGE_FRAMES !== 'false';
const challengeOrigins = new Set(['https://challenges.cloudflare.com']);
const expectedStatuses = lines('SMOKE_EXPECTED_STATUSES').map((line) => {
    const separator = line.indexOf(':');
    return { status: Number(line.slice(0, separator)), pathSuffix: line.slice(separator + 1) };
});
const ignoredErrors = lines('SMOKE_IGNORED_ERRORS');
const linkLimit = Number(process.env.SMOKE_LINK_LIMIT ?? '50');
const linkConcurrency = 4;
const failedLoadStatus = /^Failed to load resource: the server responded with a status of (\d+)/;
const baseOrigins = new Set(baseUrls.map((baseUrl) => new URL(baseUrl).origin));

const inBase = (requestUrl: string) => baseOrigins.has(new URL(requestUrl).origin);
const isIgnored = (text: string) => ignoredErrors.some((ignored) => text.includes(ignored));
const isCspReport = (text: string) => /Content[- ]Security[- ]Policy/i.test(text);
const fromChallengeFrame = (message: ConsoleMessage) => {
    const source = message.location().url;
    return ignoreChallengeFrames && URL.canParse(source) && challengeOrigins.has(new URL(source).origin);
};

const sameOriginLinks = async (page: Page) => {
    const origin = new URL(page.url()).origin;
    const hrefs = await page.locator('a[href]').evaluateAll((anchors) => anchors.map((anchor) => (anchor as HTMLAnchorElement).href));
    const links = new Set<string>();
    for (const href of hrefs) {
        const link = new URL(href);
        if (link.origin !== origin) continue;
        link.hash = '';
        links.add(link.href);
    }
    return [...links].slice(0, linkLimit);
};

const brokenLinks = async (request: APIRequestContext, links: string[]) => {
    const check = async (link: string) => {
        const headers = headerName && headerValue && inBase(link) ? { [headerName]: headerValue } : undefined;
        const options = { headers, maxRedirects: 0, failOnStatusCode: false };
        let answer = await request.head(link, options);
        if (answer.status() === 405 || answer.status() === 501) answer = await request.get(link, options);
        return answer.status() >= 400 ? `${answer.status()} ${link}` : '';
    };
    const limit = pLimit(linkConcurrency);
    return (await Promise.all(links.map((link) => limit(() => check(link))))).filter(Boolean);
};

const redirectChain = (request: Request) => {
    const urls = [request.url()];
    for (let hop = request.redirectedFrom(); hop; hop = hop.redirectedFrom()) urls.push(hop.url());
    return urls;
};

const settleLimitMs = 5_000;
const isOwnDataRequest = (request: Request) => ['fetch', 'xhr'].includes(request.resourceType()) && inBase(request.url());

const settle = async (page: Page, pending: Set<Request>) => {
    const deadline = Date.now() + settleLimitMs;
    while (pending.size > 0 && Date.now() < deadline) await page.waitForTimeout(50);
    await page.evaluate(() => new Promise((resolve) => requestAnimationFrame(() => requestAnimationFrame(resolve))));
};

type AxeViolation = Awaited<ReturnType<AxeBuilder['analyze']>>['violations'][number];

const describeViolation = (violation: AxeViolation) =>
    violation.nodes.map((node) => `${violation.id}: ${violation.help} at ${node.target.join(' ')}: ${node.failureSummary ?? ''}`);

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

test.afterEach(async ({ page }) => {
    await page.unrouteAll({ behavior: 'ignoreErrors' });
});

for (const baseUrl of baseUrls) {
    for (const path of paths) {
        const url = new URL(path, baseUrl).href;

        test(url, async ({ page, isMobile }, testInfo) => {
            const firstProject = testInfo.project.name === testInfo.config.projects[0]?.name;
            const problems: string[] = [];
            if (headerName && headerValue) {
                await page.route(/^https?:\/\//, async (route) => {
                    const request = route.request();
                    const chain = redirectChain(request);
                    if (!chain.some(inBase)) return route.continue();
                    if (!chain.every(inBase)) {
                        problems.push(`redirect left the checked origins: ${chain.join(' <- ')}`);
                        return route.abort();
                    }
                    const { 'accept-encoding': _acceptEncoding, ...browserHeaders } = request.headers();
                    const headers = { ...browserHeaders, [headerName]: headerValue };
                    let response = await route.fetch({ headers, maxRedirects: 0 });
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
            const pendingDataRequests = new Set<Request>();
            page.on('request', (request) => {
                if (isOwnDataRequest(request)) pendingDataRequests.add(request);
            });
            for (const settled of ['requestfinished', 'requestfailed'] as const) {
                page.on(settled, (request) => pendingDataRequests.delete(request));
            }
            page.on('console', (message) => {
                if (message.type() !== 'error' || isCspReport(message.text()) || isIgnored(message.text())) return;
                const failedLoad = failedLoadStatus.exec(message.text());
                if (!failedLoad && fromChallengeFrame(message)) return;
                const text = message.text().startsWith('Failed to load resource') ? `${message.text()} ${message.location().url}` : message.text();
                if (failedLoad) failedLoads.push({ text, status: Number(failedLoad[1]) });
                else problems.push(`console: ${text}`);
            });
            page.on('pageerror', (error) => {
                if (!isIgnored(error.message)) problems.push(`uncaught: ${error.message}`);
            });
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

            await expect(page.locator('main:visible, [role="main"]:visible, h1:visible').first(), 'main landmark or h1').toBeVisible();
            if (isMobile) {
                const overflow = await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
                expect(overflow, 'horizontal overflow in CSS pixels').toBeLessThanOrEqual(0);
            }

            for (const text of expectedTexts) {
                await expect(page.getByText(text).first(), `text "${text}"`).toBeVisible();
            }

            if (firstProject) {
                testInfo.annotations.push({ type: 'single-device checks', description: `axe and the same-origin link check run on ${testInfo.project.name} only` });
                await page.emulateMedia({ reducedMotion: 'reduce' });
                await settle(page, pendingDataRequests);
                const { violations } = await new AxeBuilder({ page }).analyze();
                const blocking = violations.filter((violation) => blockingImpacts.includes(violation.impact ?? ''));
                expect(blocking.flatMap(describeViolation), `axe violations (${testInfo.project.name} only)`).toEqual([]);
                expect(await brokenLinks(page.request, await sameOriginLinks(page)), 'same-origin links').toEqual([]);
            }
            for (const failedLoad of unexplainedFailedLoads(failedLoads, answers)) problems.push(`console: ${failedLoad.text}`);
            for (const violation of await unexplainedViolations(page, cspViolations)) {
                problems.push(`csp: ${violation.directive} blocked ${violation.blockedUri}`);
            }
            expect(problems, 'console errors and CSP violations').toEqual([]);
        });
    }
}
