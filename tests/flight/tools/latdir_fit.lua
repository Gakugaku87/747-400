-- Run from the repository root with LuaJIT:
--   luajit tests/flight/tools/latdir_fit.lua <session.csv> <t0> <t1> [t0 t1 ...]
-- The lateral-directional derivatives of X-Plane's flight model, fitted on
-- the aerodynamic roll and yaw moments and the side force themselves (the
-- recorder's v15 columns l_aero, n_aero, fside_aero and the control
-- surfaces as the flight model has them; 2026-12-04, GAP N19-AERO-05:
-- docs/overhaul/notes/AERO.md §3.33). Over X-Plane's time t0..t1 (several
-- ranges are fitted as one):
--   Cl, Cn = moment / (q S b), Cy = side force / (q S)
--     = c0 + c_beta beta + c_p (p b / 2V) + c_r (r b / 2V) + c_dr rudder
--       + c_ai inboard ailerons + c_ao outboard ailerons + c_sp spoilers
-- with S 5,500 ft2 and b 195.68 ft (the 747-100's reference, as
-- tests/tools/dr_compare_100.lua), q from the true airspeed and the standard
-- atmosphere's density at the altimeter's altitude (the measures fly in
-- ISA). No inertia and no differentiating come into it, the yaw dampers'
-- and the A/P's surfaces are in the regressors, so any window with enough
-- motion can be fitted (tests/tools/yd_design.lua fits the accelerations
-- on the pilot's inputs). A window with only a free Dutch roll cannot tell
-- the roll rate's part from the yaw rate's (beta, p and r are then two
-- signals): take the rudder's and the wheel's doublets together. The
-- standard errors printed show it (they are optimistic: the residuals are
-- not white).
-- Output: body axes, a radian, the usual signs (beta: wind from the right
-- plus; rudder: trailing edge left plus, so Cn_dr is minus; X-Plane's beta
-- and rudders are the other way). The roll controls: positive rolls right
-- (inboard and outboard: (left - right) / 2 of the trailing edge down
-- angles; spoilers: the right panels' sum minus the left's, a radian of
-- the sum).
-- Options (after the ranges):
--   rud=k1,k2,..  the rudder's part as an odd broken line with corners at
--                 these angles (degrees): the yaw and the side force at
--                 each corner and at the largest angle against the first
--                 slope (the rudder's saturation: large pedal doublets)
--   name=...      the label of the "return" line
--   coef=1        prints a Lua table of the coefficients ("return {...}":
--                 tests/tools/dr_fits.lua reads it; with inertia=1 also
--                 ix and iz, the inertia a unit of mass in m2)
--   inertia=1     also fits the total moments on the roll and yaw
--                 accelerations (X-Plane's inertia; needs motion). It is
--                 not acf_J*_unitmass times the mass: the fuel and the
--                 payload count at their places
--   no=p,sp,...   leaves regressors out (b, p, r, dr, ai, ao, sp)
--   surf=1        the rudder from the surfaces' positions (the recorder's
--                 rud_lwr and rud_upr: the pedals, the trim and the yaw
--                 dampers) in place of the flight model's angles. The
--                 correction for the roll and yaw rates (2026-12-05,
--                 B747.45.aero_corr_model.lua's rud_rate: notes/AERO.md
--                 §3.33) adds its degrees to the flight model's angles
--                 only: with surf=1 its yaw moment (and the roll moment
--                 and side force with it) is in Cn_p and Cn_r, the
--                 airplane as it flies; without, X-Plane's own
local S, B = 5500 * 0.09290304, 195.68 * 0.3048
local RAD = math.pi / 180
local path = arg[1]
local ranges, opt = {}, {}
do
    local nums = {}
    for i = 2, #arg do
        local k, v = arg[i]:match("^(%a+)=(.*)$")
        if k then opt[k] = v else nums[#nums + 1] = assert(tonumber(arg[i]), "not a number: " .. arg[i]) end
    end
    assert(path and #nums >= 2 and #nums % 2 == 0, "usage: latdir_fit.lua <session.csv> <t0> <t1> [t0 t1 ...] [rud=8,16,24] [name=...] [coef=1] [inertia=1] [no=...] [surf=1]")
    for i = 1, #nums, 2 do ranges[#ranges + 1] = {nums[i], nums[i + 1]} end
end
local skip = {}
for k in (opt.no or ""):gmatch("[^,]+") do skip[k] = true end
local knots = {}
for k in (opt.rud or ""):gmatch("[^,]+") do knots[#knots + 1] = assert(tonumber(k)) end
table.sort(knots)

local f = assert(io.open(path, "rb"))
local h, n = {}, 0
for name in f:read("*l"):gmatch("[^,]+") do n = n + 1; h[(name:gsub("\r", ""))] = n end
-- the rudders' columns: the flight model's angles, or (surf=1) the surfaces' positions
local RUD_L, RUD_U = "xrud_lwr", "xrud_upr"
if opt.surf == "1" then RUD_L, RUD_U = "rud_lwr", "rud_upr" end
for _, k in ipairs{"sim_t", "alt", "tas", "beta", "p", "r", "alpha", "l_aero", "n_aero", "fside_aero", "xrud_lwr", "xrud_upr", RUD_L, RUD_U} do
    assert(h[k], "no column " .. k .. " (the recorder's v15)")
end
local rows = {}
for line in f:lines() do
    local c, k = {}, 0
    for v in (line .. ","):gmatch("([^,]*),") do k = k + 1; c[k] = tonumber(v) end
    local t = c[h.sim_t]
    if t and c[h.n_aero] and c[h[RUD_L]] and (c[h.tas] or 0) > 30 then
        for _, rg in ipairs(ranges) do
            if t >= rg[1] and t <= rg[2] then rows[#rows + 1] = c; break end
        end
    end
end
f:close()
assert(#rows > 40, "too few rows in the ranges")

local function isa(ft)
    local m = ft * 0.3048
    local T, p
    if m <= 11000 then T = 288.15 - 0.0065 * m; p = 101325 * (T / 288.15) ^ 5.25588
    else T = 216.65; p = 22632.06 * math.exp(-9.80665 * (m - 11000) / (287.053 * T)) end
    return p / (287.053 * T), math.sqrt(1.4 * 287.053 * T)
end

-- the regressors of a row, the usual signs, radians
local function col(c, name) return h[name] and c[h[name]] or nil end
local function sum(c, names)
    local s = 0
    for _, k in ipairs(names) do
        local v = col(c, k)
        if v == nil then return nil end
        s = s + v
    end
    return s
end
local REG = {
    {"b", "beta", function(c) return -c[h.beta] * RAD end},
    {"p", "p b/2V", function(c) return c[h.p] * RAD * B / (2 * c[h.tas]) end},
    {"r", "r b/2V", function(c) return c[h.r] * RAD * B / (2 * c[h.tas]) end},
    {"dr", "rudder", function(c) return -(c[h[RUD_L]] + c[h[RUD_U]]) / 2 * RAD end},
    {"ai", "inboard ail", function(c)
        local l, r = col(c, "xail_li"), col(c, "xail_ri")
        return l and r and (l - r) / 2 * RAD or nil end},
    {"ao", "outboard ail", function(c)
        local l, r = col(c, "xail_lo"), col(c, "xail_ro")
        return l and r and (l - r) / 2 * RAD or nil end},
    {"sp", "spoilers", function(c)
        local l = sum(c, {"xspl_1", "xspl_3", "xspl_4", "xspl_5"})
        local r = sum(c, {"xspl_8", "xspl_9", "xspl_10", "xspl_12"})
        return l and r and (r - l) * RAD or nil end},
}
-- the rudder's broken line: sign(d) max(0, |d| - knot) for each corner
for _, k in ipairs(knots) do
    REG[#REG + 1] = {"dr" .. k, "rudder > " .. k, function(c)
        local d = -(c[h[RUD_L]] + c[h[RUD_U]]) / 2
        local a = math.abs(d) - k
        return a > 0 and (d > 0 and a or -a) * RAD or 0 end, true}
end

-- the data: outputs and regressors; regressors that do not move are left out
local data = {}
local st = {alt = 0, tas = 0, alpha = 0, q = 0, mach = 0, ias = 0, w = 0, lift = 0}
for _, c in ipairs(rows) do
    local rho, a = isa(c[h.alt])
    local v = c[h.tas]
    local qs = 0.5 * rho * v * v * S
    local d = {y = {c[h.l_aero] / (qs * B), c[h.n_aero] / (qs * B), c[h.fside_aero] / qs}, x = {}}
    for i, rg in ipairs(REG) do d.x[i] = rg[3](c) end
    data[#data + 1] = d
    st.alt, st.tas, st.alpha, st.q, st.mach = st.alt + c[h.alt], st.tas + v, st.alpha + c[h.alpha], st.q + qs / S, st.mach + v / a
    st.ias = st.ias + (col(c, "ias") or 0); st.w = st.w + (col(c, "weight") or 0)
    st.lift = st.lift + (col(c, "fnrml_aero") or 0) / qs
end
for k, v in pairs(st) do st[k] = v / #data end
local use, lo, hi = {}, {}, {}
for i, rg in ipairs(REG) do
    local ok, s, ss = not skip[rg[1]], 0, 0
    for _, d in ipairs(data) do
        local v = d.x[i]
        if v == nil then ok = false; break end
        s, ss = s + v, ss + v * v
        lo[i], hi[i] = math.min(lo[i] or v, v), math.max(hi[i] or v, v)
    end
    -- moving: a spread of at least 0.02 degree (0.0002 for the rates' b/2V)
    if ok then
        local sd = math.sqrt(math.max(0, ss / #data - (s / #data) ^ 2))
        if sd < ((rg[1] == "p" or rg[1] == "r") and 2e-6 or 3.5e-4) then ok = false end
    end
    if ok then use[#use + 1] = i end
end

-- least squares with a constant; the columns scaled to their largest value
local function fit(yi)
    local k = #use + 1
    local sc = {1}
    for j, i in ipairs(use) do sc[j + 1] = math.max(math.abs(lo[i]), math.abs(hi[i])) end
    local M, b = {}, {}
    for i = 1, k do M[i] = {}; b[i] = 0; for j = 1, 2 * k do M[i][j] = (j == k + i) and 1 or 0 end end
    local ys, yy = 0, 0
    local xr = {}
    for _, d in ipairs(data) do
        xr[1] = 1
        for j, i in ipairs(use) do xr[j + 1] = d.x[i] / sc[j + 1] end
        local y = d.y[yi]
        for i = 1, k do
            b[i] = b[i] + xr[i] * y
            for j = 1, k do M[i][j] = M[i][j] + xr[i] * xr[j] end
        end
        ys, yy = ys + y, yy + y * y
    end
    -- Gauss-Jordan: the inverse of the normal matrix beside it
    for i = 1, k do
        local p = i
        for r = i + 1, k do if math.abs(M[r][i]) > math.abs(M[p][i]) then p = r end end
        M[i], M[p] = M[p], M[i]
        local piv = M[i][i]
        assert(math.abs(piv) > 1e-12, "the regressors are dependent: leave one out (no=...)")
        for j = 1, 2 * k do M[i][j] = M[i][j] / piv end
        for r = 1, k do
            if r ~= i then
                local fct = M[r][i]
                if fct ~= 0 then for j = 1, 2 * k do M[r][j] = M[r][j] - fct * M[i][j] end end
            end
        end
    end
    local x = {}
    for i = 1, k do
        local s = 0
        for j = 1, k do s = s + M[i][k + j] * b[j] end
        x[i] = s
    end
    local ss = 0
    for _, d in ipairs(data) do
        local p = x[1]
        for j, i in ipairs(use) do p = p + x[j + 1] * d.x[i] / sc[j + 1] end
        ss = ss + (d.y[yi] - p) ^ 2
    end
    local mean = ys / #data
    local tot = yy - #data * mean * mean
    local s2 = ss / math.max(1, #data - k)
    local c, se = {c0 = x[1]}, {}
    for j, i in ipairs(use) do
        c[REG[i][1]] = x[j + 1] / sc[j + 1]
        se[REG[i][1]] = math.sqrt(math.max(0, s2 * M[j + 1][k + j + 1])) / sc[j + 1]
    end
    return c, se, tot > 0 and 1 - ss / tot or 0, math.sqrt(ss / #data)
end

print(string.format("%d rows in %d range(s); mean: %.0f ft, TAS %.1f m/s, M %.3f, IAS %.0f kt, alpha %.2f deg, q %.0f Pa, %.1f t, CL %.3f",
    #data, #ranges, st.alt, st.tas, st.mach, st.ias, st.alpha, st.q, st.w / 1000, st.lift))
do
    local t = {}
    for _, i in ipairs(use) do
        local rate = REG[i][1] == "p" or REG[i][1] == "r"
        t[#t + 1] = string.format(rate and "%s %.4f..%.4f" or "%s %.2f..%.2f", REG[i][2], lo[i] / (rate and 1 or RAD), hi[i] / (rate and 1 or RAD))
    end
    print("ranges (degrees; the rates as b/2V radians): " .. table.concat(t, ", "))
end
local NAMES = {"Cl", "Cn", "Cy"}
local res = {}
for yi = 1, 3 do
    local c, se, r2, rms = fit(yi)
    res[yi] = c
    local t = {}
    for _, i in ipairs(use) do
        local k = REG[i][1]
        t[#t + 1] = string.format("%s %+.4f (%.4f)", k, c[k], se[k])
    end
    print(string.format("%s: R2 %.4f, rms %.5f, c0 %+.5f | %s", NAMES[yi], r2, rms, c.c0, table.concat(t, "  ")))
end
local l, nn, y = res[1], res[2], res[3]
local function v(c, k) return c[k] or 0 end
print(string.format("body axes, a radian: Cyb %.3f  Clb %.3f  Cnb %.3f  Clp %.3f  Cnp %.3f  Clr %.3f  Cnr %.3f  Cldr %.4f  Cndr %.4f  Cydr %.3f",
    v(y, "b"), v(l, "b"), v(nn, "b"), v(l, "p"), v(nn, "p"), v(l, "r"), v(nn, "r"), v(l, "dr"), v(nn, "dr"), v(y, "dr")))
if y.dr and y.dr ~= 0 and nn.dr then
    print(string.format("the rudder: yaw arm %.1f m behind and %.1f m above the centre of gravity (Cn_dr, Cl_dr over Cy_dr times b)",
        -nn.dr / y.dr * B, v(l, "dr") / y.dr * B))
end
if l.ai or l.ao or l.sp then
    print(string.format("roll controls (a radian, rolls right plus): inboard Cl %.4f Cn %.4f, outboard Cl %.4f Cn %.4f, spoilers (the sum of a side) Cl %.4f Cn %.4f",
        v(l, "ai"), v(nn, "ai"), v(l, "ao"), v(nn, "ao"), v(l, "sp"), v(nn, "sp")))
end
if #knots > 0 then
    -- the broken line's value at an angle (degrees), for an output
    local dmax = math.max(math.abs(lo[4] or 0), math.abs(hi[4] or 0)) / RAD
    local pts = {}
    for _, k in ipairs(knots) do if k < dmax then pts[#pts + 1] = k end end
    pts[#pts + 1] = dmax
    for _, c in ipairs{{nn, "Cn"}, {y, "Cy"}, {l, "Cl"}} do
        local t = {}
        for _, a in ipairs(pts) do
            local s = v(c[1], "dr") * a * RAD
            for _, k in ipairs(knots) do if a > k then s = s + v(c[1], "dr" .. k) * (a - k) * RAD end end
            t[#t + 1] = string.format("%.1f deg: %+.4f (%.0f %%)", a, s, v(c[1], "dr") ~= 0 and 100 * s / (v(c[1], "dr") * a * RAD) or 0)
        end
        print(string.format("the rudder's %s (of the first slope): %s", c[2], table.concat(t, ", ")))
    end
end
if opt.inertia then
    -- L = Ix p' - Ixz r', N = Iz r' - Ixz p' (the products with the pitch
    -- rate left out: small in these windows)
    assert(h.l_total and h.n_total and h.p_dot and h.r_dot, "no total moments or accelerations (the recorder's v15)")
    local function two(yk, ak, bk)
        local saa, sab, sbb, say, sby = 0, 0, 0, 0, 0
        for _, c in ipairs(rows) do
            local a, b2, yv = c[h[ak]] * RAD, c[h[bk]] * RAD, c[h[yk]]
            saa, sab, sbb, say, sby = saa + a * a, sab + a * b2, sbb + b2 * b2, say + a * yv, sby + b2 * yv
        end
        local det = saa * sbb - sab * sab
        return (say * sbb - sby * sab) / det, (sby * saa - say * sab) / det
    end
    local ix, ixz1 = two("l_total", "p_dot", "r_dot")
    local iz, ixz2 = two("n_total", "r_dot", "p_dot")
    local m = st.w > 0 and st.w or 1
    opt.ix, opt.iz = ix / m, iz / m
    print(string.format("inertia from the total moments: Ix %.3fe6, Iz %.3fe6 kg m2 (a unit of mass %.2f, %.2f m2), Ixz %.3fe6 (roll) %.3fe6 (yaw)",
        ix / 1e6, iz / 1e6, ix / m, iz / m, -ixz1 / 1e6, -ixz2 / 1e6))
end
if opt.coef then
    print(string.format('return {name = "%s", h = %.1f, m = %.1f, V = %.2f, alpha = %.3f, Cyb = %.4f, Clb = %.4f, Cnb = %.4f, Clp = %.4f, Cnp = %.4f, Clr = %.4f, Cnr = %.4f, Cldr = %.4f, Cndr = %.4f, Cydr = %.4f, Cyp = %.4f, Cyr = %.4f%s}',
        opt.name or "", st.alt, st.w, st.tas, st.alpha, v(y, "b"), v(l, "b"), v(nn, "b"), v(l, "p"), v(nn, "p"), v(l, "r"), v(nn, "r"), v(l, "dr"), v(nn, "dr"), v(y, "dr"), v(y, "p"), v(y, "r"),
        opt.ix and string.format(", ix = %.3f, iz = %.3f", opt.ix, opt.iz) or ""))
end
