-- Run from the repository root with LuaJIT:
--   luajit tests/flight/tools/aero_vmca.lua <run dir of aero_rud_to_f20 or _f10> [vs270=134.0] [w=200] [v2:<t>=<kt> ...]
--          [k=1] [rs=1] [sw=45] [xmax=3] [eas=1] [acf=file] [fin=croot,ctip,semilen] [crat=r1,t1,r2,t2]
-- The static minimum control speed in the air and the rudder an engine out
-- needs at V2, from a record of the takeoff configuration's rudder doublets
-- (2026-12-05, GAP N19-AERO-05: docs/overhaul/notes/AERO.md §3.33). FCOM
-- gives no VMCA; its VRMIN is 1.05 VMCA (p.315, PI.18.3) and the lowest
-- VRMIN of the tables 124 kt (p.236, PI.10.10), so VMCA is about 118 kt.
-- The record's two windows (the scenario's marks 1..3: the doublets at the
-- A/T's lowest speed; 4..5: the doublet about 10 kt slower) each give a set
-- of coefficients: latdir_fit.lua's Cy, Cn, Cl of the sideslip and the
-- rudders' broken lines up to the full 32 deg, fin_elements.lua's part of
-- the fin. Then, one outboard engine out (the left), the other three at the
-- maximum takeoff thrust, a bank phi toward the live engines and right
-- rudder d, in level flight:
--   side: Cyb beta - cy(d) + CL phi = 0
--   yaw:  Cnb beta + cn(d) - Cn_engines(V) = 0
--   roll: Clb beta - cl(d) + Cl_controls = 0   (printed: what the wheel must give)
-- The roll controls' own yaw and side force are left out. The static VMCA
-- is the speed where d reaches 32 deg with 5 deg of bank (the certification's
-- limit), printed beside the wings level one.
--   vs270: the 1 g stall speed at 270 t, indicated (notes/AERO.md §3.12:
--      flaps 20 134.0, flaps 10 137.3 kt; taken from the run's name when not
--      given), printed scaled to each weight
--   w: one weight in tonnes (default 190 to 260 t)
--   v2:<t>=<kt>: the rudder an outboard engine out needs at that weight's V2
--   Between the two sets every quantity is a straight line in CL; past them
--   the line goes on up to xmax times their distance (default 3). sw=45:
--   past the sets the fin's part and the rudders go with cos(sw + alpha)
--   instead (X-Plane's swept fin loses with the angle of attack: the
--   rudders' full deflection 1.35 % a degree between the sets of 2026-12-05,
--   this law 2.2 %: the two answers are the range to quote).
--   Speeds are INDICATED (as FCOM's and the stall speeds): the 747's
--   indicated airspeed in X-Plane is the equivalent airspeed times
--   cos2(alpha) (measured 2026-12-05: 0.9862 at alpha 6.95, 0.9735 at 9.44),
--   so the dynamic pressure at an indicated speed is higher at a high angle
--   of attack. eas=1: speeds as equivalent airspeed instead.
--   k, rs: what-if factors for sizing, on the fin's part of Cyb, Cnb, Clb
--      and on the rudders' power.
--   acf=, fin=, crat=: passed on to fin_elements.lua (a record flown with
--      another fin than the acf's now).
local S, B, G, KT = 5500 * 0.09290304, 195.68 * 0.3048, 9.80665, 0.514444
local ARM = 68.8 * 0.3048             -- the outboard engine's arm (acf/_engn/0/_part_x)
local DMAX = 32                       -- the rudders' full deflection (acf/_rudd1_lf)
local run = arg[1]
local k, rs, wsel, sw, vs270, use_eas, xmax = 1, 1, nil, nil, nil, false, 3
local pass, v2 = {}, {}
for i = 2, #arg do
    local a, v = arg[i]:match("^([%w:]+)=(.+)$")
    assert(a, "bad argument " .. arg[i])
    if a == "k" then k = tonumber(v) elseif a == "rs" then rs = tonumber(v) elseif a == "w" then wsel = tonumber(v) * 1000
    elseif a == "sw" then sw = tonumber(v) elseif a == "vs270" then vs270 = tonumber(v)
    elseif a == "eas" then use_eas = tonumber(v) == 1 elseif a == "xmax" then xmax = tonumber(v)
    elseif a == "acf" or a == "fin" or a == "crat" then pass[#pass + 1] = arg[i]
    elseif a:match("^v2:%d+$") then v2[#v2 + 1] = {tonumber(a:match("^v2:(%d+)$")) * 1000, tonumber(v)}
    else error("bad argument " .. arg[i]) end
end
assert(run, "usage: aero_vmca.lua <run dir> [vs270=] [w=] [v2:<t>=<kt>] [k=] [rs=] [sw=] [xmax=] [eas=1] [acf=|fin=|crat=]")
if not vs270 then vs270 = run:match("_f20") and 134.0 or (run:match("_f10") and 137.3 or nil) end

-- the marks (X-Plane's time) of the record
local marks = {}
for line in io.lines(run .. "/events.csv") do
    local t, kind = line:match("^([^,]*),[^,]*,([^,]*)")
    if kind == "mark" then marks[#marks + 1] = tonumber(t) end
end
assert(#marks >= 4, "the record has " .. #marks .. " marks: an aero_rud_to_* run has 7")

-- one window's coefficient set from the two fitting tools
local LUAJIT = arg[-1] or "luajit"
local function tool(name, t0, t1)
    local cmd = string.format('"%s" tests/flight/tools/%s "%s/session.csv" %.4f %.4f rud=8,16,24 coef=1 %s 2>&1',
        LUAJIT, name, run, t0, t1, name == "fin_elements.lua" and table.concat(pass, " ") or "")
    -- (Windows' cmd takes the first and the last quote off a command line that begins with one)
    if package.config:sub(1, 1) == "\\" then cmd = '"' .. cmd .. '"' end
    local p = assert(io.popen(cmd))
    local out = p:read("*a")
    p:close()
    local tbl = out:match("\n(return {[^\n]*})") or out:match("^(return {[^\n]*})")
    assert(tbl, name .. " gave no table:\n" .. out)
    return assert(loadstring(tbl))(), out
end
local function corners(out, which)
    local line = assert(out:match("the rudder's " .. which .. " %(of the first slope%): ([^\n]*)"), "no rudder line for " .. which)
    local t = {}
    for d, v in line:gmatch("([%d%.]+) deg: ([%+%-%d%.]+)") do t[#t + 1] = {tonumber(d), math.abs(tonumber(v))} end
    return t
end
local function make_set(name, t0, t1)
    local fit, out = tool("latdir_fit.lua", t0, t1)
    local fin = tool("fin_elements.lua", t0, t1)
    return {name = name, CL = tonumber(out:match("CL ([%d%.]+)")), ias = tonumber(out:match("IAS ([%d%.]+) kt")),
        fit = fit, fin = fin, cn = corners(out, "Cn"), cy = corners(out, "Cy"), cl = corners(out, "Cl")}
end
local sets = {make_set("the A/T's lowest speed", marks[2], marks[4])}
if marks[6] then sets[2] = make_set("the high angle of attack", marks[5], marks[6]) end
table.sort(sets, function(a, b) return a.CL < b.CL end)

-- the maximum takeoff thrust of a live engine at sea level, ISA (the P&W's,
-- aero_vmcg of 2026-12-04: 215.7 kN at 117 kt, 209.0 at 156 kt); the dead
-- one about +1 kN 5 s after its failure (N1 25 %): taken as 0
local function n_eng(vkt) return (215.7 - 0.172 * (vkt - 117)) * 1000 * ARM end
local COEF, CURVE = {"Cyb", "Cnb", "Clb"}, {"cn", "cy", "cl"}
local function flat(s)
    local f = s.fit.Cydr / s.fin.Cydr          -- the fin's real force over its elements' raw one
    local t = {CL = s.CL, f = f, alpha = s.fit.alpha, fin = {}, rest = {}}
    for _, c in ipairs(COEF) do
        t.fin[c] = k * f * s.fin[c]
        t.rest[c] = s.fit[c] - f * s.fin[c]
        t[c] = t.fin[c] + t.rest[c]
    end
    for _, c in ipairs(CURVE) do
        t[c] = {}
        for i, e in ipairs(s[c]) do t[c][i] = {e[1], e[2] * rs} end
    end
    return t
end
local F = {}
for i, s in ipairs(sets) do F[i] = flat(s) end
local function curve(t, c, d)
    local pd, pv = 0, 0
    for _, e in ipairs(t[c]) do
        if d <= e[1] then return pv + (e[2] - pv) * (d - pd) / (e[1] - pd) end
        pd, pv = e[1], e[2]
    end
    local n = #t[c]
    local e1, e0 = t[c][n], t[c][n - 1] or {0, 0}
    return e1[2] + (e1[2] - e0[2]) / (e1[1] - e0[1]) * (d - e1[1])
end
-- the angle of attack of a lift coefficient: the line through the sets (one
-- set: the flaps 20 slope of 2026-12-05, 0.0763 a degree)
local function alpha_at(CL)
    if #F == 1 then return F[1].alpha + (CL - F[1].CL) / 0.0763 end
    local a, b = F[1], F[#F]
    return a.alpha + (b.alpha - a.alpha) * (CL - a.CL) / (b.CL - a.CL)
end
-- a set moved to another angle of attack by the swept fin's law
local function swept(u, alpha, rest)
    local fac = math.cos(math.rad(sw + alpha)) / math.cos(math.rad(sw + u.alpha))
    local t = {CL = u.CL, alpha = alpha, fac = fac}
    for _, c in ipairs(COEF) do t[c] = u.fin[c] * fac + (rest and rest[c] or u.rest[c]) end
    for _, c in ipairs(CURVE) do
        t[c] = {}
        for i, e in ipairs(u[c]) do t[c][i] = {e[1], e[2] * fac} end
    end
    return t
end
local function at(CL)
    if #F == 1 then
        if not sw then return F[1] end
        local t = swept(F[1], alpha_at(CL))
        t.CL = CL
        return t
    end
    local a, b = F[1], F[#F]
    local x = (CL - a.CL) / (b.CL - a.CL)
    local xc = math.max(-0.5, math.min(xmax, x))
    if sw and (x > 1 or x < 0) then
        local rest = {}
        for _, c in ipairs(COEF) do rest[c] = a.rest[c] + (b.rest[c] - a.rest[c]) * xc end
        local t = swept(x > 1 and b or a, alpha_at(CL), rest)
        t.CL, t.x = CL, x
        return t
    end
    local t = {CL = CL, x = xc, alpha = a.alpha + (b.alpha - a.alpha) * xc}
    for _, c in ipairs(COEF) do t[c] = a[c] + (b[c] - a[c]) * xc end
    for _, c in ipairs(CURVE) do
        t[c] = {}
        for i = 1, #a[c] do
            local d = a[c][i][1]
            t[c][i] = {d, a[c][i][2] + (curve(b, c, d) - a[c][i][2]) * xc}
        end
    end
    return t
end
-- the equivalent airspeed (kt) of an indicated one at a weight in level flight
local function eas_of(W, vias)
    if use_eas then return vias end
    local ve = vias
    for _ = 1, 40 do
        local q = 0.5 * 1.225 * (ve * KT) ^ 2
        local al = math.max(0, math.min(25, alpha_at(W * G / (q * S))))
        ve = 0.5 * ve + 0.5 * vias / math.cos(math.rad(al)) ^ 2
    end
    return ve
end
-- the rudder that balances (degrees; over DMAX: not enough) at a speed, weight, bank
local function balance(W, vias, phi_deg, zero_beta)
    local vkt = eas_of(W, vias)
    local q = 0.5 * 1.225 * (vkt * KT) ^ 2
    local CL = W * G / (q * S)
    local t = at(CL)
    local cnE = n_eng(vkt) / (q * S * B)
    local phi = math.rad(phi_deg or 0)
    local function g(d)
        local beta = zero_beta and 0 or (curve(t, "cy", d) - CL * phi) / t.Cyb
        return t.Cnb * beta + curve(t, "cn", d) - cnE, beta
    end
    local lo, hi = 0, 90
    for _ = 1, 60 do
        local mid = (lo + hi) / 2
        if g(mid) < 0 then lo = mid else hi = mid end
    end
    local d = (lo + hi) / 2
    local _, beta = g(d)
    local bank = zero_beta and math.deg(curve(t, "cy", d) / CL) or phi_deg
    local roll = -(t.Clb * beta - curve(t, "cl", d))
    return d, math.deg(beta), bank, roll, CL, cnE, t
end
local function vmca(W, phi_deg)
    local lo, hi = 80, 230
    for _ = 1, 50 do
        local mid = (lo + hi) / 2
        if balance(W, mid, phi_deg) > DMAX then lo = mid else hi = mid end
    end
    return (lo + hi) / 2
end
local function vs(W) return vs270 and vs270 * math.sqrt(W / 270e3) or nil end
local function note(t)
    local s = ""
    if t.x then s = s .. (", %.2f of the sets' distance"):format(t.x) end
    if t.fac then s = s .. (", alpha %.1f: the fin and the rudders x%.3f"):format(t.alpha, t.fac) end
    return s
end

print(run)
print(("the fin's part x%.2f, the rudders x%.2f; past the sets %s"):format(k, rs,
    sw and ("the fin and the rudders with cos(%g + alpha)"):format(sw) or ("straight lines up to %g of the sets' distance"):format(xmax)))
for i, s in ipairs(sets) do
    local t = F[i]
    local last = #t.cn
    print(("  %s: IAS %s kt, alpha %.2f, CL %.3f; Cyb %.3f Cnb %.3f Clb %.3f (the fin's part %.3f %.3f %.3f; its force over the elements' %.3f); the rudders at %g deg: Cn %.4f Cy %.4f Cl %.4f (the first slope a radian: Cn %.4f)")
        :format(s.name, tostring(s.ias), s.fit.alpha, s.CL, t.Cyb, t.Cnb, t.Clb, t.fin.Cyb, t.fin.Cnb, t.fin.Clb, t.f,
            t.cn[last][1], t.cn[last][2], t.cy[last][2], t.cl[last][2], t.cn[1][2] / math.rad(t.cn[1][1])))
end
print("static VMCA (the rudders at 32 deg), kt indicated:")
for _, W in ipairs(wsel and {wsel} or {190e3, 200e3, 220e3, 240e3, 260e3}) do
    local v5, v0 = vmca(W, 5), vmca(W, 0)
    local _, beta, _, roll, CL, cnE, t = balance(W, v5, 5)
    print(("  %3.0f t: bank 5 deg %5.1f (CL %.2f%s, sideslip %+.1f, the wheel's Cl %+.4f, the engines' Cn %.4f)   wings level %5.1f%s")
        :format(W / 1000, v5, CL, note(t), beta, roll, cnE, v0,
            vs(W) and ("   1 g stall %.1f kt (VMCA %.2f Vs)"):format(vs(W), v5 / vs(W)) or ""))
end
print("200 t, bank 5 deg: the rudder needed")
local list = {118, 124}
if vs270 then
    for _, m in ipairs{1.05, 1.1, 1.13} do list[#list + 1] = math.floor(vs(200e3) * m + 0.5) end
end
for _, vk in ipairs(list) do
    local d, beta, _, roll, CL, _, t = balance(200e3, vk, 5)
    print(("  %d kt%s: %.1f deg (%.0f %% of 32), sideslip %+.1f, CL %.2f%s, the wheel's Cl %+.4f")
        :format(vk, vs270 and (" (%.2f Vs)"):format(vk / vs(200e3)) or "", d, 100 * d / DMAX, beta, CL, note(t), roll))
end
if #v2 > 0 then
    print("an outboard engine out at V2, the others at the maximum takeoff thrust: the rudder needed")
    for _, e in ipairs(v2) do
        local W, vk = e[1], e[2]
        local d0, b0, _, r0, CL, _, t = balance(W, vk, 0)
        local d1, _, bank1, r1 = balance(W, vk, 0, true)
        local d5, b5 = balance(W, vk, 5)
        print(("  %3.0f t, V2 %d kt (CL %.2f%s): wings level %.1f deg (%.0f %%; sideslip %+.1f, the wheel's Cl %+.4f); no sideslip %.1f deg (%.0f %%; bank %.1f, the wheel's Cl %+.4f); bank 5 deg %.1f deg (%.0f %%; sideslip %+.1f)")
            :format(W / 1000, vk, CL, note(t), d0, 100 * d0 / DMAX, b0, r0, d1, 100 * d1 / DMAX, bank1, r1, d5, 100 * d5 / DMAX, b5))
    end
end
