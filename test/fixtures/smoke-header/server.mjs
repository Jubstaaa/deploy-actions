import { createServer } from 'node:http';

const page = '<!doctype html><html lang="en"><head><meta charset="utf-8"><title>Header fixture</title></head><body><main><h1>Header fixture</h1></main></body></html>';
let otherOriginSawHeader = false;

const cloudflareScript = '<script>(function(){function c(){var b=a.contentDocument||a.contentWindow.document;window.__CF$cv$params={r:"x",t:"y"};var d=b.createElement("script");d.src="/cdn-cgi/challenge-platform/scripts/jsd/main.js"}})();</script>';
const otherScript = '<script>document.title = "changed";</script>';
const strictPage = (scripts) =>
    `<!doctype html><html lang="en"><head><meta charset="utf-8"><title>CSP fixture</title></head><body><main><h1>CSP fixture</h1></main>${scripts}</body></html>`;
const strictPages = {
    '/csp-cloudflare': strictPage(cloudflareScript),
    '/csp-other': strictPage(otherScript),
    '/csp-both': strictPage(cloudflareScript + otherScript),
};
const statusScripts = {
    '/status-401': "fetch('/Users/Profile');fetch('/Users/Profile');",
    '/status-other': "fetch('/Users/Profile');fetch('/Other/Thing');",
};

createServer((request, response) => {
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
