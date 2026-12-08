# playwright-smoke

Part of [deploy-actions](../README.md).

## Usage

Opens already deployed pages in Chromium after a deploy. It needs no secrets and writes nothing to the sites it visits:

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

A newer run for the same caller workflow, branch and `base-urls` cancels the one still running; calls with other `base-urls`, such as a matrix of apps in one run, run side by side.

Every origin is opened on every path, and a page fails the job when:

- the response status is not 200;
- the page logs a console error, throws an uncaught error, or the browser reports a Content-Security-Policy violation;
- [axe](https://github.com/dequelabs/axe-core) finds a `serious` or `critical` accessibility violation;
- a text from `expected-texts` is not visible (the same texts are looked for on every page).

| Input                            | Default |                                                                                                                             |
| -------------------------------- | ------- | --------------------------------------------------------------------------------------------------------------------------- |
| `base-urls`                      | —       | origins to check, one per line                                                                                              |
| `paths`                          | `/`     | paths opened on every origin, one per line                                                                                  |
| `expected-texts`                 | `''`    | texts that must be visible, one per line                                                                                    |
| `wait-for-url`                   | `0`     | seconds to keep retrying each origin before the browser starts, for a deploy that is still coming up                        |
| `ignore-platform-csp-violations` | `false` | ignore the CSP violation caused by the inline script Cloudflare JS Detections injects at the edge (see below)               |
| `expected-statuses`              | `''`    | responses that are expected, one `status:path-suffix` per line, so their console error does not fail the run (see below)    |
| `header-name`                    | `''`    | name of a request header to send, with the `header-value` secret, for a host that lets a secret header past a bot challenge |

**`ignore-platform-csp-violations`.** A site behind Cloudflare with JS Detections on gets an inline script added at the edge (it contains `__CF$cv$params` and `challenge-platform`), which a strict `script-src 'self'` blocks, so every run reported a CSP violation the site's own code does not cause. With the input on, one inline `script-src` violation is ignored for each such script found in the page; Chromium names no source for a blocked inline script (the sample is empty without `report-sample`), so the match is made against the page's inline scripts instead. A second blocked inline script, or any other violation or console error, still fails the run. Turn it on only for hosts that Cloudflare fronts with JS Detections.

**`expected-statuses`.** A page may correctly receive an error status, for example a logged-out dashboard that calls `GET /Users/Profile` and gets 401, and Chromium logs that as the console error `Failed to load resource: the server responded with a status of 401`. Declare it with one `status:path-suffix` per line:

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
