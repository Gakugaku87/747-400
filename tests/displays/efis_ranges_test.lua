-- Run from the repository root with LuaJIT: luajit tests/displays/efis_ranges_test.lua
-- (2026-11-13; the 2026-11-12 review DSP-7, 案 12) The EFIS control panel's
-- settings within the ranges of FCOM p.1064 (10.10.102: BARO minimums -1001
-- to 15000 ft, RAD -20 to 999 ft, the barometric setting 22.00 to 32.00
-- inHg): the knobs (B747.60.xt.fltInst02.lua) stop there. Before, MDA -101 to
-- 10,000 ft, DH -1 to 1,000 (the display gone at 1,000), 26.00 to 34.00 inHg.
-- The CDU's EFIS CONTROL entries: tests/displays/cdu_efis_test.lua.
local T = dofile("tests/lib/check.lua")("efis_ranges")
local xtlua = dofile("tests/lib/xtlua.lua")
local rt = xtlua.new()
rt:load("plugins/xtlua_keysystems/scripts/B747.60.xt.fltInst/B747.60.xt.fltInst.lua")
for _, b in ipairs({"stby_apu", "stby_main", "xfr_capt", "xfr_fo", "any_ac"}) do rt:set("laminar/B747/electrical/bus/" .. b, 1) end
rt:callout("flight_start")
local function frames(n) for _ = 1, n do rt:frame(1 / 30) end end
frames(10)
local EF = "laminar/B747/efis/"
local function push(cmd) rt:command(EF .. cmd, 0.2) frames(3) end

-- the minimums: BARO (MDA) and RADIO (DH)
rt:set(EF .. "min_ref_alt/capt/sel_dial_pos", 1)
rt:set(EF .. "baro_ref/capt", 14999)
push("ref_alt/capt/set_dial_up")
push("ref_alt/capt/set_dial_up")
T.equal(rt:get(EF .. "baro_ref/capt"), 15000, "MDA up from 14,999 ft: 15,000 and no more (before 10,000)")
rt:set(EF .. "baro_ref/capt", -1000)
push("ref_alt/capt/set_dial_dn")
push("ref_alt/capt/set_dial_dn")
T.equal(rt:get(EF .. "baro_ref/capt"), -1001, "MDA down from -1,000 ft: -1,001 and no less (before -101)")
rt:set(EF .. "min_ref_alt/capt/sel_dial_pos", 0)
rt:set("sim/cockpit2/gauges/actuators/radio_altimeter_bug_ft_pilot", 998)
push("ref_alt/capt/set_dial_up")
push("ref_alt/capt/set_dial_up")
T.equal(rt:get("sim/cockpit2/gauges/actuators/radio_altimeter_bug_ft_pilot"), 999, "DH up from 998 ft: 999 and no more (before 1,000)")
rt:set("sim/cockpit2/gauges/actuators/radio_altimeter_bug_ft_pilot", -19)
push("ref_alt/capt/set_dial_dn")
push("ref_alt/capt/set_dial_dn")
T.equal(rt:get("sim/cockpit2/gauges/actuators/radio_altimeter_bug_ft_pilot"), -20, "DH down from -19 ft: -20 and no less (before -1)")

-- the barometric setting
rt:set(EF .. "baro_std/capt/switch_pos", 0)
rt:set("sim/cockpit2/gauges/actuators/barometer_setting_in_hg_pilot", 31.99)
push("baro_set/capt/sel_dial_up")
push("baro_set/capt/sel_dial_up")
T.near(rt:get("sim/cockpit2/gauges/actuators/barometer_setting_in_hg_pilot"), 32.00, 1e-6, "BARO up from 31.99: 32.00 and no more (before 34.00)")
rt:set("sim/cockpit2/gauges/actuators/barometer_setting_in_hg_pilot", 22.01)
push("baro_set/capt/sel_dial_dn")
push("baro_set/capt/sel_dial_dn")
T.near(rt:get("sim/cockpit2/gauges/actuators/barometer_setting_in_hg_pilot"), 22.00, 1e-6, "BARO down from 22.01: 22.00 and no less (before 26.00)")

-- (2026-12-16, the comparison's candidate 19) with HPA selected a click is
-- 1 hPa, from the whole hectopascal the PFD shows (the panel's 33.863892 hPa
-- an inHg, rounded) to the next (推定: no step in any source; before,
-- 0.01 inHg, three clicks a hectopascal); with IN, 0.01 inHg as before
local K = 33.863892
local function hpa(dref) return rt:get(dref) * K end
local CAPT, FO = "sim/cockpit2/gauges/actuators/barometer_setting_in_hg_pilot", "sim/cockpit2/gauges/actuators/barometer_setting_in_hg_copilot"
rt:set(EF .. "baro_ref/capt/sel_dial_pos", 1)
rt:set(CAPT, 29.92)
push("baro_set/capt/sel_dial_up")
T.near(hpa(CAPT), 1014, 1e-6, "HPA: 29.92 inHg (1013.2 hPa, the PFD's 1013) up a click: 1014 hPa (before 1013.5, and the next two clicks the PFD's 1014 still)")
push("baro_set/capt/sel_dial_up")
push("baro_set/capt/sel_dial_up")
T.near(hpa(CAPT), 1016, 1e-6, "two more: 1016")
for _ = 1, 4 do push("baro_set/capt/sel_dial_dn") end
T.near(hpa(CAPT), 1012, 1e-6, "four down: 1012")
rt:set(CAPT, 1013.5 / K)
push("baro_set/capt/sel_dial_dn")
T.near(hpa(CAPT), 1013, 1e-6, "from 1013.5 (the PFD's 1014) down: 1013")
rt:set(CAPT, 31.99)
push("baro_set/capt/sel_dial_up")
push("baro_set/capt/sel_dial_up")
T.near(rt:get(CAPT), 32.00, 1e-6, "HPA up to the top: 32.00 inHg (the PFD's 1084) and no more")
rt:set(CAPT, 22.02)
for _ = 1, 3 do push("baro_set/capt/sel_dial_dn") end
T.near(rt:get(CAPT), 22.00, 1e-6, "HPA down to the bottom: 22.00 inHg (the PFD's 745) and no less")
-- the STD's preselect, in HPA
rt:set(EF .. "baro_std/capt/switch_pos", 1)
rt:set(EF .. "baro/capt/preselect", 29.92)
push("baro_set/capt/sel_dial_dn")
T.near(rt:get(EF .. "baro/capt/preselect") * K, 1012, 1e-6, "STD, the preselect in HPA down a click: 1012 hPa")
T.equal(rt:get(EF .. "baro_std/capt/show_preselect"), 1, "STD: the preselect shown")
rt:set(EF .. "baro_std/capt/switch_pos", 0)
-- with IN again: 0.01 inHg
rt:set(EF .. "baro_ref/capt/sel_dial_pos", 0)
rt:set(CAPT, 29.92)
push("baro_set/capt/sel_dial_up")
T.near(rt:get(CAPT), 29.93, 1e-6, "IN: 29.92 up a click: 29.93 (as before)")
-- the First Officer's: its own IN/HPA
rt:set(EF .. "baro_std/fo/switch_pos", 0)
rt:set(EF .. "baro_ref/fo/sel_dial_pos", 1)
rt:set(FO, 29.92)
push("baro_set/fo/sel_dial_dn")
T.near(hpa(FO), 1012, 1e-6, "F/O in HPA: 29.92 down a click: 1012 hPa")
rt:set(EF .. "baro_ref/fo/sel_dial_pos", 0)
push("baro_set/fo/sel_dial_up")
T.near(rt:get(FO), 1012 / K + 0.01, 1e-6, "F/O in IN: up a click, 0.01 inHg")
-- the held selector's repeat (after half a second, every frame): HPA a
-- hectopascal a frame
rt:set(EF .. "baro_ref/capt/sel_dial_pos", 1)
rt:set(CAPT, 1013 / K)
rt:command(EF .. "baro_set/capt/sel_dial_up", 0.6)
frames(3)
local held = hpa(CAPT)
T.check(math.abs(held - math.floor(held + 0.5)) < 1e-6 and held > 1013, string.format("HPA held: whole hectopascals (%.4f)", held))
rt:set(EF .. "baro_ref/capt/sel_dial_pos", 0)
T.done()
