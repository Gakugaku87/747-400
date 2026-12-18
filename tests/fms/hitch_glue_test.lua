-- Run from the repository root with LuaJIT: luajit tests/fms/hitch_glue_test.lua
-- (2026-12-18; notes/ATA-34-61-FMC.md §215) The FMS module's long frames,
-- part by part (B747.68.hitch_glue.lua), on a clock the test moves: a frame
-- of 0.2 s or less writes nothing; a longer one appends its parts of 0.03 s
-- or more, in order, each with the change of the Lua memory in it (a part's
-- allocations a rise, the collector's sweep a drop), with the whole and the
-- Lua memory, to Output/B747_hitches.txt; a long frame with no such part
-- says so; a frame's parts are not carried to the next; the first part
-- counts from the frame's start; 60 lines a load at most. Then the FMS
-- module as XTLua runs it (tests/lib/xtlua.lua): its after_physics marks
-- the parts, and a slow update_preds is named in the line (between econ's
-- mark and its own); the frames that return early (no simconfig yet: the
-- part "sim config"; a flight's start before the warm-up) write theirs too.
local T = dofile("tests/lib/check.lua")("hitch_glue")
local GLUE = "plugins/xtlua_keysystems/scripts/B747.68.xt.fms/B747.68.hitch_glue.lua"
local LOG = "Output/B747_hitches.txt"

-- the clock (the glue and init.lua take os.clock when they load) and the
-- hitch log's lines
local now = 1000
local lines = {}
local real_os, real_io = os, io
local fake_os = setmetatable({clock = function() return now end}, {__index = real_os})
local fake_io = setmetatable({open = function(path, mode)
    if path ~= LOG then return real_io.open(path, mode) end
    local buf = {}
    return {
        write = function(_, ...)
            for i = 1, select("#", ...) do buf[#buf + 1] = tostring((select(i, ...))) end
        end,
        close = function() lines[#lines + 1] = {text = table.concat(buf), mode = mode} end,
    }
end}, {__index = real_io})
os, io = fake_os, fake_io

-- the file alone; a part {name, seconds, work}: work runs inside the part
dofile(GLUE)
local function frame(parts, tail)
    B747_fms_parts_start()
    for _, p in ipairs(parts) do
        now = now + p[2]
        if p[3] then p[3]() end
        B747_fms_part(p[1])
    end
    now = now + (tail or 0)
    B747_fms_parts_end()
end
local function text(i) return lines[i] and lines[i].text or "" end
-- about 4.2 MB of strings (1 KB each; LuaJIT keeps one copy of equal
-- strings, so each call's are its own)
local calls = 0
local function strings()
    calls = calls + 1
    local t = {}
    for i = 1, 4096 do t[i] = string.rep("x", 1024) .. calls .. ":" .. i end
    return t
end

frame({{"navdb load", 0.01}, {"preds", 0.08}, {"cdu L", 0.04}}, 0.02)
T.equal(#lines, 0, "a frame of 0.15 s: no line")
frame({{"navdb load", 0.01}, {"preds", 0.40}, {"vnav", 0.04}, {"cdu L", 0.02}}, 0.03)
T.equal(#lines, 1, "a frame of 0.50 s: one line")
T.equal(lines[1] and lines[1].mode, "a", "appended to the hitch log")
T.check(text(1):match("xtlua B747%.68%.xt%.fms%.lua after_physics's parts: preds 0%.40 %([%+%-]0%.%d MB%), "
    .. "vnav 0%.04 %([%+%-]0%.%d MB%) %(all 0%.50 s; Lua "),
    "its parts of 0.03 s or more, in order, each with its memory change, and the whole: " .. text(1))
T.check(text(1):match("^%d%d%d%d%-%d%d%-%d%d %d%d:%d%d:%d%d xtlua "), "the date and time first: " .. text(1))
T.check(text(1):match("; Lua %d+ to %d+ MB%)\n$"), "the plugin's Lua memory before and after: " .. text(1))
local small = {}
for i = 1, 12 do small[i] = {"part " .. i, 0.02} end
frame(small, 0.01)
T.check(text(2):find("parts: none over 0.03 s (all 0.25 s;", 1, true), "a long frame without a long part: " .. text(2))
T.check(not text(2):find("preds", 1, true), "the frame before's parts not carried over")
frame({{"cmc", 0.25}})
T.check(text(3):match("parts: cmc 0%.25 %([%+%-]0%.%d MB%) %(all 0%.25 s;"), "the first part from the frame's start: " .. text(3))
-- a part that allocates: a rise; the collector's sweep in a part: a drop
-- (the collector stopped between, so that its steps do not blur the sizes)
collectgarbage("collect")
collectgarbage("stop")
local kept
frame({{"lnav", 0.01, function() kept = strings() end}, {"preds", 0.30, function() kept[#kept + 1] = strings() end}})
T.check(text(4):match("parts: preds 0%.30 %(%+4%.%d MB%) %(all 0%.31 s;"),
    "a part's allocations (about 4.2 MB) as a rise, the short part before not shown: " .. text(4))
kept = nil
frame({{"cmc", 0.30, function() collectgarbage("collect") end}})
T.check(text(5):match("parts: cmc 0%.30 %(%-[78]%.%d MB%) %(all 0%.30 s;"),
    "the collector's sweep of both parts' strings (about 8.4 MB) in a part as a drop: " .. text(5))
collectgarbage("restart")
for _ = 1, 70 do frame({{"preds", 0.3}}) end
T.equal(#lines, 60, "60 lines a load at most")
B747_fms_parts_start, B747_fms_part, B747_fms_parts_end = nil, nil, nil

-- the FMS module as XTLua runs it (magvar_glue_test's start), the clock
-- moved by the frames' 0.02 s outside after_physics only
lines = {}
B747_NAVDB_FOLDER = "tests/fms/data/navdb/"
local xtlua = dofile("tests/lib/xtlua.lua")
local rt = xtlua.new{}
local fms = rt:load("plugins/xtlua_keysystems/scripts/B747.68.xt.fms/B747.68.xt.fms.lua")
rt:set("laminar/B747/simconfig", '{"SIM":{"weight_display_units":"KGS","kgs_to_lbs":2.20462},"PLANE":{"thrust_ref":"EPR","engines":"PW4056"}}')
rt:set("laminar/B747/newsimconfig", 1)
rt:set("sim/operation/prefs/startup_running", 1)
rt:set("sim/flightmodel/failures/onground_any", 1)
rt:set("sim/flightmodel/weight/m_fuel_total", 100000)
rt:set("sim/flightmodel/weight/m_total", 270000)
rt:set("sim/flightmodel/position/latitude", 35.76)
rt:set("sim/flightmodel/position/longitude", 140.39)
rt:callout("flight_start")
local function frames(seconds)
    for _ = 1, math.floor(seconds * 30 + 0.5) do
        now = now + 0.02
        rt:frame(1 / 30)
    end
end
frames(5)
T.equal(#lines, 0, "the module's frames, short: no line")
local preds = fms.ns.update_preds
T.equal(type(preds), "function", "the module's update_preds")
fms.ns.update_preds = function(...)
    now = now + 0.3
    return preds(...)
end
frames(1 / 30)
fms.ns.update_preds = preds
local parts = nil
for i = 1, #lines do
    if text(i):find("after_physics's parts:", 1, true) then parts = text(i) end
end
T.check(parts and parts:match("after_physics's parts: preds 0%.30 %([%+%-]%d+%.%d MB%) %(all 0%.30 s; Lua "),
    "update_preds slow: its part named, nothing else long: " .. tostring(parts))
local whole = nil
for i = 1, #lines do
    if text(i):find("xtlua B747.68.xt.fms.lua after_physics 0.30 s", 1, true) then whole = text(i) end
end
T.check(whole ~= nil, "and init.lua's line for the whole callout")
frames(1)
T.equal(#lines, 2, "the next frames short again: no more lines")

-- (2026-12-18 evening) the frames that return early write their line too
-- (X-Plane's reloads: 0.28 to 0.57 s of after_physics without it, 70 to
-- 106 s after each scenario's start): no simconfig (hasSimConfig's time the
-- part "sim config"), and before the warm-up (a flight's start: the
-- alignment scheduled, then the wait for it)
local function parts_lines()
    local t = {}
    for i = 1, #lines do
        if text(i):find("after_physics's parts:", 1, true) then t[#t + 1] = text(i) end
    end
    return t
end
local function slow(name)
    local f = fms.ns[name]
    fms.ns[name] = function(...)
        now = now + 0.3
        return f(...)
    end
    frames(1 / 30)
    fms.ns[name] = f
    local pl = parts_lines()
    return #pl, pl[#pl]
end
local n0 = #parts_lines()
local hsc = fms.ns.hasSimConfig
fms.ns.hasSimConfig = function()
    now = now + 0.3
    return false
end
frames(1 / 30)
fms.ns.hasSimConfig = hsc
local pl = parts_lines()
T.equal(#pl, n0 + 1, "no simconfig, slow: the parts' line")
T.check(pl[#pl] and pl[#pl]:match("after_physics's parts: sim config 0%.30 %([%+%-]%d+%.%d MB%) %(all 0%.30 s; Lua "),
    "the time before the return named sim config: " .. tostring(pl[#pl]))
rt:callout("flight_start")
local n, last = slow("update_vref")
T.equal(n, n0 + 2, "a flight's start (the alignment scheduled), slow: the parts' line")
T.check(last and last:match("after_physics's parts: vref 0%.30 %([%+%-]%d+%.%d MB%) %(all 0%.30 s; Lua "),
    "update_vref slow there: its part named: " .. tostring(last))
n, last = slow("update_vref")
T.equal(n, n0 + 3, "waiting for the alignment, slow: the parts' line")
T.check(last and last:match("after_physics's parts: vref 0%.30 "), "update_vref named again: " .. tostring(last))
local all = #lines
frames(2)
T.equal(#lines, all, "aligned, the frames short: no more lines")
local preds2 = fms.ns.update_preds
fms.ns.update_preds = function(...)
    now = now + 0.3
    return preds2(...)
end
frames(1 / 30)
fms.ns.update_preds = preds2
pl = parts_lines()
T.check(pl[#pl] and pl[#pl]:match("after_physics's parts: preds 0%.30 "), "warmed up again: the whole frame's parts: " .. tostring(pl[#pl]))

os, io = real_os, real_io
T.done()
