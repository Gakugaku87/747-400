-- Run from the repository root with LuaJIT: luajit tests/gear/gear_lever_lock_fail_test.lua
-- (N19-FAIL-01, 2026-12-04) The failure window's GEAR LEVER LOCK (STAYS
-- LOCKED) (laminar/B747/gear/fail/lever_lock) in the gear module as XTLua
-- runs it (tests/lib/xtlua.lua), set up as gear_act_module_test.lua: the
-- lever lock's solenoid stays latched, so in flight with the trucks tilted
-- and the body gear centred the lever stays locked at OFF (FCOM p.1512;
-- ATA29_32 p.224-225); the LOCK OVRD switch still releases it while held
-- (MMEL p.188 (32-31-1): the solenoid inoperative latched provided the
-- override works). The mock does not run the init script's lever handler:
-- the lock is checked on its dataref.
local T = dofile("tests/lib/check.lua")("gear_lever_lock_fail")
local xtlua = dofile("tests/lib/xtlua.lua")

local rt = xtlua.new()
rt:load("plugins/xtlua/scripts/B747.10.xt.gear/B747.10.xt.gear.lua")
local DEPLOY, ACF = "sim/flightmodel2/gear/deploy_ratio", "sim/aircraft/parts/acf_gear_deploy"
local LOCK, FAIL = "laminar/B747/gear/lever_lock", "laminar/B747/gear/fail/lever_lock"
for i = 0, 4 do
    rt:set(DEPLOY, i, 1)
    rt:set(ACF, i, 1)
    rt:set("sim/flightmodel2/gear/on_ground", i, 0)
end
for i, a in ipairs({8, 8, 58, 58}) do rt:set("sim/flightmodel2/gear/eagle_claw_angle_deg", i, a) end
rt:set("laminar/B747/hydraulics/pressure_1", 3000)
rt:set("laminar/B747/hydraulics/pressure_4", 3000)
rt:set("laminar/B747/hydraulics/spare_gpm", 0, 99)
rt:set("laminar/B747/hydraulics/spare_gpm", 3, 99)
for i = 0, 3 do
    rt:set("laminar/B747/electrical/bus/ac", i, 1)
    rt:set("laminar/B747/electrical/bus/dc", i, 1)
end
rt:set("laminar/B747/actuator/gear_handle", 0)
rt:callout("flight_start")
local function run(seconds)
    for _ = 1, math.floor(seconds * 30 + 0.5) do
        rt:frame(1 / 30)
        for i = 0, 4 do rt:set(DEPLOY, i, rt:get(ACF, i)) end
    end
end
run(4)
T.equal(rt:get(LOCK), 0, "in flight, trucks tilted, DC bus 2: the lever unlocked")

rt:set(FAIL, 1)
run(0.2)
T.equal(rt:get(LOCK), 1, "GEAR LEVER LOCK failed: locked (the lever stops at OFF: FCOM p.1512)")
local ns = rt.modules[1].ns
ns.B747_gear_lock_override_CMDhandler(0, 0)
run(0.2)
T.equal(rt:get(LOCK), 0, "LOCK OVRD held: released (MMEL p.188: the override works)")
ns.B747_gear_lock_override_CMDhandler(2, 0.2)
run(0.2)
T.equal(rt:get(LOCK), 1, "LOCK OVRD let go: locked again")

rt:set(FAIL, 0)
run(0.2)
T.equal(rt:get(LOCK), 0, "repaired: unlocked")

T.done()
