# cloudflare

Part of [deploy-actions](../README.md).

## Usage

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

| Input               | Default  |                                                                                                         |
| ------------------- | -------- | ------------------------------------------------------------------------------------------------------- |
| `api-token`         | —        | Workers Scripts: Edit on the account                                                                    |
| `account-id`        | —        | the account the Worker belongs to                                                                       |
| `command`           | `deploy` | `deploy` publishes immediately; `versions upload` uploads without serving, for a release promoted later |
| `config`            | `''`     | a wrangler config file other than the one wrangler finds                                                |
| `runtime`           | `bun`    | whether wrangler runs through `bunx` or `npx`                                                           |
| `working-directory` | `.`      | where the wrangler config and `node_modules` are                                                        |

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
        description: "Version id. Empty rolls back one."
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

| Input                                                   | Default                           |                                                                         |
| ------------------------------------------------------- | --------------------------------- | ----------------------------------------------------------------------- |
| `version`                                               | `''`                              | the version id to serve; empty rolls back to the one before the current |
| `message`                                               | `Rolled back from GitHub Actions` | the reason, recorded on the rollback in Cloudflare                      |
| `runtime`, `working-directory`, `config`, `environment` | as `cloudflare-deploy`            |                                                                         |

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

### Staging and production from the same artifact

`command: versions upload` on the `cloudflare` action uploads a version without
serving it. A release then promotes that exact version rather than building again, which is what keeps the
two environments honest: production is a staging build that was approved, not a
rebuild that happens to come from the same commit.

## License

[MIT](../LICENSE)
