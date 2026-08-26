#!/usr/bin/env bash
# Run every formal task and collect the tools' own output into results/.
#
# The `bug` task is EXPECTED TO FAIL: it runs deliberately broken RTL, and a
# formal flow whose properties never fire proves nothing.
set -uo pipefail
cd "$(dirname "$0")"
export PATH="$HOME/.local/bin:${VENV:-$PWD/../.venv}/bin:$PATH"
mkdir -p results
cd formal

run () {   # design task expected
  local d=$1 t=$2 want=$3
  rm -rf "${d}_${t}"
  printf "  %-12s %-11s " "$d" "$t"
  sby -f "$d.sby" "$t" > "../results/sby_${d}_${t}.log" 2>&1
  local st
  st=$(grep -oE "DONE \((PASS|FAIL|ERROR|UNKNOWN)" "../results/sby_${d}_${t}.log" \
       | tail -1 | sed 's/DONE (//')
  if [ "$st" = "$want" ]; then echo "$st  (expected $want)  OK"
  else echo "$st  (expected $want)  *** WRONG ***"; FAIL=1; fi
}

FAIL=0
echo "=== designs: properties must hold ==="
for d in rr_arbiter sync_fifo axil_slave; do
  for t in prove bmc cover; do run "$d" "$t" PASS; done
done
echo "=== negative control: the properties must have teeth ==="
run rr_arbiter bug        FAIL
run rr_arbiter bug_safety PASS
exit $FAIL
