-- Run from the repository root with LuaJIT: luajit tests/nav/gpws_ta_module_test.lua
-- (2026-12-15, GAP NAV-62) the GPWS glue's look-ahead terrain and terrain
-- clearance floor (B747.34.xt.gpws.lua; notes/ATA-34.md §31) in the
-- navigation sensors module as XTLua runs it (tests/lib/xtlua.lua): the
-- runways from the test navigation data (tests/fms/data/navdb), the FMS
-- bridge's terrain profile (laminar/B747/gpws/ta/profile, geom: written
-- here as gpws_ta.c would) in; TERRAIN on the NDs (gpws/pws, pws_text),
-- the floors for the bridge (gpws/ta/floor), the voices and lights, TERR
-- selected on both NDs (FCOM p.1585) out. The models: gpws_ta_model_test.lua,
-- gpws_rwy_test.lua; the bridge's part: tests/static/bridge_gpws_ta_test.lua.
B747_GPWS_RWY_FOLDER = "tests/fms/data/navdb/"
local T = dofile("tests/lib/check.lua")("gpws_ta_module")
local xtlua = dofile("tests/lib/xtlua.lua")

local rt = xtlua.new()
rt:load("plugins/xtlua/scripts/B747.34.xt.nav/B747.34.xt.nav.lua")
local I = "sim/cockpit2/gauges/indicators/"
local P = "sim/flightmodel/position/"
local GP, TA = "laminar/B747/gpws/", "laminar/B747/gpws/ta/"
local function ra(ft)
    rt:set(I .. "radio_altimeter_height_ft_pilot", ft + 3.3)
    rt:set(I .. "radio_altimeter_height_ft_copilot", ft + 3.3)
end
for i = 0, 3 do
    rt:set("laminar/B747/electrical/bus/ac", i, 1)
    rt:set("laminar/B747/electrical/bus/dc", i, 1)
end
for _, b in ipairs({"stby_main", "xfr_capt", "xfr_fo", "hot_bat_apu", "gnd_svc"}) do
    rt:set("laminar/B747/electrical/bus/" .. b, 1)
end
for _, s in ipairs({"pilot", "copilot", "stby"}) do rt:set("sim/cockpit2/gauges/actuators/barometer_setting_in_hg_" .. s, 29.92) end
for _, s in ipairs({"pilot", "copilot", "stby"}) do
    rt:set(I .. "airspeed_kts_" .. s, 160)
    rt:set(I .. "altitude_ft_" .. s, 6000)
end
rt:set(P .. "indicated_airspeed", 160)
rt:set("laminar/B747/flt_inst/air_data_src/fo/sel_dial_pos", 1)
rt:set("laminar/B747/flt_inst/irs_src/fo/sel_dial_pos", 2)
rt:set("laminar/B747/flt_inst/eiu_src/capt/sel_dial_pos", 1)
rt:set("laminar/B747/flt_inst/eiu_src/fo/sel_dial_pos", 2)
rt:set("laminar/B747/gear/air_ground/pri_air", 1)
-- the landing configuration: no mode 4 below 1,000 ft
rt:set("sim/cockpit2/controls/gear_handle_down", 1)
for i = 0, 3 do rt:set("laminar/B747/flt_ctrls/fcu/te_deg", i, 30) end
-- 34 NM east of ZZAA (35N 140E), westbound at 300 kt, 6,000 ft
local lat, lon = 35.0, 140.7
rt:set(P .. "latitude", lat)
rt:set(P .. "longitude", lon)
rt:set(P .. "hpath", 270)
rt:set(P .. "groundspeed", 300 / 1.943844)
rt:set(P .. "elevation", 6000 / 3.28084)
ra(2600)
for i = 0, 2 do rt:set("laminar/B747/flt_mgmt/iru/mode_sel_dial_pos", i, 2) end
rt:callout("flight_start")
rt:command("laminar/B747/irs/align_now")

-- the bridge: a profile every 0.5 s of the terrain given (ft MSL)
local terrain, count, bridge_on = {}, 0, true
for k = 1, 40 do terrain[k] = 3000 end
local function bridge()
    count = count + 1
    for k = 1, 40 do rt:set(TA .. "profile", k - 1, terrain[k]) end
    local g = {count, 0.25, 40, lat, lon, 270, 0, 300}
    for k = 1, 8 do rt:set(TA .. "geom", k - 1, g[k]) end
end
local function fly(seconds, step)
    for i = 1, math.floor(seconds * 30 + 0.5) do
        if bridge_on and i % 15 == 1 then bridge() end
        if step then step() end
        rt:frame(1 / 30)
    end
end
local function hill(ft, k1, k2) for k = k1, k2 do terrain[k] = ft end end

fly(4)
T.equal(rt:get("laminar/B747/irs/nav_valid", 0), 1, "the IRUs at NAV (quick start)")
T.equal(rt:get(GP .. "terr_status"), 0, "the look-ahead terrain working (no TERR POS)")
T.equal(rt:get(TA .. "floor", 80), 0, "terrain 3,000 ft below: no alert")
T.equal(rt:get(TA .. "floor", 0), 1e6, "no floors")
T.equal(rt:get(GP .. "pws"), 0, "nothing on the NDs")

-- the caution: 600 ft below 2.25-3 NM ahead
hill(5400, 10, 12)
fly(1)
T.equal(rt:get(TA .. "floor", 80), 1, "the caution (FCOM p.1573)")
T.equal(rt:get(GP .. "pws"), 1, "amber on the NDs")
T.equal(rt:get(GP .. "pws_text"), "TERRAIN", "TERRAIN")
T.equal(rt:get(GP .. "gnd_prox_light"), 1, "the GND PROX light")
T.equal(rt:get(GP .. "voice"), 0, "no voice (no CAUTION TERRAIN recording)")
T.near(rt:get(TA .. "floor", 0), 5300, 1, "the caution's floor for the bridge: 700 ft below the path")
T.equal(rt:get(TA .. "floor", 40), 1e6, "no warning floors")
local named = rt:get(TA .. "floor", 81)
T.check(named >= count - 1 and named <= count and rt:get(TA .. "floor", 82) == 0,
    "the caution's floors name the profile read (" .. named .. ", " .. count .. " made), the warning's none")
T.equal(rt:get("laminar/B747/nd/data/capt/terr"), 1, "TERR selected on the Captain's ND (FCOM p.1585)")
T.equal(rt:get("laminar/B747/nd/data/fo/terr"), 1, "and the F/O's")
T.check(rt:get("sim/cockpit2/EFIS/EFIS_weather_on") == 0 and rt:get("sim/cockpit2/EFIS/EFIS_weather_on_copilot") == 0,
    "no weather radar on them")

-- the warning: above the path 1-1.5 NM ahead
hill(6100, 5, 6)
fly(1)
T.equal(rt:get(TA .. "floor", 80), 2, "the warning")
T.equal(rt:get(GP .. "pws"), 2, "red TERRAIN on the NDs")
T.check(rt:get(GP .. "pull_up") == 1 and rt:get(GP .. "warning") == 1, "PULL UP, the master WARNING")
T.equal(rt:get(GP .. "voice"), 3, "TERRAIN, TERRAIN")
T.near(rt:get(TA .. "floor", 44), 6000, 1, "the warning's floor at bin 5: the path")
named = rt:get(TA .. "floor", 82)
T.check(named >= count - 1 and named <= count and rt:get(TA .. "floor", 81) == named,
    "the warning's floors name the profile read too (" .. named .. ")")
fly(3)
T.equal(rt:get(GP .. "voice"), 2, "then PULL UP")

-- the bridge's profile no longer coming: none after 2 s and the hold
bridge_on = false
fly(5)
T.equal(rt:get(TA .. "floor", 80), 0, "no current profile: no alert")
T.equal(rt:get(GP .. "pws"), 0, "nothing on the NDs")
T.equal(rt:get(GP .. "pws_text"), "WINDSHEAR", "the PWS's text back")
T.equal(rt:get(TA .. "floor", 44), 1e6, "the floors cleared")
T.check(rt:get(TA .. "floor", 81) == 0 and rt:get(TA .. "floor", 82) == 0, "no profiles named")
T.equal(rt:get(GP .. "pull_up"), 0, "no PULL UP")

-- the TCF: 34 NM from the nearest airport, down through 700 ft of radio
-- altitude at 1,200 fpm in the landing configuration (ATA34_2 p.197-198)
local h = 900
ra(h)
fly(2)
T.equal(rt:get(GP .. "voice"), 0, "900 ft: none")
local heard = false
fly(12, function()
    if h > 650 then h = h - 20 / 30 end
    ra(h)
    if rt:get(GP .. "voice") == 7 then heard = true end
end)
T.check(heard, "TOO LOW TERRAIN through 700 ft far from a runway")
T.equal(rt:get(GP .. "gnd_prox_light"), 1, "the GND PROX light")
-- 660 ft over the sea there with the bridge's profile: the RTC from the
-- nearest airport's elevation (ZZAA, 100 ft, 34 NM: Honeywell p.29), so no
-- look-ahead caution beside the TCF (700 ft with none known)
rt:set(P .. "elevation", 660 / 3.28084)
for k = 1, 40 do terrain[k] = 0 end
bridge_on = true
fly(3)
T.equal(rt:get(TA .. "floor", 80), 0, "660 ft over the sea, ZZAA (100 ft) the nearest airport: no look-ahead caution")
T.equal(rt:get(GP .. "pws"), 0, "nothing on the NDs (the TCF has no ND message)")
T.equal(rt:get(GP .. "gnd_prox_light"), 1, "the TCF's light still")
rt:set(P .. "elevation", 6000 / 3.28084)
-- on final to ZZAA's 34L, 5 NM out at 1,400 ft (floor about 440 ft)
lat, lon = 34.9097, 140.0445
rt:set(P .. "latitude", lat)
rt:set(P .. "longitude", lon)
rt:set(P .. "hpath", 337)
h = 1400
ra(h)
fly(1)
heard = false
fly(10, function()
    h = h - 12 / 30
    ra(h)
    if rt:get(GP .. "voice") == 7 then heard = true end
end)
T.check(not heard and rt:get(GP .. "gnd_prox_light") == 0, "on final 5 NM from ZZAA at 1,400 ft: none")
T.done()
