-- Run from the repository root with LuaJIT: luajit tests/engines/panel_fuel_on_marks_test.lua
-- (2026-12-19, N19-ENG-06's rest) The fuel-on marks on the lower EICAS's
-- N2 tapes (the RR's N3), in the custom acf's panel. FCOM p.851, p.879: the
-- fuel-on indicator (magenta), shown with the Fuel Control switch in CUTOFF,
-- the minimum N2 for moving it to RUN in a manual start; p.125 (the manual
-- start): RUN at maximum motoring and at least the fuel-on indicator. Where:
-- 15 % N2 on the P&W (PW_PPM p.498: the fuel-on mark at 15 %, as the EEC's
-- fuel-on N2 of the autostart, p.472) and on the CF6 (ATA70_80 p.346, 77-00
-- p.30: the fuel-on command bug at 15 % N2 whenever a fuel control switch is
-- in CUTOFF). The RR: no source, its N3 mark kept where the original put it
-- (15 % N3 as well).
-- The panel's geometry: a mark (gen_rotary, image fuel_on_ind: 37 x 4 px, a
-- 2 px line in its middle rows) is centred on its POS; a tape (gen_tape) has
-- its fill's top at its POS + the key frames' output (0 % at the window's
-- bottom, -52). Before 2026-12-19 the GE's four marks sat at y 267 as the
-- P&W's do, but the GE tape's scale (0 -> -52, 112.5 % -> 45, 121 -> 52:
-- 0.862 px a percent) is not the P&W's (113 % -> 52: 0.920 px a percent):
-- 16.2 % N2. Now y 266: 15.1 %.
local T = dofile("tests/lib/check.lua")("panel_fuel_on_marks")
local P = dofile("tests/lib/panel.lua")
local panel = P.load("747-400_custom.acf")

local MARK_IMAGE = "CRT Displays/EICAS Lower/fuel_on_ind"
local TAPE_IMAGE = "CRT Displays/EICAS Lower/N2_tapeW"

-- the nearest group up the chain with a condition on the engine type
local function engine_type(e)
    local g = e.parent
    while g do
        for _, s in ipairs(g.show) do
            if s.dref == "laminar/B747/engines/type" and s.op == "EQUAL" then return s.v, g end
        end
        g = g.parent
    end
end

local TYPES = {
    {name = "P&W", type = 0, tape = "display_N2"},
    {name = "GE", type = 1, tape = "display_N2"},
    {name = "RR", type = 2, tape = "display_N3"},
}
local WANT = 15          -- % N2 (the RR's N3)

local marks = P.find_all(panel, {kind = "gen_rotary", image = MARK_IMAGE})
T.equal(#marks, 12, "twelve fuel-on marks: four engines on each type's secondary engine display")

for _, ty in ipairs(TYPES) do
    for n = 0, 3 do
        local status = "laminar/B747/engines/fuel_on_indicator_status[" .. n .. "]"
        local mark, group
        for _, m in ipairs(marks) do
            local t, g = engine_type(m)
            if t == ty.type and #m.show == 1 and m.show[1].dref == status and m.show[1].op == "EQUAL" and m.show[1].v == 1 then
                T.check(mark == nil, string.format("%s, engine %d: one fuel-on mark", ty.name, n + 1))
                mark, group = m, g
            end
        end
        T.check(mark ~= nil, string.format("%s, engine %d: its fuel-on mark, shown by %s", ty.name, n + 1, status))
        if mark then
            local dref = "laminar/B747/engines/" .. ty.tape .. "[" .. n .. "]"
            local tape
            for _, e in ipairs(P.find_all(panel, {kind = "gen_tape", image = TAPE_IMAGE, dref = dref})) do
                local t = engine_type(e)
                if t == ty.type then tape = e end
            end
            T.check(tape ~= nil, string.format("%s, engine %d: the white %s tape", ty.name, n + 1, ty.tape))
            if tape then
                T.near(mark.x, tape.x, 0.01, string.format("%s, engine %d: the mark centred on its tape", ty.name, n + 1))
                -- the frames ascend, so the value at the mark's height comes from the frames' line
                local prev
                for _, k in ipairs(tape.kf) do
                    T.check(prev == nil or k[1] > prev, string.format("%s, engine %d: the tape's frames ascend", ty.name, n + 1))
                    prev = k[1]
                end
                local y_want = tape.y + P.at(tape, WANT)
                T.near(mark.y, y_want, 0.5, string.format("%s, engine %d: the fuel-on mark at %d %% (y %.2f; the mark %.1f)",
                    ty.name, n + 1, WANT, y_want, mark.y))
                -- what the mark shows, for the log
                local lo, hi = 0, 120
                for _ = 1, 40 do
                    local mid = (lo + hi) / 2
                    if tape.y + P.at(tape, mid) < mark.y then lo = mid else hi = mid end
                end
                if n == 0 then print(string.format("  %s: the mark at %.1f %%", ty.name, (lo + hi) / 2)) end
            end
        end
    end
end

T.done()
