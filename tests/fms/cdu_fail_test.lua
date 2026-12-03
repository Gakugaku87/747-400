-- Run from the repository root with LuaJIT: luajit tests/fms/cdu_fail_test.lua
-- (N19-FAIL-01, 2026-12-04) The failure window's CDU L, C, R
-- (laminar/B747/fms/cdu_fail, [0] L, [1] C, [2] R) in the FMS module
-- (B747.68.xt.fms) as XTLua runs it (tests/lib/xtlua.lua), set up as
-- cdu_framework_test.lua: a CDU's failure blanks its screen (ATA34_2
-- p.696: a CDU test failure); taken as without power (estimate): no keys,
-- the other CDUs go on, the MENU page when repaired (as when power comes:
-- FMSPG p.53). MMEL p.224 (34-61-2): the centre CDU may be inoperative.
local T = dofile("tests/lib/check.lua")("cdu_fail")
local xtlua = dofile("tests/lib/xtlua.lua")

local types = {}
for _, cdu in ipairs({"cdu1", "cdu2"}) do
    for n = 0, 15 do types["sim/cockpit2/radios/indicators/fms_" .. cdu .. "_text_line" .. n] = "string" end
end
local rt = xtlua.new{types = types}
rt:load("plugins/xtlua_keysystems/scripts/B747.68.xt.fms/B747.68.xt.fms.lua")
rt:set("laminar/B747/simconfig", '{"SIM":{"weight_display_units":"KGS","kgs_to_lbs":2.20462},"PLANE":{"thrust_ref":"EPR","engines":"PW4056"}}')
rt:set("laminar/B747/newsimconfig", 1)
rt:set("sim/operation/prefs/startup_running", 1)
for i = 6, 8 do rt:set("laminar/B747/electrical/display_has_power", i, 6) end
for _, b in ipairs({"xfr_capt", "xfr_fo", "stby_apu"}) do rt:set("laminar/B747/electrical/bus/" .. b, 1) end
rt:callout("flight_start")
for _, cdu in ipairs({"cdu1", "cdu2"}) do
    for n = 0, 15 do rt:set("sim/cockpit2/radios/indicators/fms_" .. cdu .. "_text_line" .. n, string.rep(" ", 24)) end
end
local function frames(seconds)
    for _ = 1, math.floor(seconds * 30 + 0.5) do rt:frame(1 / 30) end
end
frames(4)

-- the left CDU: keys fms1, lines fms3; the centre: keys fms3, lines fms1;
-- the right: keys and lines fms2
local CDU = {L = {keys = "laminar/B747/fms1/", lines = "laminar/B747/fms3/", i = 0},
             C = {keys = "laminar/B747/fms3/", lines = "laminar/B747/fms1/", i = 1},
             R = {keys = "laminar/B747/fms2/", lines = "laminar/B747/fms2/", i = 2}}
local FAIL = "laminar/B747/fms/cdu_fail"
local function line(c, n, small)
    return rt:get(string.format("%sLine%02d_%s", CDU[c].lines, n, small and "S" or "L"))
end
local function pad(c) return (line(c, 14):gsub("%s+$", "")) end
local function blank(c)
    for n = 1, 14 do
        if line(c, n):find("%S") or line(c, n, true):find("%S") then return false end
    end
    return true
end
local function key(c, k)
    rt:command(CDU[c].keys .. k)
    frames(0.1)
end
local function type_in(c, text)
    for ch in text:gmatch(".") do rt:command(CDU[c].keys .. "alphanum_key/" .. ch) end
    frames(0.1)
end

for _, c in ipairs({"L", "C", "R"}) do key(c, "func_key/fix") end
for _, c in ipairs({"L", "C", "R"}) do
    T.check(line(c, 1):find("MENU"), "CDU " .. c .. ": the MENU page: " .. line(c, 1))
end
-- the left CDU failed: blank, no keys; the others go on
rt:set(FAIL, CDU.L.i, 1)
frames(0.2)
T.check(blank("L"), "CDU L failed: its screen blank (ATA34_2 p.696)")
type_in("L", "Z")
T.check(blank("L"), "no keys")
T.check(line("R", 1):find("MENU") and line("C", 1):find("MENU"), "CDU C and R go on")
type_in("R", "AB")
T.equal(pad("R"), "AB", "CDU R takes keys")
key("R", "key/clear")
key("R", "key/clear")
-- repaired: the MENU page, keys again
rt:set(FAIL, CDU.L.i, 0)
frames(0.3)
T.check(line("L", 1):find("MENU"), "repaired: the MENU page (as power coming: FMSPG p.53): " .. line("L", 1))
type_in("L", "Z")
T.equal(pad("L"), "Z", "keys again")
key("L", "key/clear")

-- the centre CDU failed (MMEL p.224: may be inoperative): blank; repaired: MENU
rt:set(FAIL, CDU.C.i, 1)
frames(0.2)
T.check(blank("C"), "CDU C failed: blank")
T.check(not blank("L") and not blank("R"), "L and R not")
rt:set(FAIL, CDU.C.i, 0)
frames(0.3)
T.check(line("C", 1):find("MENU"), "CDU C repaired: MENU: " .. line("C", 1))

-- failed with its power off, then power back: still blank (the failure's,
-- not the power's: the panel shows the lines with power)
rt:set("laminar/B747/electrical/display_has_power", 7, 0)
frames(0.2)
rt:set(FAIL, CDU.R.i, 1)
frames(0.2)
rt:set("laminar/B747/electrical/display_has_power", 7, 6)
frames(0.3)
T.check(blank("R"), "CDU R failed while unpowered, power back: blank")
rt:set(FAIL, CDU.R.i, 0)
frames(0.3)
T.check(line("R", 1):find("MENU"), "CDU R repaired: MENU: " .. line("R", 1))

T.done()
