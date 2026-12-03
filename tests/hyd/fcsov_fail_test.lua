-- Run from the repository root with LuaJIT: luajit tests/hyd/fcsov_fail_test.lua
-- (N19-FAIL-01, 2026-12-04) The failure window's FLT CONTROL VALVE WING n
-- and TAIL n CLOSED (laminar/B747/flt_ctrls/fail/fcsov_wing, fcsov_tail,
-- [0..3] systems 1-4) in the hydraulics module as XTLua runs it
-- (tests/lib/xtlua.lua): the valve closed at once whatever its switch
-- (estimate: the fault's speed), so its surfaces lose that system (the
-- pressure gates of B747.19.xt.hydraulics_override.lua, as SHUT OFF: ATA27
-- p.10-14), VALVE CLOSED (the lighting module reads the same valve) and
-- >FLT CONT VLVS (FCOM p.940, p.957); repaired, the valve's motor takes it
-- back to its switch's position in 2 s with the DC bus (estimate, as the
-- switch's), and stays closed without it. MMEL p.138 (27-23-2): the valves
-- may be inoperative only open, so a valve closed is a failure to fly with.
local T = dofile("tests/lib/check.lua")("fcsov_fail")
local xtlua = dofile("tests/lib/xtlua.lua")

local rt = xtlua.new()
rt:load("plugins/xtlua_keysystems/scripts/B747.19.xt.hydraulicsmodel/B747.19.xt.hydraulicsmodel.lua")
rt:load("plugins/xtlua_keysystems/scripts/B747.20.xt.hydraulics/B747.20.xt.hydraulics.lua")
rt:set("sim/operation/prefs/startup_running", 0)
rt:callout("flight_start")
local function frames(seconds)
    for _ = 1, math.floor(seconds * 30 + 0.5) do rt:frame(1 / 30) end
end
local HYD = "laminar/B747/hydraulics/"
local ADVISORY = "laminar/B747/CAS/advisory_status"
local HP = "laminar/B747/flt_ctrls/hyd_power/"
local FAIL_W, FAIL_T = "laminar/B747/flt_ctrls/fail/fcsov_wing", "laminar/B747/flt_ctrls/fail/fcsov_tail"
frames(0.5)
for i = 0, 3 do
    rt:set("laminar/B747/electrical/bus/dc", i, 1)
    rt:set("laminar/B747/electrical/bus/ac", i, 1)
end
-- system 3's demand pump AUTO (electric): pressure for the yaw damper's check
rt:set(HYD .. "dmd_pump/sel_dial_pos", 2, 1)
frames(5)
T.check(rt:get(HYD .. "pressure_3") > 2900, "system 3 pressurized")
local hyd_ns = rt.modules[1].ns
T.equal(rt:get(ADVISORY, 143), 0, "all valves open: no >FLT CONT VLVS")
T.equal(hyd_ns.B747_fcsov_yaw_damper_hyd(3), true, "the upper yaw damper: system 3 through tail valve 3")

-- WING 2 closed: at once, its switch still NORM
rt:set(FAIL_W, 1, 1)
frames(0.1)
T.equal(rt:get(HP .. "wing_valve_shut", 1), 1, "WING 2 failed closed: the valve closed")
T.equal(rt:get(HP .. "wing_shut", 1), 0, "its switch still NORM")
T.equal(rt:get(ADVISORY, 143), 1, ">FLT CONT VLVS (FCOM p.957)")
T.equal(rt:get(HP .. "wing_valve_shut", 0) + rt:get(HP .. "tail_valve_shut", 1), 0, "the others open")
-- the switch cycled: the valve stays closed
rt:command(HP .. "wing_2")
frames(3)
rt:command(HP .. "wing_2")
frames(3)
T.equal(rt:get(HP .. "wing_valve_shut", 1), 1, "the switch cycled: still closed")
-- repaired: open again in 2 s
rt:set(FAIL_W, 1, 0)
frames(1)
T.near(rt:get(HP .. "wing_valve_shut", 1), 0.5, 0.05, "repaired: halfway after 1 s (the motor, 2 s)")
frames(1.5)
T.equal(rt:get(HP .. "wing_valve_shut", 1), 0, "open after 2 s")
T.equal(rt:get(ADVISORY, 143), 0, "no >FLT CONT VLVS")

-- TAIL 3 closed: the upper yaw damper loses system 3 (and the tail's
-- surfaces of system 3)
rt:set(FAIL_T, 2, 1)
frames(0.1)
T.equal(rt:get(HP .. "tail_valve_shut", 2), 1, "TAIL 3 failed closed")
T.equal(hyd_ns.B747_fcsov_yaw_damper_hyd(3), false, "no hydraulics for the upper yaw damper")
-- repaired without its DC bus (system 3's: estimate): stays closed until it comes
rt:set("laminar/B747/electrical/bus/dc", 2, 0)
rt:set(FAIL_T, 2, 0)
frames(3)
T.equal(rt:get(HP .. "tail_valve_shut", 2), 1, "repaired, DC bus 3 off: still closed (the motor's power)")
rt:set("laminar/B747/electrical/bus/dc", 2, 1)
frames(2.5)
T.equal(rt:get(HP .. "tail_valve_shut", 2), 0, "DC bus 3 back: open")
T.equal(hyd_ns.B747_fcsov_yaw_damper_hyd(3), true, "the upper yaw damper has system 3 again")
T.equal(rt:get(ADVISORY, 143), 0, "no >FLT CONT VLVS")

-- a new flight: all open
rt:set(FAIL_T, 0, 1)
frames(0.1)
rt:set(FAIL_T, 0, 0)
rt:callout("flight_start")
frames(0.1)
T.equal(rt:get(HP .. "tail_valve_shut", 0), 0, "a new flight: open")

T.done()
