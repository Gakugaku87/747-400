-- Run from the repository root with LuaJIT: luajit tests/engines/reverser_module_test.lua
-- The thrust reversers in the engine module as XTLua runs it
-- (tests/lib/xtlua.lua): the reverse toggle command, the PSEU, the hydraulic
-- pressures and the running engines in; X-Plane's prop mode and ENG n
-- REVERSER out, through the glue (B747.40.xt.reverser.lua). The model's
-- behaviour is tested in reverser_model_test.lua; this checks the wiring.
-- A stand-in for X-Plane moves each reverser out while its prop mode is
-- reverse and in otherwise, at once.
local T = dofile("tests/lib/check.lua")("reverser_module")
local xtlua = dofile("tests/lib/xtlua.lua")

local rt = xtlua.new()
rt:load("plugins/xtlua/scripts/B747.40.xt.engines/B747.40.xt.engines.lua")
rt:set("laminar/B747/simconfig", '{"PLANE":{"engines":"PW4056"}}')
rt:set("laminar/B747/newsimconfig", 1)
rt:set("laminar/B747/engines/type", 0)
rt:callout("flight_start")

local MODE = "sim/cockpit2/engine/actuators/prop_mode"
local DEPLOY = "sim/flightmodel2/engines/thrust_reverser_deploy_ratio"
local ADV = "laminar/B747/CAS/advisory_status"
local JET, JET_ALL = "sim/cockpit2/engine/actuators/throttle_jet_rev_ratio", "sim/cockpit2/engine/actuators/throttle_jet_rev_ratio_all"
-- X-Plane's throttle_jet_rev_ratio_all: a write sets every engine, a read
-- gives their average (tried in X-Plane, 2026-10-25)
local last_all = 0
local function sync_all()
    local a = rt:get(JET_ALL)
    if a ~= last_all then for i = 0, 3 do rt:set(JET, i, a) end end
    local s = 0
    for i = 0, 3 do s = s + rt:get(JET, i) end
    last_all = s / 4
    rt:set(JET_ALL, last_all)
end
local function frames(seconds)
    for _ = 1, math.floor(seconds * 30 + 0.5) do
        sync_all()
        rt:frame(1 / 30)
        for i = 0, 3 do rt:set(DEPLOY, i, rt:get(MODE, i) == 3 and 1 or 0) end
        sync_all()
    end
end
rt:set("laminar/B747/gear/air_ground/pri_gnd", 1)
rt:set("laminar/B747/gear/air_ground/alt_gnd", 1)
for n = 1, 4 do
    rt:set("laminar/B747/hydraulics/pressure_" .. n, 3000)
    rt:set("sim/flightmodel/engine/ENGN_running", n - 1, 1)
    rt:set(MODE, n - 1, 1)
end
frames(1)

-- P&W, all powered: the toggle asks for reverse, all four reverse; again: all stow
rt:command("sim/engines/thrust_reverse_toggle")
frames(3)
for i = 0, 3 do T.equal(rt:get(MODE, i), 3, "toggle: engine " .. (i + 1) .. " in reverse") end
for i = 0, 3 do T.equal(rt:get(ADV, 126 + i), 0, "deployed: no ENG " .. (i + 1) .. " REVERSER") end
-- (2026-12-16) a TO/GA push leaves the reversers alone (its switches go to
-- the A/T, the FMC's position and the AFDS: FCOM p.656 (4.10.18)). Before,
-- it cleared the toggle's request and wrote forward for a frame: the toggle
-- below asked for reverse again and nothing stowed
rt:command("sim/engines/TOGA_power")
for i = 0, 3 do T.equal(rt:get(MODE, i), 3, "TO/GA: engine " .. (i + 1) .. " kept in reverse at the push") end
frames(3)
for i = 0, 3 do T.equal(rt:get(MODE, i), 3, "TO/GA: engine " .. (i + 1) .. " still in reverse") end
for i = 0, 3 do T.equal(rt:get(ADV, 126 + i), 0, "TO/GA: no ENG " .. (i + 1) .. " REVERSER") end
rt:command("sim/autopilot/take_off_go_around")
frames(1)
T.equal(rt:get(MODE, 1), 3, "the other TO/GA command: engine 2 still in reverse")
rt:command("sim/engines/thrust_reverse_toggle")
frames(5)
for i = 0, 3 do T.equal(rt:get(MODE, i), 1, "toggle again: engine " .. (i + 1) .. " stowed") end
T.equal(rt:get(ADV, 126), 0, "stowed: no ENG 1 REVERSER")

-- hydraulic system 1 without pressure: reverser 1 kept stowed, ENG 1 REVERSER
rt:set("laminar/B747/hydraulics/pressure_1", 0)
rt:command("sim/engines/thrust_reverse_toggle")
frames(1)
T.equal(rt:get(MODE, 0), 1, "P&W, system 1 low: engine 1 kept out of reverse")
T.equal(rt:get(MODE, 1), 3, "engine 2 in reverse")
T.equal(rt:get(ADV, 126), 0, "ENG 1 REVERSER not yet")
frames(13)
T.equal(rt:get(ADV, 126), 0, "ENG 1 REVERSER not yet at 14 s (P&W 15 s: N19-ENG-19)")
frames(2)
T.equal(rt:get(ADV, 126), 1, "ENG 1 REVERSER: asked out, still stowed")
T.equal(rt:get(ADV, 127), 0, "no ENG 2 REVERSER")
-- (2026-12-04) the STATUS too, at any speed: slots 168-171 (N19-WARN-05)
local STS = "laminar/B747/CAS/status_status"
T.equal(rt:get(STS, 168), 1, "STATUS ENG 1 REVERSER (slot 168)")
T.equal(rt:get(STS, 169), 0, "no STATUS ENG 2 REVERSER")
-- (N19-ENG-19) P&W: the advisory on the ground below 80 kt only (PW_PPM p.615)
rt:set("laminar/B747/gauges/indicators/airspeed_kts_pilot", 100)
frames(0.2)
T.equal(rt:get(ADV, 126), 0, "P&W at 100 kt: no ENG 1 REVERSER advisory")
T.equal(rt:get(STS, 168), 1, "P&W at 100 kt: the STATUS stays")
rt:set("laminar/B747/gauges/indicators/airspeed_kts_pilot", 0)
frames(0.2)
T.equal(rt:get(ADV, 126), 1, "P&W stopped: ENG 1 REVERSER again")
rt:command("sim/engines/thrust_reverse_toggle")
frames(5)
T.equal(rt:get(ADV, 126), 0, "levers down: ENG 1 REVERSER goes")
T.equal(rt:get(STS, 168), 0, "levers down: the STATUS goes")
-- (N19-ENG-20) engine 3's fire switch pulled: no reverse for it
rt:set("laminar/B747/hydraulics/pressure_1", 3000)
rt:set("laminar/B747/fire/engine03/ext_switch/pos_arm", 1)
rt:command("sim/engines/thrust_reverse_toggle")
frames(16)
T.equal(rt:get(MODE, 2), 1, "fire switch 3 pulled: engine 3 kept out of reverse")
T.equal(rt:get(MODE, 1), 3, "engine 2 in reverse")
T.equal(rt:get(ADV, 128), 0, "fire switch 3 pulled: no ENG 3 REVERSER")
rt:command("sim/engines/thrust_reverse_toggle")
frames(5)
rt:set("laminar/B747/fire/engine03/ext_switch/pos_arm", 0)
rt:set("laminar/B747/hydraulics/pressure_1", 0)
frames(1)

-- the hold commands (the user, 2026-10-25): full reverse while held; let go,
-- the reverse levers at reverse idle with the reversers out (still asked: no
-- ENG REVERSER) until the thrust levers come forward
rt:set("laminar/B747/hydraulics/pressure_1", 3000)
frames(1)
local function hold(name, seconds)
    local h = rt.commands[name].handler
    h(0, 0)
    for k = 1, math.floor(seconds * 30) do frames(1 / 30); h(1, k / 30) end
    return function() h(2, seconds) end
end
local let_go = hold("sim/engines/thrust_reverse_hold", 2)
for i = 0, 3 do T.equal(rt:get(JET, i), -1, "held: engine " .. (i + 1) .. " at full reverse") end
T.equal(rt:get(MODE, 2), 3, "held: in reverse")
let_go()
frames(5)
for i = 0, 3 do T.near(rt:get(JET, i), -0.01, 1e-9, "let go: engine " .. (i + 1) .. "'s reverse lever at reverse idle") end
for i = 0, 3 do T.equal(rt:get(MODE, i), 3, "let go: engine " .. (i + 1) .. " still in reverse") end
for i = 0, 3 do T.equal(rt:get(ADV, 126 + i), 0, "reverse idle: no ENG " .. (i + 1) .. " REVERSER") end
frames(30)
T.equal(rt:get(MODE, 0), 3, "30 s later: still at reverse idle (no automatic stow)")
rt:set(JET_ALL, 0)
frames(3)
for i = 0, 3 do T.equal(rt:get(MODE, i), 1, "thrust levers forward: engine " .. (i + 1) .. " stowed") end
T.equal(rt:get(ADV, 126), 0, "stowed: no ENG 1 REVERSER")
-- one engine's hold command
let_go = hold("sim/engines/thrust_reverse_hold_2", 4)
T.check(rt:get(JET, 1) < -0.9, "engine 2 held: towards full reverse (" .. rt:get(JET, 1) .. ")")
let_go()
frames(5)
T.near(rt:get(JET, 1), -0.01, 1e-9, "let go: engine 2 at reverse idle")
T.equal(rt:get(MODE, 1), 3, "engine 2 still in reverse")
T.equal(rt:get(ADV, 127), 0, "no ENG 2 REVERSER")
rt:set(JET_ALL, 0.05)
frames(3)
T.equal(rt:get(MODE, 1), 1, "thrust levers forward: engine 2 stowed")
T.equal(rt:get(ADV, 127), 0, "no ENG 2 REVERSER")
rt:set(JET_ALL, 0)
frames(1)
-- system 1 low: let go of the all-engine hold, engine 1 gets no reverse idle
-- either (X-Plane would start its reverser between frames: s12_reverser)
rt:set("laminar/B747/hydraulics/pressure_1", 0)
frames(1)
let_go = hold("sim/engines/thrust_reverse_hold", 2)
T.equal(rt:get(JET, 0), 0, "system 1 low, held: engine 1 no reverse")
let_go()
T.equal(rt:get(JET, 0), 0, "let go: engine 1 no reverse idle")
T.near(rt:get(JET, 1), -0.01, 1e-9, "engine 2 at reverse idle")
frames(3)
T.equal(rt:get(MODE, 0), 1, "engine 1 kept stowed")
rt:set(JET_ALL, 0)
rt:set("laminar/B747/hydraulics/pressure_1", 3000)
frames(3)

-- (2026-11-20) an A/T landing: the flare retard's IDLE closed the airplane's
-- thrust levers (laminar/B747/engine/throttle), X-Plane's throttle (the
-- hardware's) left at 0.5: the reverse thrust levers can be raised (FCOM
-- p.893). Before, the hold did nothing (s340: X-Plane's throttle 0.5 from
-- the air start, the reversers never out)
local FWD = "laminar/B747/engine/throttle"
rt:set(JET_ALL, 0.5)
for i = 0, 3 do rt:set(FWD, i, 0) end
frames(1)
let_go = hold("sim/engines/thrust_reverse_hold", 2)
for i = 0, 3 do T.equal(rt:get(JET, i), -1, "X-Plane's throttle 0.5, the airplane's levers closed: engine " .. (i + 1) .. " at full reverse") end
T.equal(rt:get(MODE, 1), 3, "X-Plane's throttle 0.5: in reverse")
let_go()
frames(1)
rt:set(JET_ALL, 0)
frames(3)
T.equal(rt:get(MODE, 1), 1, "levers down: stowed")
-- the airplane's levers forward (the A/T's SPD or the hand): no reverse
rt:set(JET_ALL, 0.5)
for i = 0, 3 do rt:set(FWD, i, 0.3) end
frames(1)
let_go = hold("sim/engines/thrust_reverse_hold", 1)
T.equal(rt:get(MODE, 1), 1, "the airplane's levers at 0.3: no reverse (the interlock, FCOM p.893)")
T.check(rt:get(JET, 1) >= 0, "the airplane's levers at 0.3: no reverse lever (" .. rt:get(JET, 1) .. ")")
let_go()
frames(1)
rt:set(JET_ALL, 0)
for i = 0, 3 do rt:set(FWD, i, 0) end
frames(3)
-- one engine's hold with X-Plane's throttle at 0.5, the airplane's lever closed
rt:set(JET_ALL, 0.5)
frames(1)
let_go = hold("sim/engines/thrust_reverse_hold_2", 4)
T.check(rt:get(JET, 1) < -0.9, "engine 2's hold, X-Plane's throttle 0.5: towards full reverse (" .. rt:get(JET, 1) .. ")")
T.equal(rt:get(MODE, 1), 3, "engine 2 in reverse")
let_go()
frames(1)
rt:set(JET_ALL, 0)
frames(3)
T.equal(rt:get(MODE, 1), 1, "engine 2 stowed")

-- (2026-12-04, N19-FAIL-01) the failure window's reverse lever interlock 3
-- not released (engines/fail/rev_interlock, MMEL p.274): held, engine 3's
-- lever (X-Plane's and the airplane's) stops at reverse idle, its reverser
-- still deploys, the others at full reverse; no ENG 3 REVERSER
local REV_LEVER = "laminar/B747/engine/throttle_reversor"
rt:set("laminar/B747/engines/fail/rev_interlock", 2, 1)
rt:set(REV_LEVER, 2, -1)                  -- as B747.01's animation would follow
frames(0.1)
let_go = hold("sim/engines/thrust_reverse_hold", 2)
T.near(rt:get(JET, 2), -0.01, 1e-9, "interlock 3 not released, held: engine 3 at reverse idle only")
T.check(rt:get(REV_LEVER, 2) >= -0.01, "interlock 3 not released: the airplane's reverse lever 3 at reverse idle (" .. rt:get(REV_LEVER, 2) .. ")")
T.equal(rt:get(JET, 1), -1, "interlock 3 not released: engine 2 at full reverse")
T.equal(rt:get(MODE, 2), 3, "interlock 3 not released: engine 3 still in reverse")
T.equal(rt:get(ADV, 128), 0, "interlock 3 not released: no ENG 3 REVERSER")
let_go()
frames(1)
-- (2026-12-04, X-Plane s500) X-Plane gives a lever written at reverse idle
-- (-0.01) back as -0.010098994: the clamp leaves it (before, it wrote -0.01
-- every frame, and that write, made from the frame before's value, undid
-- the Web API's move of the levers forward: reverser 3 never stowed)
rt:set(JET, 2, -0.010098994)
frames(0.1)
T.equal(rt:get(JET, 2), -0.010098994, "interlock 3 not released, let go: X-Plane's reverse idle as it comes back, not written again (s500)")
-- the levers forward with the interlock still not released: all stow
rt:set(JET_ALL, 0)
frames(3)
T.equal(rt:get(MODE, 2), 1, "interlock 3 not released, levers down: engine 3 stowed (s500)")
T.equal(rt:get(JET, 2), 0, "interlock 3 not released, levers down: X-Plane's lever 3 forward")
rt:set("laminar/B747/engines/fail/rev_interlock", 2, 0)
frames(0.1)
let_go = hold("sim/engines/thrust_reverse_hold", 2)
T.equal(rt:get(JET, 2), -1, "interlock 3 repaired, held: engine 3 at full reverse")
let_go()
frames(1)
rt:set(JET_ALL, 0)
frames(3)

-- GE: engine 4 stopped, its reverser does not move; hydraulics do not matter
rt:set("laminar/B747/engines/type", 1)
rt:set("sim/flightmodel/engine/ENGN_running", 3, 0)
-- (N19-ENG-25) engine 2's PRV failed closed (the bleed model's failure, the
-- other plugin's dataref): no air for its reverser
rt:set("laminar/B747/air/fail/prv_closed", 1, 1)
-- (2026-12-19, PNEU-12) the bleed air model's air for the reversers (the
-- other plugin's dataref): engine 3's PRV closed by a bleed air overheat
-- (0), the others' open or opening for the reverse (1)
for i = 0, 3 do rt:set("laminar/B747/air/engine_rev_air", i, i == 2 and 0 or 1) end
frames(0.1)
rt:command("sim/engines/thrust_reverse_toggle")
frames(1)
T.equal(rt:get(MODE, 0), 3, "GE: engine 1 in reverse with system 1 low")
T.equal(rt:get(MODE, 3), 1, "GE: engine 4 stopped, kept out of reverse")
T.equal(rt:get(MODE, 1), 1, "GE: PRV 2 failed closed, engine 2 kept out of reverse")
T.equal(rt:get(MODE, 2), 1, "GE, PNEU-12: no bleed air for reverser 3, engine 3 kept out of reverse")
frames(2)
T.equal(rt:get(ADV, 127), 1, "GE: ENG 2 REVERSER after 2 s")
T.equal(rt:get(ADV, 128), 1, "GE, PNEU-12: ENG 3 REVERSER after 2 s (no bleed air)")

T.done()
