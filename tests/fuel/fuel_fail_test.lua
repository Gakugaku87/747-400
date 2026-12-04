-- Run from the repository root with LuaJIT: luajit tests/fuel/fuel_fail_test.lua
-- The fuel model's failures (2026-11-04; docs/overhaul/notes/ATA-28.md §11):
-- a pump (its low pressure: FUEL PUMP, the PRESS light, suction feed with
-- both main pumps of a tank and the crossfeed closed: FUEL PRESS ENG), a
-- valve stuck (FUEL X FEED, >JETT NOZZLE, FUEL RES XFR from the existing
-- disagreement logic), the temperature sensor (FUEL TEMP SYS), FJCC A and B
-- (>FUEL JETT A, B; both: FUEL JETT SYS). FCOM p.1473-1479.
local T = dofile("tests/lib/check.lua")("fuel_fail")
local F = dofile("plugins/xtlua/scripts/B747.25.xt.fuel/B747.28.fuel_model.lua")

local DT = 1 / 30
local function run(s, inp, seconds)
    local out
    for _ = 1, math.max(1, math.floor(seconds / DT + 0.5)) do out = F.update(s, inp, DT) end
    return out
end
local MAINS = {"m1_fwd", "m1_aft", "m2_fwd", "m2_aft", "m3_fwd", "m3_aft", "m4_fwd", "m4_aft"}
-- in cruise, tank to engine (no CWT fuel), main pumps ON, crossfeeds open
local function cruise()
    local s, inp = F.new(), F.inputs()
    for n = 1, 4 do
        inp.ac[n], inp.util[n], inp.dc[n] = true, true, true
        inp.fuel_control[n], inp.running[n], inp.ff[n] = true, true, 0.6
    end
    inp.main_bat, inp.hot_bat, inp.gs_bus = true, true, true
    inp.on_ground = false
    for t, kg in pairs({ctr = 0, m1 = 10000, m2 = 20000, m3 = 20000, m4 = 10000, r2 = 0, r3 = 0, stab = 0}) do
        s.qty[t] = kg
    end
    for _, id in ipairs(MAINS) do inp.sw[id] = true end
    run(s, inp, 6)
    return s, inp
end

-- nothing failed
do
    local s, inp = cruise()
    local out = run(s, inp, 1)
    for _, id in ipairs(MAINS) do T.check(not out.cas[id] and not out.light[id], "(normal: no FUEL PUMP or PRESS light " .. id .. ")") end
    T.check(not out.cas.temp_sys and not out.cas.jett_a and not out.cas.jett_b and not out.cas.jett_sys,
        "normal: no FUEL TEMP SYS, FUEL JETT A, B or SYS")
end

-- a main pump: its low pressure, FUEL PUMP 2 AFT and the PRESS light; both
-- pumps of main 2 with crossfeed 2 closed: suction feed, FUEL PRESS ENG 2,
-- which hides the FUEL PUMP messages (FCOM p.1477, p.1582)
do
    local s, inp = cruise()
    inp.fail.pump.m2_aft = true
    local out = run(s, inp, 1)
    T.check(not out.pump.m2_aft and out.low.m2_aft, "pump 2 AFT failed: not running, low pressure")
    T.check(out.cas.m2_aft and out.light.m2_aft, "FUEL PUMP 2 AFT, PRESS light (FCOM p.1477)")
    T.check(not out.cas.press_eng2, "one pump: no FUEL PRESS ENG 2")
    inp.fail.pump.m2_fwd = true
    inp.xfeed[2] = false
    out = run(s, inp, 10)
    T.check(out.suction[2] and out.cas.press_eng2, "both main 2 pumps and crossfeed 2 closed: suction feed, FUEL PRESS ENG 2")
    T.check(not out.cas.m2_aft and not out.cas.m2_fwd, "FUEL PRESS ENG 2 hides FUEL PUMP 2 FWD and AFT")
    inp.fail.pump.m2_aft, inp.fail.pump.m2_fwd = false, false
    out = run(s, inp, 1)
    T.check(not out.cas.press_eng2 and not out.cas.m2_aft, "the pumps back: the messages go")
end

-- a crossfeed valve stuck: commanded closed it stays open, FUEL X FEED 2
-- after the disagreement time (FCOM p.1479); the X FEED VALVE light
do
    local s, inp = cruise()
    inp.fail.valve.x2 = true
    inp.xfeed[2] = false
    local out = run(s, inp, 2)
    T.equal(out.valve.x2, 1, "crossfeed 2 stuck: still open")
    out = run(s, inp, 30)
    T.check(out.cas.xfeed2, "FUEL X FEED 2 (FCOM p.1479)")
    T.check(out.light.x2, "the X FEED 2 VALVE light")
    inp.fail.valve.x2 = false
    out = run(s, inp, 10)
    T.equal(out.valve.x2, 0, "unstuck: crossfeed 2 closes")
    T.check(not out.cas.xfeed2, "FUEL X FEED 2 goes")
end

-- a nozzle valve stuck closed: >JETT NOZZLE L with the switch ON (FCOM p.1479)
do
    local s, inp = cruise()
    inp.fail.valve.noz_l = true
    inp.nozzle[1] = true
    local out = run(s, inp, 30)
    T.equal(out.valve.noz_l, 0, "nozzle L stuck: closed")
    T.check(out.cas.jett_nozzle_l, ">JETT NOZZLE L")
end

-- the temperature sensor: FUEL TEMP SYS, and no FUEL TEMP LOW from it
do
    local s, inp = cruise()
    inp.temp = -40
    local out = run(s, inp, 1)
    T.check(out.cas.temp_low and not out.cas.temp_sys, "(-40 degrees: FUEL TEMP LOW)")
    inp.fail.temp = true
    out = run(s, inp, 1)
    T.check(out.cas.temp_sys, "the sensor failed: FUEL TEMP SYS (FCOM p.1478)")
    T.check(not out.cas.temp_low, "no FUEL TEMP LOW from the failed sensor (estimate)")
end

-- the FJCCs: A failed, >FUEL JETT A; selector at A: not armed, at B:
-- armed; both failed: FUEL JETT SYS, which hides >FUEL JETT A and B
do
    local s, inp = cruise()
    inp.fail.fjcc[1] = true
    local out = run(s, inp, 1)
    T.check(out.cas.jett_a and not out.cas.jett_b and not out.cas.jett_sys, "FJCC A: >FUEL JETT A (FCOM p.1474)")
    inp.jett_sel = 1
    out = run(s, inp, 1)
    T.check(not out.armed, "selector A with FJCC A failed: not armed (estimate)")
    inp.jett_sel = 2
    out = run(s, inp, 1)
    T.check(out.armed, "selector B: armed")
    inp.fail.fjcc[2] = true
    out = run(s, inp, 1)
    T.check(out.cas.jett_sys, "both FJCCs: FUEL JETT SYS (FCOM p.1474)")
    T.check(not out.cas.jett_a and not out.cas.jett_b, "FUEL JETT SYS hides >FUEL JETT A and B")
end

-- (2026-12-04, N19-FAIL-01; notes/ATA-28.md §18) the FSMCs: either card
-- does it all (ATA26_28 p.456, p.535; MMEL p.161 22-2); both failed, no
-- fuel management command
local OJS = {"oj2_fwd", "oj2_aft", "oj3_fwd", "oj3_aft"}
local function powered(qty, ground)
    local s, inp = F.new(), F.inputs()
    for n = 1, 4 do
        inp.ac[n], inp.util[n], inp.dc[n] = true, true, true
        inp.fuel_control[n], inp.running[n], inp.ff[n] = true, true, 0.6
    end
    inp.main_bat, inp.hot_bat, inp.gs_bus = true, true, true
    inp.on_ground = ground
    for t, kg in pairs(qty) do s.qty[t] = kg end
    for _, id in ipairs(MAINS) do inp.sw[id] = true end
    return s, inp
end
local FULL = {ctr = 40000, m1 = 12000, m2 = 36000, m3 = 36000, m4 = 12000, r2 = 4000, r3 = 4000, stab = 0}

-- crossfeed 2 and 3 on the takeoff (ATA26_28 p.456, p.461): one card closes
-- them; both failed, they stay open with their switches; failed in the air
-- while closed, they go back to the switches
do
    local s, inp = powered(FULL, true)
    inp.fail.fsmc[1] = true
    inp.flap_lever = 0.5
    local out = run(s, inp, 46)
    T.check(out.xfeed_close and out.valve.x2 == 0 and out.valve.x3 == 0, "FSMC A failed: B closes crossfeed 2 and 3 on the takeoff (ATA26_28 p.456: either)")
    s, inp = powered(FULL, true)
    inp.fail.fsmc[1], inp.fail.fsmc[2] = true, true
    inp.flap_lever = 0.5
    out = run(s, inp, 46)
    T.check(not out.xfeed_close and out.valve.x2 == 1 and out.valve.x3 == 1, "both FSMCs failed: crossfeed 2 and 3 stay open (no close command)")
    T.check(not out.cas.xfeed2 and not out.cas.xfeed3, "both FSMCs: no FUEL X FEED (the valves are where sent)")
    s, inp = powered(FULL, true)
    inp.flap_lever = 0.5
    out = run(s, inp, 46)
    inp.on_ground = false
    out = run(s, inp, 2)
    T.check(out.valve.x2 == 0, "(normal: held closed in the air with flaps 10)")
    inp.fail.fsmc[1], inp.fail.fsmc[2] = true, true
    out = run(s, inp, 6)
    T.check(out.valve.x2 == 1 and out.valve.x3 == 1, "both FSMCs failed in the air: crossfeed 2 and 3 back to their switches (open)")
end

-- override/jettison 2 and 3 (ATA26_28 p.528, p.535): a CWT pump low with its
-- switch ON starts them through the FSMC; both failed, only the bypass
-- (both CWT switches OFF) runs them
do
    local s, inp = powered(FULL, false)
    for _, id in ipairs(OJS) do inp.sw[id] = true end
    inp.sw.ctr_l, inp.sw.ctr_r = true, true
    inp.util[2] = false                                    -- CTR L low (as in fuel_model_test)
    local out = run(s, inp, 2)
    T.check(out.pump.oj2_aft and out.pump.oj3_aft, "(normal: CTR L low starts override/jettison 2 and 3)")
    inp.fail.fsmc[2] = true
    out = run(s, inp, 2)
    T.check(out.pump.oj2_aft and out.pump.oj3_aft, "FSMC B failed: A still runs them")
    inp.fail.fsmc[1] = true
    out = run(s, inp, 2)
    T.check(not out.pump.oj2_aft and not out.pump.oj3_aft and not out.oj_cmd, "both FSMCs failed: CTR L low no longer starts them")
    T.check(not out.light.oj2_aft and not out.cas.oj2_aft, "both FSMCs: no PRESS light or FUEL OVRD for a pump not commanded")
    inp.sw.ctr_l, inp.sw.ctr_r = false, false
    out = run(s, inp, 2)
    T.check(out.pump.oj2_aft and out.pump.oj3_aft, "both FSMCs, both CTR switches OFF: the bypass runs them (ATA26_28 p.535)")
end

-- reserve transfer (ATA26_28 p.496-500): one card opens the valves; both
-- failed, they stay shut (no FUEL RES XFR: no command to disagree with);
-- failed after opening, the relay loses its ground and they close
do
    local q = {ctr = 0, m1 = 9000, m2 = 18150, m3 = 18150, m4 = 9000, r2 = 4000, r3 = 4000, stab = 0}
    local s, inp = powered(q, false)
    inp.fail.fsmc[2] = true
    local out = run(s, inp, 6)
    T.check(out.res_open and out.valve.res2a == 1 and out.valve.res3b == 1, "FSMC B failed: A opens the reserve valves")
    s, inp = powered(q, false)
    inp.fail.fsmc[1], inp.fail.fsmc[2] = true, true
    out = run(s, inp, 30)
    T.check(not out.res_open and out.valve.res2a == 0 and out.valve.res3a == 0, "both FSMCs failed: the reserve valves stay shut")
    T.equal(s.qty.r2, 4000, "both FSMCs: reserve 2 does not transfer (MMEL p.161 22-2 c)")
    T.check(not out.cas.res_xfr2 and not out.cas.res_xfr3, "both FSMCs: no FUEL RES XFR (no open command)")
    inp.fail.fsmc[1], inp.fail.fsmc[2] = false, false
    out = run(s, inp, 6)
    T.check(out.res_open and out.valve.res2a == 1, "the cards back: the valves open")
    inp.fail.fsmc[1], inp.fail.fsmc[2] = true, true
    out = run(s, inp, 6)
    T.check(not out.res_open and out.valve.res2a == 0, "both failed after opening: the valves close (ATA26_28 p.500)")
end

-- the stabilizer transfer (109; FCOM p.1465-1466): one card commands the
-- pumps; both failed, they are not commanded (estimate), the fuel stays
-- and FUEL STAB XFR shows (fails to transfer, FCOM p.1477; estimate)
do
    local q = {ctr = 30000, m1 = 12000, m2 = 36000, m3 = 36000, m4 = 12000, r2 = 4000, r3 = 4000, stab = 8000}
    local s, inp = powered(q, false)
    inp.sw.stab_l, inp.sw.stab_r = true, true
    inp.fail.fsmc[1] = true
    local out = run(s, inp, 10)
    T.check(out.pump.stab_l and out.pump.stab_r and not out.cas.stab_xfr, "FSMC A failed: the stabilizer pumps run, no FUEL STAB XFR")
    s, inp = powered(q, false)
    inp.sw.stab_l, inp.sw.stab_r = true, true
    inp.fail.fsmc[1], inp.fail.fsmc[2] = true, true
    out = run(s, inp, 10)
    T.check(not out.pump.stab_l and not out.pump.stab_r, "both FSMCs failed: the stabilizer pumps not commanded (estimate)")
    T.equal(s.qty.stab, 8000, "both FSMCs: no stabilizer fuel moves")
    T.check(out.cas.stab_xfr, "both FSMCs: FUEL STAB XFR (FCOM p.1477; estimate)")
    T.check(not out.cas.pres_stab_l and not out.light.stab_l, "both FSMCs: no FUEL PRES STB L or light (not activated)")
end

T.done()
