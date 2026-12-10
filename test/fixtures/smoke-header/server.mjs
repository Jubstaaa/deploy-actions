import { createServer } from 'node:http';
import * as zlib from 'node:zlib';

const page = '<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Header fixture</title></head><body><main><h1>Header fixture</h1></main></body></html>';
let otherOriginSawHeader = false;

const cloudflareScript = '<script>(function(){function c(){var b=a.contentDocument||a.contentWindow.document;window.__CF$cv$params={r:"x",t:"y"};var d=b.createElement("script");d.src="/cdn-cgi/challenge-platform/scripts/jsd/main.js"}})();</script>';
const otherScript = '<script>document.title = "changed";</script>';
const strictPage = (scripts) =>
    `<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>CSP fixture</title></head><body><main><h1>CSP fixture</h1></main>${scripts}</body></html>`;
const strictPages = {
    '/csp-cloudflare': strictPage(cloudflareScript),
    '/csp-other': strictPage(otherScript),
    '/csp-both': strictPage(cloudflareScript + otherScript),
};
const plainPage = (body) => `<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Smoke fixture</title></head><body>${body}</body></html>`;
const checkPages = {
    '/links-ok': plainPage('<main><h1>Links</h1><a href="/links-target">ok</a> <a href="/links-target#part">same</a> <a href="http://127.0.0.1:8788/">other origin</a></main>'),
    '/links-target': plainPage('<main><h1>Target</h1></main>'),
    '/links-broken': plainPage('<main><h1>Links</h1><a href="/Other/Thing">missing</a></main>'),
    '/wide': plainPage('<main><h1>Wide</h1><div style="width: 2000px">wide</div></main>'),
    '/no-heading': plainPage('<div>No landmark and no heading</div>'),
    '/low-contrast': plainPage('<main><h1>Contrast</h1><p style="color: #b0b0b0">Text a visitor can hardly read</p></main>'),
    // Like a dashboard's Refresh button: disabled and half transparent until its data arrives.
    '/settles-late': plainPage(
        `<main><h1>Settles late</h1><button id="refresh" disabled style="color: #0a0a0a; background: #fff; transition: opacity 150ms">Refresh</button><style>#refresh:disabled { opacity: 0.5 }</style></main><script>fetch('/slow-data').then(() => { document.getElementById('refresh').disabled = false; });</script>`,
    ),
    '/known-noise': plainPage("<main><h1>Noise</h1></main><script>console.error('known third-party noise')</script>"),
};
const statusScripts = {
    '/status-401': "fetch('/Users/Profile');fetch('/Users/Profile');",
    '/status-other': "fetch('/Users/Profile');fetch('/Other/Thing');",
};

createServer((request, response) => {
    if (request.url === '/slow-data') {
        setTimeout(() => {
            response.writeHead(200, { 'content-type': 'application/json' });
            response.end('{}');
        }, 1500);
        return;
    }
        if (request.url === '/Users/Profile') {
        response.writeHead(401, { 'content-type': 'application/json' });
        response.end('{}');
        return;
    }
    if (request.url === '/Other/Thing') {
        response.writeHead(404);
        response.end();
        return;
    }
    if (checkPages[request.url]) {
        response.writeHead(200, { 'content-type': 'text/html' });
        response.end(checkPages[request.url]);
        return;
    }
    if (statusScripts[request.url]) {
        response.writeHead(200, { 'content-type': 'text/html' });
        response.end(page.replace('</main>', `</main><script>${statusScripts[request.url]}</script>`));
        return;
    }
    if (strictPages[request.url]) {
        response.writeHead(200, { 'content-type': 'text/html', 'content-security-policy': "script-src 'self'" });
        response.end(strictPages[request.url]);
        return;
    }
    const allowed = request.headers['x-smoke-token'] === process.env.EXPECTED_TOKEN;
    // A page whose fetch is redirected on the same origin: the redirected request
    // must still carry the header, or it answers 403 like a missing one.
    if (request.url === '/fetch-redirect' && allowed) {
        response.writeHead(200, { 'content-type': 'text/html' });
        response.end(page.replace('</main>', "</main><script>fetch('/moved').then((r) => { if (!r.ok) console.error('fetch ' + r.status); });</script>"));
        return;
    }
    // A page that loads a blob: URL. WebKit sends it through page.route, and its
    // origin is the page's, so the header route must leave non-HTTP schemes alone.
    if (request.url === '/blob' && allowed) {
        response.writeHead(200, { 'content-type': 'text/html' });
        response.end(page.replace('</main>', "</main><script>fetch(URL.createObjectURL(new Blob(['ok']))).then((r) => r.text()).then((text) => { if (text !== 'ok') console.error('blob ' + text); }, (error) => console.error('blob ' + error));</script>"));
        return;
    }
    if (request.url === '/moved' && allowed) {
        response.writeHead(307, { location: '/moved-here' });
        response.end();
        return;
    }
    if (request.url === '/redirect' && allowed) {
        response.writeHead(302, { location: 'http://127.0.0.1:8788/landing' });
        response.end();
        return;
    }
    // Like Cloudflare, answer zstd when the request offers it, so a browser that
    // offers zstd (Firefox) only renders the page if the smoke decodes it. Older
    // Node has no zstd; the header job runs this server with Bun, which has it.
    if (allowed && zlib.zstdCompressSync && /\bzstd\b/.test(request.headers['accept-encoding'] ?? '')) {
        response.writeHead(200, { 'content-type': 'text/html', 'content-encoding': 'zstd' });
        response.end(zlib.zstdCompressSync(page));
        return;
    }
    response.writeHead(allowed ? 200 : 403, { 'content-type': 'text/html' });
    response.end(allowed ? page : 'challenge');
}).listen(8787, '127.0.0.1');

createServer((request, response) => {
    if (request.url === '/seen') {
        response.writeHead(200, { 'content-type': 'application/json' });
        response.end(JSON.stringify({ otherOriginSawHeader }));
        return;
    }
    otherOriginSawHeader ||= 'x-smoke-token' in request.headers;
    response.writeHead(200, { 'content-type': 'text/html' });
    response.end(page);
}).listen(8788, '127.0.0.1');
