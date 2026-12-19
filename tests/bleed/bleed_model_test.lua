-- Run from the repository root with LuaJIT: luajit tests/bleed/bleed_model_test.lua
-- The bleed air model (plugins/xtlua_keysystems/scripts/B747.55.xt.air/B747.55.bleed_model.lua)
-- against FCOM 2.10-2.50 and LH36: the APU bleed valve, the ducts and
-- isolation valves, starting with APU air and crossbleed, the engine valves
-- with the fire switch, the overheat latch and NAI, and the EICAS messages.
local T = dofile("tests/lib/check.lua")("bleed_model")
local B = dofile("plugins/xtlua_keysystems/scripts/B747.55.xt.air/B747.55.bleed_model.lua")

local DT = 1 / 30
local function run(s, inp, seconds, dt)
    dt = dt or DT
    local out
    for _ = 1, math.max(1, math.floor(seconds / dt + 0.5)) do out = B.update(s, inp, dt) end
    return out
end
-- parked, engines off, APU running with its bleed on, isolation valves open
local function apu_air()
    local s, inp = B.new(), B.inputs()
    inp.apu_selector, inp.apu_n1 = 1, 100
    return s, inp
end
local function engines_idle(inp)
    for n = 1, 4 do inp.n2[n], inp.fuel_run[n] = 65, true end
end

-- the APU bleed valve opens with APU RUNNING (N1 95 % for 2 s) and pressurises
-- all three sections through the isolation valves (FCOM p.575, p.897; LH36 p.88)
do
    local s, inp = apu_air()
    inp.apu_n1 = 90
    local out = run(s, inp, 5)
    T.equal(out.apu_pos, 0, "APU below 95 % N1: valve closed")
    T.check(not out.apu_light, "APU below 95 %: no command, no VALVE light")
    inp.apu_n1 = 100
    out = run(s, inp, 1.5)
    T.equal(out.apu_pos, 0, "APU: not before 2 s at 95 %")
    out = run(s, inp, 1.5)
    T.check(out.apu_light and out.apu_pos > 0 and out.apu_pos < 1, "APU: valve moving, VALVE light")
    out = run(s, inp, 5)
    T.check(not out.apu_light, "APU: valve open, VALVE light out")
    T.equal(out.apu_pos, 1, "APU: valve open")
    T.check(out.duct[1] > 40 and out.duct[2] > 40 and out.duct[3] > 40, "APU: all ducts pressurised, no packs")
    inp.pack_flow = {1, 1, 1}
    out = run(s, inp, 5)
    T.check(out.duct[2] > 28, "APU: three packs keep about 30 psi (FCOM p.895)")
    -- X-Plane's APU air failure: the valve stays open, no air
    inp.apu_air_failed = true
    out = run(s, inp, 5)
    T.check(out.apu_pos == 1 and out.duct[2] < 1, "APU air failed: valve open, ducts empty")
    inp.apu_air_failed = false
    out = run(s, inp, 5)
    T.check(out.duct[2] > 28, "APU air back")
    -- selector OFF closes the valve at once (FCOM p.897)
    inp.apu_selector = 0
    out = run(s, inp, 5)
    T.equal(out.apu_pos, 0, "APU selector OFF: valve closed")
    T.check(out.duct[2] < 1, "APU selector OFF: ducts empty")
end

-- with the isolation valves closed the L and R transmitters, on the wing side,
-- read 0 with APU air only (LH36 p.94)
do
    local s, inp = apu_air()
    inp.isln_on = {false, false}
    local out = run(s, inp, 10)
    T.equal(out.isln_pos[1], 0, "ISLN L closed")
    T.check(out.duct[2] > 40, "ISLN closed: centre duct on APU air")
    T.check(out.duct[1] < 1 and out.duct[3] < 1, "ISLN closed: L and R read 0")
end

-- starting on APU air (2026-12-18): the start valve opens on the command
-- without waiting for the start's air (ATA70_80 p.543-544: the upstream air
-- opens it; FCOM p.879), with the three packs on too, the duct then weak
-- (under FCOM p.183's 30 psi; FCOM p.895: the APU's air runs all the packs
-- except during an engine start: X-Plane's starter turns slowly), with one
-- pack the start's pressure; the PRV opens 15 s after the start valve
-- closes (LH36 p.48). Before, with the three packs on the valve waited
do
    local s, inp = apu_air()
    inp.pack_flow = {1, 1, 1}
    run(s, inp, 10)
    inp.start_pulled[4], inp.fuel_run[4] = true, true
    local out = run(s, inp, 5)
    T.check(out.eng[4].start_valve_open, "start with three packs on: the start valve opens (no wait for air)")
    T.check(out.eng[4].prsov_open, "start: the PRSOV opens backwards")
    T.near(out.duct[3], 42 * 0.7 * (B.APU_START_CAP / 4.8) ^ 2, 0.1,
        string.format("start with three packs on: a weak duct (%.1f psi, the start's flow over the APU's)", out.duct[3]))
    inp.pack_flow = {1, 0, 0}
    out = run(s, inp, 5)
    T.check(out.eng[4].start_valve_open, "start with one pack: the start valve open")
    T.check(out.duct[3] >= 30, "start with one pack: duct holds the start pressure (FCOM p.183: 30 psi)")
    -- the engine comes up, START drops out at 50 % N2
    inp.n2[4] = 55
    inp.start_pulled[4] = false
    out = run(s, inp, 1)
    T.check(not out.eng[4].start_valve_open, "starter cutout: start valve closed")
    inp.n2[4] = 65
    out = run(s, inp, 13)
    T.check(not out.eng[4].prv_open, "after the start: PRV still closed at 14 s")
    out = run(s, inp, 2)
    T.check(out.eng[4].prv_open and out.eng[4].prsov_open, "after the start: PRV and PRSOV open at 16 s")
    T.check(out.eng[4].psi > 50, "after the start: engine bleed air")
    T.check(not out.eng[4].off_alert, "after the start: no >BLEED 4 OFF")
    -- what each source gives (X-Plane's bleed loss): the group's flow by
    -- their capacity (engine 4 at idle 1.5, the APU 3.2 with no start
    -- signalled, pack 1 takes 1.0)
    T.near(out.eng[4].flow + out.apu_flow, 1.0, 1e-6, "the sources give what pack 1 takes")
    T.near(out.eng[4].flow / out.apu_flow, 1.5 / B.APU_CAP, 0.01, "engine 4 and the APU share it by capacity")
    T.equal(out.eng[1].flow, 0, "engine 1 not running: gives nothing")
end

-- three START switches pulled on APU air with the packs off (manual start):
-- (2026-12-18) the three start valves open, the three starters on a weak
-- duct (19.3 psi: slow starts; FCOM p.123-124: two engines at the same time
-- with the three packs off), and nothing flaps around the PRSOV's 10 psi
-- (estimate, notes/ATA-36.md §6). Before, two (the start's 25 psi), the
-- third waiting; before 2026-11-11 (the APU 3.2), one
do
    local s, inp = apu_air()
    inp.autostart = false
    run(s, inp, 10)
    for n = 2, 4 do inp.start_pulled[n] = true end
    local out = run(s, inp, 15)
    local open = 0
    for n = 2, 4 do if out.eng[n].start_valve_open then open = open + 1 end end
    T.equal(open, 3, "three starts on APU air, packs off: the three start valves open")
    T.near(out.duct[2], 42 * 0.7 * (B.APU_START_CAP / 5.4) ^ 2, 0.1,
        string.format("three starts on APU air: a weak duct (%.1f psi)", out.duct[2]))
    local changes, last = 0, out.eng[3].prsov_open
    for _ = 1, 90 do
        out = B.update(s, inp, DT)
        if out.eng[3].prsov_open ~= last then changes, last = changes + 1, out.eng[3].prsov_open end
    end
    T.equal(changes, 0, "three starts on APU air: the PRSOVs stay put")
end
-- (2026-12-18) a start valve opens only when the duct would still hold the
-- PRSOV's 10 psi with its starter, and the packs' 12 psi (their FCSOVs:
-- ATA21 p.40-42) while a pack on it takes air (estimate): three packs on,
-- ADP 1 on the APU's air and three START switches, two open (12.6 psi),
-- the third waits (7.8 psi with it), and nothing flaps; with the packs off
-- it opens
do
    local s, inp = apu_air()
    inp.autostart = false
    inp.pack_flow = {1, 1, 1}
    inp.adp[1], inp.adp_load[1] = true, 0
    run(s, inp, 10)
    for n = 2, 4 do inp.start_pulled[n] = true end
    local out = run(s, inp, 5)
    local open = 0
    for n = 2, 4 do if out.eng[n].start_valve_open then open = open + 1 end end
    T.equal(open, 2, "three packs on, ADP 1, three starts: two start valves open, the third waits")
    T.check(out.duct[2] >= B.PACK_MIN_PSI, string.format("three packs on, three starts: the duct holds the packs' 12 psi (%.2f)", out.duct[2]))
    local changes, last = 0, {}
    for n = 2, 4 do last[n] = out.eng[n].start_valve_open end
    for _ = 1, 90 do
        out = B.update(s, inp, DT)
        for n = 2, 4 do
            if out.eng[n].start_valve_open ~= last[n] then changes, last[n] = changes + 1, out.eng[n].start_valve_open end
        end
    end
    T.equal(changes, 0, "three packs on, three starts: the start valves stay put")
    inp.pack_flow = {0, 0, 0}
    out = run(s, inp, 5)
    open = 0
    for n = 2, 4 do if out.eng[n].start_valve_open then open = open + 1 end end
    T.equal(open, 3, "the packs off: the third opens")
end

-- (2026-11-11) two engines at once on APU air (FCOM p.123-124: "To start
-- two engines at the same time, it may be necessary to set three packs
-- off"): the APU controller's air while a start is signalled (ATA70_80
-- p.556), by the outside air (delta / sqrt(theta), at most ISA's at that
-- pressure; estimate). The review: demand pump 1 in AUTO before the start
-- (FCOM p.119) runs ADP 1 on the APU's air, unloaded (ADP_IDLE_FLOW); three
-- packs and a start nowhere, the cold elevated airports too (FCOM p.895)
T.near(B.apu_air_ratio(nil, nil), 1, 1e-12, "the APU's air: no outside air given, ISA's")
T.near(B.apu_air_ratio(1, 308.15 / 288.15), 1 / math.sqrt(308.15 / 288.15), 1e-12, "35 °C at sea level: 0.967")
T.near(B.apu_air_ratio(1, 253.15 / 288.15), 1, 1e-12, "-20 °C: no more than ISA's")
T.near(B.apu_air_ratio(0.8320, 0.9657 - 30 / 288.15), 0.8320 ^ 0.9049, 1e-12,
    "5,000 ft at ISA - 30: no more than ISA's at that pressure (before: up to 1)")
local LEAK = 0.5 / 32           -- the hydraulic model's leakage on ADP 1's rated flow
local function two_starts(delta, theta, alt, packs, adp, nstart)
    local s, inp = apu_air()
    inp.autostart = false
    inp.amb_delta, inp.amb_theta, inp.altitude = delta, theta, alt
    for p = 1, packs do inp.pack_flow[p] = 1 end
    inp.adp[1], inp.adp_load[1] = adp or false, LEAK
    run(s, inp, 10)
    for n = 5 - (nstart or 2), 4 do inp.start_pulled[n] = true end
    local out = run(s, inp, 15)     -- the duct settled (DUCT_LAG_S)
    local open = 0
    for n = 1, 4 do if out.eng[n].start_valve_open then open = open + 1 end end
    return open, out.duct[2]
end
local function isa(alt)
    local theta = 1 - 6.8756e-6 * alt
    return theta ^ 5.2559, theta
end
local d1000, t1000 = isa(1000)
local d2373, t2373 = isa(2373)
local d13300, t13300 = isa(13300)
local d7316 = isa(7316)
local d8360 = isa(8360)
local cases = {
    -- name, delta, theta, altitude, packs, ADP 1 unloaded, starts, valves
    -- open, the duct (psi). (2026-12-18) The valves open without waiting
    -- for the start's air: the duct sets how fast X-Plane's starters turn
    -- (its air the duct over 27.5 psi). Before, the valves open with the
    -- start's 25 psi: 2, 1, 1, 2, 1, 2, 2, 0, 0, 2, 1, 1, 1, 2, 2, 1, 0, 0,
    -- 0, 0
    {"ISA at sea level, one pack on", 1, 1, 0, 1, false, 2, 2, 26.66},
    {"ISA at sea level, two packs on", 1, 1, 0, 2, false, 2, 2, 17.99},
    {"35 °C at sea level, one pack on", 1, 308.15 / 288.15, 0, 1, false, 2, 2, 24.93},
    {"35 °C at sea level, packs off", 1, 308.15 / 288.15, 0, 0, false, 2, 2, 31.29},
    {"5,000 ft at ISA, one pack on", 0.8320, 0.9657, 5000, 1, false, 2, 2, 19.11},
    {"5,000 ft at ISA, packs off", 0.8320, 0.9657, 5000, 0, false, 2, 2, 29.77},
    {"5,000 ft at ISA + 20, packs off", 0.8320, 0.9657 + 20 / 288.15, 5000, 0, false, 2, 2, 29.10},
    {"ISA at sea level, three packs on", 1, 1, 0, 3, false, 2, 2, 12.95},
    {"-20 °C at sea level, three packs on", 1, 253.15 / 288.15, 0, 3, false, 2, 2, 12.95},
    -- the FCOM's configuration: ADP 1 on the APU's air
    {"ISA at sea level, one pack on, ADP 1", 1, 1, 0, 1, true, 2, 2, 25.50},
    {"1013 hPa, 25 °C, one pack on, ADP 1", 1, 298.15 / 288.15, 0, 1, true, 2, 2, 24.64},
    {"1000 hPa, 10 °C, one pack on, ADP 1", 1000 / 1013.25, 283.15 / 288.15, 0, 1, true, 2, 2, 24.90},
    {"1,000 ft at ISA, one pack on, ADP 1", d1000, t1000, 1000, 1, true, 2, 2, 23.88},
    {"ISA at sea level, packs off, ADP 1", 1, 1, 0, 0, true, 2, 2, 31.35},
    {"13,300 ft at ISA + 20, packs off, ADP 1", d13300, t13300 + 20 / 288.15, 13300, 0, true, 2, 2, 21.95},
    {"ISA at sea level, two packs on, ADP 1, one start", 1, 1, 0, 2, true, 1, 1, 30.77},
    {"ISA at sea level, three packs on, ADP 1, one start", 1, 1, 0, 3, true, 1, 1, 23.46},
    {"ISA at sea level, three packs on, one start", 1, 1, 0, 3, false, 1, 1, 24.48},
    -- the review's cold elevated airports (opened before the ISA cap)
    {"2,373 ft at -25 °C, three packs on, one start", d2373, 248.15 / 288.15, 2373, 3, false, 1, 1, 20.93},
    {"1,487 ft at -15 °C, three packs on, one start", 0.9475, 258.15 / 288.15, 1487, 3, false, 1, 1, 22.20},
    -- (2026-12-18) the elevated airports in PROGRESS's next item 30: Mexico
    -- City (MMMX, 7,316 ft) at 20 °C and Bogota (SKBO, 8,360 ft) at 14 °C,
    -- at ISA's pressure
    {"MMMX at 20 °C, packs off, ADP 1", d7316, 293.15 / 288.15, 7316, 0, true, 2, 2, 23.50},
    {"MMMX at 20 °C, one pack on, ADP 1", d7316, 293.15 / 288.15, 7316, 1, true, 2, 2, 14.57},
    {"SKBO at 14 °C, packs off, ADP 1", d8360, 287.15 / 288.15, 8360, 0, true, 2, 2, 22.15},
}
for _, c in ipairs(cases) do
    local open, duct = two_starts(c[2], c[3], c[4], c[5], c[6], c[7])
    T.equal(open, c[8], string.format("starts on APU air, %s: %d start valve(s) open", c[1], c[8]))
    T.near(duct, c[9], 0.05, string.format("starts on APU air, %s: the duct %.2f psi (X-Plane's air %.2f)", c[1], c[9], c[9] / 27.5))
end
-- the APU's start air only while a start is signalled (ATA70_80 p.556):
-- without it the packs' air as before (3.2: about 30 psi with three
-- packs); START pulled, more; the starter's cutout, back. ADP 1 unloaded
-- takes ADP_IDLE_FLOW, at its rated flow ADP_FLOW
do
    local s, inp = apu_air()
    inp.autostart = false
    inp.pack_flow = {1, 1, 1}
    local out = run(s, inp, 10)
    T.near(out.duct[2], 42 * (1 - 0.3 * 3 / 3.2), 0.05, "three packs on APU air, no start: as before (3.2)")
    inp.start_pulled[4] = true
    out = run(s, inp, 5)
    T.check(out.eng[4].start_valve_open, "three packs and START 4: the start valve opens (2026-12-18: no wait for air)")
    T.near(out.duct[2], 42 * 0.7 * (B.APU_START_CAP / 4.8) ^ 2, 0.1,
        "START 4 signalled: the APU's start air, the starter's flow over it (under 30 psi: FCOM p.895)")
    inp.start_pulled[4] = false
    out = run(s, inp, 5)
    T.near(out.duct[2], 42 * (1 - 0.3 * 3 / 3.2), 0.05, "START 4 released: the packs' air again")
    inp.adp[1], inp.adp_load[1] = true, 0
    out = run(s, inp, 5)
    T.near(out.duct[2], 42 * (1 - 0.3 * 3.1 / 3.2), 0.05, "ADP 1 unloaded: 0.1 of a pack")
    inp.adp_load[1] = 1
    out = run(s, inp, 5)
    T.near(out.duct[2], 42 * 0.7 * (3.2 / 3.3) ^ 2, 0.05, "ADP 1 at its rated flow: 0.3 of a pack")
end

-- crossbleed start (2026-12-18): with the donor at idle (65 % N2) the start
-- valve opens on a weak duct (21.9 psi: a slow start), at 70 % N2 (FCOM
-- p.183) the start's 30 psi. Before, the valve waited with the donor at
-- idle
do
    local s, inp = B.new(), B.inputs()
    inp.isln_on = {false, false}
    inp.n2[1], inp.fuel_run[1] = 65, true
    run(s, inp, 20)
    inp.start_pulled[2], inp.fuel_run[2] = true, true
    local out = run(s, inp, 15)
    T.check(out.eng[2].start_valve_open, "crossbleed: donor at idle, the start valve opens (no wait for air)")
    T.near(out.duct[1], 45 * 0.7 * (1.5 / 1.8) ^ 2, 0.1, string.format("crossbleed: donor at idle, a weak duct (%.1f psi)", out.duct[1]))
    inp.n2[1] = 70
    out = run(s, inp, 5)
    T.check(out.eng[2].start_valve_open, "crossbleed: donor at 70 % N2 starts it")
    T.near(out.duct[1], 45 * (1 - 0.3 * 1.8 / 2.0), 0.1, string.format("crossbleed: donor at 70 %% N2, the start's 30 psi (%.1f)", out.duct[1]))
end

-- the bleed switch off with the engine running: PRSOV closed and >BLEED OFF
-- (FCOM p.619; LH36 p.68); the NAI switch still opens the PRV (FCOM p.576)
do
    local s, inp = B.new(), B.inputs()
    engines_idle(inp)
    run(s, inp, 20)
    inp.bleed_on[2] = false
    local out = run(s, inp, 1)
    T.check(not out.eng[2].prsov_open, "bleed 2 off: PRSOV closed")
    T.check(out.eng[2].off_alert, "bleed 2 off: >BLEED 2 OFF")
    T.check(not out.eng[2].prv_open and out.eng[2].psi == 0, "bleed 2 off: PRV closed")
    inp.nai_on[2] = true
    out = run(s, inp, 1)
    T.check(out.eng[2].prv_open and out.eng[2].psi > 50, "bleed 2 off, NAI on: PRV open for the nacelle")
    T.check(not out.eng[2].prsov_open, "bleed 2 off, NAI on: PRSOV still closed")
    inp.n2[2] = 20
    out = run(s, inp, 1)
    T.check(not out.eng[2].off_alert, "engine 2 below 50 % N2: no >BLEED 2 OFF")
end

-- the fire switch closes the engine valves (LH36 p.26)
do
    local s, inp = B.new(), B.inputs()
    engines_idle(inp)
    run(s, inp, 20)
    inp.fire_out[3] = true
    local out = run(s, inp, 1)
    T.check(not out.eng[3].prsov_open and not out.eng[3].prv_open and not out.eng[3].hpsov_open,
        "fire 3: PRSOV, PRV and HPSOV closed")
end

-- without its DC bus the ASCTU cannot pulse the latching solenoids: the
-- valves stay where they were, whatever the switch or the fire switch does;
-- with the power back they follow them (ATA30_32_35_36 p.20, p.66)
do
    local s, inp = B.new(), B.inputs()
    engines_idle(inp)
    run(s, inp, 20)
    inp.dc[2] = false
    local out = run(s, inp, 1)
    T.check(out.eng[2].prsov_open and out.eng[2].prv_open and out.eng[2].psi > 50,
        "DC bus 2 lost: engine 2 valves stay open")
    inp.bleed_on[2], inp.fire_out[2] = false, true
    out = run(s, inp, 1)
    T.check(out.eng[2].prsov_open and out.eng[2].prv_open, "DC bus 2 lost: the switches do nothing")
    inp.dc[2] = true
    out = run(s, inp, 1)
    T.check(not out.eng[2].prsov_open and not out.eng[2].prv_open and not out.eng[2].hpsov_open,
        "DC bus 2 back: the fire switch closes them")
end

-- overheat: latched after 5 s, SYS FAULT and BLD OVHT/PRV; reset by the
-- switch off and ON (LH36 p.100; FCOM p.612)
do
    local s, inp = B.new(), B.inputs()
    engines_idle(inp)
    run(s, inp, 20)
    inp.overheat[1] = true
    local out = run(s, inp, 4)
    T.check(not out.eng[1].sys_fault, "overheat: not before 5 s")
    out = run(s, inp, 2)
    T.check(out.eng[1].sys_fault and out.eng[1].ovht_alert, "overheat: SYS FAULT and BLD 1 OVHT/PRV")
    T.check(not out.eng[1].prsov_open, "overheat: valves closed")
    inp.overheat[1] = false
    out = run(s, inp, 2)
    T.check(out.eng[1].sys_fault, "overheat gone: stays latched")
    inp.bleed_on[1] = false
    run(s, inp, 1)
    inp.bleed_on[1] = true
    out = run(s, inp, 1)
    T.check(not out.eng[1].sys_fault and out.eng[1].prsov_open, "switch off and ON: reset")
end

-- (2026-12-19, PNEU-12) the GE airplane: the thrust reverser out of its
-- stowed position opens the HPSOV and the PRV with the bleed switch off
-- (FCOM p.576; ATA30_32_35_36 p.54, p.68); bleed air for the reverser with
-- the switch ON or off, but not with the PRV failed closed, closed by a
-- bleed air overheat, while the start valve is not closed, or with the
-- fire switch out (FCOM p.613)
do
    local s, inp = B.new(), B.inputs()
    engines_idle(inp)
    run(s, inp, 20)
    for n = 1, 4 do inp.bleed_on[n] = false end
    local out = run(s, inp, 1)
    T.check(not out.eng[1].prv_open and not out.eng[1].hpsov_open, "PNEU-12, bleed 1 off: PRV and HPSOV closed")
    T.check(out.eng[1].rev_air, "PNEU-12, bleed 1 off: air for reverser 1 (its PRV opens for the reverse)")
    inp.rev_out[1] = true
    out = run(s, inp, 1)
    T.check(out.eng[1].prv_open and out.eng[1].hpsov_open and out.eng[1].psi > 50,
        "PNEU-12, reverser 1 out with bleed 1 off: PRV and HPSOV open")
    T.check(not out.eng[1].prsov_open and out.eng[1].rev_air, "PNEU-12, reverser 1 out: PRSOV still closed, air for it")
    inp.rev_out[1] = false
    out = run(s, inp, 1)
    T.check(not out.eng[1].prv_open, "PNEU-12, reverser 1 stowed, bleed 1 off: PRV closed again")
    -- the fire switch, the PRV failed closed, the ASCTU without its DC
    -- (the PRV keeps its closed position)
    inp.fire_out[2], inp.fail.prv_closed[3], inp.dc[4] = true, true, false
    out = run(s, inp, 1)
    T.check(not out.eng[2].rev_air, "PNEU-12, fire switch 2 out: no air for reverser 2")
    T.check(not out.eng[3].rev_air, "PNEU-12, PRV 3 failed closed: no air for reverser 3")
    T.check(not out.eng[4].rev_air, "PNEU-12, DC bus 4 lost with PRV 4 closed: no air for reverser 4")
end
do
    local s, inp = B.new(), B.inputs()
    engines_idle(inp)
    run(s, inp, 20)
    inp.overheat[2] = true
    local out = run(s, inp, 6)
    T.check(not out.eng[2].prv_open and not out.eng[2].rev_air, "PNEU-12, overheat 2 latched: PRV closed, no air for reverser 2")
    inp.rev_out[2], inp.overheat[2] = true, false
    out = run(s, inp, 1)
    T.check(not out.eng[2].prv_open and not out.eng[2].hpsov_open and not out.eng[2].rev_air,
        "PNEU-12, overheat 2 latched: the reverse does not open its PRV and HPSOV")
    inp.fail.start_open[3] = true
    out = run(s, inp, 1)
    T.check(not out.eng[3].prv_open and not out.eng[3].rev_air, "PNEU-12, start valve 3 open: no air for reverser 3")
    inp.fail.start_open[3] = false
    out = run(s, inp, 14)
    T.check(not out.eng[3].rev_air, "PNEU-12, start valve 3 closed 14 s: not yet (the PRV's 15 s)")
    out = run(s, inp, 2)
    T.check(out.eng[3].prv_open and out.eng[3].rev_air, "PNEU-12, start valve 3 closed 16 s: PRV open, air for reverser 3")
end

-- isolation valves: about 2 s to move; without their AC bus they stay put
-- and BLEED ISLN comes after 10 s (FCOM p.619; ATA30_32_35_36 p.22)
for _, fps in ipairs({20, 30, 45}) do
    local dt = 1 / fps
    local s, inp = apu_air()
    run(s, inp, 10, dt)
    inp.isln_on[1] = false
    local out = run(s, inp, 1, dt)
    T.check(out.isln_pos[1] > 0.3 and out.isln_pos[1] < 0.7, fps .. " fps ISLN L moving at 1 s")
    T.check(out.isln_light[1], fps .. " fps ISLN L moving: VALVE light (FCOM p.576)")
    out = run(s, inp, 2, dt)
    T.equal(out.isln_pos[1], 0, fps .. " fps ISLN L closed")
    T.check(not out.isln_light[1], fps .. " fps ISLN L closed: VALVE light out")
    T.check(not out.isln_alert[1], fps .. " fps ISLN L: no BLEED ISLN L")
    inp.ac[3] = false
    inp.isln_on[2] = false
    out = run(s, inp, 9, dt)
    T.equal(out.isln_pos[2], 1, fps .. " fps ISLN R without AC bus 3 stays open")
    T.check(not out.isln_alert[2], fps .. " fps ISLN R: no message at 9 s")
    out = run(s, inp, 2, dt)
    T.check(out.isln_alert[2], fps .. " fps ISLN R: BLEED ISLN R at 11 s")
end

-- the APU valve needs DC bus 2 for its command and AC bus 2 to move;
-- >BLEED ISLN APU after 10 s of disagreement (LH36 p.89; ATA30_32_35_36 p.28)
do
    local s, inp = apu_air()
    inp.ac[2] = false
    local out = run(s, inp, 12)
    T.check(out.apu_valve_cmd and out.apu_pos == 0, "APU valve without AC bus 2: commanded, not moving")
    out = run(s, inp, 1)
    T.check(out.apu_alert, "APU valve: >BLEED ISLN APU")
    inp.ac[2], inp.dc[2] = true, false
    out = run(s, inp, 1)
    T.check(not out.apu_valve_cmd, "APU valve without DC bus 2: no command")
end

-- BLEED ASCTU A, B (status): channel A without DC bus 1, B without DC bus 3,
-- for 20 s (ATA30_32_35_36 p.16; LH36 p.92)
do
    local s, inp = B.new(), B.inputs()
    run(s, inp, 1)
    inp.dc[3] = false
    local out = run(s, inp, 19)
    T.check(not out.asctu_alert[2], "ASCTU B: not before 20 s")
    out = run(s, inp, 2)
    T.check(out.asctu_alert[2] and not out.asctu_alert[1], "ASCTU B after 20 s without DC bus 3, not A")
    inp.dc[3] = true
    out = run(s, inp, 0.1)
    T.check(not out.asctu_alert[2], "ASCTU B gone with DC bus 3 back")
end

-- EXT AIR on the ECS synoptic: the ducts pressurized or a pack operating
-- with the APU and the engines off, and a moment after (FCOM p.578)
do
    local s, inp = B.new(), B.inputs()
    inp.ground_air_psi = 30
    local out = run(s, inp, 2)
    T.check(out.ext_air, "ground air, APU and engines off: EXT AIR")
    inp.ground_air_psi = 0
    out = run(s, inp, 2)
    T.check(out.ext_air, "ground air gone: EXT AIR for a moment")
    out = run(s, inp, 6)
    T.check(not out.ext_air, "ground air gone 8 s (the ducts empty in 2 s, then 5 s): EXT AIR off")
    s, inp = apu_air()
    out = run(s, inp, 10)
    T.check(out.duct[2] > 40 and not out.ext_air, "APU air: no EXT AIR")
    inp.apu_selector, inp.apu_n1, inp.ground_air_psi = 0, 0, 30
    engines_idle(inp)
    out = run(s, inp, 2)
    T.check(not out.ext_air, "engines running: no EXT AIR")
end

-- (2026-11-04; APU-10) the APU's air in flight (FCOM p.895): one pack up to
-- 15,000 ft, none above it; all three packs on the ground
do
    local s, inp = apu_air()
    inp.pack_flow = {1.0, 1.0, 1.0}
    local out = run(s, inp, 10)
    T.near(out.apu_flow, 3.0, 1e-6, "on the ground: the APU gives the three packs")
    inp.air, inp.altitude = true, 10000
    out = run(s, inp, 2)
    T.near(out.apu_flow, 1.0, 1e-6, "in flight at 10,000 ft: one pack's air")
    T.check(out.duct[2] < 20, ("three packs on it in flight: the duct falls (%.0f psi)"):format(out.duct[2]))
    inp.pack_flow = {0, 1.0, 0}
    out = run(s, inp, 5)
    T.check(out.duct[2] > 25, ("one pack in flight: the duct holds (%.0f psi)"):format(out.duct[2]))
    inp.altitude = 17000
    out = run(s, inp, 5)
    T.equal(out.apu_flow, 0, "in flight above 15,000 ft: no APU air")
    T.check(out.duct[2] < 1, ("above 15,000 ft: the duct empty (%.1f psi)"):format(out.duct[2]))
end

T.done()
