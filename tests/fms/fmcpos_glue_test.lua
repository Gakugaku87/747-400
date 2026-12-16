-- Run from the repository root with LuaJIT: luajit tests/fms/fmcpos_glue_test.lua
-- The FMC's position in the FMS module as XTLua runs it (tests/lib/
-- xtlua.lua; B747.68.fmcpos_model.lua's glue in B747.68.xt.fms.lua; the
-- comparison's candidate 13, notes/ATA-34-61-FMC.md §206; FCOM p.1240,
-- p.1367-1369, p.1435; FMSPG p.28, p.108): the IRUs' errors in, GPS
-- updating on the ground, GPS NAV INHIBIT (no radio updating on the
-- ground: the bias held), POS REF 2's FMC POS, PURGE and CONFIRM, the
-- TO/GA switch's update with POS SHIFT, DME-DME updating in the air with
-- VERIFY POSITION, an IRU rejected; laminar/B747/fms/pos_* out.
B747_NAVDB_FOLDER = "tests/fms/data/navdb/"
local T = dofile("tests/lib/check.lua")("fmcpos_glue")
local xtlua = dofile("tests/lib/xtlua.lua")

local types = {["xtlua/loadtoFMS"] = "string", ["sim/cockpit2/radios/indicators/nav1_nav_id"] = "string"}
for _, cdu in ipairs({"cdu1", "cdu2"}) do
    for n = 0, 15 do types["sim/cockpit2/radios/indicators/fms_" .. cdu .. "_text_line" .. n] = "string" end
end
local rt = xtlua.new{types = types}
local fms = rt:load("plugins/xtlua_keysystems/scripts/B747.68.xt.fms/B747.68.xt.fms.lua")
rt:set("laminar/B747/simconfig", '{"SIM":{"weight_display_units":"KGS","kgs_to_lbs":2.20462},'
    .. '"PLANE":{"thrust_ref":"EPR","engines":"PW4056","model":"747-400"},'
    .. '"FMC":{"INIT":{"active":"","op_program":"TEST","drag_ff":"+0.0/-0.0"}}}')
rt:set("laminar/B747/newsimconfig", 1)
rt:set("sim/operation/prefs/startup_running", 1)
rt:set("sim/flightmodel/failures/onground_any", 1)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 1)
rt:set("sim/flightmodel/position/latitude", 35)
rt:set("sim/flightmodel/position/longitude", 140)
rt:set("sim/flightmodel/weight/m_total", 300000)
rt:set("sim/flightmodel/weight/m_fuel_total", 80000)
rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 100)
rt:set("sim/cockpit2/electrical/bus_volts", 0, 28)
for i = 6, 8 do rt:set("laminar/B747/electrical/display_has_power", i, 6) end
for _, b in ipairs({"xfr_capt", "xfr_fo", "stby_apu"}) do rt:set("laminar/B747/electrical/bus/" .. b, 1) end -- the FMCs' power
-- the IRUs navigating at 35N 140E (their small errors), both GPSs valid
for i = 0, 2 do
    rt:set("laminar/B747/irs/nav_valid", i, 1)
    rt:set("laminar/B747/irs/lat", i, 35 + 0.0005 * (i - 1))
    rt:set("laminar/B747/irs/lon", i, 140 + 0.0004 * (i - 1))
    rt:set("laminar/B747/irs/gs", i, 0)
end
rt:set("laminar/B747/gps/valid", 0, 1)
rt:set("laminar/B747/gps/valid", 1, 1)
rt:callout("flight_start")
for _, cdu in ipairs({"cdu1", "cdu2"}) do
    for n = 0, 15 do rt:set("sim/cockpit2/radios/indicators/fms_" .. cdu .. "_text_line" .. n, string.rep(" ", 24)) end
end
local function frames(seconds)
    for _ = 1, math.floor(seconds * 30 + 0.5) do rt:frame(1 / 30) end
end
frames(4)
local K, LN = "laminar/B747/fms1/", "laminar/B747/fms3/"
local function line(n) return rt:get(string.format("%sLine%02d_L", LN, n)) end
local function small(n) return rt:get(string.format("%sLine%02d_S", LN, n)) end
local function key(k) rt:command(K .. k) frames(0.3) end
local function clear() for _ = 1, 30 do rt:command(K .. "key/clear") end frames(0.1) end
local function enter(text, lsk)
    clear()
    for ch in text:gmatch(".") do
        local k = ch == "/" and "key/slash" or ch == "." and "key/period" or "alphanum_key/" .. ch
        rt:command(K .. k)
    end
    frames(0.1)
    key("ls_key/" .. lsk)
end
local function delete(lsk) clear() rt:command(K .. "key/del") frames(0.1) key("ls_key/" .. lsk) end
local function pad() return (line(14):gsub("%s+$", "")) end
-- INIT/REF INDEX: the INIT REF key, then <INDEX on the page it shows
local function to_index()
    key("func_key/index")
    if not line(1):find("INDEX", 1, true) then key("ls_key/L6") end
end
local function seconds(n) for _ = 1, n * 2 do rt:frame(0.5) end end
local FP = fms.ns.B747_fmcpos_model
local LAT, LON = 35, 140
-- an IRU's error (NM north, east): its position and the error datarefs
local function iru(i, en, ee)
    rt:set("laminar/B747/irs/pos_err_n", i, en)
    rt:set("laminar/B747/irs/pos_err_e", i, ee)
    local la, lo = FP.moved(LAT, LON, en, ee)
    rt:set("laminar/B747/irs/lat", i, la)
    rt:set("laminar/B747/irs/lon", i, lo)
end
local function err_n() return rt:get("laminar/B747/fms/pos_err_n") end
local function err_e() return rt:get("laminar/B747/fms/pos_err_e") end

-- the IRUs 0.6, 0.3 and 0 NM north: the mix 0.3; GPS L updating on the
-- ground, its velocity too (ATA34_2 p.602): the FMC position stays the
-- airplane's
iru(0, 0.6, 0) iru(1, 0.3, 0) iru(2, 0, 0)
seconds(2)
T.near(err_n(), 0, 0.01, "GPS on the ground: the airplane's position, not the IRUs' mix")
T.near(rt:get("laminar/B747/fms/pos_dlat"), err_n() / 60, 1e-9, "pos_dlat: the error in degrees")
for i = 0, 2 do rt:set("laminar/B747/irs/vel_err_e", i, 30) end
seconds(1)
T.near(select(2, fms.ns.B747_fmc_vel_err()), 0, 1e-9, "GPS: the FMC's velocity corrected (LNAV's track the airplane's)")
for i = 0, 2 do rt:set("laminar/B747/irs/vel_err_e", i, 0) end

-- GPS NAV INHIBIT on the ground: no radio updating there (FCOM p.1240), the bias held
to_index()
key("ls_key/L2")
key("func_key/next_pg")
key("ls_key/R5")
seconds(2)
T.check(line(11):find("ENABLE>$") ~= nil, "GPS NAV INHIBIT")
iru(0, 1.6, 0) iru(1, 1.3, 0) iru(2, 1.0, 0)
seconds(2)
T.near(err_n(), 1.0, 0.01, "the IRUs 1 NM more north: the FMC position 1 NM north (FMSPG p.28)")
T.near(rt:get("laminar/B747/fms/pos_dlat"), 1.0 / 60, 1e-4, "pos_dlat 1/60 deg")
T.check(line(3):find("^N35`01%.0 E140`00%.0") ~= nil, "POS REF 2's FMC POS: " .. line(3))
T.check(line(5):find("^N35`01%.3 E140`00%.0") ~= nil, "the mixed IRS position: " .. line(5))
-- IRS only: the FMC's velocity the IRUs' (LNAV's track and ground speed)
for i = 0, 2 do rt:set("laminar/B747/irs/vel_err_e", i, 30) end
seconds(1)
T.near(select(2, fms.ns.B747_fmc_vel_err()), 30, 1e-9, "IRS only: the FMC's velocity error the IRUs' (30 kt east)")
T.near(fms.ns.B747_fmc_gs(), 30, 1e-6, "at rest the FMC's ground speed the IRUs' drift (ATA34_2 p.356)")
T.check(line(3):find(" 30  $") ~= nil, "POS REF 2's FMC POS GS the FMC's (before X-Plane's 0): " .. line(3))
for i = 0, 2 do rt:set("laminar/B747/irs/vel_err_e", i, 0) end
seconds(1)
-- PURGE and CONFIRM: the mixed IRS position
key("ls_key/L5")
key("ls_key/L5")
seconds(2)
T.near(err_n(), 1.3, 0.01, "PURGE's CONFIRM: the mixed IRS position (1.3 NM north)")
T.check(line(3):find("^N35`01%.3") ~= nil, "FMC POS: " .. line(3))

-- the TO/GA switch on the ground without GPS: RW34L's threshold, POS SHIFT -30 (3 km before it)
LAT, LON = 34.98333, 140.016667     -- at RW34L's threshold
rt:set("sim/flightmodel/position/latitude", LAT)
rt:set("sim/flightmodel/position/longitude", LON)
iru(0, 1.6, 0) iru(1, 1.3, 0) iru(2, 1.0, 0)
key("func_key/fpln")
enter("ZZAA", "L1")
enter("ZZBB", "R1")
key("ls_key/R6")                 -- ACTIVATE
key("key/execute")
seconds(2)
key("func_key/clb")              -- DEPARTURES
key("ls_key/R2")                 -- 34L
key("key/execute")
seconds(1)
local st = fms.ns.B747_fmc_route
T.equal(st.rte.runway and st.rte.runway.ident, "RW34L", "RW34L")
fms.ns.fmsModules["data"].posshift = "-30"
local crs = fms.ns.B747_route_model.departure_course(st)
T.check(crs and crs > 330 and crs < 350, "34L's course (true, to 16R): " .. tostring(crs))
local pl, po = FP.moved(st.rte.runway.lat, st.rte.runway.lon, -1.62 * math.cos(math.rad(crs)), -1.62 * math.sin(math.rad(crs)))
local wn, we = FP.error_of(LAT, LON, pl, po)
local was = err_n()
rt:set("laminar/B747/autopilot/toga_pushes", rt:get("laminar/B747/autopilot/toga_pushes") + 1)
seconds(1)
T.near(err_n(), wn, 0.01, "TO/GA: 3,000 m before the threshold, north " .. string.format("%.2f", wn))
T.near(err_e(), we, 0.01, "and east " .. string.format("%.2f", we))
T.check(math.abs(err_n() - was) > 1, "moved from the purged position")

-- in the air: DME-DME updating, the FMC position 1.6 NM off, the terminal RNP 1.00: VERIFY POSITION
rt:set("sim/flightmodel/failures/onground_any", 0)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 0)
rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 3000)
seconds(3)
T.equal(rt:get("laminar/B747/fms/notification", 51), 1, "VERIFY POSITION (FCOM p.1435)")
seconds(200)
T.near(math.sqrt(err_n() ^ 2 + err_e() ^ 2), 0, 0.02, "DME-DME in the air: the airplane's position")
T.equal(rt:get("laminar/B747/fms/notification", 51), 0, "VERIFY POSITION gone")

-- an IRU rejected: IRU C 40 kt off for 5 s (ATA34_2 p.602)
rt:set("laminar/B747/irs/vel_err_n", 1, 40)
seconds(4)
T.equal(rt:get("laminar/B747/fms/irs_rejected", 1), 0, "4 s: still used")
seconds(2)
T.equal(rt:get("laminar/B747/fms/irs_rejected", 1), 1, "5 s: rejected")
key("func_key/index")
to_index()
key("ls_key/L2")
T.check(small(4):find("^ IRS%(L%)") ~= nil, "POS REF 2: IRS(L) (" .. small(4) .. ")")
T.done()
