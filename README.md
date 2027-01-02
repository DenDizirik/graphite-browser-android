<p align="center">
  <img src="icon.png" width="132" alt="Graphite logo">
</p>

<h1 align="center">Graphite</h1>

<p align="center">
  <a href="https://github.com/DenDizirik/graphite-browser-android/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/DenDizirik/graphite-browser-android?display_name=tag&sort=semver"></a>
  <a href="LICENSE"><img alt="License" src="https://img.shields.io/badge/license-GPL--2.0--only-blue"></a>
  <a href="BUILDING.md"><img alt="Android" src="https://img.shields.io/badge/Android-14%2B-green"></a>
</p>

<p align="center">
  <a href="https://github.com/DenDizirik/graphite-browser-android/releases">GitHub Releases</a> ·
  <a href="docs/ARCHITECTURE.md">Architecture</a> ·
  <a href="docs/HARDENING.md">Hardening</a>
</p>

<p align="center">
  <a href="https://apps.obtainium.imranr.dev/redirect?r=obtainium%3A%2F%2Fapp%2F%257B%2522id%2522%253A%2522app.graphitebrowser.android%2522%252C%2522url%2522%253A%2522https%253A%252F%252Fgithub.com%252FDenDizirik%252Fgraphite-browser-android%2522%252C%2522author%2522%253A%2522DenDizirik%2522%252C%2522name%2522%253A%2522Graphite%2522%257D"><img src="https://raw.githubusercontent.com/ImranR98/Obtainium/c570dccb097e7d5593234c369a359b730a128d5a/assets/graphics/badge_obtainium.png" width="176" alt="Get Graphite on Obtainium"></a>
</p>



## What Graphite is

Graphite is [Vanadium](https://github.com/GrapheneOS/Vanadium) adapted to run
on regular Android phones.

<table>
  <tr>
    <td><img src="docs/screenshots/home.png?v=2" width="260" alt="Graphite new tab"></td>
    <td><img src="docs/screenshots/browsing.png?v=2" width="260" alt="Graphite browsing"></td>
    <td><img src="docs/screenshots/permissions.png" width="260" alt="Graphite site permissions"></td>
  </tr>
</table>

## Security and privacy

<details>
<summary><strong>What’s ported from Vanadium</strong></summary>

- **Compiler hardening:** CFI, ThinLTO, stack protector, stack-clash protection,
  zero-initialized locals, V8 sandbox and BTI.
- **JITless by default:** JavaScript runs without a JIT. WebAssembly uses the
  DrumBrake interpreter with bounds checks. Sites can be granted a JIT exception.
- **Site isolation:** Origin-keyed SiteInstances, out-of-process frames,
  isolated renderer UIDs, `NoNewPrivs` and seccomp. Back/forward cache (BFCache)
  preserves isolation when restoring a page.
- **Telemetry off by default:** Metrics, crash uploads, variations, domain
  reliability, Omaha update checks and component-updater pings are disabled.
  Signed security components use Chromium's Google endpoints in Graphite.
  See the [network audit](docs/NETWORK-AUDIT.md).

</details>

<details>
<summary><strong>What can’t be ported</strong></summary>

- The GrapheneOS system allocator (`hardened_malloc`) and its kernel and SELinux
  hardening, including system-level restrictions on dynamic code execution.
- GrapheneOS integration with verified boot and its OS and app update system.
- GrapheneOS APIs for connectivity checks and coarse location. Graphite uses
  Android fallbacks where available.

</details>

### Why isn't the ad blocker more aggressive?

Graphite uses the same built-in ad blocker as Vanadium. It blocks ads and trackers using Chromium's own subresource filter, without any extra filtering engines or JavaScript injection, keeping the browser's attack surface small.

See: [How Vanadium blocks ads](https://discuss.grapheneos.org/d/19619-ad-blocking-in-vanadium/18), [Content blocking and attack surface](https://rknf404.github.io/chromium-hardening-guide/#content-blocking).

### Why no extensions?

Extensions add a lot of attack surface, can weaken site isolation and make your browser easier to fingerprint.

See: [Extensions in Vanadium](https://discuss.grapheneos.org/d/13520-extensions-on-vanadium/1), [GrapheneOS on extension support](https://grapheneos.org/features#:~:text=Extension%20support%20isn%27t%20planned,as%20part%20of%20the%20browser), [How extensions weaken site isolation](https://news.ycombinator.com/item?id=47051694#:~:text=Extensions%20greatly%20weaken%20site%20isolation,Android%20accessibility%20service%20apps.), [Security risks of extensions](https://rknf404.github.io/chromium-hardening-guide/#:~:text=extensions%20are%20always%20bad).


### Why Chromium instead of Firefox?

On Android, Firefox's engine (GeckoView) still falls behind Chromium when it comes to sandboxing and site isolation.

See: [GrapheneOS on Gecko-based browsers](https://grapheneos.org/usage#:~:text=Avoid%20Gecko%2Dbased%20browsers%20like%20Firefox%20as%20they%27re%20currently%20much%20more%20vulnerable%20to%20exploitation%20and%20inherently%20add%20a%20huge%20amount%20of%20attack%20surface), [IronFox's security limitations](https://ironfoxoss.org/docs/limitations/#:~:text=it%20should%20be%20noted%20that%20Firefox%2Dbased%20web%20browsers%2C%20including%20IronFox%2C%20have%20security%20deficiencies%20when%20compared%20to%20Chromium), [Firefox vs. Chromium on Android](https://rknf404.github.io/chromium-hardening-guide/BROWSER_SELECTION/#:~:text=Firefox%20based%20browsers%2C%20especially%20on%20Android%2C%20have%20terrible%20security).

## Security update delays

| Public release | Chrome for Android | Delay after Chrome | Vanadium | Delay after Vanadium |
| --- | --- | --- | --- | --- |
| [159.0.8154.112.15](https://github.com/DenDizirik/graphite-browser-android/releases/tag/v159.0.8154.112.15) | 159.0.8154.112 | 1d 7h 17m | 159.0.8154.112.0 | 1d 2h 7m |
| [159.0.8154.58.14](https://github.com/DenDizirik/graphite-browser-android/releases/tag/v159.0.8154.58.14) | 159.0.8154.58 | 12h 41m | 159.0.8154.58.0 | 9h 53m |
| [158.0.8127.107.13](https://github.com/DenDizirik/graphite-browser-android/releases/tag/v158.0.8127.107.13) · **Initial release** | 158.0.8127.107 | 7d 0h 44m | 158.0.8127.107.0 | 6d 21h 23m |

## Known limitations

- **Filter and Config updates require a new release:** GrapheneOS Vanadium
  ships a separate `app.vanadium.config` APK, so its content-blocking lists and
  Config data can update independently of the browser. Graphite does not ship a
  separate Config APK: EasyList, EasyPrivacy, Anti-Adblock, regional rulesets
  and Config feature data are compiled into the signed browser APK. New lists
  or Config changes therefore arrive only with a new Graphite APK/release.
  Signed security components such as CRLSet and PKI metadata still use
  Chromium's Component Updater.
- **Component updates:** Graphite contacts Chromium’s HTTPS update service
  directly for signed security components. Google can see the client IP.
  See the [network audit](docs/NETWORK-AUDIT.md).
- **Fingerprinting:** The protection strategy is still being developed.
  Graphite and Vanadium will have different fingerprints because Vanadium
  targets Pixel devices only, while Graphite supports a wider range of Android
  devices.
  [See discussion](https://discuss.grapheneos.org/d/11183-vanadium-on-other-os-planned/5).

## Credits

Graphite is built on the work of the Chromium and GrapheneOS Vanadium
communities. Content-blocking data comes from the EasyList authors and regional
list maintainers. License details and the project's SPDX identifiers are in
[LICENSE](LICENSE), [NOTICE](NOTICE), [LICENSES](LICENSES/) and
[LICENSES/THIRD_PARTY-NOTICES.md](LICENSES/THIRD_PARTY-NOTICES.md).

Graphite is an independent project and is not affiliated with, endorsed by, or
sponsored by GrapheneOS, Google or the Chromium project.
