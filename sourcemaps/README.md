# sourcemaps

Part of [deploy-actions](../README.md).

## Usage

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

| Input               | Default      |                                                                                       |
| ------------------- | ------------ | ------------------------------------------------------------------------------------- |
| `url`               | —            | base URL of the GlitchTip server                                                      |
| `org`, `project`    | —            | organization and project slugs                                                        |
| `auth-token`        | —            | API token with release and source map scopes                                          |
| `release`           | `github.sha` | release name; it has to equal the release the app reports in its events               |
| `dist-dir`          | `dist`       | build output holding the JavaScript and its `.map` files                              |
| `version`, `sha256` | current pin  | glitchtip-cli release and the checksum of its linux x86_64 binary; a bump is one edit |

It runs `releases new`, `sourcemaps inject` (adds debug IDs to the files), `sourcemaps upload --release` and `releases finalize`. **Run it before the deploy step**, because `inject` rewrites the build output and the deployed files must be the ones that carry the debug IDs. The token travels in the `SENTRY_AUTH_TOKEN` environment variable, never in an argument; it fails before any request when `dist-dir` holds no `.map` file.

**Why `glitchtip-cli` and not `sentry-cli`.** GlitchTip's documentation describes `glitchtip-cli` for releases and source maps and does not state that `sentry-cli` is supported. `sentry-cli` uploads have been reported to fail against GlitchTip because an endpoint is missing ([issue 342](https://gitlab.com/glitchtip/glitchtip-backend/-/issues/342)). `glitchtip-cli` reads the same `SENTRY_URL`, `SENTRY_ORG`, `SENTRY_PROJECT` and `SENTRY_AUTH_TOKEN` variables, so moving to another server is the `url` input. The binary is downloaded from its GitLab release and checked against a pinned SHA-256, like `setup-alint`.

## License

[MIT](../LICENSE)
