-- Run from the repository root with LuaJIT: luajit tests/fms/alertness_model_test.lua
-- (2026-12-19, WARN-20) the FMC's crew alertness monitor
-- (plugins/xtlua_keysystems/scripts/B747.68.xt.fms/B747.68.alertness_model.lua):
-- FCOM p.1559, p.1606; ATA34_2 p.480 (T1 54 min in cruise above FL200, T2
-- 5 min in descent); the escalation an estimate (5 min to the warning, the
-- caution half way).
local T = dofile("tests/lib/check.lua")("alertness_model")
local A = dofile("plugins/xtlua_keysystems/scripts/B747.68.xt.fms/B747.68.alertness_model.lua")

local function inp(now, t)
    t = t or {}
    return {on = t.on ~= false, alt_ft = t.alt_ft or 35000, descent = t.descent or false, now = now}
end

-- cruise: the advisory 54 min after the last switch action
do
    local s = A.new(0)
    T.equal(A.update(s, inp(53 * 60 + 59)), A.NONE, "cruise: nothing at 53:59")
    T.equal(A.update(s, inp(54 * 60)), A.ADVISORY, "cruise: the advisory at 54 min (T1)")
    T.equal(A.update(s, inp(54 * 60 + 149)), A.ADVISORY, "the advisory 2:29 later still")
    T.equal(A.update(s, inp(54 * 60 + 150)), A.CAUTION, "the caution 2:30 after the advisory (estimate)")
    T.equal(A.update(s, inp(54 * 60 + 299)), A.CAUTION, "the caution 2:29 later still")
    T.equal(A.update(s, inp(54 * 60 + 300)), A.WARNING, "the warning 5 min after the advisory (estimate)")
    T.equal(A.update(s, inp(54 * 60 + 900)), A.WARNING, "the warning stays")
    A.activity(s, 54 * 60 + 901)
    T.equal(A.update(s, inp(54 * 60 + 902)), A.NONE, "a switch action: the message gone")
    T.equal(A.update(s, inp(54 * 60 + 901 + 54 * 60 - 1)), A.NONE, "the clock from the action: nothing 1 s before 54 min")
    T.equal(A.update(s, inp(54 * 60 + 901 + 54 * 60)), A.ADVISORY, "54 min after the action: the advisory again")
end

-- an action at each level ends it
do
    local s = A.new(0)
    A.update(s, inp(54 * 60))
    A.activity(s, 54 * 60 + 10)
    T.equal(A.update(s, inp(54 * 60 + 11)), A.NONE, "the advisory: an action ends it")
    s = A.new(0)
    A.update(s, inp(54 * 60))
    A.update(s, inp(54 * 60 + 150))
    A.activity(s, 54 * 60 + 160)
    T.equal(A.update(s, inp(54 * 60 + 161)), A.NONE, "the caution: an action ends it")
end

-- descent: 5 min (T2); the top of descent passed with no recent action:
-- the advisory at once
do
    local s = A.new(0)
    T.equal(A.update(s, inp(299, {descent = true})), A.NONE, "descent: nothing at 4:59")
    T.equal(A.update(s, inp(300, {descent = true})), A.ADVISORY, "descent: the advisory at 5 min (T2)")
    s = A.new(0)
    T.equal(A.update(s, inp(40 * 60)), A.NONE, "cruise 40 min without an action: nothing")
    T.equal(A.update(s, inp(40 * 60 + 1, {descent = true})), A.ADVISORY,
        "the top of descent passed 40 min after the last action: the advisory at once")
    s = A.new(0)
    A.activity(s, 100)
    T.equal(A.update(s, inp(200, {descent = true})), A.NONE, "past the top of descent 100 s after an action: nothing")
    T.equal(A.update(s, inp(400, {descent = true})), A.ADVISORY, "5 min after it: the advisory")
end

-- below 20,000 ft: inhibited, the clock starts again above
do
    local s = A.new(0)
    A.update(s, inp(54 * 60))
    T.equal(A.update(s, inp(54 * 60 + 1, {alt_ft = 19999})), A.NONE, "below 20,000 ft: inhibited")
    T.equal(A.update(s, inp(54 * 60 + 2, {alt_ft = 20000})), A.NONE, "back at 20,000 ft: nothing at once")
    T.equal(A.update(s, inp(54 * 60 + 1 + 54 * 60 - 1, {alt_ft = 20000})), A.NONE, "counted from the last moment below: 1 s short")
    T.equal(A.update(s, inp(54 * 60 + 1 + 54 * 60, {alt_ft = 20000})), A.ADVISORY, "54 min after it: the advisory")
end

-- off (the P&W and RR airplanes, no FMC working): nothing, the clock kept fresh
do
    local s = A.new(0)
    T.equal(A.update(s, inp(100 * 60, {on = false})), A.NONE, "off: nothing")
    T.equal(A.update(s, inp(100 * 60 + 1)), A.NONE, "on again: the clock from then")
    T.equal(A.update(s, inp(100 * 60 + 54 * 60)), A.ADVISORY, "54 min after: the advisory")
end

-- X-Plane's clock gone back (a new flight): counted again from then
do
    local s = A.new(1000)
    A.update(s, inp(1000 + 54 * 60))
    T.equal(s.level, A.ADVISORY, "clock: the advisory before the new flight")
    T.equal(A.update(s, inp(10)), A.NONE, "clock back to 10 s: nothing")
    T.equal(A.update(s, inp(10 + 54 * 60 - 1)), A.NONE, "54 min from the new clock less 1 s: nothing")
    T.equal(A.update(s, inp(10 + 54 * 60)), A.ADVISORY, "54 min from the new clock: the advisory")
end


T.done()
