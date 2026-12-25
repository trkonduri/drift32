#!/usr/bin/env bash
# Run from the repository root via make ppa45.
set -euo pipefail
mkdir -p build45
if [[ ! -s build45/ng.lib ]]; then
  curl -fLsS https://raw.githubusercontent.com/The-OpenROAD-Project/OpenROAD-flow-scripts/master/flow/platforms/nangate45/lib/NangateOpenCellLibrary_typical.lib -o build45/ng.tmp
  mv build45/ng.tmp build45/ng.lib
fi
echo '8d540a4d4cf6d09d27c87ad067857a9c0c2eeb023ab7a56e058cd3113db4e9b1  build45/ng.lib' | sha256sum -c -
./obj_dir/Vcore CJQXabdefghiklmnoprstuvwy game.bin build45/activity.tcl >build45/game.log
grep -q 'MINEFIELD CLEAR' build45/game.log
test "$(wc -l < build45/activity.tcl)" = 64
cp core.sv synth45.ys abc.constr sta45.tcl build45/
cd build45
yosys -s synth45.ys >synth.log 2>&1
grep -E 'Number of cells|Chip area|sequential elements' synth.log | tail -3
for MHZ in 400 452 453; do
  export MHZ
  sta -no_init -exit sta45.tcl >"$MHZ.log" 2>&1
  if grep -E '^Error|^Warning' "$MHZ.log"; then exit 1; fi
  echo "Clock $MHZ MHz"
  grep -E '^worst slack|^Total ' "$MHZ.log"
done
