# playwright-smoke

Part of [deploy-actions](../README.md).

## Usage

Opens every page at desktop and mobile sizes, in the pinned Playwright image, which has Chromium, Firefox and WebKit. Each entry of `devices` is a [Playwright device](https://playwright.dev/docs/emulation#devices) and becomes a Playwright project, so the browser, viewport and touch settings are Playwright's own; the default is `Desktop Chrome` and `iPhone 15`, one Chromium desktop and one WebKit mobile; list more on a pull request when a page needs them. It takes no screenshots and keeps no snapshot files. It needs no secrets and writes nothing to the sites it visits.

On a pull request it checks a local build, in place of a screenshot comparison: `build-script` builds the site and Playwright's `webServer` runs `start-command` in `working-directory` until `start-url` answers. The job then serves the build over HTTPS at the first of `base-urls`: it creates a throwaway self-signed certificate with `openssl`, [Caddy](https://caddyserver.com) proxies `https://localhost:3000` to `start-url` (with `X-Forwarded-Proto: https` and the original `Host`), and the browsers ignore certificate errors on local runs only.

```yaml
jobs:
  smoke:
    uses: Jubstaaa/deploy-actions/.github/workflows/playwright-smoke.yml@<sha>
    with:
      node-version-file: .node-version
      build-script: build
      start-command: bunx serve@14 out -l 3001
      start-url: http://localhost:3001
      base-urls: https://localhost:3000
      paths: |
        /
        /about
```

To check the image that ships instead of building the site again, pass the tag `image.yml` pushed for the pull request as `image`. It runs as the service container `app` next to the browsers, so `start-url` is its address on that network and `start-command` stays empty; a private image needs `packages: read` on the calling job:

```yaml
jobs:
  smoke:
    needs: image
    permissions:
      contents: read
      packages: read
    uses: Jubstaaa/deploy-actions/.github/workflows/playwright-smoke.yml@<sha>
    with:
      image: ghcr.io/owner/app:${{ needs.image.outputs.tag }}
      start-url: http://app:8080
      base-urls: https://localhost:3000
```

HTTPS is what a site with a Content-Security-Policy `upgrade-insecure-requests` needs: WebKit applies the directive to `http://localhost` and `http://127.0.0.1` too, so over plain HTTP every subresource is upgraded to an `https://` address nothing answers, and the page fails in Desktop Safari and iPhone 15. Playwright's `bypassCSP` does not stop that upgrade. Keep the site's own policy; serve the build over HTTPS instead. A build variable that bakes in the site's address, such as `NEXT_PUBLIC_SITE_URL`, is set to the `https://` base-url, since an absolute `http://` link to the page's own origin is upgraded too, and Chromium reports it as a CSP violation. Without `start-url`, `start-command` serves the first base-url directly, over plain HTTP.

After a deploy it checks the deployed origins; call it from a job that `needs` the deploy job:

```yaml
jobs:
  smoke:
    uses: Jubstaaa/deploy-actions/.github/workflows/playwright-smoke.yml@<sha>
    with:
      base-urls: |
        https://app.example.com
        https://admin.example.com
      paths: |
        /
        /login
      expected-texts: |
        Sign in
```

On a pull request, a newer run for the same caller workflow, branch and `base-urls` cancels the one still running; after a deploy every run finishes, so an older release's failure is not hidden; calls with other `base-urls`, such as a matrix of apps in one run, run side by side.

Every origin is opened on every path on every device. The checks start after the page's `load` event and do not wait for the network to go quiet, which a page with a third-party widget such as Cloudflare Turnstile never does; the visibility checks retry for up to five seconds. A page fails the job when:

- the response status is not 200, judged on the last response when the page redirects (a locale redirect from `/` to `/en` is fine);
- the page logs a console error (a failed load names the URL that failed), throws an uncaught error, or the browser reports a Content-Security-Policy violation, unless the message contains a text of `ignored-errors` or comes from a bot-challenge frame (see `ignore-challenge-frames`);
- neither a `main` landmark nor an `h1` is visible;
- on a mobile device, the page is wider than the screen (`document.documentElement.scrollWidth` above `clientWidth`);
- a text from `expected-texts` is not visible (the same texts are looked for on every page).

On the first device only (Desktop Chrome by default), since one engine is enough for them; the report marks those tests with a `single-device checks` annotation and the axe failure names the device:

- [axe](https://github.com/dequelabs/axe-core) finds a `serious` or `critical` accessibility violation; the failure lists each element's selector and axe's summary, such as the measured contrast ratio and colours. axe runs with `prefers-reduced-motion: reduce` emulated, so a site that honours it is judged on its final colours, not on a fade-in caught half way (Playwright's `animations: 'disabled'` applies to screenshots only). It also waits, for at most five seconds, until the page's own `fetch` and XHR requests to the checked origins have finished, plus two animation frames for the page to render their result: axe reads an element's attributes and its colours at different moments, so a request that ended mid-run (a button leaving its disabled, half-transparent state) was judged on a mix of two states the page never showed at once. Third-party frames such as Turnstile are not waited for; at the limit axe runs anyway, and a violation of the settled page still fails;
- a same-origin link of the page answers a HEAD request with 4xx or 5xx (a GET when the server refuses HEAD). Links are deduplicated without their fragment, at most `link-limit` per page, four at a time so a server-rendered site is not hit with every link at once, and redirects are not followed.

| Input                            | Default |                                                                                                                             |
| -------------------------------- | ------- | --------------------------------------------------------------------------------------------------------------------------- |
| `base-urls`                      | —       | origins to check, one per line                                                                                              |
| `paths`                          | `/`     | paths opened on every origin, one per line                                                                                  |
| `expected-texts`                 | `''`    | texts that must be visible, one per line                                                                                    |
| `wait-for-url`                   | `0`     | seconds to keep retrying each origin before the browser starts, for a deploy that is still coming up                        |
| `ignore-challenge-frames`        | `true`  | ignore console errors logged by the script of a known bot-challenge frame, such as Cloudflare Turnstile (see below)         |
| `ignore-platform-csp-violations` | `false` | ignore the CSP violation caused by the inline script Cloudflare JS Detections injects at the edge (see below)               |
| `expected-statuses`              | `''`    | responses that are expected, one `status:path-suffix` per line, so their console error does not fail the run (see below)    |
| `header-name`                    | `''`    | name of a request header to send, with the `header-value` secret, for a host that lets a secret header past a bot challenge |
| `devices`                        | two     | Playwright devices, one per line                                                                                            |
| `ignored-errors`                 | `''`    | console and uncaught error texts to ignore, one per line                                                                    |
| `link-limit`                     | `50`    | same-origin links checked per page; `0` checks none                                                                         |
| `image`                          | `''`    | image to check, run as the service container `app`; replaces `start-command` and `build-script`                             |
| `start-command`                  | `''`    | command that serves a local build at `start-url` (or the first `base-urls`); empty checks deployed sites                   |
| `start-url`                      | `''`    | plain-HTTP address `start-command` or `image` serves; set, the job serves it over HTTPS at the first `base-urls`                      |
| `build-script`                   | `''`    | package script that builds the site before `start-command`                                                                  |
| `runtime`, `node-version-file`, `working-directory`, `env` | `bun`, `''`, `.`, `''` | how the local build is installed, built (`env` as `KEY=value` lines) and started                  |

**`ignore-platform-csp-violations`.** A site behind Cloudflare with JS Detections on gets an inline script added at the edge (it contains `__CF$cv$params` and `challenge-platform`), which a strict `script-src 'self'` blocks, so every run reported a CSP violation the site's own code does not cause. With the input on, one inline `script-src` violation is ignored for each such script found in the page; Chromium names no source for a blocked inline script (the sample is empty without `report-sample`), so the match is made against the page's inline scripts instead. A second blocked inline script, or any other violation or console error, still fails the run. Turn it on only for hosts that Cloudflare fronts with JS Detections.

**`ignore-challenge-frames`.** The Cloudflare Turnstile widget runs in an iframe from `challenges.cloudflare.com` and logs devtools-detection lines such as `%c%d font-size:0;color:transparent NaN` and `%c%o font-size:0;color:transparent {}` as console errors, in Chromium, so a page with a Turnstile form failed on output the site does not produce. The smoke attributes each console message to the script that logged it (Playwright's `message.location().url`) and, with the input on (the default), drops an error whose source is on a known challenge origin; the list holds `https://challenges.cloudflare.com` only. The match is on the source, never the text, so the same line logged by the site's own script still fails. A `Failed to load resource` line is never dropped this way, since its location is the resource that failed, not the script that logged it: the site's own `turnstile/v0/api.js` failing to load is a real problem. Set the input to `false` to see the widget's output.

**`expected-statuses`.** A page may correctly receive an error status, for example a logged-out dashboard that calls `GET /Users/Profile` and gets 401, and Chromium logs that as the console error `Failed to load resource: the server responded with a status of 401` (WebKit logs the same line; Firefox logs none). Declare it with one `status:path-suffix` per line:

```yaml
expected-statuses: |
  401:/Users/Profile
```

The smoke records every response; a `Failed to load resource` console line is dropped only when a recorded response with that status and a URL path ending in the suffix really occurred, and each such response excuses one line (the same count-based match as above). The same status on another path, another status on that path, or any other console error still fails the run.

When `header-name` and the optional `header-value` secret are both set, the browser sends that header on every request to the listed origins (and only to them, never to a third party the page loads), and the wait step sends it too. A request is sent the header only when it and every redirect hop before it are on one of the listed origins, exactly (scheme, host and port, never a subdomain); a request redirected off those origins is aborted and fails the test. Independently of the header, a page that ends on a different origin than the one requested fails, since a smoke target must stay on its origin; the value is passed through the environment and a curl config on stdin, never an argument or a log line. Unset, nothing changes:

```yaml
jobs:
  smoke:
    uses: Jubstaaa/deploy-actions/.github/workflows/playwright-smoke.yml@<sha>
    with:
      base-urls: https://test.example.com
      header-name: x-smoke-token
    secrets:
      header-value: ${{ secrets.SMOKE_TOKEN }}
```

The HTML report is uploaded as the `playwright-report` artifact (14 days), also when the run failed; a failing page is retried twice before it counts. The job has `contents: read` only. The test lives in `playwright-smoke/` of this repository and is checked out at the commit of the called workflow, so pinning the workflow by SHA pins the test too; its dependencies come from that folder's lockfile.

To run it after a deploy, call it from a job that `needs` the deploy job, or from a `workflow_run` workflow that waits for the deploy workflow.

## License

[MIT](../LICENSE)
