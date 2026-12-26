# Maintaining and updating Graphite

This runbook is for maintainers (human or automated) preparing a new Graphite
release. It complements [`BUILDING.md`](../BUILDING.md) and
[`docs/VERIFICATION.md`](VERIFICATION.md); it does not replace release review.
Commands assume the repository root unless stated otherwise.

## Golden rules

1. Do not guess upstream pins. Use the exact Chromium Full Stable tag and the
   matching signed Vanadium tag; verify them with `scripts/verify-upstream.sh`.
2. Keep the patch series traditional and minimal. Do not replace patches with
   bulk source edits or regex rewrites.
3. Every release needs a new `versionCode` greater than the last entry in
   `data/graphite-releases.json`. Reusing a version with different source or
   Config bytes is forbidden.
4. Production signing happens on the signing host, never on the build host or
   in CI. Never put keys, passphrases or personal paths in the repository.
5. Build artifacts and keys are never committed. A failed build/verification is
   fixed with a new version; a published tag, APK or asset is never replaced.
6. Do not weaken Vanadium hardening, add extensions, add telemetry or add a
   config/update channel to make a release pass.

## 1. Identify the upstream update

1. Check Chrome for Android **Full Stable** (not Early Stable) and the matching
   Vanadium release tag. The upstream monitor workflow runs
   `scripts/history.py update`; inspect `data/upstream-latest.json`,
   `data/security-updates.json` and `SECURITY-UPDATE-HISTORY.md` as inputs.
2. Confirm the Vanadium tag is annotated, points at the expected commit and
   passes the pinned GrapheneOS allowed-signers check:
   ```bash
   scripts/verify-upstream.sh --online
   ```
3. Record the intended new pin before editing files.

## 2. Update pins and patches

1. Edit `config/upstream.json` with the new Chromium tag/commit and Vanadium
   tag/tag object/commit, patch count and patch-series/args.gn/.gclient hashes.
   Update `chrome_android` observations only from real release data.
2. If Vanadium's patch count or args/gclient files changed, update the matching
   fields and `BUILDING.md`, `docs/ARCHITECTURE.md` and any patch-count text.
3. Rebase the four Graphite patches in `patches/` onto the new Vanadium tree
   without changing their logical scope unless a documented security reason
   requires it. Keep `patches/series` complete and update
   `patches/SHA256SUMS`:
   ```bash
   (cd patches && sha256sum *.patch > SHA256SUMS)
   ```
4. Rebuild the source state and verify both patch layers and all Vanadium
   patches:
   ```bash
   scripts/fetch-upstream.sh
   scripts/verify-upstream.sh
   scripts/source-state.py verify
   ```
   `source-state.py` re-applies the complete patch series in a temporary index
   and compares the resulting tree; never bypass a failed check.

## 3. Filter lists and Config

- Normal releases use the fixed files in `config/filter-lists/`; no list is
  fetched during a build.
- Only when intentionally changing a list or Config schema, update
  `config/filter-lists.sources.json`, fetch with
  `scripts/update-filter-lists.sh --fetch`, review licenses/attribution in
  `LICENSES/FILTER-LISTS.md`, and update the lock. A list change requires a new
  `resource_revision` and a new browser `versionCode`.
- Compile and verify Config twice independently:
  ```bash
  scripts/verify-config-reproducibility.sh
  ```
  Expected: 22 assets and manifest byte-identical across both directories.

## 4. Build, sign and verify

1. Set `GRAPHITE_EXT_VERSION` so the generated versionCode exceeds the last
   entry in `data/graphite-releases.json`. Full Chromium/APK builds run on the
   dedicated build host; this workstation/host prepares sources and signing.
2. On the build host, follow the host procedure outside the public repository
   (no keys or local paths are stored here) and run `scripts/build.sh`.
   For a transferable unsigned production build use:
   ```bash
   GRAPHITE_BUILD_UNSIGNED=1 scripts/build.sh
   ```
   The build result records version, commit, source key, Config manifest,
   toolchain identity hash and patch-series provenance.
3. Transfer the unsigned output, then on the signing host run
   `scripts/sign-apks.sh` with key paths supplied from outside the repository.
   Confirm the certificate matches `project.production_signing_cert_sha256`.
4. Run verification on the exact signed artifacts:
   ```bash
   tests/static-checks.sh
   scripts/verify-release.sh
   tests/release-checks.sh
   scripts/package-release.sh
   scripts/verify-published-release.sh <release-dir> <tag>
   ```
   `verify-release.sh` checks package/version/ABI/minSdk, v3 signature,
   production certificate pin, Config assets and ELF hardening. Runtime checks
   are separate; follow `docs/testing/PRODUCTION-RUNTIME.md` on a disposable
   profile/device (use a non-owner Android user; never test on the owner's
   primary phone profile without explicit approval). Automated CDP steps are in
   `tests/cdp-runtime-check.mjs`; a safe device smoke wrapper is in
   `tests/runtime-smoke.sh`. If no device/emulator is available, record the
   checks as **NOT TESTED**, not as passes.

## 5. Publish after approval

Publication is a separate, explicitly approved step:

```bash
GRAPHITE_PUBLISH_CONFIRM=YES scripts/publish-release.sh
```

This stages and re-verifies the exact upload set, creates the annotated tag
`v<version>` at the build commit and publishes APK, source archive, manifest,
notes and checksums. Never force-move a published tag or replace an asset. If a
release is wrong, prepare a new `versionCode`.

After publication:

- update `CHANGELOG.md`, `KNOWN-LIMITATIONS.md`, `docs/HARDENING.md`,
  `docs/VERIFICATION.md`, `docs/testing/PRODUCTION-RUNTIME.md`, README and
  `data/` with the actual release facts and evidence;
- set the `release-checks` workflow default tag to the new tag and trigger it:
  ```bash
  gh workflow run release-checks.yml -f tag=v<version>
  ```
- commit documentation separately from the release tag commit when following
  the existing history convention.

## Release checklist

- [ ] Exact Chromium Full Stable and signed Vanadium tag verified.
- [ ] `config/upstream.json` and patch series/checksums updated.
- [ ] `scripts/source-state.py verify` passes on the patched tree.
- [ ] Config reproducibility passes; license lock reviewed if lists changed.
- [ ] New `versionCode` is greater than every recorded release.
- [ ] Production-signed APK verified for identity, ABI, minSdk, v3 signature,
      pinned certificate, Config hashes and ELF hardening.
- [ ] `tests/static-checks.sh`, release regression tests and source archive
      checks pass.
- [ ] Runtime verification performed on the exact signed APK and documented,
      or explicitly listed as not run.
- [ ] Release notes follow the repository format and include no unverified
      claims.
- [ ] Publication explicitly approved; tag and assets never replaced.
- [ ] Documentation, data and release-checks workflow updated.

## Common failure traps

- `verify-upstream.sh` fails after allowed-signers file changes: review the
  new GrapheneOS signers file and update the pinned hash only deliberately.
- `source-state.py` reports a tree mismatch: inspect the patch order/conflicts;
  do not hand-edit the Chromium tree to make it pass.
- `build.sh` refuses a reused versionCode or different Config bytes: bump
  `GRAPHITE_EXT_VERSION`, do not edit `data/graphite-releases.json` to hide it.
- `verify-release.sh` / published verifier fails on a hash or signer: replace
  nothing in a published release; rebuild and publish a new version.
- A build host toolchain change causes a full rebuild; this is expected.
  Preserve the previous output/cache until verification passes.
