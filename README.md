# deploy-actions

Composite GitHub Actions and reusable workflows shared by my apps and sites, so every project is checked, released and deployed the same way and a fix lands in one place.

## Architecture

```mermaid
flowchart LR
    pr[Pull request] --> title[pr-title]
    pr --> gate[quality-gate or doctor]
    pr --> lh[lighthouse, playwright-visual]
    main[Push to main] --> rp[release-please]
    main --> deploy[Deploy job]
    deploy --> compose[compose]
    deploy --> kamal[kamal]
    deploy --> static[static]
    deploy --> cf[cloudflare]
    compose & static -->|forced command over ssh| host[Droplet, webgooh-stacks]
    kamal -->|ssh as deploy, Docker| host
    cf --> workers[Cloudflare Workers]
    deploy --> smoke[playwright-smoke]
    sync[sync/] -->|files-sync-action| repos[Every repository]
```

Each folder is a composite action and `.github/workflows/` holds the reusable workflows. Inputs are documented in each `action.yml` and workflow file; this README covers what they are for and why they look the way they do.

- Forced commands: `compose` and `static` never send a script to the host. Each deploy key is bound to one app or site by a forced command on the host ([webgooh-stacks](https://github.com/Jubstaaa/webgooh-stacks)), and the actions send a few validated words, so a leaked key is not a shell. A registry token travels on stdin, never in an argument visible in `ps`.
- `lib/validate.sh` holds the input checks the actions share; the host repeats the ones that guard it, since it cannot trust the caller.
- Tokens that must start workflows (release pull requests, tags, sync pull requests) are minted from the `jubstaa-release` GitHub App for an hour. `GITHUB_TOKEN` starts no workflows, and a personal token never expires.
- No comments in workflows or actions, by the same rule as the code: a comment cannot be run, so it rots silently. The reasons live here.

## Usage

Pin every action and workflow by commit SHA.

### `quality-gate` (reusable workflow)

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
- Trivy runs with `ignore-unfixed`, since a finding with no fix would block every pull request with nothing to act on; `audit` still reports it. Its database is cached outside the checkout.
- `config-version` empty uses the `@jubstaa/config` the repository installed, so a new rule shows up in Renovate's bump pull request, never everywhere at once.

### `doctor` (reusable workflow)

Only the repository checks of the gate (alint), for a project with its own CI. It reports `doctor / doctor`. alint is the author's prebuilt binary at a pinned version and SHA-256, run with `--untrusted`; the ruleset is installed outside the repository because `npx` fails with `EOVERRIDE` in a repository that has `overrides`.

### `pr-title` (reusable workflow)

Fails a pull request whose title is not a Conventional Commit. It reports `title / title`; the caller grants `pull-requests: read` and lists `edited` among its event types, or fixing a title does not re-run it. Squash merges make the title the commit message that release-please reads, and CI cannot be skipped the way a commit hook can.

### `lighthouse` (reusable workflow)

Lighthouse CI for a public site, one parallel job per URL in the project's `lighthouserc.json`:

```yaml
jobs:
  lighthouse:
    uses: Jubstaaa/deploy-actions/.github/workflows/lighthouse.yml@<sha>
    with:
      app-directory: apps/web
      output-path: apps/web/out
```

With `output-path` the site is built once and handed to the page jobs, right for a static export; without it every page job builds, right for a server build. With `build-script: ''` nothing is built and the config points at a deployed site.

### `playwright-smoke`, `playwright-visual`, `sourcemaps`, `chrome-web-store`, `cloudflare`, `cloudflare-rollback`

Each has its own README: [playwright-smoke](playwright-smoke/README.md) opens deployed pages after a deploy, [playwright-visual](playwright-visual/README.md) compares a pull request's screenshots with committed references, [sourcemaps](sourcemaps/README.md) uploads source maps to GlitchTip, [chrome-web-store](chrome-web-store/README.md) publishes an extension through Workload Identity Federation, and [cloudflare](cloudflare/README.md) deploys and rolls back Workers.

### `ssh`

Writes an SSH config entry with a pinned host key, so a spoofed host is refused and no third-party action handles the private key. Take `known-hosts` from a machine that already trusts the host (`ssh-keygen -F <host>`), not from `ssh-keyscan` in CI.

```yaml
- uses: Jubstaaa/deploy-actions/ssh@<sha>
  with:
    host: ${{ secrets.DROPLET_HOST }}
    user: ${{ secrets.DROPLET_USER }}
    key: ${{ secrets.DROPLET_SSH_KEY }}
    known-hosts: ${{ secrets.DROPLET_KNOWN_HOSTS }}
```

### `compose`

Releases one image tag through the host's `deploy-app <app>` forced command. The host pulls the image, runs `docker compose up --wait` and a health check, starts the previous tag again (on the pre-release SQLite snapshot when the app has databases) if the new one never becomes healthy, and removes old images on success. The action then moves `:latest`, by digest when one is given.

```yaml
- uses: Jubstaaa/deploy-actions/compose@<sha>
  with:
    image: ghcr.io/me/myapp
    tag: ${{ github.sha }}
    image-digest: ${{ needs.image.outputs.digest }}
```

With `image-digest` the host refuses a container that does not run that exact image, so a tag re-pushed after the test cannot ship. To roll back, re-run the deploy with an older SHA as `tag`, adding `restore-snapshot: true` when that release cannot run on the current schema.

### `image-tag` and `kamal`

Build once, deploy what was tested. `image-tag` names the image by the checkout's git tree (`git rev-parse HEAD^{tree}`). The pull request builds, scans and pushes that tag with `docker/build-push-action` and attests it with `actions/attest-build-provenance` (subject the pushed `digest`). A squash merge of an up-to-date branch has the same tree, so on main `image-tag` finds the image, and trusts it only if its provenance attestation verifies for this repository on a GitHub-hosted runner and the attested commit has exactly this tree. That commit comes from GitHub's OIDC token, not from the workflow, and its tree includes `.github/workflows`, so the workflow that signed is the one main would run itself; pinning a signer workflow adds nothing on top. The tag alone proves nothing: any workflow that can push to the registry could push it, including an action version a dependency update brings in. With `promote-to: ${{ github.sha }}` the verified digest gets the main commit's SHA as its tag, a name no pull request can know in advance, and that tag is what Kamal deploys. Main builds, scans and pushes the SHA tag itself when nothing verified exists, for example after merging a branch that was behind, or in a private repository without attestations. Images need the label `service=<kamal service>`, which Kamal checks.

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

Pull-request runs can write to the image's package, so any tag there, an old main SHA included, could be re-pushed by a hostile step. The deploy job therefore checks out the commit it deploys, refuses a rollback commit that is not on main, and runs `image-tag` with `tag: <that SHA>`: the image must be attested from a commit with that commit's tree, and `kamal` gets the verified digest.

`kamal` deploys a verified tag with the official Kamal image (`kamal deploy --skip-push --version <tag>`), pinned by digest. The repository keeps `config/deploy.yml` and `.kamal/secrets` (`KAMAL_REGISTRY_PASSWORD=$KAMAL_REGISTRY_PASSWORD`). The `ssh` action runs first and pins the host key; `deploy.yml` lists its alias under `servers` with `ssh: {user: deploy, config: true}`, because Kamal otherwise connects as root. Kamal runs as the runner's user, so OpenSSH accepts the mounted config.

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

Before anything else the action pulls the image onto the hosts (`kamal build pull`, three attempts): concurrent pulls on one host can fail while containerd extracts shared layers, and a failed pull then changes nothing. Kamal starts the new container next to the old one and moves kamal-proxy to it once its health check passes; a container that never becomes healthy is removed and the old one keeps serving. To roll back, deploy an older tag. On the droplet, kamal-proxy listens on `127.0.0.1:3100` behind Caddy, so every app's `proxy.run` is the same (`bind_ips: [127.0.0.1]`, `http_port: 3100`, `https_port: 3143`, `ssl: false`, `forward_headers: true`). App secrets stay on the host: the app mounts the `.env` infisical-agent renders read-only (`volumes: /opt/<app>/.env:/run/secrets/app.env:ro`) and loads it at start, so the `deploy` user and CI never read it, and the host's `env-reload` restarts the app when a value changes.

An app that writes SQLite passes `sqlite-dbs` (host paths). Kamal's own failure handling keeps the old container serving after the new one failed its health check, which is wrong once the new version may have migrated the databases. So before `kamal deploy` the action snapshots them on the host under the running version (`sudo -n /usr/local/bin/app-snapshot` from [webgooh-stacks](https://github.com/Jubstaaa/webgooh-stacks), which reuses deploy-app's tested snapshot library), and prunes to `keep-snapshots` after a healthy release. When the release fails after its container was created it stops every container of the app, restores that snapshot and runs `kamal rollback` to the previous version without hooks, so the old version never runs on a migrated schema; a release that failed before its container existed, or a failed first Kamal release, leaves the app and the databases alone. `restore-snapshot: true` with an older `version` stops the app, restores the newest snapshot taken while that version ran, and deploys it. Snapshots need exactly one host.

The `deploy` user is in the docker group, which is root on the host in practice: unlike the forced commands of `compose` and `static`, a leaked key is a root shell. Keep the key in an environment restricted to `main`.

### `static`

Atomic releases for a static site through the host's `deploy-site <site>` forced command. It checks for a non-empty `index.html`, uploads with `rsync --checksum --link-dest` (by content, since every build rewrites mtimes) into a release directory confined by `rrsync`, switches the served path with an atomic rename and, with `health-url`, switches back if the site stops answering. The host keeps the newest five releases.

```yaml
- uses: Jubstaaa/deploy-actions/static@<sha>
  with:
    source-dir: out
    health-url: https://brief.example.com/
```

### `image-scan`

Scans a built image with Trivy before it is pushed and fails on fixable HIGH or CRITICAL findings. Only an image scan sees the base image's OS packages, where most container CVEs live.

```yaml
- uses: Jubstaaa/deploy-actions/image-scan@<sha>
  with:
    image: ghcr.io/me/myapp:candidate
```

### `release-please`

Opens and merges the release pull request from the conventional commits on `main`, with an App token:

```yaml
- uses: Jubstaaa/deploy-actions/release-please@<sha>
  with:
    client-id: ${{ vars.APP_CLIENT_ID }}
    private-key: ${{ secrets.APP_PRIVATE_KEY }}
```

It runs as the last job of CI on `main`, after `check`, so a red main cannot release. A committed `release-please-config.json` switches it to manifest mode, so the synced workflow stays the same everywhere. `major-tag: 'true'` also moves `v1` or `v2` for an action pinned by its major. Outputs: `released`, `tag`, `major`.

### `eas-build`

Starts an [EAS Build](https://docs.expo.dev/build/introduction/) of an Expo app with `--no-wait` and, unless `auto-submit: 'false'`, submits it when it finishes (TestFlight for iOS). Signing and the App Store Connect API key stay in EAS, set once with `eas credentials`; the workflow only needs an `EXPO_TOKEN` secret. Run it from a workflow on `release: published`, after checkout and dependency install:

```yaml
- uses: Jubstaaa/deploy-actions/eas-build@<sha> # vX
  with:
      expo-token: ${{ secrets.EXPO_TOKEN }}
      working-directory: apps/mobile
```

### `setup-alint`, `setup-hurl`, `setup-runtime`, `run-script`

Building blocks of the workflows above: `setup-alint` installs the pinned alint binary checked against its SHA-256 and fetches the ruleset; `setup-hurl` installs [Hurl](https://hurl.dev) from the runner's Ubuntu archive, for HTTP smoke tests of an image started in the same job (status, body and header assertions in a `.hurl` file); `setup-runtime` sets up `bun` or `node`, installs from the lockfile and outputs `run` and `exec`; `run-script` runs one `package.json` script with extra `KEY=value` environment (placeholders and flags only, never secrets).

### Synced files

Workflows that are identical across repositories live once in `sync/workflows/`, and `sync/files-sync-config.yaml` lists which repository receives which file. [`wadackel/files-sync-action`](https://github.com/wadackel/files-sync-action) copies them on a push to `main` that touches `sync/`, every Monday and on demand, through one `chore/sync-files` pull request per repository.

| Source                                    | Becomes                                | For                                        |
| ----------------------------------------- | -------------------------------------- | ------------------------------------------ |
| `sync/workflows/standard.yml`             | `.github/workflows/standard.yml`       | repositories whose CI calls `quality-gate` |
| `sync/workflows/standard-with-doctor.yml` | `.github/workflows/standard.yml`       | repositories with their own CI             |
| `sync/workflows/release-please.yml`       | `.github/workflows/release-please.yml` | repositories released with release-please  |
| `sync/workflows/rollback.yml`             | `.github/workflows/rollback.yml`       | Cloudflare repositories                    |

A repository appears in exactly one pattern, the one listing every file it receives, because all patterns share the branch. An unlisted repository is never touched. The `deploy-actions` pins inside `sync/workflows/` are the one place to bump; the shared Renovate preset ignores the synced copies so the next sync does not revert them.

## Development

`shellcheck` and `actionlint` lint every script and workflow; `bats test` runs the host-side scripts and the `kamal` and `image-tag` scripts against fake `docker` and `ssh`, real `sqlite3` and a temporary sites root (Linux, GNU coreutils). CI also runs `quality-gate` against the bun and npm fixtures in `test/fixtures/quality-gate/` and `lighthouse` against the static site in `test/fixtures/lighthouse/site`.

## License

[MIT](LICENSE)
