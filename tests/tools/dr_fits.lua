-- Builds the fits file for tests/tools/dr_compare_100.lua from the newest
-- run of each aero_dr_* measurement (GAP N19-AERO-05, 2026-12-04): for each
-- run tests/tools/yd_design.lua on the doublet to the right and to the left,
-- the altitude and the mass from the run's snapshot. With the wheel doublet
-- (9 marks) the window is the rudder and the wheel doublet together (from
-- the rudder doublet's mark to "A/P に戻す"), else the rudder's alone;
-- MODE=rudder takes the rudder's alone in either.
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
    for _, w in ipairs(wins) do
        local t0, t1 = marks[w[1]], marks[w[2]]
        if t0 and t1 then
            local txt = sh(("luajit tests/tools/yd_design.lua %s/session.csv %s %s 0"):format(run, t0, t1))
            local tbl = txt:match("(return {.-})")
            assert(tbl, "no fit in " .. run .. " " .. t0)
            local f = assert(loadstring(tbl))()
            entry.runs[#entry.runs + 1] = {V = f.tas, bb = f.bb, bp = f.bp, br = f.br, bphi = f.bphi,
                lb = f.lb, lp = f.lp, lr = f.lr, ld = f.ld, nb = f.nb, np = f.np, nr = f.nr, nd = f.nd,
                la = f.la, na = f.na}
        end
    end
    result[#result + 1] = entry
    io.stderr:write(("%s: %d fits\n"):format(run, #entry.runs))
end

local f = assert(io.open(out, "wb"))
f:write("-- written by tests/tools/dr_fits.lua\nreturn {\n")
for _, e in ipairs(result) do
    f:write(("  {name = %q, h = %.1f, m = %.1f, fc = {%s}, runs = {\n"):format(e.name, e.h, e.m, table.concat(e.fc, ", ")))
    for _, r in ipairs(e.runs) do
        local t = {}
        for _, k in ipairs({"V", "bb", "bp", "br", "bphi", "lb", "lp", "lr", "la", "ld", "nb", "np", "nr", "na", "nd"}) do
            t[#t + 1] = ("%s = %.4f"):format(k, r[k] or 0)
        end
        f:write("    {" .. table.concat(t, ", ") .. "},\n")
    end
    f:write("  }},\n")
end
f:write("}\n")
f:close()
print("wrote " .. out)
