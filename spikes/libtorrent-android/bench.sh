#!/usr/bin/env bash
# Runs lt-smoke variants on an attached Android device or emulator, interleaved
# round by round so thermal drift spreads evenly, and appends one CSV row per run.
#
#   ./bench.sh OUT.csv SIZE_BYTES ROUNDS 'label|binary|ENV=V ENV2=V' ...
#
# binary is a path under /data/local/tmp/lt. CSV columns:
#   label,round,size,hash_ms,transfer_ms,teardown_ms,elapsed_ms,temp_before_mC,result,hash_cpu_ms,session_cpu_ms

set -uo pipefail
export MSYS_NO_PATHCONV=1

if [ $# -lt 4 ]; then
  echo "usage: $0 OUT.csv SIZE_BYTES ROUNDS 'label|binary|ENV=V ...' [...]" >&2
  exit 2
fi

out=$1 size=$2 rounds=$3; shift 3
[ -f "$out" ] || echo "label,round,size,hash_ms,transfer_ms,teardown_ms,elapsed_ms,temp_before_mC,result,hash_cpu_ms,session_cpu_ms" > "$out"

big_temp() {
  adb shell 'm=0; for z in 7 8 9 10; do
    f=/sys/class/thermal/thermal_zone$z/temp
    if [ -r "$f" ]; then
      t=$(cat "$f" 2>/dev/null)
      case "$t" in
        ""|*[!0-9]*) ;;
        *) [ "$t" -gt "$m" ] && m=$t ;;
      esac
    fi
  done; echo "$m"' | tr -d '\r'
}

for r in $(seq 1 "$rounds"); do
  for spec in "$@"; do
    IFS='|' read -r label bin envs <<< "$spec"
    # Let the SoC settle to roughly the same starting point when thermal zones are readable.
    for _ in $(seq 1 20); do
      t=$(big_temp)
      [ "${t:-0}" -eq 0 ] && break
      [ "$t" -lt 45000 ] && break
      sleep 3
    done
    t=$(big_temp)
    log=$(adb shell "cd /data/local/tmp/lt && rm -rf work-bench && env $envs ./$bin /data/local/tmp/lt/work-bench $size 2>&1; echo exit=\$?" | tr -d '\r')
    if echo "$log" | grep -q '^PASS'; then
      p=$(echo "$log" | sed -n 's/^phases *hash \([0-9]*\) ms.*transfer \([0-9]*\) ms.*teardown \([0-9]*\) ms/\1,\2,\3/p')
      e=$(echo "$log" | sed -n 's/^PASS *[0-9]* bytes in \([0-9]*\) ms.*/\1/p')
      c=$(echo "$log" | sed -n 's/^cpu *hash \([0-9]*\) ms, sessions \([0-9]*\) ms.*/\1,\2/p')
      echo "$label,$r,$size,$p,$e,$t,PASS,$c" >> "$out"
      echo "$label r$r: $p,$e cpu=$c (t=$t)"
    else
      echo "$label,$r,$size,,,,,$t,FAIL,," >> "$out"
      echo "$label r$r FAIL:"
      echo "$log" | tail -3
    fi
  done
done
adb shell rm -rf /data/local/tmp/lt/work-bench
