# chrome-web-store

Part of [deploy-actions](../README.md).

## Usage

Uploads an extension zip to the Chrome Web Store and submits it for publishing, without a stored key:

```yaml
publish:
  runs-on: ubuntu-latest
  permissions:
    contents: read
    id-token: write
  steps:
    - uses: actions/download-artifact@<sha>
      with:
        name: extension-zip
    - uses: Jubstaaa/deploy-actions/chrome-web-store@<sha>
      with:
        zip: my-extension-${{ github.ref_name }}.zip
        extension-id: ${{ vars.CWS_EXTENSION_ID }}
        publisher-id: ${{ vars.CWS_PUBLISHER_ID }}
        workload-identity-provider: ${{ vars.GCP_WORKLOAD_IDENTITY_PROVIDER }}
        service-account: ${{ vars.GCP_SERVICE_ACCOUNT }}
```

| Input                        |                                                                   |
| ---------------------------- | ----------------------------------------------------------------- |
| `zip`                        | path of the extension zip                                         |
| `extension-id`               | Chrome Web Store item ID                                          |
| `publisher-id`               | Chrome Web Store publisher ID                                     |
| `workload-identity-provider` | full resource name of the Google Cloud workload identity provider |
| `service-account`            | email of the service account linked to the publisher              |

The job needs `id-token: write`. `google-github-actions/auth` trades the job's OIDC token for a short-lived access token of the service account with the `chromewebstore` scope, so no client secret or refresh token is stored anywhere. [Google's guide](https://developer.chrome.com/docs/webstore/service-accounts) covers linking the service account to the publisher in the Developer Dashboard; only one service account can be linked per publisher.

The upload and publish calls go through [`chrome-webstore-upload`](https://github.com/fregante/chrome-webstore-upload). Its CLI only signs in with a refresh token, so the action hands the library the access token instead. The job fails unless the upload ends in `SUCCEEDED` and the publish in `PENDING_REVIEW`, `PUBLISHED`, `PUBLISHED_TO_TESTERS` or `STAGED`.

## Development

```bash
bun install
bun test
```
