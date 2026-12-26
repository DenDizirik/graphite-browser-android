# Security policy

Graphite is a Vanadium-derived Android browser. It is not a GrapheneOS
security-equivalent and does not provide GrapheneOS verified boot, kernel
hardening or the GrapheneOS app-update trust model.

## Reporting vulnerabilities

Report suspected vulnerabilities privately through
[GitHub security advisories](https://github.com/DenDizirik/graphite-browser-android/security/advisories/new).

Do not open a public issue for a vulnerability and do not include signing keys,
passwords, tokens, cookies or device identifiers in reports. A useful report
contains the affected Graphite version, device/Android details needed to
reproduce the issue, sanitized logs and a minimal reproduction; remove private
data before attaching logs.

## Supported versions

Only the latest published Graphite release is supported. Development builds and
unpublished review candidates are provided for testing without a support
guarantee. See the [CHANGELOG](CHANGELOG.md) and
[verification record](docs/VERIFICATION.md).

## Update model and release integrity

- The browser is updated by installing a new signed Graphite APK.
- There is no browser self-updater and no in-browser filter/config updater.
- Filter lists and feature flags are bundled in the signed APK.
- The 22 Config resources are compiled by Graphite from fixed local filter lists
  with the original Vanadium tools. The official Config APK is not installed,
  queried at runtime, or embedded as a byte copy.
- Published releases are signed with the production certificate whose SHA-256
  is pinned in `config/upstream.json`. Release tooling refuses
  development-signed builds and certificates that do not match the pinned
  production certificate.
- Each release publishes the signed APK, corresponding source archive, release
  manifest, release notes and `SHA256SUMS`. The tag and manifest identify the
  build commit and source inputs; they do not prove bit-for-bit binary
  reproducibility. See [docs/REPRODUCIBILITY.md](docs/REPRODUCIBILITY.md).
- The production signing key is not stored in the repository.

## Network behavior and components

Graphite adds no telemetry, analytics, crash upload or remote Config service.
Telemetry and component-updater pings are disabled by Vanadium's patches.
Signed Chromium security components (for example CRLSet and PKI metadata) still
use Chromium's HTTPS component service, which can expose the client IP to
Google. This differs from Vanadium's proxy path. See
[docs/NETWORK-AUDIT.md](docs/NETWORK-AUDIT.md).

## Scope and limitations

Graphite inherits Vanadium's Chromium hardening, including CFI, ThinLTO, stack
protection, JITless JavaScript by default, WebAssembly via DrumBrake, site
isolation, isolated renderer processes and seccomp. Graphite's downstream
patches change application identity, branding, compatibility, single-APK Config
delivery and About-page version reporting; they do not add telemetry or weaken
the inherited hardening.

On standard Android, Graphite cannot provide GrapheneOS system allocator,
kernel/SELinux, verified boot or OS update guarantees. MTE depends on device
hardware and kernel support. The full threat model and remaining unverified
areas are documented in [docs/THREAT-MODEL.md](docs/THREAT-MODEL.md).

## Safe Browsing and fingerprinting

Graphite does not enable Safe Browsing by default; it follows Vanadium's
setting because the feature is a no-op without Play Services and the local
database backend is not implemented. Graphite inherits Vanadium's
fingerprinting-related policies and does not claim complete anti-fingerprinting.
See [docs/FINGERPRINTING.md](docs/FINGERPRINTING.md).

## Extensions

Graphite does not support browser extensions. This follows Vanadium's approach
because extensions increase attack surface and can weaken site isolation and
fingerprinting resistance. Requesting an extension or Play Store integration is
not a supported security-hardening path.
