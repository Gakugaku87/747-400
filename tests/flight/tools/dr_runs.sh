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
#     table too (for tests/tools/dr_compare_100.lua);
#   - the window's ranges of altitude, speed, attitude and thrust (did it
#     stay at its condition?), and with the recorder's v15 the fit on
#     X-Plane's own moments and side force (tests/flight/tools/latdir_fit.lua).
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
    tend=${marks[$n2]:-$t1}; [ -n "$n2" ] || tend=$t1
    # the window stayed near its condition? (the second round left it: the
    # A/T drove the thrust and the airplane went thousands of feet)
    awk -F, -v t0="$t0" -v t1="$tend" 'NR==1{for(i=1;i<=NF;i++){gsub(/\r/,"",$i);c[$i]=i};next}
      $c["sim_t"]>=t0 && $c["sim_t"]<=t1 {n++; split("alt ias pitch roll thrust",k," ");
        for(j=1;j<=5;j++){v=$c[k[j]]+0; if(n==1||v<lo[j])lo[j]=v; if(n==1||v>hi[j])hi[j]=v}}
      END{if(n) printf "   the window %s .. %s: altitude %.0f..%.0f ft, IAS %.1f..%.1f kt, pitch %.1f..%.1f, roll %.1f..%.1f deg, thrust an engine %.0f..%.0f kN\n", t0, t1, lo[1],hi[1],lo[2],hi[2],lo[3],hi[3],lo[4],hi[4],lo[5]/1000,hi[5]/1000}' "$run/session.csv"
    # the recorder's v15: the fit on X-Plane's own moments and side force
    if head -1 "$run/session.csv" | grep -q ",l_aero,"; then
      echo "-- on X-Plane's moments (latdir_fit.lua): $t0 .. $tend"
      luajit tests/flight/tools/latdir_fit.lua "$run/session.csv" "$t0" "$tend" 2>&1 | grep -v "^ranges"
    fi
  done
done
