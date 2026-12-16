-- Run from the repository root with LuaJIT: luajit tests/eec/sfc_corr_model_test.lua
-- (2026-11-07) The engines' fuel per thrust above FL370 and (2026-11-08) at
-- high thrust in the cruise
-- (plugins/xtlua/scripts/B747.42.xt.EEC/B747.42.sfc_corr_model.lua, 補正)
-- against FCOM PI.11.2 (p.268, the PW4056's long range cruise): each cell
-- from FL390 up against X-Plane's fuel flow at the drag the correction gives
-- (the polar and B747.45.aero_corr_model.lua's cd_fcom, v6) and the perf
-- kit's fuel per thrust for that thrust (notes/AERO.md §3.18).
local T = dofile("tests/lib/check.lua")("sfc_corr_model")
local S = dofile("plugins/xtlua/scripts/B747.42.xt.EEC/B747.42.sfc_corr_model.lua")
local A = dofile("plugins/xtlua/scripts/B747.45.xt.fltCtrls/B747.45.aero_corr_model.lua")

-- the altitude factor's shape
T.equal(S.factor(nil), 1, "no altitude: 1")
T.equal(S.factor(0), 1, "sea level: 1")
T.equal(S.factor(31000), 1, "FL310: 1")
T.equal(S.factor(37000), 1, "FL370: 1")
T.near(S.factor(38000), 1.009, 1e-12, "FL380: half way to FL390's")
T.near(S.factor(39000), 1.018, 1e-12, "FL390: +1.8 %")
T.near(S.factor(41000), 1.029, 1e-12, "FL410: +2.9 %")
T.near(S.factor(43000), 1.036, 1e-12, "FL430: +3.6 %")
T.near(S.factor(45000), 1.036, 1e-12, "FL450: FL430's")
local up = true
local last = 0
for ft = 0, 50000, 100 do
    local f = S.factor(ft)
    if f < last then up = false end
    last = f
end
T.check(up, "never less with more altitude")

-- (2026-11-08) the thrust factor: v6 0.00082 a kN of corrected thrust from
-- 200 kN an engine (the PI.11.2 cells' fuel flow over their EPR's thrust);
-- v7 (the same night) 0.0005 a kN from 175 kN, refitted on X-Plane's fuel
-- per thrust as the perf runs measured it (a curve in N1, not the perf
-- kit's law in the thrust: the heavy cells below FL370 need 0.5-2.5 % more
-- than v6 gave); capped at 280 (+5.25 %, v6 +6.6 %), none under M.70 and
-- whole from M.80 (the takeoff's and the low climb's fuel kept)
T.equal(S.thrust_factor(nil, 0.86), 1, "no thrust: 1")
T.equal(S.thrust_factor(250, nil), 1, "no Mach: 1")
T.equal(S.thrust_factor(150, 0.86), 1, "F/d 150 kN: 1")
T.equal(S.thrust_factor(175, 0.86), 1, "F/d 175 kN: 1 (the line's start)")
T.near(S.thrust_factor(200, 0.86), 1.0125, 1e-12, "F/d 200 kN: +1.25 % (v6: none; 353 t FL310's cell at 199 kN burned 1.45 % less per thrust than the FCOM's)")
T.near(S.thrust_factor(250, 0.86), 1.0375, 1e-12, "F/d 250 kN at M.86: +3.75 % (v6 +4.1)")
T.near(S.thrust_factor(260, 0.86), 1.0425, 1e-12, "F/d 260 kN (the heaviest cell, 360 t FL350): +4.25 % (v6 +4.9)")
T.near(S.thrust_factor(280, 0.86), 1.0525, 1e-12, "F/d 280 kN: +5.25 % (the cap; v6 +6.6)")
T.near(S.thrust_factor(300, 0.86), S.thrust_factor(280, 0.86), 1e-12, "F/d 300 kN: the cap's")
T.equal(S.thrust_factor(252.4, 0.25), 1, "the takeoff (252.4 kN standing, M.25): 1")
T.equal(S.thrust_factor(252.4, 0.70), 1, "M.70: 1")
T.near(S.thrust_factor(252.4, 0.75), 1 + 0.0005 * 77.4 / 2, 1e-12, "M.75: half of it")
T.near(S.thrust_factor(252.4, 0.80), 1 + 0.0005 * 77.4, 1e-12, "M.80: all of it")
T.near(S.thrust_factor(252.4, 0.90), S.thrust_factor(252.4, 0.80), 1e-12, "M.90: the same")
up = true
last = 0
for fd = 0, 400, 1 do
    local f = S.thrust_factor(fd, 0.86)
    if f < last then up = false end
    last = f
end
T.check(up, "never less with more thrust")
-- the two together
T.near(S.total(43000, 250, 0.86), 1.036 * 1.0375, 1e-12, "FL430, 250 kN, M.86: the altitude's times the thrust's")
T.equal(S.total(30000, 170, 0.86), 1, "FL300, 170 kN: neither")
T.equal(S.total(nil, nil, nil), 1, "nothing known: 1")

-- the FCOM's cells (FF/ENG, kg/h) above FL370 against X-Plane's at the
-- correction's drag and the thrust factor: each within 2.5 % of the two
-- factors (the cells' spread with the lift and the thrust: from 2026-11-07
-- the drag correction leaves the cells of CL 0.5 and more up to 0.8 %
-- short; v6, 2026-11-08: 200 t FL410 needed +1.2 % on the perf kit's law),
-- and the cells' mean at each level within 1.5 % (v6 on the law: +0.25,
-- +0.35 and +0.18 % at FL390, FL410 and FL430; v7 on the measured curve:
-- -1.0, -0.8 and -0.9 %, the worst cell -1.75 % (200 t FL390, the LRC
-- M.829 outside the curve's Machs): the altitude table of 2026-11-07 is left as it
-- is, X-Plane's own drag at 237 t FL390 sits 1 % under the models' line in
-- every cruise run (B747.45.aero_corr_model.lua's v7), which the fuel flow
-- there carries; to be seen in X-Plane)
local G, AREA = 9.80665, 541.2
local function p_isa(ft)
    if ft <= 36089 then return 101325 * (1 - 6.87559e-6 * ft) ^ 5.25588 end
    return 22632.06 * math.exp(-4.80634e-5 * (ft - 36089))
end
-- X-Plane's fuel per thrust, lb/lbf/h, at a thrust an engine (kN): from v7
-- the perf kit's five cruise runs' curve in N1, N1 from the corrected
-- thrust, the Mach and sqrt(theta) (tests/fltctrls/aero_corr_model_test.lua
-- has the same); to v6 the perf kit's law (0.516 to 40 kN, 0.00035 more a
-- kN above)
local function sfc_of(tkn, ft, m)
    local fd = tkn / (p_isa(ft) / 101325)
    local th = (ft <= 36089 and (288.15 - 0.0019812 * ft) or 216.65) / 288.15
    local n1 = (96.120 + 0.14637 * (fd - 200) - 0.0000636 * (fd - 200) ^ 2 - 1.540 * (m - 0.86)) * math.sqrt(th)
    return 0.51749 - 0.0004279 * (n1 - 84) + 0.00037642 * (n1 - 84) ^ 2 + 0.0888 * (m - 0.86)
end
local cells = {
    {280, 39, .860, 2472}, {260, 39, .861, 2252}, {240, 39, .859, 2074}, {220, 39, .846, 1901}, {200, 39, .829, 1740},
    {260, 41, .860, 2341}, {240, 41, .861, 2102}, {220, 41, .860, 1921}, {200, 41, .846, 1755},
    {240, 43, .860, 2196}, {220, 43, .861, 1943}, {200, 43, .860, 1760},
    {200, 45, .861, 1775},
}
local sum, n = {}, {}
for _, c in ipairs(cells) do
    local w, fl, m, ff = c[1], c[2], c[3], c[4]
    local p = p_isa(fl * 1000)
    local qS = 0.7 * p * m * m * AREA
    local cl = w * 1000 * G / qS
    local t = (0.0171 + 0.055 * cl * cl + A.cd_fcom(m, cl) + A.cd_low(m, cl)) * qS / 4
    local need = ff / (sfc_of(t / 1000, fl * 1000, m) / G * t)
    local have = S.total(fl * 1000, t / 1000 / (p / 101325), m)
    T.near(have, need, 0.025,
        string.format("FCOM %d t FL%d M%.3f: %.1f %% needed, %.1f %% given", w, fl * 10, m, (need - 1) * 100, (have - 1) * 100))
    sum[fl] = (sum[fl] or 0) + need / have
    n[fl] = (n[fl] or 0) + 1
end
for _, fl in ipairs({39, 41, 43}) do
    T.near(sum[fl] / n[fl], 1, 0.015, string.format("FL%d: the cells' mean over the model's %+.2f %%", fl * 10, (sum[fl] / n[fl] - 1) * 100))
end

-- (2026-12-16, notes/AERO.md §3.34) the GE's and the RB211's fuel per thrust
-- over the P&W's: standing, the ICAO databank's sea level static points
-- (1PW041, 1GE023, 1RR011: kg/s over the rated thrust at the same share)
T.equal(S.engine_ratio(0, 200, 0.8, 0.5), 1, "the P&W: 1")
T.equal(S.engine_ratio(3, 200, 0.8, 0.5), 1, "an unknown type: 1")
T.equal(S.engine_ratio(1, nil, 0.8, 0.5), 1, "no thrust: 1")
T.equal(S.engine_ratio(1, 200, nil, 0.5), 1, "no Mach: 1")
T.near(S.engine_ratio(1, 254.3, 0), (2.353 / 254.3) / (2.449 / 252.4), 1e-12, "GE standing at its rated 254.3 kN: 0.954 (ICAO 100 %)")
T.near(S.engine_ratio(1, 0.85 * 254.3, 0), (1.913 / 254.3) / (1.981 / 252.4), 1e-12, "GE at 85 %: 0.958")
T.near(S.engine_ratio(1, 0.30 * 254.3, 0), (0.632 / 254.3) / (0.647 / 252.4), 1e-12, "GE at 30 %: 0.970")
T.near(S.engine_ratio(1, 0.07 * 254.3, 0), (0.205 / 254.3) / (0.188 / 252.4), 1e-12, "GE at idle (7 %): 1.082")
T.near(S.engine_ratio(1, 0, 0), S.engine_ratio(1, 0.07 * 254.3, 0), 1e-12, "below idle: flat")
T.near(S.engine_ratio(1, 300, 0), S.engine_ratio(1, 254.3, 0), 1e-12, "above the rating: flat")
T.near(S.engine_ratio(1, (0.30 + 0.85) / 2 * 254.3, 0), ((0.632 / 254.3) / (0.647 / 252.4) + (1.913 / 254.3) / (1.981 / 252.4)) / 2, 1e-12, "between: in proportion")
T.near(S.engine_ratio(2, 264.4, 0), (2.730 / 264.4) / (2.449 / 252.4), 1e-12, "RB211 at its rated 264.4 kN: 1.064")
T.near(S.engine_ratio(2, 0.07 * 264.4, 0), (0.260 / 264.4) / (0.188 / 252.4), 1e-12, "RB211 at idle: 1.320")
T.near(S.engine_ratio(1, 254.3, 0.1), S.engine_ratio(1, 254.3, 0), 1e-12, "GE at M.1: still the ICAO's")
-- in flight from M.3: the GE's FCOM fit, the RB211 the P&W's
T.near(S.engine_ratio(1, 200, 0.3, 0.5), 0.9483 - 0.0956 * 0.5 + 0.0869 * 0.33, 1e-12, "GE at M.3: the fit's (the Mach at the cells' lowest, .33)")
T.near(S.engine_ratio(1, 200, 0.85, 0.5), 0.9483 - 0.0956 * 0.5 + 0.0869 * 0.85, 1e-12, "GE cruising, CL 0.5 M.85: 0.974")
T.near(S.engine_ratio(1, 200, 0.95, 0.5), S.engine_ratio(1, 200, 0.853, 0.5), 1e-12, "above the cells' Mach: theirs")
T.near(S.engine_ratio(1, 200, 0.5, 1.4), S.engine_ratio(1, 200, 0.5, 0.59), 1e-12, "a flap's lift coefficient: the cells' highest")
T.near(S.engine_ratio(1, 200, 0.5, 0.1), S.engine_ratio(1, 200, 0.5, 0.33), 1e-12, "a light one's: the cells' lowest")
T.near(S.engine_ratio(1, 200, 0.5, nil), S.engine_ratio(1, 200, 0.5, 0.46), 1e-12, "no lift coefficient: the cells' middle")
T.equal(S.engine_ratio(2, 200, 0.8, 0.5), 1, "RB211 in flight: the P&W's (no source)")
T.near(S.engine_ratio(1, 254.3, 0.2, 0.5), (S.engine_ratio(1, 254.3, 0) + S.engine_ratio(1, 254.3, 0.3, 0.5)) / 2, 1e-12, "GE at M.2: half way")
T.near(S.engine_ratio(2, 264.4, 0.2), (S.engine_ratio(2, 264.4, 0) + 1) / 2, 1e-12, "RB211 at M.2: half way to the P&W's")
T.near(S.lift_coefficient(300000, 23842, 0.84), 300000 * 9.80665 / (0.7 * 23842 * 0.84 ^ 2 * 541.16), 1e-12, "the lift coefficient: W g / (0.7 p M^2 S)")
T.equal(S.lift_coefficient(300000, 101325, 0), nil, "standing: none")
T.equal(S.lift_coefficient(nil, 101325, 0.5), nil, "no weight: none")

-- the GE's fit against its cells: each FCOM cell of the CF6-80C2B1F's long
-- range cruise (PI.21.2) and holding (PI.21.6) over the PW4056's (PI.11.2,
-- PI.11.6) at the same weight (within the P&W's tables) and altitude, the
-- P&W's moved to the GE cell's Mach on the FMC's polar: within 3.5 %, rms
-- 1.1 %, each group's mean within 1 % (the high holding's within 1.5 %)
local PD = dofile("plugins/xtlua_keysystems/scripts/B747.68.xt.fms/B747.68.perf_db.lua")
local PWT, GET = PD.tables(0), PD.tables(1)
local s2, nc, worst = 0, 0, 0
local grp = {}
local function cell(kind, kg, ft, mach, r)
    local _, cl = PD.drag(PWT, kg, ft, mach)
    local e = r - S.ge_flight(cl, mach)
    s2, nc = s2 + e * e, nc + 1
    if math.abs(e) > math.abs(worst) then worst = e end
    local g = kind .. (ft < 15000 and " below 15,000 ft" or ft < 30000 and " 15,000-29,000 ft" or " from FL300")
    grp[g] = grp[g] or {0, 0}
    grp[g][1], grp[g][2] = grp[g][1] + e, grp[g][2] + 1
    T.near(e, 0, 0.035, string.format("%s %.0f t %d ft M%.3f: the FCOM's %.3f, the fit's %.3f", kind, kg / 1000, ft, mach, r, r - e))
end
for _, wl in ipairs(GET.LRC_W) do
    local kg = wl * 1000 * PD.LB
    local i, j = PD.bracket(PWT.LRC_W, kg / 1000)
    if kg >= 200000 and kg <= 400000 then
        for _, a in ipairs(GET.LRC_ALT) do
            local c = GET.LRC[wl][a]
            if c and PWT.LRC[PWT.LRC_W[i]][a] and PWT.LRC[PWT.LRC_W[j]][a] then
                local ft = a * 1000
                local mp, _, fp = PD.lrc(PWT, kg, ft)
                local pw = fp * PD.cruise_ff(PWT, kg, ft, c[2]) / PD.cruise_ff(PWT, kg, ft, mp)
                cell("cruise", kg, ft, c[2], c[4] * PD.LB / pw)
            end
        end
        for k, ft in ipairs(GET.HOLD_ALT) do
            local c = GET.HOLD[wl] and GET.HOLD[wl][k]
            local mach = c and PD.cas_to_mach(c[2], ft)
            -- (the two cells at M.82 are the 747-400F's maximum altitudes,
            -- over the PW4056's: not compared)
            if c and mach <= 0.80 and PWT.HOLD[PWT.LRC_W[i]][k] and PWT.HOLD[PWT.LRC_W[j]][k] then
                local _, fp = PD.hold(PWT, kg, ft)
                cell("holding", kg, ft, mach, c[3] * PD.LB / fp)
            end
        end
    end
end
T.check(nc >= 140, "the cells compared: " .. nc)
T.near(math.sqrt(s2 / nc), 0, 0.011, string.format("rms %.2f %% (worst %+.2f %%)", math.sqrt(s2 / nc) * 100, worst * 100))
for g, v in pairs(grp) do
    T.near(v[1] / v[2], 0, g == "holding from FL300" and 0.015 or 0.01, string.format("%s: the cells' mean over the fit %+.2f %% (%d)", g, v[1] / v[2] * 100, v[2]))
end

-- the RB211's 1 in flight against PMDG's long range cruise RR-RB211
-- (PMDG_CRZ p.35, FL300-370, 300 to 200 t: Mach, FF/ENG kg/h; PMDG 由来, no
-- real-aircraft source) over the FCOM PW4056's at the same weight and
-- altitude, the P&W's moved to the RB211 cell's Mach on the FMC's polar:
-- each within 2 % (the worst -1.6 %, FL360 200 t), the mean within 1 %
local RRW = {300, 290, 280, 270, 260, 250, 240, 230, 220, 210, 200}
local RRLRC = {
  [37] = {{.855, .853, .852, .849, .846, .842, .837, .832, .825, .818, .809}, {2589, 2467, 2362, 2267, 2177, 2095, 2017, 1940, 1862, 1784, 1708}},
  [36] = {{.853, .851, .848, .845, .841, .837, .831, .825, .817, .809, .800}, {2531, 2431, 2338, 2251, 2172, 2095, 2018, 1940, 1862, 1786, 1709}},
  [35] = {{.850, .847, .844, .840, .836, .830, .824, .817, .809, .800, .790}, {2514, 2424, 2340, 2261, 2185, 2107, 2029, 1951, 1875, 1797, 1719}},
  [34] = {{.846, .842, .839, .834, .829, .823, .816, .809, .800, .790, .779}, {2512, 2429, 2351, 2275, 2197, 2119, 2041, 1964, 1886, 1808, 1732}},
  [33] = {{.841, .837, .833, .828, .821, .815, .808, .800, .790, .780, .769}, {2520, 2442, 2365, 2287, 2208, 2131, 2054, 1976, 1898, 1821, 1747}},
  [32] = {{.836, .831, .826, .820, .814, .807, .799, .790, .780, .769, .757}, {2534, 2456, 2378, 2299, 2221, 2144, 2066, 1987, 1911, 1836, 1758}},
  [31] = {{.830, .824, .818, .812, .806, .798, .789, .779, .769, .757, .742}, {2547, 2468, 2390, 2312, 2235, 2156, 2078, 2001, 1927, 1848, 1764}},
  [30] = {{.822, .817, .811, .804, .796, .788, .779, .769, .758, .743, .727}, {2560, 2482, 2405, 2327, 2248, 2170, 2093, 2018, 1940, 1855, 1765}},
}
local rsum, rn, rworst = 0, 0, 0
for fl, row in pairs(RRLRC) do
    for i, w in ipairs(RRW) do
        local kg, ft, mach = w * 1000, fl * 1000, row[1][i]
        local mp, _, fp = PD.lrc(PWT, kg, ft)
        local pw = fp * PD.cruise_ff(PWT, kg, ft, mach) / PD.cruise_ff(PWT, kg, ft, mp)
        local _, cl = PD.drag(PWT, kg, ft, mach)
        local fd = PD.drag(PWT, kg, ft, mach) / 4 / 1000 / (PD.atmos(ft) / 101325)
        local e = row[2][i] / pw - S.engine_ratio(2, fd, mach, cl)
        rsum, rn = rsum + e, rn + 1
        if math.abs(e) > math.abs(rworst) then rworst = e end
        T.near(e, 0, 0.02, string.format("RB211 FL%d %d t M%.3f: PMDG's over the P&W's %.3f, the model's %.3f", fl * 10, w, mach, row[2][i] / pw, S.engine_ratio(2, fd, mach, cl)))
    end
end
T.equal(rn, 88, "PMDG's RB211 cells compared")
T.near(rsum / rn, 0, 0.01, string.format("RB211: PMDG's over the P&W's, the mean over the model's %+.2f %% (worst %+.2f %%)", rsum / rn * 100, rworst * 100))

T.done()
