#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# Verify a published GitHub release directory using only public artifacts.
# This is intentionally separate from the build-time verifier: it does not
# require the production keystore or a local build result.
#
# Usage: scripts/verify-published-release.sh <release-dir> [expected-tag]

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

DIR=${1:-}
TAG=${2:-}
[[ -n $DIR && -d $DIR ]] || die "usage: $0 <release-dir> [expected-tag]"
need python3
need sha256sum
need unzip

find_tool() {
    local name=$1
    if command -v "$name" >/dev/null 2>&1; then
        command -v "$name" | head -n 1
        return
    fi
    local root
    for root in "${ANDROID_HOME:-}" "${ANDROID_SDK_ROOT:-}" /usr/local/lib/android/sdk /opt/android-sdk; do
        [[ -n $root && -d $root ]] || continue
        find "$root/build-tools" -maxdepth 2 -type f -name "$name" -perm /111 2>/dev/null | sort -V | tail -1
    done
}

APKSIGNER=$(find_tool apksigner | head -n 1)
AAPT2=$(find_tool aapt2 | head -n 1)
[[ -n $APKSIGNER && -x $APKSIGNER ]] || die "apksigner not found or not executable: ${APKSIGNER:-missing}"
[[ -n $AAPT2 && -x $AAPT2 ]] || die "aapt2 not found or not executable: ${AAPT2:-missing}"

MANIFEST="$DIR/release-manifest.json"
mapfile -t APKS < <(find "$DIR" -maxdepth 1 -name 'Graphite-*-arm64-v8a.apk' -print)
[[ ${#APKS[@]} -eq 1 ]] || die "expected exactly one arm64-v8a APK, found ${#APKS[@]}"
APK=${APKS[0]}
SOURCE=$(find "$DIR" -maxdepth 1 -name '*-source.tar.xz' -print -quit)

# A full release publishes the APK, source archive and manifest together. A
# partial set must fail closed; the metadata-only path is only for releases
# that carry none of the full-release sidecars. Legacy SHA256SUMS and
# RELEASE-NOTES.md assets are optional and checked only when present.
if [[ -f $MANIFEST || -n $SOURCE || -f $DIR/SHA256SUMS ]]; then
    [[ -f $MANIFEST && -n $SOURCE ]] \
        || die "release set is incomplete: manifest and source archive must be published together"
fi

if [[ ! -f $MANIFEST && -z $SOURCE && ! -f $DIR/SHA256SUMS ]]; then
    [[ -n $TAG ]] || die "APK-only release verification requires expected tag"
    META_DIR=$(mktemp -d)
    trap 'rm -rf "$META_DIR"' EXIT
    META_FILE="$META_DIR/release-metadata.json"
    BODY=""
    for candidate in "$DIR/RELEASE-NOTES.md" "$DIR/release-body.md"; do
        if [[ -s $candidate ]]; then BODY=$candidate; break; fi
    done
    [[ -n $BODY ]] || die "APK-only release requires release notes with GRAPHITE-RELEASE-METADATA"
    python3 - "$BODY" "$META_FILE" <<'PY'
import json, pathlib, re, sys
text = pathlib.Path(sys.argv[1]).read_text(encoding="utf-8")
match = re.search(r"<!--\s*GRAPHITE-RELEASE-METADATA\s*(\{.*?\})\s*-->", text, re.S)
if not match:
    raise SystemExit("release metadata block is missing or malformed")
data = json.loads(match.group(1))
pathlib.Path(sys.argv[2]).write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
print("release metadata block parsed")
PY
    TAG_COMMIT=$(git -C "$ROOT" rev-parse -q --verify "refs/tags/$TAG^{commit}" 2>/dev/null || true)
    if [[ -z $TAG_COMMIT ]]; then
        ORIGIN=$(git -C "$ROOT" remote get-url origin 2>/dev/null || true)
        [[ -n $ORIGIN ]] || die "tag $TAG is not local and no git origin is configured"
        TAG_COMMIT=$(git ls-remote --tags "$ORIGIN" "refs/tags/$TAG^{}" 2>/dev/null | awk '{print $1}' | head -1)
        [[ -n $TAG_COMMIT ]] || TAG_COMMIT=$(git ls-remote --tags "$ORIGIN" "refs/tags/$TAG" 2>/dev/null | awk '{print $1}' | head -1)
        [[ -n $TAG_COMMIT ]] || die "cannot resolve release tag $TAG"
        git -C "$ROOT" fetch --quiet origin "refs/tags/$TAG:refs/tags/$TAG" 2>/dev/null || true
    fi
    [[ $(git -C "$ROOT" rev-parse -q --verify "refs/tags/$TAG^{commit}" 2>/dev/null) == "$TAG_COMMIT" ]] \
        || die "cannot resolve local tag $TAG"
    CONFIG_JSON=$(git -C "$ROOT" show "$TAG:config/upstream.json" 2>/dev/null) \
        || die "cannot read config/upstream.json at $TAG"
    EXPECTED_PACKAGE=$(CONFIG_JSON="$CONFIG_JSON" python3 - <<'PY'
import json, os
print(json.loads(os.environ["CONFIG_JSON"])["project"]["browser_package"])
PY
)
    PINNED_CERT=$(CONFIG_JSON="$CONFIG_JSON" python3 - <<'PY'
import json, os
print(json.loads(os.environ["CONFIG_JSON"])["project"]["production_signing_cert_sha256"])
PY
)
    EXPECTED_MIN_SDK=$(CONFIG_JSON="$CONFIG_JSON" python3 - <<'PY'
import json, os
print(json.loads(os.environ["CONFIG_JSON"])["project"]["minimum_android_sdk"])
PY
)
    mapfile -t META < <(python3 - "$META_FILE" <<'PY'
import json, sys
m = json.load(open(sys.argv[1], encoding="utf-8"))
b = m["browser"]
v = m["vanadium_config"]
for value in (
    m["version_name"], m["repository_commit"], b["package"], b["version_code"],
    b["min_sdk"], b["abi"], b["sha256"], b["size"], b["signer_sha256"],
    v["version_code"], v["resource_revision"], v["source_lock_sha256"],
    len(v["assets"]),
):
    print(value)
PY
)
    [[ ${#META[@]} -eq 13 ]] || die "release metadata is incomplete"
    META_VERSION=${META[0]}; META_COMMIT=${META[1]}; META_PACKAGE=${META[2]}
    META_CODE=${META[3]}; META_MIN_SDK=${META[4]}; META_ABI=${META[5]}
    META_SHA=${META[6]}; META_SIZE=${META[7]}; META_SIGNER=${META[8]}
    META_SCHEMA=${META[9]}; META_REVISION=${META[10]}; META_LOCK=${META[11]}
    META_ASSETS=${META[12]}
    [[ $META_VERSION == "${TAG#v}" ]] || die "metadata version $META_VERSION does not match tag $TAG"
    [[ $TAG_COMMIT == "$META_COMMIT" ]] \
        || die "Git tag $TAG points to $TAG_COMMIT, metadata says $META_COMMIT"
    [[ $META_PACKAGE == "$EXPECTED_PACKAGE" ]] \
        || die "metadata package $META_PACKAGE != pinned $EXPECTED_PACKAGE"
    [[ $META_SIGNER == "$PINNED_CERT" ]] \
        || die "metadata signer $META_SIGNER != pinned $PINNED_CERT"
    [[ $META_ASSETS == 22 ]] || die "metadata must list exactly 22 Config assets, found $META_ASSETS"
    [[ $META_MIN_SDK == "$EXPECTED_MIN_SDK" ]] \
        || die "metadata minSdk $META_MIN_SDK != pinned $EXPECTED_MIN_SDK"
    python3 - "$META_FILE" <<'PY'
import json, sys
metadata = json.load(open(sys.argv[1], encoding="utf-8"))
provenance = metadata.get("provenance")
if provenance is not None:
    required = (
        "graphite_patch_series_sha256",
        "vanadium_patch_series_sha256",
        "toolchain_identity_sha256",
        "config_source_lock_sha256",
    )
    for key in required:
        value = provenance.get(key) if isinstance(provenance, dict) else None
        if not isinstance(value, str) or len(value) != 64 or any(
            c not in "0123456789abcdef" for c in value
        ):
            raise SystemExit(f"metadata provenance field invalid: {key}")
    config = metadata.get("vanadium_config") or {}
    if provenance["config_source_lock_sha256"] != config.get("source_lock_sha256"):
        raise SystemExit("metadata provenance Config lock differs from Config metadata")
    print("metadata provenance hashes verified")
PY
    ACTUAL_SHA=$(sha256sum "$APK" | awk '{print $1}')
    [[ $ACTUAL_SHA == "$META_SHA" ]] || die "APK SHA-256 $ACTUAL_SHA != metadata $META_SHA"
    [[ $(stat -c%s "$APK") == "$META_SIZE" ]] || die "APK size differs from metadata"
    ACTUAL_CERT=$("$APKSIGNER" verify --print-certs "$APK" \
        | awk -F': ' '/certificate SHA-256 digest/{print $NF; exit}' | tr 'A-F' 'a-f')
    [[ $ACTUAL_CERT == "$PINNED_CERT" ]] || die "APK signer $ACTUAL_CERT is not the pinned production cert"
    SIGN_VERIFY=$("$APKSIGNER" verify --verbose "$APK" 2>/dev/null) \
        || die "APK signature verification failed"
    grep -q '^Verified using v3 scheme (APK Signature Scheme v3): true' <<<"$SIGN_VERIFY" \
        || die "APK Signature Scheme v3 verification is required"
    python3 "$ROOT/scripts/audit-apk-elf.py" "$APK" >/dev/null \
        || die "APK ELF hardening audit failed"
    BADGING=$("$AAPT2" dump badging "$APK" 2>/dev/null)
    BADGING="$BADGING" EXPECTED_PACKAGE="$EXPECTED_PACKAGE" EXPECTED_VERSION="$META_VERSION" \
        EXPECTED_CODE="$META_CODE" EXPECTED_MIN_SDK="$META_MIN_SDK" EXPECTED_ABI="$META_ABI" \
        python3 - <<'PY'
import os, re
bad = os.environ["BADGING"]
m = re.search(r"package: name='([^']+)' versionCode='([^']+)' versionName='([^']+)'", bad)
if not m:
    raise SystemExit("cannot parse APK badging")
name, code, version = m.groups()
if name != os.environ["EXPECTED_PACKAGE"]:
    raise SystemExit(f"APK package {name} != {os.environ['EXPECTED_PACKAGE']}")
if version != os.environ["EXPECTED_VERSION"]:
    raise SystemExit(f"APK version {version} != {os.environ['EXPECTED_VERSION']}")
if code != os.environ["EXPECTED_CODE"]:
    raise SystemExit(f"APK versionCode {code} != {os.environ['EXPECTED_CODE']}")
min_sdk = re.search(r"minSdkVersion:'([^']+)'", bad)
if not min_sdk or min_sdk.group(1) != os.environ["EXPECTED_MIN_SDK"]:
    raise SystemExit(f"APK minSdk {min_sdk.group(1) if min_sdk else '?'} != {os.environ['EXPECTED_MIN_SDK']}")
if f"native-code: '{os.environ['EXPECTED_ABI']}'" not in bad:
    raise SystemExit(f"APK native-code does not declare {os.environ['EXPECTED_ABI']}")
print(f"APK identity {name} {version} ({code}), minSdk {min_sdk.group(1)}, {os.environ['EXPECTED_ABI']}")
PY
    LOCK_SHA=$(git -C "$ROOT" show "$TAG:config/filter-lists.lock.json" | sha256sum | awk '{print $1}')
    [[ $LOCK_SHA == "$META_LOCK" ]] \
        || die "Config source lock at $TAG differs from metadata ($LOCK_SHA != $META_LOCK)"
    python3 - "$APK" "$META_FILE" <<'PY'
import hashlib, json, sys, zipfile
apk, meta_path = sys.argv[1], sys.argv[2]
meta = json.load(open(meta_path, encoding="utf-8"))
config = meta["vanadium_config"]
assets = config["assets"]
if len(assets) != 22:
    raise SystemExit(f"metadata Config asset count {len(assets)} != 22")
with zipfile.ZipFile(apk) as z:
    names = set(z.namelist())
    actual_assets = {n for n in names if n == "proto_config.pb2" or n.startswith("unindexed_ruleset")}
    if actual_assets != set(assets):
        raise SystemExit("APK Config asset set differs from metadata")
    for name, expected in assets.items():
        data = z.read(name)
        if len(data) != expected["size"]:
            raise SystemExit(f"Config asset size mismatch: {name}")
        if hashlib.sha256(data).hexdigest() != expected["sha256"]:
            raise SystemExit(f"Config asset hash mismatch: {name}")
    if "graphite_config_revision" not in names:
        raise SystemExit("APK missing graphite_config_revision")
    if z.read("graphite_config_revision").decode().strip() != config["resource_revision"]:
        raise SystemExit("embedded Config revision differs from metadata")
    if "vanadium_config_version" not in names:
        raise SystemExit("APK missing vanadium_config_version")
    if z.read("vanadium_config_version").decode().strip() != str(config["version_code"]):
        raise SystemExit("embedded Config schema version differs from metadata")
    print(f"Config assets verified: {len(assets)}, revision {config['resource_revision']}")
PY
    info "APK-only published release metadata verification passed for $TAG"
    info "tag/metadata binding is not a binary reproducibility proof"
    exit 0
fi

for required in "$MANIFEST" "$SOURCE"; do
    [[ -f $required ]] || die "release set is incomplete: missing $(basename "$required")"
done
mapfile -t EXTRA < <(find "$DIR" -maxdepth 1 -type f \
    ! -name 'Graphite-*-arm64-v8a.apk' \
    ! -name '*-source.tar.xz' \
    ! -name 'release-manifest.json' \
    ! -name 'RELEASE-NOTES.md' \
    ! -name 'provenance.intoto.json' \
    ! -name 'SHA256SUMS' -print)
[[ ${#EXTRA[@]} -eq 0 ]] || die "unexpected release files: ${EXTRA[*]}"

if [[ -f "$DIR/SHA256SUMS" ]]; then
    (cd "$DIR" && sha256sum -c SHA256SUMS) || die "release checksum verification failed"
fi

MANIFEST_COMMIT=$(python3 - "$MANIFEST" <<'PY'
import json, sys
print(json.load(open(sys.argv[1], encoding="utf-8"))["repository_commit"])
PY
)
if [[ -n $TAG ]]; then
    TAG_COMMIT=$(git -C "$ROOT" rev-parse -q --verify "refs/tags/$TAG^{commit}" 2>/dev/null || true)
    if [[ -z $TAG_COMMIT ]]; then
        ORIGIN=$(git -C "$ROOT" remote get-url origin 2>/dev/null || true)
        [[ -n $ORIGIN ]] || die "tag $TAG is not local and no git origin is configured"
        mapfile -t TAG_REFS < <(git ls-remote --tags "$ORIGIN" \
            "refs/tags/$TAG" "refs/tags/$TAG^{}" 2>/dev/null)
        TAG_COMMIT=""
        for line in "${TAG_REFS[@]}"; do
            if [[ $line == *"refs/tags/$TAG^{}"* ]]; then
                TAG_COMMIT=${line%%$'\t'*}
                break
            fi
            [[ -n $TAG_COMMIT ]] || TAG_COMMIT=${line%%$'\t'*}
        done
    fi
    [[ -n $TAG_COMMIT ]] || die "cannot resolve release tag $TAG"
    [[ $TAG_COMMIT == "$MANIFEST_COMMIT" ]] \
        || die "Git tag $TAG does not match release manifest: tag $TAG_COMMIT, manifest $MANIFEST_COMMIT"
    info "release tag $TAG matches manifest commit $MANIFEST_COMMIT"
else
    warn "no release tag supplied; tag-to-commit check skipped"
fi

if [[ -n $TAG ]]; then
    CONFIG_JSON=$(git -C "$ROOT" show "$TAG:config/upstream.json" 2>/dev/null) \
        || die "cannot read config/upstream.json at $TAG"
else
    CONFIG_JSON=$(cat "$UPSTREAM_CONFIG")
fi
mapfile -t PINNED < <(CONFIG_JSON="$CONFIG_JSON" python3 - <<'PY'
import json, os
project = json.loads(os.environ["CONFIG_JSON"])["project"]
print(project["browser_package"])
print(project["production_signing_cert_sha256"])
print(project["minimum_android_sdk"])
PY
)
[[ ${#PINNED[@]} -eq 3 ]] || die "invalid config/upstream.json project pins"
EXPECTED_PACKAGE=${PINNED[0]}
PINNED_CERT=${PINNED[1]}
EXPECTED_MIN_SDK=${PINNED[2]}
ACTUAL_CERT=$("$APKSIGNER" verify --print-certs "$APK" \
    | awk -F': ' '/certificate SHA-256 digest/{print $NF; exit}' | tr 'A-F' 'a-f')
[[ $ACTUAL_CERT == "$PINNED_CERT" ]] || die "APK signer $ACTUAL_CERT is not the pinned production cert"
SIGN_VERIFY=$("$APKSIGNER" verify --verbose "$APK" 2>/dev/null) \
    || die "APK signature verification failed"
grep -q '^Verified using v3 scheme (APK Signature Scheme v3): true' <<<"$SIGN_VERIFY" \
    || die "APK Signature Scheme v3 verification is required"
python3 "$ROOT/scripts/audit-apk-elf.py" "$APK" >/dev/null \
    || die "APK ELF hardening audit failed"

python3 - "$MANIFEST" "$APK" "$SOURCE" "$TAG" <<'PY'
import hashlib, json, pathlib, sys
manifest = json.load(open(sys.argv[1], encoding="utf-8"))
apk = pathlib.Path(sys.argv[2]); source = pathlib.Path(sys.argv[3])
if manifest.get("browser", {}).get("sha256") != hashlib.sha256(apk.read_bytes()).hexdigest():
    raise SystemExit("APK hash differs from release manifest")
if manifest.get("source", {}).get("sha256") != hashlib.sha256(source.read_bytes()).hexdigest():
    raise SystemExit("source hash differs from release manifest")
print(f"release {manifest.get('version_name')} commit {manifest.get('repository_commit')}")
PY

BADGING=$("$AAPT2" dump badging "$APK" 2>/dev/null)
# Parse with Python for a stable error message.
BADGING="$BADGING" python3 - "$MANIFEST" "$EXPECTED_PACKAGE" "$EXPECTED_MIN_SDK" <<'PY'
import json, os, re, sys
m = json.load(open(sys.argv[1], encoding="utf-8"))
bad = os.environ["BADGING"]
pkg = re.search(r"package: name='([^']+)' versionCode='([^']+)' versionName='([^']+)'", bad)
if not pkg:
    raise SystemExit("cannot parse APK badging")
name, code, version = pkg.groups()
b = m["browser"]
if name != sys.argv[2]:
    raise SystemExit(f"APK package {name} != pinned {sys.argv[2]}")
if (int(code), version) != (int(b["version_code"]), m["version_name"]):
    raise SystemExit(f"APK identity mismatch: {name} {code} {version}")
if int(b["min_sdk"]) != int(sys.argv[3]):
    raise SystemExit(f"manifest minSdk {b['min_sdk']} != pinned {sys.argv[3]}")
if b.get("abi") != "arm64-v8a" or "native-code: 'arm64-v8a'" not in bad:
    raise SystemExit("APK native-code does not declare arm64-v8a")
min_sdk = re.search(r"minSdkVersion:'([^']+)'", bad)
if not min_sdk or int(min_sdk.group(1)) != int(sys.argv[3]):
    raise SystemExit(
        f"APK minSdk {min_sdk.group(1) if min_sdk else '?'} != pinned {sys.argv[3]}"
    )
print(f"APK identity {name} {version} ({code}), minSdk {min_sdk.group(1)}, arm64-v8a")
PY

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
python3 "$ROOT/scripts/safe-extract.py" "$SOURCE" "$TMP/src"
for required in SOURCE-IDENTITY.json SOURCE-OFFER.txt README.md BUILDING.md; do
    [[ -f "$TMP/src/$required" ]] || die "source archive missing $required"
done
python3 - "$TMP/src/SOURCE-IDENTITY.json" "$MANIFEST" <<'PY'
import json, sys
ident = json.load(open(sys.argv[1], encoding="utf-8"))
manifest = json.load(open(sys.argv[2], encoding="utf-8"))
if ident.get("version_name") != manifest.get("version_name"):
    raise SystemExit("source identity version differs from release manifest")
if ident.get("repository_commit") != manifest.get("repository_commit"):
    raise SystemExit("source identity commit differs from release manifest")
if manifest.get("source_key") and ident.get("source_key") != manifest.get("source_key"):
    raise SystemExit("source identity source_key differs from release manifest")
for field in ("provenance", "build_metadata_version"):
    if field in manifest and ident.get(field) != manifest.get(field):
        raise SystemExit(f"source identity {field} differs from release manifest")
print("source identity matches release manifest")
PY
mkdir -p "$TMP/empty-build"
ARCHIVE_SOURCE_KEY=$(python3 "$TMP/src/scripts/source-state.py" \
    "$TMP/src" "$TMP/empty-build" key) \
    || die "cannot recompute source_key from the source archive"
MANIFEST_SOURCE_KEY=$(python3 - "$MANIFEST" <<'PY'
import json, sys
print(json.load(open(sys.argv[1], encoding="utf-8")).get("source_key", ""))
PY
)
if [[ -n $MANIFEST_SOURCE_KEY && $ARCHIVE_SOURCE_KEY != "$MANIFEST_SOURCE_KEY" ]]; then
    die "source archive source_key $ARCHIVE_SOURCE_KEY differs from manifest $MANIFEST_SOURCE_KEY"
fi
info "source archive source_key matches the release manifest"
python3 "$ROOT/scripts/source-archive.py" verify "$TMP/src" \
    --repo "$ROOT" --commit "$MANIFEST_COMMIT" \
    || die "source archive contents do not match the claimed Git commit"
if [[ -f "$TMP/src/config/filter-lists.lock.json" ]]; then
    python3 - "$TMP/src" <<'PY'
import hashlib, json, pathlib, sys
root = pathlib.Path(sys.argv[1])
lock = json.load(open(root / "config/filter-lists.lock.json", encoding="utf-8"))
for item in lock["lists"]:
    p = root / item["file"]
    if not p.is_file() or hashlib.sha256(p.read_bytes()).hexdigest() != item["sha256"]:
        raise SystemExit(f"fixed list mismatch: {item['file']}")
print(f"fixed filter lists verified: {len(lock['lists'])}")
PY
    LOCK_SHA=$(sha256sum "$TMP/src/config/filter-lists.lock.json" | awk '{print $1}')
    python3 - "$MANIFEST" "$LOCK_SHA" <<'PY' \
        || die "source archive Config lock hash differs from the release manifest"
import json, sys
config = json.load(open(sys.argv[1], encoding="utf-8")).get("vanadium_config") or {}
if config.get("source_lock_sha256") != sys.argv[2]:
    raise SystemExit(1)
print("source archive Config lock hash matches the release manifest")
PY
    GRAPHITE_SERIES_SHA=$(cd "$TMP/src/patches" && sha256sum *.patch | sha256sum | cut -d' ' -f1)
    VANADIUM_SERIES_SHA=$(cd "$TMP/src/upstream-vanadium/patches" && sha256sum *.patch | sha256sum | cut -d' ' -f1)
    python3 - "$MANIFEST" "$GRAPHITE_SERIES_SHA" "$VANADIUM_SERIES_SHA" "$LOCK_SHA" <<'PY'
import json, sys
manifest = json.load(open(sys.argv[1], encoding="utf-8"))
provenance = manifest.get("provenance")
if provenance is None:
    print("no provenance block in legacy manifest; patch-series binding skipped")
    raise SystemExit(0)
for key in provenance:
    value = provenance.get(key)
    if not isinstance(value, str) or len(value) != 64 or any(
        c not in "0123456789abcdef" for c in value
    ):
        raise SystemExit(f"invalid provenance hash field: {key}")
expected = {
    "graphite_patch_series_sha256": sys.argv[2],
    "vanadium_patch_series_sha256": sys.argv[3],
    "config_source_lock_sha256": sys.argv[4],
}
for key, value in expected.items():
    if provenance.get(key) != value:
        raise SystemExit(f"provenance {key} does not match the source archive")
print("source archive patch-series and Config lock provenance verified")
PY
else
    warn "legacy release has no config/filter-lists.lock.json; fixed-list check skipped"
fi

META_NOTE="$DIR/RELEASE-NOTES.md"
if [[ -f $META_NOTE ]] && grep -q 'GRAPHITE-RELEASE-METADATA' "$META_NOTE"; then
    python3 - "$META_NOTE" "$MANIFEST" <<'PY' \
        || die "release notes hidden metadata differs from the release manifest"
import json, pathlib, re, sys
text = pathlib.Path(sys.argv[1]).read_text(encoding="utf-8")
manifest = json.load(open(sys.argv[2], encoding="utf-8"))
match = re.search(r"<!--\s*GRAPHITE-RELEASE-METADATA\s*(\{.*?\})\s*-->", text, re.S)
if not match:
    raise SystemExit("malformed GRAPHITE-RELEASE-METADATA block")
metadata = json.loads(match.group(1))
for key in ("version_name", "repository_commit", "browser", "vanadium_config"):
    if metadata.get(key) != manifest.get(key):
        raise SystemExit(f"release notes metadata differs from manifest: {key}")
for key in ("source_key", "provenance"):
    if key in metadata and metadata.get(key) != manifest.get(key):
        raise SystemExit(f"release notes metadata differs from manifest: {key}")
print("release notes hidden metadata matches the release manifest")
PY
fi

if [[ -f "$DIR/provenance.intoto.json" ]]; then
    python3 "$ROOT/scripts/provenance.py" verify \
        --statement "$DIR/provenance.intoto.json" \
        --release-dir "$DIR" --tag "$TAG" \
        || die "local provenance statement does not match the release set"
else
    warn "release has no provenance.intoto.json; local provenance statement check skipped"
fi

# Verify embedded Config assets against the release manifest when present.
python3 - "$APK" "$MANIFEST" <<'PY'
import hashlib, json, sys, zipfile
apk, manifest = sys.argv[1], json.load(open(sys.argv[2], encoding="utf-8"))
config = manifest.get("vanadium_config") or {}
assets = config.get("assets") or {}
if len(assets) != 22:
    raise SystemExit(f"manifest Config asset count {len(assets)} != 22")
with zipfile.ZipFile(apk) as z:
    names = set(z.namelist())
    actual_assets = {
        n for n in names if n == "proto_config.pb2" or n.startswith("unindexed_ruleset")
    }
    if actual_assets != set(assets):
        raise SystemExit("APK Config asset set differs from the release manifest")
    for name, meta in assets.items():
        if hashlib.sha256(z.read(name)).hexdigest() != meta["sha256"]:
            raise SystemExit(f"APK Config asset hash mismatch: {name}")
    revision = config.get("resource_revision")
    if revision:
        if "graphite_config_revision" not in names:
            raise SystemExit("APK missing graphite_config_revision")
        actual = z.read("graphite_config_revision").decode().strip()
        if actual != revision:
            raise SystemExit(f"graphite_config_revision {actual} != {revision}")
    schema = config.get("version_code")
    if schema:
        if "vanadium_config_version" not in names:
            raise SystemExit("APK missing vanadium_config_version")
        actual_schema = z.read("vanadium_config_version").decode().strip()
        if actual_schema != str(schema):
            raise SystemExit(f"vanadium_config_version {actual_schema} != {schema}")
    print(f"Config assets verified: {len(assets)}, revision {revision or 'legacy'}")
PY

info "published release verification passed${TAG:+ for $TAG}"
