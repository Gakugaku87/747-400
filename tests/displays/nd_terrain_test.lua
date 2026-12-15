-- Run from the repository root with LuaJIT: luajit tests/displays/nd_terrain_test.lua
-- (2026-12-15, the user's 「3 つ目に進む」; notes/ATA-34.md §28) each ND's
-- GPWS look-ahead terrain: the ND map module (plugins/xtlua_nd/scripts/
-- B747.61.xt.nd/B747.61.xt.nd.lua) as XTLua runs it (tests/lib/xtlua.lua),
-- laminar/B747/nd/terr/view for the FMS bridge's picture (nd_terr.c): with
-- TERR selected in MAP, MAP CTR, VOR and APP (FCOM p.1540), none in VOR CTR,
-- APP CTR and PLN (p.1038), none without the side's IRS or with TERR OVRD,
-- FAIL or POS (p.1538, p.1543); terr_sel hiding X-Plane's EFIS map (TERR
-- deselects the weather radar's picture whatever the WXR switch: p.1540);
-- the WXR lines carrying TERR in cyan and the bridge's highest and lowest
-- numbers in their colours (p.1541-1542); TERR OVRD, FAIL and POS in two
-- amber lines in the terrain modes (p.1543).
local T = dofile("tests/lib/check.lua")("nd_terrain")
local xtlua = dofile("tests/lib/xtlua.lua")

local PEAKS = "laminar/B747/nd/terr/peaks"
local STATUS = "laminar/B747/gpws/terr_status"
local rt = xtlua.new({types = {[PEAKS] = "array[8]", [STATUS] = "number"}, lagged = {PEAKS, STATUS}})
rt:load("plugins/xtlua_nd/scripts/B747.61.xt.nd/B747.61.xt.nd.lua")
rt:set("laminar/B747/debug/nd", -2)     -- the symbols, not the navigation data files (none here)
local function frames(seconds)
    for _ = 1, math.floor(seconds * 30 + 0.5) do rt:frame(1 / 30) end
end
local ND = "laminar/B747/nd/"
local function view(k) return rt:get(ND .. "terr/view", k) end
local function line(side, k) return rt:get(ND .. side .. "/text/" .. ({"wxr", "tilt", "wxr3"})[k]) end
local function colour(side, k) return rt:get(ND .. side .. "/text/wxr_color", k - 1) end
rt:set("sim/flightmodel/position/latitude", 46.2)
rt:set("sim/flightmodel/position/longitude", 7.4)
rt:set("sim/flightmodel/position/psi", 93)                          -- true heading
rt:set("sim/cockpit/gyros/psi_ind_ahars_pilot_degm", 100)          -- magnetic: 7 west
rt:set("sim/cockpit2/gauges/indicators/ground_track_mag_pilot", 106)
rt:set("sim/cockpit2/gauges/indicators/heading_AHARS_deg_mag_pilot", 100)
rt:set("sim/cockpit2/gauges/indicators/ground_track_mag_copilot", 106)
rt:set("sim/cockpit2/gauges/indicators/heading_AHARS_deg_mag_copilot", 100)
rt:set("sim/flightmodel/position/magnetic_variation", -7)
rt:set("laminar/B747/pfd/capt/irs", 1)
rt:set("laminar/B747/pfd/fo/irs", 1)
rt:set(ND .. "mode/capt/sel_dial_pos", 2)                          -- MAP
rt:set(ND .. "mode/fo/sel_dial_pos", 2)
rt:set(ND .. "range/capt/sel_dial_pos", 1)                         -- 20 NM
rt:set(ND .. "range/fo/sel_dial_pos", 2)                           -- 40 NM
rt:callout("flight_start")
frames(0.5)

T.equal(view(0), 0, "TERR not selected: no picture")
T.equal(rt:get(ND .. "capt/terr_sel"), 0, "X-Plane's map shown (the weather radar's)")
T.equal(rt:get(ND .. "capt/text/terr_msg1"), " ", "no terrain message")

-- TERR on both NDs, the bridge's numbers: the Captain's 10,500 ft green
-- and 2,500 ft amber, the F/O's 8,000 ft red only (flat)
rt:set(ND .. "data/capt/terr", 1)
rt:set(ND .. "data/fo/terr", 1)
rt:set(PEAKS, {[0] = 10500, [1] = 3, [2] = 2500, [3] = 2, [4] = 8049, [5] = 4, [6] = 8000, [7] = 0})
frames(0.5)
T.equal(view(0), 1, "the Captain's MAP: the expanded picture")
T.near(view(1), 46.2, 1e-6, "the airplane's latitude")
T.near(view(2), 7.4, 1e-6, "its longitude")
T.near(view(3), 99, 1e-6, "up the true track (106 magnetic, 7 west)")
T.near(view(4), 465 / 20, 1e-6, "20 NM: 465 pixels")
T.equal(view(6), 1, "the F/O's MAP: expanded")
T.near(view(10), 465 / 40, 1e-6, "40 NM")
T.equal(rt:get(ND .. "capt/terr_sel"), 1, "X-Plane's map hidden (FCOM p.1540)")
T.equal(line("capt", 1), "TERR", "TERR")
T.equal(colour("capt", 1), 1, "in cyan (FCOM p.1542 item 2)")
T.equal(line("capt", 2), "105", "the highest in hundreds of feet (item 3)")
T.equal(colour("capt", 2), 3, "in its terrain's green")
T.equal(line("capt", 3), "025", "the lowest, three digits (item 4)")
T.equal(colour("capt", 3), 2, "in its terrain's amber")
T.equal(line("fo", 2), "080", "the F/O's highest")
T.equal(colour("fo", 2), 4, "red")
T.equal(line("fo", 3), " ", "flat: no lowest")

-- the weather radar on: TERR stays (the radar's picture deselected)
rt:set("sim/cockpit2/EFIS/EFIS_weather_on", 1)
rt:set("sim/cockpit2/EFIS/EFIS_weather_mode", 2)
frames(0.5)
T.equal(line("capt", 1), "TERR", "WXR on as well: TERR's lines")
T.equal(rt:get(ND .. "capt/terr_sel"), 1, "the radar's picture still hidden")
rt:set(ND .. "data/capt/terr", 0)
frames(0.5)
T.equal(line("capt", 1), "WXR", "TERR off: the weather radar's lines again")
T.equal(rt:get(ND .. "capt/terr_sel"), 0, "and its picture")
T.equal(view(0), 0, "no terrain")
rt:set("sim/cockpit2/EFIS/EFIS_weather_on", 0)
rt:set(ND .. "data/capt/terr", 1)

-- the modes (FCOM p.1038, p.1540)
rt:set(ND .. "map_center/capt", 1)
rt:set(ND .. "capt/centred", 1)
frames(0.5)
T.equal(view(0), 2, "MAP CTR: the centred picture")
T.near(view(4), 232.5 / 20, 1e-6, "its rose's 232.5 pixels for the range")
rt:set(ND .. "mode/capt/sel_dial_pos", 1)                          -- VOR CTR
frames(0.5)
T.equal(view(0), 0, "VOR CTR: none")
T.equal(rt:get(ND .. "capt/terr_sel"), 0, "nothing hidden")
T.equal(line("capt", 1), " ", "no TERR")
rt:set(ND .. "map_center/capt", 0)
rt:set(ND .. "capt/centred", 0)
frames(0.5)
T.equal(view(0), 1, "VOR expanded: the picture")
T.near(view(3), 93, 1e-6, "up the true heading (100 magnetic, 7 west)")
rt:set(ND .. "mode/capt/sel_dial_pos", 0)                          -- APP
frames(0.5)
T.equal(view(0), 1, "APP expanded: the picture")
rt:set(ND .. "mode/capt/sel_dial_pos", 3)                          -- PLN
frames(0.5)
T.equal(view(0), 0, "PLN: none")
T.equal(line("capt", 1), " ", "no TERR")
rt:set(ND .. "mode/capt/sel_dial_pos", 2)

-- no IRS: no picture, no TERR, the radar's picture still deselected
rt:set("laminar/B747/pfd/capt/irs", 0)
frames(0.5)
T.equal(view(0), 0, "no IRS: no picture")
T.equal(rt:get(ND .. "capt/terr_sel"), 1, "TERR selected: the radar's picture hidden")
T.equal(line("capt", 1), " ", "no TERR")
rt:set("laminar/B747/pfd/capt/irs", 1)
frames(0.5)
T.equal(view(0), 1, "IRS back")

-- TERR OVRD, FAIL, POS (FCOM p.1543)
local msgs = {[1] = "OVRD", [2] = "FAIL", [3] = "POS"}
for status = 1, 3 do
    rt:set(STATUS, status)
    frames(0.5)
    T.equal(view(0), 0, "status " .. status .. ": no picture")
    T.equal(rt:get(ND .. "capt/text/terr_msg1"), "TERR", "TERR")
    T.equal(rt:get(ND .. "capt/text/terr_msg2"), msgs[status], msgs[status])
    T.equal(line("capt", 1), " ", "no TERR on the WXR lines")
end
rt:set(ND .. "data/capt/terr", 0)
frames(0.5)
T.equal(rt:get(ND .. "capt/text/terr_msg2"), "POS", "TERR not selected: TERR POS still (estimate)")
rt:set(ND .. "mode/capt/sel_dial_pos", 3)
frames(0.5)
T.equal(rt:get(ND .. "capt/text/terr_msg1"), " ", "PLN: none")
rt:set(STATUS, 0)
rt:set(ND .. "mode/capt/sel_dial_pos", 2)
frames(0.5)
T.equal(rt:get(ND .. "capt/text/terr_msg1"), " ", "working: none")

-- (2026-12-15, GAP NAV-62, notes/ATA-34.md §31) TERR and WXR are one or the
-- other on an ND: the radar's glue (B747.34.xt.wxr.lua) deselects TERR for
-- a WXR push or a PWS alert's WXR (FCOM p.1544, p.1585); before (§30) the
-- radar's laminar/B747/wxr/pws_show took the terrain off here
rt:set(ND .. "data/capt/terr", 1)
frames(0.5)
T.equal(view(0), 1, "TERR: the picture")
rt:set(ND .. "data/capt/terr", 0)
rt:set("sim/cockpit2/EFIS/EFIS_weather_on", 1)
rt:set("sim/cockpit2/EFIS/EFIS_weather_mode", 2)
frames(0.5)
T.equal(view(0), 0, "WXR for a PWS alert (TERR deselected): no terrain")
T.equal(rt:get(ND .. "capt/terr_sel"), 0, "X-Plane's map, the radar's picture, shown")
T.equal(line("capt", 1), "WXR", "the weather radar's lines")
T.equal(view(6), 1, "the F/O's terrain stays")
rt:set("sim/cockpit2/EFIS/EFIS_weather_on", 0)
rt:set(ND .. "data/capt/terr", 1)
frames(0.5)
T.equal(view(0), 1, "TERR again: the terrain")
T.equal(line("capt", 1), "TERR", "TERR")
T.done()
