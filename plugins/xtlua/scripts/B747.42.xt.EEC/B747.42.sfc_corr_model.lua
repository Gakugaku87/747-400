-- The engines' fuel per thrust above FL370 and, from 2026-11-08, at high
-- thrust in the cruise, which the custom acf cannot give X-Plane (補正: the
-- user, 2026-11-07, "プラグインで直す"; notes/AERO.md §3.18). X-Plane burns
-- the thrust times the acf's jet SFC, four figures by Mach and N1 and none
-- by altitude (§3.9): the light airplane high up runs a lower N1 than the
-- heavy one lower down, so the acf cannot take more fuel high up only. Only
-- the fuel flow changes: the thrust, the EPR and N1 stay X-Plane's.
--
--   local S = B747_sfc_corr_model       -- in XTLua, after dofile
--   local S = dofile(".../B747.42.sfc_corr_model.lua")   -- in the tests
--   S.total(ft, fd_kn, mach)            -- the factor on the acf's SFC

local M = setmetatable({}, {})
B747_sfc_corr_model = M

-- FCOM PI.11.2 (p.268, the PW4056's long range cruise, fuel flow an
-- engine) above FL370 against X-Plane's fuel flow at the drag its cells give
-- (the polar and the FCOM's part over it, B747.45.aero_corr_model.lua's
-- cd_fcom, fitted on FL270 to FL370) and the fuel per thrust X-Plane gives
-- that thrust (the perf kit's points): more by 1.8 % at FL390 (five cells,
-- 1.4 to 2.2 %), 2.9 % at FL410 (four, 2.5 to 3.6 %), 3.6 % at FL430
-- (three, 3.2 to 4.0 %), 3.7 % at FL450 (one); FL350 -0.1 %, FL370 +0.4 %
-- (the fit's own). The FCOM's EPR column gives the same drag at FL390 and
-- FL410 as at FL370 (the perf session): the engine's, not the drag's (the
-- lower Reynolds number in the engine: estimate). The factor on the acf's
-- SFC: none to FL370, in proportion between the table's altitudes, FL430's
-- above. Estimates: by the pressure altitude alone (the cells' spread, about
-- ±0.5 %, goes with the thrust), the same at every thrust and Mach, above
-- FL430
M.ALT = {{37000, 0}, {39000, 0.018}, {41000, 0.029}, {43000, 0.036}}

-- the factor on the acf's SFC at a pressure altitude (ft); nil: 1
function M.factor(ft)
    local p = M.ALT
    if not ft or ft <= p[1][1] then return 1 end
    for i = 2, #p do
        if ft <= p[i][1] then
            return 1 + p[i - 1][2] + (p[i][2] - p[i - 1][2]) * (ft - p[i - 1][1]) / (p[i][1] - p[i - 1][1])
        end
    end
    return 1 + p[#p][2]
end

-- (2026-11-08) More fuel per thrust at high thrust in the cruise. The FCOM
-- fixes an engine's EPR to its thrust without any fuel figure in two
-- places, and both agree with the EPR model (B747.42.epr_model.lua)
-- within 2 %: the climb rates at the Max Climb EPR and the cruise EPR at
-- .84 on one page (PI.10.38 p.264: from the cruise EPR to the climb EPR
-- the thrust rises 14-46 %, the model 15-45 %), and the one-engine-
-- inoperative LRC on three engines (PI.13.4 p.286: ten cells within
-- ±0.014 through the drag, 4 % added for the windmilling and the trim:
-- estimate). (The thrust-limited ceilings, PI.11.1 p.267, ask 2.4 to 4 %
-- less thrust at the Max Climb EPR than the LRC cells' EPR give: the
-- FCOM's own inconsistency, left: B747.45.aero_corr_model.lua's v6.) The LRC
-- cells (PI.11.2 p.268) read 0.03 to 0.09 more EPR than their fuel flow
-- gives through the perf kit's fuel per thrust (0.516 lb/lbf/h to 40 kN
-- an engine, 0.00035 more a kN above) and the altitude's factor: that
-- fuel flow turned into thrust is more than the EPR's by 0.00082 a kN of
-- corrected thrust F/delta (an engine's net thrust over the pressure
-- ratio) from 200 kN up (31 cells with the LRC from M.85, rms 0.6 %;
-- the same against the lift coefficient, 0.556 a unit from CL 0.44;
-- nothing against the altitude once its factor is in). The engine's fuel
-- per thrust rises with the thrust, then, and the drag correction of
-- v5 (notes/AERO.md §3.19-3.20) had put that fuel into drag: the FCOM's
-- part of the drag is refitted with this factor in (v6). The one-engine-
-- inoperative cells (3 engines, F/delta 226-263 kN at M.78-.84) burn 4 to
-- 9 % more than the perf kit's fuel per thrust at their drag (the
-- windmilling and trim drag 4-7 %: estimate), the same direction and size.
-- The factor: 1 + THRUST.k (F/delta - THRUST.f0), F/delta at least
-- THRUST.f0 and at most THRUST.f0 + THRUST.cap, faded in with the Mach from
-- THRUST_MACH[1] to [2] so the takeoff (M.25: the ICAO 0.343 lb/lbf/h,
-- notes/AERO.md §3.8) and the climb at 290 KIAS below 30,000 ft keep the
-- acf's own. Estimates (推定): the line's slope and start (the cells reach
-- F/delta 260), the cap (the cells' end plus the climb's 270: nothing
-- above), the fade with the Mach (the takeoff's fuel is right without it,
-- the cruise's needs it; between them no figure), that it is the same at
-- every altitude (its product with ALT's factor), that the 3-engine
-- cells' excess is the same effect.
-- (v7, 2026-11-08 night) The line refitted on X-Plane's fuel per thrust as
-- the five perf cruise runs measured it (158 points, M.85-.87): a curve in
-- N1 (0.5175 lb/lbf/h at N1 84.6, +0.000376 (N1 - 84)^2 - 0.00043 (N1 - 84),
-- +0.089 a Mach; rms 0.3 %), not the perf kit's law in thrust (rms 1.0 %),
-- which overstated it by 0.4-0.8 % at the heavy cells below FL370 (N1
-- 85-88): the cells there need 0.5-2.5 % more factor than v6 gave, those
-- from FL390 up 0.1-1.5 % less (B747.45.aero_corr_model.lua's v7). The
-- line now starts at 175 kN and rises 0.0005 a kN: +1.25 % at 200 kN (v6
-- none), +2.25 % at 220, +3.25 % at 240 (v6 +3.3), +4.25 % at 260 (v6
-- +4.9), +5.25 % at the cap, 280 kN (v6 +6.6; the climb at .84 from FL280,
-- F/delta 249-266, burns 0.3-0.8 % less than with v6; the 3-engine cells
-- of PI.13.4 on the perf kit's law, with 4 % of windmilling and trim drag:
-- rms 4.1 -> 4.0 % under the FCOM, the worst cell -5.0 -> -5.3 % (300 t
-- FL330): estimate, see B747.45.aero_corr_model.lua). In the v6 cruise run 353 t FL310
-- (F/delta 199) burned 1.45 % less per thrust than the FCOM's cell at the
-- FCOM's EPR, 306 t FL330 (184) 0.4 % less: the start before 200 kN is
-- theirs. Estimates (推定) as before; the N1 curve outside M.85-.87 and
-- N1 79-89
M.THRUST = {f0 = 175, k = 0.0005, cap = 105}   -- kN of F/delta
M.THRUST_MACH = {0.70, 0.80}

-- the factor for an engine's corrected thrust F/delta (kN: its net thrust
-- over the ambient pressure's ratio to 101,325 Pa) at a Mach; nil: 1
function M.thrust_factor(fd_kn, mach)
    if not (fd_kn and mach) then return 1 end
    local t = M.THRUST
    local f = fd_kn - t.f0
    if f <= 0 then return 1 end
    if f > t.cap then f = t.cap end
    local w = (mach - M.THRUST_MACH[1]) / (M.THRUST_MACH[2] - M.THRUST_MACH[1])
    if w <= 0 then return 1 end
    if w > 1 then w = 1 end
    return 1 + t.k * f * w
end

-- the factor on the acf's SFC: the altitude's times the thrust's
function M.total(ft, fd_kn, mach)
    return M.factor(ft) * M.thrust_factor(fd_kn, mach)
end

-- (2026-12-16, the comparison's candidate 9; notes/AERO.md §3.34) The GE's
-- and the RB211's fuel per thrust (補正). X-Plane's engine is the same
-- whatever the type (one acf, §3.9): its fuel per thrust is the P&W's,
-- which the factors above bring to the PW4056's FCOM. A type's own over
-- the P&W's, a factor on top of them:
-- * standing and slow: the ICAO engine emissions databank's sea level
--   static fuel flows at 7, 30, 85 and 100 % of each engine's rated thrust
--   (§3.5: 1PW041, 1GE023, 1RR011), as the fuel per thrust over the
--   PW4056's at the same share, by an engine's corrected thrust (kN), in
--   proportion between and flat beyond: the CF6-80C2B1F 8.2 % more at
--   idle, 3.0, 4.2 and 4.6 % less above; the RB211-524H 32, 4.8, 4.6 and
--   6.4 % more;
-- * in flight, the GE: the FCOM's CF6-80C2B1F tables (a 747-400F: PI.21.2
--   long range cruise p.364, PI.21.6 holding p.368-369) over the PW4056's
--   (PI.11.2 p.268, PI.11.6 p.272-273) at the same weight, pressure
--   altitude and the GE cell's speed (the P&W's moved to it on
--   B747.68.perf_db.lua's polar): 147 cells from 0.92 (the holding below
--   15,000 ft) to 0.98 (the cruise), fitted as C0 + CL x the lift
--   coefficient + MACH x the Mach (rms 1.0 %; the holding below 15,000 ft
--   -0.4 %, from 15,000 ft +0.6 and -0.6 %, the cruise below FL300 +0.5 %,
--   from FL300 -0.2 %), the lift coefficient and the Mach within the
--   cells' (CL 0.33-0.59, M.33-.853); the RB211: 1, as PMDG's RB211
--   tables over the FCOM PW4056's (PMDG_CRZ p.35's long range cruise,
--   FL300-370, 200-300 t: 0.984-1.010, mean 0.994, 88 cells; p.39's M.85
--   cruise, FL360-450: mean 1.004, 0.99-1.01 but the heaviest at the
--   highest, to 1.07; PMDG 由来, no real-aircraft source: PMDG's GE table
--   is the FCOM's to the digit, B747.42.rr_model.lua);
-- * in proportion to the Mach between them, from SLOW_MACH[1] to [2].
-- Estimates (推定): that the GE tables' airframe (the 747-400F's, its short
-- upper deck) is the 747-400's (the whole difference is put on the fuel
-- per thrust, the drag and the thrust left as they are), the fit's form
-- outside the cells (the climb about 0.95 at M.5, 0.97 at M.84), the
-- blend's Machs, the RB211 in flight below FL300 (PMDG's tables are the
-- cruise's only)
M.ICAO_EEDB = {                 -- rated thrust (kN), kg/s at 7, 30, 85, 100 %
    [0] = {252.4, {0.188, 0.647, 1.981, 2.449}},    -- PW4056 (1PW041)
    [1] = {254.3, {0.205, 0.632, 1.913, 2.353}},    -- CF6-80C2B1F (1GE023)
    [2] = {264.4, {0.260, 0.710, 2.170, 2.730}},    -- RB211-524H (1RR011)
}
M.ICAO_SHARE = {0.07, 0.30, 0.85, 1.00}
M.GE_FLIGHT = {c0 = 0.9483, cl = -0.0956, mach = 0.0869, cl_lo = 0.33, cl_hi = 0.59, m_lo = 0.33, m_hi = 0.853}
M.SLOW_MACH = {0.1, 0.3}
M.WING_M2 = 541.16              -- the reference wing area (5,825 sq ft), as B747.68.perf_db.lua's

-- {corrected thrust (kN), the fuel per thrust over the PW4056's} at the
-- ICAO points, for each type but the P&W
M.ICAO = {}
for t = 1, 2 do
    local e, p, pts = M.ICAO_EEDB[t], M.ICAO_EEDB[0], {}
    for i, s in ipairs(M.ICAO_SHARE) do
        pts[i] = {e[1] * s, (e[2][i] / e[1]) / (p[2][i] / p[1])}
    end
    M.ICAO[t] = pts
end

-- a list of {x, y} sorted by x: y at x, in proportion between, flat beyond
local function table_at(p, x)
    if x <= p[1][1] then return p[1][2] end
    for i = 2, #p do
        if x <= p[i][1] then
            return p[i - 1][2] + (p[i][2] - p[i - 1][2]) * (x - p[i - 1][1]) / (p[i][1] - p[i - 1][1])
        end
    end
    return p[#p][2]
end
local function clamp(x, lo, hi)
    if x < lo then return lo end
    if x > hi then return hi end
    return x
end

-- the GE's in flight at a lift coefficient (nil: the cells' middle) and Mach
function M.ge_flight(cl, mach)
    local g = M.GE_FLIGHT
    local c = clamp(cl or (g.cl_lo + g.cl_hi) / 2, g.cl_lo, g.cl_hi)
    return g.c0 + g.cl * c + g.mach * clamp(mach, g.m_lo, g.m_hi)
end

-- an engine type's (laminar/B747/engines/type: 0 PW, 1 GE, 2 RR) fuel per
-- thrust over the P&W's at its corrected thrust F/delta (kN), the Mach and
-- the lift coefficient; the P&W, an unknown type or nothing known: 1
function M.engine_ratio(engine, fd_kn, mach, cl)
    local icao = M.ICAO[engine]
    if not (icao and fd_kn and mach) then return 1 end
    local slow = table_at(icao, fd_kn)
    local fast = engine == 1 and M.ge_flight(cl, mach) or 1
    local w = (mach - M.SLOW_MACH[1]) / (M.SLOW_MACH[2] - M.SLOW_MACH[1])
    if w <= 0 then return slow end
    if w >= 1 then return fast end
    return slow + (fast - slow) * w
end

-- the lift coefficient in level flight from the weight (kg), the static
-- pressure (Pa) and the Mach; nil without a dynamic pressure
function M.lift_coefficient(kg, pa, mach)
    if not (kg and pa and mach) then return nil end
    local q = 0.7 * pa * mach * mach
    if q < 1 then return nil end
    return kg * 9.80665 / (q * M.WING_M2)
end

return M
