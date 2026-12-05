-- B747 flight test: a pilot's rudder with an engine out and the autopilot
-- flying. FCTM p.251 (7.3): the yaw is stopped by applying rudder at the
-- same rate that thrust changes; with an engine failed and the autopilot
-- engaged the rudder is positioned to about centre the control wheel, and
-- trimmed to relieve the pedal; trimmed with too much wheel, full lateral
-- control is not available and spoilers come up; in turns the rudder is
-- held constant. p.114 (3.26): after an engine failure in flight the
-- correct rudder about centres the wheel, and the rudder goes in the
-- direction the wheel is displaced. p.133 (4.11): rudder and trim
-- to level the wheel, which lets the autopilot stay engaged. A single
-- autopilot has the ailerons only, to 25 degrees of wheel
-- (B747.19.xt.afds_control.lua, AP_ROLL_SINGLE): without the rudder the
-- sideslip's roll takes half of it to nearly all (notes/AERO.md 3.33). Copy
-- into X-Plane's Resources/plugins/FlyWithLua/Scripts/.
--
--   FlyWithLua/B747_rudder_trim/start   from now, in the air: the pedals
--                                       against the engines' yaw, the wheel
--                                       brought level, the pedals trimmed
--                                       out
--   FlyWithLua/B747_rudder_trim/stop    stop (the trim and the pedals stay
--                                       where they are; the pedals are at
--                                       neutral once the trim has them)
-- B747/test/rudder_trim_time (float): seconds the trim switch has been held
-- since the start.
-- B747/test/rudder_trim_level (float): 1 once the wheel has settled
-- within ON of level after the start, 0 before.
-- B747/test/rudder_trim_wheel_max (float): the largest wheel off level
-- since then, either side (0 before; not counted while the autopilot
-- commands more than BANK of bank). A scenario reads it at its end: the
-- wheel stayed near level for the rest of the flight, with no step
-- waiting for it.
--
-- Three things, as the FCTM has them:
-- 1. The feet follow the thrust. The rudder that balances the engines' yaw
--    moment alone (X-Plane's sim/flightmodel/forces/N_prop over the
--    dynamic pressure, 511 m2, 59.64 m and the rudders' CNDR a radian,
--    through the ratio changers' present authority) goes in with the
--    thrust's change and follows it afterwards (the thrust limit's change,
--    the speed). This look-ahead from N_prop is a convenience of the test,
--    standing in for a pilot who watches the heading and steps on the
--    rudder (FCTM p.114 (3.26): the heading is the best indicator of the
--    correct rudder pedal input; the yaw is stopped with rudder): a pilot
--    cannot know X-Plane's inner value. What the scenarios using this
--    check is the systems (FMC, AFDS, A/T), not a pilot's skill nor how
--    easy the airplane is to handle.
-- 2. The wheel is brought level in steps of rudder: with the wheel more
--    than ON off level for DWELL s, a step that would take AIM of it out
--    at the airplane's last seen response (wheel a unit of rudder input;
--    the first guess K0 is a strong one, so the first step is small), a
--    wait for the airplane to settle (PAUSE s at least, then until the
--    wheel and the feet's rudder are still, at most WAIT s: the sideslip
--    follows the rudder in 2 to 3 s at 250 kt and the autopilot then turns
--    back to its heading: aero_engine_out, 2026-12-04; read too early, a
--    step looks weaker than it was and the next one goes too far), the
--    step's effect read, the next step if the wheel is still beyond ON. A
--    wheel at SAT or beyond (a single autopilot at its limit) hides a part
--    of a step's effect: the response is then taken as at least what
--    showed. While the autopilot commands more than BANK of bank no step
--    is made (in a turn the rudder is held constant).
-- 3. The trim takes the pedals' force. While the pedals are more than
--    P_ON from neutral the rudder trim switch is held toward their side
--    (X-Plane's sim/flight_controls/rudder_trim_left and _right, the
--    airplane's own switch: B747.45.xt.fltCtrls.lua turns the knob; the
--    trim runs at the acf's rate) and the pedals come back by what the
--    trim has taken (a unit of trim is 0.8 of the pedals' travel:
--    B747.19.xt.hydraulics_override.lua), so the rudder stays where it is.
-- The pedals are sim/cockpit2/controls/yoke_heading_ratio, written while
-- active only. The wheel is laminar/B747/flt_ctrls/custom_roll_ratio (the
-- autopilot's command, the pilot's wheel and the aileron trim together; 1
-- is 90 degrees).
-- CNDR: this airplane's own rudders, their yaw moment a radian at the
-- angles an engine out takes (X-Plane's 0.140 over the first degrees, 0.134
-- at 8 and 0.118 at 16 degrees, at 5,000 ft and 250 kt on 2026-12-05:
-- notes/AERO.md 3.33; an error in it leaves some sideslip, which the steps
-- take out).
-- ON, DWELL,
-- AIM, K0 and its bounds, STEP_MAX, PAUSE, STILL, WAIT, SAT, BANK, the
-- feet's RATE and P_ON, P_OFF: estimates (a steady pilot), not from the
-- sources.

local VERSION = "2"

if not string.find(AIRCRAFT_PATH or "", "747-400", 1, true) then
    logMsg("B747 rudder trim: not the 747-400, inactive")
    return
end

local S_REF, B_REF = 511.0, 59.64
local CNDR = 0.14
local FULL = 32
local TRIM_PART = 0.8
local RATE = 1.0
local P_ON, P_OFF = 0.02, 0.004
local ON, DWELL = 0.06, 2.0
local SAT = 0.25
local AIM = 0.8
local K0, K_MIN, K_MAX = 2.5, 0.4, 8.0
local STEP_MAX = 0.15
local PAUSE, STILL, WAIT = 3.0, 0.01, 10.0
local BANK = 8
local TAU, TAU_SLOW, TAU_FF = 0.5, 1.5, 0.3
dataref("B747RT_wheel", "laminar/B747/flt_ctrls/custom_roll_ratio", "readonly")
dataref("B747RT_cmd", "laminar/B747/autopilot/roll_cmd", "readonly")
dataref("B747RT_ratio_u", "laminar/B747/flt_ctrls/rudder_ratio_upr", "readonly")
dataref("B747RT_ratio_l", "laminar/B747/flt_ctrls/rudder_ratio_lwr", "readonly")
dataref("B747RT_ground", "sim/flightmodel/failures/onground_any", "readonly")
dataref("B747RT_trim", "sim/cockpit2/controls/rudder_trim", "readonly")
dataref("B747RT_nprop", "sim/flightmodel/forces/N_prop", "readonly")
dataref("B747RT_q", "sim/flightmodel/misc/Qstatic", "readonly")
dataref("B747RT_time", "sim/time/total_running_time_sec", "readonly")
-- the pedals read and written with get() and set() while active only
-- (docs/overhaul/TESTING.md)
local PEDAL = "sim/cockpit2/controls/yoke_heading_ratio"
define_shared_DataRef("B747/test/rudder_trim_time", "Float")
dataref("B747RT_held", "B747/test/rudder_trim_time", "writable")
define_shared_DataRef("B747/test/rudder_trim_level", "Float")
dataref("B747RT_level", "B747/test/rudder_trim_level", "writable")
define_shared_DataRef("B747/test/rudder_trim_wheel_max", "Float")
dataref("B747RT_max", "B747/test/rudder_trim_wheel_max", "writable")
local SWITCH = { [1] = "sim/flight_controls/rudder_trim_right", [-1] = "sim/flight_controls/rudder_trim_left" }

-- dir: the side the trim switch is held to now (1 right, -1 left, 0
-- released); ff: the feet's rudder against the engines (rudder input, 1 =
-- full pedal); fine: the steps' sum; step: the last step (its size, the
-- wheel before it) until its effect has been read
local active, dir, last = false, 0, nil
local w_f, w_slow, ff, ff_slow, fine, pedal = 0, 0, 0, 0, 0, 0
local t_step, t_off, k_est, step = -1e9, 0, K0, nil
local function release()
    if dir ~= 0 then command_end(SWITCH[dir]) end
    dir = 0
end
-- the rudder input that balances the engines' yaw moment now
local function engines()
    -- X-Plane's Qstatic is in Pa (DataRefs.txt says psf: notes/ATA-22.md 53)
    local q = B747RT_q
    local ratio = 0.5 * (B747RT_ratio_u + B747RT_ratio_l)
    if q < 500 or ratio < 0.05 then return 0 end
    local deg = -B747RT_nprop / (q * S_REF * B_REF * CNDR) * 57.29578
    return math.max(-1, math.min(1, deg / (FULL * ratio)))
end
function B747RT_start()
    release()
    active, last = true, nil
    w_f, w_slow = B747RT_wheel, B747RT_wheel
    pedal = get(PEDAL)
    -- the rudder is the engines' part and the steps from here on (the
    -- pedals go there at RATE; a trim already set is counted in)
    ff = engines()
    ff_slow, fine = ff, 0
    t_step, t_off, k_est, step = B747RT_time, 0, K0, nil
    B747RT_held, B747RT_level, B747RT_max = 0, 0, 0
    logMsg(string.format("B747 rudder trim: from wheel %.3f, trim %.3f, pedals %.3f, the engines' part %.3f", w_f, B747RT_trim, pedal, ff))
end
function B747RT_stop()
    release()
    if active then logMsg(string.format("B747 rudder trim: stopped, the switch held %.1f s, trim %.3f, pedals %.3f, wheel %.3f, largest after level %.3f", B747RT_held, B747RT_trim, pedal, B747RT_wheel, B747RT_max)) end
    active = false
end
-- the scripts' reload (a new aircraft or flight) must not leave the switch held
function B747RT_exit()
    release()
    active = false
end
function B747RT_frame()
    if not active then return end
    local now = B747RT_time
    local dt = last and math.max(0, math.min(0.1, now - last)) or 0
    last = now
    if dt <= 0 then return end
    w_f = w_f + (B747RT_wheel - w_f) * math.min(1, dt / TAU)
    w_slow = w_slow + (B747RT_wheel - w_slow) * math.min(1, dt / TAU_SLOW)
    local off = math.abs(w_f)
    if B747RT_ground ~= 0 then
        release()
        t_off, step = 0, nil
        return
    end
    -- 1. the feet follow the thrust
    ff = ff + (engines() - ff) * math.min(1, dt / TAU_FF)
    ff_slow = ff_slow + (ff - ff_slow) * math.min(1, dt / TAU_SLOW)
    -- 2. the wheel brought level in steps
    local quiet = off >= SAT or math.abs(B747RT_cmd) <= BANK
    if B747RT_level == 1 and quiet and off > B747RT_max then B747RT_max = off end
    t_off = (quiet and off > ON) and t_off + dt or 0
    -- the feet moving with the thrust count as a step being made: the
    -- wait starts when they stop, and a step they overlapped teaches nothing
    if math.abs(ff - ff_slow) > STILL then
        t_step = now
        if step then step.spoiled = true end
    end
    local since = now - t_step
    if since >= PAUSE and (math.abs(w_f - w_slow) <= STILL or since >= WAIT) then
        if step and not step.spoiled then
            -- what the last step did: the wheel's change toward level a
            -- unit of rudder input. A wheel at the limit hides a part of
            -- it: then the response is at least what showed, and none
            -- showing means a larger step
            local k = (step.w - w_f) / step.size
            local hidden = math.abs(step.w) >= SAT
            if hidden and off >= SAT or k <= 0.1 then k_est = math.max(K_MIN, 0.6 * k_est)
            elseif hidden then k_est = math.max(k_est, math.min(K_MAX, k))
            else k_est = math.max(K_MIN, math.min(K_MAX, k)) end
        end
        step = nil
        if B747RT_level == 0 and off <= ON then B747RT_level = 1 end
        if quiet and (off >= SAT or t_off >= DWELL) then
            local size = math.max(-STEP_MAX, math.min(STEP_MAX, AIM * w_f / k_est))
            local total = math.max(-1, math.min(1, ff + fine + size))
            size = total - ff - fine
            if math.abs(size) > 0.001 then
                step = { size = size, w = w_f }
                fine = fine + size
                t_step = now
            end
        end
    end
    -- 3. the pedals hold what the trim has not taken, the trim takes it
    local total = math.max(-1, math.min(1, ff + fine))
    local want = math.max(-1, math.min(1, total - TRIM_PART * B747RT_trim))
    pedal = pedal + math.max(-RATE * dt, math.min(RATE * dt, want - pedal))
    set(PEDAL, pedal)
    if dir ~= 0 then
        B747RT_held = B747RT_held + dt
        -- released too at the trim's stop: the switch does no more there
        if want * dir < P_OFF or B747RT_trim * dir >= 0.999 then release() end
    elseif math.abs(want) > P_ON then
        local side = want > 0 and 1 or -1
        if B747RT_trim * side < 0.999 then
            dir = side
            command_begin(SWITCH[dir])
        end
    end
end
create_command("FlyWithLua/B747_rudder_trim/start", "B747 rudder trim: the pedals against the engines' yaw, the wheel level, the pedals trimmed out", "B747RT_start()", "", "")
create_command("FlyWithLua/B747_rudder_trim/stop", "B747 rudder trim: stop", "B747RT_stop()", "", "")
do_every_frame("B747RT_frame()")
do_on_exit("B747RT_exit()")
B747RT_held, B747RT_level, B747RT_max = 0, 0, 0
logMsg("B747 rudder trim v" .. VERSION .. ": ready")
