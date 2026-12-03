-- 747-400 engine exceedance boxes without X-Plane. The box around a digital
-- engine indication turns red when the parameter reaches its operating limit
-- and stays red as a reminder after the parameter is back in the normal
-- range: the exceedance is stored. CANC turns a box white once its readout
-- is white again; RCL turns the stored ones red again (FCOM p.873; the
-- CF6's EIU: ATA70_80 p.345-346, p.355-356, where the box shows a maximum
-- exceedance stored in the engine exceedance memory). A CF6 N2 above its red
-- line for more than 20 s stays red (ATA70_80 p.345); a P&W N1 or N2 for
-- more than 5 s (PW_PPM p.470, p.472; 2026-12-04 N19-ENG-14). A new flight
-- clears what is stored: on the aircraft the box "self-cancels" when the
-- engine exceedance memory is erased (ATA70_80 p.334, PW_PPM p.470), in
-- maintenance from the CMC's EICAS maintenance page ENG EXCEED (ATA70_80
-- p.384), a stub in this aircraft's CMC; X-Plane keeps nothing from one
-- flight to the next (N19-ENG-26, notes/ATA-70-80.md §42: kept).
--
--   local X = B747_exceedance_model
--   local s = X.new()
--   local inp = X.inputs()                 -- fill it every frame
--   local out = X.update(s, inp, dt)       -- the same table every frame

-- a table with a metatable: XTLua keeps it as it is when it goes in a global
-- (a bare table would be copied there before the functions are added)
local M = setmetatable({}, {})
B747_exceedance_model = M

-- the boxed indications that have an operating limit (FCOM p.872-873;
-- fuel flow is boxed but has no limit). N3: the RB211 (no source).
M.PARAMS = {"n1", "egt", "n2", "n3"}
-- an indication above its red line for more than this many seconds stays
-- red after it is back (its box too: CANC leaves it red): the CF6's N2 20 s
-- (ATA70_80 p.345), the P&W's N1 and N2 5 s (PW_PPM p.470, p.472). None for
-- the CF6's N1 and EGT and the P&W's EGT (ATA70_80 p.334, p.355-356; PW_PPM
-- p.474 give none); the RB211: no source, none.
M.HOLD_S = {GE = {n2 = 20}, PW = {n1 = 5, n2 = 5}}
local NO_HOLD = {}

local function four(v) return {v, v, v, v} end

function M.inputs()
    local inp = {
        type = "PW",                -- "PW", "GE" or "RR"
        cancel = 0,                 -- CANC pushes since the last update
        recall = 0,                 -- RCL pushes since the last update
        red = {},                   -- [param][n]: the readout at its limit now (the display model's colour)
    }
    for _, p in ipairs(M.PARAMS) do inp.red[p] = four(false) end
    return inp
end

function M.new()
    -- over: seconds above the red line without a break; held: red for good
    local s = {stored = {}, cancelled = {}, over = {}, held = {}}
    s.out = {box_red = {}, red = {}}
    for _, p in ipairs(M.PARAMS) do
        s.stored[p], s.cancelled[p] = four(false), four(false)
        s.over[p], s.held[p] = four(0), four(false)
        s.out.box_red[p], s.out.red[p] = four(false), four(false)
    end
    return s
end

function M.update(s, inp, dt)
    local out = s.out
    local hold = M.HOLD_S[inp.type] or NO_HOLD
    for _, p in ipairs(M.PARAMS) do
        local limit, over, held = hold[p], s.over[p], s.held[p]
        for n = 1, 4 do
            if limit and inp.red[p][n] then
                over[n] = over[n] + dt
                if over[n] > limit then held[n] = true end
            else
                over[n] = 0
            end
        end
    end
    for _, p in ipairs(M.PARAMS) do
        local stored, cancelled, held = s.stored[p], s.cancelled[p], s.held[p]
        for n = 1, 4 do
            local red = inp.red[p][n] or held[n]
            out.red[p][n] = red
            if red then stored[n], cancelled[n] = true, false end
            -- CANC: white once the readout is white; RCL: the stored ones red again
            if inp.cancel > 0 and stored[n] and not red then cancelled[n] = true end
            if inp.recall > 0 and stored[n] then cancelled[n] = false end
            out.box_red[p][n] = red or (stored[n] and not cancelled[n])
        end
    end
    return out
end

return M
