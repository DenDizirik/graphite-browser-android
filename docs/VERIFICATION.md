# Verification methodology and current results

> Current public release: `159.0.8154.112.15`, published 2026-12-19. The exact
> signed `.15` APK was installed and smoke-tested on the TECNO LH7n (Android 14)
> on 2026-12-26: controlled content filtering, cross-site OOPIF, minimal Wasm
> instantiation and renderer sandbox/seccomp checks passed. It was also installed
> over `.14` in the secondary user without changing `firstInstallTime`. Regional
> selection, BFCache, full tracker matrix, network capture, explicit JIT tier
> labels and MTE were not repeated on `.15`; earlier `.14` and historical
> evidence is not relabeled as `.15` results.

## Current `159.0.8154.112.15` public release

- APK SHA-256:
  `8002e3d86db84f4e2a32eafbf2b97df3f366c4a472a50926a0d07aff69ebef42`
- APK size: `356913333` bytes
- Package: `app.graphitebrowser.android`
- versionName/versionCode: `159.0.8154.112.15` / `815412704`
- minSdk/targetSdk: `34` / `37`; ABI: `arm64-v8a`
- Production signer SHA-256:
  `78300c8b338df29a4f984d38af13fce1ca02bc8e3c57da633961b3a4c7253e1a`
- Source pin: Chromium `159.0.8154.112`
  (`320e043c27115e490236803d38a3bac84239eff5`) and Vanadium
  `159.0.8154.112.0`
  (tag object `9e41aa00294540698a41211287c67a04c74e287b`, commit
  `112d89e35f651ac4d3b46d59cca592cb63f26e75`).
- Config: schema `231`, resource revision `2026-12-19.1`, 22 assets;
  Config compilation is 22/22 byte-identical across two independent directories.
- Build: unsigned arm64-v8a APK built on the CachyOS build host (incremental
  build reusing the preserved cache), then production-signed on the signing
  host. This is not a second independent clean build and does not establish
  binary reproducibility.
- VirusTotal:
  <https://www.virustotal.com/gui/file/8002e3d86db84f4e2a32eafbf2b97df3f366c4a472a50926a0d07aff69ebef42>.
  External reputation check keyed by the APK SHA-256; it is not part of the
  signed artifact and no result is claimed here.
- Build commit/tag, source archive hash and manifest hash are recorded in
  `release-manifest.json`, the release body metadata and the Git tag; they are
  not copied here where they could drift.
- Runtime: exact signed `.15` APK installed and launched on the TECNO LH7n
  (Android 14) on 2026-12-26. Controlled content filtering blocked
  `/ads/cbr.js` (`blockedReason=subresource-filter`) while both controls
  executed; OOPIF produced three cross-site iframe targets (`localhost`,
  `lvh.me`, `localtest.me`) with the same-site iframe in the main frame tree;
  minimal WebAssembly instantiated; sandboxed renderer UIDs were isolated with
  `NoNewPrivs: 1`, `Seccomp: 2` and four seccomp filters. In secondary user 10,
  `.15` installed over `.14` with `firstInstallTime` preserved; the pulled-back
  installed APK hash matched. Regional selection, BFCache, full tracker matrix,
  network capture, explicit JIT tier labels and MTE were not repeated on `.15`.
  See the exact `.15` runtime section below.

## Previous `159.0.8154.58.14` public release (historical)

- APK SHA-256:
  `3186990794f520cf4d3aaffcb09373210c89c80302fc34e28ec311bffa0d5229`
- APK size: `356790453` bytes
- Package: `app.graphitebrowser.android`
- versionName/versionCode: `159.0.8154.58.14` / `815407204`
- minSdk/targetSdk: `34` / `37`; ABI: `arm64-v8a`
- Production signer SHA-256:
  `78300c8b338df29a4f984d38af13fce1ca02bc8e3c57da633961b3a4c7253e1a`
- Config: schema `229`, resource revision `2026-12-09.1`, 22 assets
- VirusTotal:
  <https://www.virustotal.com/gui/file/3186990794f520cf4d3aaffcb09373210c89c80302fc34e28ec311bffa0d5229>.
  External reputation check keyed by the APK SHA-256; it is not part of the
  signed artifact.
- Build commit/tag, source archive hash and manifest hash are recorded in
  `release-manifest.json`, the release body metadata and the Git tag; they are
  not copied here where they could drift.
- Runtime: exact APK hash matched after pull-back; controlled content filter,
  OOPIF, Wasm and renderer seccomp passed on the TECNO LH7n secondary user.
- Fail-closed development-signed variants: missing, empty and corrupt
  `proto_config.pb2` aborted startup with `IllegalStateException`; missing
  locale/base rulesets did not produce a page-level failure in the reachable
  first-run state and are reported as not run, not as a pass.
- Reproducibility: Config is 22/22 byte-identical in independent directories;
  a full browser APK has not been proven bit-for-bit reproducible.

### Exact `.15` runtime check (2026-12-26)

Device: TECNO LH7n, Android 14 (API 34), arm64-v8a; test device, user 0.
The tested APK SHA-256 matched the published APK exactly
(`8002e3d86db84f4e2a32eafbf2b97df3f366c4a472a50926a0d07aff69ebef42`).

- Install/update: `.15` installed over `.14` in secondary user 10; version
  changed from `159.0.8154.58.14` to `159.0.8154.112.15`, `firstInstallTime`
  remained `2026-12-09 17:12:48`, and the installed APK hash matched the
  published APK.
- Launch: `tests/runtime-smoke.sh` installed the exact APK in user 0, verified
  the pulled-back installed hash, resolved and launched
  `app.graphitebrowser.android/com.google.android.apps.chrome.Main`, and
  recorded process evidence.
- Controlled content filter: two controls executed (`control1=true`,
  `control2=true`), `adScriptLoaded=false`; the server received both control
  requests and no `/ads/cbr.js` request; CDP reported
  `blockedReason=subresource-filter`.
- OOPIF/site isolation: `localhost`, `lvh.me` and `localtest.me` iframes
  appeared as three separate iframe targets; the same-site iframe remained in
  the main target's frame tree.
- Wasm/sandbox: a minimal WebAssembly module instantiated; the main browser
  process and privileged process used UID `10345`, while sandboxed renderer
  UIDs were distinct (`90000`, `90001`) with `NoNewPrivs: 1`, `Seccomp: 2` and
  four seccomp filters.

Not run on `.15`: regional ruleset selection, full tracker matrix, BFCache,
network capture, explicit DrumBrake/Liftoff/TurboFan tier labels, MTE and a
`localStorage` data-marker migration check. These are not inferred from `.14`
or earlier results. The sanitized machine-readable record is
`docs/audit/RUNTIME-159.0.8154.112.15.json`; raw smoke and CDP reports are kept
outside the public repository in the review archive.

## Previous `.13` release (historical)

- APK SHA-256: `2c611876b671ca6cd7cb4996611e6c1c459d2fb208703a6ac6188704e70cbdac`
- APK size: `355478110` bytes
- Package: `app.graphitebrowser.android`
- versionName/versionCode: `158.0.8127.107.13` / `812712004`
- minSdk/targetSdk: `34` / `36`; ABI: `arm64-v8a`
- Production signer SHA-256:
  `78300c8b338df29a4f984d38af13fce1ca02bc8e3c57da633961b3a4c7253e1a`
- Config: schema `228`, resource revision `2026-12-08.2`, 22 assets (published `.13`)

- Build commit/tag: `e04907925e42de3e31bf8dbacd3e73cc1657fbd9` /
  `v158.0.8127.107.13`
- Source archive SHA-256:
  `8ea5651539c4f1d85e0af015209de0e7453cc7182b2ca6a0064e1dea7d9b6f73`
- Manifest SHA-256:
  `8344fcb434fe42be2b93ebffe37dafba1f61829031862e0e231cd7c8ded269d3`
- Public release assets at publication: the APK, source archive and
  `release-manifest.json`; the legacy `RELEASE-NOTES.md` and `SHA256SUMS` assets
  were later removed. GitHub also provides the tag's **Source code
  (zip/tar.gz)** archives.
- VirusTotal report:
  <https://www.virustotal.com/gui/file/2c611876b671ca6cd7cb4996611e6c1c459d2fb208703a6ac6188704e70cbdac>.
  This is an external reputation check keyed by the APK SHA-256. Results can
  change over time and are not part of the signed artifact; VirusTotal does not
  replace signature, manifest, source archive or Config verification.
- Authoritative metadata: `release-manifest.json` plus a visible **Release
  verification** summary and a hidden `GRAPHITE-RELEASE-METADATA` block in the
  release notes. The manifest records the build commit, APK/source hashes,
  package, versionCode, minSdk, ABI, signer, Config schema/revision and all 22
  Config asset hashes.
- Release verifier: `scripts/verify-published-release.sh` verifies the
  manifest, source archive against the tag commit, APK signature/identity,
  Config assets and the pinned package/certificate. It fails closed if the
  manifest or source archive is missing. Legacy `SHA256SUMS` and `RELEASE-NOTES.md`
  files are checked only when present. The metadata-only path remains for
  older releases that do not carry the sidecar files.
- Negative tests: `tests/published-release-checks.sh` covers full-release and
  APK-only metadata paths, including missing manifest/source, unexpected
  files, missing metadata, wrong APK hash, versionCode, Config asset hash,
  Config revision, minSdk, missing asset and tag mismatch.
- GitHub Actions: the
  [repository checks](https://github.com/DenDizirik/graphite-browser-android/actions/workflows/repository-checks.yml)
  and
  [release checks](https://github.com/DenDizirik/graphite-browser-android/actions/workflows/release-checks.yml)
  workflows run for the current release commit.
- Runtime: exact `.13` checks passed for controlled content filtering, OOPIF,
  Wasm instantiation and renderer seccomp on the TECNO LH7n secondary profile;
  regional selection, tracker-matrix, network capture and MTE were not
  repeated. See the section below and
  `docs/testing/PRODUCTION-RUNTIME.md`.
- Reproducibility: Config is 22/22 reproducible; a full browser APK has not
  been proven bit-for-bit reproducible. See `docs/REPRODUCIBILITY.md`.
- Signing: key custody and independent authenticity checks are described in
  `docs/SIGNING.md`.

### Exact `.13` runtime check (2026-12-09)

Device: TECNO LH7n, Android 14 (API 34), secondary user `10`. The installed APK
was pulled back and its SHA-256 matched the published APK exactly
(`2c611876...`); the signer matched the production certificate.

- Controlled content filter: both control scripts executed, `/ads/cbr.js` did
  not execute, and CDP reported `blockedReason=subresource-filter`.
- OOPIF: the same-site iframe stayed in the main frame tree; `localhost`,
  `lvh.me` and `localtest.me` cross-site iframes were separate targets.
- Wasm: a minimal module instantiated successfully under the default policy.
- Sandbox: renderer UIDs were distinct (`1090300`–`1090306`), with
  `NoNewPrivs: 1` and `Seccomp: 2`.

Not repeated: regional ruleset selection, the full tracker matrix, JIT tier
labels, network capture and MTE. These are not claimed as `.13` results.

A separate local development build from the fail-closed patch was also tested:
removing `proto_config.pb2` from a test APK produced a fatal
`IllegalStateException: missing bundled proto_config.pb2` at startup, and the
About resource string was `Config schema version`. That build is not the
published `.13` APK and is not a release artifact.

The `.14` runtime checks above cover the exact signed `.14` APK; regional
ruleset selection, the full tracker matrix, network capture and MTE were not
repeated, and these results do not cover `.15`.

## Automated release verification

- `scripts/audit-apk-elf.py` audits the shipped AArch64 `libchrome.so` and
  linker library in the signed APK: ELF64/AArch64, no writable+executable
  `LOAD` segment, non-executable GNU stack, `GNU_RELRO`, immediate binding
  (`BIND_NOW`/`DF_1_NOW`) and AArch64 BTI. It is binary evidence, not a runtime
  exploit test, and runs in both `verify-release.sh` and
  `verify-published-release.sh`. The audit passed on the published `.15` APK.
- `verify-release.sh` and the published verifier require APK Signature Scheme
  v3, the pinned production certificate, pinned package/certificate/minSdk from
  the tag's `config/upstream.json`, and exactly arm64-v8a native code.
- The published verifier recomputes the source `source_key` from the source
  archive and matches it to the release manifest, binds the archive Config lock
  hash to `vanadium_config.source_lock_sha256`, and checks hidden release-note
  metadata when present. Provenance blocks are validated against the archive's
  Graphite and Vanadium patch series.
- `scripts/publish-release.sh` stages the exact upload set, generates and
  verifies `provenance.intoto.json`, and refuses publication unless the signed
  APK hash, signer, tag commit and release metadata agree. `RELEASE-NOTES.md`
  and `SHA256SUMS` are no longer generated or uploaded; the release body is
  written from a local `release-body.md` file outside the asset set.
- `provenance.intoto.json` is an in-toto statement with an SLSA v1-shaped
  predicate and subjects for the APK, source archive and manifest. It is
  self-recorded by the local build/signing pipeline and binds the release to
  its pinned patch/Config/toolchain inputs; it is not a hosted builder or
  Sigstore/SLSA L2/L3 attestation by itself.
- `.github/workflows/release-attestation.yml` downloads a published release,
  runs the public verifier, and creates GitHub-signed attestations via
  `actions/attest` for the release assets (release-verification predicate) and
  for the APK SBOM from the release tag. This attests that GitHub Actions
  verified those exact bytes; it does not claim that GitHub Actions built the
  APK. The workflow also runs on each published release.
- On 2026-12-26 workflow run `51993322969` verified the published `.15` release
  and created both GitHub attestations. `gh attestation verify` succeeded for
  the release-verification predicate
  (`https://github.com/DenDizirik/graphite-browser-android/attestations/release-verification/v1`)
  and the SBOM predicate (`https://cyclonedx.org/bom`). The `.15` release
  predates the local `provenance.intoto.json` asset; future releases publish it.
  Verify with:
  ```bash
  gh attestation verify <asset> --repo DenDizirik/graphite-browser-android \
    --predicate-type https://github.com/DenDizirik/graphite-browser-android/attestations/release-verification/v1
  gh attestation verify <apk> --repo DenDizirik/graphite-browser-android \
    --predicate-type https://cyclonedx.org/bom
  ```
- `.github/workflows/scorecard.yml`, `.github/workflows/zizmor.yml`,
  `.github/dependabot.yml` and Harden-Runner egress auditing strengthen CI
  supply-chain checks; all workflow actions are pinned by commit SHA.
- `.github/workflows/release-checks.yml` downloads every published asset and
  the release body, checks that the body names the manifest APK hash and the
  VirusTotal report, then runs `scripts/verify-published-release.sh` against
  the downloaded files.
- The tested APK is the distributed APK: the verifier hashes the downloaded
  APK and compares it with `release-manifest.json`, the body metadata and the
  tag commit. A local build or a copy elsewhere is not accepted as evidence.
- Provenance is recorded in `release-manifest.json` and the hidden
  `GRAPHITE-RELEASE-METADATA` block: build commit, source-lock hash, Config
  schema/revision, APK/source hashes and signer. New builds also record a
  `provenance` block with Graphite and Vanadium patch-series hashes, the
  toolchain-identity hash and the Config lock hash. The `.15` release predates
  that block; its absence is explicitly reported as legacy by the verifier,
  not inferred as a pass.
- No independent hosted-builder SLSA attestation is created by this repository
  because the Chromium/APK build runs on the dedicated build host outside
  GitHub Actions. The local `provenance.intoto.json` is self-recorded, and the
  GitHub `release-attestation` workflow separately attests verification of the
  published assets and the SBOM; neither is labeled as build provenance from
  GitHub Actions. A future self-hosted Actions build workflow could produce a
  hosted-builder attestation, but it is not claimed here.

## Evidence levels

- **Source evidence:** Git tag contents, pinned Chromium/Vanadium commits,
  downstream patch series, fixed filter lists and lock manifest.
- **Build evidence:** GN args, generated toolchain flags, build logs, Config
  reproducibility report and release metadata generation.
- **Binary evidence:** APK signature, package/version identity, hashes, ABI,
  minSdk and embedded Config resources.
- **Runtime evidence:** device observations from earlier builds/test packages;
  these are not attributed to `.15` unless explicitly stated.

Tag/metadata agreement and APK hashes do not prove that the binary is
bit-for-bit reproducible from source. No such claim is made.

## Artifact verification

For the public release the tooling verifies:

- APK package, version name/code, minSdk and arm64-v8a ABI;
- APK Signature Scheme v3 and the pinned production certificate;
- APK SHA-256 and size against the release metadata block;
- all 22 self-built Config assets, their SHA-256 and sizes;
- embedded Config revision and schema version;
- tag commit against the metadata build commit;
- source-lock SHA-256 against the lock file at that tag.

The metadata is authoritative for the release identity. It does not prove
binary reproducibility.

## Source and patch verification

- Vanadium tag object/signature and pinned commit;
- Vanadium patch count and patch-series hash;
- Chromium commit ancestry;
- Graphite patch series and SHA256SUMS;
- final tree identity after re-applying the patch series.

## Build verification

- GN args: official build, CFI, arm64-only, release mode;
- compiler flags for CFI, LTO, stack protector, stack-clash protection,
  zero-initialized locals and `-fwrapv`;
- V8 sandbox defines;
- no CFI-disabling override;
- fixed filter-list lock and per-file hashes, generated Config manifest, and source-archive list verification;
- `protoc` decode of `proto_config.pb2` and `ruleset_converter` parse of every
  ruleset.

## Historical `.12` Android 14 checks (not `.13`)

These checks used the earlier `.12` build in a secondary Android 14 profile;
they were not repeated on `.13`.

- Production `.12` (`versionCode 812711904`) installed over `.11`;
  `firstInstallTime` remained `2026-12-07 04:41:36`.
- A `localStorage` marker written through Chrome DevTools survived a
  same-version `adb install -r` and was still readable after relaunch.
- A production `.12` APK re-signed with the development key was rejected:
  `INSTALL_FAILED_UPDATE_INCOMPATIBLE: Existing package signatures do not
  match newer version`. The installed production package was unchanged.
- With app locale `bg-BG`, the browser selected `unindexed_ruleset_bulgaria`
  (7,433 bytes) and blocked `ads2native.com` and `hdvmyo.com` while a control
  loaded. Those domains occur only in the Bulgarian asset among the 21 fixed
  source lists. See `docs/audit/REGIONAL-FILTER-RUNTIME.md`.
- Obtainium 1.7.5 was exercised live but its GitHub add flow did not complete;
  the GitHub API itself returned the `.9` release and five assets from the
  device. No Obtainium-driven update is claimed. See `docs/OBTAINIUM.md`.

## Historical `.9` runtime evidence

These results are from the earlier `.9` build on an Android 14 arm64 device;
they are not `.13` runtime evidence.

- production-signed APK installed over the unpublished `.8` candidate;
- `firstInstallTime` preserved, versionCode advanced to `812711604`;
- browser launched without a fatal exception in the sampled logcat;
- sandboxed renderers ran under isolated UIDs (`90100`, `90102`) distinct from
  the app UID (`10327`);
- `NoNewPrivs: 1`, `Seccomp: 2`, four filters in each sandboxed renderer;
- `chrome://components` showed 15 components, including CRLSet 10973, all marked
  up-to-date; a manual CRLSet check changed the status `Up-to-date` → `Checking`
  → `Up-to-date` with no version change;
- the About page showed application version `158.0.8127.107.9`, official
  Vanadium Config version `228`, and content-filter rules version `812711604`;
- the APK contained `vanadium_config_version` with value `228`.

### Controlled subresource-filter test (joint audit)

The joint audit report records a loopback test on the installed `.9` APK:

1. A temporary local HTTP server was exposed to the device with
   `adb reverse tcp:<port> tcp:<port>`.
2. The test page loaded two control scripts and one ad-path script,
   `/ads/cbr.js`.
3. Both control scripts executed. The server received both control requests.
4. The server received no request for `/ads/cbr.js`.
5. CDP `Network.loadingFailed` for `/ads/cbr.js` reported
   `blockedReason=subresource-filter`.
6. A second test served identical JavaScript at `/control/cbr.js`,
   `/ads/cbr.js` and `/control/cbr-again.js`; both controls executed and the
   ad path was blocked.
7. A minimal WebAssembly module instantiated successfully; this does not
   identify the execution tier.

This confirms one controlled base subresource-filter case independent of the
router/provider ad blocker. It does **not** establish full tracker coverage,
regional list selection, or fresh-profile behaviour. The repeatable procedure
and fixtures are in `tests/runtime-content-filter.md`.

### Cross-site OOPIF test (joint audit)

A page on `127.0.0.1` embedded a same-origin iframe and a `localhost` iframe.
CDP `Target.setAutoAttach` reported a separate iframe target for the cross-site
frame. `Page.getFrameTree` showed the same-site child in the main target. This
confirms out-of-process behaviour for this cross-site pair. Same-site frames
remaining in the main renderer tree is expected site-isolation behaviour, not a
regression.

### Tracker filter test

A local page loaded four known tracker scripts: Facebook `fbevents.js`, Google
Tag Manager `gtag/js`, Google Ads `pagead/id` and Twitter `uwt.js`. CDP
reported `blockedReason=subresource-filter` for all four, with empty
`errorText`. The page itself loaded, so this is the browser filter rather than a
router/provider DNS failure. This is a four-URL sample, not full tracker-list
coverage.

### Fresh-profile check

A second Android user (`user2`, id 10) had Graphite `.9` installed but not yet
launched (`notLaunched=true`). The controlled content-filter test was repeated
there with two controls and `/ads/cbr.js`; both controls executed, the ad path
was absent from the server log, and CDP reported
`blockedReason=subresource-filter`.

The expanded OOPIF page used three cross-site hosts, all resolving to
`127.0.0.1`: `localhost`, `lvh.me` and `localtest.me`. CDP reported three
separate iframe targets; the same-site iframe remained in the main frame tree.

### JITless and Wasm

The default **JavaScript JIT** setting was **Don't allow sites to use
JavaScript JIT**. A minimal Wasm module instantiated successfully under that
default policy. A site exception for `127.0.0.1` was added, appeared under
**Allowed (1)**, and was removed again.

A separate local test build added `GraphiteWasm` logging. It verified:

- default JITless execution through DrumBrake, including a direct interpreter
  execution line and `wasm_bounds_checks=1`;
- Liftoff code publication and dynamic TurboFan tier-up when JIT was allowed;
- matching arithmetic results for the same Wasm fixture.

The published APK contains no instrumentation. An earlier production `.9` run
also showed the per-site exception changing the same 50M loop from seconds to a
few hundred milliseconds. A repeated exception test on the separate test
package did not persist the site rule in that package's profile; the exact tier
labels therefore come from the instrumented build, and the test-package
exception-persistence limitation is recorded separately.

### Regional language

With the app locale set to `de-DE`, `navigator.languages` became `["de-DE"]` and
the loopback request carried `Accept-Language: de-DE,de;q=0.9`. The decoded
self-built `proto_config.pb2` contains `unindexed_ruleset_germany` with
condition `language: "de"`. The `.10` review cycle later observed the selected
asset through test-only logging and controlled loopback blocking; see
`docs/audit/REGIONAL-FILTER-RUNTIME.md`.

Not verified for `.9`:

- full tracker-list coverage beyond the four-script sample;
- direct observation of the selected regional ruleset asset;
- MTE on MTE-capable hardware;
- a broader navigation/process-swap matrix beyond the recorded cases;
- complete seccomp policy coverage for process types not present in the build;
- a second independent clean build and bit-for-bit build reproducibility (one clean 159 build was performed);
- component payload file hashes (the public-key signature was verified; the
  unpacked payload hashes remain in app-private storage).

The exact Wasm tier, direct DrumBrake execution and a real signed component
download are now covered by the instrumented test build and are described in
`docs/HARDENING.md`, `docs/COMPONENTS.md` and the review evidence, not by the
production APK's own logging.

## Runtime test limitations

The device test network uses a router/provider ad blocker, so the loopback test
above is important: it isolates the browser's own filter from the network
filter. The production build does not accept test-only host-resolver or proxy
switches. The loopback test used a temporary reverse port and was closed
afterwards. It does not cover regional list selection, a fresh profile, or a
tracker-specific rule set.

## Reproduce

```bash
scripts/verify-release.sh
tests/static-checks.sh
```

Release-specific evidence is recorded in the public release metadata block
and the local review bundle, not inferred from this document.
