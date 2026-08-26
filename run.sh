#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
echo "=== tool check ==="
for t in yosys iverilog verilator python3; do
  command -v "$t" >/dev/null || { echo "MISSING: $t"; exit 1; }
  echo "  $t -> $(command -v "$t")"
done
export PATH="$HOME/.local/bin:$PATH"
if ! command -v sby >/dev/null; then
  echo "MISSING: sby (SymbiYosys). Install with:"
  echo "  git clone --depth 1 https://github.com/YosysHQ/sby"
  echo "  cd sby && make install PREFIX=\$HOME/.local"
  echo "  pip install click"
  exit 1
fi
echo "  sby     -> $(command -v sby)"
for s in z3 yices-smt2 yosys-abc; do command -v $s >/dev/null && echo "  $s -> $(command -v $s)"; done
VENV="${VENV:-$PWD/.venv}"
if [ ! -x "$VENV/bin/python" ]; then
  python3 -m venv "$VENV"; "$VENV/bin/pip" install -q --upgrade pip click
fi
export PATH="$VENV/bin:$PATH"
mkdir -p results
make lint
make formal
make report
echo; echo "=== summary ==="
sed -n '1,22p' results/formal_report.txt
