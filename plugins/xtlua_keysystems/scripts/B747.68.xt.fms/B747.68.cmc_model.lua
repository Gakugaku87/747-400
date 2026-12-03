-- 747-400 CMC present leg faults without X-Plane (N19-CMC-02 stage 1;
-- docs/overhaul/notes/ATA-31-warning.md §21): the flight deck effects (FDEs:
-- the EICAS warnings, cautions, advisories and STATUS messages) of the
-- present leg, as the CMC's PRESENT LEG FAULTS page lists them (LH_MAN p.46,
-- p.49, p.52-54, p.60):
--  - an FDE is stored once it is active in a storable flight phase (flight
--    phase screening: LH_MAN p.60). Which phases are storable is not in the
--    sources: in the air, or on the ground above STORE_KT (the takeoff and
--    landing rolls; estimate)
--  - the latchable STATUS messages (the EIUs' NVM) are the exception: shown
--    while active, in any phase (LH_MAN p.60); ERASE> on their line
--  - "*" before the FDE's type when it is shown now (LH_MAN p.49: on
--    EICAS; here the system's message raised, before the EICAS inhibits:
--    estimate), then its eight-digit fault code where a source gives it
--    (CODES; the others blank)
--  - a new leg at liftoff (the sources give no leg transition: estimate); a
--    new flight in the sim starts with none
--  - listed in the order they were stored (the sources' examples go by the
--    fault code, LH_MAN p.49, p.53; most codes are not known: estimate)
-- Not made: the CMCS fault messages and their correlation (the "<" and the
-- MSG pages), NON-FDE FAULTS, <ERASE STATUS, REPORT>, HELP>, the fault
-- history (the stored legs), EXISTING FAULTS.
-- Pure: the FDE list comes from the warning system's tables as text (parse),
-- the glue (B747.68.cmc_glue.lua) observes each FDE's state.
--   local C = B747_cmc_model                       -- in XTLua, after dofile
--   local C = dofile(".../B747.68.cmc_model.lua")  -- in the tests
local M = setmetatable({}, {})
B747_cmc_model = M

M.STORE_KT = 50
M.LEVELS = {"WARNING", "CAUTION", "ADVISORY", "STATUS"}
-- the warning system's tables (B747.87.xt.warning.lua) by FDE type
M.TABLES = {WARNING = "B747_CASwarningMsg", CAUTION = "B747_CAScautionMsg",
    ADVISORY = "B747_CASadvisoryMsg", STATUS = "B747_CASstatusMsg"}
-- the fault codes the sources give (type and name: the code)
M.CODES = {
    ["STATUS ELEC GEN SYS 3"] = "24 11 25 00",      -- LH_MAN p.76
    ["STATUS ELEC GEN SYS 4"] = "24 11 27 00",
    ["STATUS ELEC IDG 1 VALVE"] = "24 11 29 00",
    ["STATUS ELEC IDG 2 VALVE"] = "24 11 30 00",    -- LH_MAN p.49, p.76, p.82
    ["STATUS ELEC IDG 4 VALVE"] = "24 11 32 00",
    ["STATUS DRIVE DISC 2"] = "24 11 11 00",        -- LH24 p.64-65
    ["CAUTION HYD PRESS SYS 1"] = "29 11 29 00",    -- LH_MAN p.49
    ["STATUS ALT ALERT SYS"] = "34 16 02 00",       -- LH_MAN p.49
    ["STATUS RADIO ALT CENTER"] = "34 33 01 00",    -- LH_MAN p.57
    ["STATUS RADIO ALT LEFT"] = "34 33 02 00",
    ["STATUS NO LAND 3"] = "22 10 82 00",           -- LH_MAN p.53
    ["STATUS BLEED ASCTU B"] = "36 10 21 00",       -- LH_MAN p.65
    ["STATUS BLEED HP ENG 1"] = "36 10 35 00",      -- LH_MAN p.65
    ["STATUS BLEED HP ENG 2"] = "36 10 37 00",
    ["STATUS BLEED HP ENG 3"] = "36 10 39 00",
    ["STATUS BLEED HP ENG 4"] = "36 10 41 00",
}

-- the FDEs from the warning system's file (its text): a list of {level,
-- slot, name (without the advisory's ">"), latch (true for a latchable
-- STATUS), code}, warnings first, then cautions, advisories, STATUS
function M.parse(text)
    local list = {}
    for _, level in ipairs(M.LEVELS) do
        -- the table's longest assignment (the file declares them empty first)
        local body = ""
        for b in text:gmatch(M.TABLES[level] .. "%s*=%s*(%b{})") do
            if #b > #body then body = b end
        end
        for idx, name, rest in body:gmatch('{%s*DRindex%s*=%s*(%d+)%s*,%s*name%s*=%s*"([^"]*)"([^}]*)}') do
            name = name:gsub("^>", "")
            if name ~= "" then
                list[#list + 1] = {level = level, slot = tonumber(idx), name = name,
                    latch = rest:match('latch%s*=%s*"[^"]+"') ~= nil, code = M.CODES[level .. " " .. name]}
            end
        end
    end
    return list
end

function M.new()
    return {recs = {}, by = {}}
end

-- a new leg: none stored
function M.new_leg(s)
    s.recs, s.by = {}, {}
end

-- the k-th FDE (`fde`, from parse) seen active or not; `storable` the
-- flight phase's (M.storable). Stored on its first activity in a storable
-- phase (a latchable STATUS in any)
function M.observe(s, k, fde, active, storable)
    local r = s.by[k]
    if r then
        r.active = active
    elseif active and (storable or fde.latch) then
        r = {fde = fde, active = true}
        s.by[k] = r
        s.recs[#s.recs + 1] = r
    end
end

-- a storable flight phase: in the air, or above STORE_KT on the ground
function M.storable(air, gs_kt)
    return air or gs_kt > M.STORE_KT
end

-- the page's list (into `out`, reused): the stored FDEs, a latchable STATUS
-- only while active (LH_MAN p.60). Returns out and its length
function M.plf(s, out)
    local n = 0
    for _, r in ipairs(s.recs) do
        if r.active or not r.fde.latch then
            n = n + 1
            out[n] = r
        end
    end
    for i = n + 1, #out do out[i] = nil end
    return out, n
end

-- the page's lines for a record: the small one above ("*STATUS: 24 11 30
-- 00"), the big one (its name, ERASE> for a latchable STATUS)
function M.small_line(r)
    local t = (r.active and "*" or " ") .. r.fde.level .. ":"
    if r.fde.code then t = t .. " " .. r.fde.code end
    return string.format("%-24s", t)
end
function M.big_line(r)
    if r.fde.latch then return string.format("%-18s%6s", r.fde.name:sub(1, 18), "ERASE>") end
    return string.format("%-24s", r.fde.name:sub(1, 24))
end

return M
