-- Run from the repository root with LuaJIT: luajit tests/eec/at_override_test.lua
-- (2026-12-11) The A/T's servo on the levers and the hand over it
-- (B747.42.xt.EEC.lua at_servo_levers; FCOM p.666 (4.20.8), ATA34_2 p.648):
-- the hand's input (the hardware's axis or the 3D levers', here X-Plane's
-- throttle_ratio: no hardware throttle) takes the levers once it has moved
-- AT_OVR_START (0.05) from where it was when the servo last had them, while
-- it goes on moving and a second after; then the servo's command again at
-- 10 degrees a second. A hardware throttle's jitter at rest (1.2 % here)
-- leaves the levers at the servo's command (before, every 0.01 took them to
-- the hand's input and back: the user's 「着陸時にオートスロットルがめちゃく
-- ちゃ暴れてた」, a CH Throttle Quadrant on the second PC).
local T = dofile("tests/lib/check.lua")("at_override")
local xtlua = dofile("tests/lib/xtlua.lua")

local rt = xtlua.new()
rt:load("plugins/xtlua/scripts/B747.42.xt.EEC/B747.42.xt.EEC.lua")
rt:set("laminar/B747/simconfig", '{"PLANE":{"engines":"PW4056"}}')
rt:set("laminar/B747/newsimconfig", 1)
rt:callout("flight_start")
for i = 7, 10 do rt:set("laminar/B747/button_switch/position", i, 1) end
rt:set("laminar/B747/engines/type", 0)

local USER = "sim/cockpit2/engine/actuators/throttle_ratio"
local LEVER = "laminar/B747/engine/throttle"
local function user(v) for i = 0, 3 do rt:set(USER, i, v) end end
-- the levers' least and most over the seconds (each frame)
local function frames(seconds, f)
    local lo, hi = 9, -9
    for n = 1, math.floor(seconds * 30 + 0.5) do
        if f then f(n / 30) end
        rt:frame(1 / 30)
        local l = rt:get(LEVER, 0)
        lo, hi = math.min(lo, l), math.max(hi, l)
    end
    return lo, hi
end

-- the hand's throttle at 0.9, the A/T off: the levers follow it
user(0.9)
frames(3)
T.near(rt:get(LEVER, 0), 0.9, 0.01, "the A/T off: the levers follow the hand's throttle (0.9)")
-- the servo on at 0.45: the levers there, the hand's throttle left at 0.9
rt:set("laminar/B747/autothrottle/lever_cmd", 0.45)
rt:set("laminar/B747/autothrottle/servo", 1)
frames(4)
T.near(rt:get(LEVER, 0), 0.45, 0.005, "the servo on: the levers to its command (0.45), the hand's throttle left at 0.9")
-- the hand's throttle jittering at rest: 0.9 and 0.912 by turns every 3 s
local lo, hi = frames(30, function(t) user(math.floor(t / 3) % 2 == 0 and 0.912 or 0.9) end)
T.check(lo > 0.445 and hi < 0.455, string.format("a 1.2 %% jitter of the hand's throttle at rest: the levers at the servo's 0.45 (%.3f to %.3f)", lo, hi))
-- a jitter under the start (4 %): the same
lo, hi = frames(12, function(t) user(math.floor(t / 3) % 2 == 0 and 0.94 or 0.9) end)
T.check(lo > 0.445 and hi < 0.455, string.format("  of 4 %%: the same (%.3f to %.3f)", lo, hi))
-- the hand pulls its throttle to 0.2 over half a second and holds it: the
-- levers follow, a second after it stops the servo's command again
user(0.9)
frames(1)
frames(0.5, function(t) user(0.9 - 0.7 * math.min(1, t / 0.5)) end)
frames(0.6)
T.near(rt:get(LEVER, 0), 0.2, 0.02, "the hand pulls its throttle to 0.2: the levers follow (FCOM p.666: moved without disconnecting)")
frames(3)
T.near(rt:get(LEVER, 0), 0.45, 0.005, "  held there: a second on, back to the servo's 0.45 (ATA34_2 p.648)")
-- jittering there: the levers stay at the servo's
lo, hi = frames(12, function(t) user(math.floor(t / 3) % 2 == 0 and 0.212 or 0.2) end)
T.check(lo > 0.445 and hi < 0.455, string.format("  the hand's throttle jittering at 0.2: the levers at the servo's (%.3f to %.3f)", lo, hi))
-- the hand pushes it to 0.6 slowly (0.1 a second): it takes the levers
-- from 0.25 on
user(0.2)
frames(1)
frames(4, function(t) user(0.2 + 0.1 * t) end)
T.near(rt:get(LEVER, 0), 0.6, 0.03, "the hand pushes its throttle to 0.6 at 0.1 a second: the levers follow")
frames(4)
T.near(rt:get(LEVER, 0), 0.45, 0.005, "  held: back to the servo's 0.45")
-- the A/T off: the levers stay until the hand's throttle moves (0.01)
rt:set("laminar/B747/autothrottle/servo", 0)
frames(2)
T.near(rt:get(LEVER, 0), 0.45, 0.005, "the A/T off: the levers stay where the servo left them")
user(0.62)
frames(2)
T.near(rt:get(LEVER, 0), 0.62, 0.01, "  the hand's throttle moved: the levers follow it")
T.done()
