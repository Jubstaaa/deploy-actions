// Keeps the network busy the way a Turnstile or chat widget does, so the page
// never goes quiet; the smoke must not wait for that.
setInterval(() => void fetch('/style.css', { cache: 'no-store' }), 300);
