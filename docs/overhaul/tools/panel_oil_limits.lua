-- Rewrite the custom acf's secondary EICAS oil temperature and pressure
-- indications to take each engine type's limits from the engine indication
-- model (2026-12-04, N19-ENG-15, 16; notes/ATA-70-80.md §42). Run from the
-- repository root:
--   luajit docs/overhaul/tools/panel_oil_limits.lua <acf in> <acf out>
-- It prints every change. Before, the panel drew the CF6's limits for every
-- type: the oil temperature readouts and pointers amber above 160 °C and
-- below 50, red from 175 (ATA70_80 p.524), on the dataref's value.
--   oil temperature readouts (the compact and the full format): white,
--     amber, red by laminar/B747/engines/oil_temp_color[n] (0, 1, 2: the
--     model's colour for the type: PW_PPM p.486, TCDS_RB211 p.17); the two
--     amber readouts (above the band, below the lower edge) become one
--   oil temperature pointers (the full format): the same colours, reading
--     oil_temp_tape[n] (the temperature with the type's lower edge, amber
--     band and red line on the tape's marks at 50, 160 and 175: the key
--     frames stay)
--   oil pressure pointers (the full format): reading oil_press_tape[n] (the
--     pressure with the type's red line on the tape's red line at 70 psi:
--     the CF6's 10-35 psi, the RB211's 25/35 psi: TCDS_RB211 p.20)
-- The readouts keep showing oil_temp_degC and oil_press_psi.
local src, dst = arg[1], arg[2]
assert(src and dst, "usage: panel_oil_limits.lua <acf in> <acf out>")
local F = "laminar/B747/engines/"

local lines = {}
for l in io.lines(src) do lines[#lines + 1] = l:gsub("\r$", "") end

local out = {}
local groups = {}                   -- {name, indent}
local changes = 0
local function note(i, what)
    changes = changes + 1
    local p = {}
    for k = 1, #groups do p[k] = groups[k].name end
    print(string.format("%d\t%s\t%s", i, table.concat(p, " > "), what))
end
local function path()
    local p = {}
    for k = 1, #groups do p[k] = groups[k].name end
    return table.concat(p, " > ")
end
-- the section of the current group path
local function section()
    local p = path()
    if p:find("Oil T LED", 1, true) or (p:find("> Oil Temp >", 1, true) and p:find("> LED", 1, true)) then
        return "temp_led"
    elseif p:find("> Oil Temp >", 1, true) and p:find("> Tape", 1, true) then
        return "temp_tape"
    elseif p:find("> Oil Pressure >", 1, true) and p:find("> Tape", 1, true) then
        return "press_tape"
    end
end
local LED_COLOR = {Redline = 2, ["Amber Hi"] = 1, Normal = 0}
local function led_color()
    for k = #groups, 1, -1 do
        local c = LED_COLOR[groups[k].name]
        if c then return c end
    end
end

local i = 1
local skip_to_indent = nil          -- skipping a group until its END_GROUP at this indent
local skip_block = false            -- skipping an instrument until the blank line after it
local instr = nil                   -- the instrument being copied: {color = c}
while i <= #lines do
    local line = lines[i]
    local ind, rest = line:match("^(%s*)(.*)$")
    if skip_to_indent then
        if rest == "END_GROUP" and #ind == skip_to_indent then skip_to_indent = nil end
        i = i + 1
    elseif skip_block then
        if rest == "" then skip_block = false end
        i = i + 1
    else
        local g = rest:match("^GROUP%s*(.*)$")
        if g then
            while #groups > 0 and groups[#groups].indent >= #ind do table.remove(groups) end
            groups[#groups + 1] = {name = g, indent = #ind}
            instr = nil
            if g == "Amber Lo" and section() == "temp_led" then
                note(i, "deleted (the amber readouts are one, by oil_temp_color)")
                table.remove(groups)
                skip_to_indent = #ind
            elseif g == "Amber Hi" and section() == "temp_led" then
                out[#out + 1] = ind .. "GROUP Amber"
                note(i, "renamed Amber")
            else
                out[#out + 1] = line
            end
            i = i + 1
        elseif rest == "END_GROUP" then
            while #groups > 0 and groups[#groups].indent >= #ind do table.remove(groups) end
            instr = nil
            out[#out + 1] = line
            i = i + 1
        else
            local sec = section()
            local kind, gen = rest:match("^(gen_%a+) (.*)$")
            -- only the readouts and pointers (not the tapes' backgrounds)
            if kind and kind ~= "gen_LED" and kind ~= "gen_pointer" then sec = nil end
            if gen then
                instr = nil
                if sec == "temp_tape" and gen:match("Amber Lo$") then
                    note(i, gen .. ": deleted (one amber pointer, by oil_temp_color)")
                    skip_block = true
                    i = i + 1
                else
                    if sec == "temp_led" then
                        instr = {color = led_color()}
                    elseif sec == "temp_tape" then
                        local c = 0
                        if gen:match(" Red$") then c = 2 elseif gen:match(" Amber Hi$") then c = 1 end
                        instr = {color = c}
                    elseif sec == "press_tape" then
                        instr = {press = true}
                    end
                    if sec == "temp_tape" and gen:match(" Amber Hi$") then
                        out[#out + 1] = (line:gsub(" Amber Hi$", " Amber"))
                        note(i, gen .. ": renamed " .. gen:gsub(" Amber Hi$", " Amber"))
                    else
                        out[#out + 1] = line
                    end
                    i = i + 1
                end
            elseif (sec == "temp_led" or sec == "temp_tape")
                and rest:match("^SHOW_%u+ %S+ " .. F:gsub("%p", "%%%0") .. "oil_temp_degC%[%d%]$") then
                note(i, "dropped '" .. rest .. "'")
                i = i + 1
            elseif instr and rest:match("^DATAREF ") then
                local n = rest:match("%[(%d)%]$")
                if instr.color then
                    if sec == "temp_tape" then
                        out[#out + 1] = ind .. "DATAREF " .. F .. "oil_temp_tape[" .. n .. "]"
                        note(i, "DATAREF oil_temp_tape[" .. n .. "] (oil_temp_degC before)")
                    else
                        out[#out + 1] = line
                    end
                    out[#out + 1] = ind .. string.format("SHOW_EQUAL %.6f %soil_temp_color[%s]", instr.color, F, n)
                    note(i, string.format("+ SHOW_EQUAL %d oil_temp_color[%s]", instr.color, n))
                elseif instr.press and rest:match("oil_press_psi%[%d%]$") then
                    out[#out + 1] = ind .. "DATAREF " .. F .. "oil_press_tape[" .. n .. "]"
                    note(i, "DATAREF oil_press_tape[" .. n .. "] (oil_press_psi before)")
                else
                    out[#out + 1] = line
                end
                i = i + 1
            else
                if rest == "" then instr = nil end
                out[#out + 1] = line
                i = i + 1
            end
        end
    end
end

local f = assert(io.open(dst, "wb"))
f:write(table.concat(out, "\r\n"), "\r\n")
f:close()
io.stderr:write(string.format("%d changes, %d -> %d lines\n", changes, #lines, #out))
