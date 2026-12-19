-- The FMC's crew alertness monitor and its EICAS message PILOT RESPONSE
-- (WARN-20, 2026-12-19; notes/ATA-31-warning.md section 25). Sources:
--  - FCOM p.1559 (15.20.13), the 405 and 570 (the 109 after an SB): the FMC
--    watches the switch actions on the MCP, the EFIS and EICAS control
--    panels, the CDUs and the VHF/HF push-to-talk switches. A set time after
--    the last one, or the top of descent passed without a recent one, the
--    advisory PILOT RESPONSE; still none after a short time the caution,
--    then the warning. Any monitored switch ends it; inhibited below
--    20,000 ft. FCOM p.1606 (15.30.4): the three levels; p.1552: the
--    warning's siren silenced by the master reset.
--  - ATA34_2 p.480 (34-61 p.54, KLM's training manual): the times are the
--    airline's (its policy file in the navigation database); T1, crew
--    inactivity in cruise above FL200 before the advisory, 54 min; T2, in
--    descent, 5 min. p.481: the inputs (the VHF and HF transceivers' key
--    events, the CDUs' buttons, the EFIS modes, the EICAS switches, the MCP
--    modes).
--  - Estimates: from the advisory to the warning 5 min, the caution half
--    way (FCOM: "a brief time"; Boeing's patent US5243339, a design of
--    1988-1993 without a caution: the continuous aural 5 min after the
--    silent advisory). Below 20,000 ft nothing counted and nothing shown
--    (T1 counts inactivity above FL200; the clock starts again above it).
--    Climbing above FL200 counted as cruise (T1).
-- The switch actions come from the glue (B747.68.xt.fms.lua's
-- update_alertness): the CDU keys, and laminar/B747/fms/crew_action that
-- the modules handling the other switches change at each push.
local M = setmetatable({}, {})
B747_alertness_model = M

M.CRUISE_S = 54 * 60      -- T1 (ATA34_2 p.480)
M.DESCENT_S = 5 * 60      -- T2 (ATA34_2 p.480)
M.CAUTION_S = 150         -- advisory to caution (estimate)
M.WARNING_S = 150         -- caution to warning (estimate)
M.INHIBIT_FT = 20000      -- FCOM p.1559
M.NONE, M.ADVISORY, M.CAUTION, M.WARNING = 0, 1, 2, 3

-- `now` in seconds of X-Plane's time
function M.new(now)
    return {last = now, level = M.NONE, since = now}
end

-- a monitored switch action: the message gone, the time counted from now
function M.activity(s, now)
    s.last = now
    s.level = M.NONE
    s.since = now
end

-- inp: on (the function on the airplane and an FMC working), alt_ft (the
-- pressure altitude), descent (the FMC past the top of descent), now.
-- The level shown: M.NONE to M.WARNING
function M.update(s, inp)
    local now = inp.now
    -- X-Plane's clock gone back (a new flight): counted from now
    if now < s.since then M.activity(s, now) end
    if not inp.on or inp.alt_ft < M.INHIBIT_FT then
        M.activity(s, now)
        return M.NONE
    end
    if s.level == M.NONE then
        local limit = inp.descent and M.DESCENT_S or M.CRUISE_S
        if now - s.last >= limit then
            s.level = M.ADVISORY
            s.since = now
        end
    elseif s.level == M.ADVISORY and now - s.since >= M.CAUTION_S then
        s.level = M.CAUTION
        s.since = now
    elseif s.level == M.CAUTION and now - s.since >= M.WARNING_S then
        s.level = M.WARNING
        s.since = now
    end
    return s.level
end


return M
