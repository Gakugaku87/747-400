-- Builds the fits file for tests/tools/dr_compare_100.lua from the newest
-- run of each aero_dr_* measurement (GAP N19-AERO-05, 2026-12-04): for each
-- run tests/tools/yd_design.lua on the doublet to the right and to the left,
-- the altitude and the mass from the run's snapshot. With the wheel doublet
-- (9 marks) the window is the rudder and the wheel doublet together (from
-- the rudder doublet's mark to "A/P に戻す"), else the rudder's alone;
-- MODE=rudder takes the rudder's alone in either.
-- MODE=moments (the recorder's v15): the same windows through
-- tests/flight/tools/latdir_fit.lua, the fit on X-Plane's aerodynamic
-- moments and side force with the surfaces as the flight model has them,
-- turned into the same primed derivatives in X-Plane's signs with
-- X-Plane's inertia (dr_compare_100.lua turns them back with the same).
-- With the recorder's v15 every mode also writes an entry's ix and iz, the
-- inertia a unit of mass that latdir_fit.lua measures on the windows (the
-- mean of the windows; dr_compare_100.lua takes them in place of
-- acf_J*_unitmass, which X-Plane does not fly with).
-- Usage (from the working tree's top):
--   luajit tests/tools/dr_fits.lua [out.lua] [run directory ...]
--   luajit tests/tools/dr_compare_100.lua out.lua
local out = arg[1] or "dr_fits_out.lua"
local COND = {
    aero_dr_f30_142 = {name = "f30_142 (FC1)", fc = {1}},
    aero_dr_f30_175 = {name = "f30_175 (p.357)", fc = {1}},
    aero_dr_5k = {name = "5k M.415 (FC3)", fc = {3}},
    aero_dr_20k = {name = "20k M.725 (FC6/7)", fc = {6, 7}},
    aero_dr_fl350 = {name = "FL350 M.86 (FC9/10)", fc = {9, 10}},
}
local ORDER = {"aero_dr_f30_142", "aero_dr_f30_175", "aero_dr_5k", "aero_dr_20k", "aero_dr_fl350"}

local function sh(cmd)
    local p = assert(io.popen(cmd))
    local s = p:read("*a")
    p:close()
    return s
end
-- MODE=moments: latdir_fit.lua's coefficients (body axes, the usual signs)
-- as yd_design.lua's fit would give them (dr_compare_100.lua's reference
-- and inertia: acf_Jzz_unitmass for roll, acf_Jyy_unitmass for yaw, no Ixz)
local S, B, G = 5500 * 0.09290304, 195.68 * 0.3048, 9.80665
local UNIT = {Ix = 96.826584, Iz = 277.93088}
local function isa_rho(h_ft)
    local h = h_ft * 0.3048
    local T, p
    if h <= 11000 then T = 288.15 - 0.0065 * h; p = 101325 * (T / 288.15) ^ 5.25588
    else T = 216.65; p = 22632.06 * math.exp(-G * (h - 11000) / (287.053 * T)) end
    return p / (287.053 * T)
end
-- X-Plane's inertia is not acf_J*_unitmass times the mass: the fuel and the
-- payload count at their places (2026-12-04, 256 t with 73 t of fuel in the
-- four main tanks: 101.7 and 234.1 m2 a unit of mass, not 96.8 and 277.9).
-- latdir_fit.lua's inertia=1 measures it on the window (the total moments
-- on the angular accelerations); taken when it is a sane number
local function sane(v, ref) return v and v > 0.5 * ref and v < 2 * ref end
-- SURF=1: the rudder from the surfaces' positions (latdir_fit.lua's surf=1):
-- the roll and yaw rates' correction through X-Plane's rudders (2026-12-05,
-- notes/AERO.md §3.33) is then in Cn_p and Cn_r, the airplane as it flies
local SURF = os.getenv("SURF") == "1" and " surf=1" or ""
local function moment_fit(run, t0, t1)
    local txt = sh(("luajit tests/flight/tools/latdir_fit.lua %s/session.csv %s %s coef=1 inertia=1%s"):format(run, t0, t1, SURF))
    local tbl = txt:match("(return {.-})")
    if not tbl then return nil, txt end
    local c = assert(loadstring(tbl))()
    if not (sane(c.ix, UNIT.Ix) and sane(c.iz, UNIT.Iz)) then c.ix, c.iz = nil, nil end
    return c
end
local function from_moments(run, t0, t1, h, m)
    local c, txt = moment_fit(run, t0, t1)
    assert(c, "no moment fit in " .. run .. " " .. t0 .. ": " .. tostring(txt))
    local V = c.V
    local q = 0.5 * isa_rho(h) * V * V
    local kb, kr = q * S * B, q * S * B * B / (2 * V)
    local Ix, Iz = (c.ix or UNIT.Ix) * m, (c.iz or UNIT.Iz) * m
    local ky = q * S * B / (2 * m * V * V)
    local a = math.rad(c.alpha)
    return {ix = c.ix, iz = c.iz,
        V = V, bb = c.Cyb * q * S / (m * V), bp = -(math.sin(a) + c.Cyp * ky), br = math.cos(a) - c.Cyr * ky,
        bphi = -G * math.cos(a) / V, bd = c.Cydr * q * S / (m * V),
        lb = -c.Clb * kb / Ix, lp = c.Clp * kr / Ix, lr = c.Clr * kr / Ix, ld = -c.Cldr * kb / Ix,
        nb = -c.Cnb * kb / Iz, np = c.Cnp * kr / Iz, nr = c.Cnr * kr / Iz, nd = -c.Cndr * kb / Iz}
end
local runs = {}
for i = 2, #arg do runs[#runs + 1] = arg[i] end
if #runs == 0 then
    -- (2026-12-04) io.popen runs cmd.exe on Windows, where "2>/dev/null"
    -- is a path that does not exist and the whole line fails: no redirect
    -- (a missing scenario's "ls: cannot access" goes to the console)
    for _, n in ipairs(ORDER) do
        local r = sh(("ls -d tests/flight/runs/*_%s_747-400_custom | tail -1"):format(n)):gsub("%s+$", "")
        if r ~= "" then runs[#runs + 1] = r end
    end
    assert(#runs > 0, "no aero_dr_* run found under tests/flight/runs")
end

local result = {}
for _, run in ipairs(runs) do
    local key
    for k in pairs(COND) do if run:find("_" .. k .. "_747", 1, true) then key = k end end
    assert(key, "not an aero_dr run: " .. run)
    run = run:gsub("\\", "/")
    local res = assert(io.open(run .. "/result.md", "rb")):read("*a")
    local h = tonumber(res:match("altitude_ft_pilot=([%d%.%-]+)"))
    local m = tonumber(res:match("m_total=([%d%.]+)"))
    local marks = {}
    for line in io.lines(run .. "/events.csv") do
        local t, kind = line:match("^([%d%.]+),[^,]*,([^,]*)")
        if kind == "mark" then marks[#marks + 1] = t end
    end
    -- 0-based marks: 7: 2 rudder R, 3 A/P on, 5 rudder L, 6 A/P on;
    -- 9: 2 rudder R, 3 wheel R, 4 A/P on, 6 rudder L, 7 wheel L, 8 A/P on
    local wins
    if #marks >= 9 then
        wins = os.getenv("MODE") == "rudder" and {{3, 4}, {7, 8}} or {{3, 5}, {7, 9}}
    else
        wins = {{3, 4}, {6, 7}}
    end
    local entry = {name = COND[key].name, h = h, m = m, fc = COND[key].fc, runs = {}}
    local v15 = assert(io.open(run .. "/session.csv", "rb")):read("*l"):find(",l_total,", 1, true)
    local ixs, izs, ni = 0, 0, 0
    for _, w in ipairs(wins) do
        local t0, t1 = marks[w[1]], marks[w[2]]
        if t0 and t1 and os.getenv("MODE") == "moments" then
            local r = from_moments(run, t0, t1, h, m)
            entry.runs[#entry.runs + 1] = r
            if r.ix then ixs, izs, ni = ixs + r.ix, izs + r.iz, ni + 1 end
        elseif t0 and t1 then
            -- the inertia of the window, when the record has the moments
            local c = v15 and moment_fit(run, t0, t1)
            if c and c.ix then ixs, izs, ni = ixs + c.ix, izs + c.iz, ni + 1 end
            local txt = sh(("luajit tests/tools/yd_design.lua %s/session.csv %s %s 0"):format(run, t0, t1))
            local tbl = txt:match("(return {.-})")
            assert(tbl, "no fit in " .. run .. " " .. t0)
            local f = assert(loadstring(tbl))()
            entry.runs[#entry.runs + 1] = {V = f.tas, bb = f.bb, bp = f.bp, br = f.br, bphi = f.bphi,
                lb = f.lb, lp = f.lp, lr = f.lr, ld = f.ld, nb = f.nb, np = f.np, nr = f.nr, nd = f.nd,
                la = f.la, na = f.na}
        end
    end
    if ni > 0 then entry.ix, entry.iz = ixs / ni, izs / ni end
    result[#result + 1] = entry
    io.stderr:write(("%s: %d fits%s\n"):format(run, #entry.runs,
        entry.ix and (", inertia a unit of mass %.1f (roll) %.1f (yaw) m2"):format(entry.ix, entry.iz) or ""))
end

local f = assert(io.open(out, "wb"))
f:write("-- written by tests/tools/dr_fits.lua\nreturn {\n")
for _, e in ipairs(result) do
    f:write(("  {name = %q, h = %.1f, m = %.1f, fc = {%s},%s runs = {\n"):format(e.name, e.h, e.m, table.concat(e.fc, ", "),
        e.ix and (" ix = %.3f, iz = %.3f,"):format(e.ix, e.iz) or ""))
    for _, r in ipairs(e.runs) do
        local t = {}
        for _, k in ipairs({"V", "bb", "bp", "br", "bphi", "bd", "lb", "lp", "lr", "la", "ld", "nb", "np", "nr", "na", "nd"}) do
            t[#t + 1] = ("%s = %.4f"):format(k, r[k] or 0)
        end
        f:write("    {" .. table.concat(t, ", ") .. "},\n")
    end
    f:write("  }},\n")
end
f:write("}\n")
f:close()
print("wrote " .. out)
