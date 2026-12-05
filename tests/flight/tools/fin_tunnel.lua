-- Run from the repository root with LuaJIT:
--   luajit tests/flight/tools/fin_tunnel.lua <run dir of aero_fin_tunnel> [acf=file] [fin=croot,ctip,semilen[,sweep]] [vmin=20]
-- The "wind tunnel on the ground" (tests/flight/measure/aero_fin_tunnel.json;
-- 2026-12-05, GAP N19-AERO-05: docs/overhaul/notes/AERO.md §3.33). The
-- airplane stands still in a 70 kt wind that is turned step by step, so
-- every frame of the record is a static point: no rates, no inertia.
-- X-Plane's wind at the ground is gusty even with the turbulence set to 0
-- (about +-2 deg and +-1 m/s within seconds, and not the same at the fin as
-- at the nose), so nothing is read from single frames or from the wind's
-- set direction: the fin's lift is fitted to its own elements' angle of
-- attack, and the airplane's forces to the fin's lift and the sideslip.
-- Printed, from the recorder's v15 and v16 columns:
--   1. the fin's lift curve with the rudders at 0: the slope and the means
--      in bins of its angle, to and past the stall. The slope is the sum of
--      the lift coefficients over the sum of the angles, up to 12 deg (each
--      with the angle's sign). A least squares line with a constant came
--      out 6 % apart on two runs of one acf (0.0623 and 0.0586 a degree,
--      2026-12-05: the elements' angles move with the gusts frame by frame
--      and an element's lift is not its own angle's alone), the sums 0.4 %
--      apart; the line's slope is still printed beside it
--   2. the rudders: by rudder angle, the fin's lift coefficient with its
--      angle of attack's part taken out, against the first step's slope
--      (the saturation), the full deflections visit by visit, and the same
--      at the sideslips of 30, 20 and 10 deg
--   3. the airplane: Cy, Cn, Cl fitted to the fin's lift and the sideslip,
--      the rudders' full deflection as coefficients, the sideslip sweep in
--      bins. What a unit of the fin's lift gives the airplane comes from the
--      pedal steps (the fin's lift moves there without the sideslip), so it
--      is the RUDDERS' lift: its Cn over its Cy is the rudders' arm. X-Plane
--      adds a moment with a control surface's lift
--      (sim/flightmodel2/wing/elements/element_cm_addition), so that lift
--      acts about half a chord behind the quarter chord line, where the
--      sideslip's lift acts (the elements' places: fin_elements.lua on a
--      flight). The totals a radian of sideslip scatter about 5 % from run
--      to run (the sideslip is the centre of gravity's and the gusts are not
--      the same along the airplane: the fit on it comes out low by a share
--      that changes with the wind): compare two fins' sideslip derivatives
--      in flight (latdir_fit.lua), not here.
--   4. the fin's drag: with the recorder's v17 (fin_nrml, fin_axil: the
--      fin's own forces) its drag coefficient against its lift squared and
--      the drag area at no lift, the rudders' own drag by angle, and the
--      fin's force over the elements' lift coefficient; else the airplane's
--      axial force against the fin's lift squared (the rudders' steps)
--   5. the rudders' root chord ratios written one after another
-- Coefficients on S 5,500 ft2 and b 195.68 ft (as latdir_fit.lua), the
-- dynamic pressure from the true airspeed and the sea level standard
-- density. Sideslip: the wind from the right plus. Rudder: trailing edge
-- left plus. Cn nose right plus, Cy to the right plus (as latdir_fit.lua's
-- output). The fin's angle of attack and lift: plus with the wind from the
-- LEFT, the lift to the right (so that a plus rudder adds plus lift); its
-- lift coefficient is the ten elements' mean by area, on the fin's own area.
--   acf=, fin=: the fin's planform for the elements' areas (default: the
--      custom acf's of now; a record flown with another fin needs them)
--   vmin: frames under this true airspeed (m/s) are left out
local S, B, RHO = 5500 * 0.09290304, 195.68 * 0.3048, 1.225
local run = arg[1]
local opt = {}
for i = 2, #arg do
    local k, v = arg[i]:match("^(%a+)=(.*)$")
    assert(k, "bad argument " .. arg[i])
    opt[k] = v
end
assert(run, "usage: fin_tunnel.lua <run dir> [acf=file] [fin=croot,ctip,semilen[,sweep]] [vmin=20]")
local VMIN = tonumber(opt.vmin or 20)

-- the fin's planform (ft): the elements' areas are the weights of the mean
local fin = {39.8, 12.2, 46.82, 45}       -- root and tip chords, the length along the swept line (ft), the sweep (deg)
do
    local f = io.open(opt.acf or "747-400_custom.acf", "rb")
    assert(f or not opt.acf, "no acf file " .. tostring(opt.acf))
    if f then
        local key = {["_wing/11/_Croot"] = 1, ["_wing/11/_Ctip"] = 2, ["_wing/11/_semilen_SEG"] = 3, ["_wing/11/_sweep_design"] = 4}
        for l in f:lines() do
            local k, v = l:match("^P (%S+) (%S+)")
            if k and key[k] then fin[key[k]] = assert(tonumber(v)) end
        end
        f:close()
    end
    if opt.fin then
        local n = 0
        for v in opt.fin:gmatch("[^,]+") do n = n + 1; fin[n] = assert(tonumber(v)) end
        assert(n == 3 or n == 4, "fin=croot,ctip,semilen[,sweep]")
    end
end
local W, wsum = {}, 0
for e = 0, 9 do
    W[e] = fin[1] + (fin[2] - fin[1]) * (e + 0.5) / 10
    wsum = wsum + W[e]
end
local HFIN = fin[3] * math.cos(math.rad(fin[4]))            -- the fin's height, ft
local SFIN = (fin[1] + fin[2]) / 2 * HFIN * 0.09290304      -- m2

-- the marks (X-Plane's time), in order
local marks = {}
do
    local f = assert(io.open(run .. "/events.csv", "rb"))
    local h, n = {}, 0
    for name in f:read("*l"):gmatch("[^,]+") do n = n + 1; h[(name:gsub("\r", ""))] = n end
    for line in f:lines() do
        local c, k = {}, 0
        for v in (line .. ","):gmatch("([^,]*),") do k = k + 1; c[k] = v end
        if c[h.state] == "mark" then marks[#marks + 1] = tonumber(c[h.sim_t]) end
    end
    f:close()
end
assert(#marks >= 8, "the scenario's marks are not in events.csv (" .. #marks .. ")")

local rows = {}
do
    local f = assert(io.open(run .. "/session.csv", "rb"))
    local h, n = {}, 0
    for name in f:read("*l"):gmatch("[^,]+") do n = n + 1; h[(name:gsub("\r", ""))] = n end
    for _, k in ipairs{"sim_t", "tas", "beta", "l_aero", "n_aero", "fside_aero", "faxil_aero", "fnrml_aero", "xrud_lwr", "xrud_upr", "fin_a0", "fin_cl9"} do
        assert(h[k], "no column " .. k .. " (the recorder's v16)")
    end
    for line in f:lines() do
        local c, k = {}, 0
        for v in (line .. ","):gmatch("([^,]*),") do k = k + 1; c[k] = tonumber(v) end
        local t, v = c[h.sim_t], c[h.tas]
        if t and v and v > VMIN and c[h.n_aero] and c[h.fin_a0] then
            local q = 0.5 * RHO * v * v
            local r = {t = t, v = v, beta = -c[h.beta], rud = -(c[h.xrud_lwr] + c[h.xrud_upr]) / 2,
                cy = c[h.fside_aero] / (q * S), cn = c[h.n_aero] / (q * S * B), cl = c[h.l_aero] / (q * S * B),
                cx = c[h.faxil_aero] / (q * S), cz = c[h.fnrml_aero] / (q * S), a = {}, c = {}}
            -- the fin's own lift and drag on its own area (v17)
            if h.fin_nrml and c[h.fin_nrml] and c[h.fin_axil] then
                r.fn, r.fd = -c[h.fin_nrml] / (q * SFIN), c[h.fin_axil] / (q * SFIN)
            end
            local sa, sc = 0, 0
            for e = 0, 9 do
                r.a[e], r.c[e] = -c[h["fin_a" .. e]], -c[h["fin_cl" .. e]]
                sa, sc = sa + W[e] * r.a[e], sc + W[e] * r.c[e]
            end
            r.fa, r.fc = sa / wsum, sc / wsum
            rows[#rows + 1] = r
        end
    end
    f:close()
end
assert(#rows > 100, "too few rows (the wind did not come up?)")
-- the rudders stand still over the frames around a frame
for i, r in ipairs(rows) do
    local a, b = rows[math.max(1, i - 3)], rows[math.min(#rows, i + 3)]
    r.held = math.abs(b.rud - a.rud) < 0.05
end

-- least squares: y = sum of c[j] x[j]; returns c and the residual's rms
local function lsq(list, y, xs)
    local n = #xs
    local A, bv = {}, {}
    for i = 1, n do A[i] = {}; bv[i] = 0; for j = 1, n do A[i][j] = 0 end end
    local x = {}
    for _, r in ipairs(list) do
        for j = 1, n do x[j] = xs[j](r) end
        local yy = y(r)
        for i = 1, n do
            bv[i] = bv[i] + x[i] * yy
            for j = 1, n do A[i][j] = A[i][j] + x[i] * x[j] end
        end
    end
    for i = 1, n do
        local p = i
        for k = i + 1, n do if math.abs(A[k][i]) > math.abs(A[p][i]) then p = k end end
        A[i], A[p], bv[i], bv[p] = A[p], A[i], bv[p], bv[i]
        assert(math.abs(A[i][i]) > 1e-12, "the fit has no answer (a term does not move in the window)")
        for k = i + 1, n do
            local m = A[k][i] / A[i][i]
            for j = i, n do A[k][j] = A[k][j] - m * A[i][j] end
            bv[k] = bv[k] - m * bv[i]
        end
    end
    local c = {}
    for i = n, 1, -1 do
        local s = bv[i]
        for j = i + 1, n do s = s - A[i][j] * c[j] end
        c[i] = s / A[i][i]
    end
    local ss = 0
    for _, r in ipairs(list) do
        local e = y(r)
        for j = 1, n do e = e - c[j] * xs[j](r) end
        ss = ss + e * e
    end
    return c, math.sqrt(ss / math.max(1, #list))
end
local function one() return 1 end
local function pick(t0, t1, cond)
    local out = {}
    for _, r in ipairs(rows) do
        if r.t >= t0 and r.t < t1 and (not cond or cond(r)) then out[#out + 1] = r end
    end
    return out
end
local function mean(list, f)
    local s = 0
    for _, r in ipairs(list) do s = s + f(r) end
    return #list > 0 and s / #list or 0
end
local function round(x, step) return math.floor(x / step + 0.5) * step end
local function bins(list, key)
    local g, order = {}, {}
    for _, r in ipairs(list) do
        local k = key(r)
        if k then
            if not g[k] then g[k] = {key = k}; order[#order + 1] = g[k] end
            local x = g[k]
            x[#x + 1] = r
        end
    end
    table.sort(order, function(a, b) return a.key < b.key end)
    return order
end

print(("fin_tunnel: %s"):format(run))
print(("the fin taken: chords %.2f and %.2f ft, height %.2f ft (%.2f m2, aspect ratio with its mirror image %.3f); %d rows over %.0f s, true airspeed mean %.1f m/s"):format(
    fin[1], fin[2], HFIN, SFIN, 4 * HFIN / (fin[1] + fin[2]), #rows, rows[#rows].t - rows[1].t, mean(rows, function(r) return r.v end)))

-- 1. the fin's lift curve, the rudders at 0
local zero = {}
for _, r in ipairs(rows) do
    if math.abs(r.rud) < 0.1 and r.held and ((r.t >= marks[1] and r.t < marks[3]) or (r.t >= marks[6] and r.t < marks[7])) then zero[#zero + 1] = r end
end
local lin = {}
for _, r in ipairs(zero) do if math.abs(r.fa) <= 12 then lin[#lin + 1] = r end end
-- the sum of y over the sum of x, each with x's sign
local function by_sums(list, y, x)
    local sy, sx = 0, 0
    for _, r in ipairs(list) do
        local xx = x(r)
        local sg = xx < 0 and -1 or 1
        sy, sx = sy + sg * y(r), sx + sg * xx
    end
    return sy / sx
end
local SL = by_sums(lin, function(r) return r.fc end, function(r) return r.fa end)
local cs, rms = lsq(lin, function(r) return r.fc end, {one, function(r) return r.fa end})
print("\n1. the fin's lift curve (rudders 0)")
print(("   slope %.5f a degree of its own angle of attack (the sums of %d frames within 12 deg; a least squares line %.5f, rms %.4f); by element:"):format(SL, #lin, cs[2], rms))
do
    local s = "  "
    for e = 0, 9 do
        s = s .. (" %.5f"):format(by_sums(lin, function(r) return r.c[e] end, function(r) return r.a[e] end))
    end
    print(s)
    local lin2 = {}
    for _, r in ipairs(zero) do if math.abs(r.beta) <= 12 then lin2[#lin2 + 1] = r end end
    local cb = lsq(lin2, function(r) return r.fa end, {one, function(r) return r.beta end})
    print(("   the fin's angle of attack a degree of the sideslip at the centre of gravity: %.3f (%d frames up to 12 deg of sideslip; in flight -1.00: the gusts here)"):format(cb[2], #lin2))
end
print("   fin alpha    n    fin CL    root     mid     tip")
local best
for _, g in ipairs(bins(zero, function(r) local a = math.abs(r.fa); return a < 30 and round(a, 2) or round(a, 4) end)) do
    if #g >= 8 then
        local sg = function(f) return mean(g, function(r) return (r.fa < 0 and -1 or 1) * f(r) end) end
        local a, c = sg(function(r) return r.fa end), sg(function(r) return r.fc end)
        print(("   %8.2f %5d %8.4f %7.4f %7.4f %7.4f"):format(a, #g, c, sg(function(r) return r.c[0] end), sg(function(r) return r.c[4] end), sg(function(r) return r.c[9] end)))
        if not best or c > best.c then best = {a = a, c = c} end
    end
end
print(("   -> the largest lift coefficient %.3f at %.1f deg"):format(best.c, best.a))

-- 2. the rudders: the fin's lift with its angle of attack's part taken out
local function rudder_table(t0, t1, title, zero_fc)
    print(title)
    print("   rudder     n  fin alpha   fin CL   CL - slope x alpha   change    a degree   of the first slope")
    local g = bins(pick(t0, t1, function(r) return r.held end), function(r) return round(r.rud, 1) end)
    local z = zero_fc
    for _, x in ipairs(g) do
        if math.abs(x.key) < 0.5 and #x >= 8 then z = mean(x, function(r) return r.fc - SL * r.fa end) end
    end
    local out, first = {}, nil
    local nneg, npos = 0, 0
    for _, x in ipairs(g) do
        if #x >= 8 then
            local d = mean(x, function(r) return r.rud end)
            local c = mean(x, function(r) return r.fc - SL * r.fa end)
            local o = {rud = d, n = #x, fa = mean(x, function(r) return r.fa end), fc = mean(x, function(r) return r.fc end), c = c, d = z and c - z or nil, list = x}
            out[#out + 1] = o
            if d < -2 then nneg = nneg + 1 elseif d > 2 then npos = npos + 1 end
        end
    end
    -- the first slope: the smallest step of the side with more steps
    local side = nneg > npos and -1 or 1
    if z then
        local small
        for _, o in ipairs(out) do
            if o.rud * side > 2 and (not small or math.abs(o.rud) < math.abs(small.rud)) then small = o end
        end
        first = small and small.d / small.rud
    end
    for _, o in ipairs(out) do
        local s = ""
        if o.d and math.abs(o.rud) > 0.5 then
            s = ("%9.4f %9.5f"):format(o.d, o.d / o.rud)
            if first then s = s .. ("   %5.1f %%"):format(100 * o.d / o.rud / first) end
        end
        print(("   %6.2f %5d %8.2f %9.4f %12.4f        %s"):format(o.rud, o.n, o.fa, o.fc, o.c, s))
    end
    return out, z, first, side
end
local rt, z0, first, side = rudder_table(marks[1], marks[2], "\n2. the rudders at no sideslip")
assert(z0 and first, "no frames at rudder 0 or no step in the first window")
-- the full deflections visit by visit (each side comes more than once: side or order?)
do
    local line = "   the full deflections, visit by visit (the change of the fin's lift):"
    for _, o in ipairs(rt) do
        if math.abs(o.rud) > 30 then
            local a, n, last = 0, 0, nil
            for _, r in ipairs(o.list) do
                if last and r.t - last > 1 then
                    line = line .. ("  %.0f deg at %.0f s: %.4f (%d)"):format(o.rud, last, a / n - z0, n)
                    a, n = 0, 0
                end
                a, n, last = a + r.fc - SL * r.fa, n + 1, r.t
            end
            if n > 0 then line = line .. ("  %.0f deg at %.0f s: %.4f (%d)"):format(o.rud, last, a / n - z0, n) end
        end
    end
    print(line)
end
-- the change of the fin's lift at a rudder angle (signed), from the first window's levels of that side
local function at(d)
    local lo, hi = {rud = 0, d = 0}, nil
    local sg = d < 0 and -1 or 1
    for _, o in ipairs(rt) do
        local a = o.rud * sg
        if a > 0.5 then
            if a <= d * sg + 0.3 and a > lo.rud * sg then lo = o end
            if a >= d * sg - 0.3 and (not hi or a < hi.rud * sg) then hi = o end
        end
    end
    if hi and math.abs(hi.rud - lo.rud) > 0.5 then return lo.d + (hi.d - lo.d) * (d - lo.rud) / (hi.rud - lo.rud) end
    return math.abs(lo.rud - d) < 0.3 and lo.d or nil
end
local full, other
for _, o in ipairs(rt) do
    if o.rud * side > 2 and (not full or math.abs(o.rud) > math.abs(full.rud)) then full = o end
    if o.rud * side < -2 and (not other or math.abs(o.rud) > math.abs(other.rud)) then other = o end
end
for m = 3, 5 do
    rudder_table(marks[m], marks[m + 1], ("\n   the rudders at a sideslip (window of mark %d)"):format(m), nil)
end

-- 3. the airplane's forces from the fin's lift and the sideslip
print("\n3. the airplane: coefficient = c0 + (a unit of the fin's CL: the rudders' lift) x the fin's CL + (the rest) x sideslip in radians")
local w1 = pick(marks[1], marks[2])
local w13 = pick(marks[1], marks[3], function(r) return math.abs(r.beta) <= 12 end)
local fit = {}
for _, name in ipairs{"cy", "cn", "cl"} do
    local c, e = lsq(w13, function(r) return r[name] end, {one, function(r) return r.fc end, function(r) return math.rad(r.beta) end})
    fit[name] = c
    print(("   C%s: %9.5f x fin CL %+9.4f x beta   (c0 %.5f, rms %.5f, %d frames up to 12 deg of sideslip, any rudder)"):format(name:sub(2), c[2], c[3], c[1], e, #w13))
end
local ab = lsq(zero, function(r) return r.fa end, {one, function(r) return r.beta end})   -- deg per deg, over the whole sweep
do
    local lin2 = {}
    for _, r in ipairs(zero) do if math.abs(r.beta) <= 12 then lin2[#lin2 + 1] = r end end
    ab = lsq(lin2, function(r) return r.fa end, {one, function(r) return r.beta end})
end
local dCLb = SL * ab[2] * 180 / math.pi           -- the fin's CL a radian of sideslip
local Cyb, Cnb, Clb = fit.cy[2] * dCLb + fit.cy[3], fit.cn[2] * dCLb + fit.cn[3], fit.cl[2] * dCLb + fit.cl[3]
print(("   -> a radian of sideslip (about 5 %% of scatter from run to run): Cy %.4f, Cn %.4f, Cl %.4f; the fin's side force in it %.4f"):format(
    Cyb, Cnb, Clb, fit.cy[2] * SL * 180 / math.pi * -1))
print(("   -> the rudders' lift acts %.1f m behind the centre of gravity (Cn/Cy x b); the fin's area from Cy: %.1f m2 (the planform %.1f)"):format(-fit.cn[2] / fit.cy[2] * B, fit.cy[2] * S, SFIN))
print("   the rudders as the airplane's coefficients (the fin's part x the change of its lift; in brackets the frames' own mean with the fin's angle and the sideslip taken out)")
print("   rudder    dCy        dCn        dCl")
local zl
for _, o in ipairs(rt) do if math.abs(o.rud) < 0.5 then zl = o.list end end
local function direct(list, name)
    local f = function(r) return r[name] - fit[name][2] * SL * r.fa - fit[name][3] * math.rad(r.beta) end
    return mean(list, f) - mean(zl, f)
end
for _, o in ipairs(rt) do
    if math.abs(o.rud) > 0.5 then
        print(("   %6.2f %9.5f (%9.5f) %9.5f (%9.5f) %9.5f (%9.5f)"):format(o.rud, fit.cy[2] * o.d, direct(o.list, "cy"), fit.cn[2] * o.d, direct(o.list, "cn"), fit.cl[2] * o.d, direct(o.list, "cl")))
    end
end
print("   the sideslip sweep in bins (rudders 0, every frame)")
print("     beta     n  fin alpha   fin CL      Cy        Cn        Cl        Cx")
local function sweep(t0, t1)
    for _, g in ipairs(bins(pick(t0, t1, function(r) return math.abs(r.rud) < 0.1 and r.held end), function(r) local b = r.beta; return math.abs(b) < 30 and round(b, 2) or round(b, 5) end)) do
        if #g >= 20 then
            local m = function(f) return mean(g, f) end
            print(("   %6.2f %5d %8.2f %9.4f %9.5f %9.5f %9.5f %9.5f"):format(m(function(r) return r.beta end), #g, m(function(r) return r.fa end), m(function(r) return r.fc end),
                m(function(r) return r.cy end), m(function(r) return r.cn end), m(function(r) return r.cl end), m(function(r) return r.cx end)))
        end
    end
end
sweep(marks[1], marks[3])
print("   the other side")
sweep(marks[6], marks[7])

-- 4. the fin's drag
local CD0, KFIN, FRATIO, FSLOPE
if zero[1] and zero[1].fn then
    print("\n4. the fin's own forces (the recorder's v17)")
    local lin3 = {}
    for _, r in ipairs(zero) do if r.fn and math.abs(r.fa) <= 12 then lin3[#lin3 + 1] = r end end
    local cf, ef = lsq(lin3, function(r) return r.fn end, {one, function(r) return r.fc end})
    local cdf, ed = lsq(lin3, function(r) return r.fd end, {one, function(r) return r.fn * r.fn end})
    CD0, KFIN, FRATIO = cdf[1], cdf[2], cf[2]
    FSLOPE = by_sums(lin3, function(r) return r.fn end, function(r) return r.fa end) * SFIN
    print(("   its lift force over the dynamic pressure: %.4f m2 a degree of its angle of attack (the sums, within 12 deg)"):format(FSLOPE))
    print(("   its lift force coefficient = %.4f + %.4f x the elements' mean lift coefficient (rms %.4f, %d frames within 12 deg, rudders 0)"):format(cf[1], cf[2], ef, #lin3))
    print(("   its drag coefficient = %.5f + %.4f x (its lift coefficient)^2 (rms %.5f): the drag area at no lift %.4f m2; as an induced drag: aspect ratio x e = %.2f"):format(
        cdf[1], cdf[2], ed, cdf[1] * SFIN, 1 / (math.pi * cdf[2])))
    local s = "   the rudders' own drag (the fin's drag coefficient less the two terms above), by angle:"
    for _, o in ipairs(rt) do
        if math.abs(o.rud) > 0.5 then
            s = s .. (" %.0f: %.4f"):format(o.rud, mean(o.list, function(r) return r.fd - cdf[1] - cdf[2] * r.fn * r.fn end))
        end
    end
    print(s)
end
print("\n   the airplane's axial force (the first window: the rudders' steps at no sideslip)")
local cd = lsq(w1, function(r) return r.cx end, {one, function(r) return r.fc * r.fc end, function(r) return r.cz end, function(r) return r.cz * r.cz end})
local KD = cd[2] * S / SFIN
print(("   the airplane's Cx = %.5f + %.5f x (fin CL)^2 + %.4f x Cz + %.4f x Cz^2  (%d frames)"):format(cd[1], cd[2], cd[3], cd[4], #w1))
print(("   -> on the fin's own area: axial force coefficient %.4f x CL^2 (as an induced drag: aspect ratio x e = %.2f)"):format(KD, 1 / (math.pi * KD)))
do
    local zx = mean(zl, function(r) return r.cx end)
    local s = "   the airplane's Cx by rudder angle, less its value at 0:"
    for _, o in ipairs(rt) do if math.abs(o.rud) > 0.5 then s = s .. (" %.0f: %.5f"):format(o.rud, mean(o.list, function(r) return r.cx end) - zx) end end
    print(s)
end

-- 5. the rudders' root chord ratios
print("\n5. the rudders' root chord ratios written (no sideslip): the change of the fin's lift, and against the acf's own at that angle")
for m = 8, #marks - 1 do
    local out = rudder_table(marks[m], marks[m + 1], ("   window of mark %d (%.1f s)"):format(m, marks[m]), z0)
    for _, o in ipairs(out) do
        local own = o.d and math.abs(o.rud) > 2 and at(o.rud)
        if own then print(("      at %.1f deg: x%.3f of the acf's own"):format(o.rud, o.d / own)) end
    end
end

-- the numbers to compare two fins by, in one block
print("\nsummary")
print(("   fin: lift slope %.5f a degree, largest CL %.3f at %.1f deg; its side force a radian of its angle Cy %.4f%s"):format(
    SL, best.c, best.a, fit.cy[2] * SL * 180 / math.pi,
    CD0 and (("; drag %.5f + %.4f x CL^2, at no lift %.4f m2; force over the elements' CL %.4f; lift force %.4f m2 a degree"):format(CD0, KFIN, CD0 * SFIN, FRATIO, FSLOPE)) or ""))
print(("   airplane, a radian of sideslip (scatter about 5 %%): Cy %.4f  Cn %.4f  Cl %.4f"):format(Cyb, Cnb, Clb))
do
    local s = "   rudders, the change of the fin's CL (and of the first step's slope):"
    for _, d in ipairs{4, 8, 16, 24, 32} do
        local v = at(d * side)
        if v then s = s .. (" %d deg %.4f (%.0f %%)"):format(d * side, v, 100 * v / (d * side) / first) end
    end
    print(s)
    print(("   rudders full (%.1f deg): the fin's CL %.4f, Cn %.5f, Cy %.5f, Cl %.5f; first slope Cn_dr %.4f a radian; the rudders' arm %.1f m"):format(
        full.rud, full.d, fit.cn[2] * full.d, fit.cy[2] * full.d, fit.cl[2] * full.d, fit.cn[2] * first * 180 / math.pi, -fit.cn[2] / fit.cy[2] * B))
    if other then
        print(("   the other way (%.1f deg): the fin's CL %.4f, Cn %.5f, Cy %.5f"):format(other.rud, other.d, fit.cn[2] * other.d, fit.cy[2] * other.d))
    end
end
