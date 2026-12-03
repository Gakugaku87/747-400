-- Run from the repository root with LuaJIT: luajit tests/warning/cmc_plf_model_test.lua
-- (N19-CMC-02 stage 1) The CMC's present leg faults model
-- (B747.68.cmc_model.lua; notes/ATA-31-warning.md §21): the FDEs parsed
-- from the warning system's tables, flight phase screening with the
-- latchable STATUS messages' exception (LH_MAN p.60), "*" and the fault
-- codes (LH_MAN p.49), a new leg, the page's lines.
local T = dofile("tests/lib/check.lua")("cmc_plf_model")
local C = dofile("plugins/xtlua_keysystems/scripts/B747.68.xt.fms/B747.68.cmc_model.lua")

-- the FDEs of the real file
local f = assert(io.open("plugins/xtlua/scripts/B747.87.xt.warning/B747.87.xt.warning.lua", "rb"))
local text = f:read("*a")
f:close()
local fdes = C.parse(text)
local count, find = {}, {}
for k, d in ipairs(fdes) do
    count[d.level] = (count[d.level] or 0) + 1
    find[d.level .. " " .. d.name] = k
end
T.check(count.WARNING >= 20 and count.CAUTION >= 60 and count.ADVISORY >= 200 and count.STATUS >= 150,
    "the four tables read (" .. count.WARNING .. ", " .. count.CAUTION .. ", " .. count.ADVISORY .. ", " .. count.STATUS .. ")")
T.check(fdes[1].level == "WARNING" and fdes[#fdes].level == "STATUS", "warnings first, STATUS last")
local hyd = fdes[find["CAUTION HYD PRESS SYS 1"]]
T.check(hyd ~= nil and hyd.slot == 40 and hyd.code == "29 11 29 00" and not hyd.latch, "CAUTION HYD PRESS SYS 1: slot 40, 29 11 29 00 (LH_MAN p.49)")
local idg = fdes[find["STATUS ELEC IDG 2 VALVE"]]
T.check(idg ~= nil and idg.slot == 160 and idg.latch and idg.code == "24 11 30 00", "STATUS ELEC IDG 2 VALVE: 160, latchable, 24 11 30 00")
T.check(find["ADVISORY DRIVE DISC 1"] ~= nil and find["ADVISORY >DRIVE DISC 1"] == nil, "an advisory's > taken off")
T.check(find["ADVISORY ALT ALERT SYS"] ~= nil and find["STATUS ALT ALERT SYS"] ~= nil, "ALT ALERT SYS: the unused advisory slot and the STATUS")
local latch = 0
for _, d in ipairs(fdes) do if d.latch then latch = latch + 1 end end
T.equal(latch, 13, "13 latchable STATUS messages")
T.equal(#C.parse(""), 0, "no file: no FDEs")

-- screening: stored once active in a storable phase; on the ground below
-- 50 kt not (an estimate); a latchable STATUS in any phase
T.check(not C.storable(false, 30) and C.storable(false, 60) and C.storable(true, 0), "storable: in the air or above 50 kt")
local s = C.new()
local kh, ki = find["CAUTION HYD PRESS SYS 1"], find["STATUS ELEC IDG 2 VALVE"]
local ka = find["STATUS ALT ALERT SYS"]
C.observe(s, kh, fdes[kh], true, false)
C.observe(s, ki, fdes[ki], true, false)
local list, n = C.plf(s, {})
T.check(n == 1 and list[1].fde == fdes[ki], "on the ground at taxi: only the latchable STATUS")
C.observe(s, kh, fdes[kh], true, true)
C.observe(s, ka, fdes[ka], false, true)
list, n = C.plf(s, list)
T.check(n == 2 and list[2].fde == fdes[kh], "in the air: HYD PRESS SYS 1 stored, after the STATUS (order stored)")
T.equal(C.small_line(list[2]), "*CAUTION: 29 11 29 00   ", "the small line: * shown now, the type, the code")
T.equal(C.big_line(list[2]), "HYD PRESS SYS 1         ", "the big line: the name")
T.equal(C.big_line(list[1]), "ELEC IDG 2 VALVE  ERASE>", "a latchable STATUS: ERASE>")
C.observe(s, kh, fdes[kh], false, true)
list, n = C.plf(s, list)
T.check(n == 2 and C.small_line(list[2]) == " CAUTION: 29 11 29 00   ", "gone: still listed for the leg, without *")
C.observe(s, ki, fdes[ki], false, true)
list, n = C.plf(s, list)
T.check(n == 1 and list[1].fde == fdes[kh] and list[2] == nil, "the latchable STATUS erased: off the list (LH_MAN p.60: shown while active)")
C.observe(s, ka, fdes[ka], true, true)
list, n = C.plf(s, list)
T.equal(C.small_line(list[2]), "*STATUS: 34 16 02 00    ", "ALT ALERT SYS: its code (LH_MAN p.49)")
local kn = find["STATUS RADIO ALT RIGHT"]
C.observe(s, kn, fdes[kn], true, true)
list, n = C.plf(s, list)
T.equal(C.small_line(list[3]), "*STATUS:                ", "no code known: blank")
-- a new leg: none, until seen again
C.new_leg(s)
list, n = C.plf(s, list)
T.check(n == 0 and list[1] == nil, "a new leg: none")
C.observe(s, ka, fdes[ka], true, true)
list, n = C.plf(s, list)
T.equal(n, 1, "the new leg: ALT ALERT SYS still active, stored again")
T.done()
