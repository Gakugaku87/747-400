-- Run from the repository root with LuaJIT:
--   luajit tests/flight/tools/fin_elements.lua <session.csv> <t0> <t1> [t0 t1 ...] [rud=8,16,24] [acf=file] [fin=croot,ctip,semilen] [crat=r1,t1,r2,t2] [coef=1]
-- The fin's ten elements as X-Plane's flight model has them (the recorder's
-- v16 columns fin_a0..9 and fin_cl0..9: sim/flightmodel/parts/alpha_el and
-- cl_el_raw of part 19, the vertical stabilizer 2, root to tip; 2026-12-04,
-- GAP N19-AERO-05: docs/overhaul/notes/AERO.md §3.33). Over X-Plane's time
-- t0..t1 (several ranges as one), for each element the least squares of
--   cl = c0 + slope * alpha + part * rudder
-- with the element's own rudder as the flight model has it (xrud_lwr on
-- elements 0-3, xrud_upr on 4-8, none on 9: the acf's _wing/11/_rudd1 and
-- _rudd2). It prints the lift slope (a degree), the rudder's part (a degree
-- of rudder), their ratio (the angle of attack a degree of rudder is worth)
-- beside the element's chord ratio (acf/_rudd1_cratR.._cratT, _rudd2_...,
-- read from the custom acf with the fin's shape: acf=, fin= and crat= for a
-- record flown with another fin) and the thin airfoil's value for it, then the fin's
-- sums on the airplane's reference (S 5,500 ft2): the side force a radian of
-- the fin's angle of attack and a radian of rudder, as the elements' lift
-- coefficients on the free stream's dynamic pressure would give them (to set
-- beside latdir_fit.lua's Cy_dr: what X-Plane does after cl_el_raw shows as
-- the ratio).
-- rud=k1,k2,..: the rudder's part as an odd broken line with corners at
-- these angles, the lift at each corner against the first slope (the
-- saturation at large angles).
-- Then where each element is (its angle of attack fitted on the sideslip
-- and the roll and yaw rates: the metres behind and above the centre of
-- gravity) and with the elements' slopes the fin's part of each
-- lateral-directional derivative, what a change of the fin's lift slope
-- alone takes away (coef=1 prints it as a Lua table).
local RAD = math.pi / 180
local path = arg[1]
local ranges, opt = {}, {}
do
    local nums = {}
    for i = 2, #arg do
        local k, v = arg[i]:match("^(%a+)=(.*)$")
        if k then opt[k] = v else nums[#nums + 1] = assert(tonumber(arg[i]), "not a number: " .. arg[i]) end
    end
    assert(path and #nums >= 2 and #nums % 2 == 0, "usage: fin_elements.lua <session.csv> <t0> <t1> [t0 t1 ...] [rud=8,16,24] [crat=r1,t1,r2,t2]")
    for i = 1, #nums, 2 do ranges[#ranges + 1] = {nums[i], nums[i + 1]} end
end
local knots = {}
for k in (opt.rud or ""):gmatch("[^,]+") do knots[#knots + 1] = assert(tonumber(k)) end
table.sort(knots)
-- the fin's shape and the rudders' chord ratios as the custom acf has them
-- now (_wing/11: ten elements along _semilen_SEG at _sweep_design, the
-- chords _Croot to _Ctip; acf/_rudd1_cratR, _cratT, _rudd2_cratR, _cratT).
-- For a record flown with another fin pass acf=<that acf's file>, or
-- fin=croot,ctip,semilen (feet) and crat=r1,t1,r2,t2: the fin until
-- 2026-12-04 was fin=39.8,12.2,46.82 crat=0.28,0.30,0.30,0.10
local fin = {39.8, 12.2, 46.82, 45}
local crat = {0.28, 0.30, 0.30, 0.10}
do
    local f = io.open(opt.acf or "747-400_custom.acf", "rb")
    assert(f or not opt.acf, "no acf file " .. tostring(opt.acf))
    if f then
        local shape = {["_wing/11/_Croot"] = 1, ["_wing/11/_Ctip"] = 2, ["_wing/11/_semilen_SEG"] = 3, ["_wing/11/_sweep_design"] = 4}
        local ratio = {["acf/_rudd1_cratR"] = 1, ["acf/_rudd1_cratT"] = 2, ["acf/_rudd2_cratR"] = 3, ["acf/_rudd2_cratT"] = 4}
        for l in f:lines() do
            local k, v = l:match("^P (%S+) (%S+)")
            if k and shape[k] then fin[shape[k]] = assert(tonumber(v)) end
            if k and ratio[k] then crat[ratio[k]] = assert(tonumber(v)) end
        end
        f:close()
    end
end
local function numbers(text, into)
    local i = 0
    for k in text:gmatch("[^,]+") do i = i + 1; into[i] = assert(tonumber(k), "not a number: " .. k) end
end
if opt.fin then numbers(opt.fin, fin) end
if opt.crat then numbers(opt.crat, crat) end
-- the elements' areas in m2 (the height is the length along the sweep times
-- its cosine)
local S = 5500 * 0.09290304
local AREA, CR = {}, {}
for e = 0, 9 do
    local c0, c1 = fin[1] + (fin[2] - fin[1]) * e / 10, fin[1] + (fin[2] - fin[1]) * (e + 1) / 10
    AREA[e] = (c0 + c1) / 2 * (fin[3] * math.cos(fin[4] * RAD) / 10) * 0.09290304
    -- the chord ratio at the element's middle, along its rudder's span
    if e <= 3 then CR[e] = crat[1] + (crat[2] - crat[1]) * (e + 0.5) / 4
    elseif e <= 8 then CR[e] = crat[3] + (crat[4] - crat[3]) * (e - 4 + 0.5) / 5 end
end
-- thin airfoil: the angle of attack a degree of a plain flap is worth
local function tau(cf)
    local th = math.acos(2 * cf - 1)
    return 1 - (th - math.sin(th)) / math.pi
end

local f = assert(io.open(path, "rb"))
local h, n = {}, 0
for name in f:read("*l"):gmatch("[^,]+") do n = n + 1; h[(name:gsub("\r", ""))] = n end
for _, k in ipairs{"sim_t", "fin_a0", "fin_cl0", "xrud_lwr", "xrud_upr", "beta", "tas"} do
    assert(h[k], "no column " .. k .. " (the recorder's v16)")
end
local rows = {}
for line in f:lines() do
    local c, k = {}, 0
    for v in (line .. ","):gmatch("([^,]*),") do k = k + 1; c[k] = tonumber(v) end
    local t = c[h.sim_t]
    if t and c[h.fin_cl0] and c[h.xrud_lwr] then
        for _, rg in ipairs(ranges) do
            if t >= rg[1] and t <= rg[2] then rows[#rows + 1] = c; break end
        end
    end
end
f:close()
assert(#rows > 40, "too few rows in the ranges")

-- least squares y = x . c (Gauss-Jordan on the normal equations)
local function solve(X, Y)
    local k = #X[1]
    local M = {}
    for i = 1, k do M[i] = {}; for j = 1, k + 1 do M[i][j] = 0 end end
    for r, x in ipairs(X) do
        for i = 1, k do
            M[i][k + 1] = M[i][k + 1] + x[i] * Y[r]
            for j = 1, k do M[i][j] = M[i][j] + x[i] * x[j] end
        end
    end
    for i = 1, k do
        local p = i
        for r = i + 1, k do if math.abs(M[r][i]) > math.abs(M[p][i]) then p = r end end
        M[i], M[p] = M[p], M[i]
        if math.abs(M[i][i]) < 1e-12 then return nil end
        for j = k + 1, i, -1 do M[i][j] = M[i][j] / M[i][i] end
        for r = 1, k do
            if r ~= i and M[r][i] ~= 0 then
                for j = k + 1, i, -1 do M[r][j] = M[r][j] - M[r][i] * M[i][j] end
            end
        end
    end
    local c = {}
    for i = 1, k do c[i] = M[i][k + 1] end
    local ss, sy, syy = 0, 0, 0
    for r, x in ipairs(X) do
        local p = 0
        for i = 1, k do p = p + c[i] * x[i] end
        ss = ss + (Y[r] - p) ^ 2; sy = sy + Y[r]; syy = syy + Y[r] ^ 2
    end
    local tot = syy - sy * sy / #X
    return c, tot > 0 and 1 - ss / tot or 0
end

local beta_lo, beta_hi, tas = 1e9, -1e9, 0
for _, c in ipairs(rows) do
    beta_lo, beta_hi, tas = math.min(beta_lo, c[h.beta]), math.max(beta_hi, c[h.beta]), tas + c[h.tas]
end
print(string.format("%d rows in %d range(s); TAS %.1f m/s, sideslip %.2f..%.2f deg", #rows, #ranges, tas / #rows, beta_lo, beta_hi))
do
    local height, area = fin[3] * math.cos(fin[4] * RAD) * 0.3048, 0
    for e = 0, 9 do area = area + AREA[e] end
    print(string.format("the fin taken: chords %.2f to %.2f ft, %.2f ft along %.0f deg (height %.2f m, area %.1f m2, aspect ratio as a mirrored pair %.3f); rudder chord ratios %.3f to %.3f and %.3f to %.3f",
        fin[1], fin[2], fin[3], fin[4], height, area, 2 * height * height / area, crat[1], crat[2], crat[3], crat[4]))
end
print(" el  area   alpha range      rudder range    R2      slope/deg  rudder/deg  ratio   chord  thin" .. (#knots > 0 and "   the rudder's lift at the corners (of the first slope)" or ""))
local sum_s, sum_d, sum_a, sum_sz, sum_dz = 0, 0, 0, 0, 0
for e = 0, 9 do
    local ca, cc = h["fin_a" .. e], h["fin_cl" .. e]
    local cd = e <= 3 and h.xrud_lwr or (e <= 8 and h.xrud_upr or nil)
    local X, Y = {}, {}
    local alo, ahi, dlo, dhi = 1e9, -1e9, 1e9, -1e9
    for _, c in ipairs(rows) do
        local a, d = c[ca], cd and c[cd] or 0
        local x = {1, a}
        if cd then
            x[3] = d
            for _, k in ipairs(knots) do
                local over = math.abs(d) - k
                x[#x + 1] = over > 0 and (d > 0 and over or -over) or 0
            end
        end
        X[#X + 1], Y[#Y + 1] = x, c[cc]
        alo, ahi, dlo, dhi = math.min(alo, a), math.max(ahi, a), math.min(dlo, d), math.max(dhi, d)
    end
    local moving = cd and (dhi - dlo) > 0.05
    if cd and not moving then for _, x in ipairs(X) do for i = #x, 3, -1 do x[i] = nil end end end
    local c, r2 = solve(X, Y)
    if not c then
        print(string.format("%3d  %5.2f  the regressors do not move apart", e, AREA[e]))
    else
        local s, d = c[2], moving and c[3] or 0
        local line = string.format("%3d  %5.2f  %6.2f..%6.2f  %6.2f..%6.2f  %.4f  %+.5f   %+.5f   %s  %s  %s",
            e, AREA[e], alo, ahi, dlo, dhi, r2, s, d,
            moving and string.format("%+.3f", d / s) or "  -   ",
            CR[e] and string.format("%.3f", CR[e]) or "  -  ",
            CR[e] and string.format("%.3f", tau(CR[e])) or "  -  ")
        if moving and #knots > 0 then
            local dmax = math.max(math.abs(dlo), math.abs(dhi))
            local pts, t = {}, {}
            for _, k in ipairs(knots) do if k < dmax then pts[#pts + 1] = k end end
            pts[#pts + 1] = dmax
            for _, a in ipairs(pts) do
                local v = d * a
                for i, k in ipairs(knots) do if a > k then v = v + c[3 + i] * (a - k) end end
                t[#t + 1] = string.format("%.0f: %+.3f (%.0f %%)", a, v, 100 * v / (d * a))
            end
            line = line .. "   " .. table.concat(t, ", ")
        end
        print(line)
        sum_s, sum_d, sum_a = sum_s + s * AREA[e], sum_d + d * AREA[e], sum_a + AREA[e]
    end
end
print(string.format("the fin (%.1f m2): slope %.5f a degree (mean), on S 5,500 ft2 a radian: %.3f of the fin's angle of attack, %.3f of the rudders (the rudders' angle of attack for a degree: %.3f)",
    sum_a, sum_s / sum_a, sum_s / RAD / S, sum_d / RAD / S, sum_s ~= 0 and sum_d / sum_s or 0))

-- where each element is: its angle of attack on the sideslip and the roll
-- and yaw rates (the usual signs: the wind from the right plus),
--   alpha = k (beta + p z / V - r l / V)
-- l behind and z above the centre of gravity (body axes); then the fin's
-- part of each derivative from the elements' slopes (S 5,500 ft2, b 195.68
-- ft, a radian): what a change of the fin's lift slope alone takes away
local B = 195.68 * 0.3048
if h.p and h.r then
    print(" el   alpha/beta   behind m   above m   R2")
    local F = {Cyb = 0, Clb = 0, Cnb = 0, Clp = 0, Cnp = 0, Clr = 0, Cnr = 0, Cyp = 0, Cyr = 0}
    local ok = true
    for e = 0, 9 do
        local ca, cc = h["fin_a" .. e], h["fin_cl" .. e]
        local X, Y, X2, Y2 = {}, {}, {}, {}
        for _, c in ipairs(rows) do
            local v = c[h.tas]
            X[#X + 1] = {1, -c[h.beta], c[h.p] * RAD * B / (2 * v) / RAD, c[h.r] * RAD * B / (2 * v) / RAD}
            Y[#Y + 1] = c[ca]
        end
        local c, r2 = solve(X, Y)
        if not c or math.abs(c[2]) < 0.1 then ok = false; print(string.format("%3d  not enough motion", e)); break end
        local k, z, l = c[2], c[3] / c[2] * B / 2, -c[4] / c[2] * B / 2
        print(string.format("%3d   %+.4f     %6.2f    %6.2f    %.4f", e, k, l, z, r2))
        -- the element's slope again (cl on alpha and its rudder)
        local cd = e <= 3 and h.xrud_lwr or (e <= 8 and h.xrud_upr or nil)
        for _, cw in ipairs(rows) do
            local x = {1, cw[ca]}
            if cd then x[3] = cw[cd] end
            X2[#X2 + 1], Y2[#Y2 + 1] = x, cw[cc]
        end
        local c2 = solve(X2, Y2)
        if not c2 then
            for _, x in ipairs(X2) do x[3] = nil end
            c2 = solve(X2, Y2)
        end
        local a = c2[2] / RAD * AREA[e] / S * k
        F.Cyb = F.Cyb - a; F.Cnb = F.Cnb + a * l / B; F.Clb = F.Clb - a * z / B
        F.Cnr = F.Cnr - a * 2 * l * l / (B * B); F.Cnp = F.Cnp + a * 2 * l * z / (B * B)
        F.Clr = F.Clr + a * 2 * l * z / (B * B); F.Clp = F.Clp - a * 2 * z * z / (B * B)
        F.Cyr = F.Cyr + a * 2 * l / B; F.Cyp = F.Cyp - a * 2 * z / B
    end
    if ok then
        print(string.format("the fin's part (body axes, a radian): Cyb %.3f  Clb %.3f  Cnb %.3f  Clp %.3f  Cnp %.3f  Clr %.3f  Cnr %.3f  Cyp %.3f  Cyr %.3f",
            F.Cyb, F.Clb, F.Cnb, F.Clp, F.Cnp, F.Clr, F.Cnr, F.Cyp, F.Cyr))
        if opt.coef then
            print(string.format("return {Cyb = %.4f, Clb = %.4f, Cnb = %.4f, Clp = %.4f, Cnp = %.4f, Clr = %.4f, Cnr = %.4f, Cyp = %.4f, Cyr = %.4f, slope = %.5f, Cydr = %.4f}",
                F.Cyb, F.Clb, F.Cnb, F.Clp, F.Cnp, F.Clr, F.Cnr, F.Cyp, F.Cyr, sum_s / sum_a, sum_d / RAD / S))
        end
    end
end
