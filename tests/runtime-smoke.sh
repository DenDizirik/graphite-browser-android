#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-only
# Non-destructive-ish smoke wrapper for an already-authorized Android device.
# It installs the APK for an explicit secondary/profile user, launches it and
# records read-only process evidence. It does not test content filtering or
# site isolation; use tests/cdp-runtime-check.mjs for those fixtures.
#
# Usage:
#   tests/runtime-smoke.sh --apk <apk> --serial <adb-serial> --user <android-user-id> \
#       --report <new-report-dir> [--expected-sha256 <hex>]
#
# The script refuses user 0 unless GRAPHITE_ALLOW_USER0=YES is set explicitly.
# It never prints keystore material or changes device security settings.

set -o errexit
set -o nounset
set -o pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
APK=""
SERIAL=""
USER_ID=""
REPORT=""
EXPECTED_SHA=""

usage() {
    sed -n '5,13p' "$0" >&2
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --apk) APK=${2:-}; shift 2 ;;
        --serial) SERIAL=${2:-}; shift 2 ;;
        --user) USER_ID=${2:-}; shift 2 ;;
        --report) REPORT=${2:-}; shift 2 ;;
        --expected-sha256) EXPECTED_SHA=${2:-}; shift 2 ;;
        -h|--help) usage; exit 0 ;;
        *) echo "unknown argument: $1" >&2; usage; exit 2 ;;
    esac
done

[[ -n $APK && -f $APK ]] || { echo "error: --apk must point to an APK file" >&2; exit 2; }
[[ -n $SERIAL ]] || { echo "error: --serial is required (explicit device serial)" >&2; exit 2; }
[[ $USER_ID =~ ^[0-9]+$ ]] || { echo "error: --user must be a numeric Android user id" >&2; exit 2; }
[[ -n $REPORT && ! -e $REPORT ]] || { echo "error: --report must be a new directory path" >&2; exit 2; }
[[ -z $EXPECTED_SHA || $EXPECTED_SHA =~ ^[0-9a-f]{64}$ ]] \
    || { echo "error: --expected-sha256 must be 64 lowercase hex characters" >&2; exit 2; }
if [[ $USER_ID == 0 && ${GRAPHITE_ALLOW_USER0:-0} != YES ]]; then
    echo "error: refusing Android user 0; use a disposable secondary user/profile (set GRAPHITE_ALLOW_USER0=YES only for an explicit disposable-device test)" >&2
    exit 2
fi
command -v adb >/dev/null || { echo "error: adb not found" >&2; exit 1; }
command -v python3 >/dev/null || { echo "error: python3 not found" >&2; exit 1; }
ADB=(adb -s "$SERIAL")

PACKAGE=$(python3 - "$ROOT/config/upstream.json" <<'PY'
import json, sys
print(json.load(open(sys.argv[1], encoding="utf-8"))["project"]["browser_package"])
PY
)
MIN_SDK=$(python3 - "$ROOT/config/upstream.json" <<'PY'
import json, sys
print(json.load(open(sys.argv[1], encoding="utf-8"))["project"]["minimum_android_sdk"])
PY
)

ACTUAL_SHA=$(sha256sum "$APK" | awk '{print $1}')
if [[ -n $EXPECTED_SHA && $ACTUAL_SHA != "$EXPECTED_SHA" ]]; then
    echo "error: APK SHA-256 $ACTUAL_SHA does not match expected $EXPECTED_SHA" >&2
    exit 1
fi
[[ $("${ADB[@]}" get-state 2>/dev/null || true) == device ]] \
    || { echo "error: device $SERIAL is not authorized/online" >&2; exit 1; }

mkdir -p "$REPORT"
trap 'printf "report written to %s\n" "$REPORT"' EXIT

DEVICE_SDK=$("${ADB[@]}" shell getprop ro.build.version.sdk | tr -d '\r')
DEVICE_ABIS=$("${ADB[@]}" shell getprop ro.product.cpu.abilist | tr -d '\r')
[[ $DEVICE_SDK =~ ^[0-9]+$ && $DEVICE_SDK -ge $MIN_SDK ]] \
    || { echo "error: device SDK ${DEVICE_SDK:-unknown} is below minSdk $MIN_SDK" >&2; exit 1; }
grep -q 'arm64-v8a' <<<"$DEVICE_ABIS" \
    || { echo "error: device ABI list does not include arm64-v8a: $DEVICE_ABIS" >&2; exit 1; }
"${ADB[@]}" shell pm list users | tr -d '\r' | grep -qE "(^|[^0-9])${USER_ID}:" \
    || { echo "error: Android user $USER_ID does not exist on $SERIAL" >&2; exit 1; }

{
    echo "serial=$SERIAL"
    echo "user_id=$USER_ID"
    echo "sdk=$DEVICE_SDK"
    echo "abis=$DEVICE_ABIS"
    for prop in ro.product.manufacturer ro.product.model ro.product.device \
                ro.build.fingerprint ro.build.version.release ro.build.version.sdk; do
        printf '%s=%s\n' "$prop" "$("${ADB[@]}" shell getprop "$prop" | tr -d '\r')"
    done
} > "$REPORT/device.txt"

set +e
"${ADB[@]}" install --user "$USER_ID" -r "$APK" >"$REPORT/install.log" 2>&1
INSTALL_STATUS=$?
set -e
if (( INSTALL_STATUS != 0 )) || ! grep -q 'Success' "$REPORT/install.log"; then
    echo "error: APK install/update failed; see $REPORT/install.log" >&2
    exit 1
fi

PACKAGE_PATH=$("${ADB[@]}" shell pm path --user "$USER_ID" "$PACKAGE" | tr -d '\r' | sed -n 's/^package://p' | head -1)
INSTALLED_SHA=""
if [[ -n $PACKAGE_PATH ]]; then
    if "${ADB[@]}" pull "$PACKAGE_PATH" "$REPORT/installed.apk" >"$REPORT/pull.log" 2>&1; then
        INSTALLED_SHA=$(sha256sum "$REPORT/installed.apk" | awk '{print $1}')
    fi
fi
if [[ $INSTALLED_SHA != "$ACTUAL_SHA" ]]; then
    echo "error: installed APK hash '${INSTALLED_SHA:-unavailable}' does not match tested APK $ACTUAL_SHA" >&2
    exit 1
fi

ACTIVITY=$("${ADB[@]}" shell cmd package resolve-activity --brief --user "$USER_ID" \
    -c android.intent.category.LAUNCHER "$PACKAGE" | tr -d '\r' | tail -1)
[[ -n $ACTIVITY && $ACTIVITY != "No activity found" ]] \
    || { echo "error: cannot resolve launcher activity for $PACKAGE" >&2; exit 1; }
set +e
"${ADB[@]}" shell am start --user "$USER_ID" -W -n "$ACTIVITY" >"$REPORT/launch.log" 2>&1
LAUNCH_STATUS=$?
set -e
if (( LAUNCH_STATUS != 0 )) || ! grep -q 'Status: ok' "$REPORT/launch.log"; then
    echo "error: launch failed; see $REPORT/launch.log" >&2
    exit 1
fi

sleep 2
"${ADB[@]}" shell ps -A -o PID,NAME 2>/dev/null | tr -d '\r' \
    | awk -v pkg="$PACKAGE" '$2 == pkg || index($2, pkg ":") == 1 {print $1 "\t" $2}' \
    > "$REPORT/processes.tsv" || true
if [[ ! -s $REPORT/processes.tsv ]]; then
    echo "error: no running process found for $PACKAGE after launch" >&2
    exit 1
fi

python3 - "$REPORT" "$APK" "$ACTUAL_SHA" "${EXPECTED_SHA:-}" "$SERIAL" "$USER_ID" \
    "$PACKAGE" "$ACTIVITY" "$MIN_SDK" "$DEVICE_SDK" <<'PY'
import hashlib
import json
import pathlib
import subprocess
import sys

report = pathlib.Path(sys.argv[1])
apk = pathlib.Path(sys.argv[2])
actual_sha, expected_sha, serial, user_id, package, activity, min_sdk, device_sdk = sys.argv[3:]
serial_base = ["adb", "-s", serial]
processes = []
for line in (report / "processes.tsv").read_text(encoding="utf-8").splitlines():
    if not line.strip():
        continue
    pid, name = line.split("\t", 1)
    status = {}
    probe = subprocess.run(
        serial_base + ["shell", "cat", f"/proc/{pid}/status"],
        capture_output=True, text=True, check=False,
    )
    if probe.returncode == 0:
        for field in ("Uid", "Gid", "NoNewPrivs", "Seccomp", "Seccomp_filters"):
            for status_line in probe.stdout.splitlines():
                if status_line.startswith(field + ":"):
                    status[field] = status_line.split(":", 1)[1].strip()
                    break
    processes.append({"pid": int(pid), "name": name, "status": status})
entry = {
    "schema_version": 1,
    "apk": str(apk),
    "apk_sha256": actual_sha,
    "expected_apk_sha256": expected_sha or None,
    "serial": serial,
    "user_id": int(user_id),
    "package": package,
    "launcher_activity": activity,
    "pinned_min_sdk": int(min_sdk),
    "device_sdk": int(device_sdk),
    "install": "pass",
    "installed_apk_sha256": actual_sha,
    "launch": "pass",
    "processes": processes,
    "runtime_checks": {
        "exact_apk_hash": "pass",
        "install_and_launch": "pass",
        "process_evidence": "collected",
        "content_filtering": "not run by this smoke script",
        "oopif_site_isolation": "not run by this smoke script",
        "jitless_wasm": "not run by this smoke script",
        "mte": "not run by this smoke script",
    },
    "limitations": [
        "This script does not verify content filtering, regional rules, OOPIF, Wasm DrumBrake, BFCache, JITless defaults or MTE.",
        "Run tests/cdp-runtime-check.mjs with the documented fixtures and record separate evidence on the exact signed APK.",
        "Do not publish raw device identifiers from this report; sanitize before sharing.",
    ],
}
(report / "report.json").write_text(json.dumps(entry, indent=2) + "\n", encoding="utf-8")
print(json.dumps(entry["runtime_checks"], indent=2))
PY

echo "smoke installation, exact APK hash, launch and process evidence collected in $REPORT/report.json"
echo "extended runtime checks (content filter, OOPIF, Wasm, MTE) remain NOT RUN unless separately performed"
