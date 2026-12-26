# Threat model

This document states what Graphite is expected to protect and where its
boundaries are. It describes the current design, not a claim that every
control has been independently proven. Evidence levels and remaining test gaps
are recorded in [`VERIFICATION.md`](VERIFICATION.md), [`HARDENING.md`](HARDENING.md)
and [`testing/README.md`](testing/README.md).

## Scope and assumptions

Graphite is a browser APK for standard Android 14+ (`minSdk 34`) on
`arm64-v8a` devices. It applies the complete pinned Vanadium patch series and
a small downstream patch series, then compiles Config resources from fixed
filter-list inputs and bundles them into the signed APK.

The OS is assumed to enforce the Android application sandbox, SELinux and
per-process seccomp policy as designed on the device. Graphite does not provide
GrapheneOS kernel/SELinux/allocator hardening, verified boot or OS update
metadata. A compromised operating system, bootloader or signing host is outside
the browser's ability to protect against.

## Assets

- Browser user data: cookies, history, saved site data, credentials entered on
  pages and downloaded files.
- Page content and active renderer processes, including cross-site frames.
- Browser process integrity, native memory safety and the Android application
  sandbox boundary.
- Release integrity: published APK bytes, update identity (package ID and
  signing certificate), source correspondence and build provenance metadata.
- Signing key custody and the release host outside the repository.

## Adversaries and trust boundaries

### Remote web content

Untrusted HTML, JavaScript, WebAssembly and parser inputs are hostile. The
primary controls are Chromium's process model and sandbox, origin-keyed
SiteInstances, OOPIF, V8 sandbox/CFI, JITless execution by default and bundled
subresource filtering. Renderer compromise is expected to remain inside the
renderer/seccomp boundary; this is not tested with exploit payloads.

### Network attacker

An attacker on the network can observe or modify unencrypted traffic and can
block or delay updates. Graphite relies on TLS, Android's trust store and
Chromium's network stack. It is not an anonymity network and does not claim to
hide IP address, DNS metadata or TLS metadata. Certificate revocation data and
other security components are downloaded through Chromium's signed component
updater; failure to fetch them does not disable certificate validation.

### Malicious or compromised update/source

Graphite has no self-updater. A user updates by installing a later APK from
GitHub Releases or Obtainium. Android accepts an update only when the package
ID matches and the APK is signed by the pinned production certificate (or a
future compatible lineage). The source tree, patch series and fixed filter
lists are pinned by `config/upstream.json`, patch checksums and
`config/filter-lists.lock.json`. Tag and manifest checks detect substitution,
but they do not prove that a binary was built from those sources bit-for-bit;
no full-APK reproducibility claim is made.

### Supply chain

Upstream Chromium and Vanadium inputs are pinned to commits/tags and the signed
Vanadium tag is verified against a pinned GrapheneOS allowed-signers file.
Graphite's own patches are checksummed and the final tree is checked against
the pinned patch series. Build tools and Android SDK/JDK components are
identified by the build record. Downloaded prebuilt toolchains are inherited
from the pinned Chromium/Vanadium build setup; their full supply chain is not
independently audited here. GitHub Actions use full-commit-pinned actions and
read-only permissions; builds are not performed in GitHub Actions, so no
GitHub artifact-attestation or Sigstore provenance claim is made.

### Local attacker with device access or adb

An attacker with unlocked bootloader, root, adb install authority or the user's
unlock credential can modify the device or install a different package. An
attacker with the production signing key can sign updates; key custody is an
operational control documented in [`SIGNING.md`](SIGNING.md). Graphite does
not attempt to resist device-owner tampering or disable developer options.

### Extension and integration abuse

Graphite does not support MV2 or MV3 browser extensions and does not provide a
remote extension/Config channel. The single-APK model intentionally removes the
separate Config APK and its update trust path. Adding extensions, Play Store
integration or a custom update service would expand the attack surface and is
outside this threat model.

## Out of scope

- OS/bootloader/firmware compromise, malicious apps with privileged access or
  side-channel attacks on the hardware.
- Complete anti-fingerprinting, anonymity or censorship-circumvention claims.
- Full exploit testing, runtime MTE verification on unsupported hardware and
  independent proof that every vendor firmware patch is present.
- Protecting data the user intentionally sends to websites, synchronizes or
  exports outside the browser profile.
- Legal or trademark guarantees beyond the repository's license and NOTICE.

## Security objectives and evidence boundaries

| Objective | Implemented control | Evidence and limit |
| --- | --- | --- |
| Prevent a compromised renderer from reading another site's data | Site isolation, OOPIF, isolated UIDs, seccomp, renderer sandbox | Recorded runtime OOPIF/seccomp checks; not a complete exploit or process matrix |
| Reduce JavaScript/WebAssembly attack surface | JITless default, DrumBrake bounds checks, site-scoped JIT exception | Runtime default and instrumented Wasm evidence; no claim of JITless security proof |
| Harden native browser code | CFI, ThinLTO, stack protector, stack-clash, zero-init locals, BTI | Source/build flags, CFI typeid metadata and ELF audit; no runtime CFI exploit test |
| Block ads/trackers without remote rules | Fixed filter-list snapshot compiled into APK; controlled local tests | 22/22 Config assets checked; controlled sample blocking, not full list coverage |
| Preserve update authenticity | Production certificate pin, v3 APK signature, versionCode monotonicity, release verifier | Verified on released APKs; signing-host custody is not technically proven |
| Preserve source provenance | Signed upstream tag, pinned commits, patch checksums, source archive and release manifest | Reproducibility of full APK not claimed; release metadata is not a transparency log |

## Residual risks

- Vulnerability classes not covered by current upstream patches, or inherited
  Chromium/Android bugs, remain possible.
- Component-updater requests still expose normal IP/TLS metadata to Google.
- Fingerprinting distinguishes Graphite from Vanadium and Chrome on the same
  device; Graphite does not claim lower entropy without measurement.
- Runtime verification of the exact current release may be incomplete; read
  [`VERIFICATION.md`](VERIFICATION.md) for what was tested on which artifact.
- A future upstream update requires patch rebasing and fresh release verification;
  old evidence is not relabeled as evidence for a new build.
