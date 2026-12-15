-- The NDs' TERR and WXR selections without X-Plane (2026-12-15, the user's
-- 「PWSから」 after the PWS; GAP NAV-62; docs/overhaul/notes/ATA-34.md §31):
-- each EFIS control panel's TERR and WXR, one of them on an ND at a time,
-- and their automatic selection for a new look-ahead terrain or PWS alert
-- (the 405 and 570's: FCOM p.1585, 15.20.39).
--
--   local A = B747_nd_auto_model            -- in XTLua, after dofile
--   local A = dofile(".../B747.34.nd_auto_model.lua")   -- in the tests
--   local s = A.new()
--   local inp = A.inputs()                  -- fill it every frame
--   local out = A.update(s, inp)            -- out.terr[i], out.wxr[i]: the selections to have
--
-- - TERR selected on an ND deselects its WXR (FCOM p.1540: the TERR switch
--   "deselects weather radar display"), WXR its TERR (ATA34_2 p.210: a WXR
--   push disarms the terrain): an ND shows one or the other (FCOM p.1572).
-- - A new look-ahead terrain alert with TERR on neither ND selects TERR on
--   both (p.1542 item 1, p.1585); a new PWS alert with WXR on neither
--   selects WXR on both, and on an ND with TERR selected in any case ("weather
--   radar display replaces terrain display": p.1544). On an ND not in MAP,
--   MAP CTR, VOR or APP the selection is the FCOM's arming: shown when one
--   of those modes is selected, undone by the other switch before that
--   (p.1585: the ND shows the terrain and the radar only in those modes,
--   B747.61.xt.nd.lua). The selection stays after the alert (p.1585:
--   "selected automatically"); before, the PWS held the returns on only
--   while its alert lasted.
-- - The immediate windshear alert inhibits the automatic display of new
--   look-ahead terrain and PWS alerts (p.1583).
-- Estimates: a new alert is its level rising (none to caution or warning,
-- caution to warning); a terrain and a PWS alert new in the same frame, the
-- PWS's last (the radar's picture); both switches pushed in one frame (or
-- both on at a start), TERR kept.

local M = setmetatable({}, {})
B747_nd_auto_model = M

local function pair(v) return {v, v} end

function M.inputs()
    return {
        terr = pair(false),         -- TERR selected on this side, as read (the crew's pushes in it)
        wxr = pair(false),          -- WXR selected on this side (X-Plane's weather on)
        ta_new = false,             -- a new look-ahead terrain alert this frame
        pws_new = false,            -- a new PWS alert this frame
        ws = false,                 -- the immediate windshear alert
    }
end

function M.new()
    return {
        prev_terr = pair(false), prev_wxr = pair(false),
        out = {terr = pair(false), wxr = pair(false)},
    }
end

function M.update(s, inp)
    local out = s.out
    for i = 1, 2 do
        local terr, wxr = inp.terr[i], inp.wxr[i]
        local terr_up = terr and not s.prev_terr[i]
        local wxr_up = wxr and not s.prev_wxr[i]
        if terr and wxr then
            if wxr_up and not terr_up then terr = false else wxr = false end
        end
        out.terr[i], out.wxr[i] = terr, wxr
    end
    if not inp.ws then
        if inp.ta_new and not out.terr[1] and not out.terr[2] then
            for i = 1, 2 do out.terr[i], out.wxr[i] = true, false end
        end
        if inp.pws_new then
            local none = not out.wxr[1] and not out.wxr[2]
            for i = 1, 2 do
                if none or out.terr[i] then out.wxr[i], out.terr[i] = true, false end
            end
        end
    end
    for i = 1, 2 do s.prev_terr[i], s.prev_wxr[i] = out.terr[i], out.wxr[i] end
    return out
end

-- an alert's level rising: a new alert (none to caution or warning, caution
-- to warning)
function M.rising(prev, now)
    return (now or 0) > (prev or 0)
end

return M
