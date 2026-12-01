-- Run from the repository root with LuaJIT: luajit tests/fms/atc_active_route_test.lua
-- (2026-12-01, MOD audit 3-1) The ATC downlinks' route and offset in the
-- FMS module as XTLua runs it (tests/lib/xtlua.lua), AutoATC mocked and
-- logged on: the reports (POS REPORT's DEVIATING, CONFIRM ASSIGNED
-- ROUTE's route and DEVIATING, a position entry's check) and the
-- emergency report (DIVERT TO's default, its route clearance) are the
-- active route's, a pending modification left out (FMSPG p.329-330
-- (8-60, 8-61), p.334 (8-65), p.336 (8-67), p.343 (8-74), p.348 (8-79));
-- REQUEST RTE 1 the modification (FMSPG p.317 (8-48)). Before, a pending
-- OFFSET R10 went as DEVIATING R10NM, a DIRECT TO pending dropped an
-- active offset's, the modified route went as the assigned route.
B747_NAVDB_FOLDER = "tests/fms/data/navdb/"
local T = dofile("tests/lib/check.lua")("atc_active_route")
local xtlua = dofile("tests/lib/xtlua.lua")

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
    .. '"PLANE":{"thrust_ref":"N1","engines":"CF6-80C2-B1F","model":"747-400"},'
    .. '"FMC":{"INIT":{"active":"","op_program":"TEST","drag_ff":"+0.0/-0.0"}}}')
rt:set("laminar/B747/newsimconfig", 1)
rt:set("laminar/B747/engines/type", 1)
rt:set("sim/aircraft/view/acf_tailnum", "N747BO")
rt:set("sim/operation/prefs/startup_running", 1)
rt:set("sim/flightmodel/failures/onground_any", 1)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 1)
rt:set("sim/flightmodel/position/latitude", 35)
rt:set("sim/flightmodel/position/longitude", 140)
rt:set("sim/flightmodel/weight/m_total", 300000)
rt:set("sim/flightmodel/weight/m_fuel_total", 80000)
rt:set("sim/cockpit2/electrical/bus_volts", 0, 28)
rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 30000)
rt:set("sim/cockpit2/clock_timer/zulu_time_hours", 14)
rt:set("sim/cockpit2/clock_timer/zulu_time_minutes", 30)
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
frames(4)

local K, D = "laminar/B747/fms1/", "laminar/B747/fms3/"
local function line(n) return rt:get(string.format("%sLine%02d_L", D, n)) end
local function small(n) return rt:get(string.format("%sLine%02d_S", D, n)) end
local function pad() return (line(14):gsub("%s+$", "")) end
local function key(k) rt:command(K .. k) frames(0.3) end
local function clear() for _ = 1, 30 do rt:command(K .. "key/clear") end frames(0.1) end
local function enter(text, lsk)
    clear()
    for ch in text:gmatch(".") do
        local k = (ch == " " and "key/space") or (ch == "/" and "key/slash") or (ch == "." and "key/period")
            or "alphanum_key/" .. ch
        rt:command(K .. k)
    end
    frames(0.1)
    key("ls_key/" .. lsk)
end
local function page(text) return line(1):find(text, 1, true) ~= nil end
local msgs = fms.ns.acarsSystem.messages
local nid = 100
local function uplink(text)
    nid = nid + 1
    msgs[#msgs.values + 1] = {type = "cpdlc", title = string.sub(text, 1, 19), msg = text, read = false,
        time = "14:31", srcID = nid, messageID = nid, REPLIED = false}
    frames(0.3)
    return #msgs.values
end
local function sentList() return rawget(fms.ns.acarsSystem.messageSendQueue, "values") end
local function lastSent() local v = sentList() return v[#v] or "" end
local function atcIndex()
    key("func_key/crz")
    for _ = 1, 3 do
        if page("ATC INDEX") then return end
        if page("ATC UPLINK") or page("Z ATC REQUEST") then key("ls_key/R6")
        elseif page("ATC LOG") or page("LOGON/STATUS") or page("ATC REPORT") then key("ls_key/L6")
        else return end
    end
end

rt:set("autoatc/acars/online", 1)
frames(0.3)
key("func_key/crz")
enter("TBC123", "L2")
enter("KZAK", "L1")
key("ls_key/R1")
msgs[#msgs.values + 1] = {type = "cpdlc", title = "LOGON ACCEPTED", msg = "KZAK", read = true, time = "14:20",
    messageID = 99}
frames(0.3)
clear()
T.check(fms.ns.B747_fms_atc_logon().comm, "logged on to KZAK")

-- the active route ZZAA BRAVO CHARL ZZBB
key("func_key/fpln")
enter("ZZAA", "L1")
enter("ZZBB", "R1")
key("func_key/next_pg")
enter("BRAVO", "R1")
enter("CHARL", "R2")
key("func_key/fpln")
key("ls_key/R6")
key("key/execute")
local R, st = fms.ns.B747_route_model, fms.ns.B747_fmc_route
T.check(st.active and st.mod == nil, "the route active, no modification")
local ROUTE = "ZZAA BRAVO CHARL ZZBB"
T.equal(fms.ns.B747_fms_atc_route_text(1, true), ROUTE, "the active route's text")
frames(16)

-- POS REPORT's ATC SEND: its text
local function posrep()
    atcIndex()
    key("ls_key/R1")
    local n = #sentList()
    key("ls_key/R6")
    local text = (#sentList() == n + 1) and lastSent() or ""
    frames(16)
    return text
end
local function ppos() return {lat = rt:get("sim/flightmodel/position/latitude"), lon = rt:get("sim/flightmodel/position/longitude")} end

-- OFFSET R10 pending: no DEVIATING (FMSPG p.343 (8-74): an active offset)
T.equal(R.set_offset(st, 10, true), nil, "OFFSET R10 entered")
fms.ns.B747_fmc_route_changed()
frames(0.3)
T.check(st.mod and st.mod.offset == 10 and st.rte.offset == nil, "the offset in the modification only")
local text = posrep()
T.check(text:find('"msg":"POSITION REPORT', 1, true), "POS REPORT sent: " .. text)
T.check(not text:find("DEVIATING", 1, true), "the offset pending: no DEVIATING (before: DEVIATING R10NM): " .. text)
T.equal(fms.ns.B747_fms_report_ctx().offset_text, nil, "the reports' offset: none")
-- EXEC (on the RTE page): active
key("func_key/fpln")
key("key/execute")
T.check(st.mod == nil and st.rte.offset == 10, "EXEC: the offset active")
text = posrep()
T.check(text:find("DEVIATING R10NM OF ROUTE", 1, true), "the active offset: DEVIATING R10NM OF ROUTE: " .. text)
T.equal(fms.ns.B747_fms_report_ctx().offset_text, "R10NM", "the reports' offset R10NM")

-- a DIRECT TO DELTA pending (not in the route: DELTA, a discontinuity,
-- the route on; the offset cancelled in the modification)
local delta = fms.ns.B747_navdb.find(fms.ns.B747_fmc_navdb, "DELTA")
delta = delta and delta[1]
T.check(delta ~= nil, "DELTA in the database")
T.equal(R.direct_to(st, delta, nil, ppos()), nil, "DIRECT TO DELTA")
fms.ns.B747_fmc_route_changed()
frames(0.3)
T.check(st.mod and st.mod.offset == nil and st.mod.legs[1].fix.ident == "DELTA", "the modification: DELTA first, no offset")
text = posrep()
T.check(text:find("DEVIATING R10NM OF ROUTE", 1, true),
    "the DIRECT TO pending: DEVIATING still (the active offset; before: gone): " .. text)
local c = fms.ns.B747_fms_report_ctx()
T.equal(c.route, ROUTE, "the reports' route: the active one (FMSPG p.329; before: the modification's)")
T.equal(c.offset_text, "R10NM", "the reports' offset: the active one")
T.equal(fms.ns.B747_fms_atc_route_text(1), "ZZAA DELTA BRAVO CHARL ZZBB", "REQUEST RTE 1: the modification (FMSPG p.317)")

-- CONFIRM ASSIGNED ROUTE: the active route and DEVIATING (FMSPG p.329)
uplink("CONFIRM ASSIGNED ROUTE")
key("func_key/crz")
key("ls_key/R5")
key("ls_key/R5")
frames(16)
atcIndex()
key("ls_key/L3")
T.check(page("ATC REPORT"), "ATC REPORT: " .. line(1))
T.equal(line(5):gsub("%s+$", ""), "<CONFIRM ASSIGNED ROUTE", "listed")
key("ls_key/L2")
T.check(page("VERIFY REPORT"), "its VERIFY REPORT")
local n = #sentList()
key("ls_key/R5")
text = (#sentList() == n + 1) and lastSent() or ""
T.check(text:find("ASSIGNED ROUTE " .. ROUTE, 1, true) and text:find("DEVIATING R10NM OF ROUTE", 1, true),
    "the active route and its offset sent (before: the modified route, no DEVIATING): " .. text)
frames(16)

-- a position entry: a waypoint of the active route (FMSPG p.336 (8-67))
uplink("CONFIRM NEXT WAYPOINT")
key("func_key/crz")
key("ls_key/R5")
key("ls_key/R5")
frames(16)
atcIndex()
key("ls_key/L3")
key("ls_key/L2")
T.check(page("VERIFY REPORT"), "CONFIRM NEXT WAYPOINT's VERIFY REPORT")
enter("DELTA", "L1")
T.equal(pad(), "INVALID ENTRY", "DELTA, in the modification only: INVALID ENTRY (before: taken)")
clear()
enter("CHARL", "L1")
T.equal(pad(), "", "CHARL, in the active route: taken")
T.equal(line(3):gsub("%s+$", ""), "CHARL", "NEXT WAYPOINT CHARL")
n = #sentList()
key("ls_key/R5")
text = (#sentList() == n + 1) and lastSent() or ""
T.check(text:find("NEXT WAYPOINT CHARL", 1, true), "sent: " .. text)
frames(16)

-- the emergency: DIVERT TO the active destination with the active route
-- (FMSPG p.348 (8-79)), the modification's destination ZZSS left out
T.equal(R.set_dest(st, "ZZSS"), nil, "the modification's destination ZZSS")
fms.ns.B747_fmc_route_changed()
frames(0.3)
T.check(st.mod.dest.ident == "ZZSS" and st.rte.dest.ident == "ZZBB", "ZZSS pending, ZZBB active")
T.equal(fms.ns.B747_fms_emergency_ctx().dest, "ZZBB", "the emergency's destination: the active one (before: ZZSS)")
clear()
rt:command(K .. "func_key/crz", 1.5)
frames(0.3)
T.check(page("EMERGENCY REPORT"), "EMERGENCY REPORT: " .. line(1))
T.equal(small(5):sub(1, 5), "<ZZBB", "DIVERT TO: the active destination's prompt")
key("ls_key/L2")
key("ls_key/L1")
T.check(page("VERIFY EMERGENCY"), "MAYDAY: VERIFY EMERGENCY")
local np = 1
while not line(11):find("SEND>", 1, true) and np < 4 do key("func_key/next_pg") np = np + 1 end
n = #sentList()
key("ls_key/R5")
text = (#sentList() == n + 1) and lastSent() or ""
T.check(text:find("DIVERTING TO ZZBB VIA ROUTE CLEARANCE " .. ROUTE, 1, true),
    "DIVERTING TO ZZBB with the active route (before: ZZSS, the modification's): " .. text)

T.done()
