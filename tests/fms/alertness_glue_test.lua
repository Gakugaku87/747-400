-- Run from the repository root with LuaJIT: luajit tests/fms/alertness_glue_test.lua
-- (2026-12-19, WARN-20) the FMC's crew alertness monitor in the FMS module
-- as XTLua runs it (B747.68.xt.fms.lua's update_alertness on
-- B747.68.alertness_model.lua; notes/ATA-31-warning.md §25): PILOT
-- RESPONSE on the 570 (GE) only, with an FMC working: the advisory 54 min
-- after the last switch action above FL200 (ATA34_2 p.480: T1), the
-- caution and the warning 2.5 min apart after it (estimates); a CDU key or
-- laminar/B747/fms/crew_action (the other modules' pushes) ends it; past
-- the top of descent 5 min (T2); nothing below 20,000 ft (FCOM p.1559).
-- On the ground in the mock (as datalink_eicas_test), the altimeter at
-- FL350: the monitor reads the altitude only.
B747_NAVDB_FOLDER = "tests/fms/data/navdb/"
local T = dofile("tests/lib/check.lua")("alertness_glue")
local xtlua = dofile("tests/lib/xtlua.lua")

-- AutoATC's datarefs (the plugin creates them in X-Plane)
local types = {["xtlua/loadtoFMS"] = "string", ["autoatc/acars/in"] = "string", ["autoatc/acars/out"] = "string",
    ["autoatc/cdu"] = "string", ["autoatc/networking/url"] = "string", ["autoatc/networking/data"] = "string",
    ["autoatc/networking/urlstatus"] = "number", ["autoatc/acars/online"] = "number", ["autoatc/hasMobile"] = "number",
    ["autoatc/com_power"] = "number", ["autoatc/com_frequency_override"] = "number",
    ["autoatc/com_frequency_hz_833"] = "number", ["autoatc/com_standby_frequency_hz_833"] = "number",
    ["autoatc/comChannel"] = "number"}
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
rt:set("sim/cockpit2/electrical/bus_volts", 0, 28)
for i = 6, 8 do rt:set("laminar/B747/electrical/display_has_power", i, 6) end
for _, b in ipairs({"xfr_capt", "xfr_fo", "stby_apu"}) do rt:set("laminar/B747/electrical/bus/" .. b, 1) end
for i = 0, 2 do
    rt:set("laminar/B747/irs/nav_valid", i, 1)
    rt:set("laminar/B747/irs/lat", i, 35)
    rt:set("laminar/B747/irs/lon", i, 140)
end
rt:callout("flight_start")
for _, cdu in ipairs({"cdu1", "cdu2"}) do
    for n = 0, 15 do rt:set("sim/cockpit2/radios/indicators/fms_" .. cdu .. "_text_line" .. n, string.rep(" ", 24)) end
end
local function frames(seconds)
    for _ = 1, math.floor(seconds * 30 + 0.5) do rt:frame(1 / 30) end
end
-- minutes in 5 s frames
local function minutes(m) for _ = 1, math.floor(m * 12 + 0.5) do rt:frame(5) end end
local ALT, ENGINE, CREW = "sim/cockpit2/gauges/indicators/altitude_ft_pilot", "laminar/B747/engines/type",
    "laminar/B747/fms/crew_action"
local PHASE = "laminar/B747/fms/vnav/phase"
local function lvl()
    local a = rt:get("laminar/B747/CAS/advisory_status", 257)
    local c = rt:get("laminar/B747/CAS/caution_status", 51)
    local w = rt:get("laminar/B747/CAS/warning_status", 23)
    return a + 2 * c + 4 * w
end
local function key() rt:command("laminar/B747/fms1/alphanum_key/A") frames(0.2) end
rt:set(ENGINE, 1)
rt:set(ALT, 35000)
frames(4)

-- cruise (no route: not past a top of descent): T1
key()
T.equal(lvl(), 0, "GE, FL350: nothing at the start")
minutes(53.5)
T.equal(lvl(), 0, "53.5 min after a CDU key: nothing")
minutes(0.6)
T.equal(lvl(), 1, "54 min: the advisory PILOT RESPONSE (ATA34_2 p.480 T1)")
minutes(2.5)
T.equal(lvl(), 2, "2.5 min later: the caution (estimate)")
minutes(2.5)
T.equal(lvl(), 4, "2.5 min later: the warning (estimate)")
key()
T.equal(lvl(), 0, "a CDU key: gone (FCOM p.1559)")

-- the other modules' switch actions (laminar/B747/fms/crew_action)
minutes(54.2)
T.equal(lvl(), 1, "54 min after the key: the advisory again")
rt:set(CREW, 1000001)
frames(0.2)
T.equal(lvl(), 0, "crew_action changed (an MCP push): gone")
minutes(53.9)
T.equal(lvl(), 0, "counted from that push: nothing at 53.9 min")
rt:set(CREW, 2000001)
frames(0.2)
minutes(53.9)
T.equal(lvl(), 0, "another push (EFIS) at 53.9 min: counted again")

-- below 20,000 ft: none, and counted again from there
minutes(0.5)
T.equal(lvl(), 1, "the advisory")
rt:set(ALT, 19000)
frames(0.2)
T.equal(lvl(), 0, "below 20,000 ft: gone (FCOM p.1559)")
minutes(60)
T.equal(lvl(), 0, "60 min below 20,000 ft: nothing")
rt:set(ALT, 21000)
frames(0.2)
minutes(53.5)
T.equal(lvl(), 0, "above again: counted from the climb through 20,000 ft")
minutes(0.6)
T.equal(lvl(), 1, "54 min above: the advisory")
key()

-- past the top of descent (the FMC's VNAV phase DES, laminar/B747/fms/vnav/phase
-- 3): T2. No route here: the VNAV model's phase made DES for this part
local VM = fms.ns.B747_vnav_model
local vnavUpdate = VM.update
VM.update = function(s, inp)
    local out = vnavUpdate(s, inp)
    out.phase = "DES"
    return out
end
frames(0.2)
T.equal(rt:get(PHASE), 3, "the VNAV phase DES")
minutes(4.9)
T.equal(lvl(), 0, "descent: nothing at 4.9 min")
minutes(0.2)
T.equal(lvl(), 1, "descent: the advisory at 5 min (ATA34_2 p.480 T2)")
key()
VM.update = vnavUpdate
frames(0.2)
T.check(rt:get(PHASE) ~= 3, "the VNAV phase no longer DES")
-- (2026-12-19 review) past the top of descent with more than 5 min since
-- the last action: the advisory at once (T2 already run out)
minutes(10)
T.equal(lvl(), 0, "cruise: nothing at 10 min")
VM.update = function(s, inp)
    local out = vnavUpdate(s, inp)
    out.phase = "DES"
    return out
end
frames(0.5)
T.equal(lvl(), 1, "past the top of descent 10 min after the last action: the advisory at once")
key()
T.equal(lvl(), 0, "an action: gone")
VM.update = vnavUpdate
frames(0.2)
T.check(rt:get(PHASE) ~= 3, "the VNAV phase no longer DES (2)")

-- the P&W and RR airplanes (the 109 before the SB): none
rt:set(ENGINE, 0)
minutes(60)
T.equal(lvl(), 0, "P&W: nothing after 60 min")
rt:set(ENGINE, 2)
minutes(60)
T.equal(lvl(), 0, "RR: nothing")
rt:set(ENGINE, 1)
frames(0.2)
minutes(53.5)
T.equal(lvl(), 0, "GE again: counted from then")

-- both FMCs failed: none
rt:set("laminar/B747/fms/fail", 0, 1)
rt:set("laminar/B747/fms/fail", 1, 1)
minutes(60)
T.equal(lvl(), 0, "both FMCs failed: nothing")
T.done()
