-- Run from the repository root with LuaJIT: luajit tests/warning/cmc_erase_page_test.lua
-- The CMC's PRESENT LEG FAULTS page (B744.fms.pages.cmc.lua; N19-WARN-03,
-- N19-CMC-02 stage 1, notes/ATA-31-warning.md §13, §21) alone, with the CDU
-- framework stubbed and the CMC's record (B747.68.cmc_model.lua) filled by
-- hand: the present leg's FDEs four a page, "*" and the type and code above
-- each (LH_MAN p.49), ERASE> on a latchable STATUS (LH24 p.65; LH_MAN p.75),
-- which counts one more on the message's ERASE counter.
local T = dofile("tests/lib/check.lua")("cmc_erase_page")
local C = dofile("plugins/xtlua_keysystems/scripts/B747.68.xt.fms/B747.68.cmc_model.lua")

local f = assert(io.open("plugins/xtlua/scripts/B747.87.xt.warning/B747.87.xt.warning.lua", "rb"))
local fdes = C.parse(f:read("*a"))
f:close()
local find = {}
for k, d in ipairs(fdes) do find[d.level .. " " .. d.name] = k end
local s, list = C.new(), {}
local function seen(key, active, storable)
    local k = assert(find[key], key)
    C.observe(s, k, fdes[k], active, storable ~= false)
end

local counts = {}
for i = 0, 255 do counts[i] = 0 end
local env = setmetatable({
    find_dataref = function(name)
        if name == "laminar/B747/CAS/status_erase_count" then return counts end
        return 0
    end,
    fmsPages = {},
    fmsFunctions = {},
    fmsFunctionsDefs = {PLFAULTS = {}, CMC = {}, CONFTEST = {}, EMANP = {}, GRDTEST = {}},
    createPage = function(name) return {name = name} end,
    B747_cmc_plf = function() return C.plf(s, list) end,
}, {__index = _G})
local chunk = assert(loadfile("plugins/xtlua_keysystems/scripts/B747.68.xt.fms/activepages/B744.fms.pages.cmc.lua"))
setfenv(chunk, env)
chunk()
local plf = env.fmsPages.PLFAULTS
local defs = env.fmsFunctionsDefs.PLFAULTS
local BLANK = "                        "

-- nothing stored: the title and <RETURN only (no development pages)
do
    local page, small = plf:getPage(1, 1), plf:getSmallPage(1, 1)
    T.equal(page[1], "  PRESENT LEG FAULTS 1/1", "empty: the title")
    for n = 3, 11, 2 do T.equal(page[n], BLANK, "empty: line " .. n .. " blank") end
    T.equal(small[10], "------------------------", "empty: the line above 5L")
    T.equal(page[13], "<RETURN                 ", "empty: 6L <RETURN")
    T.equal(plf:getNumPages(1), 1, "empty: one page")
    T.check(not page[2]:find("THROTTLE", 1, true) and not page[1]:find("THROTTLE", 1, true),
        "no THROTTLE TESTS (N19-CMC-01's development page)")
end

-- five: two pages, four on the first in the order stored; ERASE> on the
-- latchable STATUS messages; a caution with its code (LH_MAN p.49)
seen("STATUS HYD OVHT SYS 1", true)
seen("CAUTION HYD PRESS SYS 1", true)
seen("STATUS DRIVE DISC 2", true)
seen("ADVISORY ALT ALERT SYS", true)
seen("STATUS BODY GR STRG SYS", true)
seen("ADVISORY ALT ALERT SYS", false)
do
    T.equal(plf:getNumPages(1), 2, "five: two pages")
    local page, small = plf:getPage(1, 1), plf:getSmallPage(1, 1)
    T.equal(page[1], "  PRESENT LEG FAULTS 1/2", "five: page 1 of 2")
    T.equal(page[3], "HYD OVHT SYS 1    ERASE>", "1L: a latchable STATUS, ERASE>")
    T.equal(small[2], "*STATUS:                ", "above 1L: shown, no code known")
    T.equal(page[5], "HYD PRESS SYS 1         ", "2L: a caution, no ERASE>")
    T.equal(small[4], "*CAUTION: 29 11 29 00   ", "above 2L: its type and code (LH_MAN p.49)")
    T.equal(page[7], "DRIVE DISC 2      ERASE>", "3L")
    T.equal(small[6], "*STATUS: 24 11 11 00    ", "above 3L: DRIVE DISC 2's code (LH24 p.65)")
    T.equal(page[9], "ALT ALERT SYS           ", "4L: stored in the leg though gone")
    T.equal(small[8], " ADVISORY:              ", "above 4L: no * (not shown now)")
    T.equal(page[11], BLANK, "5L blank (<ERASE STATUS: no source for it)")
    page = plf:getPage(2, 1)
    T.equal(page[1], "  PRESENT LEG FAULTS 2/2", "page 2 of 2")
    T.equal(page[3], "BODY GR STRG SYS  ERASE>", "page 2: 1L")
    T.equal(page[5], BLANK, "page 2: 2L blank")
    T.equal(env.fmsFunctionsDefs.PLFAULTS.L6[2], "CMC", "6L: back to the CMC MENU")
end

-- ERASE>: the right keys, one more on the message's counter; not on a
-- line without a latchable STATUS
do
    for k = 1, 4 do T.equal(defs["R" .. k][1], "cmcerase", k .. "R: ERASE") end
    env.fmsFunctions.cmcerase({pgNo = 1}, 3)
    T.equal(counts[26], 1, "3R on page 1: DRIVE DISC 2's counter 1")
    env.fmsFunctions.cmcerase({pgNo = 2}, 1)
    T.equal(counts[95], 1, "1R on page 2: BODY GR STRG SYS's counter 1")
    -- the counter as read lags (another plugin's dataref): counts on from its own
    counts[26] = 0
    env.fmsFunctions.cmcerase({pgNo = 1}, 3)
    T.equal(counts[26], 2, "a stale read: the counter still goes on (2)")
    env.fmsFunctions.cmcerase({pgNo = 1}, 2)
    env.fmsFunctions.cmcerase({pgNo = 2}, 3)
    local total = 0
    for i = 0, 255 do total = total + counts[i] end
    T.equal(total, 3, "2R (a caution) and a key without an FDE: nothing")
end

-- erased (the EIUs no longer show it): off the page (LH_MAN p.60)
seen("STATUS DRIVE DISC 2", false)
do
    local page = plf:getPage(1, 1)
    T.equal(page[7], "ALT ALERT SYS           ", "DRIVE DISC 2 erased: 3L the next")
    T.equal(page[9], "BODY GR STRG SYS  ERASE>", "4L: BODY GR STRG SYS")
    T.equal(plf:getNumPages(1), 1, "four left: one page")
end

T.done()
