-- Run from the repository root with LuaJIT: luajit tests/autopilot/hold_exit_test.lua
-- (2026-12-18) A descent hold's exit as s526's of 2026-12-18 05:19 (X-Plane,
-- custom acf) on tests/lib/energy_sim.lua's airplane, the angle of attack by
-- the dynamic pressure and the bank (X-Plane's 747 in that record: the zero
-- lift at -2.78 degrees): VNAV PTH on the V/S law, the FMC's V/S the path's
-- rate less 1 fpm a foot of the deviation (within the rate less 1,000 fpm
-- and 0), the path's rate -1,063 fpm at the exit, -1,709 at 16.4 s (the
-- exit's corner), -525 from 45 to 55 s and -1,200 at 75 s; rolled out from
-- 16.7 degrees of bank at 3 degrees a second; the A/T in SPD from 220 to
-- 280 kt (IDLE from 31.5 s, 250 kt from 36 s). The V/S and ALT laws' 0.05 g
-- taken on the flight path (the attitude's rate limits about the angle of
-- attack's rate: B747.70.afds_pitch_model.lua's CL_ALPHA, notes/ATA-22.md
-- §81): the airplane at most 175 ft over the path and not under it by more
-- than 20 ft, the load factor within the 0.05 g; with the limits on the
-- attitude alone (ALPHA_RATE_MAX 0: as before) higher than that.
local T = dofile("tests/lib/check.lua")("hold_exit")
local Sim = dofile("tests/lib/energy_sim.lua")
local P, A = Sim.P, Sim.A
local KT, G = 1852 / 3600, 9.80665

local PATH = {{0, -1063}, {16.4, -1709}, {45, -525}, {55, -525}, {75, -1200}}
local function rate_at(t)
    for i = 2, #PATH do
        local a, b = PATH[i - 1], PATH[i]
        if t <= b[1] then return a[2] + (b[2] - a[2]) * (t - a[1]) / (b[1] - a[1]) end
    end
    return PATH[#PATH][2]
end
local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

local function fly(before)
    local keep, a0 = P.ALPHA_RATE_MAX, Sim.ALPHA0_LIFT
    if before then P.ALPHA_RATE_MAX = 0 end
    Sim.ALPHA0_LIFT = -2.78
    local m = Sim.new{alt = 13994, ias = 220.5, vs = -563, weight = 233000, q = true, alpha = 5.59, alpha_q = true, bank = 16.7}
    m.pitch_inp.mode, m.pitch_inp.vnav_law = "VNAV", "VS"
    m.at_inp.pitch, m.at_inp.vnav_at = "VNAV", A.SPD
    m.target = {ias = 280}
    local dev = 3
    m.pitch_inp.vnav_vs = clamp(rate_at(0) - dev, rate_at(0) - 1000, 0)
    local o = {hi = -1e9, lo = 1e9, g = 0}
    local lg = m.gam
    m:run(75, function(m)
        local t = m.t
        m.bank = math.max(0, 16.7 - 3 * t)
        local rate = rate_at(t)
        dev = dev + (m.vs - rate) / 60 * m.dt
        m.pitch_inp.vnav_vs = clamp(rate - dev, rate - 1000, 0)
        m.at_inp.vnav_at = t < 31.5 and A.SPD or A.IDLE
        m.target = {ias = t < 36 and 280 or 250}
        o.hi, o.lo = math.max(o.hi, dev), math.min(o.lo, dev)
        local n1 = m.tas * KT * math.rad((m.gam - lg) / m.dt) / G
        lg = m.gam
        if t > 1 then o.g = math.max(o.g, math.abs(n1)) end
    end)
    P.ALPHA_RATE_MAX, Sim.ALPHA0_LIFT = keep, a0
    return o
end

local now, old = fly(false), fly(true)
if os.getenv("SHOW") then
    print(string.format("now: %.1f to %.1f ft, %.3f g; before: %.1f to %.1f ft, %.3f g", now.lo, now.hi, now.g, old.lo, old.hi, old.g))
end
T.check(now.hi <= 175, string.format("at most 175 ft over the path: %.0f (before %.0f)", now.hi, old.hi))
T.check(now.lo >= -20, string.format("not under it by more than 20 ft: %.0f", now.lo))
T.check(now.g <= 0.05, string.format("the load factor within the 0.05 g: %.3f", now.g))
T.check(old.hi > now.hi + 30, string.format("the limits on the attitude alone (before): %.0f ft over, higher", old.hi))
T.done()
