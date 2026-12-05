-- Run from the repository root with LuaJIT: luajit tests/hyd/rud_rows_test.lua
-- The rudders' controlObject rows to X-Plane's flight model (B747.19.xt.
-- hydraulicsmodel.lua) run as XTLua runs them (tests/lib/xtlua.lua's
-- apply_control_objects): each of X-Plane's two rudder angles is its
-- surface's position (laminar/B747/flt_ctrls/rudder_lwr_pos and
-- rudder_upr_pos, the hydraulics' actuators) plus the aerodynamic
-- correction's degrees (laminar/B747/flt_ctrls/rud_corr_deg: the yaw moment
-- of the roll and yaw rates, B747.45.aero_corr_model.lua's rud_rate, 補正;
-- 2026-12-05, GAP N19-AERO-05, notes/AERO.md §3.33), the sum held to the
-- rudders' 32 degrees. The positions themselves, which the 3D rudders and
-- EICAS show (docs/overhaul/INTERFACES.tsv), are not written.
local T = dofile("tests/lib/check.lua")("rud_rows")
local xtlua = dofile("tests/lib/xtlua.lua")
local rt = xtlua.new()
rt:load("plugins/xtlua_keysystems/scripts/B747.19.xt.hydraulicsmodel/B747.19.xt.hydraulicsmodel.lua")
rt:callout("flight_start")
local LWR = "laminar/B747/flt_ctrls/rudder_lwr_pos"
local UPR = "laminar/B747/flt_ctrls/rudder_upr_pos"
local CORR = "laminar/B747/flt_ctrls/rud_corr_deg"
local XLWR = "sim/flightmodel/controls/vstab2_rud1def"
local XUPR = "sim/flightmodel/controls/vstab2_rud2def"
local function rows(dst, src)
    local n = 0
    for _, s in ipairs(rt.control_rows) do
        if s:find('"dstDref":"' .. dst .. '"', 1, true) and (not src or s:find('"srcDref":"' .. src .. '"', 1, true)) then n = n + 1 end
    end
    return n
end
T.equal(rows(XLWR), 2, "two rows to X-Plane's lower rudder: the position and the correction")
T.equal(rows(XUPR), 2, "two rows to X-Plane's upper rudder")
T.equal(rows(XLWR, LWR), 1, "the lower rudder's position")
T.equal(rows(XUPR, UPR), 1, "the upper rudder's position")
T.equal(rows(XLWR, CORR), 1, "the correction to the lower")
T.equal(rows(XUPR, CORR), 1, "the correction to the upper")
T.equal(rows(LWR), 0, "no row writes the lower rudder's position")
T.equal(rows(UPR), 0, "no row writes the upper rudder's position")
-- the position's row comes first: the correction's holds the sum
do
    local first = {}
    for _, s in ipairs(rt.control_rows) do
        local dst, src = s:match('"dstDref":"([^"]+)"'), s:match('"srcDref":"([^"]+)"')
        if (dst == XLWR or dst == XUPR) and not first[dst] then first[dst] = src end
    end
    T.equal(first[XLWR], LWR, "the lower's first row: its position")
    T.equal(first[XUPR], UPR, "the upper's first row: its position")
end
local function run(lwr, upr, corr)
    rt:set(LWR, lwr)
    rt:set(UPR, upr)
    rt:set(CORR, corr)
    rt:apply_control_objects()
    return rt:get(XLWR), rt:get(XUPR)
end
local cases = {
    -- lower, upper, the correction; X-Plane's lower and upper
    {0, 0, 0, 0, 0},
    {10, 12, 0, 10, 12},                -- the positions alone, each its own
    {-32, -32, 0, -32, -32},
    {0, 0, 4.4, 4.4, 4.4},              -- the correction alone, on both
    {0, 0, -8, -8, -8},
    {10, 12, -4.4, 5.6, 7.6},           -- added whole, either way
    {-3, -3.5, 1.2, -1.8, -2.3},
    {4, 4, 0.9, 4.9, 4.9},              -- the yaw damper's 4 degrees and a little more
    {30, 28, 8, 32, 32},                -- the sum held to the rudders' 32 degrees
    {-30, -28, -8, -32, -32},
    {32, 32, 8, 32, 32},                -- at the stop: no more
    {-32, -32, -8, -32, -32},
    {32, 32, -8, 24, 24},               -- at the stop, the correction the other way: taken off
    {-32, -32, 8, -24, -24},
    {5, 5, 40, 32, 32},                 -- the correction's own row: 32 degrees at most
    {5, 5, -40, -27, -27},
}
for _, c in ipairs(cases) do
    local l, u = run(c[1], c[2], c[3])
    local what = string.format("lower %+.1f, upper %+.1f, correction %+.1f", c[1], c[2], c[3])
    T.near(l, c[4], 1e-9, what .. ": X-Plane's lower " .. c[4])
    T.near(u, c[5], 1e-9, what .. ": X-Plane's upper " .. c[5])
    T.equal(rt:get(LWR), c[1], what .. ": the lower's position as it was")
    T.equal(rt:get(UPR), c[2], what .. ": the upper's position as it was")
end
T.done()
