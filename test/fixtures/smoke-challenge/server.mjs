import { readFileSync } from 'node:fs';
import { createServer } from 'node:http';
import { createServer as createSecureServer } from 'node:https';

// What the Cloudflare Turnstile frame logs to detect an open devtools panel.
const devtoolsProbe = "console.error('%c%d', 'font-size:0;color:transparent', NaN);console.error('%c%o', 'font-size:0;color:transparent', {});";
const html = (body) =>
    `<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Challenge fixture</title></head><body>${body}</body></html>`;
const pages = {
    '/challenge-frame': html('<main><h1>Challenge frame</h1><iframe title="challenge" src="https://challenges.cloudflare.com/frame"></iframe></main>'),
    '/challenge-page': html(`<main><h1>Same text from the page</h1></main><script>${devtoolsProbe}</script>`),
};

createServer((request, response) => {
    const page = pages[request.url];
    response.writeHead(page ? 200 : 404, { 'content-type': 'text/html' });
    response.end(page ?? '');
}).listen(8787, '127.0.0.1');

// challenges.cloudflare.com resolves to 127.0.0.1 in the CI job, which trusts this certificate.
createSecureServer({ cert: readFileSync(process.env.TLS_CERT), key: readFileSync(process.env.TLS_KEY) }, (request, response) => {
    response.writeHead(200, { 'content-type': 'text/html' });
    response.end(html(`<script>${devtoolsProbe}</script>`));
}).listen(443, '127.0.0.1');
