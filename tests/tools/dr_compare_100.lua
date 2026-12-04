-- Compares X-Plane's fitted lateral-directional derivatives with the
-- 747-100's (GAP N19-AERO-05, 2026-12-04). X-Plane's: tests/tools/
-- yd_design.lua on the A/P-off, YD-off doublets of tests/flight/measure/
-- aero_dr_* (tests/flight/tools/dr_runs.sh). The -100's: NASA_HQ Table
-- IX-8 (p.240, body axes, primed), its inertias (p.218) and trim alpha
-- (p.218's chart). Both are turned into body-axis non-dimensional
-- coefficients with each one's own inertia on the -100's reference (S 5,500
-- ft2, b 195.68 ft). X-Plane's inertia: an entry's ix and iz (a unit of
-- mass, m2: measured on the record's total moments and angular
-- accelerations, tests/flight/tools/latdir_fit.lua inertia=1 through
-- dr_fits.lua), no Ixz; without them acf_Jzz_unitmass for roll and
-- acf_Jyy_unitmass for yaw times the mass, which is not what X-Plane flies
-- with: the fuel and the payload count at their places (256 t with 73 t in
-- the four main tanks: 101.7 and 234.1 m2, not 96.8 and 277.9, so the
-- first three rounds' yaw coefficients read 19 % high and the roll's 5 %
-- low). Then the Dutch roll of the -100's
-- coefficients on X-Plane's inertia at X-Plane's condition (the target, -100
-- の値・推定の出発点), and which coefficients move it (one or a few of
-- X-Plane's replaced by the -100's).
-- The model checks itself against Table IX-9 (the -100's damping, p.241):
-- the first block's last column.
-- Usage: luajit tests/tools/dr_compare_100.lua [fits.lua]
--   fits.lua returns a table shaped like XP below (each run's fit from
--   yd_design.lua's "return {...}" line, in X-Plane's signs, V = its tas);
--   without it, the 12-04 first round (rudder doublets only, 18:17-18:57).
local S, B = 5500 * 0.09290304, 195.68 * 0.3048       -- the -100's reference (NASA_HQ)
local SLUG = 1.35581795                                -- slug ft2 -> kg m2
local G = 9.80665

local function isa(h_ft)
    local h = h_ft * 0.3048
    local T, p
    if h <= 11000 then T = 288.15 - 0.0065 * h; p = 101325 * (T / 288.15) ^ 5.25588
    else T = 216.65; p = 22632.06 * math.exp(-G * (h - 11000) / (287.053 * T)) end
    return p / (287.053 * T), math.sqrt(1.4 * 287.053 * T)
end

-- the 747-100 (NASA_HQ p.218: inertias; p.240: Table IX-8; p.218 chart: alpha)
local I100 = {
    light = {m = 564000 * 0.45359237, Ix = 13.7e6 * SLUG, Iz = 43.1e6 * SLUG, Ixz = 0.825e6 * SLUG},
    nom   = {m = 636600 * 0.45359237, Ix = 18.2e6 * SLUG, Iz = 49.7e6 * SLUG, Ixz = 0.97e6 * SLUG},
}
local FC = {
    [1]  = {h = 0,     M = 0.198, a = 8.5, I = "light", yv = -0.0890, lb = -1.33, nb = 0.168, lp = -0.975, np = -0.166,  lr = 0.327, nr = -0.217,  ldr = 0.0636, ndr = -0.151, zeta = 0.0878, w = 0.735},
    [3]  = {h = 0,     M = 0.450, a = 3.2, I = "nom",   yv = -0.143,  lb = -3.19, nb = 0.810, lp = -1.12,  np = -0.0706, lr = 0.379, nr = -0.246,  ldr = 0.254,  ndr = -0.614, zeta = 0.126,  w = 1.06},
    [5]  = {h = 20000, M = 0.500, a = 6.8, I = "nom",   yv = -0.0822, lb = -2.05, nb = 0.419, lp = -0.652, np = -0.0701, lr = 0.376, nr = -0.140,  ldr = 0.148,  ndr = -0.391, zeta = 0.0693},
    [6]  = {h = 20000, M = 0.650, a = 2.6, I = "nom",   yv = -0.104,  lb = -2.96, nb = 0.923, lp = -0.804, np = -0.0531, lr = 0.317, nr = -0.193,  ldr = 0.211,  ndr = -0.616, zeta = 0.0823},
    [7]  = {h = 20000, M = 0.800, a = 0.1, I = "nom",   yv = -0.120,  lb = -4.12, nb = 1.62,  lp = -0.974, np = -0.0157, lr = 0.292, nr = -0.232,  ldr = 0.183,  ndr = -0.922, zeta = 0.0981, w = 1.31},
    [8]  = {h = 40000, M = 0.700, a = 7.5, I = "nom",   yv = -0.0488, lb = -1.45, nb = 0.404, lp = -0.404, np = -0.0366, lr = 0.312, nr = -0.0963, ldr = 0.115,  ndr = -0.331, zeta = 0.0568},
    [9]  = {h = 40000, M = 0.800, a = 4.7, I = "nom",   yv = -0.0558, lb = -3.05, nb = 0.598, lp = -0.465, np = -0.0316, lr = 0.388, nr = -0.115,  ldr = 0.153,  ndr = -0.475, zeta = 0.0349, w = 0.947},
    [10] = {h = 40000, M = 0.900, a = 2.4, I = "nom",   yv = -0.0606, lb = -1.32, nb = 0.971, lp = -0.459, np = 0.00284, lr = 0.280, nr = -0.141,  ldr = 0.100,  ndr = -0.442, zeta = 0.0929, w = 1.02},
}

-- X-Plane (fits in X-Plane's signs: beta and the rudder the other way)
local UNIT = {Ix = 96.826584, Iz = 277.93088}          -- acf_Jzz_unitmass (roll), acf_Jyy_unitmass (yaw)
local XP = {
    {name = "f30_142 (FC1)", h = 2951, m = 255900, fc = {1}, runs = {
        {V = 80.6, bb = -0.1356, bp = -0.0735, br = 0.9890, bphi = -0.1241, lb = 1.9989, lp = -0.9324, lr = 0.4968, ld = -0.1436, nb = -0.4544, np = 0.0211, nr = -0.2026, nd = 0.2497},
        {V = 79.6, bb = -0.1111, bp = -0.0955, br = 0.9739, bphi = -0.1214, lb = 1.9593, lp = -0.9033, lr = 0.5325, ld = -0.1407, nb = -0.3942, np = -0.0040, nr = -0.2299, nd = 0.2461}}},
    {name = "f30_175 (p.357)", h = 2963, m = 255979, fc = {1}, runs = {
        {V = 94.6, bb = -0.1417, bp = -0.0177, br = 0.9878, bphi = -0.1048, lb = 2.3117, lp = -1.0954, lr = 0.4863, ld = -0.2097, nb = -0.7260, np = 0.0862, nr = -0.2392, nd = 0.3692},
        {V = 94.3, bb = -0.1350, bp = -0.0223, br = 0.9832, bphi = -0.1044, lb = 2.2583, lp = -1.0547, lr = 0.5503, ld = -0.2156, nb = -0.6274, np = 0.0283, nr = -0.3215, nd = 0.3791}}},
    {name = "5k M.415 (FC3)", h = 4983, m = 256195, fc = {3}, runs = {
        {V = 139.1, bb = -0.1291, bp = -0.0771, br = 0.9650, bphi = -0.0668, lb = 3.8410, lp = -1.5351, lr = 0.4184, ld = -0.4128, nb = -1.6662, np = 0.2200, nr = -0.1933, nd = 0.7273},
        {V = 139.0, bb = -0.1592, bp = -0.0629, br = 0.9807, bphi = -0.0715, lb = 3.5382, lp = -1.3766, lr = 0.6190, ld = -0.4216, nb = -1.1924, np = -0.0003, nr = -0.4719, nd = 0.7393}}},
    {name = "20k M.725 (FC6/7)", h = 20012, m = 256121, fc = {6, 7}, runs = {
        {V = 229.4, bb = -0.1434, bp = -0.0212, br = 0.9787, bphi = -0.0408, lb = 6.1949, lp = -1.8745, lr = 0.3754, ld = -0.7027, nb = -2.9026, np = 0.3415, nr = -0.1086, nd = 1.2392},
        {V = 234.6, bb = -0.1385, bp = -0.0145, br = 0.9753, bphi = -0.0413, lb = 5.7618, lp = -1.7280, lr = 0.5682, ld = -0.7536, nb = -2.4475, np = 0.1572, nr = -0.3659, nd = 1.3082}}},
    {name = "FL350 M.86 (FC9/10)", h = 35274, m = 256168, fc = {9, 10}, runs = {
        {V = 256.1, bb = -0.0748, bp = -0.0449, br = 0.9680, bphi = -0.0338, lb = 4.5711, lp = -1.2452, lr = 0.2789, ld = -0.5174, nb = -2.1285, np = 0.2140, nr = -0.0212, nd = 0.8788},
        {V = 249.5, bb = -0.1261, bp = -0.0272, br = 0.9921, bphi = -0.0372, lb = 5.3617, lp = -1.4143, lr = 0.4321, ld = -0.6562, nb = -1.9750, np = 0.0244, nr = -0.4047, nd = 1.1509}}},
}

-- another set of fits
if arg and arg[1] then XP = dofile(arg[1]) end

-- eigenvalues (Faddeev-LeVerrier and Durand-Kerner, as in yd_design.lua)
local function charpoly(A)
    local m = #A
    local function mul(X, Y)
        local Z = {}
        for i = 1, m do Z[i] = {}; for k = 1, m do local s = 0; for q = 1, m do s = s + X[i][q] * Y[q][k] end; Z[i][k] = s end end
        return Z
    end
    local c = {[m] = 1}
    local M = {}
    for i = 1, m do M[i] = {}; for k = 1, m do M[i][k] = 0 end end
    for k = 1, m do
        local AM = mul(A, M)
        for i = 1, m do AM[i][i] = AM[i][i] + c[m - k + 1] end
        M = AM
        local AMk = mul(A, M)
        local tr = 0
        for i = 1, m do tr = tr + AMk[i][i] end
        c[m - k] = -tr / k
    end
    return c
end
local function roots(c, m)
    local function cmul(a, b) return {a[1] * b[1] - a[2] * b[2], a[1] * b[2] + a[2] * b[1]} end
    local function csub(a, b) return {a[1] - b[1], a[2] - b[2]} end
    local function cdiv(a, b) local d = b[1] ^ 2 + b[2] ^ 2; return {(a[1] * b[1] + a[2] * b[2]) / d, (a[2] * b[1] - a[1] * b[2]) / d} end
    local function eval(z)
        local v = {c[m], 0}
        for k = m - 1, 0, -1 do v = cmul(v, z); v[1] = v[1] + c[k] end
        return v
    end
    local z = {}
    for k = 1, m do z[k] = {math.cos(2 * math.pi * k / m + 0.4) * 0.9, math.sin(2 * math.pi * k / m + 0.4) * 0.9} end
    for _ = 1, 500 do
        for k = 1, m do
            local den = {c[m], 0}
            for q = 1, m do if q ~= k then den = cmul(den, csub(z[k], z[q])) end end
            z[k] = csub(z[k], cdiv(eval(z[k]), den))
        end
    end
    return z
end
-- the modes of the body-axis model (standard signs): x = {beta, p, r, phi}
local function modes(d)
    local A = {
        {d.yv, d.sa, -d.ca, d.gv},
        {d.lb, d.lp, d.lr, 0},
        {d.nb, d.np, d.nr, 0},
        {0, 1, d.ta, 0},
    }
    local ev = roots(charpoly(A), 4)
    local dr, other = nil, {}
    for _, e in ipairs(ev) do
        if e[2] > 0.05 and (not dr or e[2] > dr[2]) then dr = e end
        if math.abs(e[2]) <= 0.05 then other[#other + 1] = e[1] end
    end
    table.sort(other)
    local w = dr and math.sqrt(dr[1] ^ 2 + dr[2] ^ 2) or 0
    return dr and -dr[1] / w or 0, w, dr and 2 * math.pi / dr[2] or 0, other[1] or 0, other[2] or 0
end
local function modestr(z, w, per, roll, spiral)
    return ("zeta %.3f  w %.3f  period %.1f s  roll tau %.2f s  spiral %.3f"):format(z, w, per, -1 / roll, spiral)
end

-- primed <-> unprimed (body axes): L = Ix L' - Ixz N', N = Iz N' - Ixz L'
local function unprime(Lp, Np, I) return I.Ix * Lp - I.Ixz * Np, I.Iz * Np - I.Ixz * Lp end
local function prime(L, N, I)
    local D = I.Ix * I.Iz - I.Ixz ^ 2
    return (I.Iz * L + I.Ixz * N) / D, (I.Ix * N + I.Ixz * L) / D
end

-- non-dimensional body-axis coefficients from primed dimensional ones
local function nondim(d, I, rho, V)
    local q = 0.5 * rho * V * V
    local kb, kr = q * S * B, q * S * B * B / (2 * V)
    local c = {}
    local L, N = unprime(d.lb, d.nb, I); c.Clb, c.Cnb = L / kb, N / kb
    L, N = unprime(d.lp, d.np, I); c.Clp, c.Cnp = L / kr, N / kr
    L, N = unprime(d.lr, d.nr, I); c.Clr, c.Cnr = L / kr, N / kr
    L, N = unprime(d.ldr, d.ndr, I); c.Cldr, c.Cndr = L / kb, N / kb
    c.Cyb = d.yv * I.m * V / (q * S)
    return c
end
-- and back, primed dimensional at another condition with another inertia
local function dimen(c, I, rho, V, a)
    local q = 0.5 * rho * V * V
    local kb, kr = q * S * B, q * S * B * B / (2 * V)
    local d = {}
    d.lb, d.nb = prime(c.Clb * kb, c.Cnb * kb, I)
    d.lp, d.np = prime(c.Clp * kr, c.Cnp * kr, I)
    d.lr, d.nr = prime(c.Clr * kr, c.Cnr * kr, I)
    d.yv = c.Cyb * q * S / (I.m * V)
    local ar = math.rad(a)
    d.sa, d.ca, d.gv, d.ta = math.sin(ar), math.cos(ar), G * math.cos(ar) / V, math.tan(ar)
    return d
end

local KEYS = {"Cyb", "Clb", "Cnb", "Clp", "Cnp", "Clr", "Cnr", "Cndr"}
local function row(label, c)
    local t = {}
    for _, k in ipairs(KEYS) do t[#t + 1] = ("%7.3f"):format(c[k]) end
    return ("%-22s %s"):format(label, table.concat(t, " "))
end
print(("%-22s %s"):format("", "    Cyb     Clb     Cnb     Clp     Cnp     Clr     Cnr    Cndr  (body axes, per rad, S 5500 ft2, b 195.68 ft)"))

-- the -100's own modes from Table IX-8 (a check against Table IX-9)
local C100 = {}
for _, n in ipairs({1, 3, 5, 6, 7, 8, 9, 10}) do
    local f = FC[n]
    local rho, a = isa(f.h)
    local V = f.M * a
    local I = I100[f.I]
    C100[n] = nondim(f, I, rho, V)
    local ar = math.rad(f.a)
    local z, w, per, roll, spiral = modes({yv = f.yv, sa = math.sin(ar), ca = math.cos(ar), gv = G * math.cos(ar) / V, ta = math.tan(ar),
        lb = f.lb, lp = f.lp, lr = f.lr, nb = f.nb, np = f.np, nr = f.nr})
    print(row(("-100 FC%d %dK M%.2f"):format(n, f.h / 1000, f.M), C100[n]) .. ("   %s  (IX-9 zeta %s)"):format(modestr(z, w, per, roll, spiral), f.zeta and ("%.4f"):format(f.zeta) or "-"))
end
print()

for _, x in ipairs(XP) do
    local rho, a = isa(x.h)
    local I = {m = x.m, Ix = (x.ix or UNIT.Ix) * x.m, Iz = (x.iz or UNIT.Iz) * x.m, Ixz = 0}
    local sum, n = {}, 0
    local Vm, am = 0, 0
    print(x.name .. (x.ix and ("   (inertia measured: %.1f roll, %.1f yaw m2 a unit of mass)"):format(x.ix, x.iz)
        or "   (inertia: acf_J*_unitmass, not measured)"))
    for i, r in ipairs(x.runs) do
        local alpha = math.deg(math.asin(-r.bp))
        -- standard signs: beta and the rudder the other way
        local d = {yv = r.bb, lb = -r.lb, nb = -r.nb, lp = r.lp, np = r.np, lr = r.lr, nr = r.nr, ldr = -r.ld, ndr = -r.nd}
        local c = nondim(d, I, rho, r.V)
        local z, w, per, roll, spiral = modes({yv = r.bb, sa = -r.bp, ca = r.br, gv = -r.bphi, ta = math.tan(math.rad(alpha)),
            lb = d.lb, lp = d.lp, lr = d.lr, nb = d.nb, np = d.np, nr = d.nr})
        print(row(("  X-Plane %s M%.3f a%.1f"):format(i == 1 and "R" or "L", r.V / a, alpha), c) .. "   " .. modestr(z, w, per, roll, spiral))
        for _, k in ipairs(KEYS) do sum[k] = (sum[k] or 0) + c[k] end
        n, Vm, am = n + 1, Vm + r.V, am + alpha
    end
    for _, k in ipairs(KEYS) do sum[k] = sum[k] / n end
    Vm, am = Vm / n, am / n
    print(row("  X-Plane mean", sum))
    -- the -100 at the nearest condition(s), Mach-interpolated
    local ref
    if #x.fc == 1 then ref = C100[x.fc[1]]
    else
        local f1, f2 = FC[x.fc[1]], FC[x.fc[2]]
        local t = math.max(0, math.min(1, (Vm / a - f1.M) / (f2.M - f1.M)))
        ref = {}
        for _, k in ipairs(KEYS) do ref[k] = C100[x.fc[1]][k] * (1 - t) + C100[x.fc[2]][k] * t end
    end
    print(row("  -100 (body)", ref))
    local rat = {}
    for _, k in ipairs(KEYS) do rat[k] = sum[k] / ref[k] end
    print(row("  X-Plane / -100", rat))
    -- the -100's aero on X-Plane's inertia (no Ixz) at X-Plane's condition and alpha
    local d = dimen(ref, I, rho, Vm, am)
    print("  -100 aero, X-Plane inertia and condition: " .. modestr(modes(d)))
    -- and with the -100's own inertia scaled to X-Plane's weight
    local Ir = I100[FC[x.fc[1]].I]
    local k = x.m / Ir.m
    local d2 = dimen(ref, {m = x.m, Ix = Ir.Ix * k, Iz = Ir.Iz * k, Ixz = Ir.Ixz * k}, rho, Vm, am)
    print("  -100 aero, -100 inertia per kg:           " .. modestr(modes(d2)))
    print()
end

-- which terms move the Dutch roll: X-Plane's mean coefficients with one
-- (or a few) replaced by the -100's, on X-Plane's inertia and condition
print("sensitivity: X-Plane's mean coefficients, some replaced by the -100's")
local SETS = {
    {}, {"Cnb"}, {"Cnp"}, {"Clp"}, {"Clb"}, {"Clr"}, {"Cnr"}, {"Cyb"},
    {"Cnb", "Cnp"}, {"Cnb", "Clb"}, {"Cnb", "Cnp", "Clb"}, {"Cnb", "Cnp", "Clp"},
    {"Cnb", "Cnp", "Clb", "Clp"}, {"Cnb", "Cnp", "Clb", "Clp", "Clr", "Cnr", "Cyb"},
}
for _, x in ipairs(XP) do
    local rho, a = isa(x.h)
    local I = {m = x.m, Ix = (x.ix or UNIT.Ix) * x.m, Iz = (x.iz or UNIT.Iz) * x.m, Ixz = 0}
    local mean, n, Vm, am = {}, 0, 0, 0
    for _, r in ipairs(x.runs) do
        local d = {yv = r.bb, lb = -r.lb, nb = -r.nb, lp = r.lp, np = r.np, lr = r.lr, nr = r.nr, ldr = -r.ld, ndr = -r.nd}
        local c = nondim(d, I, rho, r.V)
        for _, k in ipairs(KEYS) do mean[k] = (mean[k] or 0) + c[k] end
        n, Vm, am = n + 1, Vm + r.V, am + math.deg(math.asin(-r.bp))
    end
    for _, k in ipairs(KEYS) do mean[k] = mean[k] / n end
    Vm, am = Vm / n, am / n
    local ref
    if #x.fc == 1 then ref = C100[x.fc[1]]
    else
        local f1, f2 = FC[x.fc[1]], FC[x.fc[2]]
        local t = math.max(0, math.min(1, (Vm / a - f1.M) / (f2.M - f1.M)))
        ref = {}
        for _, k in ipairs(KEYS) do ref[k] = C100[x.fc[1]][k] * (1 - t) + C100[x.fc[2]][k] * t end
    end
    print(x.name)
    for _, set in ipairs(SETS) do
        local c = {}
        for _, k in ipairs(KEYS) do c[k] = mean[k] end
        for _, k in ipairs(set) do c[k] = ref[k] end
        local z, w, per, roll, spiral = modes(dimen(c, I, rho, Vm, am))
        print(("  %-34s zeta %.3f  period %.1f s  roll tau %.2f s  spiral %.3f"):format(#set == 0 and "X-Plane (mean)" or table.concat(set, "+"), z, per, -1 / roll, spiral))
    end
end
