-- Run from the repository root with LuaJIT: luajit tests/displays/stick_shaker_fail_test.lua
-- (N19-FAIL-01, 2026-12-04) The failure window's STICK SHAKER L and R
-- (laminar/B747/warning/fail/stick_shaker[0], [1]: the column shakers'
-- motors) in the flight instruments module as XTLua runs it
-- (tests/lib/xtlua.lua), set up as speedtape_module_test.lua: each column
-- has its own shaker and each stall warning computer drives both (ATA27
-- p.694, p.701), so with one failed the other still shakes (the sound's
-- flag laminar/B747/warning/stick_shaker stays on: one sound for the flight
-- deck); with both failed no shaker. The stall warning computers' own
-- warning (X-Plane's stall warning) stays.
local T = dofile("tests/lib/check.lua")("stick_shaker_fail")
local xtlua = dofile("tests/lib/xtlua.lua")
local MS = dofile("plugins/xtlua_keysystems/scripts/B747.60.xt.fltInst/B747.60.minspeed_model.lua")

local rt = xtlua.new()
rt:load("plugins/xtlua_keysystems/scripts/B747.60.xt.fltInst/B747.60.xt.fltInst.lua")
local function frames(seconds)
    for _ = 1, math.floor(seconds * 30 + 0.5) do rt:frame(1 / 30) end
end
local BUS = "laminar/B747/electrical/bus/"
for _, b in ipairs({"stby_apu", "stby_main", "xfr_capt", "xfr_fo", "any_ac"}) do rt:set(BUS .. b, 1) end
rt:set("sim/flightmodel/weight/m_total", 300000)
rt:set("laminar/B747/fms/vref30", 157)
rt:set("laminar/B747/fms/vref25", 164)
rt:set("sim/flightmodel/forces/g_nrml", 1)
rt:set("laminar/B747/airdata/valid_capt", 1)
rt:set("sim/cockpit2/controls/flap_ratio", 4 / 6)
rt:set("laminar/B747/gear/air_ground/pri_air", 0)
rt:callout("flight_start")
frames(6)
local D10 = MS.delta(10000)
rt:set("laminar/B747/gear/air_ground/pri_air", 1)
rt:set("sim/cockpit2/gauges/indicators/radio_altimeter_height_ft_pilot", 1000)
rt:set("sim/flightmodel2/position/pressure_altitude", 10000)
rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 10000)
rt:set("laminar/B747/flt_ctrls/fcu/flap_pos", 20)
rt:set("laminar/B747/airdata/mach_capt", MS.cas_to_mach(200, D10))
rt:set("laminar/B747/gauges/indicators/airspeed_kts_pilot", 200)
frames(3)
local vs = rt:get("laminar/B747/airspeed/Vs")
T.check(vs > 100 and vs < 200, "the shaker speed at flaps 20 (" .. vs .. ")")

local SHAKER, XP = "laminar/B747/warning/stick_shaker", "sim/flightmodel/failures/stallwarning"
local FAIL = "laminar/B747/warning/fail/stick_shaker"
local function slow(on)
    local kt = on and vs - 3 or 200
    rt:set("laminar/B747/airdata/mach_capt", MS.cas_to_mach(kt, D10))
    rt:set("laminar/B747/gauges/indicators/airspeed_kts_pilot", kt)
    frames(1)
end
slow(true)
T.equal(rt:get(SHAKER), 1, "3 kt below the band: the shaker")
-- the captain's failed: the first officer's still shakes (and is heard)
rt:set(FAIL, 0, 1)
frames(0.2)
T.equal(rt:get(SHAKER), 1, "STICK SHAKER L failed: the F/O's shakes still (ATA27 p.694)")
T.equal(rt:get(XP), 1, "the stall warning computers' warning goes on")
rt:set(FAIL, 0, 0)
rt:set(FAIL, 1, 1)
frames(0.2)
T.equal(rt:get(SHAKER), 1, "STICK SHAKER R failed: the captain's shakes still")
-- both failed: no shaker; the computers' warning stays
rt:set(FAIL, 0, 1)
frames(0.2)
T.equal(rt:get(SHAKER), 0, "both failed: no shaker")
T.equal(rt:get(XP), 1, "X-Plane's stall warning (the computers') still on")
-- faster: nothing; repaired and slow again: the shaker
slow(false)
T.equal(rt:get(SHAKER) + rt:get(XP), 0, "200 kt: nothing")
rt:set(FAIL, 0, 0)
rt:set(FAIL, 1, 0)
slow(true)
T.equal(rt:get(SHAKER), 1, "repaired: the shaker again")

T.done()
