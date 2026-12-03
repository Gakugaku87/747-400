-- Run from the repository root with LuaJIT: luajit tests/gear/pedal_steering_fail_test.lua
-- (N19-FAIL-01, 2026-12-04) The failure window's RUDDER PEDAL STEERING
-- (INOPERATIVE) (laminar/B747/gear/fail/pedal_steering_inop): neither
-- interconnect actuator engages the pedal steering mechanism (ATA29_32
-- p.578, p.580: either one engages it), so the pedals do not steer the nose
-- wheels and the tillers still do (MMEL p.194 (32-51-1)); STATUS PEDAL
-- STEERING (p.600). The one actuator's failure (fail/pedal_steering) keeps
-- the pedals' 7 degrees. The pedals as the tiller (not the aircraft) keep
-- the tiller's share only (estimate). The model, then the gear module as
-- XTLua runs it (tests/lib/xtlua.lua), set up as steering_module_test.lua.
local T = dofile("tests/lib/check.lua")("pedal_steering_fail")
local xtlua = dofile("tests/lib/xtlua.lua")
local M = dofile("plugins/xtlua/scripts/B747.10.xt.gear/B747.10.steering_model.lua")

local DT = 0.05
local function run_m(s, inp, seconds)
    local out
    for _ = 1, math.max(1, math.floor(seconds / DT + 0.5)) do out = M.update(s, inp, DT) end
    return out
end

-- the model
local s, inp = M.new(), M.inputs()
inp.pedal = 1
local out = run_m(s, inp, 1)
T.near(out.nose, 7, 1e-9, "full pedal: 7 degrees")
inp.fail_pedal = true
out = run_m(s, inp, 1)
T.near(out.nose, 7, 1e-9, "one interconnect actuator failed: still 7 (p.580: the other engages it)")
T.check(out.pedal_steering, "PEDAL STEERING (p.600)")
inp.fail_pedal, inp.fail_pedal_inop = false, true
out = run_m(s, inp, 1)
T.near(out.nose, 0, 1e-9, "the pedal steering inoperative: full pedal, the nose wheels straight")
T.check(out.pedal_steering, "PEDAL STEERING (p.600: the actuators failing to engage it)")
inp.tiller = 0.5
out = run_m(s, inp, 3)
T.near(out.nose, 35, 1e-9, "the tiller steers (MMEL p.194)")
inp.tiller = 0
-- the pedals as the tiller (not the aircraft): the tiller's share only,
-- full at a stop, none from 30 kt
inp.pedal_tiller = true
out = run_m(s, inp, 3)
T.near(out.nose, 70, 1e-9, "pedals as the tiller, stopped: 70")
inp.iru_kt = 20
out = run_m(s, inp, 3)
T.near(out.nose, 35, 1e-9, "20 kt: half the tiller's 70 (without the failure: 7 + 63 / 2)")
inp.iru_kt = 30
out = run_m(s, inp, 3)
T.near(out.nose, 0, 1e-9, "30 kt: none")
inp.fail_pedal_inop = false
out = run_m(s, inp, 1)
T.near(out.nose, 7, 1e-9, "repaired: the pedals' 7 again")
T.check(not out.pedal_steering, "no PEDAL STEERING")

-- the gear module
local CMD = "sim/flightmodel2/gear/tire_steer_command_deg"
local PEDAL, PT = "laminar/B747/flt_ctrls/rudder_input", "laminar/B747/gear/steering/pedal_tiller"
local FAIL = "laminar/B747/gear/fail/pedal_steering_inop"
local rt = xtlua.new()
rt:load("plugins/xtlua/scripts/B747.10.xt.gear/B747.10.xt.gear.lua")
rt:set("laminar/B747/hydraulics/pressure_1", 3000)
rt:set("laminar/B747/hydraulics/pressure_4", 3000)
for i = 0, 4 do
    rt:set("sim/flightmodel2/gear/on_ground", i, 1)
    rt:set("sim/flightmodel2/gear/deploy_ratio", i, 1)
end
for i = 1, 4 do rt:set("sim/flightmodel2/gear/eagle_claw_angle_deg", i, 0.9) end
rt:callout("aircraft_load")
rt:callout("flight_start")
local function run(seconds) for _ = 1, math.floor(seconds * 30 + 0.5) do rt:frame(1 / 30) end end
run(1)
rt:set(PT, 0)
rt:set(PEDAL, 1)
run(2)
T.near(rt:get(CMD, 0), 7, 1e-6, "module: full pedal 7 degrees")
rt:set(FAIL, 1)
run(2)
T.near(rt:get(CMD, 0), 0, 1e-6, "module: RUDDER PEDAL STEERING (INOPERATIVE): straight")
T.equal(rt:get("laminar/B747/CAS/status_status", 96), 1, "STATUS PEDAL STEERING")
rt:set("laminar/B747/gear/steering/tiller", -1)
run(5)
T.near(rt:get(CMD, 0), -70, 1e-6, "the tiller: -70")
rt:set("laminar/B747/gear/steering/tiller", 0)
rt:set(FAIL, 0)
run(5)
T.near(rt:get(CMD, 0), 7, 1e-6, "repaired: 7")
T.equal(rt:get("laminar/B747/CAS/status_status", 96), 0, "no STATUS PEDAL STEERING")

T.done()
