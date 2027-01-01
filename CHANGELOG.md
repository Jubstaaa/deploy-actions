# Changelog

All notable changes to these actions. Versions follow [Semantic Versioning](https://semver.org/); consumers pin a release by commit SHA.

## [8.11.0](https://github.com/Jubstaaa/deploy-actions/compare/v8.10.1...v8.11.0) (2027-01-01)


### Features

* **quality-gate:** skip release pull requests and already gated merges ([#265](https://github.com/Jubstaaa/deploy-actions/issues/265)) ([1345463](https://github.com/Jubstaaa/deploy-actions/commit/134546359862809d55ac032449aede8b300c71bb))

## [8.10.1](https://github.com/Jubstaaa/deploy-actions/compare/v8.10.0...v8.10.1) (2026-12-23)


### Bug Fixes

* **kamal:** deploy when only the shared purge token is set ([#259](https://github.com/Jubstaaa/deploy-actions/issues/259)) ([e6ce58e](https://github.com/Jubstaaa/deploy-actions/commit/e6ce58eab0e5bf0d31c589ab544e9ad951bbe304))

## [8.10.0](https://github.com/Jubstaaa/deploy-actions/compare/v8.9.0...v8.10.0) (2026-12-16)


### Features

* read public build values from a folder of one Infisical project ([#255](https://github.com/Jubstaaa/deploy-actions/issues/255)) ([82e4cff](https://github.com/Jubstaaa/deploy-actions/commit/82e4cff85b0f9f7c0bfcdb1663cbdf5a7d13b88a))

## [8.9.0](https://github.com/Jubstaaa/deploy-actions/compare/v8.8.1...v8.9.0) (2026-12-16)


### Features

* **kamal-deploy:** read the shared host values from Infisical ([#253](https://github.com/Jubstaaa/deploy-actions/issues/253)) ([d29d578](https://github.com/Jubstaaa/deploy-actions/commit/d29d5781555d433970dd54e0c4ad152f0971226f))

## [8.8.1](https://github.com/Jubstaaa/deploy-actions/compare/v8.8.0...v8.8.1) (2026-12-16)


### Bug Fixes

* **image-tag:** support private repositories, which have no attestations ([#251](https://github.com/Jubstaaa/deploy-actions/issues/251)) ([75194a6](https://github.com/Jubstaaa/deploy-actions/commit/75194a600a3ee503b5d52454816949d286bdb1ba))

## [8.8.0](https://github.com/Jubstaaa/deploy-actions/compare/v8.7.1...v8.8.0) (2026-12-16)


### Features

* **image:** read public build values from Infisical ([#249](https://github.com/Jubstaaa/deploy-actions/issues/249)) ([68141e8](https://github.com/Jubstaaa/deploy-actions/commit/68141e8e8969ad239756f3b4241d9a5ab07973bc))

## [8.7.1](https://github.com/Jubstaaa/deploy-actions/compare/v8.7.0...v8.7.1) (2026-12-15)


### Bug Fixes

* **ghcr-cleanup:** never delete a tagged image listed in an untagged index ([#247](https://github.com/Jubstaaa/deploy-actions/issues/247)) ([f4d19f8](https://github.com/Jubstaaa/deploy-actions/commit/f4d19f802d654133d10832e17480d14c19f31fd4))

## [8.7.0](https://github.com/Jubstaaa/deploy-actions/compare/v8.6.1...v8.7.0) (2026-12-15)


### Features

* add ghcr-cleanup reusable workflow for old untagged images ([#245](https://github.com/Jubstaaa/deploy-actions/issues/245)) ([c69eab9](https://github.com/Jubstaaa/deploy-actions/commit/c69eab9f1ba22088456c0e6e1bd95e37bf9fcec5))

## [8.6.1](https://github.com/Jubstaaa/deploy-actions/compare/v8.6.0...v8.6.1) (2026-12-14)


### Bug Fixes

* **playwright-smoke:** check a page's links four at a time ([#242](https://github.com/Jubstaaa/deploy-actions/issues/242)) ([6706450](https://github.com/Jubstaaa/deploy-actions/commit/6706450c1ec59d5fb0e8bab481da9a3fa9c006e9))

## [8.6.0](https://github.com/Jubstaaa/deploy-actions/compare/v8.5.0...v8.6.0) (2026-12-14)


### Features

* **cloudflare-deploy:** pass build secrets to the build script ([#238](https://github.com/Jubstaaa/deploy-actions/issues/238)) ([a0cd32f](https://github.com/Jubstaaa/deploy-actions/commit/a0cd32f6cae8a70f308a61e5292fdc2990e25f15))


### Bug Fixes

* **tauri-release:** fail before the build when the signing key is empty ([#239](https://github.com/Jubstaaa/deploy-actions/issues/239)) ([18cbf58](https://github.com/Jubstaaa/deploy-actions/commit/18cbf5897e80b84eaa6259fcf7621128f52e5ded))

## [8.5.0](https://github.com/Jubstaaa/deploy-actions/compare/v8.4.0...v8.5.0) (2026-12-13)


### Features

* **image:** platforms, metadata-action tags and BuildKit build secrets ([#236](https://github.com/Jubstaaa/deploy-actions/issues/236)) ([1c91ef1](https://github.com/Jubstaaa/deploy-actions/commit/1c91ef1f173305ad1d0a931a89048df0202c6386))

## [8.4.0](https://github.com/Jubstaaa/deploy-actions/compare/v8.3.0...v8.4.0) (2026-12-13)


### Features

* publish release-please component tags and expose every release-please output ([#233](https://github.com/Jubstaaa/deploy-actions/issues/233)) ([714aed6](https://github.com/Jubstaaa/deploy-actions/commit/714aed61708d82d240f4993c048f496b24c44693))

## [8.3.0](https://github.com/Jubstaaa/deploy-actions/compare/v8.2.0...v8.3.0) (2026-12-13)


### Features

* **tauri-release:** optional environment input for the release job ([#229](https://github.com/Jubstaaa/deploy-actions/issues/229)) ([c53d82a](https://github.com/Jubstaaa/deploy-actions/commit/c53d82a38e112d4633cfc2fb1fcac02440e58942))

## [8.2.0](https://github.com/Jubstaaa/deploy-actions/compare/v8.1.0...v8.2.0) (2026-12-13)


### Features

* split the PR build cache from main, one Trivy scan, Renovate-managed tool pins, doctor static checks ([#226](https://github.com/Jubstaaa/deploy-actions/issues/226)) ([af04530](https://github.com/Jubstaaa/deploy-actions/commit/af0453027d584159408b6913dbf251fb93a9a4c5))

## [8.1.0](https://github.com/Jubstaaa/deploy-actions/compare/v8.0.3...v8.1.0) (2026-12-13)


### Features

* **doctor:** run zizmor on the workflows ([#224](https://github.com/Jubstaaa/deploy-actions/issues/224)) ([84ebac7](https://github.com/Jubstaaa/deploy-actions/commit/84ebac7929d06ea46b20c5cc86da84a59d1ee262))

## [8.0.3](https://github.com/Jubstaaa/deploy-actions/compare/v8.0.2...v8.0.3) (2026-12-13)


### Bug Fixes

* look images up by their tree tag first so a pull request with the same deploy paths cannot hide the merged pull request's image ([#219](https://github.com/Jubstaaa/deploy-actions/issues/219)) ([0f74a0d](https://github.com/Jubstaaa/deploy-actions/commit/0f74a0df64b0e63c8c8af28dfee40d601430d860))

## [8.0.2](https://github.com/Jubstaaa/deploy-actions/compare/v8.0.1...v8.0.2) (2026-12-13)


### Bug Fixes

* restore no cache in release, publish and deploy workflows and install the pinned Rust toolchain in tauri-release ([#216](https://github.com/Jubstaaa/deploy-actions/issues/216)) ([1198103](https://github.com/Jubstaaa/deploy-actions/commit/1198103391f881f1f2196faf6efbe687de2601a5))

## [8.0.1](https://github.com/Jubstaaa/deploy-actions/compare/v8.0.0...v8.0.1) (2026-12-12)


### Bug Fixes

* **quality-gate:** check against @jubstaa/config 4.2.0 so the http hadolint preset resolves ([#213](https://github.com/Jubstaaa/deploy-actions/issues/213)) ([a1ab7cf](https://github.com/Jubstaaa/deploy-actions/commit/a1ab7cf75db7194d46f20a741b94e0d9cfb86f42))

## [8.0.0](https://github.com/Jubstaaa/deploy-actions/compare/v7.1.2...v8.0.0) (2026-12-12)


### ⚠ BREAKING CHANGES

* tag images by the content of their deploy paths, push before scanning and cache layers in the registry ([#212](https://github.com/Jubstaaa/deploy-actions/issues/212))
* **quality-gate:** check against @jubstaa/config 4 and add a shared HTTP hadolint preset ([#205](https://github.com/Jubstaaa/deploy-actions/issues/205))

### Features

* add tauri-release and extension-release reusable workflows ([#209](https://github.com/Jubstaaa/deploy-actions/issues/209)) ([08e4c1a](https://github.com/Jubstaaa/deploy-actions/commit/08e4c1a953d08404e324b398f1040af79704d234))
* **cloudflare-deploy:** add a dry-run mode and exercise it, doctor, pr-title and ssh in CI ([#208](https://github.com/Jubstaaa/deploy-actions/issues/208)) ([6339362](https://github.com/Jubstaaa/deploy-actions/commit/63393627193f7328f22593f95f6fd7bb13a02f13))
* **kamal:** share the host deploy lock as host-lock and skip a commit older than the running one ([#211](https://github.com/Jubstaaa/deploy-actions/issues/211)) ([dc5aa92](https://github.com/Jubstaaa/deploy-actions/commit/dc5aa92c05848614261b9275de59e82615c60df3))
* **playwright-smoke,lighthouse:** check the pushed image and default to two smoke devices ([#206](https://github.com/Jubstaaa/deploy-actions/issues/206)) ([16fb094](https://github.com/Jubstaaa/deploy-actions/commit/16fb09478bcb455f6a3aa5b23953d81052837d59))
* **quality-gate:** check against @jubstaa/config 4 and add a shared HTTP hadolint preset ([#205](https://github.com/Jubstaaa/deploy-actions/issues/205)) ([498f732](https://github.com/Jubstaaa/deploy-actions/commit/498f732e96391441a0c84b5447d0088782d05caa))
* tag images by the content of their deploy paths, push before scanning and cache layers in the registry ([#212](https://github.com/Jubstaaa/deploy-actions/issues/212)) ([e344b98](https://github.com/Jubstaaa/deploy-actions/commit/e344b983cb80fb54797179e48b20d1770b67d4cf))

## [7.1.2](https://github.com/Jubstaaa/deploy-actions/compare/v7.1.1...v7.1.2) (2026-12-11)


### Bug Fixes

* **quality-gate:** install actionlint from its GitHub release instead of Docker Hub ([#201](https://github.com/Jubstaaa/deploy-actions/issues/201)) ([e51d58e](https://github.com/Jubstaaa/deploy-actions/commit/e51d58e443078cf02db2b9d8c6a82de3e6c26085))

## [7.1.1](https://github.com/Jubstaaa/deploy-actions/compare/v7.1.0...v7.1.1) (2026-12-11)


### Bug Fixes

* **npm-publish:** read .node-version from a full checkout, which a working directory of . did not match ([#199](https://github.com/Jubstaaa/deploy-actions/issues/199)) ([64965ef](https://github.com/Jubstaaa/deploy-actions/commit/64965ef7a4ff3d9b4e334137eefb30274fd1801d))

## [7.1.0](https://github.com/Jubstaaa/deploy-actions/compare/v7.0.3...v7.1.0) (2026-12-11)


### Features

* add image and npm-publish reusable workflows ([#195](https://github.com/Jubstaaa/deploy-actions/issues/195)) ([3418020](https://github.com/Jubstaaa/deploy-actions/commit/3418020aadbcf7d151662a3d2938c77d8826c142))


### Bug Fixes

* **release-please:** mint the App token with workflows write so a late release can tag an older commit ([#196](https://github.com/Jubstaaa/deploy-actions/issues/196)) ([42ca676](https://github.com/Jubstaaa/deploy-actions/commit/42ca676567ff85a4822f530d95508ea1df3a17ff))

## [7.0.3](https://github.com/Jubstaaa/deploy-actions/compare/v7.0.2...v7.0.3) (2026-12-11)


### Bug Fixes

* set Node up from .node-version and fail closed on missing gate inputs ([#193](https://github.com/Jubstaaa/deploy-actions/issues/193)) ([0cd4caa](https://github.com/Jubstaaa/deploy-actions/commit/0cd4caaf653841957c66d841bd76b154e2a776aa))

## [7.0.2](https://github.com/Jubstaaa/deploy-actions/compare/v7.0.1...v7.0.2) (2026-12-10)


### Bug Fixes

* **playwright-smoke:** run axe once the page's own requests have settled, so a request ending mid-run cannot fail it ([#190](https://github.com/Jubstaaa/deploy-actions/issues/190)) ([34b8200](https://github.com/Jubstaaa/deploy-actions/commit/34b8200bf89af41f12561a3f5f76e4ab50a9bc4d))

## [7.0.1](https://github.com/Jubstaaa/deploy-actions/compare/v7.0.0...v7.0.1) (2026-12-10)


### Bug Fixes

* **playwright-smoke:** ignore console errors that the Cloudflare Turnstile frame logs, judged by their source ([#187](https://github.com/Jubstaaa/deploy-actions/issues/187)) ([0caf417](https://github.com/Jubstaaa/deploy-actions/commit/0caf4177ae8071eb4b411bb01da22a0925813709))

## [7.0.0](https://github.com/Jubstaaa/deploy-actions/compare/v6.3.3...v7.0.0) (2026-12-09)


### ⚠ BREAKING CHANGES

* remove the playwright-visual action and workflow, which no repository uses ([#183](https://github.com/Jubstaaa/deploy-actions/issues/183))

### Features

* remove the playwright-visual action and workflow, which no repository uses ([#183](https://github.com/Jubstaaa/deploy-actions/issues/183)) ([c391cc4](https://github.com/Jubstaaa/deploy-actions/commit/c391cc4490622f2fe47e4c254b35db88e7b3860a))

## [6.3.3](https://github.com/Jubstaaa/deploy-actions/compare/v6.3.2...v6.3.3) (2026-12-09)


### Bug Fixes

* **playwright-smoke:** drop the header route after each test, so a late request cannot fail a passed test ([#181](https://github.com/Jubstaaa/deploy-actions/issues/181)) ([9da0d7c](https://github.com/Jubstaaa/deploy-actions/commit/9da0d7c7d5b1a739c362d5c676b0a692640a48d9))

## [6.3.2](https://github.com/Jubstaaa/deploy-actions/compare/v6.3.1...v6.3.2) (2026-12-09)


### Bug Fixes

* **playwright-smoke:** route only HTTP(S) requests through the header route, so WebKit blob URLs load ([#179](https://github.com/Jubstaaa/deploy-actions/issues/179)) ([f49fe98](https://github.com/Jubstaaa/deploy-actions/commit/f49fe9894aa0b878aa0dad43d50c51702a368744))

## [6.3.1](https://github.com/Jubstaaa/deploy-actions/compare/v6.3.0...v6.3.1) (2026-12-09)


### Bug Fixes

* **cloudflare-rollback:** share cloudflare-deploy's concurrency group ([#177](https://github.com/Jubstaaa/deploy-actions/issues/177)) ([94fc2f7](https://github.com/Jubstaaa/deploy-actions/commit/94fc2f72e169ab502fa25b9665df0bff1461546c))

## [6.3.0](https://github.com/Jubstaaa/deploy-actions/compare/v6.2.1...v6.3.0) (2026-12-09)


### Features

* serve the local smoke build over HTTPS and name the Dockerfile of kamal-deploy ([#175](https://github.com/Jubstaaa/deploy-actions/issues/175)) ([1480a03](https://github.com/Jubstaaa/deploy-actions/commit/1480a03cbae00794f34ca6c89ff0ee67cd056d0a))

## [6.2.1](https://github.com/Jubstaaa/deploy-actions/compare/v6.2.0...v6.2.1) (2026-12-09)


### Bug Fixes

* **playwright-smoke:** run the wait step in bash and let the header route negotiate its own encoding ([#172](https://github.com/Jubstaaa/deploy-actions/issues/172)) ([9f7bbf7](https://github.com/Jubstaaa/deploy-actions/commit/9f7bbf7c15d29f4e76f21d8b36ef79e49f58d1c7))

## [6.2.0](https://github.com/Jubstaaa/deploy-actions/compare/v6.1.0...v6.2.0) (2026-12-08)


### Features

* one deploy per host, skip unchanged deploys, shared kamal-deploy and cloudflare-deploy workflows ([#168](https://github.com/Jubstaaa/deploy-actions/issues/168)) ([ff3dec1](https://github.com/Jubstaaa/deploy-actions/commit/ff3dec15db2f79ba85931033c2a53b78399f3635))
* **playwright-smoke:** every page in Chromium, Firefox and WebKit at desktop and mobile sizes, against a local build or a deployed site ([#170](https://github.com/Jubstaaa/deploy-actions/issues/170)) ([d07ad1c](https://github.com/Jubstaaa/deploy-actions/commit/d07ad1cba63f02d4322fa1a6f0924a134fd81470))

## [6.1.0](https://github.com/Jubstaaa/deploy-actions/compare/v6.0.0...v6.1.0) (2026-12-08)


### Features

* **deploy-alert:** open the deploy-failure issue on a failed deploy and close it on the next success ([#165](https://github.com/Jubstaaa/deploy-actions/issues/165)) ([2311d0d](https://github.com/Jubstaaa/deploy-actions/commit/2311d0d98f0d86d71df4ff4939a353032e235ba4))


### Bug Fixes

* **playwright-smoke:** key the concurrency group on the base URLs so parallel calls do not cancel each other ([#166](https://github.com/Jubstaaa/deploy-actions/issues/166)) ([132ee7b](https://github.com/Jubstaaa/deploy-actions/commit/132ee7b4b3910a21c4ec8c96724b91c81bdacdb7))

## [6.0.0](https://github.com/Jubstaaa/deploy-actions/compare/v5.1.0...v6.0.0) (2026-12-08)


### ⚠ BREAKING CHANGES

* drop the compose and static actions ([#162](https://github.com/Jubstaaa/deploy-actions/issues/162))

### Features

* drop the compose and static actions ([#162](https://github.com/Jubstaaa/deploy-actions/issues/162)) ([1b4a132](https://github.com/Jubstaaa/deploy-actions/commit/1b4a132c595f98b6340bd588efa9107b9f2fe9bd))

## [5.1.0](https://github.com/Jubstaaa/deploy-actions/compare/v5.0.1...v5.1.0) (2026-12-08)


### Features

* **kamal:** purge the Cloudflare cache of the given hosts after a healthy release ([#160](https://github.com/Jubstaaa/deploy-actions/issues/160)) ([36bc814](https://github.com/Jubstaaa/deploy-actions/commit/36bc814f6cd428422ee12dd1d9c0255ffcbac952))

## [5.0.1](https://github.com/Jubstaaa/deploy-actions/compare/v5.0.0...v5.0.1) (2026-12-08)


### Bug Fixes

* use @jubstaa/config 3.21.1 in the gate and doctor ([#156](https://github.com/Jubstaaa/deploy-actions/issues/156)) ([3cb8510](https://github.com/Jubstaaa/deploy-actions/commit/3cb85109c2ced1bbf02273d72169ee77cf67ab8b))

## [5.0.0](https://github.com/Jubstaaa/deploy-actions/compare/v4.9.2...v5.0.0) (2026-12-08)


### ⚠ BREAKING CHANGES

* retire files-sync; Renovate bumps each repository's deploy-actions pins ([#152](https://github.com/Jubstaaa/deploy-actions/issues/152))

### Features

* retire files-sync; Renovate bumps each repository's deploy-actions pins ([#152](https://github.com/Jubstaaa/deploy-actions/issues/152)) ([0505972](https://github.com/Jubstaaa/deploy-actions/commit/0505972e38cc57eafc153df7c620b091de999dd9))

## [4.9.2](https://github.com/Jubstaaa/deploy-actions/compare/v4.9.1...v4.9.2) (2026-12-08)


### Bug Fixes

* **kamal:** pull before the snapshot and restore only when the new container ran ([#151](https://github.com/Jubstaaa/deploy-actions/issues/151)) ([2d818f6](https://github.com/Jubstaaa/deploy-actions/commit/2d818f625f09acca2194666177b1416c1749d5ce))

## [4.9.1](https://github.com/Jubstaaa/deploy-actions/compare/v4.9.0...v4.9.1) (2026-12-08)


### Bug Fixes

* **eas-build:** install the EAS CLI without a cache ([#147](https://github.com/Jubstaaa/deploy-actions/issues/147)) ([25a40a1](https://github.com/Jubstaaa/deploy-actions/commit/25a40a11d21078310f7bc7c417b657e8ef94b277))

## [4.9.0](https://github.com/Jubstaaa/deploy-actions/compare/v4.8.0...v4.9.0) (2026-12-08)


### Features

* **sync:** send release-please.yml to iconstate and lol-config-editor ([#138](https://github.com/Jubstaaa/deploy-actions/issues/138)) ([591e7d0](https://github.com/Jubstaaa/deploy-actions/commit/591e7d03a63e1efa2a5d9dcdc20f7d8ae4b366b2))


### Bug Fixes

* **sync:** one group per repository for iconstate and lol-config-editor ([#142](https://github.com/Jubstaaa/deploy-actions/issues/142)) ([0544cc5](https://github.com/Jubstaaa/deploy-actions/commit/0544cc5fbf80eaa0baabd13de274895c89721e62))

## [4.8.0](https://github.com/Jubstaaa/deploy-actions/compare/v4.7.1...v4.8.0) (2026-12-07)


### Features

* **setup-hurl:** install a pinned Hurl for HTTP smoke tests ([#139](https://github.com/Jubstaaa/deploy-actions/issues/139)) ([5e79ca9](https://github.com/Jubstaaa/deploy-actions/commit/5e79ca922033825f44e4ddf9dbe9eb8493a2eeb4))

## [4.7.1](https://github.com/Jubstaaa/deploy-actions/compare/v4.7.0...v4.7.1) (2026-12-07)


### Bug Fixes

* **image-tag:** promote without changing the image digest ([#136](https://github.com/Jubstaaa/deploy-actions/issues/136)) ([cd7f840](https://github.com/Jubstaaa/deploy-actions/commit/cd7f840194291dd39a2467ef827468ca8a65b32b))

## [4.7.0](https://github.com/Jubstaaa/deploy-actions/compare/v4.6.0...v4.7.0) (2026-12-07)


### Features

* **kamal:** snapshot SQLite databases and roll back with them ([#134](https://github.com/Jubstaaa/deploy-actions/issues/134)) ([9a114a6](https://github.com/Jubstaaa/deploy-actions/commit/9a114a6fd80abbb369722dd75bba55fcc7f65ff2))

## [4.6.0](https://github.com/Jubstaaa/deploy-actions/compare/v4.5.1...v4.6.0) (2026-12-07)


### Features

* **image-tag:** verify a given tag, for rollbacks ([#131](https://github.com/Jubstaaa/deploy-actions/issues/131)) ([16db8e6](https://github.com/Jubstaaa/deploy-actions/commit/16db8e6c1a45533b4b1c4ad401801b022abc8f61))
* **kamal:** refuse to boot an image whose digest is not the verified one ([#133](https://github.com/Jubstaaa/deploy-actions/issues/133)) ([836722b](https://github.com/Jubstaaa/deploy-actions/commit/836722bc57c73e3b09155b1c70b8dd806f755eeb))

## [4.5.1](https://github.com/Jubstaaa/deploy-actions/compare/v4.5.0...v4.5.1) (2026-12-07)


### Bug Fixes

* **image-tag:** reject attestations made on self-hosted runners ([#129](https://github.com/Jubstaaa/deploy-actions/issues/129)) ([8891519](https://github.com/Jubstaaa/deploy-actions/commit/889151946fd295dca58d3ae6af7baf969e3912d7))

## [4.5.0](https://github.com/Jubstaaa/deploy-actions/compare/v4.4.0...v4.5.0) (2026-12-07)


### Features

* add kamal and image-tag actions for build-once Kamal deploys ([#126](https://github.com/Jubstaaa/deploy-actions/issues/126)) ([5f1d741](https://github.com/Jubstaaa/deploy-actions/commit/5f1d7416314805558f7d70ca8a04d8c737c87b7f))


### Bug Fixes

* **image-tag:** trust a reused image only through its provenance attestation ([#128](https://github.com/Jubstaaa/deploy-actions/issues/128)) ([c7bccc5](https://github.com/Jubstaaa/deploy-actions/commit/c7bccc5dbaecb119cedbd38aff016a736ee070d9))

## [4.4.0](https://github.com/Jubstaaa/deploy-actions/compare/v4.3.1...v4.4.0) (2026-12-07)


### Features

* **playwright-visual:** add a clock input that fixes the page time ([#122](https://github.com/Jubstaaa/deploy-actions/issues/122)) ([f734c14](https://github.com/Jubstaaa/deploy-actions/commit/f734c1411db5d7706d0d4a0ecf2a61cde63c938a))

## [4.3.1](https://github.com/Jubstaaa/deploy-actions/compare/v4.3.0...v4.3.1) (2026-12-06)


### Bug Fixes

* stage visual screenshots before the API commit ([#119](https://github.com/Jubstaaa/deploy-actions/issues/119)) ([cb45d54](https://github.com/Jubstaaa/deploy-actions/commit/cb45d541f81fcfe41f99888685f29c30dd5c565c))

## [4.3.0](https://github.com/Jubstaaa/deploy-actions/compare/v4.2.0...v4.3.0) (2026-12-06)


### Features

* add playwright-visual workflow for screenshot comparison ([#117](https://github.com/Jubstaaa/deploy-actions/issues/117)) ([c67f24f](https://github.com/Jubstaaa/deploy-actions/commit/c67f24fc020a1927bf5547f2327dfc33ddae132f))

## [4.2.0](https://github.com/Jubstaaa/deploy-actions/compare/v4.1.0...v4.2.0) (2026-12-06)


### Features

* add chrome-web-store action for keyless extension publishing ([#115](https://github.com/Jubstaaa/deploy-actions/issues/115)) ([ffc3513](https://github.com/Jubstaaa/deploy-actions/commit/ffc35139afa48193e2d843915745075a821cf06e))

## [4.1.0](https://github.com/Jubstaaa/deploy-actions/compare/v4.0.0...v4.1.0) (2026-12-06)


### Features

* **release-please:** take the GitHub App client ID ([#111](https://github.com/Jubstaaa/deploy-actions/issues/111)) ([a6b100a](https://github.com/Jubstaaa/deploy-actions/commit/a6b100afbbc1c8a0c76d82b1d7a5142173b3df5a))

## [4.0.0](https://github.com/Jubstaaa/deploy-actions/compare/v3.3.0...v4.0.0) (2026-12-05)


### ⚠ BREAKING CHANGES

* maintained actions for PR titles and Cloudflare uploads; one alint and runtime setup ([#106](https://github.com/Jubstaaa/deploy-actions/issues/106))

### Features

* maintained actions for PR titles and Cloudflare uploads; one alint and runtime setup ([#106](https://github.com/Jubstaaa/deploy-actions/issues/106)) ([24158ab](https://github.com/Jubstaaa/deploy-actions/commit/24158aba3fce12e6545f98e4301c5e996f4372ec))

## [3.3.0](https://github.com/Jubstaaa/deploy-actions/compare/v3.2.0...v3.3.0) (2026-12-05)


### Features

* **lighthouse:** audit a deployed site with an empty build-script ([#103](https://github.com/Jubstaaa/deploy-actions/issues/103)) ([f645726](https://github.com/Jubstaaa/deploy-actions/commit/f645726ab53819dba8039b757a8e003989c8be82))

## [3.2.0](https://github.com/Jubstaaa/deploy-actions/compare/v3.1.4...v3.2.0) (2026-12-05)


### Features

* **lighthouse:** build in every page job when no output-path is given ([#101](https://github.com/Jubstaaa/deploy-actions/issues/101)) ([044e593](https://github.com/Jubstaaa/deploy-actions/commit/044e593a109a0ac287d37e41aecd436e743c0e6b))

## [3.1.4](https://github.com/Jubstaaa/deploy-actions/compare/v3.1.3...v3.1.4) (2026-12-05)


### Performance Improvements

* Turbo cache in the quality gate and a parallel Lighthouse workflow ([#98](https://github.com/Jubstaaa/deploy-actions/issues/98)) ([cd7ebc5](https://github.com/Jubstaaa/deploy-actions/commit/cd7ebc5c6c421ced600aa633545838adf876fd62))

## [3.1.3](https://github.com/Jubstaaa/deploy-actions/compare/v3.1.2...v3.1.3) (2026-12-04)


### Performance Improvements

* **alint:** install the prebuilt binary instead of building it on every run ([#96](https://github.com/Jubstaaa/deploy-actions/issues/96)) ([78b7a96](https://github.com/Jubstaaa/deploy-actions/commit/78b7a961b37a7642fd2f3dd88b2a6793ca14ef51))

## [3.1.2](https://github.com/Jubstaaa/deploy-actions/compare/v3.1.1...v3.1.2) (2026-12-04)


### Bug Fixes

* **release-please:** fail when the config lookup errors instead of releasing without it ([#93](https://github.com/Jubstaaa/deploy-actions/issues/93)) ([ac264c1](https://github.com/Jubstaaa/deploy-actions/commit/ac264c1e954ac733db2fc0b11a595e373c91f9f7))

## [3.1.1](https://github.com/Jubstaaa/deploy-actions/compare/v3.1.0...v3.1.1) (2026-12-04)


### Bug Fixes

* stop installing the shared lint rules at latest ([#88](https://github.com/Jubstaaa/deploy-actions/issues/88)) ([d1e310d](https://github.com/Jubstaaa/deploy-actions/commit/d1e310d2c022b3f4f354ab8ea0f6fa49e24f9808))

## [3.1.0](https://github.com/Jubstaaa/deploy-actions/compare/v3.0.5...v3.1.0) (2026-12-04)


### Features

* **image-scan:** one Trivy image scan for every repository that builds an image ([#85](https://github.com/Jubstaaa/deploy-actions/issues/85)) ([0f64f55](https://github.com/Jubstaaa/deploy-actions/commit/0f64f55236bf6d5446abcbe2b56601243415c7c9))

## [3.0.5](https://github.com/Jubstaaa/deploy-actions/compare/v3.0.4...v3.0.5) (2026-12-04)


### Bug Fixes

* **playwright-smoke:** keep the header on same-origin redirects of fetches ([#83](https://github.com/Jubstaaa/deploy-actions/issues/83)) ([6cf0c4a](https://github.com/Jubstaaa/deploy-actions/commit/6cf0c4a5f6a6b67711d253bc3041d14801c7698b))

## [3.0.4](https://github.com/Jubstaaa/deploy-actions/compare/v3.0.3...v3.0.4) (2026-12-04)


### Bug Fixes

* **quality-gate:** make gitleaks scan the pull request's commits ([#80](https://github.com/Jubstaaa/deploy-actions/issues/80)) ([dfececa](https://github.com/Jubstaaa/deploy-actions/commit/dfececae77aed93b50422174a1dbdf26e7cbd397))

## [3.0.3](https://github.com/Jubstaaa/deploy-actions/compare/v3.0.2...v3.0.3) (2026-12-04)


### Bug Fixes

* **playwright-smoke:** escape the header for curl's config in the wait step ([#78](https://github.com/Jubstaaa/deploy-actions/issues/78)) ([35c68e5](https://github.com/Jubstaaa/deploy-actions/commit/35c68e53be16180b4ac5e1cd1cb14554ece09414))

## [3.0.2](https://github.com/Jubstaaa/deploy-actions/compare/v3.0.1...v3.0.2) (2026-12-04)


### Bug Fixes

* **quality-gate:** allow 30 minutes for the gate ([#76](https://github.com/Jubstaaa/deploy-actions/issues/76)) ([a123457](https://github.com/Jubstaaa/deploy-actions/commit/a123457a161d5ccad7485249290706a0651a9e14))

## [3.0.1](https://github.com/Jubstaaa/deploy-actions/compare/v3.0.0...v3.0.1) (2026-12-04)


### Bug Fixes

* **alint:** build alint from crates.io, cached per version ([#73](https://github.com/Jubstaaa/deploy-actions/issues/73)) ([1ec07c5](https://github.com/Jubstaaa/deploy-actions/commit/1ec07c503be801978811039b71f1bceb5a534671))

## [3.0.0](https://github.com/Jubstaaa/deploy-actions/compare/v2.11.1...v3.0.0) (2026-12-03)


### ⚠ BREAKING CHANGES

* release apps and static sites through host forced commands ([#69](https://github.com/Jubstaaa/deploy-actions/issues/69))

### Features

* release apps and static sites through host forced commands ([#69](https://github.com/Jubstaaa/deploy-actions/issues/69)) ([462c16b](https://github.com/Jubstaaa/deploy-actions/commit/462c16bcf1842de34021d19b5aea2a3a9f80be61))

## [2.11.1](https://github.com/Jubstaaa/deploy-actions/compare/v2.11.0...v2.11.1) (2026-11-30)


### Bug Fixes

* **playwright-smoke:** drop the Cloudflare analytics beacon exemption ([#67](https://github.com/Jubstaaa/deploy-actions/issues/67)) ([7d8bdbe](https://github.com/Jubstaaa/deploy-actions/commit/7d8bdbe8cfd6f058bc3e95562698e53a756bb72a))

## [2.11.0](https://github.com/Jubstaaa/deploy-actions/compare/v2.10.0...v2.11.0) (2026-11-30)


### Features

* **playwright-smoke:** declare expected response statuses and ignore the Cloudflare analytics beacon CSP violation ([#65](https://github.com/Jubstaaa/deploy-actions/issues/65)) ([d5818da](https://github.com/Jubstaaa/deploy-actions/commit/d5818da0e2f8d3b58b136697134d72c8662f4817))

## [2.10.0](https://github.com/Jubstaaa/deploy-actions/compare/v2.9.0...v2.10.0) (2026-11-30)


### Features

* **playwright-smoke:** optionally ignore the CSP violation of Cloudflare JS Detections ([#64](https://github.com/Jubstaaa/deploy-actions/issues/64)) ([3421d7d](https://github.com/Jubstaaa/deploy-actions/commit/3421d7d6e5c962585bc342b21bcdca1f97970962))


### Bug Fixes

* **ci:** stop gitleaks flagging the smoke fixture token ([#62](https://github.com/Jubstaaa/deploy-actions/issues/62)) ([40590a4](https://github.com/Jubstaaa/deploy-actions/commit/40590a4b300b82b67d77ffce86499086be1d2bb8))

## [2.9.0](https://github.com/Jubstaaa/deploy-actions/compare/v2.8.1...v2.9.0) (2026-11-30)


### Features

* **playwright-smoke:** send an optional secret header to the checked origins ([#59](https://github.com/Jubstaaa/deploy-actions/issues/59)) ([d87e044](https://github.com/Jubstaaa/deploy-actions/commit/d87e0443b651c0e497e164a0a0a2e3532bac820b))


### Bug Fixes

* **playwright-smoke:** never send the secret header across a redirect that leaves the checked origins ([#61](https://github.com/Jubstaaa/deploy-actions/issues/61)) ([9073ed8](https://github.com/Jubstaaa/deploy-actions/commit/9073ed800ae3e60c0fc182306266823964a279fe))

## [2.8.1](https://github.com/Jubstaaa/deploy-actions/compare/v2.8.0...v2.8.1) (2026-11-30)


### Bug Fixes

* **playwright-smoke:** report the HTTP status before waiting for the network to settle ([#57](https://github.com/Jubstaaa/deploy-actions/issues/57)) ([1d6481a](https://github.com/Jubstaaa/deploy-actions/commit/1d6481a011539c42064425ca2e42e534940c1545))

## [2.8.0](https://github.com/Jubstaaa/deploy-actions/compare/v2.7.0...v2.8.0) (2026-11-30)


### Features

* add the playwright-smoke workflow and the sourcemaps action ([#55](https://github.com/Jubstaaa/deploy-actions/issues/55)) ([8479304](https://github.com/Jubstaaa/deploy-actions/commit/84793040cec64996b5352118793f5dd2d9bb2a93))

## [2.7.0](https://github.com/Jubstaaa/deploy-actions/compare/v2.6.1...v2.7.0) (2026-11-29)


### Features

* **quality-gate:** lint Dockerfiles with hadolint ([#50](https://github.com/Jubstaaa/deploy-actions/issues/50)) ([2a8bcb8](https://github.com/Jubstaaa/deploy-actions/commit/2a8bcb8dd750ee6c044890eaed929f84af3d88a4))


### Bug Fixes

* **compose:** restore the previous compose file on rollback and lock concurrent deploys ([#53](https://github.com/Jubstaaa/deploy-actions/issues/53)) ([8a854ef](https://github.com/Jubstaaa/deploy-actions/commit/8a854efad5f127cee35a7bb106cc1a5321158734))

## [2.6.1](https://github.com/Jubstaaa/deploy-actions/compare/v2.6.0...v2.6.1) (2026-11-29)


### Bug Fixes

* quote wrangler arguments and read the version id from wrangler's output file ([#45](https://github.com/Jubstaaa/deploy-actions/issues/45)) ([8d5986b](https://github.com/Jubstaaa/deploy-actions/commit/8d5986be2711b5b439acedbe3e572015b772b16a))

## [2.6.0](https://github.com/Jubstaaa/deploy-actions/compare/v2.5.0...v2.6.0) (2026-11-29)


### Features

* audit the workflows with zizmor in the quality gate ([#41](https://github.com/Jubstaaa/deploy-actions/issues/41)) ([55e1da1](https://github.com/Jubstaaa/deploy-actions/commit/55e1da1ed574b5c525064285afe102156c222d11))

## [2.5.0](https://github.com/Jubstaaa/deploy-actions/compare/v2.4.0...v2.5.0) (2026-11-28)


### Features

* repository checks follow the latest shared ruleset by default ([#38](https://github.com/Jubstaaa/deploy-actions/issues/38)) ([3eda2e3](https://github.com/Jubstaaa/deploy-actions/commit/3eda2e385cd55525c724f16918740f2a2c88995b))

## [2.4.0](https://github.com/Jubstaaa/deploy-actions/compare/v2.3.0...v2.4.0) (2026-11-28)


### Features

* run alint with the shared ruleset instead of jubstaa-doctor ([#35](https://github.com/Jubstaaa/deploy-actions/issues/35)) ([44b2d11](https://github.com/Jubstaaa/deploy-actions/commit/44b2d11c3faa379a561da0c0bf7bc0d6a4029bed))

## [2.3.0](https://github.com/Jubstaaa/deploy-actions/compare/v2.2.0...v2.3.0) (2026-11-28)


### Features

* a release-please action that mints its token from the GitHub App ([#33](https://github.com/Jubstaaa/deploy-actions/issues/33)) ([5a170f3](https://github.com/Jubstaaa/deploy-actions/commit/5a170f3e19fbb08990ac630a1bcd369efec54839))

## [2.2.0](https://github.com/Jubstaaa/deploy-actions/compare/v2.1.0...v2.2.0) (2026-11-28)


### Features

* a reusable pull request title check ([#30](https://github.com/Jubstaaa/deploy-actions/issues/30)) ([c36b582](https://github.com/Jubstaaa/deploy-actions/commit/c36b5826890de4e26a486ee158fc9dcc058d49e3))

## [2.1.0](https://github.com/Jubstaaa/deploy-actions/compare/v2.0.1...v2.1.0) (2026-11-28)


### Features

* a reusable doctor workflow for projects with their own CI ([#28](https://github.com/Jubstaaa/deploy-actions/issues/28)) ([a4111a0](https://github.com/Jubstaaa/deploy-actions/commit/a4111a097c5424166340826923286577a6020e1a))

## [2.0.1](https://github.com/Jubstaaa/deploy-actions/compare/v2.0.0...v2.0.1) (2026-11-28)


### Bug Fixes

* describe the GitHub App release token in the README ([#26](https://github.com/Jubstaaa/deploy-actions/issues/26)) ([a674f84](https://github.com/Jubstaaa/deploy-actions/commit/a674f84c428bd319f9468396136510d3a079e27f))

## [2.0.0](https://github.com/Jubstaaa/deploy-actions/compare/v1.11.0...v2.0.0) (2026-11-28)


### ⚠ BREAKING CHANGES

* make the Cloudflare deploy an action, not a workflow ([#24](https://github.com/Jubstaaa/deploy-actions/issues/24))

### Features

* **cloudflare-deploy:** let the build read secrets ([#22](https://github.com/Jubstaaa/deploy-actions/issues/22)) ([576f818](https://github.com/Jubstaaa/deploy-actions/commit/576f8189dcf99eb7ab7f2ede37ee19926341230e))


### Code Refactoring

* make the Cloudflare deploy an action, not a workflow ([#24](https://github.com/Jubstaaa/deploy-actions/issues/24)) ([82ecec4](https://github.com/Jubstaaa/deploy-actions/commit/82ecec44fb5cb228d78816cfbf5e06db2bc82299))

## [1.11.0](https://github.com/Jubstaaa/deploy-actions/compare/v1.10.1...v1.11.0) (2026-11-28)


### Features

* add a cloudflare-rollback reusable workflow ([#20](https://github.com/Jubstaaa/deploy-actions/issues/20)) ([2b41e0e](https://github.com/Jubstaaa/deploy-actions/commit/2b41e0e4b24c478a8838acb5f765cdc0aaf05803))

## [1.10.1](https://github.com/Jubstaaa/deploy-actions/compare/v1.10.0...v1.10.1) (2026-11-28)


### Bug Fixes

* **quality-gate:** take the doctor from 2.x ([#18](https://github.com/Jubstaaa/deploy-actions/issues/18)) ([f94aea1](https://github.com/Jubstaaa/deploy-actions/commit/f94aea1e13946a818fc98248001e5d618b1b36a8))

## [1.10.0](https://github.com/Jubstaaa/deploy-actions/compare/v1.9.0...v1.10.0) (2026-11-28)


### Features

* add a cloudflare-deploy reusable workflow ([#16](https://github.com/Jubstaaa/deploy-actions/issues/16)) ([1664882](https://github.com/Jubstaaa/deploy-actions/commit/1664882ede71ddc6aca9cffdf9a7e46fce56d1dc))

## [1.9.0](https://github.com/Jubstaaa/deploy-actions/compare/v1.8.0...v1.9.0) (2026-11-27)


### Features

* **quality-gate:** run jubstaa-doctor over the repository ([#14](https://github.com/Jubstaaa/deploy-actions/issues/14)) ([2971a89](https://github.com/Jubstaaa/deploy-actions/commit/2971a89fdb43ef214510ca3aef3431fd536f06ae))

## [1.8.0](https://github.com/Jubstaaa/deploy-actions/compare/v1.7.0...v1.8.0) (2026-11-27)


### Features

* **quality-gate:** add gitleaks and project-specific scripts ([#11](https://github.com/Jubstaaa/deploy-actions/issues/11)) ([1b13c52](https://github.com/Jubstaaa/deploy-actions/commit/1b13c529779b905f3f441f0dba53d31bb003c8dd))

## [1.7.0](https://github.com/Jubstaaa/deploy-actions/compare/v1.6.0...v1.7.0) (2026-11-27)


### Features

* **quality-gate:** pass build-time environment to the script steps ([#8](https://github.com/Jubstaaa/deploy-actions/issues/8)) ([2d89a0b](https://github.com/Jubstaaa/deploy-actions/commit/2d89a0ba8784055784783145002b89608ad29381))

## 1.5.0 — 2026-11-22

### Added

- `quality-gate`: reusable workflow (`on: workflow_call`) that runs a project's format check, lint, typecheck, test, knip, jscpd, dependency-cruiser, build and audit scripts, plus actionlint and a Trivy filesystem scan, with `runtime` (`bun`/`node`), `node-version-file`, `working-directory` and a toggle per step. CI runs it against bun and npm fixture projects.

## 1.4.0 — 2026-11-20

### Added

- `compose`: `sqlite-snapshot` input. Before each release, every listed SQLite database is copied with SQLite's online backup API to `<app-dir>/snapshots/<name>-<running tag>-<UTC>.sqlite`, keeping the database's owner and mode, and must pass `pragma integrity_check`; a failed snapshot fails the deploy before anything changes.
- `compose`: on automatic rollback, the service is stopped and each database is atomically replaced by this deploy's snapshot before the previous tag starts, all or nothing across databases; the failed release's database (and its `-wal`/`-shm`/`-journal` files) is kept as `<db>.failed-<UTC>`.
- `compose`: `restore-snapshot` input for manual rollbacks: starts `tag` on the newest snapshot taken while `tag` was running (refused when `tag` is already running).
- Work inside the app's data directory runs as the database's owner and refuses symlinked database and journal files, so a compromised container cannot redirect a root write.
- `compose`: `keep-snapshots` input (default 5) for per-database retention.

### Changed

- `compose`: `health-url` documentation recommends a database-touching endpoint such as `/api/health`.

All new inputs are optional and default to the previous behaviour.

## 1.3.0 — 2026-11-19

- `compose`: prune this app's old images after a healthy release (`keep-images`, default 2; never touches other apps' images).
- `static`: first deploy of a new site, re-running the live release, and `keep` validation fixed.

## 1.2.0 — 2026-11-19

- New `static` action: atomic static-site releases with health check and automatic rollback.

## 1.1.0 — 2026-11-19

- `compose`: retry `docker compose pull` up to six times, 20 s apart, while GHCR propagates a new tag.

## 1.0.0 — 2026-11-19

- First release: `ssh` (pinned host key) and `compose` (health-gated deploy with automatic rollback).
