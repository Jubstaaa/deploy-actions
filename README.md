# deploy-actions

Composite GitHub Actions and reusable workflows (quality gate, post-deploy smoke test) shared by my apps and static sites on a droplet, so every app is checked and deployed the same way and a fix lands in one place.

## Usage

### `ssh`

Writes an SSH config entry with a **pinned host key** (`StrictHostKeyChecking yes`): a spoofed host is refused instead of being trusted on first use, and no third-party action handles the private key.

```yaml
- uses: Jubstaaa/deploy-actions/ssh@<sha>
  with:
      host: ${{ secrets.DROPLET_HOST }}
      user: ${{ secrets.DROPLET_USER }}
      key: ${{ secrets.DROPLET_SSH_KEY }}
      known-hosts: ${{ secrets.DROPLET_KNOWN_HOSTS }}
# later steps: ssh droplet …, scp file droplet:…
```

Get the `known-hosts` value from a machine that already trusts the host (`ssh-keygen -F <host>`), not from `ssh-keyscan` in CI.

### `compose`

Releases one image tag of an app through the **forced command** its deploy key is bound to on the host (`deploy-app <app>` from [webgooh-stacks](https://github.com/Jubstaaa/webgooh-stacks)). The key can do nothing but this: the compose file, the health URL, the SQLite databases and every other setting live on the host, installed from `webgooh-stacks/apps/<app>/`, so a leaked key cannot run commands or change what the container mounts. The action sends `release <tag> <digest|-> [restore]` and, for a private image, the registry user and token on stdin. On the host the release:

1. pulls `image:tag` (or `image@image-digest`) and runs `docker compose up --wait` plus an HTTP check on the app's health URL;
2. if the new tag never becomes healthy, starts the previously running tag again (on the pre-release SQLite snapshot, when the app has databases listed) and fails the job;
3. on success writes `release.env` and removes the app's old images.

Then the action moves `:latest` to the released tag or digest.

```yaml
- uses: Jubstaaa/deploy-actions/compose@<sha>
  with:
      image: ghcr.io/me/myapp
      tag: ${{ github.sha }}
      image-digest: ${{ needs.image.outputs.digest }}   # recommended: the host runs exactly the tested image
      # registry-user: ${{ github.actor }}               # private image
      # registry-token: ${{ secrets.GITHUB_TOKEN }}
      # restore-snapshot: true                          # manual rollback across a migration
```

With `image-digest` the host refuses to keep a container that does not run that exact image, so a tag re-pushed after the test cannot ship. Rollback by hand: re-run the deploy with an older commit SHA as `tag`; add `restore-snapshot: true` when that release cannot run on the current schema (it starts on the snapshot taken while it was running and discards the writes made since). The host side, its settings and how to add an app are documented in webgooh-stacks.

### `static`

Atomic releases for static sites served from a directory, through the forced command `deploy-site <site>` on the host (webgooh-stacks):

1. checks that the build output has a non-empty `index.html`;
2. uploads it into the site's own release directory with `rsync --checksum --link-dest`, so files unchanged since the live release become hard links; `rrsync` on the host confines the upload to that directory;
3. switches the served path to the new release with an atomic rename, so visitors never see a half-copied site;
4. with `health-url`, checks the live site and switches back to the previous release if it does not answer.

The host keeps the newest `keep` releases (default 5).

```yaml
- uses: Jubstaaa/deploy-actions/static@<sha>
  with:
      source-dir: out
      health-url: https://brief.example.com/
```

Rollback by hand: re-run the deploy for an older commit.

### `image-scan`

Scans a built image with Trivy before it is pushed and fails on any HIGH or CRITICAL finding that has a fixed version (`ignore-unfixed`). The gate's Trivy scans the repository and the Dockerfile; only an image scan sees the OS packages of the base image, which is where most container CVEs live. Every repository that builds an image runs it on the loaded candidate:

```yaml
- uses: Jubstaaa/deploy-actions/image-scan@<sha>
  with:
      image: ghcr.io/me/myapp:candidate
```

### `quality-gate` (reusable workflow)

The pull-request gate every project runs as its required `check`:

```yaml
jobs: { check: { uses: Jubstaaa/deploy-actions/.github/workflows/quality-gate.yml@<sha> } }
```

The status check it reports is **`check / gate`** (`<caller job> / <called job>`): that is the context to require in the `protect-main` ruleset.

Each step runs the project's own `package.json` script, so the tool's version and configuration stay in the project: `format:check`, `lint`, `typecheck`, `test`, `knip`, `jscpd`, `depcruise`, `build`, anything named in `scripts`, then `audit` last so a new advisory never hides author-fixable feedback. Besides those it runs [alint](https://alint.org) over the repository with the ruleset of [`@jubstaa/config`](https://github.com/Jubstaaa/configs) (`LICENSE`, the README standard, `package.json` fields, canonical script names, and no prose comments in YAML), `actionlint` (with shellcheck) over the repository's workflows, [hadolint](https://github.com/hadolint/hadolint) over every tracked `*Dockerfile*` except `*.dockerignore` (skipped when there is none; the repository's own `.hadolint.yaml` when present, otherwise the shared `hadolint.yaml` of `@jubstaa/config`; warnings and above fail), `zizmor` over the workflows (the official zizmor action, offline, medium severity and above), a Trivy filesystem scan of the whole repository (vulnerabilities, secrets, misconfiguration; HIGH and CRITICAL that have a fix fail; database cached outside the checkout), and, with `gitleaks: true`, a secret scan of the git history — on a pull request every commit in it, so a secret added and removed again within the branch is still caught.

| Input | Default | |
| --- | --- | --- |
| `runtime` | `bun` | `bun` (`bun install --frozen-lockfile`, `bun run`) or `node` (`npm ci`, `npm run`) |
| `node-version-file` | `''` | Node version for setup-node, relative to the repository root; `<working-directory>/package.json` for `node`. With `bun`, Node is installed only when set |
| `working-directory` | `.` | where `package.json` and the lockfile live |
| `format`, `lint`, `typecheck`, `test`, `audit`, `knip`, `jscpd`, `depcruise`, `build`, `trivy`, `actionlint`, `hadolint` | `true` | turn one step off, e.g. `build: false` for a package with nothing to build |
| `trivy-skip-dirs` | installed and built output | comma-separated globs Trivy skips |
| `doctor` | `true` | run alint over the repository: `LICENSE`, the README standard, `package.json` fields, canonical script names, and no prose comments in YAML |
| `config-version` | `''` | version of `@jubstaa/config` the alint and hadolint rules come from; empty uses the copy the repository installed (its lockfile version, so Renovate's bump PR is where a new rule shows up), or the pinned version when the repository has none |
| `turbo-cache` | `true` | keep the Turbo local cache (`.turbo/cache` in the working directory) between runs with `actions/cache`, so a task whose inputs did not change is replayed rather than run again; only when the working directory has a `turbo.json`. Entries untouched for seven days are pruned before the save, so the cache does not grow without bound |
| `gitleaks` | `false` | scan the git history for committed secrets; also deepens the checkout, since it reads commits rather than the working tree |
| `scripts` | `''` | extra `package.json` script names, one per line, run after the standard ones — for checks only this project has |
| `env` | `''` | extra environment for the script steps, as `KEY=value` lines; placeholders and flags only, never secrets (workflow inputs are recorded in the run log) |

The job has `contents: read` only, checks out without persisting credentials, and uses its own concurrency group (cancelled on a newer push to the same pull request). Turning a step off is for a step that has nothing to check, never for a failing one: fix it or commit a baseline.

### `lighthouse` (reusable workflow)

Lighthouse CI for a public site, one parallel job per page:

```yaml
jobs:
    lighthouse:
        uses: Jubstaaa/deploy-actions/.github/workflows/lighthouse.yml@<sha>
        with:
            app-directory: apps/web
            output-path: apps/web/out
            env: |
                SITE_URL=http://localhost:3000
```

The build runs through the `run-script` action. With `build-script: ''` nothing is built: the config's URLs point at a deployed site, for a scheduled audit of production where a pull request cannot reproduce the content (a CMS or an API behind the pages).

A `pages` job reads the `ci.collect.url` list of the `config` (default `lighthouserc.json` in `app-directory`). With `output-path` set, it also installs, runs the `build-script` (default `build`) in `working-directory` and hands `output-path` to the page jobs as an artifact, so the site is built once: right for a static export. With `output-path` empty, every page job builds the site itself: right for a server build such as Next.js `.next` (large, with its cache, and often with generated files elsewhere such as `public/`); the jobs run side by side, so the run takes no longer. A `page` job per URL installs, restores or builds the site and runs the `script` (default `lighthouse`, which runs `lhci autorun`) with `--collect.url=<page>`. Everything else stays in the project's config: the server it starts, the number of runs and the assertions that fail the job. Pages are measured side by side, so adding one does not make the run longer. Each page's reports are uploaded as `lighthouse-report-<n>` (7 days), also when it failed. `runtime`, `node-version-file` and `env` work as in the gate. The jobs have `contents: read` only.

### `setup-alint`

Installs the pinned alint version from the author's prebuilt binary on npm (`@asamarts/alint-linux-x64`, published with SLSA provenance), checked against a pinned SHA-256, and fetches the `@jubstaa/config` ruleset, whose path is the `config` output. `version`, `sha256` and `config-version` are inputs with the current pin as default, so a bump is one edit; `install-only: 'true'` skips the ruleset. The quality gate and `doctor` both install alint through it, from a checkout of this repository at the called workflow's commit that is removed before the repository checks (setup-alint has no post step, so nothing needs it afterwards).

```yaml
- id: alint
  uses: Jubstaaa/deploy-actions/setup-alint@<sha>
- run: alint check --untrusted -c "${{ steps.alint.outputs.config }}"
```

### `setup-runtime`

Checks `runtime` (`bun` or `node`), sets that runtime up (same `node-version-file` rules as the gate) and installs from the lockfile (`install: 'false'` skips it). Outputs `run` (`npm run` or `bun run`) and `exec` (`npx` or `bunx`).

```yaml
- id: runtime
  uses: Jubstaaa/deploy-actions/setup-runtime@<sha>
  with: { runtime: node }
- run: ${{ steps.runtime.outputs.run }} build
```

### `run-script`

Runs one `package.json` script with extra environment, given as `KEY=value` lines (placeholders and flags only, never secrets). `run` is the prefix from `setup-runtime`.

```yaml
- uses: Jubstaaa/deploy-actions/run-script@<sha>
  with:
      run: ${{ steps.runtime.outputs.run }}
      script: build
      env: |
          SITE_URL=http://localhost:3000
```

### `release-please`

Opens and merges the release pull request from the conventional commits on `main`, with a token that starts workflows:

```yaml
jobs:
    release-please:
        runs-on: ubuntu-latest
        permissions:
            contents: write
            pull-requests: write
        steps:
            - uses: Jubstaaa/deploy-actions/release-please@<sha>
              with:
                  client-id: ${{ vars.APP_CLIENT_ID }}
                  private-key: ${{ secrets.APP_PRIVATE_KEY }}
```

`client-id` is the App's client ID (`Iv23…`, the `APP_CLIENT_ID` repository variable); `app-id`, the numeric ID, still works but is deprecated by `actions/create-github-app-token` and goes in the next major. The token is minted from the `jubstaa-release` GitHub App, narrowed to contents and pull requests, and lasts an hour. A pull request opened with `GITHUB_TOKEN` starts no workflows, so its required checks would never report; one opened with a personal access token works but never expires. `release-type` defaults to `node`. For what a release type alone cannot express, such as bumping the version inside other manifests (`extra-files`), commit a `release-please-config.json`: the action finds it through the API and runs in manifest mode with `manifest-file` (default `.release-please-manifest.json`), ignoring `release-type`, so the synced workflow stays the same in every repository. `config-file` points at a config under another name. With `major-tag: 'true'` each release also moves `v1` (or `v2`) onto it through the Git refs API with the App token (no checkout, a lightweight tag, created on the first release), for an action people pin by its major. The outputs are `released`, `tag` and `major`, for a later job that publishes. The tag it creates starts any workflow that listens for tags, which `GITHUB_TOKEN` would not.

### `doctor` (reusable workflow)

Only the repository checks of the gate, for a project that has its own CI and wants no more than that:

```yaml
jobs: { doctor: { uses: Jubstaaa/deploy-actions/.github/workflows/doctor.yml@<sha> } }
```

The status check it reports is **`doctor / doctor`**. It runs [alint](https://alint.org) with the ruleset of [`@jubstaa/config`](https://github.com/Jubstaaa/configs) (`LICENSE`, the README standard, `package.json` fields, canonical script names, and no prose comments in YAML). alint is the author's prebuilt npm binary at a pinned version and SHA-256, and the ruleset is installed outside the repository, because `npx` inside a repository that has `overrides` fails with `EOVERRIDE`. alint runs with `--untrusted`, so the repository cannot make it run anything. `config-version` picks the version of `@jubstaa/config`; empty uses the pinned version, which Renovate bumps with a pull request, so a new rule never turns every repository red at once.

### `pr-title` (reusable workflow)

Fails a pull request whose title is not a Conventional Commit, `type(scope): summary`:

```yaml
on: { pull_request: { types: [opened, edited, synchronize, reopened] } }
jobs: { title: { permissions: { pull-requests: read }, uses: Jubstaaa/deploy-actions/.github/workflows/pr-title.yml@<sha> } }
```

It runs `amannn/action-semantic-pull-request`, which reads the pull request through the API, so the caller grants `pull-requests: read`. The status check it reports is **`title / title`**. These repositories squash-merge, so the title becomes the commit message, and release-please and a generated changelog read its type. A commit-msg hook would check every local commit that is then thrown away; the title is the one message that survives, it is checked by CI so it cannot be skipped, and it also covers pull requests opened from the web. The types are `feat`, `fix`, `perf`, `refactor`, `test`, `docs`, `style`, `build`, `ci`, `chore` and `revert`. List `edited` among the caller's event types, or fixing a title will not re-run the check.

### `playwright-smoke` (reusable workflow)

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

Every origin is opened on every path, and a page fails the job when:

- the response status is not 200;
- the page logs a console error, throws an uncaught error, or the browser reports a Content-Security-Policy violation;
- [axe](https://github.com/dequelabs/axe-core) finds a `serious` or `critical` accessibility violation;
- a text from `expected-texts` is not visible (the same texts are looked for on every page).

| Input | Default | |
| --- | --- | --- |
| `base-urls` | — | origins to check, one per line |
| `paths` | `/` | paths opened on every origin, one per line |
| `expected-texts` | `''` | texts that must be visible, one per line |
| `wait-for-url` | `0` | seconds to keep retrying each origin before the browser starts, for a deploy that is still coming up |
| `ignore-platform-csp-violations` | `false` | ignore the CSP violation caused by the inline script Cloudflare JS Detections injects at the edge (see below) |
| `expected-statuses` | `''` | responses that are expected, one `status:path-suffix` per line, so their console error does not fail the run (see below) |
| `header-name` | `''` | name of a request header to send, with the `header-value` secret, for a host that lets a secret header past a bot challenge |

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

### `sourcemaps`

Creates a release on a [GlitchTip](https://glitchtip.com/documentation/cli) server and uploads a build's source maps to it:

```yaml
- run: bun run build
- uses: Jubstaaa/deploy-actions/sourcemaps@<sha>
  with:
      url: https://glitchtip.example.com
      org: my-org
      project: web
      auth-token: ${{ secrets.GLITCHTIP_AUTH_TOKEN }}
      dist-dir: dist
      # release: ${{ github.sha }}
```

| Input | Default | |
| --- | --- | --- |
| `url` | — | base URL of the GlitchTip server |
| `org`, `project` | — | organization and project slugs |
| `auth-token` | — | API token with release and source map scopes |
| `release` | `github.sha` | release name; it has to equal the release the app reports in its events |
| `dist-dir` | `dist` | build output holding the JavaScript and its `.map` files |
| `version`, `sha256` | current pin | glitchtip-cli release and the checksum of its linux x86_64 binary; a bump is one edit |

It runs `releases new`, `sourcemaps inject` (adds debug IDs to the files), `sourcemaps upload --release` and `releases finalize`. **Run it before the deploy step**, because `inject` rewrites the build output and the deployed files must be the ones that carry the debug IDs. The token travels in the `SENTRY_AUTH_TOKEN` environment variable, never in an argument; it fails before any request when `dist-dir` holds no `.map` file.

**Why `glitchtip-cli` and not `sentry-cli`.** GlitchTip's documentation describes `glitchtip-cli` for releases and source maps and does not state that `sentry-cli` is supported. `sentry-cli` uploads have been reported to fail against GlitchTip because an endpoint is missing ([issue 342](https://gitlab.com/glitchtip/glitchtip-backend/-/issues/342)). `glitchtip-cli` reads the same `SENTRY_URL`, `SENTRY_ORG`, `SENTRY_PROJECT` and `SENTRY_AUTH_TOKEN` variables, so moving to another server is the `url` input. The binary is downloaded from its GitLab release and checked against a pinned SHA-256, like `setup-alint`.

### `cloudflare`

The Workers counterpart of `compose`: hand a built project to wrangler.

```yaml
- run: bun install --frozen-lockfile
- run: bun run build
  env:
      NEXT_PUBLIC_API_URL: ${{ secrets.NEXT_PUBLIC_API_URL }}
- run: bun run verify:export
- uses: Jubstaaa/deploy-actions/cloudflare@<sha>
  with:
      api-token: ${{ secrets.CLOUDFLARE_API_TOKEN }}
      account-id: ${{ secrets.CLOUDFLARE_ACCOUNT_ID }}
```

| Input | Default | |
| --- | --- | --- |
| `api-token` | — | Workers Scripts: Edit on the account |
| `account-id` | — | the account the Worker belongs to |
| `command` | `deploy` | `deploy` publishes immediately; `versions upload` uploads without serving, for a release promoted later |
| `config` | `''` | a wrangler config file other than the one wrangler finds |
| `runtime` | `bun` | whether wrangler runs through `bunx` or `npx` |
| `working-directory` | `.` | where the wrangler config and `node_modules` are |

It outputs `version`, the id wrangler reported, and writes it to the job summary
with wrangler's output.

**Why an action and not a reusable workflow.** The build has to stay in the
calling repository. A build that reads `NEXT_PUBLIC_API_URL` from a secret can
name it in its own `env:` block, the way the droplet repositories already do; a
shared workflow cannot, because it does not know what the variables are called,
and the only way round that is to pass them as one opaque blob — which puts
every value into `GITHUB_ENV` for every later step and masks none of them
individually. wrangler comes from the project's own dependencies either way.

What is genuinely shared is the upload: the command, the version id, the
summary. That is what this action is.

### `cloudflare-rollback` (reusable workflow)

`wrangler deploy` replaces what is live, so a bad deploy has nothing to fall
back to by itself. Cloudflare keeps the previous versions; this serves one of
them again.

```yaml
on:
    workflow_dispatch:
        inputs:
            version:
                description: 'Version id. Empty rolls back one.'
                type: string
jobs:
    rollback:
        uses: Jubstaaa/deploy-actions/.github/workflows/cloudflare-rollback.yml@<sha>
        with:
            version: ${{ inputs.version }}
        secrets:
            CLOUDFLARE_API_TOKEN: ${{ secrets.CLOUDFLARE_API_TOKEN }}
            CLOUDFLARE_ACCOUNT_ID: ${{ secrets.CLOUDFLARE_ACCOUNT_ID }}
```

| Input | Default | |
| --- | --- | --- |
| `version` | `''` | the version id to serve; empty rolls back to the one before the current |
| `message` | `Rolled back from GitHub Actions` | the reason, recorded on the rollback in Cloudflare |
| `runtime`, `working-directory`, `config`, `environment` | as `cloudflare-deploy` | |

It lists the versions before touching anything and writes both that list and
wrangler's output to the job summary, so the state it found is readable
afterwards. It shares `cloudflare-deploy`'s concurrency group, so a rollback and
a deploy cannot run over each other.

The `cloudflare` action reports the version it created in the job summary and as
an output, which is the id to pass when rolling back to something specific
rather than one step back.

This one stays a reusable workflow rather than an action: it is dispatched on
its own, with nothing to build first, so the caller would otherwise be writing
the checkout and install itself for no reason.

#### Staging and production from the same artifact

`command: versions upload` on the `cloudflare` action uploads a version without
serving it. A release then promotes that exact version rather than building again, which is what keeps the
two environments honest: production is a staging build that was approved, not a
rebuild that happens to come from the same commit.

## Why some of this looks the way it does

The workflows and actions carry no comments, by the same rule as the code: a
comment cannot be run, so it rots silently. What was worth keeping is here.

- **Forced commands.** `compose` and `static` never send a script to the host.
  Each deploy key is bound to one app or site by a forced command that lives on
  the host (webgooh-stacks), and the actions send only a few validated words, so
  a leaked key is not a shell. The registry token travels on stdin, never in an
  argument, so it cannot be read out of `ps` on either side.
- **Input checks.** `lib/validate.sh` holds the checks the actions share (names,
  whole numbers, booleans, digests); the forced commands on the host repeat the
  ones that guard the host, since they cannot trust the caller.
- **`cloudflare`, the version id.** The upload itself is `cloudflare/wrangler-action`, which runs the project's own wrangler; the action reads the version id from its `command-output`, so the rollback workflow can target it.
- **`compose`, `:latest`.** It moves by digest when one is given, so a tag
  re-pushed in the meantime cannot become `:latest`.
- **`static`.** A new release is compared with the live one by content, not
  mtime (every build rewrites mtimes), so unchanged files become hard links
  instead of copies.
- **Releases.** The release pull request is opened with a token minted from a
  GitHub App rather than `GITHUB_TOKEN`: one opened with the built-in token
  starts no workflows, so its required checks would never report and the release
  would sit blocked behind the branch ruleset. The App's token lasts an hour,
  where a personal access token would live for ever. release-please runs as the
  last job of CI on `main`, after `check`, so a red main cannot publish a
  release (it did on 11-30, four times). Every job, the composite tests included,
  is in `check` through `re-actors/alls-green`.
- **`quality-gate`, concurrency.** The gate uses its own group rather than the
  caller's: a called workflow that shares its caller's group waits on, or
  cancels, its own caller.
- **`quality-gate`, Trivy.** `ignore-unfixed` is on because a finding with no
  fixed version would block every pull request with nothing to act on; the
  `audit` step still reports those advisories. The database is cached outside
  the checkout, so it never lands in the scanned tree, and per-pull-request
  caching is off because no other pull request could restore it.

## Synced files

Workflow files that are identical across the repositories live once in `sync/workflows/`, and `sync/files-sync-config.yaml` lists which repositories receive which file. [`wadackel/files-sync-action`](https://github.com/wadackel/files-sync-action) (pinned by commit SHA) does the copying: `.github/workflows/sync-files.yml` runs it on a push to `main` that touches `sync/`, every Monday, and on demand. Each target repository gets one pull request on the fixed branch `chore/sync-files`, titled `chore: sync <files> from deploy-actions`; a later run updates that pull request, and closes it when the repository already matches.

| Source | Becomes | For |
| --- | --- | --- |
| `sync/workflows/standard.yml` | `.github/workflows/standard.yml` | repositories whose CI calls `quality-gate`, which already runs the repository checks |
| `sync/workflows/standard-with-doctor.yml` | `.github/workflows/standard.yml` | repositories with their own CI, which add the `doctor` workflow |
| `sync/workflows/release-please.yml` | `.github/workflows/release-please.yml` | repositories released with the `release-please` action |
| `sync/workflows/rollback.yml` | `.github/workflows/rollback.yml` | Cloudflare repositories that call `cloudflare-rollback` |

A repository appears in exactly one pattern of the config, the one listing every file it receives, because all patterns share the branch and the pull request. To change what a repository receives, move it to the pattern with the right file set. A repository that is not listed is never touched; `prosbase-v2` keeps its own SSH `rollback.yml` for that reason.

The token is minted from the `jubstaa-release` GitHub App for the listed repositories only, with `contents`, `pull-requests` and `workflows` write (`workflows` because the files live in `.github/workflows`). The App must be installed on every listed repository.

The `deploy-actions` pins inside `sync/workflows/` are the one place to bump: Renovate raises that pull request here (`renovate.json` adds the folder to the `github-actions` manager), and the sync carries it to the other repositories. Renovate must not bump the same files in the target repositories, or the next sync would revert it: the shared preset ignores them there.

## Development

`shellcheck` and `actionlint` lint every script and workflow; `bats test` runs the host-side scripts against fake `docker` and `ssh` CLIs, real `sqlite3` and a temporary sites root (Linux: the scripts use GNU coreutils). CI runs both on every pull request, runs `quality-gate` against the minimal bun and npm projects in `test/fixtures/quality-gate/`, and runs `lighthouse` against the two-page static site in `test/fixtures/lighthouse/site`, once built once and handed over, once built in every page job, and once against a deployed page (`example.com`) with no build.

## License

[MIT](LICENSE)
