#!/bin/bash
# Reads the A/P-off Dutch roll measurements (tests/flight/measure/aero_dr_*,
# GAP N19-AERO-05, 2026-12-04): for each run the result, the snapshot
# before the doublets, then for the doublet to the right and to the left
#   - tests/tools/dr_damping.lua from 4.2 s after the rudder doublet's mark
#     (the doublet over) to the next mark: the period and damping from the
#     sideslip's extremes;
#   - tests/tools/yd_design.lua K 0 (the controls-fixed Dutch roll from the
#     fitted derivatives) from the rudder doublet's mark to the next mark,
#     and, in runs with the wheel doublet (from 2026-12-04 evening: 9 marks),
#     also to the "A/P に戻す" mark, the rudder and the wheel doublet in one
#     fit (the wheel's roll tells the yaw from the roll rate, Cnp, from the
#     yaw from the yaw rate, Cnr). FULL=1 prints the fit's "return {...}"
#     table too (for tests/tools/dr_compare_100.lua).
# Usage: bash tests/flight/tools/dr_runs.sh [run directory ...]
#   (no arguments: the newest run of each aero_dr_* scenario)
cd "$(dirname "$0")/../../.." || exit 2
export PATH="/c/Users/gakug/tools/luajit/bin:$PATH"
runs=("$@")
if [ ${#runs[@]} -eq 0 ]; then
  for name in aero_dr_f30_142 aero_dr_f30_175 aero_dr_5k aero_dr_20k aero_dr_fl350; do
    r=$(ls -d tests/flight/runs/*_"$name"_747-400_custom 2>/dev/null | tail -1)
    [ -n "$r" ] && runs+=("$r") || echo "== $name: no run"
  done
fi
for run in "${runs[@]}"; do
  echo "== $run"
  grep -o "PASS [0-9]* / FAIL [0-9]* / WARN [0-9]*\|重さ [0-9.]* t" "$run/result.md" | head -2 | tr '\n' ' '; echo
  grep "snapshot" "$run/result.md" | grep -o "altitude_ft_pilot=[0-9.]*\|machno=[0-9.]*\|airspeed_kts_pilot=[0-9.]*\|m_total=[0-9.]*\|acf_J[xyz][xyz]_unitmass=[0-9.]*" | tr '\n' ' '; echo
  marks=($(awk -F, '$3=="mark"{print $1}' "$run/events.csv"))
  # 7 marks: YD OFF, A/P off, rudder R, A/P on, A/P off, rudder L, A/P on
  # 9 marks: YD OFF, A/P off, rudder R, wheel R, A/P on, A/P off, rudder L, wheel L, A/P on
  if [ ${#marks[@]} -ge 9 ]; then sides="2:3:4 6:7:8"; else sides="2:3: 5:6:"; fi
  for s in $sides; do
    k=${s%%:*}; rest=${s#*:}; n1=${rest%%:*}; n2=${rest#*:}
    t0=${marks[$k]}; t1=${marks[$n1]}
    [ -n "$t0" ] && [ -n "$t1" ] || continue
    te=$(awk -v t="$t0" 'BEGIN{printf "%.2f", t + 4.2}')
    echo "-- rudder doublet $([ "$k" = 2 ] && echo right || echo left): $t0 .. $t1"
    luajit tests/tools/dr_damping.lua "$run/session.csv" "$te" "$t1" 2>&1
    if [ -n "$FULL" ]; then luajit tests/tools/yd_design.lua "$run/session.csv" "$t0" "$t1" 0 2>&1 | grep -v "^turn"
    else luajit tests/tools/yd_design.lua "$run/session.csv" "$t0" "$t1" 0 2>&1 | grep -v "^return\|^    \|^turn"; fi
    if [ -n "$n2" ] && [ -n "${marks[$n2]}" ]; then
      echo "-- rudder and wheel doublets in one fit: $t0 .. ${marks[$n2]}"
      if [ -n "$FULL" ]; then luajit tests/tools/yd_design.lua "$run/session.csv" "$t0" "${marks[$n2]}" 0 2>&1 | grep -v "^turn"
      else luajit tests/tools/yd_design.lua "$run/session.csv" "$t0" "${marks[$n2]}" 0 2>&1 | grep -v "^return\|^    \|^turn"; fi
    fi
  done
done
