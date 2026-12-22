## VirusTotal

[VirusTotal report for the arm64-v8a APK](https://www.virustotal.com/gui/file/<apk-sha256>)

## Verify with AppVerifier

1. Install [AppVerifier from Accrescent](https://accrescent.app/app/dev.soupslurpr.appverifier).
2. Copy the package name and certificate fingerprint below with the copy button.
3. Select the downloaded APK in your file manager and choose **Share → AppVerifier**.
4. Tap **Verify from clipboard** and check for **SUCCESS**.

Package name and certificate SHA-256 fingerprint:

```text
<package-name>
<certificate-sha256-fingerprint>
```

APK SHA-256:

```text
<apk-sha256>
```

Source archive SHA-256:

```text
<source-archive-sha256>
```

<!-- scripts/publish-release.sh appends the hidden release metadata block at publication time. -->
