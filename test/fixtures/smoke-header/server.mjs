import { createServer } from 'node:http';

const page = '<!doctype html><html lang="en"><head><meta charset="utf-8"><title>Header fixture</title></head><body><main><h1>Header fixture</h1></main></body></html>';
let otherOriginSawHeader = false;

createServer((request, response) => {
    const allowed = request.headers['x-smoke-token'] === process.env.EXPECTED_TOKEN;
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
