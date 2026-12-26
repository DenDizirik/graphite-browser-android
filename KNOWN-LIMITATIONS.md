# Known limitations

Graphite is a browser-level hardening project, not an operating system. It does
not claim GrapheneOS-equivalent protection on standard Android.


1. **Independent clean Chromium build** and byte-for-byte reproducibility of the
   browser APK are not claimed. Config resources are reproducible separately.
2. **Filter and Config updates are release-bound.** GrapheneOS Vanadium ships a
   separate `app.vanadium.config` APK; Graphite does not. The 22 Config assets
   (EasyList, EasyPrivacy, Anti-Adblock, regional rulesets and Config feature
   data) are compiled into the signed browser APK. New filters or Config
   changes therefore require a new Graphite APK/release and cannot be updated
   independently. CRLSet/PKI security components still use Chromium's signed
   Component Updater.
3. **Component updater** contacts Google for signed security
   components. Pings are disabled, but update checks remain and expose normal
   IP/TLS metadata.
4. **Some Google endpoints** remain for optional sign-in, translation, Firebase
   messaging and Secure DNS. They are documented in `docs/NETWORK-AUDIT.md`.
5. **Fingerprinting protection** is still being developed. Graphite and
   Vanadium will have different fingerprints because Vanadium targets Pixel
   devices only, while Graphite supports a wider range of Android hardware.
   GrapheneOS notes that hardware-based fingerprinting will become more
   relevant as Vanadium becomes available outside GrapheneOS.
   [GrapheneOS features](https://grapheneos.org/features#vanadium)
6. **Regional ruleset switching** can use the previous ruleset for the first
   start after a language change while the asynchronous update completes.
7. **Exact production-APK runtime verification** is partial. The signed
   `159.0.8154.112.15` APK passed install/update, launch, controlled content
   filtering, OOPIF/site isolation, minimal Wasm instantiation and renderer
   sandbox/seccomp checks on the TECNO LH7n (Android 14) on 2026-12-26. Regional
   ruleset selection, BFCache, full tracker matrix, network capture, explicit
   JIT tier labels and MTE were not repeated on `.15`; earlier `.14` results
   remain historical. See `docs/testing/PRODUCTION-RUNTIME.md` and
   `docs/VERIFICATION.md`.
8. **Update discovery is manual.** Graphite has no self-updater or in-app
   update check; Obtainium or GitHub Releases must be checked by the user. See
   `docs/UPDATES.md`.
9. **Signing-key custody** is an operational control. The repository can pin
   the certificate and verify signatures, but cannot prove how backups are
   stored or who can access the signing host. See `docs/SIGNING.md`.
10. **Build provenance is not independently attested by a hosted builder.**
    The local release pipeline records `provenance.intoto.json` and manifest
    input hashes; GitHub Actions attestations verified the published `.15`
    assets and their SBOM on 2026-12-26. Those signatures attest verification
    and SBOM association, not that GitHub Actions built the APK. A
    hosted-runner SLSA build attestation would require moving the build to a
    trusted CI/self-hosted runner. See `docs/VERIFICATION.md`.
