import { createServer } from 'node:http';

const page = '<!doctype html><html lang="en"><head><meta charset="utf-8"><title>Header fixture</title></head><body><main><h1>Header fixture</h1></main></body></html>';

createServer((request, response) => {
    const allowed = request.headers['x-smoke-token'] === process.env.EXPECTED_TOKEN;
    response.writeHead(allowed ? 200 : 403, { 'content-type': 'text/html' });
    response.end(allowed ? page : 'challenge');
}).listen(8787, '127.0.0.1');
