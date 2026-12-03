-- Run from the repository root with LuaJIT: luajit tests/engines/engine_start_module_test.lua
-- The engine start in the engine module as XTLua runs it (tests/lib/xtlua.lua):
-- the START, FUEL CONTROL, AUTOSTART and CON switches, the buses and X-Plane's
-- N2 and light-off in; the start valve commands, X-Plane's starters,
-- igniters and mixture, the engine fuel valves, the START switch release and
-- the EICAS slots out, through the glue (B747.40.xt.engine_start.lua). The
-- model's behaviour is tested in engine_start_model_test.lua; this checks
-- the wiring. A stand-in for the bleed air opens the start valve as
-- commanded and a stand-in X-Plane engine turns while the starter is held.
local T = dofile("tests/lib/check.lua")("engine_start_module")
local xtlua = dofile("tests/lib/xtlua.lua")

local rt = xtlua.new()
rt:load("plugins/xtlua/scripts/B747.40.xt.engines/B747.40.xt.engines.lua")
rt:set("sim/operation/prefs/startup_running", 0)
-- the aircraft configuration lets after_physics run (spool time, fuel-on indicator)
rt:set("laminar/B747/simconfig", '{"PLANE":{"engines":"PW4056"}}')
rt:set("laminar/B747/newsimconfig", 1)
rt:set("laminar/B747/engines/type", 0)
rt:callout("flight_start")

local N2 = "sim/flightmodel/engine/ENGN_N2_"
local BURNING = "sim/flightmodel2/engines/engine_is_burning_fuel"
local CMD = "laminar/B747/engines/start_valve_cmd"
local VALVE = "laminar/B747/air/engine1/bleed_start_valve_pos"
for n = 0, 3 do rt:set("laminar/B747/electrical/bus/ac", n, 1) end
for _, bus in ipairs({"stby_main", "bat_main", "bat_apu"}) do rt:set("laminar/B747/electrical/bus/" .. bus, 1) end
rt:set("laminar/B747/gear/air_ground/pri_gnd", 1)
rt:set("laminar/B747/electrical/stby_ignit/sel_dial_pos", 1)    -- NORM
rt:set("laminar/B747/electrical/auto_ignit/sel_dial_pos", 1)    -- BOTH

local function starter_held()
    local held = false
    for _, c in ipairs(rt.command_log) do
        if c.name == "sim/starters/engage_starter_1" then held = (c.phase == "start") end
    end
    return held
end
local function released()
    for _, c in ipairs(rt.command_log) do
        if c.name == "laminar/B747/toggle_switch/engine_start1_off" then return true end
    end
    return false
end
-- (2026-12-04) the switch module's stand-in: START 1's off command puts the
-- switch in (B747.01's handler; not loaded here). Before, the switch stayed
-- out above 50 %, which the P&W's STARTER CUTOUT now reads as the start
-- relay still closed (PW_PPM p.523, N19-ENG-18)
local log_seen = 0
local switch_held = false            -- true: the switch does not drop (a fault)
local function switch_stand_in()
    for k = log_seen + 1, #rt.command_log do
        if rt.command_log[k].name == "laminar/B747/toggle_switch/engine_start1_off" and not switch_held then
            rt:set("laminar/B747/toggle_switch/position", 16, 0)
        end
    end
    log_seen = #rt.command_log
end
-- one second of frames with the stand-ins
local function seconds(s)
    for _ = 1, math.floor(s * 30 + 0.5) do
        rt:frame(1 / 30)
        switch_stand_in()
        rt:set(VALVE, rt:get(CMD, 0))
        local n2 = rt:get(N2, 0)
        local fuel = rt:get("sim/cockpit2/engine/actuators/mixture_ratio", 0) > 0.5
        local ign = rt:get("sim/cockpit2/engine/actuators/igniter_on", 0) == 1
        if fuel and ign and n2 > 10 then rt:set(BURNING, 0, 1) end
        if not fuel then rt:set(BURNING, 0, 0) end
        if rt:get(BURNING, 0) == 1 then n2 = math.min(68, n2 + 1.0 / 30)
        elseif starter_held() then n2 = math.min(30, n2 + 0.85 / 30) end
        rt:set(N2, 0, n2)
    end
end

-- settle after the flight start
seconds(3)
T.equal(rt:get("sim/cockpit2/engine/actuators/auto_ignite_on", 0), 0, "X-Plane's auto-ignite off: the model decides")
T.equal(rt:get("laminar/B747/CAS/advisory_status", 304), 1, "AUTOSTART OFF at the start: >AUTOSTART OFF")
local SPOOL = "sim/aircraft/engine/acf_spooltime_turbine"
T.equal(rt:get(SPOOL), 5, "no start: X-Plane spool time 5 s (the EEC thrust control's)")
-- the fuel-on indicator: CUTOFF, not with the fire switch pulled (ATA70_80 p.346)
local FUEL_ON = "laminar/B747/engines/fuel_on_indicator_status"
rt:set("laminar/B747/fire/engine02/ext_switch/pos_arm", 1)
seconds(0.2)
T.equal(rt:get(FUEL_ON, 0), 1, "CUTOFF: fuel-on indicator")
T.equal(rt:get(FUEL_ON, 1), 0, "CUTOFF with fire switch 2 pulled: no fuel-on indicator")
rt:set("laminar/B747/fire/engine02/ext_switch/pos_arm", 0)
-- (the FMC's step 9h3) the engines inoperative (N2 under 52 %) for the
-- FMC, the AFDS and the A/T
local INOP = "laminar/B747/engines/inop"
T.equal(rt:get(INOP, 0), 1, "not started: engine 1 inoperative")

-- autostart: AUTOSTART ON, START 1, FUEL CONTROL 1 RUN
rt:set("laminar/B747/button_switch/position", 45, 1)
rt:set("laminar/B747/toggle_switch/position", 16, 1)
seconds(1)
T.equal(rt:get(CMD, 0), 0, "autostart: START alone does not open the start valve")
T.equal(rt:get("laminar/B747/CAS/advisory_status", 304), 0, "AUTOSTART ON: no >AUTOSTART OFF")
rt:set("laminar/B747/fuel/fuel_control/toggle_sw_pos", 0, 1)   -- (the fuel module animates it; not loaded here)
seconds(2)
T.equal(rt:get(CMD, 0), 1, "autostart: RUN opens the start valve")
T.check(starter_held(), "autostart: X-Plane's starter held")
T.equal(rt:get(SPOOL), 26, "starting on the ground: X-Plane spool time 26 s (ENG-35)")
T.equal(rt:get("sim/cockpit2/engine/actuators/mixture_ratio", 0), 0, "autostart: no fuel while motoring")
seconds(25)                                           -- past 20 % N2 (PW: engines/type 0)
T.equal(rt:get("sim/cockpit2/engine/actuators/mixture_ratio", 0), 1, "autostart: fuel on")
T.equal(rt:get("laminar/B747/engines/fuel_valve_pos", 0), 1, "autostart: engine fuel valve (the fuel glue reads it)")
seconds(40)
T.check(released(), "autostart: the START switch released at 50 % N2 (command logged)")
seconds(1)
T.check(not starter_held(), "autostart: starter let go after the cutout")
seconds(40)                                           -- the start ends at a settled idle
T.equal(rt:get("laminar/B747/CAS/caution_status", 61), 0, "no STARTER CUTOUT 1")
T.equal(rt:get("laminar/B747/CAS/caution_status", 19), 0, "no ENG 1 AUTOSTART")
T.equal(rt:get(SPOOL), 5, "start over: spool time back to 5 s")
T.equal(rt:get(FUEL_ON, 0), 0, "RUN: no fuel-on indicator")
T.equal(rt:get(INOP, 0), 0, "at idle: engine 1 not inoperative")
T.equal(rt:get(INOP, 1), 1, "engine 2 not started: inoperative")

-- (2026-12-04, N19-ENG-18) P&W: the start relay still closed (START 1 out
-- and not dropping) above 52 % N2: STARTER CUTOUT 1 after 5 s (PW_PPM p.523)
switch_held = true
rt:set("laminar/B747/toggle_switch/position", 16, 1)
seconds(4.8)
T.equal(rt:get("laminar/B747/CAS/caution_status", 61), 0, "P&W, START 1 held out at idle: no STARTER CUTOUT 1 at 4.8 s")
seconds(0.4)
T.equal(rt:get("laminar/B747/CAS/caution_status", 61), 1, "P&W, START 1 held out at idle: STARTER CUTOUT 1 after 5 s")
switch_held = false
seconds(0.2)
T.equal(rt:get("laminar/B747/toggle_switch/position", 16), 0, "the switch drops")
T.equal(rt:get("laminar/B747/CAS/caution_status", 61), 0, "START 1 in: STARTER CUTOUT 1 goes")

-- a manual start motors at CUTOFF: spool time 26 s from the START switch (ENG-35)
rt:set("laminar/B747/button_switch/position", 45, 0)        -- AUTOSTART OFF
rt:set("laminar/B747/toggle_switch/position", 17, 1)         -- START 2
seconds(0.2)
T.equal(rt:get(CMD, 1), 1, "manual start: START 2 opens start valve 2")
T.equal(rt:get(SPOOL), 26, "manual motoring at CUTOFF: spool time 26 s")
rt:set("laminar/B747/toggle_switch/position", 17, 0)
seconds(0.2)
T.equal(rt:get(SPOOL), 5, "START 2 in again: spool time 5 s")
rt:set("laminar/B747/button_switch/position", 45, 1)

-- CON IGNITION ON: igniters and the memo
rt:set("laminar/B747/button_switch/position", 44, 1)
seconds(1)
T.equal(rt:get("sim/cockpit2/engine/actuators/igniter_on", 0), 1, "CON ON: X-Plane's igniter 1 on")
T.equal(rt:get("laminar/B747/CAS/memo_status", 8), 1, "CON ON: CON IGNITION ON memo")
-- (2026-11-10) the failure window's igniter failures (engines/fail/igniter:
-- 0-3 igniter 1 of engines 1-4, 4-7 igniter 2) reach the model: AUTO
-- IGNITION BOTH with igniter 1 of engine 1 failed, igniter 2 still fires;
-- both failed, X-Plane's igniter off, no ENG IGNITION (the plugs are not
-- watched), the memo stays
local IGN_FAIL = "laminar/B747/engines/fail/igniter"
rt:set(IGN_FAIL, 0, 1)
seconds(0.2)
T.equal(rt:get("sim/cockpit2/engine/actuators/igniter_on", 0), 1, "CON ON, engine 1's igniter 1 failed: igniter 2 fires")
rt:set(IGN_FAIL, 4, 1)
seconds(0.2)
T.equal(rt:get("sim/cockpit2/engine/actuators/igniter_on", 0), 0, "CON ON, engine 1's igniters 1 and 2 failed: X-Plane's igniter off")
T.equal(rt:get("laminar/B747/CAS/advisory_status", 109), 0, "CON ON, both failed: no ENG IGNITION")
T.equal(rt:get("laminar/B747/CAS/memo_status", 8), 1, "CON ON, both failed: CON IGNITION ON memo stays")
rt:set(IGN_FAIL, 0, 0)
seconds(0.2)
T.equal(rt:get("sim/cockpit2/engine/actuators/igniter_on", 0), 1, "CON ON, igniter 1 repaired: X-Plane's igniter on")
rt:set(IGN_FAIL, 4, 0)
rt:set("laminar/B747/button_switch/position", 44, 0)
seconds(1)
T.equal(rt:get("sim/cockpit2/engine/actuators/igniter_on", 0), 0, "CON OFF: igniter off")

-- (2026-12-04, N19-FAIL-01) the failure window's engine fuel valve stuck
-- (engines/fail/fuel_valve) reaches the model: engine 1 at idle, its spar
-- valve open (the fuel module's, a stand-in here); stuck open, CUTOFF: no
-- fuel to X-Plane, ENG 1 FUEL VLV (advisory 305) after 5 s; repaired, it goes
local FV_FAIL, SPAR1, ADV = "laminar/B747/engines/fail/fuel_valve", "laminar/B747/fuel/spar_vlv1_pos",
    "laminar/B747/CAS/advisory_status"
rt:set(SPAR1, 1)
seconds(6)
T.equal(rt:get(ADV, 305), 0, "engine 1 at RUN, its valves open: no ENG 1 FUEL VLV")
rt:set(FV_FAIL, 0, 1)
rt:set("laminar/B747/fuel/fuel_control/toggle_sw_pos", 0, 0)
rt:set(SPAR1, 0)
seconds(1)
T.equal(rt:get("sim/cockpit2/engine/actuators/mixture_ratio", 0), 0, "fuel valve 1 stuck open, CUTOFF: no fuel to X-Plane")
T.equal(rt:get(ADV, 305), 0, "fuel valve 1 stuck open, CUTOFF: no ENG 1 FUEL VLV at 1 s")
seconds(4.5)
T.equal(rt:get(ADV, 305), 1, "fuel valve 1 stuck open, CUTOFF: ENG 1 FUEL VLV after 5 s")
rt:set(FV_FAIL, 0, 0)
seconds(0.2)
T.equal(rt:get(ADV, 305), 0, "fuel valve 1 repaired: no ENG 1 FUEL VLV")
rt:set("laminar/B747/fuel/fuel_control/toggle_sw_pos", 0, 1)
rt:set(SPAR1, 1)
seconds(0.2)

-- (2026-12-04, N19-FAIL-01) the N2 speed card failed (engines/fail/speed_card)
-- reaches the model: START 1 pulled at idle is not let go, start valve 1
-- stays open, STARTER CUTOUT 1 after 5 s; repaired, the switch drops
local CARD_FAIL, CAUT = "laminar/B747/engines/fail/speed_card", "laminar/B747/CAS/caution_status"
local function count_cmd(name)
    local c = 0
    for _, l in ipairs(rt.command_log) do if l.name == name then c = c + 1 end end
    return c
end
rt:set(CARD_FAIL, 0, 1)
local offs = count_cmd("laminar/B747/toggle_switch/engine_start1_off")
rt:set("laminar/B747/toggle_switch/position", 16, 1)
seconds(1)
T.equal(count_cmd("laminar/B747/toggle_switch/engine_start1_off"), offs, "speed card 1 failed, START 1 at idle: not let go")
T.equal(rt:get(CMD, 0), 1, "speed card 1 failed, START 1 out: start valve 1 open")
seconds(4.5)
T.equal(rt:get(CAUT, 61), 1, "speed card 1 failed, START 1 out: STARTER CUTOUT 1")
rt:set(CARD_FAIL, 0, 0)
seconds(0.3)
T.equal(rt:get("laminar/B747/toggle_switch/position", 16), 0, "speed card 1 repaired: START 1 let go")
T.equal(rt:get(CMD, 0), 0, "speed card 1 repaired: start valve 1 closed")

-- the continuous ignition's selection (engines/fail/ign_flaps, ign_nai):
-- engine 1 at idle, flaps out: igniter on; by the flaps failed, off and the
-- P&W's ENG IGNITION; NAI 1 ON selects it again; by NAI 1 failed, off
local IGN, FLAPS = "sim/cockpit2/engine/actuators/igniter_on", "laminar/B747/cablecontrols/flap_ratio"
rt:set(FLAPS, 0.33)
seconds(1)
T.equal(rt:get(IGN, 0), 1, "flaps out: X-Plane's igniter 1 on")
T.equal(rt:get(ADV, 109), 0, "flaps out: no ENG IGNITION")
rt:set("laminar/B747/engines/fail/ign_flaps", 1)
seconds(0.2)
T.equal(rt:get(IGN, 0), 0, "the flaps' selection failed: igniter off")
T.equal(rt:get(ADV, 109), 1, "the flaps' selection failed: ENG IGNITION (P&W)")
rt:set("laminar/B747/button_switch/position", 68, 1)      -- NAI 1
seconds(0.2)
T.equal(rt:get(IGN, 0), 1, "the flaps' selection failed, NAI 1 ON: igniter on")
rt:set("laminar/B747/engines/fail/ign_nai", 0, 1)
seconds(0.2)
T.equal(rt:get(IGN, 0), 0, "NAI 1's selection failed too: igniter off")
rt:set("laminar/B747/engines/fail/ign_flaps", 0)
rt:set("laminar/B747/engines/fail/ign_nai", 0, 0)
rt:set("laminar/B747/button_switch/position", 68, 0)
rt:set(FLAPS, 0)
seconds(0.2)
T.equal(rt:get(ADV, 109), 0, "repaired, flaps up: no ENG IGNITION")

-- the autostart failed (engines/fail/autostart): START 4 and RUN 4 open no
-- start valve, ENG 4 AUTOSTART (caution 22), START 4 let go; CUTOFF clears it
rt:set("laminar/B747/engines/fail/autostart", 3, 1)
offs = count_cmd("laminar/B747/toggle_switch/engine_start4_off")
rt:set("laminar/B747/toggle_switch/position", 19, 1)
rt:set("laminar/B747/fuel/fuel_control/toggle_sw_pos", 3, 1)
seconds(1)
T.equal(rt:get(CMD, 3), 0, "autostart 4 failed, START 4 and RUN: no start valve")
T.equal(rt:get(CAUT, 22), 1, "autostart 4 failed: ENG 4 AUTOSTART")
T.check(count_cmd("laminar/B747/toggle_switch/engine_start4_off") > offs, "autostart 4 failed: START 4 let go (command logged)")
rt:set("laminar/B747/toggle_switch/position", 19, 0)
rt:set("laminar/B747/fuel/fuel_control/toggle_sw_pos", 3, 0)
seconds(0.2)
T.equal(rt:get(CAUT, 22), 0, "CUTOFF 4: no ENG 4 AUTOSTART")
rt:set("laminar/B747/engines/fail/autostart", 3, 0)

-- in the air with FUEL CONTROL 2 CUTOFF: >ENG 2 SHUTDOWN; engine 1 at 40 %: ENG 1 FAIL
rt:set("laminar/B747/gear/air_ground/pri_gnd", 0)
rt:set(N2, 0, 40)
rt:set(BURNING, 0, 1)
seconds(0.2)
T.equal(rt:get("laminar/B747/CAS/caution_status", 24), 1, "air, CUTOFF 2: >ENG 2 SHUTDOWN")
T.equal(rt:get("laminar/B747/CAS/warning_status", 28), 1, "air, N2 40 % with RUN: ENG 1 FAIL (caution level)")

-- (2026-11-10) the GE's start reads the GE's EGT (display_GE_EGT, the EEC's
-- EGT model; before, display_EGT for every type): a GE autostart of engine 3
-- on the ground past the light-off; the P&W's dataref hot does nothing, the
-- GE's at its hot start (725 °C: the start limit 750 less the margin) cuts
-- the fuel to put it back (FCOM p.880-881)
local MIX = "sim/cockpit2/engine/actuators/mixture_ratio"
rt:set("laminar/B747/gear/air_ground/pri_gnd", 1)
rt:set("laminar/B747/engines/type", 1)
rt:set(N2, 2, 0)
rt:set(BURNING, 2, 0)
rt:set("laminar/B747/toggle_switch/position", 18, 1)            -- START 3
rt:set("laminar/B747/fuel/fuel_control/toggle_sw_pos", 2, 1)    -- RUN 3
-- the stand-ins for engine 3: N2 turned up, lit with fuel and ignition
local function seconds3(s)
    for _ = 1, math.floor(s * 30 + 0.5) do
        rt:frame(1 / 30)
        local n2 = rt:get(N2, 2)
        local fuel = rt:get(MIX, 2) > 0.5
        local ign = rt:get("sim/cockpit2/engine/actuators/igniter_on", 2) == 1
        if fuel and ign and n2 > 10 then rt:set(BURNING, 2, 1) end
        if not fuel then rt:set(BURNING, 2, 0) end
        if rt:get(BURNING, 2) == 1 then n2 = n2 + 1.0 / 30 else n2 = math.min(30, n2 + 0.85 / 30) end
        rt:set(N2, 2, n2)
    end
end
rt:set("laminar/B747/engines/display_EGT", 2, 0)
rt:set("laminar/B747/engines/display_GE_EGT", 2, 0)
seconds3(22)                                          -- past 15 % N2 (GE: engines/type 1) and lit
T.equal(rt:get(BURNING, 2), 1, "GE start: engine 3 lit")
T.equal(rt:get(MIX, 2), 1, "GE start: fuel on")
rt:set("laminar/B747/engines/display_EGT", 2, 730)
rt:set("laminar/B747/engines/display_GE_EGT", 2, 400)
seconds3(1)
T.equal(rt:get(MIX, 2), 1, "GE start: display_EGT (the P&W's) at 730 °C: no hot start")
rt:set("laminar/B747/engines/display_GE_EGT", 2, 730)
seconds3(0.2)
T.equal(rt:get(MIX, 2), 0, "GE start: display_GE_EGT at 730 °C: hot start, the fuel cut")
rt:set("laminar/B747/engines/type", 0)

T.done()
