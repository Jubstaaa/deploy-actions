# playwright-visual

Part of [deploy-actions](../README.md).

## Usage

Builds the site in a pull request, opens every page of its Lighthouse CI config in Chromium and compares a full-page screenshot with the reference screenshot committed in the repository:

```yaml
jobs:
  visual:
    uses: Jubstaaa/deploy-actions/.github/workflows/playwright-visual.yml@<sha>
    with:
      app-directory: site
```

The page list and the server come from the Lighthouse CI config (`ci.collect.url`, plus `staticDistDir` or `startServerCommand`), so a site keeps one list of pages. A config that points at a deployed site has neither and is refused: these tests compare a build, not live data.

Each page is taken at a desktop (Desktop Chrome) and a mobile (Pixel 7) size, in light mode, English locale, UTC, with reduced motion, animations stopped, the caret hidden and web fonts loaded. `<canvas>`, `<video>` and `<iframe>` are masked. A page that shows dates or durations sets `clock`, which fixes `Date.now()` and `new Date()` in the page while timers keep running; data the server dates itself needs the same instant on the server side. Any differing pixel fails, which is Playwright's default; no tolerance is configured.

The job runs in the official Playwright image at the version this folder pins, so screenshots are the same on every run. A missing or changed screenshot fails the job and uploads `visual-report` with the expected, actual and diff images.

| Input               | Default             |                                                             |
| ------------------- | ------------------- | ----------------------------------------------------------- |
| `runtime`           | `bun`               | `bun` or `node`                                             |
| `node-version-file` | `''`                | as in `quality-gate`                                        |
| `working-directory` | `.`                 | holds `package.json`; the build runs here                   |
| `app-directory`     | `.`                 | holds the Lighthouse CI config                              |
| `config`            | `lighthouserc.json` | Lighthouse CI config in `app-directory`                     |
| `build-script`      | `build`             | script that builds the site                                 |
| `snapshot-dir`      | `visual-snapshots`  | reference screenshots, relative to `app-directory`          |
| `clock`             | `''`                | fixed page time, ISO 8601 with a time zone                  |
| `update`            | `false`             | take new reference screenshots and commit them (see below)  |
| `app-client-id`     | `''`                | GitHub App that commits them; secret `app-private-key`      |
| `env`               | `''`                | extra build environment as `KEY=value` lines, never secrets |

## Updating the reference screenshots

Screenshots are never taken on a laptop: a Mac renders fonts differently from the Linux image. After an intended design change, run the update from the branch:

```yaml
name: Update visual screenshots

on: workflow_dispatch

permissions:
  contents: read

jobs:
  update:
    uses: Jubstaaa/deploy-actions/.github/workflows/playwright-visual.yml@<sha>
    with:
      app-directory: site
      update: true
      app-client-id: ${{ vars.APP_CLIENT_ID }}
    secrets:
      app-private-key: ${{ secrets.APP_PRIVATE_KEY }}
```

```bash
gh workflow run visual-update.yml --ref <branch>
```

The job replaces the folder with the new screenshots and commits them to that branch through the GitHub API, as the App, so the commit is signed and the pull request checks run again. Review the new images in the pull request like any other change.

## Development

```bash
bun install
bunx playwright install chromium
VISUAL_LIGHTHOUSE_CONFIG=<path to lighthouserc.json> VISUAL_SNAPSHOT_DIR=<dir> bun run test
```
