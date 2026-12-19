-- Run from the repository root with LuaJIT: luajit tests/warning/alert_model_test.lua
-- The crew alerting model (plugins/xtlua/scripts/B747.87.xt.warning/B747.87.alert_model.lua)
-- against FCOM 15.10-15.20 (airplane 109): message order and pages
-- (p.1528, p.1548-1549), CANC/RCL (p.1530), master lights (p.1532, p.902),
-- and the inhibits (p.1586-1587, p.1593-1595, p.1600-1602).
local T = dofile("tests/lib/check.lua")("alert_model")
local A = dofile("plugins/xtlua/scripts/B747.87.xt.warning/B747.87.alert_model.lua")

local DT = 1 / 30
local function run(s, inp, seconds)
    local out
    for _ = 1, math.max(1, math.floor(seconds / DT + 0.5)) do out = A.update(s, inp, DT) end
    return out
end
-- one frame with a button pushed
local function push(s, inp, button)
    inp[button] = true
    local out = A.update(s, inp, DT)
    inp[button] = false
    return out
end
local function alerts(inp, list)
    inp.active = {}
    for _, a in ipairs(list) do inp.active[#inp.active + 1] = {name = a[1], level = a[2]} end
end
local function add(inp, name, level) inp.active[#inp.active + 1] = {name = name, level = level} end
local function texts(page)
    local t = {}
    for i, line in ipairs(page) do t[i] = line and line.text or "" end
    return t
end
-- in flight, engines running: no inhibit
local function flying()
    local s, inp = A.new(), A.inputs()
    inp.on_ground = false
    inp.fuel_cutoff = {false, false, false, false}
    inp.nose_gear_down = false
    inp.radio_alt, inp.ias = 10000, 300
    return s, inp
end

-- order: warnings, then cautions, then advisories, each newest first; memos
-- at the bottom of the page, newest lowest (FCOM p.1548-1549)
do
    local s, inp = flying()
    alerts(inp, {{"CABIN ALTITUDE", "warning"}, {"FUEL PRESS ENG 1", "caution"}, {"ELEC BUS ISLN 2", "advisory"},
        {"PARK BRAKE SET", "memo"}})
    run(s, inp, 1)
    add(inp, ">CONFIG GEAR", "warning")
    add(inp, "HYD PRESS SYS 1", "caution")
    add(inp, "PASS SIGNS ON", "memo")
    local out = run(s, inp, 1)
    local t = texts(out.pages[1])
    T.equal(t[1], ">CONFIG GEAR", "order: newest warning first")
    T.equal(t[2], "CABIN ALTITUDE", "order: older warning second")
    T.equal(t[3], "HYD PRESS SYS 1", "order: newest caution after the warnings")
    T.equal(t[4], "FUEL PRESS ENG 1", "order: older caution")
    T.equal(t[5], "ELEC BUS ISLN 2", "order: advisories after the cautions")
    T.equal(t[10], "PARK BRAKE SET", "order: older memo above")
    T.equal(t[11], "PASS SIGNS ON", "order: newest memo on the bottom line")
    T.equal(out.num_pages, 1, "order: one page")
    T.check(not out.show_page_number, "order: no page number on a single page")
end

-- pages: warnings on top of every page, page number with two pages or more
-- (FCOM p.1528, p.1549)
do
    local s, inp = flying()
    alerts(inp, {{"CABIN ALTITUDE", "warning"}, {">CONFIG GEAR", "warning"}, {">OVERSPEED", "warning"}})
    for i = 1, 12 do add(inp, "CAUTION " .. string.char(64 + i), "caution") end
    local out = run(s, inp, 1)
    T.equal(out.num_pages, 2, "pages: 3 warnings and 12 cautions make two pages of 11 lines")
    T.check(out.show_page_number, "pages: page number shown")
    T.equal(#out.pages[1], 11, "pages: page 1 full")
    T.equal(texts(out.pages[2])[1], texts(out.pages[1])[1], "pages: the warnings repeat on page 2")
    T.equal(#out.pages[2], 7, "pages: page 2 has the 3 warnings and 4 cautions")
    -- CANC: next page; on the last page the cautions go, warnings stay (p.1530)
    out = push(s, inp, "cancel")
    T.equal(out.page, 2, "CANC: page 2")
    out = push(s, inp, "cancel")
    T.equal(out.page, 1, "CANC on the last page: back to page 1")
    T.equal(#out.pages[1], 3, "CANC on the last page: only the warnings remain")
    T.equal(out.num_pages, 1, "CANC on the last page: one page")
    -- a caution after the cancel is shown (p.1530)
    add(inp, "NEW CAUTION", "caution")
    out = run(s, inp, 0.5)
    T.equal(texts(out.pages[1])[4], "NEW CAUTION", "after CANC: a new caution is shown")
    -- RCL: all back, page 1, RECALL while held and 1 s after (p.1528, p.1530)
    out = push(s, inp, "recall")
    T.equal(out.num_pages, 2, "RCL: the cancelled cautions are back")
    T.equal(out.page, 1, "RCL: page 1")
    T.check(out.recall, "RCL: RECALL shown")
    out = run(s, inp, 0.9)
    T.check(out.recall, "RCL: RECALL still shown 0.9 s after")
    out = run(s, inp, 0.2)
    T.check(not out.recall, "RCL: RECALL gone after 1 s")
end

-- warnings filling the page: one page, CANC does nothing (FCOM p.1549)
do
    local s, inp = flying()
    alerts(inp, {})
    for i = 1, 12 do add(inp, "WARNING " .. string.char(64 + i), "warning") end
    add(inp, "SOME CAUTION", "caution")
    local out = run(s, inp, 1)
    T.equal(out.num_pages, 1, "12 warnings: one page")
    T.check(not out.show_page_number, "12 warnings: no page number")
    out = push(s, inp, "cancel")
    T.equal(out.page, 1, "12 warnings: CANC stays on page 1")
end

-- a new caution while page 2 is shown appears on page 2, right under the
-- warnings; after RCL it is the top caution of page 1 (FCOM p.1549)
do
    local s, inp = flying()
    alerts(inp, {{"CABIN ALTITUDE", "warning"}})
    for i = 1, 12 do add(inp, "CAUTION " .. string.char(64 + i), "caution") end
    run(s, inp, 1)
    local out = push(s, inp, "cancel")
    T.equal(out.page, 2, "page 2 shown")
    add(inp, "NEW CAUTION", "caution")
    out = run(s, inp, 0.5)
    T.equal(texts(out.pages[2])[2], "NEW CAUTION", "new caution at the top of the page being viewed")
    out = push(s, inp, "recall")
    T.equal(texts(out.pages[1])[2], "NEW CAUTION", "after RCL: the newest caution heads page 1")
end

-- a new advisory goes under the cautions, at the top of the advisories; a
-- new caution above all of them (FCOM p.1548). Before, a new advisory went
-- to the top of the page, above older cautions (seen in s28_stab_trim)
do
    local s, inp = flying()
    alerts(inp, {{"STAB TRIM UNSCHD", "caution"}, {">FUEL LOW CTR L", "advisory"}})
    run(s, inp, 1)
    add(inp, ">STAB TRIM 2", "advisory")
    local out = run(s, inp, 1)
    local t = texts(out.pages[1])
    T.equal(t[1], "STAB TRIM UNSCHD", "new advisory: the older caution stays on top")
    T.equal(t[2], ">STAB TRIM 2", "the new advisory heads the advisories")
    T.equal(t[3], ">FUEL LOW CTR L", "the older advisory under it")
    add(inp, "FUEL PRESS CTR L", "caution")
    out = run(s, inp, 1)
    t = texts(out.pages[1])
    T.equal(t[1], "FUEL PRESS CTR L", "a new caution on top")
    T.equal(t[3], ">STAB TRIM 2", "the advisories stay under the cautions")
    -- a caution and an advisory together: the caution on top, the advisory
    -- first under the cautions
    add(inp, ">FUEL LOW CTR R", "advisory")
    add(inp, "FUEL PRESS CTR R", "caution")
    out = run(s, inp, 1)
    t = texts(out.pages[1])
    T.equal(t[1], "FUEL PRESS CTR R", "together: the caution on top")
    T.equal(t[4], ">FUEL LOW CTR R", "together: the advisory under the three cautions")
    T.equal(t[5], ">STAB TRIM 2", "then the older advisories")
end

-- master lights (FCOM p.1532, p.902)
do
    local s, inp = flying()
    alerts(inp, {{"CABIN ALTITUDE", "warning"}})
    local out = run(s, inp, 0.5)
    T.check(out.master_warning, "master WARNING on a new warning")
    out = push(s, inp, "master_reset")
    T.check(not out.master_warning, "master WARNING reset")
    add(inp, ">CONFIG GEAR", "warning")
    out = run(s, inp, 0.5)
    T.check(out.master_warning, "master WARNING again on another new warning")
    alerts(inp, {})
    out = run(s, inp, 0.5)
    T.check(not out.master_warning, "master WARNING out when the warnings are gone")
    alerts(inp, {{">ENG 2 SHUTDOWN", "caution"}})
    out = run(s, inp, 0.5)
    T.check(not out.master_caution, "no master CAUTION for ENG SHUTDOWN (FCOM p.902)")
    add(inp, "HYD PRESS SYS 1", "caution")
    out = run(s, inp, 0.5)
    T.check(out.master_caution, "master CAUTION on a new caution")
    alerts(inp, {{"ELEC BUS ISLN 2", "advisory"}})
    out = run(s, inp, 0.5)
    T.check(not out.master_caution, "master CAUTION out when the cautions are gone")
end

-- before start (FCOM p.1586): on the ground with every FUEL CONTROL CUTOFF,
-- cautions show but master CAUTION stays out; the engine's own messages are
-- hidden while its FUEL CONTROL is CUTOFF
do
    local s, inp = A.new(), A.inputs()
    alerts(inp, {{"HYD PRESS SYS 1", "caution"}, {"ELEC GEN OFF 2", "advisory"}, {"ENG 3 FAIL", "caution"}})
    local out = run(s, inp, 1)
    T.equal(texts(out.pages[1])[1], "HYD PRESS SYS 1", "before start: the caution is shown")
    T.check(not out.master_caution, "before start: no master CAUTION")
    for _, line in ipairs(out.pages[1]) do
        T.check(not line or line.text ~= "ELEC GEN OFF 2", "before start: ELEC GEN OFF 2 hidden")
        T.check(not line or line.text ~= "ENG 3 FAIL", "before start: ENG FAIL hidden on the ground")
    end
    inp.fuel_cutoff[2] = false
    out = run(s, inp, 1)
    local shown = false
    for _, line in ipairs(out.pages[1]) do if line and line.text == "ELEC GEN OFF 2" then shown = true end end
    T.check(shown, "FUEL CONTROL 2 RUN: ELEC GEN OFF 2 shown")
end
-- >NO AUTOLAND and >NO LAND 3 hidden on the ground until an engine start
-- (FCOM p.47; 6-3 step 5b)
do
    local s, inp = A.new(), A.inputs()
    alerts(inp, {{">NO AUTOLAND", "advisory"}, {">NO LAND 3", "advisory"}})
    local out = run(s, inp, 1)
    T.equal(#out.pages[1], 0, "before start: NO AUTOLAND and NO LAND 3 hidden")
    inp.fuel_cutoff[3] = false
    out = run(s, inp, 1)
    T.equal(table.concat(texts(out.pages[1]), "|"):find(">NO AUTOLAND", 1, true) ~= nil, true,
        "FUEL CONTROL 3 RUN: NO AUTOLAND shown")
end

-- engine start (FCOM p.1587): new cautions and advisories wait for the start
-- to end, except the start ones
do
    local s, inp = A.new(), A.inputs()
    inp.fuel_cutoff = {false, false, false, false}
    alerts(inp, {})
    run(s, inp, 1)
    inp.engine_start = true
    alerts(inp, {{"HYD PRESS SYS 2", "caution"}, {"ENG 2 START VLV", "caution"}})
    local out = run(s, inp, 1)
    local t = texts(out.pages[1])
    T.equal(t[1], "ENG 2 START VLV", "engine start: ENG START VLV shown")
    T.check(t[2] == nil or t[2] == "", "engine start: HYD PRESS SYS 2 held back")
    inp.engine_start = false
    out = run(s, inp, 0.5)
    T.equal(texts(out.pages[1])[1], "HYD PRESS SYS 2", "start over: the held caution shows, newest first")
    T.check(out.master_caution, "start over: and lights master CAUTION")
end
-- (2026-12-04, the engines' request) a STARTER CUTOUT on the ground holds
-- every other new caution and advisory 20 s, the start's own too (PW_PPM
-- p.523, ATA70_80 p.558); the ones shown already stay; in the air no hold
do
    local s, inp = A.new(), A.inputs()
    inp.fuel_cutoff = {false, false, false, false}
    alerts(inp, {{"FUEL PRESS ENG 1", "caution"}})
    run(s, inp, 1)
    add(inp, "STARTER CUTOUT 2", "caution")
    run(s, inp, 1)
    add(inp, "HYD PRESS SYS 2", "caution")
    add(inp, "ENG 2 START VLV", "advisory")
    push(s, inp, "master_reset")
    local out = run(s, inp, 1)
    local t = table.concat(texts(out.pages[1]), "|")
    T.check(t:find("STARTER CUTOUT 2", 1, true) ~= nil and t:find("FUEL PRESS ENG 1", 1, true) ~= nil,
        "STARTER CUTOUT on the ground: it and the one shown before stay: " .. t)
    T.check(not t:find("HYD PRESS SYS 2", 1, true) and not t:find("ENG 2 START VLV", 1, true),
        "the new caution and ENG START VLV held: " .. t)
    T.check(not out.master_caution, "held: no master CAUTION")
    out = run(s, inp, 17)
    T.check(not table.concat(texts(out.pages[1]), "|"):find("HYD PRESS SYS 2", 1, true), "19 s after: still held")
    out = run(s, inp, 1.5)
    t = table.concat(texts(out.pages[1]), "|")
    T.check(t:find("HYD PRESS SYS 2", 1, true) ~= nil and t:find("ENG 2 START VLV", 1, true) ~= nil,
        "20 s over: both shown: " .. t)
    T.check(out.master_caution, "20 s over: master CAUTION")
    -- in the air: none held
    s, inp = flying()
    alerts(inp, {{"STARTER CUTOUT 3", "caution"}})
    run(s, inp, 1)
    add(inp, "HYD PRESS SYS 3", "caution")
    out = run(s, inp, 0.5)
    T.check(table.concat(texts(out.pages[1]), "|"):find("HYD PRESS SYS 3", 1, true) ~= nil, "in the air: no hold")
end
-- (2026-11-12 review SF-3, SF-4, SF-5) >ENG n SHUTDOWN on the ground with
-- CUTOFF, without master CAUTION (FCOM p.902, p.1586; ATA70_80 p.230); a
-- message hidden before the start (CUTOFF) stays hidden when RUN comes in
-- the start, until the start ends (FCOM p.1587); ENG n FUEL VLV shows in
-- the start (p.1587's exception; the message's name FCOM p.900)
do
    local s, inp = A.new(), A.inputs()
    inp.fuel_cutoff = {true, true, true, true}
    alerts(inp, {{"ELEC GEN OFF 4", "advisory"}, {">ENG 4 SHUTDOWN", "caution"}})
    local out = run(s, inp, 1)
    local t = table.concat(texts(out.pages[1]), "|")
    T.check(t:find(">ENG 4 SHUTDOWN", 1, true) ~= nil, "on the ground, CUTOFF: >ENG 4 SHUTDOWN shown (before: hidden): " .. t)
    T.check(not t:find("ELEC GEN OFF 4", 1, true), "ELEC GEN OFF 4 hidden (CUTOFF)")
    T.check(not out.master_caution, "no master CAUTION for ENG SHUTDOWN")
    inp.engine_start = true
    run(s, inp, 1)
    inp.fuel_cutoff[4] = false             -- RUN at some 20 % N2
    alerts(inp, {{"ELEC GEN OFF 4", "advisory"}, {"ENG 4 FUEL VLV", "caution"}})
    out = run(s, inp, 1)
    t = table.concat(texts(out.pages[1]), "|")
    T.check(not t:find("ELEC GEN OFF 4", 1, true), "RUN in the start: ELEC GEN OFF 4 still hidden (before: shown for some 30 s): " .. t)
    T.check(t:find("ENG 4 FUEL VLV", 1, true) ~= nil, "in the start: ENG 4 FUEL VLV shown (before: held to the start's end): " .. t)
    inp.engine_start = false
    out = run(s, inp, 0.5)
    t = table.concat(texts(out.pages[1]), "|")
    T.check(t:find("ELEC GEN OFF 4", 1, true) ~= nil, "start over, the generator still off: ELEC GEN OFF 4 shown: " .. t)
end

-- takeoff (FCOM p.1593-1595): from 80 kt a new caution does not light master
-- CAUTION until RA 400 ft; from V1 a new warning does not light master
-- WARNING until RA 400 ft or 25 s
do
    local s, inp = A.new(), A.inputs()
    inp.fuel_cutoff = {false, false, false, false}
    inp.v1 = 150
    alerts(inp, {})
    run(s, inp, 1)                               -- slow on the ground: armed
    inp.ias = 120
    alerts(inp, {{"HYD PRESS SYS 3", "caution"}})
    local out = run(s, inp, 1)
    T.check(not out.master_caution, "takeoff, 120 kt: no master CAUTION")
    T.equal(texts(out.pages[1])[1], "HYD PRESS SYS 3", "takeoff: the message itself is shown")
    inp.ias = 160
    add(inp, "CABIN ALTITUDE", "warning")
    out = run(s, inp, 1)
    T.check(not out.master_warning, "takeoff, past V1: no master WARNING")
    inp.on_ground, inp.nose_gear_down, inp.radio_alt = false, false, 200
    out = run(s, inp, 1)
    T.check(not out.master_caution and not out.master_warning, "takeoff, RA 200 ft: still inhibited")
    inp.radio_alt = 450
    out = run(s, inp, 0.5)
    T.check(out.master_caution and out.master_warning, "takeoff, RA 400 ft: master lights come on")
end

-- rejected takeoff: the warning inhibit ends 25 s after V1, the caution
-- inhibit below 75 kt (FCOM p.1594; ATA31 p.180). The same at 20 and 45 fps.
for _, fps in ipairs({20, 30, 45}) do
    local dt = 1 / fps
    local function go(s, inp, seconds)
        local out
        for _ = 1, math.floor(seconds * fps + 0.5) do out = A.update(s, inp, dt) end
        return out
    end
    local s, inp = A.new(), A.inputs()
    inp.fuel_cutoff = {false, false, false, false}
    inp.v1 = 150
    alerts(inp, {})
    go(s, inp, 1)
    inp.ias = 155
    alerts(inp, {{"CABIN ALTITUDE", "warning"}, {"HYD PRESS SYS 3", "caution"}})
    local out = go(s, inp, 24)
    T.check(not out.master_warning, fps .. " fps RTO: no master WARNING 24 s after V1")
    out = go(s, inp, 2)
    T.check(out.master_warning, fps .. " fps RTO: master WARNING 26 s after V1")
    T.check(not out.master_caution, fps .. " fps RTO: master CAUTION still inhibited above 75 kt")
    inp.ias = 70
    out = go(s, inp, 0.5)
    T.check(out.master_caution, fps .. " fps RTO: master CAUTION below 75 kt")
end

-- the landing roll above 80 kt is not a takeoff (estimate)
do
    local s, inp = flying()
    alerts(inp, {})
    run(s, inp, 1)
    inp.on_ground, inp.nose_gear_down, inp.ias, inp.radio_alt = true, true, 140, 0
    run(s, inp, 1)
    alerts(inp, {{"HYD PRESS SYS 3", "caution"}})
    local out = run(s, inp, 0.5)
    T.check(out.master_caution, "landing roll at 140 kt: master CAUTION lights")
end

-- CONFIG GEAR is hidden from lift-off to RA 800 ft or 140 s after the nose
-- gear lifted off (FCOM p.1594)
do
    local s, inp = A.new(), A.inputs()
    inp.fuel_cutoff = {false, false, false, false}
    alerts(inp, {})
    run(s, inp, 1)
    inp.ias, inp.nose_gear_down = 160, false
    run(s, inp, 1)
    inp.on_ground, inp.radio_alt = false, 300
    alerts(inp, {{">CONFIG GEAR", "warning"}})
    local out = run(s, inp, 1)
    T.check(#out.pages[1] == 0 or out.pages[1][1].text ~= ">CONFIG GEAR", "after lift-off: CONFIG GEAR hidden")
    inp.radio_alt = 900
    out = run(s, inp, 0.5)
    T.equal(texts(out.pages[1])[1], ">CONFIG GEAR", "above RA 800 ft: CONFIG GEAR shown")
end

-- landing (FCOM p.1600-1602): with LAND 2/3 below RA 200 ft, master CAUTION
-- stays out for new cautions (not for >AUTOTHROT DISC and the others) until
-- 75 kt, 40 s or a go-around
do
    local s, inp = flying()
    inp.land_2_3, inp.radio_alt, inp.ias = true, 150, 140
    alerts(inp, {})
    run(s, inp, 1)
    alerts(inp, {{"HYD PRESS SYS 4", "caution"}})
    local out = run(s, inp, 1)
    T.check(not out.master_caution, "landing, LAND 3 below 200 ft: no master CAUTION")
    add(inp, ">AUTOTHROT DISC", "caution")
    out = run(s, inp, 0.5)
    T.check(out.master_caution, "landing: >AUTOTHROT DISC still lights master CAUTION")
    push(s, inp, "master_reset")
    inp.on_ground, inp.nose_gear_down, inp.radio_alt, inp.ias = true, true, 0, 70
    out = run(s, inp, 0.5)
    T.check(not out.master_caution, "landing, below 75 kt: a reset caution stays out")
end

-- the beeper: once for each caution that lights master CAUTION, also while
-- the light is on; not for ENG SHUTDOWN (FCOM p.1552, p.902)
do
    local s, inp = flying()
    alerts(inp, {})
    run(s, inp, 0.5)
    add(inp, "HYD PRESS SYS 1", "caution")
    local out = A.update(s, inp, DT)
    T.check(out.caution_beep, "beeper: a new caution")
    out = A.update(s, inp, DT)
    T.check(not out.caution_beep, "beeper: once")
    add(inp, "HYD PRESS SYS 2", "caution")
    out = A.update(s, inp, DT)
    T.check(out.master_caution and out.caution_beep, "beeper: a second caution while master CAUTION is lit")
    add(inp, ">ENG 3 SHUTDOWN", "caution")
    out = A.update(s, inp, DT)
    T.check(not out.caution_beep, "beeper: not for ENG SHUTDOWN")
    add(inp, "ELEC BUS ISLN 1", "advisory")
    out = A.update(s, inp, DT)
    T.check(not out.caution_beep, "beeper: not for an advisory")
end

-- BLEED ISLN L, R and BLEED HP ENG are advisories with the beeper, without
-- master CAUTION; >BLEED ISLN APU has none (FCOM p.619)
do
    local s, inp = flying()
    alerts(inp, {})
    run(s, inp, 0.5)
    add(inp, "BLEED ISLN L", "advisory")
    local out = A.update(s, inp, DT)
    T.check(out.caution_beep, "beeper: BLEED ISLN L")
    T.check(not out.master_caution, "BLEED ISLN L: no master CAUTION")
    out = A.update(s, inp, DT)
    T.check(not out.caution_beep, "beeper: BLEED ISLN L once")
    add(inp, "BLEED HP ENG 3", "advisory")
    out = A.update(s, inp, DT)
    T.check(out.caution_beep, "beeper: BLEED HP ENG 3")
    add(inp, ">BLEED ISLN APU", "advisory")
    out = A.update(s, inp, DT)
    T.check(not out.caution_beep, "beeper: not for >BLEED ISLN APU")
    s, inp = A.new(), A.inputs()
    alerts(inp, {{"BLEED ISLN R", "advisory"}})
    out = A.update(s, inp, DT)
    T.check(not out.caution_beep, "beeper: BLEED ISLN R not before start")
end

-- the beeper waits with the light: before start never, after the takeoff
-- inhibit when the light comes on (FCOM p.1586, p.1594)
do
    local s, inp = A.new(), A.inputs()
    alerts(inp, {{"HYD PRESS SYS 1", "caution"}})
    local out = A.update(s, inp, DT)
    T.check(not out.caution_beep, "beeper: not before start")
    s, inp = A.new(), A.inputs()
    inp.fuel_cutoff = {false, false, false, false}
    alerts(inp, {})
    run(s, inp, 1)
    inp.ias = 120
    alerts(inp, {{"HYD PRESS SYS 3", "caution"}})
    out = run(s, inp, 1)
    T.check(not out.caution_beep, "beeper: not during the takeoff inhibit")
    inp.on_ground, inp.nose_gear_down, inp.radio_alt = false, false, 450
    out = A.update(s, inp, DT)
    T.check(out.master_caution and out.caution_beep, "beeper: when the takeoff inhibit ends")
end

-- the bell and the resettable siren stop on a master reset, the other siren
-- does not; a new fire rings again (FCOM p.1550-1551)
do
    local s, inp = flying()
    alerts(inp, {{"FIRE ENG 2", "warning"}})
    local out = run(s, inp, 0.5)
    T.check(out.aural.bell and not out.aural.siren, "fire: bell, no siren")
    out = push(s, inp, "master_reset")
    T.check(not out.aural.bell and not out.master_warning, "fire: master reset stops the bell and the light")
    out = run(s, inp, 0.5)
    T.check(not out.aural.bell, "fire: the bell stays off while the fire goes on")
    add(inp, "FIRE APU", "warning")
    out = run(s, inp, 0.5)
    T.check(out.aural.bell and out.master_warning, "fire: a new fire rings again")

    s, inp = flying()
    alerts(inp, {{"CABIN ALTITUDE", "warning"}})
    out = run(s, inp, 0.5)
    T.check(out.aural.siren, "CABIN ALTITUDE: siren")
    out = push(s, inp, "master_reset")
    T.check(not out.aural.siren, "CABIN ALTITUDE: master reset stops the siren")

    s, inp = flying()
    alerts(inp, {{">CONFIG FLAPS", "warning"}})
    out = run(s, inp, 0.5)
    T.check(out.aural.siren, "CONFIG FLAPS: siren")
    out = push(s, inp, "master_reset")
    T.check(out.aural.siren and not out.master_warning, "CONFIG FLAPS: master reset puts the light out, not the siren")
    alerts(inp, {})
    out = run(s, inp, 0.2)
    T.check(not out.aural.siren, "CONFIG FLAPS: the siren stops with the condition")

    -- (2026-11-20, N19-WARN-02) CONFIG GEAR by a closed thrust lever only:
    -- the master reset silences the siren and puts out the lights (FCOM
    -- p.1556); the flaps a cause again: the siren back
    s, inp = flying()
    inp.config_gear_lever = true
    alerts(inp, {{">CONFIG GEAR", "warning"}})
    out = run(s, inp, 0.5)
    T.check(out.aural.siren and out.master_warning, "CONFIG GEAR by the thrust lever: siren and master WARNING")
    out = push(s, inp, "master_reset")
    T.check(not out.aural.siren and not out.master_warning, "CONFIG GEAR by the thrust lever: master reset silences the siren, the light out")
    out = run(s, inp, 1)
    T.check(not out.aural.siren, "CONFIG GEAR by the thrust lever: stays silent")
    inp.config_gear_lever = false
    out = run(s, inp, 0.2)
    T.check(out.aural.siren, "CONFIG GEAR: the flaps a cause too: the siren again")
    out = push(s, inp, "master_reset")
    T.check(out.aural.siren, "CONFIG GEAR by the flaps: the master reset does not stop the siren")
    alerts(inp, {})
    out = run(s, inp, 0.2)
    T.check(not out.aural.siren, "CONFIG GEAR: gone, the siren stops")
    inp.config_gear_lever = true
    alerts(inp, {{">CONFIG GEAR", "warning"}})
    out = run(s, inp, 0.5)
    T.check(out.aural.siren, "CONFIG GEAR by the thrust lever again later: sounds again (a new one)")

    -- (2026-11-24, the 2026-11-23 review's WARN-3) a further lever closed
    -- while it stands (the flight controls' 1 + the further ones): a new
    -- alert, the master WARNING and the siren again after a reset (ATA31
    -- p.209, p.214). Before, it stayed silent
    s, inp = flying()
    inp.config_gear_lever, inp.config_gear_lever_n = true, 1
    alerts(inp, {{">CONFIG GEAR", "warning"}})
    out = run(s, inp, 0.5)
    out = push(s, inp, "master_reset")
    T.check(not out.aural.siren and not out.master_warning, "CONFIG GEAR by one lever: reset, silent")
    out = run(s, inp, 0.5)
    T.check(not out.aural.siren, "the same lever: silent still")
    inp.config_gear_lever_n = 2
    out = run(s, inp, 0.5)
    T.check(out.aural.siren and out.master_warning, "a second lever closed (2): the siren and master WARNING again")
    out = push(s, inp, "master_reset")
    T.check(not out.aural.siren and not out.master_warning, "reset again: silent")
    out = run(s, inp, 0.5)
    T.check(not out.aural.siren, "the count unchanged: silent")
end

-- the wailer: while >AUTOPILOT DISC is shown, at least 1 s (FCOM p.1550)
do
    local s, inp = flying()
    alerts(inp, {{">AUTOPILOT DISC", "warning"}})
    local out = run(s, inp, 0.3)
    T.check(out.aural.wailer and not out.aural.siren, "AP disconnect: wailer, no siren")
    alerts(inp, {})
    out = run(s, inp, 0.5)
    T.check(out.aural.wailer, "AP disconnect: the wailer lasts 1 s")
    out = run(s, inp, 0.3)
    T.check(not out.aural.wailer, "AP disconnect: and then stops")
end
-- the 570 (GE): >AUTOPILOT DISC sounds the siren while it is shown, no
-- wailer (FCOM p.655, p.677, p.1551; 6-3 step 5b)
do
    local s, inp = flying()
    inp.ap_siren = true
    alerts(inp, {{">AUTOPILOT DISC", "warning"}})
    local out = run(s, inp, 0.3)
    T.check(out.aural.siren and not out.aural.wailer, "570, AP disconnect: siren, no wailer")
    out = push(s, inp, "master_reset")
    T.check(out.aural.siren, "570: the master reset does not stop it")
    alerts(inp, {})
    out = run(s, inp, 0.2)
    T.check(not out.aural.siren and not out.aural.wailer, "570: it stops with the message (no 1 s minimum)")
end

-- (2026-12-19) OVERSPEED's siren: the 109 before the SB not silenced by
-- the master reset (FCOM p.1551), the 405 and 570 silenced (p.1552), and
-- again when the message comes back
do
    local s, inp = flying()
    alerts(inp, {{">OVERSPEED", "warning"}})
    local out = run(s, inp, 0.3)
    T.check(out.aural.siren and out.master_warning, "109, OVERSPEED: siren and master WARNING")
    out = push(s, inp, "master_reset")
    T.check(out.aural.siren and not out.master_warning, "109: the master reset puts the light out, not the siren")

    s, inp = flying()
    inp.overspeed_reset = true
    alerts(inp, {{">OVERSPEED", "warning"}})
    out = run(s, inp, 0.3)
    T.check(out.aural.siren and out.master_warning, "570, OVERSPEED: siren and master WARNING")
    out = push(s, inp, "master_reset")
    T.check(not out.aural.siren and not out.master_warning, "570: the master reset silences the siren, the light out")
    out = run(s, inp, 1)
    T.check(not out.aural.siren, "570: silent while the overspeed goes on")
    alerts(inp, {})
    run(s, inp, 0.3)
    alerts(inp, {{">OVERSPEED", "warning"}})
    out = run(s, inp, 0.3)
    T.check(out.aural.siren and out.master_warning, "570: a new overspeed sounds again")
end

-- (WARN-20, 2026-12-19) PILOT RESPONSE: the warning's siren silenced by
-- the master reset (FCOM p.1552), the message staying; the caution's
-- beeper and master CAUTION (p.1606)
do
    local s, inp = flying()
    alerts(inp, {{">PILOT RESPONSE", "advisory"}})
    local out = run(s, inp, 0.3)
    T.check(not out.master_caution and not out.caution_beep, "PILOT RESPONSE advisory: no master CAUTION, no beeper")
    alerts(inp, {{">PILOT RESPONSE", "caution"}})
    out = A.update(s, inp, DT)
    T.check(out.master_caution and out.caution_beep, "PILOT RESPONSE caution: master CAUTION and the beeper")
    out = run(s, inp, 0.3)
    T.equal(out.pages[1][1].level, "caution", "PILOT RESPONSE caution: shown as a caution")
    alerts(inp, {{">PILOT RESPONSE", "warning"}})
    out = run(s, inp, 0.3)
    T.check(out.aural.siren and out.master_warning, "PILOT RESPONSE warning: siren and master WARNING")
    T.equal(out.pages[1][1].level, "warning", "PILOT RESPONSE warning: shown as a warning")
    out = push(s, inp, "master_reset")
    T.check(not out.aural.siren and not out.master_warning, "PILOT RESPONSE: the master reset silences the siren")
    out = run(s, inp, 1)
    T.check(not out.aural.siren, "PILOT RESPONSE: silent while the message stays")
end

-- (2026-12-19 review) a message changing its level is a new message at its
-- new level: at the top of that group, not in the old one's place (FCOM
-- p.1548: cautions above the advisories, the newest on top)
do
    local s, inp = flying()
    alerts(inp, {{"HYD PRESS SYS 1", "caution"}})
    run(s, inp, 0.3)
    add(inp, ">PILOT RESPONSE", "advisory")
    run(s, inp, 0.3)
    add(inp, "ELEC GEN OFF 1", "advisory")
    local out = run(s, inp, 0.3)
    T.equal(table.concat(texts(out.pages[1]), "|"):match("^[^|]*|[^|]*|[^|]*"), "HYD PRESS SYS 1|ELEC GEN OFF 1|>PILOT RESPONSE", "before: the caution, then the advisories newest first")
    alerts(inp, {{"HYD PRESS SYS 1", "caution"}, {">PILOT RESPONSE", "caution"}, {"ELEC GEN OFF 1", "advisory"}})
    out = run(s, inp, 0.3)
    T.equal(table.concat(texts(out.pages[1]), "|"):match("^[^|]*|[^|]*|[^|]*"), ">PILOT RESPONSE|HYD PRESS SYS 1|ELEC GEN OFF 1", "PILOT RESPONSE up to a caution: at the top of the cautions")
    T.equal(out.pages[1][1].level, "caution", "PILOT RESPONSE: shown as a caution")
    alerts(inp, {{"HYD PRESS SYS 1", "caution"}, {">PILOT RESPONSE", "advisory"}, {"ELEC GEN OFF 1", "advisory"}})
    out = run(s, inp, 0.3)
    T.equal(table.concat(texts(out.pages[1]), "|"):match("^[^|]*|[^|]*|[^|]*"), "HYD PRESS SYS 1|>PILOT RESPONSE|ELEC GEN OFF 1", "back down to an advisory: at the top of the advisories")
end

-- a fire past V1 rings when the takeoff inhibit ends (FCOM p.1594)
do
    local s, inp = A.new(), A.inputs()
    inp.fuel_cutoff = {false, false, false, false}
    inp.v1 = 150
    alerts(inp, {})
    run(s, inp, 1)
    inp.ias = 160
    alerts(inp, {{"FIRE ENG 4", "warning"}})
    local out = run(s, inp, 1)
    T.check(not out.aural.bell and not out.master_warning, "takeoff: no bell past V1")
    inp.on_ground, inp.nose_gear_down, inp.radio_alt = false, false, 450
    out = run(s, inp, 0.2)
    T.check(out.aural.bell and out.master_warning, "takeoff: the bell rings at RA 400 ft")
end

-- CANC on the last page reports the hidden cautions until RCL
do
    local s, inp = flying()
    alerts(inp, {{"HYD PRESS SYS 1", "caution"}})
    local out = run(s, inp, 0.5)
    T.check(not out.cancelled, "cancelled: nothing yet")
    out = push(s, inp, "cancel")
    T.check(out.cancelled, "cancelled: after CANC on the last page")
    out = push(s, inp, "recall")
    T.check(not out.cancelled, "cancelled: not after RCL")
end

-- STATUS messages: the newest on top, 11 lines a page; the cue for one not
-- shown yet, gone when the STATUS page is shown (FCOM p.1528, p.1545, p.1549)
do
    local s, inp = A.new(), A.inputs()          -- on the ground before engine start
    inp.status_active = {"HYDIM 1"}
    local out = run(s, inp, 0.5)
    inp.status_active = {"HYDIM 1", "DRIVE DISC 2"}
    out = run(s, inp, 0.5)
    T.equal(out.status_pages[1][1], "DRIVE DISC 2", "STATUS: the newest on top")
    T.equal(out.status_pages[1][2], "HYDIM 1", "STATUS: the older below")
    T.equal(out.status_num_pages, 1, "STATUS: one page")
    T.check(out.status_cue, "STATUS cue: new messages before engine start")
    inp.status_page_shown = true
    out = run(s, inp, 0.2)
    T.check(not out.status_cue, "STATUS cue: gone with the STATUS page shown")
    inp.status_page_shown = false
    out = run(s, inp, 0.2)
    T.check(not out.status_cue, "STATUS cue: stays gone for the messages seen")
    local twelve = {}
    for n = 1, 4 do twelve[#twelve + 1] = "HYD PRESS ENG " .. n; twelve[#twelve + 1] = "HYDIM " .. n end
    for n = 1, 4 do twelve[#twelve + 1] = "DRIVE DISC " .. n end
    inp.status_active = twelve
    out = run(s, inp, 0.2)
    T.equal(out.status_num_pages, 2, "STATUS: twelve messages make two pages")
    T.equal(#out.status_pages[2], 1, "STATUS: one line on page 2")
    T.check(out.status_cue, "STATUS cue: for the new ones")
    inp.status_active = {}
    out = run(s, inp, 0.2)
    T.equal(#out.status_pages[1], 0, "STATUS: cleared messages go")
    T.check(not out.status_cue, "STATUS cue: none without messages")
end

-- the STATUS cue waits from engine start until 30 min after lift-off, and
-- from RA 800 ft until 75 kt on landing (FCOM p.1593, p.1600)
do
    local s, inp = A.new(), A.inputs()
    run(s, inp, 0.5)
    inp.fuel_cutoff = {false, true, true, true}  -- engine 1 started
    run(s, inp, 0.5)
    inp.status_active = {"HYD PRESS DEM 2"}
    local out = run(s, inp, 0.5)
    T.check(not out.status_cue, "STATUS cue: not after engine start")
    T.equal(out.status_pages[1][1], "HYD PRESS DEM 2", "STATUS: the message is listed all the same")
    inp.fuel_cutoff = {true, true, true, true}  -- shut down again on the ground
    out = run(s, inp, 0.5)
    T.check(out.status_cue, "STATUS cue: back with every FUEL CONTROL CUTOFF on the ground")
    inp.fuel_cutoff = {false, true, true, true}
    out = run(s, inp, 0.5)
    T.check(not out.status_cue, "STATUS cue: inhibited by the next start")
    inp.on_ground, inp.nose_gear_down, inp.radio_alt, inp.ias = false, false, 3000, 250
    out = run(s, inp, 29 * 60)
    T.check(not out.status_cue, "STATUS cue: not 29 min after lift-off")
    out = run(s, inp, 2 * 60)
    T.check(out.status_cue, "STATUS cue: 31 min after lift-off")
    inp.status_page_shown = true
    run(s, inp, 0.2)
    inp.status_page_shown = false
    inp.radio_alt = 700
    inp.status_active = {"HYD PRESS DEM 2", "BLEED ASCTU A"}
    out = run(s, inp, 0.5)
    T.check(not out.status_cue, "STATUS cue: not below RA 800 ft on the approach")
    inp.on_ground, inp.radio_alt, inp.ias = true, 0, 120
    out = run(s, inp, 1)
    T.check(not out.status_cue, "STATUS cue: not on the landing roll above 75 kt")
    inp.ias = 70
    out = run(s, inp, 0.2)
    T.check(out.status_cue, "STATUS cue: below 75 kt")
end

-- (2026-11-23 review WARN-6) after a flight of less than 30 min the 30 min
-- from lift-off end on the ground too (FCOM p.1593 (15.20.47): from engine
-- start until 30 min after lift-off). Before, the cue stayed inhibited on
-- the ground until every FUEL CONTROL was CUTOFF
do
    local s, inp = A.new(), A.inputs()
    run(s, inp, 0.5)
    inp.fuel_cutoff = {false, false, false, false}
    run(s, inp, 0.5)
    inp.status_active = {"HYD PRESS DEM 2"}
    inp.on_ground, inp.nose_gear_down, inp.radio_alt, inp.ias = false, false, 3000, 250
    local out = run(s, inp, 20 * 60)
    T.check(not out.status_cue, "STATUS cue: 20 min flight, inhibited")
    inp.on_ground, inp.nose_gear_down, inp.radio_alt, inp.ias = true, true, 0, 70
    out = run(s, inp, 5 * 60)
    T.check(not out.status_cue, "STATUS cue: on the ground 25 min after lift-off, still inhibited")
    out = run(s, inp, 6 * 60)
    T.check(out.status_cue, "STATUS cue: on the ground 31 min after lift-off, the engines running: shown")
    inp.fuel_cutoff = {true, true, true, true}
    run(s, inp, 0.5)
    inp.fuel_cutoff = {false, false, false, false}
    inp.status_active = {"HYD PRESS DEM 2", "BLEED ASCTU A"}
    out = run(s, inp, 0.5)
    T.check(not out.status_cue, "STATUS cue: shut down and started again: inhibited from the new start")
end

-- the GPWS's PULL UP and WINDSHEAR light master WARNING; the master reset
-- puts it out (FCOM p.1532, p.1555)
do
    local s, inp = flying()
    local out = run(s, inp, 0.2)
    T.check(not out.master_warning, "GPWS: no warning, no master WARNING")
    inp.gpws_warning = true
    out = run(s, inp, 0.2)
    T.check(out.master_warning, "GPWS warning: master WARNING")
    T.check(out.num_pages <= 1 and #(out.pages[1] or {}) == 0, "and no EICAS message")
    T.check(not out.aural.siren and not out.aural.bell, "and no EICAS aural")
    out = push(s, inp, "master_reset")
    out = run(s, inp, 0.2)
    T.check(not out.master_warning, "master reset: out while PULL UP lasts")
    inp.gpws_warning = false
    out = run(s, inp, 0.2)
    inp.gpws_warning = true
    out = run(s, inp, 0.2)
    T.check(out.master_warning, "a new GPWS warning: lit again")
    inp.gpws_warning = false
    out = run(s, inp, 0.2)
    T.check(not out.master_warning, "the warning gone: out")
end

-- (2026-12-19, WARN-03) the FIRE/OVHT TEST: the bell and master WARNING
-- while the test runs with the detection powered (a fire light lit); one
-- master reset silences the bell for the whole test, TEST IN PROG becoming
-- FIRE TEST PASS included; a new test rings it again; no bell without a
-- fire light (the detection unpowered: FIRE TEST FAIL alone). FCOM p.919,
-- ATA31 p.173
do
    local s, inp = flying()
    alerts(inp, {{">TEST IN PROG", "warning"}})
    inp.fire_lights = true
    local out = run(s, inp, 0.5)
    T.check(out.aural.bell and out.master_warning, "fire test: the bell and master WARNING")
    out = push(s, inp, "master_reset")
    out = run(s, inp, 0.5)
    T.check(not out.aural.bell and not out.master_warning, "fire test: the master reset stops the bell and the light")
    alerts(inp, {{">FIRE TEST PASS", "warning"}})
    out = run(s, inp, 0.5)
    T.check(not out.aural.bell, "fire test: PASS replacing TEST IN PROG, the bell stays off (the same test)")
    T.check(out.master_warning, "fire test: PASS, a new warning message, lights master WARNING (FCOM p.1532)")
    alerts(inp, {})
    inp.fire_lights = false
    out = run(s, inp, 0.5)
    T.check(not out.aural.bell and not out.master_warning, "fire test released: all off")
    alerts(inp, {{">TEST IN PROG", "warning"}})
    inp.fire_lights = true
    out = run(s, inp, 0.5)
    T.check(out.aural.bell, "a new fire test: the bell again")
    alerts(inp, {{">FIRE TEST PASS", "warning"}})
    out = run(s, inp, 0.5)
    T.check(out.aural.bell, "not reset: the bell through PASS while the switch is held")
    alerts(inp, {})
    inp.fire_lights = false
    run(s, inp, 0.5)
    alerts(inp, {{">FIRE TEST FAIL", "warning"}})
    out = run(s, inp, 0.5)
    T.check(not out.aural.bell and out.master_warning, "no fire light (the detection unpowered): no bell, FAIL lights master WARNING")
    alerts(inp, {})
    inp.fire_lights = true
    out = run(s, inp, 0.5)
    T.check(not out.aural.bell, "a fire light without a test message: no bell from the test (a fire rings by its message)")
end

T.done()
