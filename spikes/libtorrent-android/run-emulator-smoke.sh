#!/usr/bin/env bash
# Pushes the x86_64 Android lt-smoke binary to a booted emulator/device, runs
# the 64 MiB default loopback transfer and a 16 MiB LT_SPIKE_PRESET=gateway
# check, fails unless both exit 0 and print PASS, and updates report.md.
#
#   ./run-emulator-smoke.sh <on|off> [abi] [api]

set -euo pipefail

OPENSSL=${1:?usage: $0 <on|off> [abi] [api]}
ABI=${2:-x86_64}
API=${3:-26}

OUT_DIR="out/android-${ABI}-api${API}-openssl-${OPENSSL}"
BIN="$OUT_DIR/lt-smoke"
REPORT="$OUT_DIR/report.md"

test -f "$BIN"

adb push "$BIN" /data/local/tmp/lt-smoke
adb shell chmod 755 /data/local/tmp/lt-smoke

SMOKE_LOG=$(adb shell '/data/local/tmp/lt-smoke /data/local/tmp/lt-spike 67108864; echo EXIT=$?' | tr -d '\r')
echo "$SMOKE_LOG"
echo "$SMOKE_LOG" | grep -q '^EXIT=0$'
echo "$SMOKE_LOG" | grep -q '^PASS '

GW_LOG=$(adb shell 'LT_SPIKE_PRESET=gateway /data/local/tmp/lt-smoke /data/local/tmp/lt-spike-gw 16777216; echo EXIT=$?' | tr -d '\r')
echo "$GW_LOG"
echo "$GW_LOG" | grep -q '^EXIT=0$'
echo "$GW_LOG" | grep -q 'preset=gateway'
echo "$GW_LOG" | grep -q '^PASS '

adb shell rm -rf /data/local/tmp/lt-spike /data/local/tmp/lt-spike-gw /data/local/tmp/lt-smoke

if [ -f "$REPORT" ]; then
  sed -i '/^Smoke test not run:/d' "$REPORT"
  {
    echo
    echo "#### Android API 34 emulator smoke test (64 MiB default + 16 MiB gateway preset)"
    echo
    echo '```'
    echo "$SMOKE_LOG"
    echo "---"
    echo "$GW_LOG"
    echo '```'
  } >> "$REPORT"
fi
