-- Run from the repository root with LuaJIT: luajit tests/nav/ra_status_module_test.lua
-- (N19-WARN-05) The radio altimeters' STATUS messages from the radio
-- altimeter glue (B747.34.xt.ra.lua) in the navigation sensors module as
-- XTLua runs it (tests/lib/xtlua.lua): RADIO ALT LEFT, CENTER, RIGHT
-- (status_status 163-165; LH_MAN p.57) for a radio altimeter failed or
-- without its AC bus (L: AC 3, C: AC 1, R: AC 2).
local T = dofile("tests/lib/check.lua")("ra_status_module")
local xtlua = dofile("tests/lib/xtlua.lua")

local rt = xtlua.new()
rt:load("plugins/xtlua/scripts/B747.34.xt.nav/B747.34.xt.nav.lua")
local function frames(seconds)
    for _ = 1, math.floor(seconds * 30 + 0.5) do rt:frame(1 / 30) end
end
local function get(name, i) return rt:get(name, i) end
local STATUS = "laminar/B747/CAS/status_status"
local AC = "laminar/B747/electrical/bus/ac"

for i = 0, 3 do rt:set(AC, i, 1) end
rt:callout("flight_start")
frames(4)
for i = 163, 165 do T.equal(get(STATUS, i), 0, "all three working: no STATUS " .. i) end
rt:set("laminar/B747/ra/fail", 1, 1)
frames(0.2)
T.equal(get(STATUS, 164), 1, "RA C failed: RADIO ALT CENTER")
T.equal(get(STATUS, 163) + get(STATUS, 165), 0, "not LEFT nor RIGHT")
rt:set("laminar/B747/ra/fail", 1, 0)
rt:set("sim/operation/failures/rel_pil_radalt", 6)
frames(0.2)
T.equal(get(STATUS, 163), 1, "X-Plane's pilot's radio altimeter failed: RADIO ALT LEFT")
T.equal(get(STATUS, 164), 0, "C back")
rt:set("sim/operation/failures/rel_pil_radalt", 0)
rt:set(AC, 1, 0)
frames(0.2)
T.equal(get(STATUS, 165), 1, "AC bus 2 dead: RADIO ALT RIGHT (estimate: no power as no output)")
T.equal(get(STATUS, 163), 0, "L back")
rt:set(AC, 1, 1)
frames(0.2)
for i = 163, 165 do T.equal(get(STATUS, i), 0, "all back: no STATUS " .. i) end
T.done()
