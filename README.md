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

Health-gated deploy with automatic rollback:

1. uploads the repository's compose file to `app-dir`, so the server never drifts from git;
2. pulls `image:tag` (or `image@image-digest`, see below) and runs `docker compose up --wait` (the service's healthcheck) plus an HTTP check on `health-url`;
3. if the new tag never becomes healthy, starts the previously running tag again (on the pre-release database snapshot, when `sqlite-snapshot` is set) and fails the job;
4. on success writes `release.env` (`IMAGE_TAG`, `PREVIOUS_TAG`, plus `IMAGE_DIGEST`/`PREVIOUS_DIGEST` when known), removes this app's old images, and moves `:latest` to the released tag (or digest).

Image cleanup keeps `keep-images` tags of `image` (default `2`): the live tag and the previous one from `release.env` are always kept, then the newest others up to that count. Older tags and the repository's untagged images are removed with a plain `docker image rm`, so an image a container still uses is left alone; the local `:latest` tag is kept because the compose file falls back to it. Only `image`'s own repository is touched (never a global `docker image prune`), so it is safe on a host shared by several apps. Set `keep-images: 0` to turn it off. A failed cleanup is a warning; the release stays live.

The compose service must use `image: <image>:${IMAGE_TAG:-latest}` and define a `healthcheck`. Private images: pass `registry-user` and `registry-token`; the login happens in a throwaway Docker config on the host, so other apps' stored credentials are never touched.

```yaml
- uses: Jubstaaa/deploy-actions/compose@<sha>
  with:
      app-dir: /opt/myapp
      container: myapp
      image: ghcr.io/me/myapp
      tag: ${{ github.sha }}
      image-digest: ${{ needs.image.outputs.digest }}   # recommended, see below
      health-url: http://127.0.0.1:3000/
      # keep-images: 2       # image tags kept on the host, live + previous included
```

#### Deploy by digest

A tag can be re-pushed between the build that tested it and the deploy, so `tag` alone can ship an image nobody tested. Pass the tested image's digest as `image-digest` (`sha256:` + 64 hex characters, e.g. the `digest` output of `docker/build-push-action`, exposed as a job output):

- the host pulls `image@image-digest`, tags it locally as `image:tag` and starts it with `docker compose up --pull never`, so the compose file stays `image: <image>:${IMAGE_TAG:-latest}`;
- after compose reports healthy, the container's image ID must equal the digest's image ID, or the release is refused and rolled back (this also catches a compose file that ignores `IMAGE_TAG` or sets `pull_policy: always`);
- `release.env` records `IMAGE_DIGEST` (and `PREVIOUS_DIGEST`), and an automatic rollback restarts the previous release from its recorded digest rather than whatever its tag points at now;
- the compose file is uploaded as `docker-compose.yml.new` and installed by the host script, which keeps the previous file and puts it back before the old tag restarts on a rollback; the host script takes `flock` on `<app-dir>/.deploy.lock`, so a second deploy of the same app fails instead of interleaving (needs util-linux `flock` on the host);
- `:latest` is moved to the digest.

```yaml
jobs:
    image:
        outputs:
            digest: ${{ steps.build.outputs.digest }}
        steps:
            - id: build
              uses: docker/build-push-action@<sha>
              with:
                  push: true
                  tags: ghcr.io/me/myapp:${{ github.sha }}
    deploy:
        needs: image
        steps:
            - uses: Jubstaaa/deploy-actions/compose@<sha>
              with:
                  # ...
                  tag: ${{ github.sha }}
                  image-digest: ${{ needs.image.outputs.digest }}
```

Without `image-digest`, the action behaves exactly as before.

Point `health-url` at an endpoint that reads the database (e.g. `http://127.0.0.1:3000/api/health`) rather than `/`, so a release whose migration broke its data fails the gate and is rolled back.

Rollback by hand: re-run the deploy with an older commit SHA as `tag` (and its digest as `image-digest`, from that release's `release.env` or build log, to pin it). With the default `keep-images`, only the live and the previous tag stay on the host; an older tag is pulled from the registry again. For an app with SQLite, add `restore-snapshot: true` when that older release cannot run on the current schema (see below).

#### SQLite snapshots

For apps that keep SQLite databases in `app-dir`, list them in `sqlite-snapshot` (one host path per line) and every release becomes safe to roll back across a migration:

```yaml
- uses: Jubstaaa/deploy-actions/compose@<sha>
  with:
      app-dir: /opt/myapp
      container: myapp
      image: ghcr.io/me/myapp
      tag: ${{ inputs.image_tag || github.sha }}
      health-url: http://127.0.0.1:3000/api/health
      sqlite-snapshot: |
          /opt/myapp/data/myapp.db
      # keep-snapshots: 5    # per database
      restore-snapshot: ${{ inputs.restore_db || false }}   # manual rollback only
```

- **Before the new tag starts**, each database is copied with SQLite's online backup API (`sqlite3 <db> ".backup …"`) while the running release keeps serving, to `<app-dir>/snapshots/<name>-<running tag>-<UTC>.sqlite` (the directory is mode 711, the file keeps the database's owner and mode). The copy must pass `pragma integrity_check`; a missing database, a failed copy or a failed check fails the deploy before anything changes. After a healthy release the newest `keep-snapshots` per database (default 5) are kept; a snapshot that cannot be removed is only a warning.
- **Automatic rollback** (the new tag never turns healthy): every snapshot is checked and copied next to its database first, then the service is stopped, each database is replaced by its copy with an atomic rename, and the previous tag starts on them. The restore is all or nothing: if any database cannot be restored, the ones already swapped are put back and the previous tag starts on the databases as the failed release left them, with an `::error::`. The database the failed release left behind stays next to it as `<db>.failed-<UTC>` (its `-wal`/`-shm`/`-journal` files are moved aside with it, so they cannot be replayed onto the snapshot). Writes the old release made between the snapshot and the switch are lost; the window is the image start-up time.
- **Manual rollback** (`restore-snapshot: true`, `tag` = the release to go back to): the newest snapshot taken while `tag` was running (the state just before the release after it) is restored the same way, after a fresh snapshot of the current database. **Every write made since that snapshot is discarded**; the replaced database is kept as `<db>.failed-<UTC>` for recovering them by hand. It fails before touching anything if `tag` has no snapshot (it is older than `keep-snapshots` releases, or ran before snapshots were enabled) or if `tag` is already running (a re-run of a finished rollback would discard the writes made since). Without `restore-snapshot` a manual rollback starts the older tag on the current database, as before.
- The host needs the `sqlite3` CLI (`apt-get install sqlite3`). It runs on the host rather than in a container because the app images do not ship it, and a helper image would add a registry pull to every deploy. The service named in `service` must be the only writer of the databases, because only it is stopped for a restore.
- The app's container can write to its data directory, so the deploy never works there as root: a database or `-wal`/`-shm`/`-journal` file that is a symlink is refused, and `sqlite3`, the copy and the renames run as the database file's owner (`setpriv`). Run the container as a non-root user: for a root-owned database the online snapshot still runs as root while the container is up.
- Snapshots are a rollback aid, not a backup: they live on the same disk. Keep the off-host backup.

### `static`

Atomic releases for static sites served from a directory (e.g. by Caddy's `file_server`):

1. checks that the build output has a non-empty `index.html`;
2. uploads it to `<sites-root>/_releases/<site>/<release>` with `rsync --checksum --link-dest`, so files unchanged since the live release become hard links;
3. points `<sites-root>/<site>` (a **relative** symlink, so it resolves inside a container that mounts `sites-root`) at the new release with an atomic rename — visitors never see a half-copied site;
4. with `health-url`, checks the live site and switches back to the previous release if it does not answer;
5. keeps the newest `keep` releases (default 5) and records `release.env`.

The first run turns the existing site directory into the `initial` release.

```yaml
- uses: Jubstaaa/deploy-actions/static@<sha>
  with:
      source-dir: out
      site: brief
      health-url: https://brief.example.com/
```

Rollback by hand: re-run the deploy for an older commit, or point the symlink at a kept release.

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
| `config-version` | `latest` | version or range of `@jubstaa/config` the alint ruleset comes from; the default follows the shared standard as it changes |
| `gitleaks` | `false` | scan the git history for committed secrets; also deepens the checkout, since it reads commits rather than the working tree |
| `scripts` | `''` | extra `package.json` script names, one per line, run after the standard ones — for checks only this project has |
| `env` | `''` | extra environment for the script steps, as `KEY=value` lines; placeholders and flags only, never secrets (workflow inputs are recorded in the run log) |

The job has `contents: read` only, checks out without persisting credentials, and uses its own concurrency group (cancelled on a newer push to the same pull request). Turning a step off is for a step that has nothing to check, never for a failing one: fix it or commit a baseline.

### `setup-alint`

Installs the pinned alint release (SHA-256 checked) and fetches the `@jubstaa/config` ruleset, whose path is the `config` output. `version`, `sha256` and `config-version` are inputs with the current pin as default, so a bump is one edit.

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
                  app-id: ${{ vars.APP_ID }}
                  private-key: ${{ secrets.APP_PRIVATE_KEY }}
```

The token is minted from the `jubstaa-release` GitHub App, narrowed to contents and pull requests, and lasts an hour. A pull request opened with `GITHUB_TOKEN` starts no workflows, so its required checks would never report; one opened with a personal access token works but never expires. `release-type` defaults to `node`. With `major-tag: 'true'` each release also moves `v1` (or `v2`) onto it through the Git refs API with the App token (no checkout, a lightweight tag, created on the first release), for an action people pin by its major. The outputs are `released`, `tag` and `major`, for a later job that publishes. The tag it creates starts any workflow that listens for tags, which `GITHUB_TOKEN` would not.

### `doctor` (reusable workflow)

Only the repository checks of the gate, for a project that has its own CI and wants no more than that:

```yaml
jobs: { doctor: { uses: Jubstaaa/deploy-actions/.github/workflows/doctor.yml@<sha> } }
```

The status check it reports is **`doctor / doctor`**. It runs [alint](https://alint.org) with the ruleset of [`@jubstaa/config`](https://github.com/Jubstaaa/configs) (`LICENSE`, the README standard, `package.json` fields, canonical script names, and no prose comments in YAML). The alint binary is downloaded from its release at a pinned version and checked against a pinned SHA-256, and the ruleset is installed outside the repository, because `npx` inside a repository that has `overrides` fails with `EOVERRIDE`. alint runs with `--untrusted`, so the repository cannot make it run anything. `config-version` (default `latest`, so a new rule reaches every repository without a pin bump) picks the version or range of `@jubstaa/config`.

### `pr-title` (reusable workflow)

Fails a pull request whose title is not a Conventional Commit, `type(scope): summary`:

```yaml
on: { pull_request: { types: [opened, edited, synchronize, reopened] } }
jobs: { title: { uses: Jubstaaa/deploy-actions/.github/workflows/pr-title.yml@<sha> } }
```

The status check it reports is **`title / title`**. These repositories squash-merge, so the title becomes the commit message, and release-please and a generated changelog read its type. A commit-msg hook would check every local commit that is then thrown away; the title is the one message that survives, it is checked by CI so it cannot be skipped, and it also covers pull requests opened from the web. The types are `feat`, `fix`, `perf`, `refactor`, `test`, `docs`, `style`, `build`, `ci`, `chore` and `revert`. List `edited` among the caller's event types, or fixing a title will not re-run the check.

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
| `ignore-platform-csp-violations` | `false` | ignore the CSP violations caused by the inline script Cloudflare JS Detections and the external Cloudflare Web Analytics beacon inject at the edge (see below) |
| `expected-statuses` | `''` | responses that are expected, one `status:path-suffix` per line, so their console error does not fail the run (see below) |
| `header-name` | `''` | name of a request header to send, with the `header-value` secret, for a host that lets a secret header past a bot challenge |

**`ignore-platform-csp-violations`.** A site behind Cloudflare with JS Detections on gets an inline script added at the edge (it contains `__CF$cv$params` and `challenge-platform`), which a strict `script-src 'self'` blocks, so every run reported a CSP violation the site's own code does not cause. With the input on, one inline `script-src` violation is ignored for each such script found in the page; Chromium names no source for a blocked inline script (the sample is empty without `report-sample`), so the match is made against the page's inline scripts instead. A second blocked inline script, or any other violation or console error, still fails the run. Cloudflare Web Analytics likewise injects an external script, `https://static.cloudflareinsights.com/beacon.min.js/<id>`, which a strict CSP blocks. The same input also ignores one `script-src-elem` violation for each script found in the page whose origin is exactly `https://static.cloudflareinsights.com` and whose path starts with `/beacon.min.js`; a blocked script from any other URL still fails. Turn it on only for hosts that Cloudflare fronts with JS Detections or Web Analytics.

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

- **Remote commands.** `ssh/run-remote.sh` is the one place that sends a script
  to the host: arguments are quoted with `%q` so none can inject shell syntax,
  variables named in `REMOTE_ENV` become the script's environment, and those in
  `REMOTE_SECRETS` (the registry token) travel on stdin, never in an argument, so
  they cannot be read out of `ps` on either side. `compose` sends its snapshot
  functions (`compose/lib/snapshots.sh`) and `remote-deploy.sh` as one stream, so
  a rollback restores the snapshot the same run took; its settings are named
  environment variables rather than eleven positional arguments. The database
  list is joined onto one line so `%q` never needs `$'…'` quoting, which a
  non-bash login shell would not parse.
- **Input checks.** `lib/validate.sh` holds the checks the actions share (names,
  whole numbers, booleans, digests); the host-side scripts repeat the ones that
  guard the host, since they run there on their own.
- **`cloudflare`, the version id.** `cloudflare/run-wrangler.sh` reads it from
  wrangler's output file (`WRANGLER_OUTPUT_FILE_PATH`, the `deploy` and
  `version-upload` entries) and only falls back to the log for a wrangler too old
  to write one. The command and config are passed as an argument array, so a
  config path with a space stays one argument.
- **`compose`, image cleanup.** It runs after the release is live and healthy,
  so a failure there only warns. `:latest` moves by digest when one is given, so
  a tag re-pushed in the meantime cannot become `:latest`.
- **`static`.** A new release is compared with the live one by content, not
  mtime — every build rewrites mtimes — so unchanged files become hard links
  instead of copies.
- **Releases.** The release pull request is opened with a token minted from a
  GitHub App rather than `GITHUB_TOKEN`: one opened with the built-in token
  starts no workflows, so its required checks would never report and the release
  would sit blocked behind the branch ruleset. The App's token lasts an hour,
  where a personal access token would live for ever.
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

`shellcheck` and `actionlint` lint every script and workflow; `bats test` runs the host-side scripts against fake `docker` and `ssh` CLIs, real `sqlite3` and a temporary sites root (Linux: the scripts use GNU coreutils). CI runs both on every pull request, and runs `quality-gate` against the minimal bun and npm projects in `test/fixtures/quality-gate/`.

## License

[MIT](LICENSE)
