#!/usr/bin/env bash
# summarize.sh RESULTS.csv -> per label/size: runs, median per phase, MiB/s from
# the medians, total range, and median CPU seconds per GiB (when recorded).

set -euo pipefail

if [ $# -ne 1 ] || [ ! -f "$1" ]; then
  echo "usage: $0 RESULTS.csv" >&2
  exit 2
fi

LC_ALL=C awk -F, '
NR > 1 && $9 == "PASS" {
  k = $1 SUBSEP $3; n[k]++
  h[k, n[k]] = $4; t[k, n[k]] = $5; d[k, n[k]] = $6; e[k, n[k]] = $7
  hc[k, n[k]] = $10; sc[k, n[k]] = $11
  if (!(k in seen)) { seen[k] = 1; order[++m] = k }
}
NR > 1 && $9 == "FAIL" { fails[$1 SUBSEP $3]++ }
function med(arr, k, c,    i, j, x, v) {
  for (i = 1; i <= c; i++) v[i] = arr[k, i] + 0
  for (i = 2; i <= c; i++) {
    x = v[i]
    for (j = i - 1; j > 0 && v[j] > x; j--) v[j + 1] = v[j]
    v[j + 1] = x
  }
  lo = v[1]; hi = v[c]
  return (c % 2) ? v[(c + 1) / 2] : (v[c / 2] + v[c / 2 + 1]) / 2
}
BEGIN {
  printf "%-16s %5s %4s | %-16s | %-18s | %-8s | %-20s | %s\n",
    "label", "MiB", "runs", "hash ms (MiB/s)", "transfer ms (MiB/s)",
    "teardown", "total ms [min-max]", "CPU s/GiB hash | sessions"
}
END {
  for (i = 1; i <= m; i++) {
    k = order[i]; split(k, p, SUBSEP); c = n[k]
    mib = p[2] / 1048576; gib = p[2] / 1073741824
    hm = med(h, k, c); tm = med(t, k, c); dm = med(d, k, c)
    em = med(e, k, c); elo = lo; ehi = hi
    hcm = med(hc, k, c); scm = med(sc, k, c)
    h_rate = (hm > 0) ? mib / (hm / 1000) : 0
    t_rate = (tm > 0) ? mib / (tm / 1000) : 0
    printf "%-16s %5d %4d | %6d (%6.1f) | %6d (%6.1f)    | %6d   | %6d [%d-%d] | %5.1f | %5.1f%s\n",
      p[1], mib, c, hm, h_rate, tm, t_rate, dm, em, elo, ehi,
      hcm / 1000 / gib, scm / 1000 / gib,
      (fails[k] ? "  FAILS=" fails[k] : "")
  }
}' "$1"
