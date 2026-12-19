-- Run from the repository root with LuaJIT: luajit tests/engines/reverser_model_test.lua
-- The thrust reverser model (plugins/xtlua/scripts/B747.40.xt.engines/
-- B747.40.reverser_model.lua) against FCOM p.893-894, p.901, ATA70_80
-- p.473-475 and ATA29_32 p.299: the power (P&W hydraulic, GE bleed from its
-- own engine), the ground relays, an unpowered reverser staying where it is,
-- and ENG n REVERSER; (2026-12-04) PW_PPM p.550, p.604, p.614-615 and MMEL
-- p.180, p.229-232: the P&W's 15 s, its advisory on the ground under 80 kt
-- and the STATUS message (N19-ENG-19), the fire switch (N19-ENG-20), the
-- GE's HPSOV and PRV (N19-ENG-25). A stand-in reverser moves as X-Plane's
-- did (deploys in about 4 s, stows in about 3 s).
local T = dofile("tests/lib/check.lua")("reverser_model")
local R = dofile("plugins/xtlua/scripts/B747.40.xt.engines/B747.40.reverser_model.lua")

local DT = 0.1
-- one step of the stand-in reverser: X-Plane moves it while the prop mode
-- asks (reverse: out, else in)
local function move(pos, reverse)
    if reverse then return math.min(1, pos + DT / 4) end
    return math.max(0, pos - DT / 3)
end
local function run(s, inp, seconds)
    local out
    for _ = 1, math.floor(seconds / DT + 0.5) do
        out = R.update(s, inp, DT)
        for n = 1, 4 do inp.position[n] = move(inp.position[n], out.reverse[n]) end
    end
    return out
end
local function all(t, v)
    for n = 1, 4 do if t[n] ~= v then return false end end
    return true
end

-- normal reverse on the ground: all deploy, no message; levers down: all stow
do
    local s, inp = R.new(), R.inputs()
    inp.want = {true, true, true, true}
    local o = run(s, inp, 5)
    T.check(all(o.reverse, true), "on the ground, powered: all four may reverse")
    T.check(inp.position[1] >= 0.99, "the reverser deploys")
    T.check(all(o.message, false), "no ENG REVERSER in normal use")
    inp.want = {false, false, false, false}
    o = run(s, inp, 4)
    T.check(all(o.reverse, false) and inp.position[1] == 0, "levers down: stowed")
    T.check(all(o.message, false), "no ENG REVERSER after stowing")
end

-- P&W: hydraulic system 1 without pressure: reverser 1 stays stowed, ENG 1
-- REVERSER and its STATUS message after 15 s (N19-ENG-19, PW_PPM p.614-615)
do
    local s, inp = R.new(), R.inputs()
    inp.type = "PW"
    inp.hyd_psi = {500, 3000, 3000, 3000}
    inp.want = {true, true, true, true}
    local o = run(s, inp, 1.5)
    T.check(not o.reverse[1] and o.reverse[2], "P&W, system 1 low: reverser 1 does not move, 2 does")
    o = run(s, inp, 13)
    T.check(not o.message[1] and not o.status[1], "P&W: no ENG 1 REVERSER at 14.5 s (15 s)")
    o = run(s, inp, 1)
    T.check(o.message[1] and not o.message[2], "ENG 1 REVERSER after 15 s asked out and still stowed")
    T.check(o.status[1] and not o.status[2], "STATUS ENG 1 REVERSER with it")
    inp.want = {false, false, false, false}
    o = run(s, inp, 0.2)
    T.check(not o.message[1] and not o.status[1], "the messages go when the levers go down")
    -- deployed, then the pressure goes: it stays out when stowed, ENG REVERSER
    inp.hyd_psi = {3000, 3000, 3000, 3000}
    inp.want = {true, true, true, true}
    run(s, inp, 5)
    inp.hyd_psi[3] = 0
    inp.want = {false, false, false, false}
    o = run(s, inp, 16)
    T.check(o.reverse[3] and inp.position[3] >= 0.99, "P&W, system 3 lost while deployed: reverser 3 stays out")
    T.check(o.message[3] and o.status[3], "ENG 3 REVERSER: asked in, still out")
    T.check(inp.position[2] < 0.01, "the others stow")
end

-- the commands may keep an unpowered engine out of reverse altogether; the
-- crew still asks for it, and the message still shows
do
    local s, inp = R.new(), R.inputs()
    inp.hyd_psi = {3000, 0, 3000, 3000}
    inp.want = {true, false, true, true}
    inp.asked = {true, true, true, true}
    local o = run(s, inp, 15.5)
    T.check(not o.reverse[2] and inp.position[2] == 0, "asked but not put in reverse: reverser 2 stays in")
    T.check(o.message[2] and not o.message[1], "ENG 2 REVERSER: asked out, still stowed")
    inp.want = {false, false, false, false}
    inp.asked = {false, false, false, false}
    o = run(s, inp, 4)
    T.check(not o.message[2], "not asked any more: the message goes")
end

-- (N19-ENG-19) P&W: the main EICAS's advisory only on the ground below
-- 80 kt; the STATUS message at any speed (PW_PPM p.615)
do
    local s, inp = R.new(), R.inputs()
    inp.hyd_psi = {500, 3000, 3000, 3000}
    inp.want = {true, true, true, true}
    inp.ias = 120
    local o = run(s, inp, 16)
    T.check(o.status[1] and not o.message[1], "P&W at 120 kt: STATUS ENG 1 REVERSER, no advisory")
    inp.ias = 79
    o = run(s, inp, 0.1)
    T.check(o.message[1], "P&W under 80 kt: the advisory too")
    inp.ias = 80
    o = run(s, inp, 0.1)
    T.check(not o.message[1] and o.status[1], "P&W at 80 kt: the advisory goes, the STATUS message stays")
end

-- GE: pneumatic from its own engine; a stopped engine's reverser does not
-- move; its message after 2 s at any speed (the CF6's DPV, ATA70_80 p.473)
do
    local s, inp = R.new(), R.inputs()
    inp.type = "GE"
    inp.running = {true, true, true, false}
    inp.hyd_psi = {0, 0, 0, 0}             -- GE does not need hydraulics
    inp.want = {true, true, true, true}
    inp.ias = 120
    local o = run(s, inp, 1.5)
    T.check(not o.message[4], "GE: no ENG 4 REVERSER at 1.5 s")
    o = run(s, inp, 3.5)
    T.check(o.reverse[1] and inp.position[1] >= 0.99, "GE: running engine's reverser deploys without hydraulics")
    T.check(not o.reverse[4] and inp.position[4] == 0, "GE: engine 4 stopped, its reverser does not move")
    T.check(o.message[4] and o.status[4], "GE: ENG 4 REVERSER and its STATUS message after 2 s, at 120 kt")
end

-- (N19-ENG-25) GE: the air through the engine's HPSOV and PRV (ATA70_80
-- p.452; MMEL p.180, p.229-232): failed closed, the reverser does not move
do
    local s, inp = R.new(), R.inputs()
    inp.type = "GE"
    inp.prv_closed[2] = true
    inp.hpsov_closed[3] = true
    inp.want = {true, true, true, true}
    local o = run(s, inp, 5)
    T.check(o.reverse[1] and inp.position[1] >= 0.99, "GE: reverser 1 deploys")
    T.check(not o.powered[2] and not o.can_deploy[2] and inp.position[2] == 0, "GE, PRV 2 failed closed: reverser 2 does not move")
    T.check(not o.powered[3] and inp.position[3] == 0, "GE, HPSOV 3 failed closed: reverser 3 does not move")
    T.check(o.message[2] and o.message[3], "ENG 2 and 3 REVERSER")
    -- P&W: hydraulic, the bleed valves do not matter
    local s2, inp2 = R.new(), R.inputs()
    inp2.type = "PW"
    inp2.prv_closed = {true, true, true, true}
    inp2.hpsov_closed = {true, true, true, true}
    inp2.want = {true, true, true, true}
    o = run(s2, inp2, 5)
    T.check(o.reverse[2] and inp2.position[2] >= 0.99, "P&W: the PRV and HPSOV do not matter")
end

-- (2026-12-19, PNEU-12) GE: the bleed air model's air for the reverser,
-- whatever the BLEED switch (FCOM p.613): none with the PRV closed by a
-- bleed air overheat or the start valve not closed: the reverser does not
-- move, ENG n REVERSER; with the air back it deploys. The P&W's does not
-- use it
do
    local s, inp = R.new(), R.inputs()
    inp.type = "GE"
    inp.rev_air[4] = false
    inp.want = {true, true, true, true}
    local o = run(s, inp, 5)
    T.check(o.reverse[3] and inp.position[3] >= 0.99, "GE, PNEU-12: reverser 3 with its air deploys")
    T.check(not o.powered[4] and not o.can_deploy[4] and inp.position[4] == 0, "GE, PNEU-12: no air for reverser 4, it does not move")
    T.check(o.message[4] and not o.message[3], "GE, PNEU-12: ENG 4 REVERSER only")
    inp.rev_air[4] = true
    o = run(s, inp, 5)
    T.check(o.reverse[4] and inp.position[4] >= 0.99, "GE, PNEU-12: the air back, reverser 4 deploys")
    local s2, inp2 = R.new(), R.inputs()
    inp2.type = "PW"
    inp2.rev_air = {false, false, false, false}
    inp2.want = {true, true, true, true}
    o = run(s2, inp2, 5)
    T.check(o.reverse[4] and inp2.position[4] >= 0.99, "P&W, PNEU-12: the bleed air does not matter")
end

-- (N19-ENG-20) the fire switch out of its normal position: no deploy
-- command (PW_PPM p.550, p.604, p.615), no ENG REVERSER for it
do
    local s, inp = R.new(), R.inputs()
    inp.type = "PW"
    inp.fire_out[2] = true
    inp.want = {true, true, true, true}
    inp.asked = {true, true, true, true}
    local o = run(s, inp, 16)
    T.check(o.reverse[1] and inp.position[1] >= 0.99, "P&W: reverser 1 deploys")
    T.check(not o.reverse[2] and not o.can_deploy[2] and inp.position[2] == 0, "P&W, fire switch 2 pulled: reverser 2 stays stowed")
    T.check(not o.message[2] and not o.status[2], "no ENG 2 REVERSER: not commanded")
    -- pulled with the reverser out: the P&W's stows (its hydraulics stay)
    inp.fire_out[3] = true
    o = run(s, inp, 4)
    T.check(not o.reverse[3] and inp.position[3] == 0, "P&W, fire switch 3 pulled while deployed: reverser 3 stows")
    -- the GE's has no air: it stays out
    local s2, inp2 = R.new(), R.inputs()
    inp2.type = "GE"
    inp2.want = {true, true, true, true}
    run(s2, inp2, 5)
    inp2.fire_out[4] = true
    o = run(s2, inp2, 4)
    T.check(o.reverse[4] and inp2.position[4] >= 0.99 and not o.can_deploy[4], "GE, fire switch 4 pulled while deployed: reverser 4 stays out")
end

-- the ground relays (ATA29_32 p.299): 1 and 4 primary, 2 and 3 alternate
do
    local s, inp = R.new(), R.inputs()
    inp.pri_gnd, inp.alt_gnd = true, false
    inp.want = {true, true, true, true}
    local o = run(s, inp, 5)
    T.check(o.reverse[1] and o.reverse[4] and not o.reverse[2] and not o.reverse[3],
        "primary relays on the ground only: reversers 1 and 4")
    T.check(not o.message[2], "no ENG REVERSER for a reverser locked out in the air (not asked)")
    -- in the air a deployed reverser is a fault: the P&W's STATUS message,
    -- the advisory on the ground only (PW_PPM p.614)
    inp.pri_gnd = false
    inp.want = {false, false, false, false}
    inp.position[1] = 1
    inp.hyd_psi[1] = 0                     -- and cannot stow
    o = run(s, inp, 15.5)
    T.check(o.status[1] and not o.message[1], "P&W, deployed in the air: STATUS ENG 1 REVERSER, no advisory")
end

-- X-Plane's reverser failure shows the message after the fault time
do
    local s, inp = R.new(), R.inputs()
    inp.xp_fail[2] = true
    local o = R.update(s, inp, DT)
    T.check(not o.message[2], "X-Plane's failure: not at once")
    o = run(s, inp, 15)
    T.check(o.message[2] and o.status[2] and not o.message[1], "X-Plane's failure: ENG 2 REVERSER after 15 s (P&W)")
end

-- (2026-12-04, N19-FAIL-01) the reverse lever's interlock not released
-- (MMEL p.274, 78-34-1: reverse idle only): reverser 3 still deploys, its
-- lever stops at reverse idle, the others go to full reverse; no message;
-- repaired, full reverse again. Both types
for _, kind in ipairs({"PW", "GE"}) do
    local s, inp = R.new(), R.inputs()
    inp.type = kind
    inp.want = {true, true, true, true}
    local o = run(s, inp, 1)
    T.check(all(o.lever_min, R.REV_FULL), kind .. ": the levers go to full reverse")
    inp.interlock_fail[3] = true
    o = run(s, inp, 5)
    T.equal(o.lever_min[3], R.REV_IDLE, kind .. ", interlock 3 not released: lever 3 at reverse idle only")
    T.check(o.lever_min[2] == R.REV_FULL and o.lever_min[4] == R.REV_FULL, kind .. ", interlock 3: the other levers to full reverse")
    T.check(o.reverse[3] and inp.position[3] >= 0.99, kind .. ", interlock 3: reverser 3 still deploys")
    T.check(all(o.message, false) and all(o.status, false), kind .. ", interlock 3: no ENG REVERSER, no STATUS")
    inp.interlock_fail[3] = false
    o = run(s, inp, DT)
    T.equal(o.lever_min[3], R.REV_FULL, kind .. ", interlock 3 repaired: full reverse again")
end

T.done()
