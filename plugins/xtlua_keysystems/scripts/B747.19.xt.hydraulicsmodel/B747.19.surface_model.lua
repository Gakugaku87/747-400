-- 747-400 flight control surface actuators without X-Plane (GAP N19-FCTL-02,
-- 03, 04; 2026-12-04): how fast each surface goes to its command, and how
-- far the spoilers go against the air load (blowdown). The hydraulics
-- module (B747.19.xt.hydraulics_override.lua, B747.19.xt.yaw_damper.lua)
-- moves the surfaces with these in X-Plane's time: XTLua's SIM_PERIOD is
-- always 0.02 while its ticks come about every 21 ms, and before 2026-12-04
-- each tick moved a surface a set amount (the elevators and ailerons about
-- 50 degrees a second; the rudders and spoilers a tenth of the way left, a
-- full spoiler step at about 210 degrees a second at first; the yaw
-- dampers 25).
--
-- The rates are the 747-100's (-100 の値; the -400's are in none of the
-- sources): NASA_SIM p.42 (Boeing D6-30643 Vol. II p.1.3-7), average rates
-- for all flight conditions, with full boost and with one hydraulic system
-- failed. The latter applies to a surface with two systems (the elevators
-- inboard, the ailerons, the rudders: the hydraulics module's FCSOV_SRC)
-- when one of them gives no pressure. The yaw dampers' 15 degrees a second:
-- NASA_SIM p.279 (p.10.3-1).
--
--   local S = B747_surface_model          -- in XTLua, after dofile
--   local S = dofile(".../B747.19.surface_model.lua")   -- in the tests

local M = setmetatable({}, {})
B747_surface_model = M

-- degrees a second: {positive, negative} with full boost, then with one of
-- two systems lost. Positive is trailing edge down for the elevators and
-- ailerons ("down" in the source), spoilers up.
M.RATE = {
    elevator = {37, 37, 30, 26},
    aileron_inner = {40, 45, 27, 35},
    aileron_outer = {45, 55, 22, 45},
    rudder = {50, 50, 40, 40},
}
-- the spoilers (single systems): 1-5 and 8-12 75, the speedbrake panels 6
-- and 7 25 (the -100's panels 6 and 7 were speedbrakes only)
M.SPOILER_RATE = {75, 75, 75, 75, 75, 25, 25, 75, 75, 75, 75, 75}
-- the yaw dampers' actuators (rudder degrees)
M.YD_RATE = 15
-- a system gives a surface pressure above this (the hydraulics module's
-- hydraulics_consumer)
M.POWERED_PSI = 900
-- the longest step of time taken at once (X-Plane paused, a load)
M.DT_MAX = 0.1

-- the spoilers' blowdown: the most a panel's actuator holds against the air
-- load, in inverse proportion to the dynamic pressure (estimate: the hinge
-- moment growing with the angle and the dynamic pressure against the
-- actuator's force), through the 747-100's point (-100 の値; NASA_SIM
-- p.387, D6-30643 p.14.1-62: at 20,000 ft, M.80, 358.5 kt EAS with full
-- wheel, panels 1 and 12 at 41.84 degrees, 2-4 and 9-11 at 28.29, 5 and 8 at
-- their 20). So 2-4 and 9-11 start to blow down at about 284 kt EAS, 1 and
-- 12 at about 346. None for 5-8 (no data: at that point 5 and 8 were full).
M.BLOWDOWN_Q = 0.5 * 1.225 * (358.5 * 0.514444) ^ 2   -- Pa
M.BLOWDOWN_DEG = {41.84, 28.29, 28.29, 28.29, 0, 0, 0, 0, 28.29, 28.29, 28.29, 41.84}
M.SPOILER_MAX = 45

-- a clock for a module's moves: the step of X-Plane's time since its last
-- call (0 the first time, after a jump back, at most DT_MAX)
function M.clock()
    return {t = false}
end
function M.tick(c, t)
    local dt = 0
    if c.t then dt = t - c.t end
    c.t = t
    if dt < 0 then return 0 end
    if dt > M.DT_MAX then return M.DT_MAX end
    return dt
end

-- a surface's angle moved toward its command at most rate_pos degrees a
-- second going positive and rate_neg going negative, over dt seconds
function M.move(cur, target, dt, rate_pos, rate_neg)
    if target > cur then
        local v = cur + rate_pos * dt
        if v > target then return target end
        return v
    end
    local v = cur - rate_neg * dt
    if v < target then return target end
    return v
end

-- the rates of a kind of surface: with one of its two systems lost (src:
-- its four systems, 1 where it has one; gated: the same through the shutoff
-- valves; psi: the four systems' pressures)
function M.rates(kind, src, gated, psi)
    local r = M.RATE[kind]
    local have, on = 0, 0
    for i = 1, 4 do
        if src[i] == 1 then
            have = have + 1
            if gated[i] == 1 and psi[i] > M.POWERED_PSI then on = on + 1 end
        end
    end
    if have == 2 and on == 1 then return r[3], r[4] end
    return r[1], r[2]
end

-- the most spoiler n goes up at a dynamic pressure q (Pa)
function M.spoiler_max(n, q)
    local b = M.BLOWDOWN_DEG[n]
    if b > 0 and q > 0 then
        local m = b * M.BLOWDOWN_Q / q
        if m < M.SPOILER_MAX then return m end
    end
    return M.SPOILER_MAX
end

return M
