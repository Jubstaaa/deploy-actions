# deploy-actions

Composite GitHub Actions and reusable workflows shared by my apps and sites, so every project is checked, released and deployed the same way and a fix lands in one place.

## Architecture

```mermaid
flowchart LR
    pr[Pull request] --> title[pr-title]
    pr --> gate[quality-gate or doctor]
    pr --> lh[lighthouse, playwright-smoke]
    pr --> img[image]
    main --> np[npm-publish]
    main[Push to main] --> rp[release-please]
    main --> ci[Repository CI]
    ci --> kd[kamal-deploy]
    ci --> cd[cloudflare-deploy]
    kd --> kamal[kamal]
    cd --> cf[cloudflare]
    kamal -->|ssh as deploy, one deploy per host| host[Droplet]
    cf --> workers[Cloudflare Workers]
    kd --> alert[deploy-alert]
    cd --> alert
```

Each folder is a composite action and `.github/workflows/` holds the reusable workflows. Inputs are documented in each `action.yml` and workflow file; this README covers what they are for and why they look the way they do.

- Containers and static sites on the droplet ship with `kamal`; everything that does not belong to the droplet ships to Cloudflare Workers with `cloudflare`.
- `lib/validate.sh` holds the input checks the actions share.
- Tokens that must start workflows (release pull requests, tags) are minted from the `jubstaa-release` GitHub App for an hour. `GITHUB_TOKEN` starts no workflows, and a personal token never expires.
- No comments in workflows or actions, by the same rule as the code: a comment cannot be run, so it rots silently. The reasons live here.

## Usage

Pin every action and workflow by commit SHA.

### Deploy and release after CI

A deploy or release of `main` is a job of the repository's own `ci.yml`, after `check`, so it runs once per push on the result CI already has: no second CI run through `workflow_call`, no polling for check runs and no `workflow_run` trigger (zizmor's `dangerous-triggers` audit reports it, and its run is not tied to the pushed commit's check). `kamal-deploy` and `cloudflare-deploy` take that result as `ci-result`; with `if: ${{ !cancelled() }}` a red `check` still reaches their alert job, which opens the issue:

```yaml
on:
  pull_request:
  push:
    branches: [main]

jobs:
  gate:
    uses: Jubstaaa/deploy-actions/.github/workflows/quality-gate.yml@<sha> # vX
  image:
    needs: gate
    if: ${{ github.event_name == 'pull_request' }}
    uses: Jubstaaa/deploy-actions/.github/workflows/image.yml@<sha> # vX
    with:
      image: ghcr.io/me/myapp
  check:
    if: always()
    needs: [gate, image]
    runs-on: ubuntu-latest
    steps:
      - uses: re-actors/alls-green@<sha>
        with:
          allowed-skips: ${{ github.event_name != 'pull_request' && 'image' || '' }}
          jobs: ${{ toJSON(needs) }}
  deploy:
    needs: check
    if: ${{ !cancelled() && github.event_name == 'push' }}
    uses: Jubstaaa/deploy-actions/.github/workflows/kamal-deploy.yml@<sha> # vX
    with:
      ci-result: ${{ needs.check.result }}
  release:
    needs: check
    if: ${{ !cancelled() && github.event_name == 'push' && needs.check.result == 'success' }}
    runs-on: ubuntu-latest
    steps:
      - uses: Jubstaaa/deploy-actions/release-please@<sha> # vX
```

Every job after `check` puts a status function in its `if:`. Without one GitHub adds `success()`, and a skip anywhere earlier in the chain skips the job: on a push the pull-request-only `image` job is skipped, so a bare `if: github.event_name == 'push'` skips `release` although `check` passed. `!cancelled()` lifts that, and `needs.<job>.result == 'success'` keeps the job behind its direct dependency. The same holds for a job after `deploy`.

Rollback is a separate `workflow_dispatch` workflow that calls the same deploy workflow with `version` (and `ci-result: skipped`), so it never waits for CI. A workflow on `push: tags` (`tauri-release`, `extension-release`) needs no CI job either: the `release` job above creates the tag only after `check` passed on that commit, and the tag ruleset keeps anyone else from pushing one.

### `quality-gate` (reusable workflow)

A `scope` job skips the gate where it would only repeat itself: on a release pull request (a `release-please--` branch of this repository, opened by a bot), and on a push whose squash commit has the same tree as the head of the pull request in its subject, `(#123)`. A merge of a pull request that was behind `main` has another tree, so the gate runs. A skipped run saves no Turbo cache.

The pull-request gate. The caller names the job `gate` and adds a `check` job that the branch ruleset requires:

```yaml
jobs:
  gate:
    uses: Jubstaaa/deploy-actions/.github/workflows/quality-gate.yml@<sha>
  check:
    if: always()
    needs: [gate]
    runs-on: ubuntu-latest
    steps:
      - uses: re-actors/alls-green@<sha>
        with:
          jobs: ${{ toJSON(needs) }}
```

Each step runs the project's own `package.json` script, so tool versions and configuration stay in the project: `format:check`, `lint`, `typecheck`, `test`, `knip`, `jscpd`, `depcruise`, `build`, any extra `scripts`, then `audit` last so a new advisory never hides fixable feedback. It also runs alint with the [`@jubstaa/config`](https://github.com/Jubstaaa/configs) ruleset, actionlint with shellcheck, hadolint on every Dockerfile, zizmor, a Trivy filesystem scan and, with `gitleaks: true`, a secret scan of every commit in the pull request.

- A step is turned off only when it has nothing to check, never because it fails.
- The gate uses its own concurrency group: a called workflow sharing its caller's group waits on or cancels its own caller.
- `audit` is the one vulnerability check that fails the gate: it reads the lockfile the project ships, and Renovate's security pull requests fix what it finds. Trivy scans once into a JSON report, printed as a table with `trivy convert`; it fails on secrets and misconfiguration only and reports vulnerabilities without failing, because a new advisory would otherwise fail every pull request in every repository at once, twice. Its database is cached with `actions/cache`, keyed by day, outside the checkout.
- `config-version` empty uses the `@jubstaa/config` the repository installed, so a new rule shows up in Renovate's bump pull request, never everywhere at once.
- hadolint uses the repository's `.hadolint.yaml` when there is one, otherwise `hadolint.yaml` of `@jubstaa/config`. An image that serves HTTP sets `hadolint-preset: http`, which reads `hadolint-http.yaml` instead and fails a Dockerfile without a `HEALTHCHECK` (DL3057), so the shared ignore list needs no per-repository copy.
- A repository without its own `@jubstaa/config` (and `doctor`) is checked against the version pinned in the gate and `setup-alint`, which Renovate bumps.

### `doctor` (reusable workflow)

The checks of the gate that need no `package.json`, for a project with its own CI or none at all. It reports `doctor / doctor`. alint and zizmor run by default (`alint: false`, `zizmor: false` turn them off); `actionlint` and `gitleaks` are opt-in. The tools come from the same `static-checks` action as the gate, so a repository without a `package.json` calls doctor instead of copying those steps:

```yaml
jobs:
  doctor:
    uses: Jubstaaa/deploy-actions/.github/workflows/doctor.yml@<sha> # vX
    with:
      actionlint: true
      gitleaks: true
```

alint is the author's prebuilt npm binary at a pinned version, run with `--untrusted`; the ruleset is installed outside the repository because `npx` fails with `EOVERRIDE` in a repository that has `overrides`.

### `pr-title` (reusable workflow)

Fails a pull request whose title is not a Conventional Commit. It reports `title / title`; the caller grants `pull-requests: read` and lists `edited` among its event types, or fixing a title does not re-run it. Squash merges make the title the commit message that release-please reads, and CI cannot be skipped the way a commit hook can.

### `lighthouse` (reusable workflow)

Lighthouse CI for a public site in one job: it installs and builds once, then runs the project's `lighthouse` script (`lhci autorun`) with `--collect.url` for every URL of `ci.collect.url` in `config` (`lighthouserc.json`); lhci audits them in turn and applies the config's assertions:

```yaml
jobs:
  lighthouse:
    uses: Jubstaaa/deploy-actions/.github/workflows/lighthouse.yml@<sha>
    with:
      working-directory: apps/web
      app-directory: apps/web
```

To audit the image that ships instead of building the site again, pass the tag `image.yml` pushed for the pull request as `image` with `build-script: ''` and a config whose URLs use `http://localhost:<image-port>` and that has no `startServerCommand`; the job starts the image on that port first.

With `build-script: ''` nothing is built and the config points at a deployed site, for a scheduled audit of production; route its failures to an issue with `deploy-alert`. `output-path` is no longer used and is accepted so existing callers keep working.

### `playwright-smoke`, `chrome-web-store`, `cloudflare`, `cloudflare-rollback`

Each has its own README: [playwright-smoke](playwright-smoke/README.md) opens every page at desktop and mobile sizes, against a local build or the pushed image on a pull request, or the deployed site after a deploy, [chrome-web-store](chrome-web-store/README.md) publishes an extension through Workload Identity Federation, and [cloudflare](cloudflare/README.md) deploys and rolls back Workers.

### `ssh`

Writes an SSH config entry with a pinned host key, so a spoofed host is refused and no third-party action handles the private key. Take `known-hosts` from a machine that already trusts the host (`ssh-keygen -F <host>`), not from `ssh-keyscan` in CI.

```yaml
- uses: Jubstaaa/deploy-actions/ssh@<sha>
  with:
    host: ${{ secrets.DO_HOST }}
    user: deploy
    key: ${{ secrets.KAMAL_SSH_KEY }}
    known-hosts: ${{ secrets.DO_KNOWN_HOSTS }}
```

### `host-lock`

Runs a script on a host while holding the host-wide deploy lock, `flock` on `/run/lock/kamal-deploy.lock`, the lock `kamal` takes on every host for the whole deploy. Apps that share a host then never pull, deploy, prune or reload at the same moment, across repositories, which neither a workflow `concurrency` group nor Kamal's per-app lock does. The script goes to `sh` on stdin. A host timer, such as an image prune or an env reload, wraps its command in `flock /run/lock/kamal-deploy.lock` itself.

```yaml
- uses: Jubstaaa/deploy-actions/ssh@<sha>
  with:
    host: ${{ secrets.DO_HOST }}
    user: deploy
    key: ${{ secrets.DEPLOY_SSH_KEY }}
    known-hosts: ${{ secrets.DO_KNOWN_HOSTS }}
- uses: Jubstaaa/deploy-actions/host-lock@<sha>
  with:
    run: |
      cd /opt/alloy
      docker compose up -d --remove-orphans
```

### `image-tag` and `kamal`

Build once, deploy what was tested. Most apps call them through [`kamal-deploy`](#kamal-deploy-reusable-workflow). `image-tag` names the image by the content of the files it is built from: `git ls-files -s` over `deploy-paths` (the shared list in `lib/deploy-paths`, the same `kamal` uses), hashed with `git hash-object`. A change outside them, such as a README, a workflow or a Renovate config, keeps the tag, so the pull request and main reuse the image already built instead of building again. The pull request builds that tag with `docker/build-push-action`, pushes it under the content tag and under `tree-<tree>`, the tree of the commit it built, scans the pushed digest with `image-scan` and attests that digest with `actions/attest-build-provenance`, so the bytes scanned are the bytes that ship. The build gets `RELEASE_ID=<tag>` as a build argument, the same on the pull request and on main, for an app that shows its version; a commit SHA baked into the image would make the pull request's image unusable on main. On main `image-tag` looks up `tree-<tree>` first and then the content tag, because another pull request with the same deploy paths but a different tree, such as a Renovate update of `lefthook.yml`, re-pushes the content tag with a build main cannot trust; it trusts an image only if its provenance attestation verifies for this repository on a GitHub-hosted runner and the attested commit either has exactly this tree, which a squash merge of an up-to-date branch has, or is an ancestor of this commit (GitHub's compare API) with no change under `deploy-paths` since (`git diff`). That commit comes from GitHub's OIDC token, not from the workflow. A pull request that changes only `.github`, such as an action update, therefore cannot sign an image main trusts: its commit has another tree and is not an ancestor of main. The signer must be a workflow of the repository or this repository's `image.yml` or `kamal-deploy.yml`, which build for their callers. The tag alone proves nothing: any workflow that can push to the registry could push it. With `promote-to: ${{ github.sha }}` the verified digest gets the main commit's SHA as its tag, a name no pull request can know in advance, and that tag is what Kamal deploys. Main builds, scans and pushes the content tag, the tree tag and the SHA tag itself when nothing verified exists, for example after merging a branch that was behind, or in a private repository without attestations. Images need the label `service=<kamal service>`, which Kamal checks.

```yaml
- id: image
  uses: Jubstaaa/deploy-actions/image-tag@<sha>
  with:
    image: ghcr.io/me/myapp
    promote-to: ${{ github.event_name == 'push' && github.sha || '' }}
  env:
    GH_TOKEN: ${{ github.token }}
```

The pull-request job needs `packages: write`, `id-token: write` and `attestations: write`; the main job `packages: write` and `attestations: read`.

Pull-request runs can write to the image's package, so any tag there, an old main SHA included, could be re-pushed by a hostile step. The deploy job therefore checks out the commit it deploys, refuses a rollback commit that is not on main, and runs `image-tag` with `tag: <that SHA>`: the image must be attested from a commit with that commit's tree, or from an ancestor with the same deploy paths, and `kamal` gets the verified digest.

A private repository of a personal account has no attestations: GitHub offers them for public repositories, and for private ones only on Enterprise Cloud. There `image` and `kamal-deploy` attest nothing and `image-tag` trusts an image by its tag, so anyone who can write to the package can choose what is deployed. The deploy still pins the digest it looked up. A workflow with its own `actions/attest-build-provenance` step adds `if: ${{ !github.event.repository.private }}` to it.

`kamal` deploys a verified tag with the official Kamal image (`kamal deploy --skip-push --version <tag>`), pinned by digest. The repository keeps `config/deploy.yml` and `.kamal/secrets` (`KAMAL_REGISTRY_PASSWORD=$KAMAL_REGISTRY_PASSWORD`). The `ssh` action runs first and pins the host key; `deploy.yml` lists its alias under `servers` with `ssh: {user: deploy, config: true}`, because Kamal otherwise connects as root. Kamal runs as the runner's user, so OpenSSH accepts the mounted config.

Deploys of one app are serialized but not ordered, so a commit that arrives after a newer one would replace it. `kamal` asks the GitHub compare API whether `version` is behind the commit the hosts run and skips it if so; `allow-older: true` deploys it anyway, which `kamal-deploy` sets for a rollback (`version`).

Kamal pulls by tag and cannot pin a digest, so the action brings its own `pre-deploy` hook. Kamal runs it after every host has pulled the image and before anything boots; it fails the deploy unless each host's image is the digest `image-tag` verified. A tag re-pushed between the check and the pull therefore never runs. `deploy.yml` must use the action's hooks; the action refuses a config without that line:

```yaml
hooks_path: <%= ENV.fetch("KAMAL_HOOKS_PATH", ".kamal/hooks") %>
```

```yaml
- id: verified
  uses: Jubstaaa/deploy-actions/image-tag@<sha>
  with:
    image: ghcr.io/me/myapp
    tag: ${{ github.sha }}
  env:
    GH_TOKEN: ${{ github.token }}
- uses: Jubstaaa/deploy-actions/kamal@<sha>
  with:
    version: ${{ github.sha }}
    image: ghcr.io/me/myapp
    image-digest: ${{ steps.verified.outputs.digest }}
    registry-password: ${{ secrets.GITHUB_TOKEN }}
```

One deploy runs on a host at a time, across all apps. Kamal's own lock (`kamal lock`) is a directory per service, so two apps on one droplet deploy, pull and prune at the same moment, which is how releases failed with containerd `failed to Lchown`. The action therefore takes `flock` on `/run/lock/kamal-deploy.lock` on every host of the config, held by an ssh session from before the pull until the release, its snapshots and Kamal's prune are done, and waits up to `host-lock-timeout` seconds (600) for it. `/run/lock` is writable by every user; the lock goes when the session ends, so a cancelled job never leaves it behind. Raise the deploy job's `timeout-minutes` above the wait.

Nothing is deployed when it would change nothing. Kamal itself boots a second container when the version it is given already runs, so the action asks `kamal app version` first and stops with "Already deployed" when every host runs `version`. When the hosts run an earlier commit, it fetches that commit and stops as well when `git diff` finds no change under `deploy-paths`: git pathspecs of what the image is built from, by default (`lib/deploy-paths`) everything except `.github`, Markdown files at the root, `docs`, `.devcontainer`, `compose.yaml`, `lefthook.yml` and `renovate.json`. A workflow, Renovate or changelog change then deploys nothing. The paths are listed in `lib/deploy-paths`, not read from `.dockerignore`, because the `.dockerignore` files of the apps do not exclude these consistently and parsing their syntax would be hand-written; Markdown below the root is kept because apps ship it (a skill file, MDX posts). `restore-snapshot` always deploys, and `deploy-paths: .` deploys every new version. The `deployed` output says which happened, and the Cloudflare purge runs only after a release.

Before the deploy the action pulls the image onto the hosts (`kamal build pull`, three attempts), and a failed pull changes nothing. Kamal starts the new container next to the old one and moves kamal-proxy to it once its health check passes; a container that never becomes healthy is removed and the old one keeps serving. To roll back, deploy an older tag. On the droplet, kamal-proxy listens on `127.0.0.1:3100` behind Caddy, so every app's `proxy.run` is the same (`bind_ips: [127.0.0.1]`, `http_port: 3100`, `https_port: 3143`, `ssl: false`, `forward_headers: true`). App secrets stay on the host: the app mounts the `.env` infisical-agent renders read-only (`volumes: /opt/<app>/.env:/run/secrets/app.env:ro`) and loads it at start, so the `deploy` user and CI never read it, and the host's `env-reload` restarts the app when a value changes.

An app that writes SQLite passes `sqlite-dbs` (host paths). Kamal's own failure handling keeps the old container serving after the new one failed its health check, which is wrong once the new version may have migrated the databases. So before `kamal deploy` the action snapshots them on the host under the running version (`sudo -n /usr/local/bin/app-snapshot` from [infra](https://github.com/Jubstaaa/infra)), and prunes to `keep-snapshots` after a healthy release. When the release fails after its container was created it stops every container of the app, restores that snapshot and runs `kamal rollback` to the previous version without hooks, so the old version never runs on a migrated schema; a release that failed before its container existed, or a failed first Kamal release, leaves the app and the databases alone. `restore-snapshot: true` with an older `version` stops the app, restores the newest snapshot taken while that version ran, and deploys it. Snapshots need exactly one host.

A site whose HTML Cloudflare caches at the edge until the next release passes `cloudflare-zone-id`, `cloudflare-purge-hosts` (space-separated) and `cloudflare-purge-token` (Cache Purge on that zone, kept in the deploy environment). After a healthy release the action purges only those hostnames (`{"hosts": [...]}`, which the Free plan allows), so the new pages are served at once and other sites of the zone keep their cache. Purging needs all three inputs and the action refuses a partial set before deploying, so a renamed secret cannot turn the purge off silently; without a zone and hosts nothing is purged, even when a token is present, as it is for every app that reads it from a shared Infisical project. A failed purge fails the job after the release is live: re-run it. The token reaches curl on stdin, never as an argument. A third-party purge action was not used because the maintained one passes the token on its command line.

```yaml
- uses: Jubstaaa/deploy-actions/kamal@<sha>
  with:
    version: ${{ github.sha }}
    image: ghcr.io/me/mysite
    image-digest: ${{ steps.verified.outputs.digest }}
    registry-password: ${{ secrets.GITHUB_TOKEN }}
    cloudflare-zone-id: <zone id>
    cloudflare-purge-hosts: site.example.com
    cloudflare-purge-token: ${{ secrets.CLOUDFLARE_PURGE_TOKEN }}
```

The `deploy` user is in the docker group, which is root on the host in practice, so a leaked key is a root shell. Keep the key in an environment restricted to `main`.

### `image-scan`

Scans a built image with Trivy before it is pushed and reports fixable HIGH or CRITICAL findings in the log, as a warning and in the job summary, without failing. Only an image scan sees the base image's OS packages, where most container CVEs live; but the release in production has the same base image, so blocking the next one protects nothing and would stop a fix from shipping. Renovate's base-image digest updates are what fix them.

```yaml
- uses: Jubstaaa/deploy-actions/image-scan@<sha>
  with:
    image: ghcr.io/me/myapp:candidate
```

### `image` (reusable workflow)

The pull-request image job: builds the Dockerfile and, with `push: true`, pushes it under the content tag of its deploy paths and under `tree-<tree>`, scans the pushed digest with [`image-scan`](#image-scan) and attests it, so [`kamal-deploy`](#kamal-deploy-reusable-workflow) on main deploys this build (see [`image-tag`](#image-tag-and-kamal)). Content that already has a verified image is not built again, so a docs-only pull request builds nothing. The layer cache lives in the registry in two tags: a push to the default branch or of a tag, and `kamal-deploy` on the default branch, read and write `<image>:buildcache-main` only; pull requests read it and `<image>:buildcache-pr` and write `<image>:buildcache-pr`. A pull request, a Renovate branch included, therefore never puts layers into a build of main. Pull requests from forks build and scan without pushing. Keep the caller's job name `image` and list it in `check`.

```yaml
jobs:
  image:
    needs: gate
    if: ${{ github.event_name == 'pull_request' }}
    permissions:
      contents: read
      packages: write
      id-token: write
      attestations: write
    uses: Jubstaaa/deploy-actions/.github/workflows/image.yml@<sha>
    with:
      image: ghcr.io/me/myapp
      push: true
```

| Input | Default | Purpose |
| --- | --- | --- |
| `image` | required | Image name without tag; without `push`, only the local name of the scanned build. |
| `file` | `Dockerfile` | Dockerfile relative to the root, which is the build context. |
| `build-args` | `''` | `KEY=value` lines. With `push` they must equal the `build-args` of `kamal-deploy`, because main deploys this build; use the passed `RELEASE_ID`, never the commit SHA. Never secrets. |
| `infisical-identity-id`, `infisical-project-slug`, `infisical-secret-path` | `''`, `''`, `/` | Read public build-time values from Infisical, see below. Must match `kamal-deploy`. |
| `deploy-paths` | `''` | Pathspecs of what the image is built from; empty uses `lib/deploy-paths`. Must match `kamal-deploy`. |
| `push` | `false` | Push and attest. Needs `packages: write`, `id-token: write` and `attestations: write`; scan only needs `contents: read`. |
| `platforms` | `''` | Comma-separated target platforms, for example `linux/amd64,linux/arm64`; empty builds for the runner. A verified build of the same deploy paths is reused, so every push of the image uses the same platforms. Without `push` every platform is built and the runner's one is loaded and scanned. |
| `tags` | `''` | Extra tags in [`docker/metadata-action`](https://github.com/docker/metadata-action) `tags` syntax, added next to the content tag together with its OCI labels; `latest` follows its `latest=auto` flavor. A reused build is tagged too. |

The optional secret `BUILD_SECRETS` holds BuildKit build secrets as `id=value` lines. A Dockerfile reads one with `RUN --mount=type=secret,id=SENTRY_AUTH_TOKEN,env=SENTRY_AUTH_TOKEN bun run build`; it never reaches a layer, the build arguments or the log. Pull requests from forks get no secrets, so the build must also pass without them.

Public build-time values, such as `NEXT_PUBLIC_*` IDs, can come from Infisical instead of the workflow. `infisical-identity-id` names a machine identity with OIDC auth and `infisical-project-slug` the project (EU cloud) whose `prod` values at `infisical-secret-path` it reads; [`Infisical/secrets-action`](https://github.com/Infisical/secrets-action) puts them in the environment of the build, and a `build-args` line that is only a name takes its value from there:

```yaml
      infisical-identity-id: 00000000-0000-0000-0000-000000000000
      infisical-project-slug: myapp-build
      build-args: |
        NEXT_PUBLIC_GA_ID
```

Build arguments stay in the image history, so the project holds no secrets. Bind the identity to the subjects `repo:me/myapp:pull_request` and `repo:me/myapp:ref:refs/heads/main`. `image` reads the values only with `push: true`, and never for a pull request from a fork. A changed value reaches the site with the next build, because the content tag does not include it. One project can hold the public values of every repository, a folder each, read by one identity bound to the claim `repository_owner_id`; every repository of the account can then read all of it, which is fine for public values only. `cloudflare-deploy` and `tauri-release` take the same three inputs when the calling job grants `id-token: write`; the values are in the environment of the build.

A public multi-arch release on a version tag, pushed with semver tags and `latest`:

```yaml
on:
  push:
    tags: ['v*']

jobs:
  image:
    permissions:
      contents: read
      packages: write
      id-token: write
      attestations: write
    uses: Jubstaaa/deploy-actions/.github/workflows/image.yml@<sha> # vX
    with:
      image: ghcr.io/me/myapp
      push: true
      platforms: linux/amd64,linux/arm64
      tags: |
        type=semver,pattern={{version}}
        type=semver,pattern={{major}}.{{minor}}
        type=semver,pattern={{major}}
    secrets:
      BUILD_SECRETS: |
        SENTRY_AUTH_TOKEN=${{ secrets.SENTRY_AUTH_TOKEN }}
```

The output `tag` is the content tag; pass it to `lighthouse` or `playwright-smoke` as `image` to check the build that ships. The workflow declares no permissions, so a scan-only caller grants `contents: read` and nothing more. An image that must be started and smoke-tested before it is pushed keeps its own job with `image-tag`, `image-scan` and `actions/attest-build-provenance`.

### `ghcr-cleanup` (reusable workflow)

Deletes old untagged versions of the repository's GHCR container package with [`snok/container-retention-policy`](https://github.com/snok/container-retention-policy). Image builds and rewritten `buildcache-*` tags leave untagged versions behind. Only versions without a tag that were last updated longer than `cut-off` (`1w`) ago are candidates, so a version that has a tag is never deleted, even when an untagged multi-arch index lists it. Platform images and attestations listed in a tagged index are kept; when a tagged manifest cannot be read, nothing is deleted. An old untagged index is deleted without its tagged images, which stay pullable by their tag but lose the attestations only that index listed. `package` defaults to the repository name, and `dry-run: true` only logs. `account: user` limits the workflow to packages of a personal account. The package must give the calling repository the Admin role under Manage Actions access.

```yaml
on:
  schedule:
    - cron: '17 3 * * 1'
  workflow_dispatch:
permissions: {}
jobs:
  cleanup:
    permissions:
      packages: write
    uses: Jubstaaa/deploy-actions/.github/workflows/ghcr-cleanup.yml@<sha>
```

### `npm-publish` (reusable workflow)

Publishes a package with npm trusted publishing and provenance, in two jobs: `pack` checks out the tag, refuses a tag that is not on main or whose version differs from `package.json` (and from every `version-files` manifest), installs, runs `scripts` and packs; `publish`, the only job with `id-token: write`, runs no project code. It asserts the tarball's version, skips a version already on npm, so a re-run is safe, and runs `npm publish <tarball> --provenance` with npm 11.5.1 or newer from `.node-version`. npm checks the trusted publisher against the calling workflow's file name and environment, so keep the caller's file and `environment` as the npm settings name them, and grant `id-token: write` on the calling job too.

```yaml
on:
  push:
    tags: ['v*']

jobs:
  npm:
    permissions:
      contents: read
      id-token: write
    uses: Jubstaaa/deploy-actions/.github/workflows/npm-publish.yml@<sha>
    with:
      tag: ${{ github.ref_name }}
      environment: release
      scripts: |
        build
```

| Input | Default | Purpose |
| --- | --- | --- |
| `tag` | `''` | Release tag, `v1.2.3`, or `my-package-v1.2.3` from a release-please component. Required unless `dry-run`. |
| `runtime` | `bun` | `bun` or `node`, as in `quality-gate`. |
| `working-directory` | `.` | Directory with `package.json`, the lockfile and `.node-version`. |
| `scripts` | `''` | Package scripts run before `npm pack`, one per line. `npm pack` runs `prepack`; `prepublishOnly` never runs, so a build kept there goes here. |
| `version-files` | `''` | JSON manifests whose `version` must equal the package version. |
| `environment` | `''` | Environment of the `publish` job; empty runs it without one. |
| `dry-run` | `false` | Pack and run `npm publish --dry-run`. |

The output `published` is `true` only when this run published. The packed file list is in the job summary.

### `deploy-alert`

Keeps one issue per `title` and `label` in step with a workflow on `main`: a failed run opens it or comments on the one already open, and the next successful run closes it with a link to its run, so no stale alert stays open. Cancelled and skipped runs change nothing, and only issues the workflow token opened are touched. The defaults, "Production deploy failed" and `deploy-failure`, are what `kamal-deploy` and `cloudflare-deploy` use. The same action watches CI on `main` and scheduled workflows, as the last job of that workflow:

```yaml
alert:
    needs: [gate, check]
    if: ${{ always() && github.ref == 'refs/heads/main' && github.event_name != 'pull_request' }}
    runs-on: ubuntu-latest
    timeout-minutes: 5
    permissions:
        issues: write
    steps:
        - uses: Jubstaaa/deploy-actions/deploy-alert@<sha> # vX
          with:
              result: ${{ contains(needs.*.result, 'failure') && 'failure' || 'success' }}
              title: ${{ github.workflow }} failed on main
              label: ci-failure
              message: Main is red; the next deploy will not ship until it is fixed.
```

`result` is `failure` when any needed job failed. A scheduled workflow, such as a Lighthouse audit of production, uses its own title and label the same way.

### `kamal-deploy` (reusable workflow)

The whole Kamal deploy of one app on `main`, after the repository's CI passed for the same commit: image, deploy and alert. The `image` job looks the image up by its content tag with `image-tag` and promotes the verified pull-request image to the commit's SHA; when none exists, it builds it with `build-args`, scans it with `image-scan`, pushes it and attests it. The `deploy` job runs in the environment, checks the commit is on `main`, verifies the image again, sets up `ssh` and runs `kamal` (host lock, "Already deployed" check, SQLite snapshots, Cloudflare purge). The `alert` job runs `deploy-alert`, which also opens the issue when the repository's CI failed. Rollback is a manual run with `version`, which skips CI and the build.

In `ci.yml`, next to `gate` and `check` (see [Deploy and release after CI](#deploy-and-release-after-ci)):

```yaml
  deploy:
    needs: check
    if: ${{ !cancelled() && github.event_name == 'push' }}
    uses: Jubstaaa/deploy-actions/.github/workflows/kamal-deploy.yml@<sha> # vX
    permissions:
      contents: read
      packages: write
      id-token: write
      attestations: write
      issues: write
    with:
      image: ghcr.io/me/myapp
      url: https://myapp.example.com
      ci-result: ${{ needs.check.result }}
      sqlite-dbs: /opt/myapp/data/myapp.db
    secrets:
      DO_HOST: ${{ secrets.DO_HOST }}
      DO_KNOWN_HOSTS: ${{ secrets.DO_KNOWN_HOSTS }}
      KAMAL_SSH_KEY: ${{ secrets.KAMAL_SSH_KEY }}
```

Rollback, in `rollback.yml`:

```yaml
on:
  workflow_dispatch:
    inputs:
      version:
        description: 'Full SHA of an earlier commit on main.'
        type: string
        required: true
      restore-snapshot:
        description: 'Rollback across a migration: also put back the database snapshot taken while version ran.'
        type: boolean
        default: false

permissions:
  contents: read

jobs:
  deploy:
    uses: Jubstaaa/deploy-actions/.github/workflows/kamal-deploy.yml@<sha> # vX
    permissions:
      contents: read
      packages: write
      id-token: write
      attestations: write
      issues: write
    with:
      image: ghcr.io/me/myapp
      url: https://myapp.example.com
      ci-result: skipped
      version: ${{ inputs.version }}
      restore-snapshot: ${{ inputs.restore-snapshot }}
      sqlite-dbs: /opt/myapp/data/myapp.db
    secrets:
      DO_HOST: ${{ secrets.DO_HOST }}
      DO_KNOWN_HOSTS: ${{ secrets.DO_KNOWN_HOSTS }}
      KAMAL_SSH_KEY: ${{ secrets.KAMAL_SSH_KEY }}
```

- The secrets live in the environment (`environment`, default `Production`). GitHub hands an environment secret to a called workflow only under its own name, so they are called `DO_HOST`, `DO_KNOWN_HOSTS`, `KAMAL_SSH_KEY` and, with `cloudflare-zone-id` and `cloudflare-purge-hosts`, `CLOUDFLARE_PURGE_TOKEN`.
- Values that several apps on one host share can live once in Infisical instead of in every repository: `infisical-deploy-identity-id` names a machine identity with OIDC auth and `infisical-deploy-project-slug` the project (EU cloud) whose `prod` values at `/` the deploy job reads, named `DO_HOST`, `DO_KNOWN_HOSTS` and `CLOUDFLARE_PURGE_TOKEN`. A value found there wins over the secret of the same name, which the caller then no longer passes. Bind the identity to the environment, subject `repo:me/myapp:environment:Production`, so only the branches that environment allows can read them. `KAMAL_SSH_KEY` stays a secret of each repository: with a key per app, one can be revoked alone.
- `BUILD_SECRETS` hands BuildKit build secrets to the image built on `main`, as in [`image`](#image-reusable-workflow); pass the same lines to both.
- `infisical-identity-id` and `infisical-project-slug` read public build-time values from Infisical for that build, as in [`image`](#image-reusable-workflow).
- The repository's `ci.yml` builds its image on pull requests; on `main` the `image` job builds when the pull request's image cannot be reused, for example after merging a branch that was behind.
- A Dockerfile other than `Dockerfile` at the root is named with `file` (the build context stays the root), for example `file: remote/Dockerfile`. A `<file>.dockerignore` next to it is honoured, as BuildKit does.
- The `image` job runs no app-specific test of the image it builds on `main`. A repository whose pull-request image job starts the container and smoke-tests it (`docker run`, then Hurl or a script) keeps that test in front of every deploy by running the same job on `main` too: `if: github.event_name == 'pull_request' || github.ref == 'refs/heads/main'`, pushing when the event is a push or a same-repository pull request. On `main` that job finds the pull request's image by its content tag and does nothing, or builds, tests, pushes and attests that tag itself; the `image` job then finds that image and only promotes it, and a failed test fails `ci` and so stops the deploy.
- Checks after the deploy, such as warming a cache, are a job of the caller that `needs: deploy`, runs `if: ${{ !cancelled() && needs.deploy.result == 'success' }}` and reads the `deployed` output.
- An app that deploys several images with a migration step in between, or that rebuilds on every deploy, keeps its own workflow on the `image-tag`, `ssh` and `kamal` actions.

### `cloudflare-deploy` (reusable workflow)

Builds a site and deploys it to Cloudflare Workers on `main`, in an environment, only after the repository's CI passed for the same commit, then runs `deploy-alert`:

A job of `ci.yml` after `check`:

```yaml
  deploy:
    needs: check
    if: ${{ !cancelled() && github.event_name == 'push' }}
    uses: Jubstaaa/deploy-actions/.github/workflows/cloudflare-deploy.yml@<sha> # vX
    permissions:
      contents: read
      issues: write
    with:
      ci-result: ${{ needs.check.result }}
      url: https://mysite.example.com
      node-version-file: .node-version
      check-script: verify:export
    secrets:
      CLOUDFLARE_API_TOKEN: ${{ secrets.CLOUDFLARE_API_TOKEN }}
      CLOUDFLARE_ACCOUNT_ID: ${{ secrets.CLOUDFLARE_ACCOUNT_ID }}
```

`env` passes build-time `KEY=value` lines such as `VITE_SENTRY_DSN=${{ vars.VITE_SENTRY_DSN }}`; they are recorded in the run log, so secrets go in the optional `BUILD_SECRETS` secret instead (`KEY=value` lines, as for `image`), which only the build script receives, each value masked, for example `SENTRY_AUTH_TOKEN=${{ secrets.SENTRY_AUTH_TOKEN }}` for a source map upload. `extra-config` `extra-config` deploys a second Worker after the site. `dry-run: true` builds and bundles with `wrangler deploy --dry-run` without secrets, environment or upload, which this repository's CI runs against a fixture Worker. Roll back with `cloudflare-rollback`.

### `tauri-release` (reusable workflow)

Builds a Tauri app on the tag release-please pushes and publishes the draft release it opened: `tauri-apps/tauri-action` builds the bundles with the updater key, uploads them and `latest.json` (`includeUpdaterJson`) to the draft, `after-build` runs the app's own check or extra upload, and the release is published with the app's name and, with `notes-file`, the install notes above the changes. `actions-rust-lang/setup-rust-toolchain` installs the Rust toolchain pinned in `rust-toolchain.toml` at the repository root (the build fails without one), Bun comes from `package.json` and Node from `.node-version`. Like the other release, publish and deploy workflows, it restores no cache, so a cache written by another workflow cannot reach what ships. Call it on the tag; the tag exists only after `check` passed on its commit (see [Deploy and release after CI](#deploy-and-release-after-ci)):

```yaml
on:
  push:
    tags: ['v*']
permissions: {}
jobs:
  release:
    permissions:
      contents: write
    uses: Jubstaaa/deploy-actions/.github/workflows/tauri-release.yml@<sha>
    with:
      app-name: IconState
      environment: release
      runs-on: macos-26
      args: --bundles app,dmg
      notes-file: .github/release-notes.md
      after-build: ./scripts/verify-bundle.sh
      env: |
        SENTRY_DSN=${{ vars.SENTRY_DSN }}
    secrets:
      TAURI_SIGNING_PRIVATE_KEY: ${{ secrets.TAURI_SIGNING_PRIVATE_KEY }}
      TAURI_SIGNING_PRIVATE_KEY_PASSWORD: ${{ secrets.TAURI_SIGNING_PRIVATE_KEY_PASSWORD }}
```

`environment` runs the release job in a GitHub environment, such as `release` restricted to `v*` tags, so only a release tag reads the signing key kept there. The caller still passes the secrets by name: GitHub hands an environment secret to a called workflow only when the caller names it, and resolves it to the environment's value in the job that sets `environment`, so the key needs no repository-level copy. Empty runs the job without one. The job fails before the build when `TAURI_SIGNING_PRIVATE_KEY` is empty, for example when the caller sets no `environment` and the key exists only in one, so a release never ships unsigned updater artifacts.

### `extension-release` (reusable workflow)

Ships a browser extension from the tag release-please pushes: checks that the tag is the `package.json` version, builds, zips `output-directory` as `<name>-<tag>.zip`, attaches it to the release and, with `publish` (the default), uploads it to the Chrome Web Store with [`chrome-web-store`](chrome-web-store/README.md):

```yaml
on:
  push:
    tags: ['v*']
permissions: {}
jobs:
  release:
    permissions:
      contents: write
      id-token: write
    uses: Jubstaaa/deploy-actions/.github/workflows/extension-release.yml@<sha>
    with:
      name: font-mapper
      extension-id: ${{ vars.CWS_EXTENSION_ID }}
      publisher-id: ${{ vars.CWS_PUBLISHER_ID }}
      workload-identity-provider: ${{ vars.GCP_WORKLOAD_IDENTITY_PROVIDER }}
      service-account: ${{ vars.GCP_SERVICE_ACCOUNT }}
```

### `release-please`

Opens and merges the release pull request from the conventional commits on `main`, with an App token:

```yaml
- uses: Jubstaaa/deploy-actions/release-please@<sha>
  with:
    client-id: ${{ vars.APP_CLIENT_ID }}
    private-key: ${{ secrets.APP_PRIVATE_KEY }}
```

It runs as the last job of CI on `main`, after `check`, so a red main cannot release. A committed `release-please-config.json` switches it to manifest mode, so the caller workflow stays the same everywhere. `major-tag: 'true'` also moves `v1` or `v2` for an action pinned by its major. Outputs: `released`, `tag`, `major`, and `outputs`, every release-please output as JSON for a manifest with several packages (`fromJSON(steps.x.outputs.outputs)['packages/y--tag_name']`).

The token also has `workflows: write`. GitHub refuses to let an App create a tag on a commit whose workflow files differ from `main`'s without it ("Resource not accessible by integration"). That happens whenever a release is cut after main has moved on, for example when the run of the release merge was cancelled and the next push catches up.

### `eas-build`

Starts an [EAS Build](https://docs.expo.dev/build/introduction/) of an Expo app with `--no-wait` and, unless `auto-submit: 'false'`, submits it when it finishes (TestFlight for iOS). Signing and the App Store Connect API key stay in EAS, set once with `eas credentials`; the workflow only needs an `EXPO_TOKEN` secret. Run it from a workflow on `release: published`, after checkout and dependency install:

```yaml
- uses: Jubstaaa/deploy-actions/eas-build@<sha> # vX
  with:
      expo-token: ${{ secrets.EXPO_TOKEN }}
      working-directory: apps/mobile
```

### `setup-alint`, `setup-hurl`, `setup-runtime`, `run-script`, `static-checks`

Building blocks of the workflows above: `setup-alint` installs the pinned alint binary with `npm pack`, which checks the registry's integrity hash, and fetches the ruleset; `static-checks` runs actionlint, zizmor and gitleaks for `quality-gate` and `doctor`; `setup-hurl` installs [Hurl](https://hurl.dev) from the runner's Ubuntu archive, for HTTP smoke tests of an image started in the same job (status, body and header assertions in a `.hurl` file); `setup-runtime` sets up `bun` or `node`, installs from the lockfile and outputs `run` and `exec` (`cache: false` turns the package manager cache off, as the release, publish and deploy workflows do); `run-script` runs one `package.json` script with extra `KEY=value` environment: `env` for placeholders and flags, which the log records, `secret-env` for values from secrets, which it masks.

## Development

`shellcheck` and `actionlint` lint every script and workflow; `bats test` runs the `kamal`, `host-lock`, `image-tag`, `eas-build`, `release-please` and `deploy-alert` scripts against fake `docker`, `ssh`, `curl` and `gh`, and real `sqlite3` (Linux, GNU coreutils). CI also runs `quality-gate` against the bun and npm fixtures in `test/fixtures/quality-gate/` and `lighthouse` against the static site in `test/fixtures/lighthouse/site`.

## License

[MIT](LICENSE)
