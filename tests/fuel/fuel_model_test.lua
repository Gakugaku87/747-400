-- Run from the repository root with LuaJIT: luajit tests/fuel/fuel_model_test.lua
-- The fuel model (plugins/xtlua/scripts/B747.25.xt.fuel/B747.28.fuel_model.lua)
-- against FCOM 12.20-12.30 (p.1453-1479, airplane 109) and ATA26_28: the
-- normal flows (preflight, CWT fuel, takeoff, after takeoff, tank to
-- engine), suction feed, crossfeed balancing (SP.12), reserve, scavenge and
-- stabilizer transfer, jettison, the EICAS messages and the lights.
local T = dofile("tests/lib/check.lua")("fuel_model")
local F = dofile("plugins/xtlua/scripts/B747.25.xt.fuel/B747.28.fuel_model.lua")

local DT = 1 / 30
local function run(s, inp, seconds)
    local out
    for _ = 1, math.max(1, math.floor(seconds / DT + 0.5)) do out = F.update(s, inp, DT) end
    return out
end
-- powered on the ground, the tanks as given, crossfeed switches ON
local function aircraft(qty)
    local s, inp = F.new(), F.inputs()
    for n = 1, 4 do inp.ac[n], inp.util[n], inp.dc[n] = true, true, true end
    inp.main_bat, inp.hot_bat, inp.gs_bus = true, true, true
    for t, kg in pairs(qty) do s.qty[t] = kg end
    return s, inp
end
local FULL = {ctr = 40000, m1 = 12000, m2 = 36000, m3 = 36000, m4 = 12000, r2 = 4000, r3 = 4000, stab = 8000}
local function copy(t) local c = {} for k, v in pairs(t) do c[k] = v end return c end
local function pumps_on(inp, list)
    for _, id in ipairs(list) do inp.sw[id] = true end
end
local MAINS = {"m1_fwd", "m1_aft", "m2_fwd", "m2_aft", "m3_fwd", "m3_aft", "m4_fwd", "m4_aft"}
local OJS = {"oj2_fwd", "oj2_aft", "oj3_fwd", "oj3_aft"}
local function engines_running(inp)
    for n = 1, 4 do inp.fuel_control[n], inp.running[n], inp.ff[n] = true, true, 0.6 end
end
local function from(out, n) -- the one tank engine n draws from (or "shared")
    local t, count = nil, 0
    for k, share in pairs(out.feed[n]) do if share > 0 then t, count = k, count + 1 end end
    return (count == 1) and t or ((count > 1) and "shared" or nil)
end

-- preflight (FCOM p.1465): pump switches OFF: the main pump PRESS lights on,
-- the override and CWT lights off; crossfeed valves open with their switches
do
    local s, inp = aircraft(FULL)
    local out = run(s, inp, 6)
    for _, id in ipairs(MAINS) do T.check(out.light[id], "preflight: PRESS light " .. id) end
    for _, id in ipairs({"oj2_fwd", "oj3_aft", "ctr_l", "ctr_r"}) do T.check(not out.light[id], "preflight: no PRESS light " .. id) end
    for n = 1, 4 do T.equal(out.valve["x" .. n], 1, "preflight: crossfeed " .. n .. " open") end
    T.check(out.cas.m1_fwd and out.cas.m4_aft, "preflight: FUEL PUMP messages with the pumps low (FCOM p.1477)")
    T.check(out.cas.oj2_fwd, "preflight: FUEL OVRD 2 FWD with its switch OFF before tank to engine (FCOM p.1474)")
    T.check(out.cas.ovd_ctr_l and out.cas.ovd_ctr_r, "preflight: >FUEL OVD CTR with 40 t in the CWT and the switches OFF")
    T.check(not out.cas.press_eng1, "preflight: no FUEL PRESS ENG with the engines stopped")
end

-- before start with fuel in the CWT (FCOM p.1465, NP p.119): main, override
-- and CTR pumps ON: the CWT feeds all four engines through the open crossfeeds
do
    local s, inp = aircraft(FULL)
    pumps_on(inp, MAINS); pumps_on(inp, OJS); pumps_on(inp, {"ctr_l", "ctr_r"})
    engines_running(inp)
    local out = run(s, inp, 6)
    for n = 1, 4 do T.equal(from(out, n), "ctr", "CWT: engine " .. n .. " from the CWT") end
    for _, id in ipairs(OJS) do T.check(not out.pump[id], "CWT: " .. id .. " held off by both CWT pumps (FCOM p.1465)") end
    T.check(not out.cas.ovd_ctr_l and not out.cas.low_ctr_l, "CWT: no CTR messages")
    for _, id in ipairs(MAINS) do T.check(not out.cas[id], "CWT: no FUEL PUMP " .. id) end
    -- takeoff flaps on the ground: crossfeeds 2 and 3 close after 40 s
    -- (ATA26_28 p.461); CWT to engines 1 and 4, mains 2 and 3 to theirs
    inp.flap_lever = 0.5
    out = run(s, inp, 30)
    T.equal(out.valve.x2, 1, "takeoff flaps: crossfeed 2 still open at 30 s")
    out = run(s, inp, 16)
    T.equal(out.valve.x2, 0, "takeoff flaps: crossfeed 2 closed after 40 s")
    T.equal(out.valve.x3, 0, "takeoff flaps: crossfeed 3 closed")
    T.equal(from(out, 1), "ctr", "takeoff: engine 1 from the CWT")
    T.equal(from(out, 2), "m2", "takeoff: engine 2 from main 2 (FCOM p.1465)")
    T.equal(from(out, 3), "m3", "takeoff: engine 3 from main 3")
    T.equal(from(out, 4), "ctr", "takeoff: engine 4 from the CWT")
    T.check(not out.cas.xfeed_config, "takeoff: no >X FEED CONFIG with the flaps in the takeoff range")
    -- airborne with the flaps still at 10: held closed; flaps up: open (FCOM p.1466)
    inp.on_ground = false
    out = run(s, inp, 10)
    T.equal(out.valve.x2, 0, "air, flaps 10: crossfeed 2 held closed")
    inp.flap_lever = 0
    out = run(s, inp, 6)
    T.equal(out.valve.x2, 1, "air, flaps up: crossfeed 2 open")
    for n = 1, 4 do T.equal(from(out, n), "ctr", "after takeoff: engine " .. n .. " from the CWT (FCOM p.1466)") end
end

-- less than 7,700 kg in the CWT, CTR OFF (FCOM p.1466): override/jettison 2
-- to engine 1, 3 to engine 4 on takeoff; then 2 to engines 1 and 2, 3 to 3 and 4
do
    local q = copy(FULL); q.ctr = 5000
    local s, inp = aircraft(q)
    pumps_on(inp, MAINS); pumps_on(inp, OJS)
    engines_running(inp)
    inp.flap_lever = 0.667
    local out = run(s, inp, 45)
    T.check(out.pump.oj2_fwd and out.pump.oj3_aft, "CTR OFF: override/jettison 2 and 3 run (FCOM p.1467)")
    T.equal(from(out, 1), "m2", "CTR OFF takeoff: engine 1 from main 2 (override/jettison 2)")
    T.equal(from(out, 4), "m3", "CTR OFF takeoff: engine 4 from main 3")
    T.equal(from(out, 2), "m2", "CTR OFF takeoff: engine 2 from main 2")
    inp.on_ground, inp.flap_lever = false, 0
    out = run(s, inp, 6)
    T.equal(from(out, 2), "m2", "CTR OFF after takeoff: engine 2 from main 2")
    T.equal(from(out, 3), "m3", "CTR OFF after takeoff: engine 3 from main 3")
    T.equal(from(out, 1), "m2", "CTR OFF after takeoff: engine 1 still from main 2 (left side)")
    T.check(out.cas.ovd_ctr_l and not out.cas.low_ctr_l, "CTR OFF in cruise (pitch 0) with 5 t: >FUEL OVD CTR (1,800 kg or more)")
    -- (2026-11-12 review FA-4) the climb after the pitch has stayed at 5
    -- degrees or more for 30 s (estimate); a pitch crossing 5 degrees back
    -- and forth changes nothing (before, each crossing: the CWT's messages
    -- and the automatic management followed it)
    inp.pitch = 8
    out = run(s, inp, 1)
    T.check(out.cas.ovd_ctr_l and not out.climb, "pitch 8 for 1 s: still the cruise's (30 s hold)")
    for k = 1, 15 do
        inp.pitch = (k % 2 == 0) and 5.3 or 4.7
        out = run(s, inp, 2)
    end
    T.check(out.cas.ovd_ctr_l and not out.climb, "the pitch across 5 degrees every 2 s for 30 s: still the cruise's")
    inp.pitch = 8
    out = run(s, inp, 31)
    T.check(not out.cas.ovd_ctr_l and out.climb, "CTR OFF in climb (pitch 8 for 31 s): no >FUEL OVD CTR")
end

-- a CWT pump low with its switch ON starts override/jettison 2 and 3 (FCOM p.1467)
do
    local s, inp = aircraft(FULL)
    pumps_on(inp, MAINS); pumps_on(inp, OJS); pumps_on(inp, {"ctr_l", "ctr_r"})
    inp.util[2] = false                                   -- CTR L's bus (estimate) lost
    local out = run(s, inp, 2)
    T.check(out.pump.oj2_aft and out.pump.oj3_aft, "CTR L low: override/jettison pumps run")
    -- (2026-12-16) one CWT pump does not override them (FCOM p.1454)
    T.check(out.syn.oj_line[2] and out.syn.oj_line[3],
        "CTR L low: the lines from override/jettison 2 and 3 to the manifold green (CTR R alone does not override them)")
    T.check(out.light.ctr_l, "CTR L low: its PRESS light (switch ON)")
    T.check(out.cas.press_ctr_l, "CTR L low: FUEL PRESS CTR L (low pump with the switch ON)")
end

-- tank to engine (FCOM p.1467, NP p.135): >FUEL TANK/ENG when main 2 is down
-- to main 1; override OFF and crossfeeds 1 and 4 OFF: each engine its own tank
do
    local q = {ctr = 0, m1 = 9000, m2 = 9000, m3 = 9500, m4 = 9000, r2 = 0, r3 = 0, stab = 0}
    local s, inp = aircraft(q)
    pumps_on(inp, MAINS); pumps_on(inp, OJS)
    engines_running(inp)
    inp.on_ground = false
    local out = run(s, inp, 2)
    T.check(out.cas.tank_eng, ">FUEL TANK/ENG with main 2 down to main 1 and crossfeed 1 open")
    T.check(not out.cas.oj2_fwd, "no FUEL OVRD with the switches ON")
    for _, id in ipairs(OJS) do inp.sw[id] = false end
    inp.xfeed[1], inp.xfeed[4] = false, false
    out = run(s, inp, 6)
    T.check(not out.cas.tank_eng, "tank to engine: >FUEL TANK/ENG gone with crossfeeds 1 and 4 closed")
    for n = 1, 4 do T.equal(from(out, n), "m" .. n, "tank to engine: engine " .. n .. " from main " .. n) end
    T.check(not out.cas.oj2_fwd, "tank to engine: no FUEL OVRD with the switch OFF after tank to engine")
    T.check(not out.cas.xfeed_config, "tank to engine: no >X FEED CONFIG")
end

-- suction feed (FCOM p.1455, p.1477): both main pumps of a tank lost with its
-- crossfeed closed: the engine keeps running from its tank, FUEL PRESS ENG
do
    local q = {ctr = 0, m1 = 9000, m2 = 9000, m3 = 9000, m4 = 9000, r2 = 0, r3 = 0, stab = 0}
    local s, inp = aircraft(q)
    pumps_on(inp, MAINS)
    engines_running(inp)
    inp.xfeed[1], inp.xfeed[4] = false, false
    inp.ac[1] = false                                     -- main 1's pumps (estimate)
    local out = run(s, inp, 6)
    T.check(out.suction[1] and out.has_fuel[1], "suction: engine 1 still fed from main 1")
    T.check(out.cas.press_eng1, "suction: FUEL PRESS ENG 1")
    T.check(not out.cas.m1_fwd and not out.cas.m1_aft, "suction: FUEL PUMP 1 messages give way to it")
    inp.xfeed[1] = true
    out = run(s, inp, 6)
    T.check(not out.suction[1] and from(out, 1) ~= "m1", "crossfeed 1 opened: engine 1 fed under pressure from another tank")
end

-- crossfeed balancing (SP.12, FCOM p.199): crossfeeds 1 and 4 open, main 1
-- pumps OFF: engine 1 feeds from main 4 and main 1 keeps its fuel
do
    local q = {ctr = 0, m1 = 7000, m2 = 9000, m3 = 9000, m4 = 9000, r2 = 0, r3 = 0, stab = 0}
    local s, inp = aircraft(q)
    pumps_on(inp, MAINS)
    engines_running(inp)
    inp.xfeed[2], inp.xfeed[3] = false, false
    inp.sw.m1_fwd, inp.sw.m1_aft = false, false
    F.settle(s, inp)
    local out = run(s, inp, 60)
    T.equal(from(out, 1), "m4", "balancing: engine 1 from main 4")
    T.equal(s.qty.m1, 7000, "balancing: main 1 unchanged")
    T.near(s.qty.m4, 9000 - 2 * 0.6 * 60, 1, "balancing: main 4 feeds engines 1 and 4")
end

-- reserve transfer (FCOM p.1464, p.1467): in the air at 18,200 kg in main 2
-- or 3, all four valves open; closed on the ground
do
    local q = {ctr = 0, m1 = 9000, m2 = 18300, m3 = 19000, m4 = 9000, r2 = 4000, r3 = 4000, stab = 0}
    local s, inp = aircraft(q)
    pumps_on(inp, MAINS)
    engines_running(inp)
    inp.on_ground = false
    local out = run(s, inp, 2)
    T.check(not out.res_open, "reserve: shut above 18,200 kg")
    s.qty.m2 = 18150
    out = run(s, inp, 6)
    T.check(out.res_open and out.valve.res3a == 1, "reserve: all four valves open at 18,200 kg in main 2")
    out = run(s, inp, 60)
    T.check(s.qty.r3 < 4000 and s.qty.r2 < 4000, "reserve: both reserve tanks drain into mains 2 and 3")
    T.check(not out.cas.res_xfr2 and not out.cas.res_xfr3, "reserve: no FUEL RES XFR")
    inp.dc[1] = false                                     -- the valves' bus lost on the ground: they cannot close
    inp.on_ground = true
    out = run(s, inp, 15)
    T.check(out.cas.res_xfr2 and out.cas.res_xfr3, "reserve: FUEL RES XFR 2 and 3 when the valves cannot close (10 s, ATA26_28 p.498)")
end
-- (2026-11-12 review FA-6) one reserve transfer valve stuck shut: no FUEL
-- RES XFR (its status message only: ATA26_28 p.498 (28-16)); the other
-- valve of the tank still transfers. Before, the advisory with one valve
do
    local q = {ctr = 0, m1 = 9000, m2 = 18150, m3 = 18150, m4 = 9000, r2 = 4500, r3 = 4500, stab = 0}
    local s, inp = aircraft(q)
    pumps_on(inp, MAINS)
    engines_running(inp)
    inp.on_ground = false
    inp.fail.valve.res2a = true
    local out = run(s, inp, 30)
    T.check(not out.cas.res_xfr2, "reserve 2A stuck shut, 2B open: no FUEL RES XFR 2 (both valves: ATA26_28 p.498)")
    T.check(s.qty.r2 < 4500, "reserve 2 still drains through 2B")
end
-- (2026-11-12 review FA-7) >FUEL TANK/ENG on the ground: main 2 within
-- 500 kg of main 1 AND main 3 within 500 kg of main 4 (FCOM p.1478);
-- before, OR: one side alone showed it
do
    local q = {ctr = 0, m1 = 9000, m2 = 9300, m3 = 12000, m4 = 9000, r2 = 0, r3 = 0, stab = 0}
    local s, inp = aircraft(q)
    pumps_on(inp, MAINS); pumps_on(inp, OJS)
    engines_running(inp)
    inp.on_ground = true
    local out = run(s, inp, 2)
    T.check(not out.cas.tank_eng, "ground: main 2 within 500 kg of main 1 but main 3 3,000 kg over main 4: no >FUEL TANK/ENG (FCOM p.1478: AND)")
    s.qty.m3 = 9300
    out = run(s, inp, 2)
    T.check(out.cas.tank_eng, "ground: both within 500 kg: >FUEL TANK/ENG")
end

-- scavenge (FCOM p.1454, ATA26_28 p.512): below 27,200 kg in main 2 and with
-- the CWT under its float level, two jet pumps into main 2
do
    local q = {ctr = 1500, m1 = 9000, m2 = 25000, m3 = 30000, m4 = 9000, r2 = 4000, r3 = 4000, stab = 0}
    local s, inp = aircraft(q)
    pumps_on(inp, MAINS)
    inp.on_ground = false
    run(s, inp, 3600)
    T.near(s.qty.ctr, 1500 - 272, 2, "scavenge: 272 kg in an hour into main 2 only (main 3 above 27,200 kg)")
end

-- stabilizer transfer (109, FCOM p.1455, p.1466): in flight, flaps up, CWT
-- under 36,470 kg; >FUEL PMP STB on the ground with the switch ON
do
    local q = copy(FULL); q.ctr = 30000
    local s, inp = aircraft(q)
    pumps_on(inp, MAINS); pumps_on(inp, {"stab_l", "stab_r"})
    local out = run(s, inp, 2)
    T.check(out.cas.pmp_stab_l and out.cas.pmp_stab_r, "stab: >FUEL PMP STB on the ground with the switches ON")
    T.check(not out.pump.stab_l, "stab: no transfer on the ground")
    inp.on_ground = false
    out = run(s, inp, 60)
    T.check(out.pump.stab_l and out.pump.stab_r, "stab: pumps run in flight with the flaps up")
    T.check(s.qty.stab < 8000 and s.qty.ctr > 30000, "stab: fuel moves to the CWT")
    s.qty.stab = 0
    out = run(s, inp, 2)
    T.check(out.cas.pres_stab_l, "stab: FUEL PRES STB L when empty and still commanded")
    out = run(s, inp, 31)
    T.check(not out.pump.stab_l, "stab: the pump stops itself after the delay (estimate 30 s)")
end

-- (2026-11-12 review FA-1) after the tank-to-engine procedure mains 2 and
-- 3 a few kg over mains 1 and 4 again (the CWT's scavenge): FUEL OVRD and
-- >X FEED CONFIG do not come back (the condition latched once reached, as
-- FUEL IMBALANCE's); before, they came back for the rest of the flight
do
    local q = {ctr = 0, m1 = 9000, m2 = 9000, m3 = 9000, m4 = 9000, r2 = 0, r3 = 0, stab = 0}
    local s, inp = aircraft(q)
    pumps_on(inp, MAINS); pumps_on(inp, OJS)
    engines_running(inp)
    inp.on_ground = false
    run(s, inp, 2)
    for _, id in ipairs(OJS) do inp.sw[id] = false end
    inp.xfeed[1], inp.xfeed[4] = false, false
    run(s, inp, 6)
    s.qty.m2, s.qty.m3 = s.qty.m1 + 50, s.qty.m4 + 50
    local out = run(s, inp, 10)
    T.check(not out.cas.oj2_fwd and not out.cas.oj3_aft, "after tank to engine, mains 2 and 3 50 kg over 1 and 4: no FUEL OVRD")
    T.check(not out.cas.xfeed_config, "and no >X FEED CONFIG")
    -- (2026-11-23 review SYS-2) held through the touchdown and the taxi:
    -- before, the latch reset on the ground and FUEL OVRD 2 AFT, 2 FWD, 3
    -- AFT, 3 FWD and >X FEED CONFIG came 1 s after the touchdown, to the
    -- gate (FCOM p.1474 (12.30.2), p.1479 (12.30.7): shown before the
    -- tank-to-engine configuration). A new load on the ground (a
    -- refuelling) starts it again (estimate: no source says when)
    inp.on_ground = true
    out = run(s, inp, 1.5)
    local any = false
    for _, id in ipairs(OJS) do any = any or out.cas[id] end
    T.check(not any, "touchdown with mains 2 and 3 over 1 and 4: no FUEL OVRD")
    T.check(not out.cas.xfeed_config, "touchdown: no >X FEED CONFIG")
    out = run(s, inp, 600)
    any = false
    for _, id in ipairs(OJS) do any = any or out.cas[id] end
    T.check(not any and not out.cas.xfeed_config, "after 10 min on the ground: still none")
    for n = 1, 4 do inp.fuel_control[n], inp.running[n], inp.ff[n] = false, false, 0 end
    out = run(s, inp, 5)
    T.check(not out.cas.oj2_fwd and not out.cas.xfeed_config, "engines shut down at the gate: still none")
    s.qty.m2, s.qty.m3 = 20000, 20000
    out = run(s, inp, 1)
    T.check(out.cas.oj2_fwd and out.cas.oj2_aft and out.cas.oj3_fwd and out.cas.oj3_aft,
        "refuelled on the ground (mains 2 and 3 to 20 t): FUEL OVRD with their switches OFF again")
    T.check(out.cas.xfeed_config, "and >X FEED CONFIG with X FEED 1 and 4 OFF")
end

-- (2026-11-12 review FA-2) a jettison down to main 2's standpipe: its
-- override/jettison pumps stop there and start again only 150 kg above it
-- (before, on and off several times a second as mains 1 and 4 flowed in);
-- the jettison time by the actual rate of the last minute
do
    local q = {ctr = 0, m1 = 13000, m2 = 3260, m3 = 3260, m4 = 13000, r2 = 0, r3 = 0, stab = 0}
    local s, inp = aircraft(q)
    pumps_on(inp, MAINS); pumps_on(inp, OJS)
    engines_running(inp)
    inp.on_ground = false
    inp.jett_sel, inp.ftr = 1, 20000
    inp.nozzle[1], inp.nozzle[2] = true, true
    local out = run(s, inp, 1)
    T.check(out.pump.oj2_fwd, "main 2 above the standpipe: its override/jettison pump runs")
    local ons, was = 0, true
    for _ = 1, 600 do                 -- 60 s in 0.1 s frames
        out = run(s, inp, 0.1)
        if out.pump.oj2_fwd and not was then ons = ons + 1 end
        was = out.pump.oj2_fwd
        if s.qty.m2 > 3200 and s.qty.m2 < 3340 and not out.pump.oj2_fwd then
            -- within the 150 kg: stays off
        end
    end
    T.check(ons <= 1, "60 s at the standpipe: the pump started again at most once (" .. ons .. ")")
    s.qty.m2 = 3400
    out = run(s, inp, 0.2)
    T.check(out.pump.oj2_fwd, "main 2 150 kg above the standpipe again: the pump runs")
end

-- jettison (FCOM p.1468-1470): selector A, a nozzle ON: override/jettison
-- pumps and CWT pumps run, valves open, fuel goes overboard; at the fuel to
-- remain everything stops, FUEL OVRD for the pumps that ran until OFF
do
    local q = copy(FULL); q.stab = 0
    local s, inp = aircraft(q)
    pumps_on(inp, MAINS); pumps_on(inp, OJS); pumps_on(inp, {"ctr_l", "ctr_r"})
    engines_running(inp)
    inp.on_ground = false
    inp.jett_sel, inp.ftr = 1, 125000
    local out = run(s, inp, 2)
    T.check(out.armed and not out.jett, "jettison: armed, not yet with the nozzles OFF")
    T.check(out.jett_min > 0, "jettison: a time to go on the synoptic")
    inp.nozzle[1], inp.nozzle[2] = true, true
    out = run(s, inp, 10)
    T.check(out.jett, "jettison: running")
    T.check(out.pump.oj2_fwd and out.pump.oj3_aft, "jettison: override/jettison pumps run")
    T.check(out.valve.jett_m2 == 1 and out.valve.noz_l == 1, "jettison: valves open")
    T.check(out.cas.jett_noz and not out.cas.jett_noz_l, ">JETT NOZ ON (both), not L alone")
    local before = out.total
    out = run(s, inp, 60)
    T.check(out.total < before - 1000, "jettison: fuel goes overboard")
    for _ = 1, 600 do
        out = run(s, inp, 10)
        if out.jett_done then break end
    end
    T.check(out.jett_done and out.total <= 125000 + 500, "jettison: stops at the fuel to remain")
    T.check(not out.pump.oj2_fwd and not out.pump.ctr_l, "jettison done: override/jettison and CWT pumps off")
    T.check(out.cas.oj2_fwd, "jettison done: FUEL OVRD 2 FWD until the selector is OFF (FCOM p.1469)")
    -- (2026-11-13; the 2026-11-12 review FA-5, kept as the FCOM words it, the
    -- user's choice): at the normal end only the pumps stop (FCOM p.1469),
    -- the nozzle valves stay open: FUEL JETT SYS, the total under the fuel
    -- to remain with a nozzle valve open (FCOM p.1474), until the NOZZLE
    -- switches go OFF
    T.check(out.valve.noz_l == 1 and out.valve.noz_r == 1, "jettison done: the nozzle valves stay open (FCOM p.1469)")
    T.check(out.total < 125000, "jettison done: the total under the fuel to remain (" .. out.total .. ")")
    T.check(out.cas.jett_sys, "jettison done, a nozzle valve open: FUEL JETT SYS (FCOM p.1474)")
    inp.nozzle[1], inp.nozzle[2] = false, false
    out = run(s, inp, 6)
    T.check(out.valve.noz_l == 0 and out.valve.noz_r == 0, "NOZZLE OFF: the nozzle valves closed")
    T.check(not out.cas.jett_sys, "NOZZLE OFF: FUEL JETT SYS gone")
    T.check(out.cas.oj2_fwd, "FUEL OVRD 2 FWD still, the selector at A")
    inp.jett_sel = 0
    out = run(s, inp, 6)
    T.check(not out.cas.oj2_fwd, "selector OFF: FUEL OVRD gone")
end

-- imbalance messages and their hysteresis (FCOM p.1473)
do
    local q = {ctr = 0, m1 = 9000, m2 = 20000, m3 = 20000, m4 = 7600, r2 = 0, r3 = 0, stab = 0}
    local s, inp = aircraft(q)
    local out = run(s, inp, 1)
    T.check(out.cas.imbal14, "FUEL IMBAL 1-4 at 1,400 kg")
    s.qty.m4 = 8000
    out = run(s, inp, 1)
    T.check(out.cas.imbal14, "FUEL IMBAL 1-4 stays above 450 kg")
    s.qty.m4 = 8600
    out = run(s, inp, 1)
    T.check(not out.cas.imbal14, "FUEL IMBAL 1-4 gone under 450 kg")
    s.qty.m2 = 23000
    out = run(s, inp, 1)
    T.check(out.cas.imbal23, "FUEL IMBAL 2-3 at 3,000 kg")
end

-- CWT messages (FCOM p.1475-1476): low before start with the switches ON,
-- FUEL PRESS CTR after 60 s
do
    local q = copy(FULL); q.ctr = 6000
    local s, inp = aircraft(q)
    pumps_on(inp, {"ctr_l", "ctr_r"})
    local out = run(s, inp, 2)
    T.check(out.cas.low_ctr_l and out.cas.low_ctr_r, ">FUEL LOW CTR before start under 7,700 kg")
    T.check(not out.cas.press_ctr_l, "no FUEL PRESS CTR yet")
    out = run(s, inp, 60)
    T.check(out.cas.press_ctr_l, "FUEL PRESS CTR after 60 s of FUEL LOW CTR")
end

-- valves without power hold their place; the spar valves follow the FUEL
-- CONTROL switches and the fire switches (ATA26_28 p.454, p.464, p.466)
do
    local s, inp = aircraft(FULL)
    pumps_on(inp, MAINS)
    engines_running(inp)
    local out = run(s, inp, 6)
    T.check(out.has_fuel[1] and out.valve.s1 == 1, "spar valve 1 open with FUEL CONTROL RUN")
    inp.main_bat = false
    inp.xfeed[1] = false
    out = run(s, inp, 6)
    T.equal(out.valve.x1, 1, "no main battery bus: crossfeed 1 stays open")
    out = run(s, inp, 6)
    T.check(out.cas.xfeed1, "FUEL X FEED 1 after 10 s in disagreement")
    T.check(out.light.x1, "crossfeed 1 VALVE light")
    inp.fire_out[2] = true
    out = run(s, inp, 6)
    T.check(out.valve.s2 == 0 and not out.has_fuel[2], "fire switch 2: spar valve 2 closed, no fuel to engine 2")
end

-- the APU from main 2: main 2 and 3 AFT run for it on the ground service bus (FCOM p.1465)
do
    local s, inp = aircraft(FULL)
    inp.apu_fuel = true
    local out = run(s, inp, 6)
    T.check(out.pump.m2_aft and out.pump.m3_aft and not out.pump.m2_fwd, "APU: main 2 and 3 AFT run")
    T.check(out.valve.apu == 1, "APU: fuel valve open")
    T.check(not out.pump.apu_dc and not out.cas.apu_fuel, "APU: no DC pump while main 2 AFT gives pressure, no APU FUEL")
    run(s, inp, 3600)
    -- (2026-11-23 review SYS-3) FPPM p.83 (2.1.1): 300 kg/h on the ground,
    -- 270 kg/h at normal operating altitudes. Before, 150 (estimate)
    T.near(s.qty.m2, 36000 - 300, 1, "APU: 300 kg in an hour on the ground from main 2 (FPPM p.83)")
    inp.on_ground = false
    run(s, inp, 3600)
    T.near(s.qty.m2, 36000 - 300 - 270, 1, "APU: 270 kg in an hour in the air (FPPM p.83, p.107)")
end

-- the APU on the battery (no ground service bus): the DC pump in main 2
-- feeds it from the APU battery bus (ATA26_28 p.478-480); APU FUEL when it
-- cannot give pressure or the valve does not open (FCOM p.902)
do
    local s, inp = aircraft(FULL)
    for n = 1, 4 do inp.ac[n], inp.util[n] = false, false end
    inp.gs_bus, inp.apu_bat = false, true
    inp.apu_fuel = true
    local out = run(s, inp, 6)
    T.check(out.pump.apu_dc and not out.pump.m2_aft, "APU on the battery: the DC pump runs, main 2 AFT does not")
    T.check(not out.cas.apu_fuel, "APU on the battery: no APU FUEL")
    inp.gs_bus = true                                     -- ground service bus: main 2 AFT takes over
    inp.ac[2] = true
    out = run(s, inp, 1)
    T.check(out.pump.m2_aft and not out.pump.apu_dc, "ground service bus: main 2 AFT runs, the DC pump stops")
    inp.gs_bus, inp.ac[2] = false, false
    inp.apu_bat = false                                   -- the DC pump has no power
    out = run(s, inp, 1)
    T.check(out.cas.apu_fuel, "APU FUEL: the DC pump commanded without pressure")
    local s2, inp2 = aircraft(FULL)
    inp2.hot_bat = false                                  -- the valve cannot open
    inp2.apu_fuel = true
    out = run(s2, inp2, 6)
    T.check(not out.cas.apu_fuel, "APU fuel valve: no APU FUEL before 10 s")
    out = run(s2, inp2, 6)
    T.check(out.cas.apu_fuel, "APU FUEL: the valve not open after 10 s")
end

-- the synoptic (FCOM p.1447-1449, ATA26_28 p.421-422): pump symbols white
-- off, cyan armed (override/jettison, stabilizer), green with pressure,
-- amber low, magenta in the jettison; main tank boxes amber when low or in
-- an imbalance (both tanks of the pair); engines amber in suction feed
local SYN = {}
for i, p in ipairs(F.PUMPS) do SYN[p.id] = i end
local function pump_syn(out, id) return out.syn.pump[SYN[id]] end
do
    -- preflight, every switch OFF: all white, tanks white, no suction feed
    local s, inp = aircraft(FULL)
    local out = run(s, inp, 2)
    for _, p in ipairs(F.PUMPS) do T.equal(pump_syn(out, p.id), F.SYN_OFF, "synoptic preflight: " .. p.id .. " white") end
    for n = 1, 4 do T.check(not out.syn.main[n], "synoptic preflight: main " .. n .. " white") end
    for n = 1, 4 do T.check(not out.syn.suction[n], "synoptic preflight: engine " .. n .. " not in suction feed (spar valve closed)") end
    for n = 1, 4 do T.check(not out.syn.main_line[n], "synoptic preflight: no line from main " .. n .. " to its engine") end
    -- main, override and CTR switches ON with fuel in the CWT: mains and CTR
    -- green, override/jettison cyan (held off by the CWT pumps), STAB white
    pumps_on(inp, MAINS); pumps_on(inp, OJS); pumps_on(inp, {"ctr_l", "ctr_r"})
    out = run(s, inp, 2)
    for _, id in ipairs(MAINS) do T.equal(pump_syn(out, id), F.SYN_ON, "synoptic: " .. id .. " green") end
    -- (2026-12-16) the engine lines from the main pumps' status, the engines
    -- not started (p.1447: not the fuel taken)
    for n = 1, 4 do T.check(out.syn.main_line[n], "synoptic: main " .. n .. "'s pumps ON before the start: its engine line green") end
    T.equal(pump_syn(out, "ctr_l"), F.SYN_ON, "synoptic: CTR L green")
    for _, id in ipairs(OJS) do T.equal(pump_syn(out, id), F.SYN_ARMED, "synoptic: " .. id .. " cyan (armed for the logic)") end
    T.equal(pump_syn(out, "stab_l"), F.SYN_OFF, "synoptic: STAB L white (switch OFF)")
    -- STAB switches ON on the ground: armed, not running (cyan)
    pumps_on(inp, {"stab_l", "stab_r"})
    out = run(s, inp, 1)
    T.equal(pump_syn(out, "stab_r"), F.SYN_ARMED, "synoptic: STAB R cyan on the ground (armed)")
    -- CTR L's bus lost: CTR L amber (switch ON, low); the override/jettison
    -- pumps take over: green
    inp.util[2] = false
    out = run(s, inp, 2)
    T.equal(pump_syn(out, "ctr_l"), F.SYN_LOW, "synoptic: CTR L amber, its pressure low")
    T.equal(pump_syn(out, "oj2_aft"), F.SYN_ON, "synoptic: OVRD 2 AFT green once the logic runs it")
    T.equal(pump_syn(out, "oj3_fwd"), F.SYN_ON, "synoptic: OVRD 3 FWD green once the logic runs it")
    -- OVRD 3 FWD's bus (utility 4: estimate) lost too: run by the logic, low
    inp.util[4] = false
    out = run(s, inp, 1)
    T.equal(pump_syn(out, "oj3_fwd"), F.SYN_LOW, "synoptic: OVRD 3 FWD amber, run by the logic without pressure")
    -- a main pump's bus lost with its switch ON: amber
    inp.ac[1] = false
    out = run(s, inp, 1)
    T.equal(pump_syn(out, "m1_fwd"), F.SYN_LOW, "synoptic: MAIN 1 FWD amber (switch ON, no pressure)")
end
do
    -- suction feed: main 1's pumps lost, crossfeed 1 closed, engine 1 running
    local q = {ctr = 0, m1 = 9000, m2 = 9000, m3 = 9000, m4 = 9000, r2 = 0, r3 = 0, stab = 0}
    local s, inp = aircraft(q)
    pumps_on(inp, MAINS)
    engines_running(inp)
    inp.xfeed[1], inp.xfeed[4] = false, false
    inp.ac[1] = false
    local out = run(s, inp, 6)
    T.check(out.syn.suction[1], "synoptic: engine 1 amber in suction feed")
    T.check(not out.syn.suction[2], "synoptic: engine 2 white (its pumps)")
    T.check(out.syn.main_line[1] and out.syn.main_line[2],
        "synoptic: the engine 1 line drawn in suction feed (amber on the panel), engine 2's from its pumps")
    inp.fuel_control[1] = false
    out = run(s, inp, 6)
    T.check(not out.syn.suction[1], "synoptic: engine 1 shut down (spar valve closed): no suction feed shown")
    T.check(not out.syn.main_line[1], "synoptic: engine 1 shut down without main 1's pumps: no line")
end
do
    -- (2026-12-16) the CWT feeding the engines (climb and cruise with CWT
    -- fuel), the main pumps ON: every engine line green, as in FCOM p.1450-
    -- 1452 (before: the line under the green main pumps empty); the main
    -- pumps OFF: none from the mains
    local q = {ctr = 30000, m1 = 9000, m2 = 20000, m3 = 20000, m4 = 9000, r2 = 0, r3 = 0, stab = 0}
    local s, inp = aircraft(q)
    pumps_on(inp, MAINS); pumps_on(inp, {"ctr_l", "ctr_r"})
    engines_running(inp)
    local out = run(s, inp, 6)
    for n = 1, 4 do
        T.check(from(out, n) == "ctr" and out.syn.main_line[n],
            "synoptic: the CWT feeding engine " .. n .. ", main " .. n .. "'s pumps ON: its engine line green")
    end
    for _, id in ipairs(MAINS) do inp.sw[id] = false end
    out = run(s, inp, 6)
    for n = 1, 4 do
        T.check(from(out, n) == "ctr" and not out.syn.main_line[n],
            "synoptic: the main pumps OFF, the CWT feeding engine " .. n .. ": no line from main " .. n)
    end
end
do
    -- (2026-11-09) the crossfeed manifold's flow from the displayed valve
    -- positions and pump status (FCOM p.1447): a pump with pressure that
    -- reaches it. Before, the override/jettison and CWT pumps' switches only:
    -- SP.12's balancing (mains 2 and 3 off, all crossfeeds open, mains 1 and
    -- 4 feeding the four engines: the user's EDDF-OMDB flight) showed none
    local q = {ctr = 0, m1 = 13500, m2 = 9900, m3 = 9900, m4 = 13500, r2 = 0, r3 = 0, stab = 0}
    local s, inp = aircraft(q)
    engines_running(inp)
    local out = run(s, inp, 6)
    T.check(not out.syn.mfld, "manifold: every pump off: no flow")
    pumps_on(inp, {"m1_fwd", "m1_aft", "m4_fwd", "m4_aft"})
    out = run(s, inp, 6)
    T.check(out.syn.mfld, "manifold: mains 1 and 4 on, crossfeeds open: flow")
    T.check(from(out, 2) == "m1" or from(out, 2) == "m4" or from(out, 2) == "shared", "(engine 2 fed through it: " .. tostring(from(out, 2)) .. ")")
    inp.xfeed[1], inp.xfeed[4] = false, false
    out = run(s, inp, 6)
    T.check(not out.syn.mfld, "manifold: crossfeeds 1 and 4 closed, mains 2 and 3 off: no flow (the pumps on do not reach it)")
    -- tank to engine (crossfeeds 2 and 3 open, every main pump on): mains 2
    -- and 3 reach it through their open crossfeeds (the reading: estimate)
    pumps_on(inp, MAINS)
    out = run(s, inp, 6)
    T.check(out.syn.mfld, "manifold: tank to engine, crossfeeds 2 and 3 open: flow")
    inp.xfeed[2], inp.xfeed[3] = false, false
    out = run(s, inp, 6)
    T.check(not out.syn.mfld, "manifold: every crossfeed closed, no override nor CWT pump: no flow")
    -- a pump without pressure (its bus lost) does not count
    inp.xfeed[2] = true
    inp.util[2], inp.ac[2] = false, false
    out = run(s, inp, 6)
    T.check(pump_syn(out, "m2_fwd") == F.SYN_LOW and not out.syn.mfld, "manifold: main 2's pumps without pressure through crossfeed 2: no flow")
end
-- (2026-11-11) the flow through each crossfeed valve between the manifold
-- and its engine's line: the valve shown open with the manifold flowing.
-- Before (the panel's engine fed from the manifold): the tank to engine's
-- segments to mains 2 and 3 white under a green manifold, and in the
-- balancing those to mains 1 and 4 (the user's report)
local function xf(out) return (out.syn.xf[1] and "1" or "-") .. (out.syn.xf[2] and "2" or "-")
    .. (out.syn.xf[3] and "3" or "-") .. (out.syn.xf[4] and "4" or "-") end
do
    local q = {ctr = 0, m1 = 13500, m2 = 9900, m3 = 9900, m4 = 13500, r2 = 0, r3 = 0, stab = 0}
    local s, inp = aircraft(q)
    engines_running(inp)
    local out = run(s, inp, 6)
    T.equal(xf(out), "----", "crossfeed segments: every pump off: none")
    -- SP.12's balancing: mains 2 and 3 off, every crossfeed open
    pumps_on(inp, {"m1_fwd", "m1_aft", "m4_fwd", "m4_aft"})
    out = run(s, inp, 6)
    T.equal(xf(out), "1234", "crossfeed segments: the balancing (mains 1 and 4 into the manifold, out to 2 and 3): all four")
    -- tank to engine: crossfeeds 1 and 4 closed, every main pump on
    pumps_on(inp, MAINS)
    inp.xfeed[1], inp.xfeed[4] = false, false
    out = run(s, inp, 6)
    T.equal(xf(out), "-23-", "crossfeed segments: tank to engine: 2 and 3 (mains 2 and 3 into the manifold)")
    -- every crossfeed closed: none
    inp.xfeed[2], inp.xfeed[3] = false, false
    out = run(s, inp, 6)
    T.equal(xf(out), "----", "crossfeed segments: every crossfeed closed: none")
end
do
    -- the takeoff (FCOM p.1465): the CWT through crossfeeds 1 and 4 to
    -- engines 1 and 4, crossfeeds 2 and 3 closed by the FSMC
    local q = {ctr = 20000, m1 = 12000, m2 = 30000, m3 = 30000, m4 = 12000, r2 = 0, r3 = 0, stab = 0}
    local s, inp = aircraft(q)
    engines_running(inp)
    pumps_on(inp, MAINS); pumps_on(inp, OJS); pumps_on(inp, {"ctr_l", "ctr_r"})
    inp.flap_lever = 0.5
    local out = run(s, inp, 46)
    T.check(out.valve.x2 == 0 and xf(out) == "1--4", "crossfeed segments: takeoff, 2 and 3 closed: 1 and 4 (" .. xf(out) .. ")")
    inp.on_ground, inp.flap_lever = false, 0
    out = run(s, inp, 8)
    T.equal(xf(out), "1234", "crossfeed segments: flaps up after takeoff, 2 and 3 open: all four")
end
do
    -- the CWT pumps with fuel reach it whatever the crossfeeds
    local q = {ctr = 20000, m1 = 12000, m2 = 30000, m3 = 30000, m4 = 12000, r2 = 0, r3 = 0, stab = 0}
    local s, inp = aircraft(q)
    for n = 1, 4 do inp.xfeed[n] = false end
    pumps_on(inp, {"ctr_l", "ctr_r"})
    local out = run(s, inp, 6)
    T.check(pump_syn(out, "ctr_l") == F.SYN_ON and out.syn.mfld, "manifold: CWT pumps on with fuel, crossfeeds closed: flow")
    T.equal(xf(out), "----", "crossfeed segments: the CWT with every crossfeed closed: none (the manifold alone)")
end
-- (2026-11-11 review) a valve shown open with no pressure from its main and
-- no draw by its engine stays white: at the gate with the APU, mains 2 and
-- 3 AFT running for it (FCOM p.1465), every crossfeed ON, the engines
-- stopped: segments 2 and 3 (before: all four, under four empty engine lines)
do
    local s, inp = aircraft(FULL)
    inp.apu_fuel = true
    local out = run(s, inp, 6)
    T.check(out.syn.mfld, "the gate with the APU: the manifold flows (mains 2 and 3 AFT through crossfeeds 2 and 3)")
    T.equal(xf(out), "-23-", "the gate with the APU: segments 2 and 3 only")
    pumps_on(inp, MAINS)
    out = run(s, inp, 6)
    T.equal(xf(out), "1234", "before start, every main pump on, every crossfeed open: all four (FCOM p.1450-1452)")
end
-- (2026-11-11 review) the engine drawn from the manifold: its segment green
-- whatever its valve's symbol shows. The FSMC opens crossfeeds 2 and 3 at
-- the flaps' retraction with the CWT feeding: engines 2 and 3 from the
-- manifold once the valves are past half, the symbols open at the end of
-- travel (before: about 2 s with the engine line green and its segment white)
do
    local q = {ctr = 20000, m1 = 12000, m2 = 30000, m3 = 30000, m4 = 12000, r2 = 0, r3 = 0, stab = 0}
    local s, inp = aircraft(q)
    engines_running(inp)
    pumps_on(inp, MAINS); pumps_on(inp, OJS); pumps_on(inp, {"ctr_l", "ctr_r"})
    inp.flap_lever = 0.5
    local out = run(s, inp, 46)
    inp.on_ground, inp.flap_lever = false, 0
    local seen, bad = false, 0
    for _ = 1, 300 do
        out = F.update(s, inp, DT)
        local v = out.valve.x2
        if v > 0.5 and v < 0.99 and from(out, 2) ~= "m2" and out.feed[2] and next(out.feed[2]) then
            seen = true
            if not out.syn.xf[2] then bad = bad + 1 end
        end
    end
    T.check(seen, "crossfeed 2 in travel with engine 2 from the manifold: seen")
    T.equal(bad, 0, "crossfeed 2 in travel, engine 2 from the manifold: its segment green every frame")
    -- stuck open with its switch OFF: green while engine 2 draws through it
    inp.fail.valve.x2 = true
    inp.xfeed[2] = false
    out = run(s, inp, 6)
    T.check(out.valve.x2 == 1 and from(out, 2) ~= "m2" and out.syn.xf[2],
        "crossfeed 2 stuck open, switch OFF, engine 2 from the manifold: its segment green")
    inp.sw.ctr_l, inp.sw.ctr_r = false, false
    for _, id in ipairs(OJS) do inp.sw[id] = false end
    out = run(s, inp, 6)
    T.check(from(out, 2) == "m2" and not out.syn.xf[2],
        "crossfeed 2 stuck open, switch OFF, engine 2 from main 2: its segment white")
end
do
    -- main tanks: amber below 900 kg (2,000 lb on 570), and both tanks of an
    -- imbalanced pair (1,360 kg for 1-4, 2,720 kg for 2-3: ATA26_28 p.421)
    local q = {ctr = 0, m1 = 9000, m2 = 20000, m3 = 20000, m4 = 9000, r2 = 0, r3 = 0, stab = 0}
    local s, inp = aircraft(q)
    local out = run(s, inp, 1)
    for n = 1, 4 do T.check(not out.syn.main[n], "synoptic: main " .. n .. " white") end
    s.qty.m4 = 7600
    out = run(s, inp, 1)
    T.check(out.syn.main[1] and out.syn.main[4], "synoptic: 1-4 imbalance, mains 1 and 4 amber")
    T.check(not out.syn.main[2] and not out.syn.main[3], "synoptic: 1-4 imbalance, mains 2 and 3 white")
    s.qty.m4 = 9000
    s.qty.m3 = 17000
    out = run(s, inp, 1)
    T.check(out.syn.main[2] and out.syn.main[3] and not out.syn.main[1], "synoptic: 2-3 imbalance, mains 2 and 3 amber")
    s.qty.m3 = 20000
    s.qty.m1, s.qty.m4 = 850, 850
    out = run(s, inp, 1)
    T.check(out.syn.main[1] and out.syn.main[4] and not out.syn.main[2], "synoptic: mains 1 and 4 amber under 900 kg")
    s.qty.m1, s.qty.m4 = 905, 905
    out = run(s, inp, 1)
    T.check(not out.syn.main[1], "synoptic: 905 kg is white in kilograms")
    inp.syn_low_kg = 2000 / 2.20462
    out = run(s, inp, 1)
    T.check(out.syn.main[1], "synoptic: 905 kg is amber in pounds (under 2,000 lb)")
end
do
    -- jettison: the running CWT and override/jettison pumps magenta with flow;
    -- the fuel to remain magenta, white after the completion, flashing for 5 s
    local q = copy(FULL); q.stab = 0
    local s, inp = aircraft(q)
    pumps_on(inp, MAINS); pumps_on(inp, OJS); pumps_on(inp, {"ctr_l", "ctr_r"})
    engines_running(inp)
    inp.on_ground = false
    inp.jett_sel, inp.ftr = 1, 125000
    local out = run(s, inp, 2)
    T.equal(pump_syn(out, "oj2_fwd"), F.SYN_ARMED, "synoptic: armed, nozzles OFF: override/jettison cyan")
    T.check(not out.syn.oj_line[2] and not out.syn.oj_line[3],
        "synoptic: armed, the CWT feeding: no line from override/jettison 2 or 3 to the manifold")
    T.equal(out.ftr_state, 0, "fuel to remain magenta while armed")
    inp.nozzle[1], inp.nozzle[2] = true, true
    out = run(s, inp, 10)
    T.equal(pump_syn(out, "oj2_fwd"), F.SYN_JETT_FLOW, "synoptic: jettison, OVRD 2 FWD magenta with flow")
    T.equal(pump_syn(out, "ctr_r"), F.SYN_JETT_FLOW, "synoptic: jettison, CTR R magenta with flow")
    T.equal(pump_syn(out, "m1_fwd"), F.SYN_ON, "synoptic: jettison, MAIN 1 FWD stays green")
    -- (2026-12-16) FCOM p.1450-1452 (fuel in the CWT): the override/jettison
    -- pumps' short lines up to the crossfeed manifold white (both CWT pumps
    -- override them), the engine lines from the main pumps green
    T.check(not out.syn.oj_line[2] and not out.syn.oj_line[3],
        "synoptic: jettison with CWT fuel: no line from override/jettison 2 or 3 to the manifold")
    for n = 1, 4 do T.check(out.syn.main_line[n], "synoptic: jettison, main " .. n .. "'s line to its engine green") end
    -- to 1,000 kg above the fuel to remain in 10 s steps, then frame by frame
    for _ = 1, 2000 do
        if out.total < inp.ftr + 1000 then break end
        out = run(s, inp, 10)
    end
    for _ = 1, 3000 do
        out = F.update(s, inp, DT)
        if out.jett_done then break end
    end
    T.check(out.jett_done, "jettison completed")
    T.equal(out.ftr_state, 1, "fuel to remain white at the completion")
    local seen_dark, seen_lit = false, false
    for _ = 1, math.floor(4.5 / DT) do
        out = F.update(s, inp, DT)
        if out.ftr_state == 2 then seen_dark = true elseif out.ftr_state == 1 then seen_lit = true end
    end
    T.check(seen_dark and seen_lit, "fuel to remain flashes white for 5 s after the completion")
    out = run(s, inp, 1)
    T.equal(out.ftr_state, 1, "fuel to remain steady white after 5 s")
    T.equal(pump_syn(out, "oj2_fwd"), F.SYN_ARMED, "synoptic: jettison done, OVRD 2 FWD back to cyan")
    inp.jett_sel = 0
    out = run(s, inp, 1)
    T.equal(out.ftr_state, 0, "selector OFF: the fuel to remain's state reset")
end
do
    -- (2026-12-16) a jettison with the CWT empty (CTR switches OFF): the
    -- override/jettison pumps feed the engines too (FCOM p.1469: estimate,
    -- no picture of it), their lines to the manifold green
    local q = copy(FULL); q.stab = 0; q.ctr = 0
    local s, inp = aircraft(q)
    pumps_on(inp, MAINS); pumps_on(inp, OJS)
    engines_running(inp)
    inp.on_ground = false
    inp.jett_sel, inp.ftr = 1, 100000
    inp.nozzle[1], inp.nozzle[2] = true, true
    local out = run(s, inp, 10)
    T.equal(pump_syn(out, "oj3_aft"), F.SYN_JETT_FLOW, "synoptic: jettison, CWT empty: OVRD 3 AFT magenta with flow")
    T.check(out.syn.oj_line[2] and out.syn.oj_line[3],
        "synoptic: jettison, CWT empty: the lines from override/jettison 2 and 3 to the manifold green")
end

-- (2026-12-19, FUEL-20, notes/ATA-28.md §20) the fuel temperature: FCTM
-- p.131 (4.9): cooling about 3 C an hour, 12 C at most in the most extreme
-- conditions; 15 minutes to an hour to stabilize once the TAT is raised
do
    local function temp_after(t, tat, seconds, step)
        step = step or 1
        for _ = 1, math.floor(seconds / step + 0.5) do F.temperature(t, tat, step) end
        return t.fuel
    end
    local t = {skin = 10, fuel = 10}
    T.equal(temp_after(t, 10, 3600), 10, "temperature: fuel, skin and TAT alike stay")
    t = {skin = -3, fuel = 15}
    local c1 = 15 - temp_after(t, -3, 3600)
    T.check(c1 > 2.5 and c1 < 3.0, string.format("temperature: 18 C over the skin: about 3 C the first hour (%.2f)", c1))
    t = {skin = -57, fuel = 15}
    local r = (15 - temp_after(t, -57, 60)) * 60
    T.check(r > 11.8 and r <= 12.0, string.format("temperature: 72 C over the skin: 12 C an hour (%.2f)", r))
    t = {skin = 15, fuel = 15}
    local c2 = 15 - temp_after(t, -57, 3600)
    T.check(c2 > 6.2 and c2 < 6.6, string.format("temperature: the TAT 72 C under at once: the skin's lag, %.2f C the first hour", c2))
    t = {skin = 15, fuel = 15}
    local before = 15 - 72 * (1 - math.exp(-3600 * 0.0001))   -- the old lag
    T.check(before < 15 - 21, string.format("... the old one lag (0.0001/s): %.1f C the first hour, over 12", 15 - before))
    -- the TAT raised over the fuel at -36 (cooling in a -45 C TAT): the fuel
    -- goes on cooling until the skin is warmer, then warms
    t = {skin = -45, fuel = -36}
    local low, at, prev = t.fuel, 0, t.fuel
    for s = 1, 7200 do
        F.temperature(t, -30, 1)
        if t.fuel < low then low, at = t.fuel, s end
        prev = t.fuel
    end
    T.check(at >= 15 * 60 and at <= 60 * 60, string.format("temperature: the TAT raised to -30: the fuel lowest %.0f min after (%.2f C)", at / 60, low))
    T.check(prev > low, "... and warming after it")
    t = {skin = 0, fuel = 5}
    T.equal(F.temperature(t, -40, 0), 5, "temperature: no time (a pause): no change")
    T.equal(t.skin, 0, "... the skin neither")
    t = {skin = -60, fuel = -46}
    T.equal(temp_after(t, -70, 36000, 10), F.TEMP_MIN, "temperature: never under -47 (TEMP_MIN, as before)")
    t = {skin = 15, fuel = 15}
    T.near(temp_after(t, -30, 3600, 0.02), temp_after({skin = 15, fuel = 15}, -30, 3600, 1), 0.001,
        "temperature: the same with 50 frames a second and one")
end

T.done()
