-- Run from the repository root with LuaJIT: luajit tests/autopilot/at_rev_arm_glue_test.lua
-- (2026-12-16) the A/T armed after the reversers, in the autopilot module as
-- XTLua runs it (tests/lib/xtlua.lua): the glue gives the A/T model the
-- reverse thrust levers (laminar/B747/engine/throttle_reversor, any of the
-- four at reverse idle or more) and X-Plane's clock. Ten seconds after the
-- levers are down a TO/GA push engages THR REF (FCOM p.671 (4.20.13)'s note);
-- not while they are up nor in those ten seconds. The model's own cases:
-- at_model_test.lua.
local T = dofile("tests/lib/check.lua")("at_rev_arm_glue")
local xtlua = dofile("tests/lib/xtlua.lua")

local AP = "plugins/xtlua_keysystems/scripts/B747.70.xt.autopilot/B747.70.xt.autopilot.lua"
local CMD = "laminar/B747/autopilot/button_switch/"
local AT_ACTIVE, CAUTION = "laminar/B747/engines/autothrottle_active", "laminar/B747/CAS/caution_status"
local FMA = "laminar/B747/autopilot/FMA/autothrottle_mode"
local ARMED = "laminar/B747/autothrottle/armed"
local LEVER = "laminar/B747/engine/throttle_reversor"
local SLEEVE = "sim/flightmodel2/engines/thrust_reverser_deploy_ratio"
local PUSHES = "laminar/B747/autopilot/toga_pushes"

local rt = xtlua.new()
rt:load(AP)
rt:set("laminar/B747/simconfig", '{"PLANE":{"engines":"PW4056"}}')
rt:set("laminar/B747/newsimconfig", 1)
rt:set("xtlua/fms", "[]")
-- a landing: in the air at 50 ft, then on the ground at 80 kt, flaps 30,
-- the FMC's limit GA (the landing's roll over 30 kt:
-- B747.68.thrlim_model.lua); the FCCs and the A/T's servo powered, the FMCs
-- working (at_flight_start_test.lua's setup). The airspeed the glue's
-- (laminar/B747/gauges/indicators/airspeed_kts_pilot)
local GND, RA = "laminar/B747/gear/air_ground/pri_gnd", "sim/cockpit2/gauges/indicators/radio_altimeter_height_ft_pilot"
local CAS = "laminar/B747/gauges/indicators/airspeed_kts_pilot"
rt:set("sim/flightmodel/failures/onground_any", 0)
rt:set(GND, 0)
rt:set(RA, 50)
for i = 1, 3 do rt:set("laminar/B747/hydraulics/pressure_" .. i, 3000) end
for i = 0, 3 do
    rt:set("laminar/B747/electrical/bus/ac", i, 1)
    rt:set("laminar/B747/electrical/bus/dc", i, 1)
end
rt:set("laminar/B747/electrical/bus/bat_main", 1)
rt:set("laminar/B747/electrical/bus/xfr_fo", 1)
for i = 0, 2 do
    rt:set("laminar/B747/irs/att_valid", i, 1)
    rt:set("laminar/B747/airdata/valid", i, 1)
    rt:set("laminar/B747/irs/hdg_valid", i, 1)
    rt:set("laminar/B747/irs/nav_valid", i, 1)
end
rt:set("laminar/B747/fms/fmc_ok", 0, 1)
rt:set("laminar/B747/fms/fmc_ok", 1, 1)
rt:set(CAS, 140)
rt:set("sim/cockpit2/controls/flap_ratio", 1.0)
rt:set("laminar/B747/engines/ref_thr_limit_mode", "GA")
rt:set("laminar/B747/engines/autothrottle_fail", 0)
rt:set(ARMED, 1)
rt:callout("flight_start")
local function frames(n) for _ = 1, n or 3 do rt:frame(0.1) end end
frames(10)
-- the touchdown (the model's from_air: no takeoff's 50 kt rule after it)
rt:set("sim/flightmodel/failures/onground_any", 1)
rt:set(GND, 1)
rt:set(RA, 0)
rt:set(CAS, 80)
frames(10)
local pushes = 0
local function toga()
    pushes = pushes + 1
    rt:set(PUSHES, pushes)
    frames()
end
local function levers(v, which)
    for e = 0, 3 do
        if which == nil or which == e then
            rt:set(LEVER, e, v)
            rt:set(SLEEVE, e, v < -0.005 and 1 or 0)
        end
    end
end
T.equal(rt:get(AT_ACTIVE), 0, "the landing's roll: the A/T not engaged (the reversers disconnected it)")

-- the reverse levers up: TO/GA does nothing
levers(-1)
frames(10)
toga()
T.equal(rt:get(AT_ACTIVE), 0, "the reverse levers up: a TO/GA push leaves the A/T off")
T.equal(rt:get(FMA), 0, "and its FMA blank")

-- down: nothing in the first ten seconds
levers(0)
frames(40)
toga()
T.equal(rt:get(AT_ACTIVE), 0, "4 s after the levers are down: still not armed (FCOM p.671's ten seconds)")
T.equal(rt:get(FMA), 0, "FMA blank")

-- then armed: THR REF
frames(65)
toga()
T.equal(rt:get(AT_ACTIVE), 1, "11 s after: a TO/GA push engages the A/T (FCOM p.671)")
T.equal(rt:get(FMA), 5, "in THR REF (5)")
T.equal(rt:get(CAUTION, 5), 0, "no AUTOTHROT DISC")
frames(20)
T.equal(rt:get(FMA), 5, "THR REF kept at 80 kt (no takeoff HOLD at 65 kt)")
rt:command(CMD .. "autothrottle_disco_L")
frames()
T.equal(rt:get(AT_ACTIVE), 0, "a disconnect push: off")
T.equal(rt:get(CAUTION, 5), 1, "with AUTOTHROT DISC")
rt:command(CMD .. "autothrottle_disco_R")
frames()
T.equal(rt:get(CAUTION, 5), 0, "a second push clears it")

-- one lever at reverse idle (-0.01) is up as well, and down again it counts
-- anew from then
levers(-0.01, 3)
frames(5)
toga()
T.equal(rt:get(AT_ACTIVE), 0, "engine 4's lever at reverse idle: a TO/GA push does nothing")
levers(0, 3)
frames(95)
toga()
T.equal(rt:get(AT_ACTIVE), 0, "9.5 s after it is down: still nothing")
frames(10)
toga()
T.equal(rt:get(FMA), 5, "past ten seconds: THR REF")

-- the flaps UP end it
rt:command(CMD .. "autothrottle_disco_L")
frames()
rt:set("sim/cockpit2/controls/flap_ratio", 0)
frames()
toga()
T.equal(rt:get(AT_ACTIVE), 0, "flaps UP: armed no more, a TO/GA push does nothing")
T.done()
