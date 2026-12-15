-- Run from the repository root with LuaJIT: luajit tests/nav/stby_module_test.lua
-- (2026-12-15, the user's 「3 つ目に進む」: GAP NAV-14) the standby
-- instruments (B747.34.xt.stby.lua; notes/ATA-34.md §27) in the navigation
-- sensors module (B747.34.xt.nav) as XTLua runs it (tests/lib/xtlua.lua):
-- the main battery bus, the gyro's failure, the cage command, X-Plane's
-- attitude, position, ground speed, engines, clock, pause and standby baro
-- setting in; laminar/B747/flt_inst/stby/* out. The model is tested in
-- stby_model_test.lua; this checks the wiring.
local T = dofile("tests/lib/check.lua")("stby_module")
local xtlua = dofile("tests/lib/xtlua.lua")

local SB = "laminar/B747/flt_inst/stby/"
local FM = "sim/flightmodel/position/"
-- the free gyro's apparent drift standing at 35.7 N, heading 100: the
-- earth's rate about the north axis (B747.34.stby_model.lua), degrees a
-- second in pitch and in roll
local D2R = math.pi / 180
local DRIFT = 360 / 86164.1 * math.cos(35.7 * D2R)
local DRIFT_P, DRIFT_R = DRIFT * math.sin(100 * D2R), -DRIFT * math.cos(100 * D2R)
local function start(running, bus)
    local rt = xtlua.new()
    rt:load("plugins/xtlua/scripts/B747.34.xt.nav/B747.34.xt.nav.lua")
    rt:set("laminar/B747/electrical/bus/bat_main", bus)
    rt:set("sim/flightmodel/engine/ENGN_running", 0, running and 1 or 0)
    rt:set(FM .. "true_theta", 2)
    rt:set(FM .. "true_phi", 5)
    rt:set(FM .. "true_psi", 100)
    rt:set(FM .. "hpath", 100)
    rt:set(FM .. "latitude", 35.7)
    rt:set(FM .. "groundspeed", 0)
    rt:set("sim/cockpit2/gauges/actuators/barometer_setting_in_hg_stby", 29.92)
    rt:callout("flight_start")
    return rt
end
local function frames(rt, seconds)
    for _ = 1, math.floor(seconds * 30 + 0.5) do rt:frame(1 / 30) end
end

-- a flight started running: the sphere shows X-Plane's attitude
local rt = start(true, 1)
frames(rt, 1)
T.near(rt:get(SB .. "att_pitch_deg"), 2, 0.001, "running: the sphere's pitch")
T.near(rt:get(SB .. "att_roll_deg"), 5, 0.001, "running: the sphere's roll")
T.equal(rt:get(SB .. "att_flag"), 0, "running, the main battery bus: no GYRO flag")
T.equal(rt:get(SB .. "att_rotor"), 1, "running: the rotor at speed")
T.equal(rt:get(SB .. "baro_hpa"), 1013, "29.92 inHg: 1013 hPa")
rt:set("sim/cockpit2/gauges/actuators/barometer_setting_in_hg_stby", 30.12)
frames(rt, 0.1)
T.equal(rt:get(SB .. "baro_hpa"), 1020, "30.12 inHg: 1020 hPa")
rt:set(FM .. "true_phi", -25)
frames(rt, 0.1)
T.near(rt:get(SB .. "att_roll_deg"), -25, 0.001, "a bank left: the sphere follows")

-- the failure: GYRO flag, the rotor running down (not while paused)
rt:set(SB .. "fail/att", 1)
frames(rt, 0.1)
T.equal(rt:get(SB .. "att_flag"), 1, "the gyro failed: GYRO flag")
rt:set("sim/time/paused", 1)
frames(rt, 54)
T.near(rt:get(SB .. "att_rotor"), 1, 0.001, "paused 54 s: the rotor as it was")
rt:set("sim/time/paused", 0)
frames(rt, 54)
T.near(rt:get(SB .. "att_rotor"), 0.9, 0.002, "54 s without power: the rotor at 0.9")
rt:set(SB .. "fail/att", 0)
frames(rt, 0.1)
T.equal(rt:get(SB .. "att_flag"), 0, "the failure cleared: no flag")
-- the main battery bus lost: GYRO flag
rt:set("laminar/B747/electrical/bus/bat_main", 0)
frames(rt, 0.1)
T.equal(rt:get(SB .. "att_flag"), 1, "the main battery bus lost: GYRO flag")
rt:set("laminar/B747/electrical/bus/bat_main", 1)
frames(rt, 0.1)

-- the cage command held 3 s: nothing before 30 s of spin; after, the sphere
-- to 0 and 0 in its case; then it erects toward the attitude at 3 degrees a
-- minute
rt:command(SB .. "att_cage", 3)
T.near(rt:get(SB .. "att_roll_deg"), -25, 0.2, "caged 3 s after power came back: nothing")
frames(rt, 30)
rt:command(SB .. "att_cage", 3)
T.near(rt:get(SB .. "att_pitch_deg"), 0, 0.001, "caged: pitch 0 in the case")
T.near(rt:get(SB .. "att_roll_deg"), 0, 0.001, "caged: roll 0 in the case")
frames(rt, 20)
T.near(rt:get(SB .. "att_pitch_deg"), 1 + 20 * DRIFT_P, 0.002, "20 s after the cage: 1 degree erected in pitch (and the drift)")
T.near(rt:get(SB .. "att_roll_deg"), -1 + 20 * DRIFT_R, 0.002, "20 s after the cage: 1 degree erected in roll (and the drift)")

-- cold and dark: the sphere at rest, level in its case, GYRO flag
rt = start(false, 0)
frames(rt, 1)
T.near(rt:get(SB .. "att_pitch_deg"), 0, 1e-6, "cold and dark: the sphere level (pitch)")
T.near(rt:get(SB .. "att_roll_deg"), 0, 1e-6, "cold and dark: the sphere level (roll)")
T.equal(rt:get(SB .. "att_flag"), 1, "cold and dark: GYRO flag")
T.equal(rt:get(SB .. "att_rotor"), 0, "cold and dark: the rotor stopped")
rt:set("laminar/B747/electrical/bus/bat_main", 1)
frames(rt, 20)
T.equal(rt:get(SB .. "att_flag"), 0, "power: no flag")
T.near(rt:get(SB .. "att_pitch_deg"), 1 + 20 * DRIFT_P, 0.002, "20 s of power: 1 degree erected in pitch (and the drift)")
T.near(rt:get(SB .. "att_rotor"), 20 / 60, 0.01, "20 s of power: the rotor spinning up")

T.done()
