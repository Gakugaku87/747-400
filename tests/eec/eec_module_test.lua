-- Run from the repository root with LuaJIT: luajit tests/eec/eec_module_test.lua
-- The EEC module as XTLua runs it (tests/lib/xtlua.lua): the EEC model
-- through its glue (B747.42.xt.eec_thrust.lua) in B747.42.xt.EEC.lua. The
-- levers, air data, packs, anti-ice and rotor speeds in; the lever command
-- (TRA), the thrust control's target, the max line and the EEC messages
-- out, for P&W and GE. The model's numbers themselves are tested in
-- eec_model_test.lua; this checks the wiring.
local T = dofile("tests/lib/check.lua")("eec_module")
local xtlua = dofile("tests/lib/xtlua.lua")

math.randomseed(1)
local rt = xtlua.new()
local ns = rt:load("plugins/xtlua/scripts/B747.42.xt.EEC/B747.42.xt.EEC.lua").ns
rt:set("laminar/B747/simconfig", '{"PLANE":{"engines":"PW4056"}}')
rt:set("laminar/B747/newsimconfig", 1)
rt:callout("flight_start")

local function frames(seconds)
    for _ = 1, math.floor(seconds * 30 + 0.5) do rt:frame(1 / 30) end
end
local function get(name, i) return rt:get(name, i) end
local ENG = "laminar/B747/engines/"
local USER = "sim/cockpit2/engine/actuators/throttle_ratio"

-- P&W at sea level, 15 °C, three packs operating, on the ground, the EEC MODE
-- switches at NORM
for i = 7, 10 do rt:set("laminar/B747/button_switch/position", i, 1) end
rt:set("laminar/B747/engines/type", 0)
rt:set("sim/flightmodel/failures/onground_any", 1)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 1)
rt:set("sim/flightmodel2/position/pressure_altitude", 0)
rt:set("sim/cockpit2/temperature/outside_air_LE_temp_degc", 15)
rt:set("sim/cockpit2/temperature/outside_air_temp_degc", 15)
rt:set("laminar/B747/air/packs_operating", 3)    -- the pack model (B747.55.xt.packs.lua)
-- the user's throttle moves the levers (manipulate_throttle_axis)
local LEVERS = {1.0, 0.48, 0.0, 0.96}
for i = 0, 3 do rt:set(USER, i, LEVERS[i + 1]) end
frames(3)
for i = 0, 3 do
    T.near(get("laminar/B747/engine/throttle", i), LEVERS[i + 1], 0.01, "P&W: lever " .. (i + 1) .. " follows the user's throttle")
end
T.near(get(ENG .. "display_EPR_max", 0), 1.51, 0.005, "P&W: max EPR line is the EEC's rating (go-around EPR, sea level, 15 °C)")
-- (the FMC's step 9g3) the reference: the FMC's mode's (TO: the takeoff
-- rating, the go-around table's), the A/T's target the same
T.near(get(ENG .. "display_EPR_ref", 0), 1.51, 0.005, "P&W: TO's reference 1.51 (B747.42.ref_thrust_model.lua)")
T.near(get("sim/cockpit2/engine/actuators/EPR_target_bug", 0), 1.51, 0.005, "the target bug the same")
T.near(get(ENG .. "TRA", 0), 1.51, 0.005, "P&W: full forward commands the max EPR")
T.near(get(ENG .. "TRA", 3), 1.51, 0.005, "P&W: 48° TLA commands the max EPR")
-- the idle end the EPR of no net thrust at the Mach (2026-10-31; before
-- 0.95 at any Mach): standing, 1.00
T.near(get(ENG .. "TRA", 1), 1.0 + (1.25 - 1.0) * 22 / 36, 0.01, "P&W: 24° TLA commands 22/36 of the way from the idle end to the maximum climb EPR 1.25 at 38° (N19-ENG-04, PW_PPM p.196)")
T.near(get(ENG .. "TRA", 2), 1.0, 0.005, "P&W: idle lever commands the idle end (no net thrust standing: 1.00)")
rt:set("sim/flightmodel/misc/machno", 0.78)
frames(0.2)
-- (2026-11-05) at M.78 the EPR model's idle command, under X-Plane's idle
-- (B747_epr_model.idle_command; before, no net thrust's 0.669)
T.near(get(ENG .. "TRA", 2), 0.634, 0.002, "P&W: at M.78 the idle end 0.634 (under X-Plane's idle, the lever's travel from there up)")
rt:set("sim/flightmodel/misc/machno", 0)
frames(0.2)

-- packs off and engine anti-ice on engine 1
rt:set("laminar/B747/air/packs_operating", 0)
frames(0.2)
T.near(get(ENG .. "display_EPR_max", 0), 1.53, 0.005, "P&W: 3 packs off raise the max EPR by 0.02")
rt:set("laminar/B747/air/packs_operating", 3)    -- the pack model (B747.55.xt.packs.lua)

-- (2026-11-24, ENG-2 of the 2026-11-23 review) in a takeoff's thrust limit
-- the P&W's reference and maximum the FPPM's Takeoff EPR (747-400F/PW4056)
-- at the OAT: 5,000 ft, OAT 25, TAT 28. Before, the go-around table at the
-- TAT (1.572) for both
rt:set("sim/flightmodel2/position/pressure_altitude", 5000)
rt:set("sim/cockpit2/temperature/outside_air_temp_degc", 25)
rt:set("sim/cockpit2/temperature/outside_air_LE_temp_degc", 28)
frames(0.2)
T.near(get(ENG .. "display_EPR_max", 0), 1.56, 0.0005, "P&W TO at 5,000 ft, OAT 25 (TAT 28): the max EPR p.44's 1.56 (before 1.572)")
T.near(get(ENG .. "display_EPR_ref", 0), 1.56, 0.0005, "TO's reference p.44's 1.56")
-- TO 2 (the FMS's number 12, its 20 %): p.69, the maximum the full rating's
rt:set("laminar/B747/fms/thrlim/code", 12)
rt:set("laminar/B747/fms/thrlim/to_pct", 20)
frames(0.2)
T.near(get(ENG .. "display_EPR_ref", 0), 1.39, 0.0005, "TO 2's reference p.69's 1.39 (before 1.435: 20 % less thrust by the EPR model)")
T.near(get(ENG .. "to_reduction"), 20, 1e-6, "TO 2: 20 % less thrust for the FMC's climb derate")
T.near(get(ENG .. "display_EPR_max", 0), 1.56, 0.0005, "TO 2: the max EPR the full rating's")
-- D-TO (110), SEL 60: p.44's 1.32 at 60 °C under p.22's minimum for 1.56
-- (1.354): the minimum, 25 % less thrust
rt:set("laminar/B747/fms/thrlim/code", 110)
rt:set("laminar/B747/fms/thrlim/to_pct", 0)
rt:set("laminar/B747/fms/thrlim/sel", 60)
frames(0.2)
T.near(get(ENG .. "display_EPR_ref", 0), 1.354, 0.0005, "D-TO, SEL 60: p.22's minimum 1.354 for p.44's 1.56 (before 1.402: 25 % less thrust by the EPR model)")
T.near(get(ENG .. "to_reduction"), 25, 1e-6, "D-TO, SEL 60: 25 % less, the most (FCOM p.1273)")
-- GA (50) on the ground: the go-around table at the TAT, its maximum too
rt:set("laminar/B747/fms/thrlim/code", 50)
rt:set("laminar/B747/fms/thrlim/sel", -99)
frames(0.2)
T.near(get(ENG .. "display_EPR_ref", 0), 1.572, 0.0005, "GA: the go-around table at the TAT 28, 1.572 (PI.10.37)")
T.near(get(ENG .. "display_EPR_max", 0), 1.572, 0.0005, "GA: the max EPR the go-around table's")
rt:set("laminar/B747/fms/thrlim/code", 0)
rt:set(ENG .. "ref_thr_limit_mode", "")
rt:set("sim/flightmodel2/position/pressure_altitude", 0)
rt:set("sim/cockpit2/temperature/outside_air_temp_degc", 15)
rt:set("sim/cockpit2/temperature/outside_air_LE_temp_degc", 15)
frames(0.2)

-- in the climb above 25,000 ft the lever reaches the climb rating at 35°
rt:set("sim/flightmodel/failures/onground_any", 0)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 0)
rt:set("sim/flightmodel2/position/pressure_altitude", 30000)
rt:set("sim/cockpit2/temperature/outside_air_LE_temp_degc", -20)
rt:set("sim/cockpit2/gauges/indicators/airspeed_kts_pilot", 280)
rt:set("laminar/B747/antiice/nacelle/valve_pos", 0, 1)
for i = 0, 3 do rt:set(USER, i, 0.7) end
frames(3)
-- (2026-11-20, N19-ENG-01) above about 14,100 ft the maximum EPR is the
-- maximum continuous (PW_PPM p.196): 1.622, 1.582 with engine 1's
-- anti-ice (the climb's 1.57 + 0.01 under it). Before (B2, 2026-11-13) the
-- maximum continuous + 0.16: 1.78 (the display's cap 1.71). The lever's one
-- line to it at 48°
T.near(get(ENG .. "display_EPR_max", 1), 1.622, 0.005, "P&W: max EPR at 30,000 ft, TAT -20: the maximum continuous (PW_PPM p.196; before 1.78 shown 1.71)")
T.near(get(ENG .. "display_EPR_max", 0), 1.582, 0.005, "P&W: engine 1's anti-ice: its maximum continuous 1.582 (before 1.74 shown 1.71)")
T.near(get(ENG .. "TRA", 1), 1.0 + (1.57 - 1.0) * 33 / 36, 0.005, "P&W: 35° TLA commands 33/36 of the way to the maximum climb EPR 1.57 at 38° (N19-ENG-04)")
-- (step 9g3) CLB's reference the maximum climb table's; CLB 2 at 30,000 ft
-- still 4 % less thrust (the 109's washout to 35,000 ft)
rt:set(ENG .. "ref_thr_limit_mode", "CLB")
frames(0.2)
T.near(get(ENG .. "display_EPR_ref", 1), 1.57, 0.005, "P&W: CLB's reference 1.57 at 30,000 ft, TAT -20")
T.check(get(ENG .. "display_EPR_ref", 1) < get(ENG .. "display_EPR_max", 1) - 0.01, "P&W: CLB's reference under the max EPR, its digits white at CLB thrust (FCOM p.834; before, red)")
T.near(get("sim/cockpit2/engine/actuators/EPR_target_bug", 1), 1.57, 0.005, "its target bug the same")
rt:set(ENG .. "ref_thr_limit_mode", "CLB 2")
frames(0.2)
T.check(get(ENG .. "display_EPR_ref", 1) < 1.565 and get(ENG .. "display_EPR_ref", 1) > 1.53,
    string.format("CLB 2 at 30,000 ft: a little less, %.3f", get(ENG .. "display_EPR_ref", 1)))
-- the FMS's mode as a number (the other plugin's string writes do not
-- reach the EEC: s152, s141): 22 CLB 2, the EEC's text and reference from it
rt:set(ENG .. "ref_thr_limit_mode", "")
rt:set("laminar/B747/fms/thrlim/code", 22)
frames(0.2)
T.check(get(ENG .. "ref_thr_limit_mode") == "CLB 2" and get(ENG .. "display_EPR_ref", 1) < 1.565,
    "the number 22: CLB 2 for the EEC, its reference " .. get(ENG .. "display_EPR_ref", 1))
-- (2026-11-19) a P&W freighter (laminar/B747/freighter 1): the 405's CLB 2
-- gone at 15,000 ft, at 30,000 ft CLB's 1.57 (FCOM p.1273)
rt:set("laminar/B747/freighter", 1)
frames(0.2)
T.near(get(ENG .. "display_EPR_ref", 1), 1.57, 0.005, "a P&W freighter's CLB 2 at 30,000 ft: CLB's 1.57 (the 405's washout)")
rt:set("laminar/B747/freighter", 0)
frames(0.2)
T.check(get(ENG .. "display_EPR_ref", 1) < 1.565, "a passenger's again: a little less")
-- (2026-11-05 review) CRZ, the number 30, for P&W, GE and RR: a reference
-- in range and no Lua error. A reviewer read P&W's and RR's cruise table
-- lookups (find_closest_weight/altitude) as raising one every frame; they
-- do not under XTLua: the table, a global, is a namespace whose pairs()
-- gives its "values" and "functions" tables first, the level the lookups
-- skip (tested with the real init.lua). Kept as the CRZ case no test had
for _, ty in ipairs({0, 1, 2}) do
    rt:set("laminar/B747/engines/type", ty)
    rt:set("laminar/B747/fms/thrlim/code", 30)
    frames(0.5)
    T.equal(get(ENG .. "ref_thr_limit_mode"), "CRZ", "type " .. ty .. ": the number 30, CRZ for the EEC")
    local ref = get(ENG .. "display_EPR_ref", 1)
    -- (2026-11-25) the RB211's its own EPR scale (B747_rr_model.display), to 1.90
    T.check(ref > 1.0 and ref <= (ty == 2 and 1.90 or 1.71), string.format("type %d at CRZ: a reference %.3f, no Lua error", ty, ref))
end
-- (2026-11-24, ENG-7 of the 2026-11-23 review) the upstream's takeoff,
-- climb, cruise and go-around branches of PW() and GE() are gone: the FMC's
-- reference and the EEC's maximum overwrote what they set; the functions
-- only they called are gone. (2026-11-25, the RB211's rebuild: GAP_ANALYSIS.md
-- §8) the RB211's too, with its cruise table's lookups (find_closest_weight
-- and find_closest_altitude), its takeoff and climb EPR and the thrust
-- estimates they used
do
    T.check(ns.take_off_EPR_PW == nil and ns.in_flight_EPR_PW == nil and ns.in_flight_N1_GE == nil
        and ns.find_closest_temperature == nil, "take_off_EPR_PW, in_flight_EPR_PW, in_flight_N1_GE and find_closest_temperature are gone")
    -- (2026-11-25, ENG-4) the GE's takeoff N1 factor went with the takeoff
    -- display's branch
    T.check(ns.take_off_N1_GE == nil and ns.takeoff_TOGA_n1 == nil and ns.B747_ge_n1_from_xp == nil,
        "take_off_N1_GE, takeoff_TOGA_n1 and B747_ge_n1_from_xp are gone (ENG-4)")
    -- (2026-11-25, N19-ENG-23) the RB211's >ENG n RPM LIM from the EEC, as
    -- the others': B747.40.xt.engines.lua's own (its shown N1 at 111.51 %) gone
    local fe = io.open("plugins/xtlua/scripts/B747.40.xt.engines/B747.40.xt.engines.lua", "rb")
    local esrc = fe:read("*a"); fe:close()
    T.check(not esrc:find("display_N1[0] >= 111.51", 1, true) and not esrc:find("advisory_status[134]", 1, true),
        "RB211: >ENG n RPM LIM from the EEC (B747.40.xt.engines.lua's own at 111.51 % gone)")
    T.check(ns.take_off_EPR_RR == nil and ns.in_flight_EPR_RR == nil and ns.find_closest_weight == nil
        and ns.find_closest_altitude == nil and ns.take_off_thrust_corrected == nil and ns.in_flight_thrust == nil
        and ns.round_thrustcalc == nil,
        "the RB211's take_off_EPR_RR, in_flight_EPR_RR and the cruise table's and the thrust estimates' helpers are gone")
end
rt:set("laminar/B747/engines/type", 0)
rt:set("laminar/B747/fms/thrlim/code", 0)
rt:set(ENG .. "ref_thr_limit_mode", "")
-- (step 9g4) the target cursor magenta (ATA34_2 p.652): with the A/T arm
-- switch off; armed, in the climb with VNAV; not without VNAV. In VNAV's
-- idle descent with anti-ice: magenta at idle, the target bug the
-- reference still; no 0.90 in a descent's THR REF (ATHR-17)
local MAG, BUG = ENG .. "display_ref_line_magenta", "sim/cockpit2/engine/actuators/EPR_target_bug"
rt:set("laminar/B747/antiice/nacelle/valve_pos", 0, 0)
rt:set("laminar/B747/autothrottle/armed", 0)
frames(0.2)
T.equal(get(MAG), 1, "the A/T arm switch off: magenta")
rt:set("laminar/B747/autothrottle/armed", 1)
frames(0.2)
T.equal(get(MAG), 0, "armed, no VNAV: green")
rt:set("laminar/B747/autopilot/vnav_state", 2)
rt:set("laminar/B747/fms/vnav/phase", 1)
frames(0.2)
T.equal(get(MAG), 1, "VNAV in the climb: magenta")
rt:set("laminar/B747/fms/vnav/phase", 3)
rt:set("laminar/B747/fms/vnav/at", 2)
frames(0.2)
T.equal(get(MAG), 0, "VNAV's idle descent without anti-ice: green")
rt:set("laminar/B747/antiice/nacelle/valve_pos", 1, 1)
frames(0.2)
T.check(get(MAG) == 1 and get(ENG .. "display_EPR_ref", 1) <= 1.0001 and get(BUG, 1) > 1.4,
    string.format("with anti-ice: magenta at idle (standing 1.00) %.3f, the bug the reference %.3f", get(ENG .. "display_EPR_ref", 1), get(BUG, 1)))
rt:set("laminar/B747/antiice/nacelle/valve_pos", 1, 0)
rt:set("laminar/B747/autopilot/FMA/autothrottle_mode", 5)
rt:set("laminar/B747/autopilot/flightPhase", 3)
frames(0.2)
T.check(get(BUG, 1) > 1.4, string.format("THR REF in a descent: the bug the reference %.3f (before 0.90)", get(BUG, 1)))
rt:set("laminar/B747/autopilot/FMA/autothrottle_mode", 0)
rt:set("laminar/B747/autopilot/flightPhase", 0)
rt:set("laminar/B747/autopilot/vnav_state", 0)
rt:set("laminar/B747/fms/vnav/phase", 0)
rt:set("laminar/B747/fms/vnav/at", 0)
rt:set("laminar/B747/antiice/nacelle/valve_pos", 0, 0)

-- idle: X-Plane's one idle setting is approach idle while any engine selects
-- it (in the air: anti-ice, landing flaps), minimum idle otherwise (in the
-- air by pressure altitude, here 30,000 ft), 5 s after the conditions end
local IDLE = "sim/aircraft2/engine/high_idle_ratio"
local ADV = "laminar/B747/CAS/advisory_status"
rt:set("laminar/B747/gear/air_ground/pri_gnd", 0)
rt:set("sim/cockpit2/temperature/outside_air_temp_degc", -20)
frames(6)
T.near(get(IDLE), 4.1, 0.001, "idle: minimum idle in the air (30,000 ft)")
rt:set("sim/cockpit2/controls/flap_ratio", 5 / 6)          -- flaps 25
frames(0.5)
T.near(get(IDLE), 4.6, 0.001, "idle: approach idle with landing flaps")
-- (2026-12-04, N19-ENG-09) the P&W: minimum idle as soon as the flaps are at
-- 20 in the air (PW_PPM p.208-209); before, 5 s later (the CF6's)
rt:set("sim/cockpit2/controls/flap_ratio", 4 / 6)          -- flaps 20
frames(0.5)
T.near(get(IDLE), 4.1, 0.001, "idle: P&W, flaps 20 in the air: minimum idle at once")
rt:set("laminar/B747/antiice/nacelle/valve_pos", 2, 1)
frames(0.5)
T.near(get(IDLE), 4.6, 0.001, "idle: engine 3's anti-ice selects approach idle (X-Plane has one setting)")
rt:set("laminar/B747/antiice/nacelle/valve_pos", 2, 0)
for n = 0, 3 do T.equal(get(ADV, 309 + n), 0, "idle: no ENG " .. (n + 1) .. " LOW IDLE") end
T.equal(get(ADV, 223), 0, "idle: no >IDLE DISAGREE")
-- (2026-11-04) the idle faults (laminar/B747/engines/fail/idle_min,
-- idle_approach; notes/ATA-70-80.md §12): landing flaps, engine 2 stuck at
-- minimum idle: ENG 2 LOW IDLE (310)
rt:set(ENG .. "fail/idle_min", 1, 1)
rt:set("sim/cockpit2/controls/flap_ratio", 5 / 6)
frames(0.5)
T.equal(get(ADV, 310), 1, "idle_min 2, landing flaps: ENG 2 LOW IDLE")
T.equal(get(ADV, 309), 0, "no ENG 1 LOW IDLE")
rt:set(ENG .. "fail/idle_min", 1, 0)
rt:set("sim/cockpit2/controls/flap_ratio", 0)
frames(6)
rt:set(ENG .. "fail/idle_approach", 3, 1)
frames(0.5)
T.equal(get(ADV, 223), 1, "idle_approach 4, minimum idle selected: >IDLE DISAGREE")
rt:set(ENG .. "fail/idle_approach", 3, 0)
frames(0.5)
T.equal(get(ADV, 223), 0, "repaired: no >IDLE DISAGREE")
rt:set("laminar/B747/gear/air_ground/pri_gnd", 1)
rt:set("sim/cockpit2/temperature/outside_air_temp_degc", 15)
rt:set("sim/cockpit2/controls/flap_ratio", 0)
frames(6)
T.near(get(IDLE), 1.07, 0.001, "idle: minimum idle on the ground, 5 s after touchdown")

-- alternate mode: EEC MODE 2 to ALTN with the A/T on. (2026-11-20,
-- N19-ENG-05) engine 2 running at the max EPR (1.51), its alternate mode
-- the N1 mode (PW_PPM p.196-198): LIM PROT as its EPR is at the max (FCOM
-- p.900; before, the EPR command at full forward), the thrust control's
-- target its N1 from the N1 then, ramped at 100 rpm a second, the EICAS's
-- command EPR (TRA) that N1's EPR
local CAUTION = "laminar/B747/CAS/caution_status"
local EP = dofile("plugins/xtlua/scripts/B747.42.xt.EEC/B747.42.epr_model.lua")
local was_running = get("sim/flightmodel/engine/ENGN_running", 1)
local was_baro = get("sim/weather/aircraft/barometer_current_pas")
rt:set("sim/weather/aircraft/barometer_current_pas", 101325)
rt:set("sim/flightmodel2/position/pressure_altitude", 0)
rt:set("sim/cockpit2/temperature/outside_air_LE_temp_degc", 15)
rt:set("sim/flightmodel/engine/ENGN_running", 1, 1)
rt:set("sim/cockpit2/engine/indicators/engine_speed_rpm", 1, 3500)
rt:set("sim/flightmodel/engine/ENGN_N2_", 1, 95)               -- X-Plane's, under the shown
rt:set("sim/cockpit2/engine/indicators/thrust_dry_n", 1, EP.thrust(1.51, 1, 0) * 1000)
for i = 0, 3 do rt:set(USER, i, 1.0) end
frames(3)
rt:set("laminar/B747/engines/autothrottle_active", 1)
rt:set("laminar/B747/engines/autothrottle_fail", 0)
frames(0.2)
T.equal(get(ADV, 314), 0, "ALTN: no ENG 2 EEC MODE in the normal mode")
T.equal(get("laminar/B747/engines/autothrottle_fail"), 0, "ALTN: the A/T is not touched in the normal mode")
local n1_2 = get(ENG .. "display_N1", 1)
T.near(get(ENG .. "display_EPR", 1), 1.51, 0.002, "engine 2 at the max EPR")
rt:set("laminar/B747/button_switch/position", 8, 0)
frames(0.2)
T.equal(get(ADV, 314), 1, "ALTN: ENG 2 EEC MODE")
T.equal(get(ADV, 313), 0, "ALTN: no ENG 1 EEC MODE")
T.equal(get("laminar/B747/engines/autothrottle_fail"), 1, "ALTN: the A/T disconnects (its fail: the A/T model in the autopilot module takes it off, the FMC's step 9f1)")
T.equal(get(CAUTION, 76), 1, ">ENG 2 LIM PROT: P&W's EPR at the max in the alternate mode")
T.equal(get(CAUTION, 75), 0, "no >ENG 1 LIM PROT in the normal mode")
T.near(ns.B747_eec_target(1), n1_2 + 100 / 36 * 0.2, 0.1,
    string.format("ALTN 2: the N1 mode's target from the N1 then (%.1f %%), ramped at 100 rpm a second", n1_2))
T.near(get(ENG .. "TRA", 1), ns.B747_eec_epr_of_n1(ns.B747_eec_target(1)), 0.005,
    "the EICAS's command EPR (TRA): its N1 command's EPR")
T.check(get(ENG .. "TRA", 1) > 1.51 and get(ENG .. "TRA", 1) < 1.55, "a little over the max EPR " .. get(ENG .. "TRA", 1))
T.near(ns.B747_eec_epr_of_n1(EP.n1(1.40, 0, 15)), 1.40, 1e-4, "the EPR of an N1: the EPR model's back")
rt:set("laminar/B747/engines/autothrottle_fail", 0)       -- the crew re-arms the A/T
frames(0.2)
T.equal(get("laminar/B747/engines/autothrottle_fail"), 1, "ALTN: P&W A/T not usable while an EEC is in the alternate mode")
rt:set("laminar/B747/button_switch/position", 8, 1)
rt:set("laminar/B747/engines/autothrottle_fail", 0)
frames(0.2)
T.equal(get(ADV, 314), 0, "ALTN: back in the normal mode")
T.equal(get(CAUTION, 76), 0, "no LIM PROT in the normal mode")
T.equal(get("laminar/B747/engines/autothrottle_fail"), 0, "the A/T can be armed again with all EECs normal")
T.near(get(ENG .. "TRA", 1), 1.51, 0.005, "NORM: the EPR command again")
-- (2026-11-24, DSP-5 of the 2026-11-23 review) the N1 mode at idle in the
-- air: the EICAS's command EPR (TRA) not under the EPR mode's idle command
-- (the lever's idle end, B747_epr_model.idle_command). At 3,000 ft, M.34
-- the N1 command at idle (about 20 %) is under the EPR model's N1, flat
-- under EPR 0.9 there: the EPR of that N1 stuck at the halving's low end
-- 0.5, the marker at the scale's foot under the bar (c30c5ef5)
rt:set("sim/flightmodel/failures/onground_any", 0)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 0)
rt:set("sim/flightmodel2/position/pressure_altitude", 3000)
rt:set("sim/weather/aircraft/barometer_current_pas", 101325 * (1 - 6.87559e-6 * 3000) ^ 5.25588)
rt:set("sim/flightmodel/misc/machno", 0.337)
rt:set("sim/cockpit2/temperature/outside_air_LE_temp_degc", 18)
for i = 0, 3 do rt:set(USER, i, 0) end
frames(3)
rt:set("laminar/B747/button_switch/position", 8, 0)
frames(1)
local idle34 = EP.idle_command(0.337)
T.check(get(ENG .. "TRA", 1) > 0.85, string.format("ALTN 2 at idle, 3,000 ft, M.34: the command EPR %.3f, not the halving's low end 0.5 (DSP-5)", get(ENG .. "TRA", 1)))
T.near(get(ENG .. "TRA", 1), idle34, 0.002, string.format("ALTN 2 at idle: the EPR mode's idle command %.3f (estimate: the FCOM gives no ALTN marker)", idle34))
T.near(get(ENG .. "TRA", 0), idle34, 0.002, "engine 1 (EPR mode) at idle: the same idle command")
rt:set("laminar/B747/button_switch/position", 8, 1)
rt:set("sim/flightmodel/misc/machno", 0)
rt:set("sim/flightmodel2/position/pressure_altitude", 0)
rt:set("sim/cockpit2/temperature/outside_air_LE_temp_degc", 15)
rt:set("sim/flightmodel/failures/onground_any", 1)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 1)
rt:set("sim/cockpit2/engine/indicators/thrust_dry_n", 1, 0)
rt:set("sim/flightmodel/engine/ENGN_N2_", 1, 0)
rt:set("sim/flightmodel/engine/ENGN_running", 1, was_running)
rt:set("sim/weather/aircraft/barometer_current_pas", was_baro)
frames(1)

-- overspeed protection: the thrust control aims at the command until a rotor
-- nears its red line; >ENG n RPM LIM from the EEC. N2 is set for one frame
-- (the display code gives the EEC its N2 again every frame)
local RPM_LIM = 134
for i = 0, 3 do
    T.near(ns.B747_eec_target(i), get(ENG .. "TRA", i), 1e-9, "overspeed: target " .. (i + 1) .. " is the command far from the limits")
    T.equal(get(ADV, RPM_LIM + i), 0, "no >ENG " .. (i + 1) .. " RPM LIM")
end
ns.B747_eec_set_n2(0, 111.4)
rt:frame(1 / 30)
T.check(ns.B747_eec_target(0) < get(ENG .. "TRA", 0) - 0.005, "overspeed: P&W N2 at its red line holds the target below the command")
T.equal(get(ADV, RPM_LIM), 1, ">ENG 1 RPM LIM: P&W from the EEC")
T.equal(get(ADV, RPM_LIM + 1), 0, "no >ENG 2 RPM LIM")
rt:frame(1 / 30)
T.equal(get(ADV, RPM_LIM), 0, "RPM LIM goes with N2 back below its limit")

-- (2026-11-03) the display's N1 at high power from the EPR (the FCOM's Alt
-- Mode %N1, B747_epr_model.n1): at the go-around rating's thrust on a 30 °C
-- day's takeoff run (M.25) and at max EPR at 10,600 ft (the full run's s10)
-- N1 and N2 stay under the N2 limit's band (111.4 - 0.5 - 2), no RPM LIM.
-- Before, the regression on thrust / density ratio: N1 112 and 109, N2 121
-- and 116, the EEC held the thrust with RPM LIM
local P = dofile("plugins/xtlua/scripts/B747.42.xt.EEC/B747.42.epr_model.lua")
local SCALARS = {"sim/flightmodel/failures/onground_any", "laminar/B747/gear/air_ground/pri_gnd",
    "sim/flightmodel2/position/pressure_altitude",
    "sim/cockpit2/gauges/indicators/altitude_ft_pilot", "sim/weather/aircraft/barometer_current_pas",
    "sim/flightmodel/misc/machno", "sim/cockpit2/gauges/indicators/true_airspeed_kts_pilot",
    "sim/cockpit2/temperature/outside_air_temp_degc", "sim/cockpit2/temperature/outside_air_LE_temp_degc"}
local ARRAYS = {"sim/flightmodel/engine/ENGN_running", "sim/cockpit2/engine/indicators/engine_speed_rpm",
    "sim/cockpit2/engine/indicators/thrust_dry_n"}
local saved = {}
for _, n in ipairs(SCALARS) do saved[n] = get(n) end
for _, n in ipairs(ARRAYS) do saved[n] = {} for i = 0, 3 do saved[n][i] = get(n, i) end end
local function high_power(alt_ft, mach, oat, tat, epr, what)
    local d = (1 - 6.87559e-6 * alt_ft) ^ 5.25588
    rt:set("sim/flightmodel/failures/onground_any", alt_ft == 0 and 1 or 0)
    rt:set("laminar/B747/gear/air_ground/pri_gnd", alt_ft == 0 and 1 or 0)
    rt:set("sim/flightmodel2/position/pressure_altitude", alt_ft)
    rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", alt_ft)
    rt:set("sim/weather/aircraft/barometer_current_pas", 101325 * d)
    rt:set("sim/flightmodel/misc/machno", mach)
    rt:set("sim/cockpit2/gauges/indicators/true_airspeed_kts_pilot", mach * math.sqrt(1.4 * 287 * (oat + 273.15)) * 1.943844)
    rt:set("sim/cockpit2/temperature/outside_air_temp_degc", oat)
    rt:set("sim/cockpit2/temperature/outside_air_LE_temp_degc", tat)
    for i = 0, 3 do
        rt:set("sim/flightmodel/engine/ENGN_running", i, 1)
        rt:set("sim/cockpit2/engine/indicators/engine_speed_rpm", i, 3500)
        rt:set("sim/cockpit2/engine/indicators/thrust_dry_n", i, P.thrust(epr, d, mach) * 1000)
    end
    frames(1)
    local n1, n2 = get(ENG .. "display_N1", 0), get(ENG .. "display_N2", 0)
    T.check(n1 > 101 and n1 < 106, string.format("%s: N1 %.1f (the EPR's)", what, n1))
    T.check(n2 < 108.9, string.format("%s: N2 %.1f under the N2 limit's band", what, n2))
    for i = 0, 3 do T.equal(get(ADV, RPM_LIM + i), 0, what .. ": no >ENG " .. (i + 1) .. " RPM LIM") end
end
high_power(0, 0.25, 30, 34, 1.51, "the takeoff run at EPR 1.51, 30 °C")
high_power(10600, 0.45, 18, 28, 1.573, "max EPR at 10,600 ft, M.45, TAT 28 °C")
for _, n in ipairs(SCALARS) do rt:set(n, saved[n]) end
for _, n in ipairs(ARRAYS) do for i = 0, 3 do rt:set(n, i, saved[n][i]) end end
frames(1)

-- (2026-12-16, N19-ENG-07's N2) the P&W's shown N2 (B747.42.xt.EEC.PW.lua):
-- X-Plane's up to 50 % (the start), the formula from the shown N1 from 60 %
-- (a ground idle at the PW4056's IDLE N2 63-64 %, PW_PPM p.7, p.500, where
-- X-Plane's is 69.7 %: s482), blended between; at once on a flight that
-- starts with the engines running. Before, the larger of the two: X-Plane's
-- 69.7 % at a ground idle, and from 0 with the 10 s lag after an air start
do
    local XN2_, RUN = "sim/flightmodel/engine/ENGN_N2_", "sim/flightmodel/engine/ENGN_running"
    local THR, RPM = "sim/cockpit2/engine/indicators/thrust_dry_n", "sim/cockpit2/engine/indicators/engine_speed_rpm"
    local function formula(n1) return 51.57 + 0.3996 * n1 + 0.000759 * n1 * n1 end
    local was = {}
    for i = 0, 3 do was[i] = {get(RUN, i), get(XN2_, i), get(THR, i), get(RPM, i)} end
    local was_s = {}
    for _, n in ipairs(SCALARS) do was_s[n] = get(n) end
    rt:set("sim/weather/aircraft/barometer_current_pas", 101325)
    rt:set("sim/flightmodel2/position/pressure_altitude", 0)
    rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 0)
    rt:set("sim/flightmodel/misc/machno", 0)
    rt:set("sim/cockpit2/gauges/indicators/true_airspeed_kts_pilot", 0)
    rt:set("sim/cockpit2/temperature/outside_air_temp_degc", 15)
    rt:set("sim/cockpit2/temperature/outside_air_LE_temp_degc", 15)
    for i = 0, 3 do
        rt:set(RUN, i, 1)
        rt:set(XN2_, i, 69.7)
        rt:set(RPM, i, 3500)
        rt:set(THR, i, 2000)        -- a ground idle's shown N1, about 30 % (s482)
    end
    frames(5)
    local n1, n2 = get(ENG .. "display_N1", 0), get(ENG .. "display_N2", 0)
    T.check(n1 > 15 and n1 < 40, string.format("P&W ground idle: the shown N1 %.1f", n1))
    T.near(n2, formula(n1), 1.0, string.format("P&W ground idle: the shown N2 %.0f the formula's %.1f at the shown N1, not X-Plane's 69.7", n2, formula(n1)))
    -- the start: X-Plane's N2 up to 50 %, halfway to the formula at 55 %
    rt:set(XN2_, 0, 45)
    frames(2)
    T.near(get(ENG .. "display_N2", 0), 45, 0.6, "P&W start: the shown N2 X-Plane's 45 % (before, the formula's)")
    rt:set(XN2_, 0, 55)
    frames(2)
    local mid = 0.5 * 55 + 0.5 * formula(get(ENG .. "display_N1", 0))
    T.near(get(ENG .. "display_N2", 0), mid, 1.0, string.format("P&W start: at X-Plane's 55 %% halfway to the formula, %.1f", mid))
    -- a flight that starts with the engines running: engine 2 shut down until
    -- its display is at 0, then running at X-Plane's 94 %
    rt:set(RUN, 1, 0)
    rt:set(XN2_, 1, 0)
    frames(70)
    T.check(get(ENG .. "display_N2", 1) < 1, string.format("P&W shut down: the shown N2 %.1f", get(ENG .. "display_N2", 1)))
    rt:set(RUN, 1, 1)
    rt:set(XN2_, 1, 94)
    rt:frame(1 / 30)
    local n1b = get(ENG .. "display_N1", 1)
    T.near(get(ENG .. "display_N2", 1), formula(n1b), 1.0, string.format("P&W air start: the formula's %.1f at once (before, from 0 with the 10 s lag)", formula(n1b)))
    for i = 0, 3 do
        rt:set(RUN, i, was[i][1])
        rt:set(XN2_, i, was[i][2])
        rt:set(THR, i, was[i][3])
        rt:set(RPM, i, was[i][4])
    end
    for _, n in ipairs(SCALARS) do rt:set(n, was_s[n]) end
    frames(1)
end

-- the thrust control drives X-Plane's throttle (ecc_spd): engines running,
-- forward thrust, in the air; the stand-in engine gives no thrust, so the
-- EPR stays low and full forward opens the throttle fully, idle closes it
local THRO = "sim/flightmodel/engine/ENGN_thro_use"
rt:set("sim/flightmodel/failures/onground_any", 0)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 0)
-- (2026-11-10) air data in the air (10,000 ft, M.45): the thrust control's
-- slope comes from the EPR model at the pressure ratio and Mach (with none
-- the pressure ratio is held at 0.1); the fast descent below sets its own
rt:set("sim/weather/aircraft/barometer_current_pas", 101325 * (1 - 6.87559e-6 * 10000) ^ 5.25588)
rt:set("sim/flightmodel/misc/machno", 0.45)
for i = 0, 3 do
    rt:set("sim/flightmodel/engine/ENGN_running", i, 1)
    rt:set("sim/cockpit2/engine/actuators/prop_mode", i, 1)
end
for i = 0, 3 do rt:set(USER, i, 1.0) end
-- (2026-11-10: the gains for the plant, slower than before: 6 s, was 3)
frames(6)
T.near(get(THRO, 0), 1, 1e-6, "thrust control: full forward, EPR short of the command: full throttle")
T.equal(get("sim/operation/override/override_throttles"), 1, "thrust control: X-Plane's throttles are overridden")
for i = 0, 3 do rt:set(USER, i, 0.0) end
frames(3)                                                   -- the levers come back
T.equal(get(THRO, 0), 0, "thrust control: idle lever: throttle 0")
rt:set("sim/cockpit2/engine/actuators/prop_mode", 1, 3)       -- engine 2 in reverse
frames(0.2)
T.equal(get(THRO, 1), 0, "thrust control: reverser not deployed: no thrust")
rt:set("sim/cockpit2/engine/actuators/prop_mode", 1, 1)
-- (2026-12-04, N19-ENG-12) the P&W's FMU overspeed solenoid (PW_PPM
-- p.206-207): engine 1's N2 past 110.4 % for 0.5 s (given every frame, the
-- display gives it again) takes X-Plane's throttle to idle at full forward
-- (the N2 limit loop cuts it too on this stand-in, which gives no thrust);
-- under it the control takes the throttle up again
for i = 0, 3 do rt:set(USER, i, 1.0) end
frames(6)
T.near(get(THRO, 0), 1, 1e-6, "FMU overspeed: before, full forward: full throttle")
for _ = 1, 12 do
    ns.B747_eec_set_n2(0, 111)
    rt:frame(1 / 30)
end
T.check(not ns.B747_eec_fmu_overspeed(0), "FMU overspeed: not at 0.4 s")
for _ = 1, 6 do
    ns.B747_eec_set_n2(0, 111)
    rt:frame(1 / 30)
end
T.check(ns.B747_eec_fmu_overspeed(0) and not ns.B747_eec_fmu_overspeed(1), "FMU overspeed: N2 111 % for 0.6 s: engine 1's solenoid")
T.equal(ns.B747_eec_throttle(0), 0, "FMU overspeed: engine 1's throttle at idle")
T.equal(get(THRO, 0), 0, "FMU overspeed: X-Plane's throttle 1 at idle")
T.near(get(THRO, 1), 1, 1e-6, "FMU overspeed: engine 2 not")
frames(6)
T.check(not ns.B747_eec_fmu_overspeed(0), "FMU overspeed: let go with N2 back under 110.4 %")
T.near(get(THRO, 0), 1, 1e-6, "FMU overspeed: N2 back under 110.4 %: the control opens the throttle again")
for i = 0, 3 do rt:set(USER, i, 0.0) end
frames(3)

-- (2026-11-10) the open-loop test (laminar/B747/engines/eec/test_open and
-- test_step_pm; tests/flight/measure/eec_steps_*.json): the throttle held at
-- its value when the test began plus the step (per mille), whatever the
-- lever; after it the control takes the throttle up from there
local TEST_OPEN, TEST_STEP = "laminar/B747/engines/eec/test_open", "laminar/B747/engines/eec/test_step_pm"
rt:set(TEST_OPEN, 1)
rt:set(TEST_STEP, 300)
frames(0.5)
T.near(get(THRO, 0), 0.3, 1e-9, "open-loop test: the throttle when it began (0) plus 300 per mille, the lever at idle")
for i = 0, 3 do rt:set(USER, i, 1.0) end
frames(3)
T.near(get(THRO, 2), 0.3, 1e-9, "open-loop test: the lever full forward does not move it")
rt:set(TEST_STEP, -100)
frames(0.2)
T.equal(get(THRO, 0), 0, "open-loop test: not under 0")
rt:set(TEST_STEP, 0)
rt:set(TEST_OPEN, 0)
rt:frame(1 / 30)
T.check(get(THRO, 0) < 0.1, string.format("after the test: the control starts again from X-Plane's throttle (%.3f, not 1 at once)", get(THRO, 0)))
frames(6)
T.near(get(THRO, 0), 1, 1e-6, "after the test: full forward, the EPR short: full throttle again")
for i = 0, 3 do rt:set(USER, i, 0.0) end
frames(3)
T.equal(get(THRO, 0), 0, "after the test: idle lever: throttle 0")

-- (2026-11-10) the takeoff roll (B747.42.eec_model.lua, M.RAMP_W): on the
-- PSEU's ground above 30 kt the control also learns the throttle's rate, so
-- with the same small steady error (the EPR 0.01 under the command) the
-- throttle rises faster than at rest
do
    local P = dofile("plugins/xtlua/scripts/B747.42.xt.EEC/B747.42.epr_model.lua")
    rt:set("sim/flightmodel/failures/onground_any", 1)
    rt:set("laminar/B747/gear/air_ground/pri_gnd", 1)
    rt:set("sim/weather/aircraft/barometer_current_pas", 101325)
    rt:set("sim/flightmodel/misc/machno", 0.06)
    -- running engines (on the ground the fuel is cut below an N2 of 60 %:
    -- X-Plane's since 2026-12-16, the shown one before, which followed
    -- X-Plane's slowly)
    for i = 0, 3 do rt:set("sim/flightmodel/engine/ENGN_N2_", i, 90) end
    frames(90)
    -- from idle to a lever part forward, the stand-in engine's thrust held
    -- so that the EPR stays about 0.014 under the command; the control
    -- learns once its reference has settled within 0.002 (about 8 s)
    local function run(gs)
        for i = 0, 3 do rt:set(USER, i, 0.0) end
        rt:set("sim/cockpit2/engine/indicators/thrust_dry_n", 0, 0)
        frames(1)
        rt:set("sim/flightmodel/position/groundspeed", gs)
        for i = 0, 3 do rt:set(USER, i, 0.6) end
        frames(1)
        local command = get(ENG .. "TRA", 0)
        rt:set("sim/cockpit2/engine/indicators/thrust_dry_n", 0, P.thrust(command - 0.01, 1.0, 0.06) * 1000)
        frames(20)
        return get(THRO, 0), command
    end
    run(0)                                  -- the first one settles the display's filters
    local still, command = run(0)
    local rolling = run(20)                 -- 39 kt
    T.check(command > 1.1 and still > 0 and still < 1, string.format("the roll: at rest the PI alone (throttle %.3f, command EPR %.3f)", still, command))
    T.check(rolling > still + 0.01, string.format("the roll: above 30 kt on the ground the throttle rises faster (%.3f, at rest %.3f)", rolling, still))
    rt:set("sim/flightmodel/position/groundspeed", 0)
    for i = 0, 3 do rt:set(USER, i, 0.0) end
    rt:set("sim/cockpit2/engine/indicators/thrust_dry_n", 0, 0)
    rt:set("laminar/B747/gear/air_ground/pri_gnd", 0)
    rt:set("sim/flightmodel/failures/onground_any", 0)
    rt:set("sim/weather/aircraft/barometer_current_pas", 101325 * (1 - 6.87559e-6 * 10000) ^ 5.25588)
    rt:set("sim/flightmodel/misc/machno", 0.45)
    frames(3)
end

-- (2026-11-05) a fast descent at X-Plane's idle (M.66, 12,600 ft; its net
-- thrust -3.3 kN an engine, under no net thrust): with the lever a hair
-- above idle (the A/T's HOLD at 0.0013) the throttle stays closed, the EPR
-- shown under that of no net thrust. A lever a little further, its command
-- between X-Plane's idle and no net thrust, opens the throttle: the EEC can
-- set the thrust in between. Before, the shown EPR stopped at no net
-- thrust's: the lever at 0.0013 had the throttle wind up to 0.42, 2 kN an
-- engine over idle (s148, 2026-11-03), and nothing in between could be set
local d126 = (1 - 6.87559e-6 * 12600) ^ 5.25588
rt:set("sim/flightmodel2/position/pressure_altitude", 12600)
rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 12600)
rt:set("sim/weather/aircraft/barometer_current_pas", 101325 * d126)
rt:set("sim/flightmodel/misc/machno", 0.66)
rt:set("sim/cockpit2/temperature/outside_air_temp_degc", -10)
rt:set("sim/cockpit2/temperature/outside_air_LE_temp_degc", 13)
for i = 0, 3 do
    rt:set("sim/cockpit2/engine/indicators/thrust_dry_n", i, -3300)
    rt:set("sim/cockpit2/engine/indicators/engine_speed_rpm", i, 3500)   -- running: the display's N1 about 39 %
end
-- the A/T's servo brings the levers back to 0.0013 from above and lets go
-- (HOLD; the user's throttle does not move them under 0.01)
local LEVER, AT_CMD, AT_SERVO = "laminar/B747/engine/throttle", "laminar/B747/autothrottle/lever_cmd", "laminar/B747/autothrottle/servo"
rt:set(AT_CMD, 0.05)
rt:set(AT_SERVO, 1)
frames(2)
rt:set(AT_CMD, 0.0013)
frames(3)
rt:set(AT_SERVO, 0)
frames(5)
T.near(get(LEVER, 0), 0.0013, 1e-4, "fast descent: the A/T's HOLD left the lever at 0.0013")
local epr_idle = get(ENG .. "display_EPR", 0)
T.check(epr_idle < P.zero(0.66) - 0.004, string.format("fast descent at X-Plane's idle: EPR %.4f under no net thrust's %.4f",
    epr_idle, P.zero(0.66)))
T.equal(get(THRO, 0), 0, "fast descent: the lever at 0.0013 keeps the throttle closed (X-Plane's idle)")
-- the servo's lever a little further, its command between X-Plane's idle
-- and no net thrust
local lever = 0.0013
rt:set(AT_SERVO, 1)
while ns.B747_eec_command(0) < epr_idle + 0.002 and lever < 0.3 do
    lever = lever + 0.002
    rt:set(AT_CMD, lever)
    frames(0.5)
end
local cmd = ns.B747_eec_command(0)
T.check(cmd > epr_idle and cmd < P.zero(0.66), string.format("fast descent: the lever at %.4f commands %.4f, between X-Plane's idle and no net thrust",
    get(LEVER, 0), cmd))
frames(5)
T.check(get(THRO, 0) > 0.03, string.format("fast descent: that command opens the throttle (%.3f)", get(THRO, 0)))
rt:set(AT_CMD, 0)
frames(3)
rt:set(AT_SERVO, 0)
for i = 0, 3 do
    rt:set("sim/cockpit2/engine/indicators/thrust_dry_n", i, saved["sim/cockpit2/engine/indicators/thrust_dry_n"][i])
    rt:set("sim/cockpit2/engine/indicators/engine_speed_rpm", i, saved["sim/cockpit2/engine/indicators/engine_speed_rpm"][i])
end
for _, n in ipairs({"sim/flightmodel2/position/pressure_altitude", "sim/cockpit2/gauges/indicators/altitude_ft_pilot",
        "sim/weather/aircraft/barometer_current_pas", "sim/flightmodel/misc/machno",
        "sim/cockpit2/temperature/outside_air_temp_degc", "sim/cockpit2/temperature/outside_air_LE_temp_degc"}) do
    rt:set(n, saved[n])
end
frames(1)
rt:set("sim/flightmodel/failures/onground_any", 1)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 1)

-- GE at sea level, 15 °C
rt:set("laminar/B747/simconfig", '{"PLANE":{"engines":"CF6-80C2B1F"}}')
rt:set("laminar/B747/newsimconfig", 1)
rt:set("laminar/B747/engines/type", 1)
rt:set("sim/flightmodel/failures/onground_any", 1)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 1)
rt:set("sim/flightmodel2/position/pressure_altitude", 0)
rt:set("sim/cockpit2/temperature/outside_air_LE_temp_degc", 15)
rt:set("sim/cockpit2/gauges/indicators/airspeed_kts_pilot", 0)
for i = 0, 3 do rt:set(USER, i, 1.0) end
frames(3)
T.near(get(ENG .. "display_N1_max", 0), 103.8, 0.05, "GE: max N1 line is the EEC's rating (go-around N1, sea level, 15 °C)")
T.near(get(ENG .. "TRA", 0), 103.8, 0.05, "GE: full forward commands the max N1")
T.near(ns.B747_eec_target(0), get(ENG .. "TRA", 0), 1e-9, "GE: the target is the command far from the limits")
ns.B747_eec_set_n2(2, 112.5)
rt:frame(1 / 30)
T.check(ns.B747_eec_target(2) < get(ENG .. "TRA", 2) - 0.2, "overspeed: GE N2 at its red line holds the target below the command")
T.equal(get(ADV, RPM_LIM + 2), 1, ">ENG 3 RPM LIM: GE from the EEC")
rt:frame(1 / 30)
T.equal(get(ADV, RPM_LIM + 2), 0, "GE: RPM LIM goes with N2 back below its limit")
-- (2026-11-24, PNL-5) the EICAS's command N1 (TRA) of a running engine at
-- the idle lever: the idle N1 the display is pinned to (FCOM p.873: the
-- command equals the actual N1 once stable), not the EEC's own idle end
-- (25 %, under any idle); the display's pin still works off the EEC's own
-- command; a stopped engine's: the EEC's
local running_was = get("sim/flightmodel/engine/ENGN_running", 1)
rt:set(USER, 1, 0)
rt:set("sim/flightmodel/engine/ENGN_running", 1, 0)
frames(3)
T.near(ns.B747_eec_command(1), 25, 1e-6, "GE: the idle lever's own command 25 % (under any idle)")
T.near(get(ENG .. "TRA", 1), 25, 1e-6, "GE: engine 2 stopped: the EICAS's command the EEC's")
local n1_was = get(ENG .. "display_N1", 1)
rt:set("sim/flightmodel/engine/ENGN_running", 1, 1)
frames(10)
local pin = ns.B747_ge_idle_pin(1, 0)
T.near(pin, 25.9, 1e-6, "GE: the ground's idle pin 25.9 %")
T.near(get(ENG .. "TRA", 1), pin, 1e-6, "GE: engine 2 running at idle: the EICAS's command the idle pin")
T.check(get(ENG .. "display_N1", 1) > n1_was + 5 and get(ENG .. "display_N1", 1) < pin,
    string.format("GE: the display goes to the idle pin as before (%.1f from %.1f)", get(ENG .. "display_N1", 1), n1_was))
rt:set(USER, 1, 1.0)
frames(3)
T.near(get(ENG .. "TRA", 1), ns.B747_eec_command(1), 1e-6, "GE: the lever forward: the EICAS's command the EEC's")
rt:set("sim/flightmodel/engine/ENGN_running", 1, running_was)
frames(1)
-- (2026-11-25, the 2026-11-23 review's ENG-4) the GE's takeoff shows the N1
-- model's too, not X-Plane's N1 times the upstream's takeoff factor: on the
-- takeoff roll with the thrust limit TO, the N1 shown is the model's at the
-- engine's thrust, the same with CLB (the thrust reduction: before, 105.5 to
-- 110.0 in s325's point), whatever X-Plane's own N1, and the EEC's thrust
-- control has the model's slope (before nil: its tables)
do
    local F, MACH = 224000, 0.24            -- N, s325's 161 kt
    local was = {mach = get("sim/flightmodel/misc/machno"), n1 = get("sim/flightmodel/engine/ENGN_N1_", 0),
        thrust = get("sim/cockpit2/engine/indicators/thrust_dry_n", 0), mode = get(ENG .. "ref_thr_limit_mode"),
        baro = get("sim/weather/aircraft/barometer_current_pas")}
    rt:set("sim/weather/aircraft/barometer_current_pas", 101325)
    rt:set("sim/flightmodel/misc/machno", MACH)
    rt:set("sim/cockpit2/engine/indicators/thrust_dry_n", 0, F)
    rt:set("sim/flightmodel/engine/ENGN_N1_", 0, 99.0)
    rt:set(ENG .. "ref_thr_limit_mode", "TO")
    frames(3)
    local to_n1 = get(ENG .. "display_N1", 0)
    local want = ns.B747_ge_n1_of_thrust(F)
    T.near(to_n1, want, 0.06, string.format("GE: TO on the takeoff roll: the N1 shown %.1f the model's at %d kN, M%.2f (%.1f)", to_n1, F / 1000, MACH, want))
    rt:set("sim/flightmodel/engine/ENGN_N1_", 0, 103.0)
    frames(3)
    T.near(get(ENG .. "display_N1", 0), to_n1, 0.06, "GE: TO: X-Plane's own N1 does not move it (before, X-Plane's N1 times the factor)")
    rt:set(ENG .. "ref_thr_limit_mode", "CLB")
    frames(1)
    T.near(get(ENG .. "display_N1", 0), to_n1, 0.06, "GE: TO to CLB at the same thrust: no jump (before, 105.5 to 110.0 in s325)")
    rt:set(ENG .. "ref_thr_limit_mode", "TO")
    frames(1)
    local slope = ns.B747_eec_plant_slope("GE", 0, 1.0)
    T.check(slope ~= nil and slope > 15, string.format("GE: TO: the thrust control's slope the model's (%s; before nil, the tables)", tostring(slope)))
    -- the reverser out on the ground: X-Plane's thrust_dry_n stays the
    -- engine's forward thrust (s187 2026-11-21, full reverse: +203,170 N at
    -- X-Plane's N1 84.1; the net thrust, POINT_thrust, below none), so the N1
    -- shown is the model's at it, as in forward thrust (about 93 %; before
    -- ENG-4, X-Plane's N1 times the takeoff factor: 89.2), not the idle pin's
    -- and not the model's no-thrust N1
    local rev_was = get("sim/cockpit2/annunciators/reverser_on", 0)
    rt:set("sim/cockpit2/annunciators/reverser_on", 0, 1)
    rt:set("sim/flightmodel/misc/machno", 0.0)
    rt:set("sim/cockpit2/engine/indicators/thrust_dry_n", 0, 203170)
    rt:set("sim/flightmodel/engine/ENGN_N1_", 0, 84.1)
    frames(1)
    local rev_n1, rev_want = get(ENG .. "display_N1", 0), ns.B747_ge_n1_of_thrust(203170)
    T.check(math.abs(rev_n1 - rev_want) < 0.06 and rev_n1 > 88,
        string.format("GE: full reverse on the ground: the N1 shown %.1f the model's at 203 kN (%.1f)", rev_n1, rev_want))
    rt:set("sim/cockpit2/annunciators/reverser_on", 0, rev_was)
    rt:set("sim/flightmodel/misc/machno", was.mach)
    rt:set("sim/flightmodel/engine/ENGN_N1_", 0, was.n1)
    rt:set("sim/cockpit2/engine/indicators/thrust_dry_n", 0, was.thrust)
    rt:set(ENG .. "ref_thr_limit_mode", was.mode)
    rt:set("sim/weather/aircraft/barometer_current_pas", was.baro)
    frames(1)
end

-- (ENG-31) GE in reverse: X-Plane's maximum reverse throttle 1, the
-- reverse throttle the ECU's share of the maximum rated thrust (0.9 at full
-- reverse, half at half), none at reverse idle or with the reverser moving
local REVL, DEPLOY = "laminar/B747/engine/throttle_reversor", "sim/flightmodel2/engines/thrust_reverser_deploy_ratio"
local REVMAX = "sim/aircraft/engine/acf_throtmax_REV"
for i = 0, 3 do
    rt:set("sim/flightmodel/engine/ENGN_running", i, 1)
    rt:set("sim/cockpit2/engine/actuators/prop_mode", i, 1)
end
rt:set("sim/cockpit2/engine/actuators/prop_mode", 1, 3)       -- engine 2 in reverse
rt:set(DEPLOY, 1, 1)
rt:set(REVL, 1, -1)                                             -- full reverse
frames(3)
T.near(get(REVMAX), 1.0, 1e-6, "GE: X-Plane's maximum reverse throttle 1")
T.near(get(THRO, 1), 0.9, 1e-6, "GE: full reverse: 90 % of the maximum rated thrust (ATA70_80 p.208)")
rt:set(REVL, 1, -0.5)
frames(0.2)
T.near(get(THRO, 1), 0.45, 1e-6, "GE: half the reverse lever: half of it (a direct function of TLA)")
rt:set(REVL, 1, 0)                                              -- reverse idle
frames(1)
T.equal(get(THRO, 1), 0, "GE: reverse idle: throttle 0")
rt:set(REVL, 1, -1)
rt:set(DEPLOY, 1, 0.5)                                          -- the cowls moving
frames(0.2)
T.equal(get(THRO, 1), 0, "GE: the reverser in transit: idle (p.208)")
rt:set(DEPLOY, 1, 1)
-- (2026-11-20, N19-ENG-03) P&W: the EEC's N1 mode in reverse, 87 % N1 at
-- full reverse (PW_PPM p.204, p.250; the loop's numbers in
-- eec_model_test.lua): from idle X-Plane's throttle opens under the N1's
-- rate (not at once to the lever's); reverse idle and the sleeves moving:
-- idle; back in forward, idle until the sleeves are stowed (p.552). Before,
-- the reverse throttle the lever's (0.6 for -0.6, 1 at full at once)
local user_was = get(USER, 1)
rt:set("laminar/B747/engines/type", 0)
rt:set(REVL, 1, -0.01)                                          -- reverse idle first
frames(0.5)
T.equal(get(THRO, 1), 0, "P&W: reverse idle: throttle 0")
T.near(get(REVMAX), 0.8, 1e-6, "P&W: X-Plane's maximum reverse throttle back to the acf's 0.8")
rt:set(REVL, 1, -1)                                             -- full reverse
frames(0.1)
local th1 = get(THRO, 1)
frames(0.1)
T.check(th1 > 0 and th1 < 1 and get(THRO, 1) > th1,
    string.format("P&W full reverse from idle, the shown N1 %.1f: the throttle opens gradually (%.3f, then %.3f)",
        get(ENG .. "display_N1", 1), th1, get(THRO, 1)))
-- (2026-11-24, PNL-4) the EICAS's command EPR (TRA) with the reverser out:
-- the EPR of the reverse N1 command (an estimate; the mark now stays in
-- reverse: FCOM p.832-833); the other engines keep their forward command.
-- Before, the forward lever's idle command (1.00 standing)
local tat = get("sim/cockpit2/temperature/outside_air_LE_temp_degc")
local rev_full = ns.B747_eec_epr_of_n1(ns.B747_eec_model.pw_reverse_n1(1, tat))
local rev_idle = ns.B747_eec_epr_of_n1(ns.B747_eec_model.pw_reverse_n1(0, tat))
T.near(get(ENG .. "TRA", 1), rev_full, 1e-6, "P&W full reverse: the command EPR is the reverse N1 command's (87 % N1)")
T.check(rev_full > 1.25 and rev_full < 1.35, string.format("P&W full reverse standing: command EPR %.3f (the shown EPR in s341: 1.28)", rev_full))
T.near(get(ENG .. "TRA", 0), ns.B747_eec_command(0), 1e-6, "P&W: engine 1 not in reverse keeps its forward command")
rt:set(REVL, 1, -0.01)
frames(2)
T.equal(get(THRO, 1), 0, "P&W: back to reverse idle: throttle 0")
T.near(get(ENG .. "TRA", 1), rev_idle, 1e-6, "P&W reverse idle: the reverse idle N1's EPR")
T.check(rev_idle > 0.97 and rev_idle < 1.1, string.format("P&W reverse idle standing: command EPR %.3f", rev_idle))
rt:set(REVL, 1, -1)
rt:set(DEPLOY, 1, 0.5)                                          -- the sleeves moving
frames(0.2)
T.equal(get(THRO, 1), 0, "P&W: the sleeves in transit: idle (PW_PPM p.250)")
T.near(get(ENG .. "TRA", 1), rev_idle, 1e-6, "P&W: the sleeves in transit: the command EPR reverse idle's")
-- stowing (forward again) with the thrust lever advanced: idle until stowed
rt:set(REVL, 1, 0)
rt:set("sim/cockpit2/engine/actuators/prop_mode", 1, 1)
rt:set(USER, 1, 0.8)
frames(1)
T.equal(get(THRO, 1), 0, "P&W: the sleeves still stowing, the lever advanced: idle (PW_PPM p.552)")
T.near(get(ENG .. "TRA", 1), rev_idle, 1e-6, "P&W: still stowing: the command EPR reverse idle's")
rt:set(DEPLOY, 1, 0)                                            -- stowed
frames(0.2)
T.near(get(ENG .. "TRA", 1), ns.B747_eec_command(1), 1e-6, "P&W stowed: the forward lever's command again")
rt:set(USER, 1, user_was)
rt:set(DEPLOY, 1, 1)
rt:set("sim/cockpit2/engine/actuators/prop_mode", 1, 3)
rt:set("laminar/B747/engines/type", 1)
rt:set(REVL, 1, 0)
rt:set(DEPLOY, 1, 0)
rt:set("sim/cockpit2/engine/actuators/prop_mode", 1, 1)
for i = 0, 3 do rt:set("sim/flightmodel/engine/ENGN_running", i, 0) end
frames(0.2)

-- the engine type strings: CF6-80C2-B1F1 is not taken for the B1F (ENG-30)
rt:set("laminar/B747/simconfig", '{"PLANE":{"engines":"CF6-80C2-B1F1"}}')
frames(0.2)
T.equal(ns.engine_max_thrust_n, 276000, "CF6-80C2-B1F1: its own max thrust (it used to match B1F first)")
rt:set("laminar/B747/simconfig", '{"PLANE":{"engines":"CF6-80C2-B1F"}}')
frames(0.2)
T.equal(ns.engine_max_thrust_n, 258000, "CF6-80C2-B1F: 258,000 N")

-- RR: (2026-11-25, N19-ENG-23) its RPM LIM from the EEC as the others'
-- (before, B747.40.xt.engines.lua's own on its shown N1 at 111.51 %: the EEC
-- left it alone); no limit holding: cleared
rt:set("laminar/B747/engines/type", 2)
rt:set(ADV, RPM_LIM, 1)
ns.B747_eec_set_n2(0, 50)
rt:frame(1 / 30)
T.equal(get(ADV, RPM_LIM), 0, "RR: the EEC writes RPM LIM (none: no limit holding)")

-- (the FMC's step 9f2) the A/T's servo excited: the levers to its command
-- at 10 degrees a second (5 s the travel); the hand moving one: it follows
-- the hand, a second after it stops back to the command; the servo off:
-- the levers stay
local LEV = "laminar/B747/engine/throttle"
for i = 0, 3 do rt:set(USER, i, 0.2) end
frames(2)
local l0 = get(LEV, 0)
rt:set("laminar/B747/autothrottle/lever_cmd", l0 + 0.4)
rt:set("laminar/B747/autothrottle/servo", 1)
frames(1)
T.near(get(LEV, 0) - l0, 0.2, 0.03, "the servo: 0.2 of the lever in a second (10 degrees)")
frames(2)
T.near(get(LEV, 0), l0 + 0.4, 0.01, "at the command")
rt:set(USER, 1, 0.9)
frames(0.5)
T.check(get(LEV, 1) > l0 + 0.4 + 0.1, "the hand on lever 2: it follows the hand")
T.near(get(LEV, 0), l0 + 0.4, 0.01, "lever 1 stays at the command")
frames(3)
T.near(get(LEV, 1), l0 + 0.4, 0.01, "the hand still a second: back to the command")
rt:set("laminar/B747/autothrottle/servo", 0)
frames(1)
T.near(get(LEV, 0), l0 + 0.4, 0.01, "the servo off: the levers stay (no hand)")

-- (2026-11-04) the failures (laminar/B747/engines/fail/*; notes/ATA-70-80.md
-- §10): EEC 2 reverts by itself: ENG 2 EEC MODE (advisory 314), the ALTN
-- light's dataref; EEC faults on the ground: >ENG n CONTROL (110-113), three
-- of them >ENG CONTROLS (323)
local ADV = "laminar/B747/CAS/advisory_status"
for i = 0, 3 do rt:set("laminar/B747/engines/display_N2", i, 70) end
rt:set(ENG .. "fail/eec_altn", 1, 1)
frames(0.5)
T.equal(get(ADV, 314), 1, "EEC 2 reverted by itself: ENG 2 EEC MODE")
T.equal(get(ENG .. "eec/altn_light", 1), 1, "EEC 2 reverted: the ALTN light's dataref")
T.equal(get(ENG .. "eec/altn_light", 0), 0, "EEC 1 normal: no ALTN light")
T.equal(get(ADV, 111), 1, "EEC 2 reverted on the ground: >ENG 2 CONTROL")
rt:set(ENG .. "fail/eec_fault", 0, 1)
rt:set(ENG .. "fail/eec_fault", 2, 1)
frames(0.5)
T.equal(get(ADV, 110) + get(ADV, 112), 2, "EEC 1, 3 faults: >ENG 1, 3 CONTROL")
T.equal(get(ADV, 323), 1, "three EECs degraded: >ENG CONTROLS")
rt:set(ENG .. "fail/eec_altn", 1, 0)
rt:set(ENG .. "fail/eec_fault", 0, 0)
rt:set(ENG .. "fail/eec_fault", 2, 0)
frames(0.5)
T.equal(get(ADV, 314) + get(ADV, 111) + get(ADV, 323), 0, "repaired: no messages")
T.equal(get(ENG .. "eec/altn_light", 1), 0, "repaired: no ALTN light")
-- (2026-12-04, N19-ENG-13) the P&W EEC's sensors (fail/eec_sensor: 0-3 Tt2,
-- 4-7 Pt2, 8-11 Pt4.95): each reverts that EEC to the alternate mode (PW_PPM
-- p.220); not the RR's nor the GE's (no source)
local SENSOR = ENG .. "fail/eec_sensor"
rt:set(SENSOR, 5, 1)                                        -- Pt2 of engine 2
frames(0.5)
T.equal(get(ADV, 314), 0, "RR, Pt2 2 failed: no ENG 2 EEC MODE (no source)")
rt:set("laminar/B747/engines/type", 1)
frames(0.5)
T.equal(get(ADV, 314), 0, "GE, Pt2 2 failed: no ENG 2 EEC MODE (no source)")
rt:set("laminar/B747/engines/type", 0)
frames(0.5)
T.equal(get(ADV, 314), 1, "P&W, Pt2 2 failed: ENG 2 EEC MODE")
T.equal(get(ENG .. "eec/altn_light", 1), 1, "P&W, Pt2 2 failed: the ALTN light's dataref")
T.equal(get(ADV, 111), 1, "P&W, Pt2 2 failed on the ground: >ENG 2 CONTROL")
T.equal(get(ADV, 313) + get(ADV, 315) + get(ADV, 316), 0, "the other EECs normal")
rt:set(SENSOR, 5, 0)
for _, k in ipairs({0, 11}) do                              -- Tt2 of engine 1, Pt4.95 of engine 4
    rt:set(SENSOR, k, 1)
    frames(0.5)
    rt:set(SENSOR, k, 0)
end
T.equal(get(ADV, 313) + get(ADV, 316), 2, "P&W, Tt2 1 and Pt4.95 4 failed: ENG 1 and 4 EEC MODE")
frames(0.5)
T.equal(get(ADV, 314), 1, "P&W, repaired: still in the alternate mode until the switch is used (PW_PPM p.198)")
for _, b in ipairs({7, 8, 10}) do rt:set("laminar/B747/button_switch/position", b, 0) end
frames(0.5)
for _, b in ipairs({7, 8, 10}) do rt:set("laminar/B747/button_switch/position", b, 1) end
frames(0.5)
T.equal(get(ADV, 313) + get(ADV, 314) + get(ADV, 316) + get(ADV, 111), 0, "EEC MODE 1, 2, 4 ALTN then NORM: normal again")
rt:set("laminar/B747/engines/type", 2)

-- (2026-11-07) the fuel per thrust above FL370 (B747.42.xt.sfc_corr.lua,
-- 補正, notes/AERO.md §3.18): X-Plane's four jet SFC figures (kg/(N s)),
-- the acf's own (read once, the first frame they are there) times the
-- altitude's factor (B747.42.sfc_corr_model.lua), the P&W only
local SC = dofile("plugins/xtlua/scripts/B747.42.xt.EEC/B747.42.sfc_corr_model.lua")
local SFC = "sim/aircraft/overflow/jet_SFC_"
local KGNS = 1 / 3600 / 9.80665        -- lb/lbf/h to kg/(N s): 2.8325e-5
local ACF = {takeoff = 0.300, climb = 0.440, locrz = 0.470, hicrz = 0.535}
local function sfc(k) return get(SFC .. k) end
rt:set("laminar/B747/engines/type", 0)
rt:set("sim/flightmodel2/position/pressure_altitude", 39000)
for k, v in pairs(ACF) do rt:set(SFC .. k, v * KGNS) end
frames(0.2)
for k, v in pairs(ACF) do
    T.near(sfc(k), v * KGNS * 1.018, 1e-12, "P&W at FL390: " .. k .. " the acf's +1.8 %")
end
frames(1)
T.near(sfc("hicrz"), ACF.hicrz * KGNS * 1.018, 1e-12, "the frames after: the same, not compounded")
rt:set("sim/flightmodel2/position/pressure_altitude", 35000)
frames(0.2)
T.near(sfc("hicrz"), ACF.hicrz * KGNS, 1e-12, "FL350: the acf's own")
rt:set("sim/flightmodel2/position/pressure_altitude", 42000)
frames(0.2)
T.near(sfc("climb"), ACF.climb * KGNS * SC.factor(42000), 1e-12, "FL420: between FL410's and FL430's")
-- (2026-12-16, notes/AERO.md §3.34) the GE and the RB211: the P&W's
-- factors times their own fuel per thrust over the P&W's (the model's
-- engine_ratio) from the corrected thrust, the Mach and the lift
-- coefficient (the weight); before, the acf's own for both
local PA, MACH = "sim/weather/aircraft/barometer_current_pas", "sim/flightmodel/misc/machno"
local THR, WT = "sim/cockpit2/engine/indicators/thrust_dry_n", "sim/flightmodel/weight/m_total"
local saved = {pa = get(PA), m = get(MACH), w = get(WT), t = {}}
for i = 0, 3 do saved.t[i] = get(THR, i) end
local pa420 = 22632.06 * math.exp(-4.80634e-5 * (42000 - 36089))
rt:set(PA, pa420)
rt:set(MACH, 0.85)
rt:set(WT, 250000)
for i = 0, 3 do rt:set(THR, i, 40000) end
local fd420, cl420 = 40 / (pa420 / 101325), SC.lift_coefficient(250000, pa420, 0.85)
local pw420 = SC.total(42000, fd420, 0.85)
frames(0.2)
T.near(sfc("hicrz"), ACF.hicrz * KGNS * pw420, 1e-12,
    string.format("P&W at FL420, M.85, 40 kN an engine (F/delta %.0f kN): the altitude's and the thrust's, %.4f", fd420, pw420))
rt:set("laminar/B747/engines/type", 1)
frames(0.2)
local geR = SC.engine_ratio(1, fd420, 0.85, cl420)
T.near(sfc("hicrz"), ACF.hicrz * KGNS * pw420 * geR, 1e-12,
    string.format("GE there: times its own over the P&W's, %.4f (CL %.3f; before: the acf's own)", geR, cl420))
T.check(geR > 0.96 and geR < 0.99, "the GE's in the cruise 1-4 % under the P&W's (FCOM PI.21.2 under PI.11.2): " .. geR)
for _, k in ipairs({"takeoff", "climb", "locrz"}) do
    T.near(sfc(k), ACF[k] * KGNS * pw420 * geR, 1e-12, "GE there: " .. k .. " the same factor")
end
rt:set("laminar/B747/engines/type", 2)
frames(0.2)
T.near(sfc("hicrz"), ACF.hicrz * KGNS * pw420, 1e-12, "RB211 there: the P&W's (no source; before: the acf's own)")
-- standing at idle, 18 kN an engine: the ICAO's 7 %
rt:set(PA, 101325)
rt:set(MACH, 0)
rt:set("sim/flightmodel2/position/pressure_altitude", 0)
for i = 0, 3 do rt:set(THR, i, 18000) end
frames(0.2)
T.near(sfc("takeoff"), ACF.takeoff * KGNS * SC.engine_ratio(2, 18, 0), 1e-12,
    string.format("RB211 standing at idle: %.3f (ICAO 1RR011 over 1PW041 at 7 %%)", SC.engine_ratio(2, 18, 0)))
rt:set("laminar/B747/engines/type", 1)
frames(0.2)
T.near(sfc("takeoff"), ACF.takeoff * KGNS * SC.engine_ratio(1, 18, 0), 1e-12,
    string.format("GE standing at idle: %.3f (ICAO 1GE023 over 1PW041 at 7 %%)", SC.engine_ratio(1, 18, 0)))
rt:set("laminar/B747/engines/type", 0)
frames(0.2)
T.near(sfc("takeoff"), ACF.takeoff * KGNS, 1e-12, "P&W standing: the acf's own")
rt:set(PA, saved.pa)
rt:set(MACH, saved.m)
rt:set(WT, saved.w)
for i = 0, 3 do rt:set(THR, i, saved.t[i]) end
rt:set("sim/flightmodel2/position/pressure_altitude", 42000)
frames(0.2)
T.near(sfc("hicrz"), ACF.hicrz * KGNS * SC.total(42000, (function()
    local d, t = saved.pa / 101325, 0
    for i = 0, 3 do if saved.t[i] > t then t = saved.t[i] end end
    return d >= 0.05 and t / 1000 / d or nil
end)(), saved.m), 1e-12, "P&W again: corrected")
-- sfc_corr_off: the acf's own back once, then left alone (an SFC sweep's
-- writes stay)
rt:set("laminar/B747/debug/sfc_corr_off", 1)
frames(0.2)
T.near(sfc("hicrz"), ACF.hicrz * KGNS, 1e-12, "sfc_corr_off 1: the acf's own back")
rt:set(SFC .. "hicrz", 0.6 * KGNS)
frames(0.5)
T.near(sfc("hicrz"), 0.6 * KGNS, 1e-12, "sfc_corr_off 1: another writer's figure stays")
rt:set(SFC .. "hicrz", ACF.hicrz * KGNS)
rt:set("laminar/B747/debug/sfc_corr_off", 0)
frames(0.2)
T.near(sfc("hicrz"), ACF.hicrz * KGNS * SC.factor(42000), 1e-12, "sfc_corr_off 0: corrected again from the acf's own")
-- (2026-11-11 review) the scripts going (XTLua's aircraft_unload): the
-- acf's own back (a reloaded module reads them, not the corrected ones)
rt:callout("aircraft_unload")
T.near(sfc("hicrz"), ACF.hicrz * KGNS, 1e-12, "aircraft_unload: the acf's own back")
frames(0.2)
T.near(sfc("hicrz"), ACF.hicrz * KGNS * SC.factor(42000), 1e-12, "the next frames: corrected again from them")
rt:set("sim/flightmodel2/position/pressure_altitude", 0)

-- (2026-11-10, ENG-33) the EGT shown from the engine's state (B747.42.
-- egt_model.lua through B747.42.xt.egt.lua): the P&W's display_EGT from the
-- EPR shown, the GE's display_GE_EGT from the N1 shown, the RB211's
-- X-Plane's EGT x 785/960 through egt_thermal_profile as before. X-Plane's
-- EGT (its spikes) no longer reaches the P&W's and the GE's. Before, the
-- P&W's was X-Plane's x 654/960: about 250 °C in the cruise
local G = dofile("plugins/xtlua/scripts/B747.42.xt.EEC/B747.42.egt_model.lua")
local XEGT, BURN, XN2 = "sim/flightmodel/engine/ENGN_EGT_c", "sim/flightmodel2/engines/engine_is_burning_fuel", "sim/flightmodel/engine/ENGN_N2_"
local STARTER = "sim/flightmodel2/engines/starter_is_running"
local function cruise(tat)
    local d = (1 - 6.87559e-6 * 35000) ^ 5.25588
    rt:set("sim/flightmodel/failures/onground_any", 0)
    rt:set("laminar/B747/gear/air_ground/pri_gnd", 0)
    rt:set("sim/flightmodel2/position/pressure_altitude", 35000)
    rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 35000)
    rt:set("sim/weather/aircraft/barometer_current_pas", 101325 * d)
    rt:set("sim/flightmodel/misc/machno", 0.84)
    rt:set("sim/cockpit2/temperature/outside_air_temp_degc", tat - 35)
    rt:set("sim/cockpit2/temperature/outside_air_LE_temp_degc", tat)
    rt:set("sim/cockpit2/gauges/indicators/true_airspeed_kts_pilot", 0.84 * math.sqrt(1.4 * 287 * (tat - 35 + 273.15)) * 1.943844)
    for i = 0, 3 do
        rt:set("sim/flightmodel/engine/ENGN_running", i, 1)
        rt:set("sim/cockpit2/engine/actuators/prop_mode", i, 1)
        rt:set("sim/cockpit2/engine/indicators/engine_speed_rpm", i, 3500)
        rt:set("sim/cockpit2/engine/indicators/thrust_dry_n", i, P.thrust(1.38, d, 0.84) * 1000)
        rt:set(BURN, i, 1)
        rt:set(XN2, i, 90)
        rt:set(XEGT, i, 300)
    end
end
rt:set("laminar/B747/simconfig", '{"PLANE":{"engines":"PW4056"}}')
rt:set("laminar/B747/newsimconfig", 1)
rt:set("laminar/B747/engines/type", 0)
cruise(-14)
frames(20)
T.near(get(ENG .. "display_EPR", 0), 1.38, 0.002, "EGT: the P&W in the cruise at the FCOM's EPR 1.38")
for i = 0, 3 do
    T.near(get(ENG .. "display_EGT", i), 462, 3, "EGT: P&W engine " .. (i + 1) .. " in the cruise, EPR 1.38, TAT -14: 462 °C (FCOM p.830; before about 250)")
end
rt:set(XEGT, 0, 1951)
frames(0.5)
T.near(get(ENG .. "display_EGT", 0), 462, 3, "EGT: X-Plane's EGT spiking to 1951 °C does not reach the P&W's")
rt:set(XEGT, 0, 300)
-- engine 1 shut down in the air: cooling with the 60 s lag toward the
-- windmilling engine's (57 °C at TAT -8, FCOM p.840: 49.5 at TAT -14)
rt:set(BURN, 0, 0)
rt:set(XN2, 0, 25)
frames(60)
local wm = G.windmill(-14)
T.near(get(ENG .. "display_EGT", 0), wm + (462 - wm) * math.exp(-1), 5,
    string.format("EGT: P&W engine 1 shut down in the air, a minute later (toward the windmill's %.1f)", wm))
T.near(get(ENG .. "display_EGT", 1), 462, 3, "EGT: the others running at 462")
rt:set(BURN, 0, 1)
rt:set(XN2, 0, 90)
-- a new flight: the EGT at its target at once (B747_egt_flight_start: 2 s)
for i = 0, 3 do rt:set(ENG .. "display_EGT", i, 0) end
rt:callout("flight_start")
rt:frame(1 / 30)
T.near(get(ENG .. "display_EGT", 0), 462, 3, "EGT: a new flight in the cruise: 462 °C from the first frame")
-- (2026-11-10) the failure window's EGT failures reach the model (engines/
-- fail/egt_high and fail/hot_start, B747.42.xt.egt.lua): EGT OVERTEMP on
-- engine 2 in the cruise adds theta x 3 K/s x the share by the N1 shown
-- (its corrected N1 near the FCOM figure's, the share near 1), about 155 °C
-- in a minute (less the 2 s lag), the others as they were; cleared, back.
-- HOT START on engine 3 lit below the idle's N2 (30 %): its target, 557 °C
-- at TAT -14
frames(3)
rt:set(ENG .. "fail/egt_high", 1, 1)
frames(60)
local egt2 = get(ENG .. "display_EGT", 1)
local th14 = G.theta(-14)
local share2 = G.excess_share("PW", get(ENG .. "display_N1", 1) / math.sqrt(th14))
local want2 = 462 + th14 * G.EGT_HIGH_RATE * (60 - G.TAU_UP) * share2
T.check(share2 > 0.8 and math.abs(egt2 - want2) < 8,
    string.format("EGT OVERTEMP on engine 2, a minute: %.1f °C (about %.1f, the share %.3f at the N1 shown %.1f)",
        egt2, want2, share2, get(ENG .. "display_N1", 1)))
T.near(get(ENG .. "display_EGT", 0), 462, 3, "EGT OVERTEMP on engine 2: engine 1 at 462")
rt:set(ENG .. "fail/egt_high", 1, 0)
frames(150)
T.near(get(ENG .. "display_EGT", 1), 462, 3, "EGT OVERTEMP cleared: engine 2 back at 462 in 150 s")
rt:set(ENG .. "fail/hot_start", 2, 1)
rt:set(XN2, 2, 30)
frames(15)
T.near(get(ENG .. "display_EGT", 2), G.hot_target("PW", -14), 3,
    string.format("HOT START on engine 3 starting (N2 30 %%): its target %.1f °C", G.hot_target("PW", -14)))
rt:set(ENG .. "fail/hot_start", 2, 0)
rt:set(XN2, 2, 90)
frames(20)
T.near(get(ENG .. "display_EGT", 2), 462, 3, "HOT START: engine 3 running again, 462")
-- GE in the same cruise (the CRZ reference: the N1 from the thrust): its
-- own dataref, from the N1 shown
rt:set("laminar/B747/simconfig", '{"PLANE":{"engines":"CF6-80C2B1F"}}')
rt:set("laminar/B747/newsimconfig", 1)
rt:set("laminar/B747/engines/type", 1)
rt:set("laminar/B747/fms/thrlim/code", 30)
frames(30)
local n1 = get(ENG .. "display_N1", 0)
T.check(n1 > 60 and n1 < 110, string.format("EGT: the GE's N1 shown in the cruise %.1f", n1))
-- (2026-11-10) the module's Mach stays the cruise's through the GE's frame
-- (take_off_N1_GE's own Mach was made local; before, it set the module's to
-- 0 every frame and the N1 shown in the air came from the corrected
-- thrust's polynomial at Mach 0. take_off_N1_GE is gone since 2026-11-25,
-- ENG-4)
T.check(ns.mach > 0.8, string.format("GE: the module's Mach after a frame %.3f (the cruise's, not 0)", ns.mach))
T.near(n1, ns.B747_ge_n1_of_thrust(get("sim/cockpit2/engine/indicators/thrust_dry_n", 0)), 0.06,
    string.format("GE: the N1 shown (%.1f) the corrected thrust's polynomial at the cruise's Mach", n1))
T.near(get(ENG .. "display_GE_EGT", 0), G.steady("GE", n1, -14), 2,
    string.format("EGT: the GE's display_GE_EGT the model's at the N1 shown (%.1f)", n1))
-- (2026-11-11 review) the GE's N1 for a thrust from the static pressure and
-- the Mach (as the P&W's EPR), not the captain's altimeter and TAS: those
-- off (a static and a pitot failure: 10,000 ft and 300 kt TAS) leave it.
-- Before, 10,000 ft took the pressure ratio from 0.235 to 0.688
do
    local F = get("sim/cockpit2/engine/indicators/thrust_dry_n", 0)
    local GN = dofile("plugins/xtlua/scripts/B747.42.xt.EEC/B747.42.ge_n1_model.lua")
    local d35 = (1 - 6.87559e-6 * 35000) ^ 5.25588
    local want = GN.n1(F, get("sim/weather/aircraft/barometer_current_pas") / 101325, 0.84, (-49 + 273.15) / 288.15)
    rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 10000)
    rt:set("sim/cockpit2/gauges/indicators/true_airspeed_kts_pilot", 300)
    frames(1)
    T.near(ns.B747_ge_n1_of_thrust(F), want, 0.05,
        string.format("GE: the captain's altimeter and TAS off: the N1 for the thrust %.1f (the static pressure's, δ %.3f, M.84)", want, d35))
    T.near(get(ENG .. "display_N1", 0), n1, 0.3, "GE: the N1 shown as before")
    rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 35000)
    rt:set("sim/cockpit2/gauges/indicators/true_airspeed_kts_pilot", 0.84 * math.sqrt(1.4 * 287 * (-49 + 273.15)) * 1.943844)
    frames(1)
end
-- (2026-11-11 review) the GE's slope for the thrust control near no thrust
-- (an idle descent's X-Plane thrust, about -3 to +0.5 kN): the same from
-- -1 to 2.5 kN (the curve's from 2 to 3 kN), continuous above. Before, it
-- rose to about 1,500 toward -0.5 kN, nil there and 15 below
do
    local THR = "sim/cockpit2/engine/indicators/thrust_dry_n"
    local F0 = get(THR, 0)
    local d = get("sim/weather/aircraft/barometer_current_pas") / 101325
    local s = {}
    for k, f in ipairs({-1, -0.5, -0.49, 0, 0.5, 2.5, 2.6}) do
        rt:set(THR, 0, f * 1000)
        s[k] = ns.B747_eec_plant_slope("GE", 0, d)
    end
    rt:set(THR, 0, F0)
    local flat = s[1] ~= nil and s[7] ~= nil
    for k = 2, 6 do flat = flat and s[k] == s[1] end
    T.check(flat and s[1] > 15 and s[1] < 400 and math.abs(s[7] - s[6]) < 0.1 * s[6],
        string.format("GE: the slope from -1 to 2.5 kN %s, %s, %s, %s, %s, %s; at 2.6 kN %s",
            tostring(s[1]), tostring(s[2]), tostring(s[3]), tostring(s[4]), tostring(s[5]), tostring(s[6]), tostring(s[7])))
end
-- (2026-11-11 review) the GE's idle pin in the air: not under the N1
-- model's at no thrust. FL350: the upstream's the higher (50.5 against
-- 43.9); 5,000 ft at 250 kt (M.413): the model's (about 35.6 against 31.6;
-- before, the upstream's, and the display jumped 4 % as the lever left idle)
do
    local OAT, ALT = "sim/cockpit2/temperature/outside_air_temp_degc", "sim/cockpit2/gauges/indicators/altitude_ft_pilot"
    local BARO, MACH = "sim/weather/aircraft/barometer_current_pas", "sim/flightmodel/misc/machno"
    T.near(ns.B747_ge_idle_pin(0, 35000), ns.engine_idle_control_GE(35000), 1e-9, "GE's idle pin at FL350: the upstream's (the higher)")
    local was = {get(OAT), get(ALT), get(BARO), get(MACH)}
    rt:set(OAT, 5)
    rt:set(ALT, 5000)
    rt:set(BARO, 101325 * (1 - 6.87559e-6 * 5000) ^ 5.25588)
    rt:set(MACH, 0.413)
    frames(1)
    local pin, up = ns.B747_ge_idle_pin(0, 5000), ns.engine_idle_control_GE(5000)
    T.check(pin > up + 3 and math.abs(pin - ns.B747_ge_n1_of_thrust(0)) < 1e-9,
        string.format("GE's idle pin at 5,000 ft and M.413: the model's at no thrust %.1f (the upstream's %.1f)", pin, up))
    rt:set(OAT, was[1])
    rt:set(ALT, was[2])
    rt:set(BARO, was[3])
    rt:set(MACH, was[4])
    frames(20)                     -- the cruise's N1 and EGT settled again
end
-- (2026-11-11 review) an engine short of its target at full throttle raises
-- X-Plane's maximum thrust by 200 N a frame up to 1.3 times the rated
-- (258,000 N; 1.1 before 2026-11-20: short for the P&W hot and high,
-- notes/ATA-70-80.md §26); a shut down one not at all. Before, without a
-- top, and a shut down engine at full throttle raised it for good
do
    local TMAX = "sim/aircraft/engine/acf_tmax"
    T.near(ns.B747_eec_boosted_max(258000, 258000), 258200, 1e-6, "the raise: 200 N a frame")
    T.near(ns.B747_eec_boosted_max(283800, 258000), 284000, 1e-6, "past 1.1 times the rated (283,800 N): FAOR's P&W needed more (2026-11-20)")
    T.near(ns.B747_eec_boosted_max(335300, 258000), 335400, 1e-6, "up to 1.3 times the rated (335,400 N)")
    T.near(ns.B747_eec_boosted_max(335400, 258000), 335400, 1e-6, "not past it")
    T.near(ns.B747_eec_boosted_max(350000, 258000), 350000, 1e-6, "one already above: not lowered here")
    rt:set("sim/flightmodel/engine/ENGN_running", 3, 0)
    rt:set("sim/flightmodel/engine/ENGN_thro_use", 3, 1)
    rt:set(ENG .. "display_N1", 3, 20)
    T.check(not ns.B747_eec_thrust_short(), "engine 4 shut down at full throttle: not short")
    rt:set("sim/flightmodel/engine/ENGN_running", 3, 1)
    frames(1)
end
rt:set(XEGT, 0, 1951)
frames(0.5)
T.near(get(ENG .. "display_GE_EGT", 0), G.steady("GE", get(ENG .. "display_N1", 0), -14), 3, "EGT: X-Plane's EGT spike does not reach the GE's")
rt:set("laminar/B747/fms/thrlim/code", 0)
rt:set(ENG .. "ref_thr_limit_mode", "")
-- RB211: X-Plane's EGT x 785/960 as before (egt_thermal_profile)
rt:set("laminar/B747/simconfig", '{"PLANE":{"engines":"RB211-524G"}}')
rt:set("laminar/B747/newsimconfig", 1)
rt:set("laminar/B747/engines/type", 2)
for i = 0, 3 do
    rt:set(XEGT, i, 600)
    rt:set("sim/flightmodel/engine/ENGN_N1_", i, 90)
end
frames(20)
T.near(get(ENG .. "display_EGT", 0), 600 * 785 / 960, 1, "EGT: the RB211's X-Plane's EGT x 785/960 as before")
-- (2026-11-25, the RB211's rebuild: GAP_ANALYSIS.md §8, notes/ATA-70-80.md
-- §40) the RB211 on the PW4056's scale: the EPR shown its own
-- (B747_rr_model.epr), the EEC's value the P&W's scale's, the command mark,
-- the reference and the max line the EEC's on its scale; N3 (HP) X-Plane's
-- N2 (the user's 「XP内のN2をN3として」), N2 (IP) only shown between the
-- shown N1 and N3 (N1 + 0.55 (N3 - N1), estimate)
do
    local R = ns.B747_rr_model
    local was = {mach = get("sim/flightmodel/misc/machno"), baro = get("sim/weather/aircraft/barometer_current_pas"),
        thr = get("sim/cockpit2/engine/indicators/thrust_dry_n", 0), n2 = get(XN2, 0)}
    rt:set("sim/flightmodel/misc/machno", 0.5)
    rt:set("sim/weather/aircraft/barometer_current_pas", 101325 * 0.6)
    rt:set("sim/cockpit2/engine/indicators/thrust_dry_n", 0, 90000)
    rt:set(XN2, 0, 92)
    frames(3)
    local v = R.variant("RB211-524G")
    T.near(get(ENG .. "display_EPR", 0), R.epr(90, 0.6, 0.5, v), 0.002, "RB211: the EPR shown its own (B747_rr_model.epr) of the thrust")
    T.near(ns.B747_eec_rr_actual(0), R.pw_epr(90, 0.6, 0.5, v), 1e-9, "RB211: the EEC's value the P&W's scale's EPR of the thrust over the multiplier")
    T.check(get(ENG .. "display_EPR", 0) > ns.B747_eec_rr_actual(0) + 0.1,
        string.format("RB211: its EPR shown (%.3f) above the P&W's scale's (%.3f) for the same thrust", get(ENG .. "display_EPR", 0), ns.B747_eec_rr_actual(0)))
    T.near(get(ENG .. "TRA", 0), R.display(ns.B747_eec_command(0), 0.5), 0.002, "RB211: the command mark the EEC's command on its scale")
    T.near(get("sim/cockpit2/engine/actuators/EPR_target_bug", 0), R.display(ns.B747_eec_reference(0), 0.5), 0.002,
        "RB211: the reference (the A/T's target, the CDU's THRUST LIM) on its scale")
    T.near(get(ENG .. "display_EPR_max", 0), math.min(R.display(ns.B747_eec_max(0), 0.5), 1.90), 0.002, "RB211: the max line the EEC's maximum on its scale")
    T.near(get(ENG .. "display_N3", 0), 92, 0.5, "RB211: N3 (HP) is X-Plane's N2")
    -- (2026-11-25, the user's 「RRのN1」: N19-ENG-23) N1 shown on the TCDS's
    -- scale (100 % LP = 3,900 rpm, TCDS_RB211 p.10): the upstream's N1
    -- (3,600 rpm as 100 %) x 3,600 / 3,900; the IP's share on the upstream's
    local n1u = ns.N1_display_RR(0, 90000, 0)
    T.near(get(ENG .. "display_N1", 0), n1u * 3600 / 3900, 0.06,
        string.format("RB211: N1 shown %.1f, the upstream's %.1f on the TCDS's 3,900 rpm", get(ENG .. "display_N1", 0), n1u))
    local n1, n3 = n1u, get(ENG .. "display_N3", 0)
    T.near(get(ENG .. "display_N2", 0), n1 + 0.55 * (n3 - n1), 1.0,
        string.format("RB211: N2 (IP) only shown, between the upstream's N1 (%.1f) and N3 (%.1f)", n1, n3))
    rt:set(XN2, 0, 50)
    frames(2)
    T.near(get(ENG .. "display_N3", 0), 50, 0.5, "RB211: N3 follows X-Plane's N2 within 2 s (before, the N2 shown lagged it about 10 s)")
    -- N3 under N1 (as in a start, where the shown N1 runs ahead of X-Plane's):
    -- the IP still between them (before, the IP formula of the shown N1 alone
    -- showed 45 % with N3 at 21, s429 2026-11-25)
    n1, n3 = ns.N1_display_RR(0, 90000, 0), get(ENG .. "display_N3", 0)
    local n2 = get(ENG .. "display_N2", 0)
    T.check(n3 < n1 and n2 >= n3 - 1 and n2 <= n1 + 1,
        string.format("RB211: N3 (%.1f) under the upstream's N1 (%.1f), N2 (IP) %.0f between them", n3, n1, n2))
    -- the boost's "short" (B747_eec_thrust_short): the RB211's EEC value on
    -- the P&W's scale against its target, not its shown EPR (its own scale,
    -- above the target: it never fell short)
    local run_was = {}
    for i = 0, 3 do
        run_was[i] = get("sim/flightmodel/engine/ENGN_running", i)
        rt:set("sim/flightmodel/engine/ENGN_running", i, i == 0 and 1 or 0)   -- engine 1 alone
    end
    rt:set("sim/cockpit2/engine/indicators/thrust_dry_n", 0, 150000)
    rt:set(USER, 0, 1.0)
    frames(10)
    local tgt = ns.B747_eec_target(0)
    T.check(ns.B747_eec_rr_actual(0) < tgt - 0.005 and get(ENG .. "display_EPR", 0) > tgt
        and get("sim/flightmodel/engine/ENGN_thro_use", 0) >= 0.999 and ns.B747_eec_thrust_short(),
        string.format("RB211 at full throttle short of its target (P&W's scale %.3f, target %.3f, shown %.3f, throttle %.3f): short",
            ns.B747_eec_rr_actual(0), tgt, get(ENG .. "display_EPR", 0), get("sim/flightmodel/engine/ENGN_thro_use", 0)))
    rt:set(USER, 0, 0)
    for i = 0, 3 do rt:set("sim/flightmodel/engine/ENGN_running", i, run_was[i]) end
    rt:set("sim/flightmodel/misc/machno", was.mach)
    rt:set("sim/weather/aircraft/barometer_current_pas", was.baro)
    rt:set("sim/cockpit2/engine/indicators/thrust_dry_n", 0, was.thr)
    rt:set(XN2, 0, was.n2)
    frames(1)
end
-- (2026-11-25, N19-ENG-23) the RB211 in reverse on the ground: over the
-- TCDS's 91 % N1 (TCDS_RB211 p.18, on its 3,900 rpm scale) N1_display_RR
-- lowers X-Plane's maximum thrust and RR() leaves it so while reversing
-- (before, it put it back every frame: the reverse N1 went to 103 %, s433's
-- first run); the reversers stowing, back to the rating
do
    local REV, DEP, TMAX = "sim/cockpit2/annunciators/reverser_on", "sim/flightmodel2/engines/thrust_reverser_deploy_ratio", "sim/aircraft/engine/acf_tmax"
    local was = {ground = get("sim/flightmodel/failures/onground_any"), mach = get("sim/flightmodel/misc/machno"),
        baro = get("sim/weather/aircraft/barometer_current_pas"), rev = get(REV, 0), dep = get(DEP, 0), thr = {},
        alt = get("sim/cockpit2/gauges/indicators/altitude_ft_pilot"), oat = get("sim/cockpit2/temperature/outside_air_temp_degc"),
        tas = get("sim/cockpit2/gauges/indicators/true_airspeed_kts_pilot")}
    -- the simconfig's new-data flag down (in X-Plane it is up for a moment;
    -- up, the RB211's setup puts the maximum thrust back every frame)
    was.newcfg = get("laminar/B747/newsimconfig")
    rt:set("laminar/B747/newsimconfig", 0)
    -- standing at sea level, ISA (the N1's atmosphere: B747.42.xt.EEC.lua's)
    rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", 0)
    rt:set("sim/cockpit2/temperature/outside_air_temp_degc", 15)
    rt:set("sim/cockpit2/gauges/indicators/true_airspeed_kts_pilot", 0)
    was.run = {}
    for e = 0, 3 do
        was.thr[e], was.run[e] = get("sim/cockpit2/engine/indicators/thrust_dry_n", e), get("sim/flightmodel/engine/ENGN_running", e)
        rt:set("sim/flightmodel/engine/ENGN_running", e, 1)
    end
    rt:set("laminar/B747/engines/type", 2)
    rt:set("sim/flightmodel/failures/onground_any", 1)
    rt:set("sim/flightmodel/misc/machno", 0)
    rt:set("sim/weather/aircraft/barometer_current_pas", 101325)
    -- (s433's first run: X-Plane's thrust_dry_n 280 kN at full reverse, the
    -- forward thrust's: the N1 shown 103 %)
    for e = 0, 3 do rt:set("sim/cockpit2/engine/indicators/thrust_dry_n", e, 280000) end
    -- the upstream's start ramp of the N1's thrust (50 N a frame from a
    -- stopped engine's, the earlier checks') first
    frames(60)
    rt:set(REV, 0, 1)
    rt:set(DEP, 0, 1)
    frames(1)
    local tmax0 = ns.engine_max_thrust_n
    T.check(get(ENG .. "display_N1", 0) > 91 and get(TMAX) < tmax0 - 1000,
        string.format("RB211: full reverse at N1 %.1f (over 91 %%): X-Plane's maximum thrust lowered and kept (%.0f under %.0f)",
            get(ENG .. "display_N1", 0), get(TMAX), tmax0))
    rt:set(REV, 0, 0)
    rt:set(DEP, 0, 0.05)
    frames(0.1)
    T.near(get(TMAX), tmax0, 1, "RB211: the reversers stowing: X-Plane's maximum thrust back to the rating")
    rt:set(DEP, 0, was.dep)
    rt:set(REV, 0, was.rev)
    for e = 0, 3 do
        rt:set("sim/cockpit2/engine/indicators/thrust_dry_n", e, was.thr[e])
        rt:set("sim/flightmodel/engine/ENGN_running", e, was.run[e])
    end
    rt:set("sim/weather/aircraft/barometer_current_pas", was.baro)
    rt:set("sim/flightmodel/misc/machno", was.mach)
    rt:set("sim/flightmodel/failures/onground_any", was.ground)
    rt:set("sim/cockpit2/gauges/indicators/altitude_ft_pilot", was.alt)
    rt:set("sim/cockpit2/temperature/outside_air_temp_degc", was.oat)
    rt:set("sim/cockpit2/gauges/indicators/true_airspeed_kts_pilot", was.tas)
    rt:set("laminar/B747/newsimconfig", was.newcfg)
    frames(1)
end
-- (ENG-19) a stopped engine's N2 on the ground held at 0 for every type
-- (B747_eec_hold_stopped_n2, every frame; before inside egt_thermal_profile)
rt:set("sim/flightmodel/failures/onground_any", 1)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 1)
for _, ty in ipairs({0, 1, 2}) do
    rt:set("laminar/B747/engines/type", ty)
    rt:set(BURN, 1, 0)
    rt:set(STARTER, 1, 0)
    rt:set(XN2, 1, 15)
    rt:frame(1 / 30)
    T.equal(get(XN2, 1), 0, "ENG-19: type " .. ty .. ", engine 2 stopped on the ground: N2 held at 0")
    rt:set(STARTER, 1, 1)
    rt:set(XN2, 1, 15)
    rt:frame(1 / 30)
    T.equal(get(XN2, 1), 15, "ENG-19: type " .. ty .. ", the starter turning: N2 left")
    rt:set(STARTER, 1, 0)
end
rt:set("sim/flightmodel/failures/onground_any", 0)
rt:set(XN2, 1, 15)
rt:frame(1 / 30)
T.equal(get(XN2, 1), 15, "ENG-19: in the air it windmills: N2 left")
-- (2026-11-13; finding 2) windmilling with the airspeed: at least 0.06 %
-- a knot (estimate), 25 % the most; burning or the starter turning: left
local WM_IAS = "sim/flightmodel/position/indicated_airspeed"
rt:set(WM_IAS, 250)
rt:set(XN2, 1, 1.3)
rt:frame(1 / 30)
T.near(get(XN2, 1), 15, 1e-6, "in the air at 250 kt, stopped: N2 15 % (before, X-Plane's 1.3 %: s321)")
rt:set(WM_IAS, 160)
rt:set(XN2, 1, 1.3)
rt:frame(1 / 30)
T.near(get(XN2, 1), 9.6, 1e-6, "at 160 kt: 9.6 %")
rt:set(WM_IAS, 500)
rt:set(XN2, 1, 1.3)
rt:frame(1 / 30)
T.near(get(XN2, 1), 25, 1e-6, "at 500 kt: 25 % the most")
rt:set(WM_IAS, 250)
rt:set(XN2, 1, 30)
rt:frame(1 / 30)
T.near(get(XN2, 1), 30, 1e-6, "above the windmilling's: left")
rt:set(BURN, 1, 1)
rt:set(XN2, 1, 1.3)
rt:frame(1 / 30)
T.near(get(XN2, 1), 1.3, 1e-6, "burning: left")
rt:set(BURN, 1, 0)
rt:set(STARTER, 1, 1)
rt:set(XN2, 1, 1.3)
rt:frame(1 / 30)
T.near(get(XN2, 1), 1.3, 1e-6, "the starter turning: left")
rt:set(STARTER, 1, 0)
rt:set(WM_IAS, 0)
rt:set("laminar/B747/engines/type", 0)

T.done()
