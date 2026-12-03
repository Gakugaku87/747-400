-- Run from the repository root with LuaJIT: luajit tests/engines/panel_oil_limits_test.lua
-- (2026-12-04, N19-ENG-15, 16; notes/ATA-70-80.md §42) The custom acf's
-- secondary EICAS oil temperature and pressure against each engine type's
-- limits in the engine indication model (B747.40.engine_display_model.lua:
-- M.OIL). FCOM p.846-848 (7.11.6-8): the readout and the pointer white,
-- amber in the caution range, red at the operating limit; the amber band and
-- the red line on the tape. Before, the panel drew the CF6's 160 and 175 °C
-- for every type (ATA70_80 p.524) on the dataref's value; the PW4056's are
-- 163 and 177 (PW_PPM p.486), the RB211's 171 (TCDS_RB211 p.17). Now the
-- readouts and pointers take their colour from oil_temp_color, the pointers
-- read oil_temp_tape and oil_press_tape (the type's limits on the tapes'
-- fixed marks), and the tapes' key frames have their marks at the model's
-- M.OIL_TEMP_TAPE and M.OIL_PRESS_TAPE.
local T = dofile("tests/lib/check.lua")("panel_oil_limits")
local P = dofile("tests/lib/panel.lua")
local D = dofile("plugins/xtlua/scripts/B747.40.xt.engines/B747.40.engine_display_model.lua")
local panel = P.load("747-400_custom.acf")
local E = "laminar/B747/engines/"
local COLOUR = {[0] = "white", [1] = "amber", [2] = "red"}

-- nothing on the panel reads the oil temperature's value for a colour now
local by_value = {}
for _, e in ipairs(panel) do
    for _, s in ipairs(e.show) do
        if s.dref:find("oil_temp_degC", 1, true) then by_value[#by_value + 1] = s.line end
    end
end
T.equal(#by_value, 0, "no colour from oil_temp_degC (lines " .. table.concat(by_value, ", ") .. ")")

-- the readouts (the compact and the full format): per engine one for each
-- colour, the right image, shown alone at its colour
local function top_group(name, path)
    local g = P.find(panel, {kind = "GROUP", name = name, path = path})
    T.check(g ~= nil, "GROUP " .. name)
    return g
end
local formats = {
    {"compact", top_group("Oil T LED", "Cmp Oil")},
    {"full", top_group("LED", "Oil Rows / Oil Temp$")},
}
for _, f in ipairs(formats) do
    local label, top = f[1], f[2]
    if top then
        local leds = P.find_all(panel, {kind = "gen_LED", under = top})
        T.equal(#leds, 12, label .. ": 12 oil temperature readouts")
        for n = 0, 3 do
            local mine = {}
            for _, e in ipairs(leds) do
                if e.dref == E .. "oil_temp_degC[" .. n .. "]" then mine[#mine + 1] = e end
            end
            T.equal(#mine, 3, label .. ": engine " .. (n + 1) .. ": three readouts of oil_temp_degC")
            for c = 0, 2 do
                local values = {[E .. "oil_temp_color[" .. n .. "]"] = c}
                local shown = {}
                for _, e in ipairs(mine) do
                    if P.shown(e, values, top) then shown[#shown + 1] = e end
                end
                T.equal(#shown, 1, string.format("%s: engine %d colour %d: one readout shown", label, n + 1, c))
                if shown[1] then
                    T.check(shown[1].image:match("%." .. COLOUR[c] .. "$") ~= nil,
                        string.format("%s: engine %d colour %d: the %s image (%s)", label, n + 1, c, COLOUR[c], shown[1].image))
                end
            end
        end
    end
end

-- the full format's pointers: the oil temperature's on oil_temp_tape with
-- the same colours; its key frames' marks at the model's tape marks
local ttape = top_group("Tape", "Oil Rows / Oil Temp$")
local tptrs = ttape and P.find_all(panel, {kind = "gen_pointer", under = ttape}) or {}
T.equal(#tptrs, 12, "oil temperature: 12 pointers")
local function has_frame(e, v)
    for _, k in ipairs(e.kf) do if k[1] == v then return true end end
    return false
end
for n = 0, 3 do
    local mine = {}
    for _, e in ipairs(tptrs) do
        if e.dref == E .. "oil_temp_tape[" .. n .. "]" then mine[#mine + 1] = e end
    end
    T.equal(#mine, 3, "engine " .. (n + 1) .. ": three oil temperature pointers on oil_temp_tape")
    for c = 0, 2 do
        local shown = {}
        for _, e in ipairs(mine) do
            if P.shown(e, {[E .. "oil_temp_color[" .. n .. "]"] = c}, ttape) then shown[#shown + 1] = e end
        end
        T.equal(#shown, 1, string.format("engine %d colour %d: one pointer shown", n + 1, c))
        local want = ({[0] = "ptr_%a+$", [1] = "_amber$", [2] = "_red$"})[c]
        if shown[1] then
            T.check(shown[1].image:match(want) ~= nil and (c > 0 or not shown[1].image:match("_%a+_%a+$")),
                string.format("engine %d colour %d: the %s pointer (%s)", n + 1, c, COLOUR[c], shown[1].image))
        end
    end
    for _, e in ipairs(mine) do
        T.check(P.ascending(e), "line " .. e.line .. ": ascending key frames")
        for name, v in pairs(D.OIL_TEMP_TAPE) do
            T.check(has_frame(e, v), string.format("line %d: a key frame at the tape's %s mark %g", e.line, name, v))
        end
        -- the marks where the panel draws them: the lower amber edge, the
        -- amber band and the red line (the red line at the tape's top)
        T.near(P.at(e, D.OIL_TEMP_TAPE.low), -16, 1e-9, "line " .. e.line .. ": the lower edge's mark")
        T.near(P.at(e, D.OIL_TEMP_TAPE.amber), 26, 1e-9, "line " .. e.line .. ": the amber band's mark")
        T.near(P.at(e, D.OIL_TEMP_TAPE.red), 38, 1e-9, "line " .. e.line .. ": the red line, the top")
    end
end

-- the oil pressure pointers on oil_press_tape: the tape's red line at 70 psi
-- (the pointer's lowest place), its top at 300
local ptape = top_group("Tape", "Oil Rows / Oil Pressure$")
local pptrs = ptape and P.find_all(panel, {kind = "gen_pointer", under = ptape}) or {}
T.equal(#pptrs, 12, "oil pressure: 12 pointers")
for _, e in ipairs(pptrs) do
    T.check(e.dref ~= nil and e.dref:match("^" .. E:gsub("%p", "%%%0") .. "oil_press_tape%[%d%]$") ~= nil,
        "line " .. e.line .. ": reads oil_press_tape (" .. tostring(e.dref) .. ")")
    T.near(P.at(e, D.OIL_PRESS_TAPE.red), P.at(e, 0), 1e-9, "line " .. e.line .. ": the red line at the bottom")
    T.check(P.at(e, D.OIL_PRESS_TAPE.red + 1) > P.at(e, D.OIL_PRESS_TAPE.red), "line " .. e.line .. ": rising above the red line")
    T.near(P.at(e, D.OIL_PRESS_TAPE.top), P.at(e, 999), 1e-9, "line " .. e.line .. ": the top at 300")
end

-- each type through the model: the pointer at the tape's marks at the type's
-- limits, the colour the model's
local function model(type, degc, psi, core)
    local s, inp = D.new(function() return 0 end), D.inputs()
    inp.type = type
    for n = 1, 4 do
        inp.cutoff[n], inp.running[n] = false, true
        inp.n2[n], inp.n3[n] = 0, 0           -- no spread
        inp.oil_degc[n], inp.oil_psi[n] = degc[n], psi[n]
    end
    if core then for n = 1, 4 do inp.n2[n], inp.n3[n] = core, core end end
    return D.update(s, inp, 0.1)
end
local e0 = P.find(panel, {kind = "gen_pointer", dref = E .. "oil_temp_tape[0]", under = ttape})
local p0 = P.find(panel, {kind = "gen_pointer", dref = E .. "oil_press_tape[0]", under = ptape})
for type, lim in pairs(D.OIL) do
    local o = model(type, {lim.temp_amber, lim.temp_red, lim.temp_low, 100}, {lim.press_red[1], 0, 0, 0})
    -- the RB211's band is at its red line (estimate: one limit, TCDS_RB211 p.17)
    local band = lim.temp_amber < lim.temp_red and 26 or 38
    T.near(P.at(e0, o.oil_temp_tape[1]), band, 1e-9, type .. ": the amber band's limit on its mark")
    T.near(P.at(e0, o.oil_temp_tape[2]), 38, 1e-9, type .. ": the red line's limit on the red line")
    T.near(P.at(e0, o.oil_temp_tape[3]), -16, 1e-9, type .. ": the lower edge on its mark")
    T.equal(o.oil_temp_color[2], 2, type .. ": red at the red line")
    T.near(P.at(p0, o.oil_press_tape[1]), P.at(p0, 0), 1e-9, type .. ": the oil pressure red line at the tape's")
end
-- the PW4056 at 165 °C: amber, the pointer in the band; before, white below
-- the CF6's band
local o = model("PW", {165, 162, 100, 100}, {150, 150, 150, 150})
T.equal(o.oil_temp_color[1], 1, "P&W 165 °C: amber")
T.check(P.at(e0, o.oil_temp_tape[1]) > 26 and P.at(e0, o.oil_temp_tape[1]) < 38, "P&W 165 °C: the pointer in the amber band")
T.equal(o.oil_temp_color[2], 0, "P&W 162 °C: white")
T.check(P.at(e0, o.oil_temp_tape[2]) < 26, "P&W 162 °C: the pointer below the amber band (before: in it)")
-- the RB211 at 60 psi: white, the pointer off the red line (before: on the
-- P&W's 70 psi red line)
o = model("RR", {100, 100, 100, 100}, {60, 30, 60, 60}, 80)
T.check(not o.oil_red[1] and P.at(p0, o.oil_press_tape[1]) > P.at(p0, 0), "RB211 60 psi at 80 % N3: white, above the red line")
T.check(o.oil_red[2] and P.at(p0, o.oil_press_tape[2]) == P.at(p0, 0), "RB211 30.8 psi at 80 % N3: red, on the red line")

T.done()
