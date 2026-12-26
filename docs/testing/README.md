# Testing Graphite

The table records the latest evidence for each area. Results from older
builds are identified so reviewers can assess which checks were repeated
after the Config changes in the current release line. The exact production-APK
procedure is in [Production runtime verification](PRODUCTION-RUNTIME.md); a
build or hash check is not a runtime result.

| Area | Evidence | Result and scope |
| --- | --- | --- |
| APK and release assets | [Artifact verification](../VERIFICATION.md), [release regressions](../../tests/release-checks.sh), [published-release regressions](../../tests/published-release-checks.sh), [archive safety](../../tests/archive-safety.sh), [ELF audit parser cases](../../tests/apk-audit-checks.py) | `.15` signed APK identity, v3 signature, minSdk pin, AArch64 ELF hardening and partial exact-APK runtime smoke were verified. The published-release verifier checks the manifest/checksums, source `source_key` recomputation, source archive against the tag, APK hash, versionCode, minSdk, ABI, ELF properties and all 22 Config assets; 14 checks pass, including 12 negative cases for a partial full-release set, unexpected files and tampered metadata. GitHub attestations for `.15` release assets and SBOM were created and verified on 2026-12-26. |
| Build hardening | [Compiler and binary evidence](../HARDENING.md), [static checks](../../tests/static-checks.sh), [artifact inspection](../../tests/inspect-artifacts.sh) | CFI, ThinLTO and ELF hardening were inspected. A single clean 159 Chromium build was performed; a second independent build remains deferred. |
| Config reproducibility | [Config build](../CONFIG-BUILD.md), [verification script](../../scripts/verify-config-reproducibility.sh) | Two separate Config builds produced byte-identical copies of all 22 embedded resources. |
| Ad and tracker blocking | [Content filter](../../tests/runtime-content-filter.md), [tracker test](../../tests/runtime-tracker.md) | Earlier controlled runs tested basic ad blocking, fresh-profile behavior and four tracker scripts. The exact `.15` APK passed a controlled `/ads/cbr.js` block with two controls and `blockedReason=subresource-filter` on 2026-12-26; the full tracker matrix was not repeated. |
| Regional filtering | [Regional evidence](../audit/REGIONAL-FILTER-RUNTIME.md) | .11 exercised selection across the regional rulesets and German activation/deactivation. .12 rechecked the replacement Bulgarian ruleset and a sample block. |
| JITless and WebAssembly | [Runtime procedure](../../tests/runtime-jitless.md), [hardening evidence](../HARDENING.md) | Earlier production and instrumented builds exercised the default and site exception. Explicit WebAssembly tier labels came from the instrumented build. |
| Isolation, BFCache and seccomp | [Runtime verification](../VERIFICATION.md), [seccomp comparison](../audit/SECCOMP-COMPARISON.md) | Exact `.15` runtime check observed three cross-site OOPIF targets with the same-site frame in the main frame tree, isolated renderer UIDs, `NoNewPrivs: 1`, `Seccomp: 2` and four filters. Earlier builds exercised BFCache; full policy coverage and MTE runtime verification remain open. |
| Network and components | [Network audit](../NETWORK-AUDIT.md), [component checks](../COMPONENTS.md) | Earlier builds exercised documented network scenarios, component checks and offline behavior. The CRLSet version stayed the same during the observed check. |
| Installation and updates | [Obtainium and Android update checks](../OBTAINIUM.md), [update distribution](../UPDATES.md), [runtime smoke wrapper](../../tests/runtime-smoke.sh) | On Android 14, `.15` installed over `.14` in secondary user 10 with `firstInstallTime` preserved and matching pulled-back hash; the smoke wrapper installed/launched `.15` in user 0 with matching hash and process evidence. Live Obtainium add/update remained incomplete. |
| Update monitor and CI | [Monitor regression cases](../../tests/monitor-checks.py), [repository checks](../../tests/repository-checks.sh) | Local checks exercise same-milestone updates, Early Stable classification and a pin update awaiting public delivery. GitHub Actions [repository checks](https://github.com/DenDizirik/graphite-browser-android/actions/workflows/repository-checks.yml) and [release checks](https://github.com/DenDizirik/graphite-browser-android/actions/workflows/release-checks.yml) run for `.14`. |
| Permissions and dependencies | [Permissions](../PERMISSIONS.md), [dependency audit and SBOM](../DEPENDENCIES.md) | The APK manifest, exported components and native dependencies were inventoried. |

The scripts and synthetic pages are in [tests/](../../tests/). The
[review matrix](../audit/G-01-G-23-CLOSURE.md) links individual findings to
evidence and records the remaining limits.
