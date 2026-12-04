-- Run from the repository root with LuaJIT: luajit tests/autopilot/afds_fail_test.lua
-- (N19-FAIL-01, 2026-12-04) The failure window's chapter 22 AUTO FLIGHT
-- (plugins/b747_fms_bridge/failures.txt): FCC L, C, R and FCC SERVO L, C, R
-- (laminar/B747/autopilot/fail/fcc, servo) make their channel invalid
-- (B747.70.afds_model.lua): no engage, an engaged one drops out (AUTOPILOT
-- DISC with the last: ATA22 p.382), one of them NO LAND 3 and two NO
-- AUTOLAND (ATA22 p.384), the F/Ds go on (MMEL p.58 (22-10-1): the FCC SERVO
-- circuit breaker open, the A/P only). The TO/GA SWITCHES (BOTH) failure
-- (fail/toga_switches): the engines module counts no push, so no G/A and
-- no EGT amber inhibit (MMEL p.62 (22-31-3); FCOM p.872). The model first,
-- then the autopilot module and the engines module as XTLua runs them
-- (tests/lib/xtlua.lua), then the repair.
local T = dofile("tests/lib/check.lua")("afds_fail")
local xtlua = dofile("tests/lib/xtlua.lua")
local A = dofile("plugins/xtlua_keysystems/scripts/B747.70.xt.autopilot/B747.70.afds_model.lua")

-- the model
local HYD = {3000, 3000, 3000}
local function minp(o)
    o = o or {}
    return {fd = {L = o.fdL or false, R = false}, hyd = HYD, bank = 0, engine = 0, ground = false,
        ra = 9000, hdg = 100, dt = 0.1, vs = 0, alt = 10000, ias = 250, mcp_ias = 250,
        fcc_fail = o.fcc_fail, servo_fail = o.servo_fail}
end
local s = A.new()
T.equal(A.refused(s, "L", minp()), nil, "nothing failed: CMD L not refused")
T.equal(A.refused(s, "L", minp({fcc_fail = {L = true}})), "FCC", "FCC L failed: CMD L refused (FCC)")
T.equal(A.refused(s, "C", minp({fcc_fail = {L = true}})), nil, "FCC L failed: CMD C not refused")
T.equal(A.refused(s, "R", minp({servo_fail = {R = true}})), "servo", "FCC SERVO R: CMD R refused (servo)")
T.check(not A.valid("C", minp({fcc_fail = {C = true}})) and A.valid("L", minp({fcc_fail = {C = true}})),
    "FCC C failed: C invalid, L valid")
A.cmd(s, "L", minp())
T.equal(A.engaged(s), 1, "CMD L engaged")
A.update(s, minp({fcc_fail = {L = true}}))
T.check(A.engaged(s) == 0 and s.disc, "FCC L fails engaged: disengaged, AUTOPILOT DISC (ATA22 p.382)")
-- three engaged (multi-channel): one FCC failed drops its channel only
s = A.new()
s.L, s.C, s.R = true, true, true
A.update(s, minp({fcc_fail = {C = true}}))
T.check(s.L and not s.C and s.R and not s.disc, "three engaged, FCC C fails: C drops, no AUTOPILOT DISC")
s = A.new()
s.L, s.C, s.R = true, true, true
A.update(s, minp({servo_fail = {R = true}}))
T.check(s.L and s.C and not s.R, "three engaged, FCC SERVO R: R drops")
-- the capability (ATA22 p.384): the channels valid counted by the glue
T.equal(A.capability({channels = 2, power = 3}), 2, "one FCC or servo failed: NO LAND 3")
T.equal(A.capability({channels = 1, power = 3}), 1, "two: NO AUTOLAND")

-- the autopilot module (as tests/autopilot/afds_glue_test.lua sets it up)
local AP = "plugins/xtlua_keysystems/scripts/B747.70.xt.autopilot/B747.70.xt.autopilot.lua"
local CMD = "laminar/B747/autopilot/button_switch/"
local SERVOS, DISC = "laminar/B747/autopilot/servos_on", "laminar/B747/CAS/warning_status"
local FD = "laminar/B747/toggle_switch/position"
local ADVISORY = "laminar/B747/CAS/advisory_status"
local FCC, SERVO = "laminar/B747/autopilot/fail/fcc", "laminar/B747/autopilot/fail/servo"

local rt = xtlua.new()
rt:load(AP)
rt:set("laminar/B747/simconfig", '{"PLANE":{"engines":"PW4056"}}')
rt:set("laminar/B747/newsimconfig", 1)
rt:set("xtlua/fms", "[]")
rt:set("sim/time/total_running_time_sec", 10)
rt:set("sim/flightmodel/failures/onground_any", 0)
rt:set("laminar/B747/gear/air_ground/pri_gnd", 0)
rt:set("sim/cockpit2/gauges/indicators/radio_altimeter_height_ft_pilot", 9000)
for i = 1, 3 do rt:set("laminar/B747/hydraulics/pressure_" .. i, 3000) end
for i = 0, 3 do
    rt:set("laminar/B747/electrical/bus/ac", i, 1)
    rt:set("laminar/B747/electrical/bus/dc", i, 1)
end
rt:set("laminar/B747/electrical/bus/bat_main", 1)
rt:set("laminar/B747/electrical/bus/xfr_fo", 1)
for i = 0, 2 do
    rt:set("laminar/B747/irs/att_valid", i, 1)
    rt:set("laminar/B747/airdata/valid", i, 1)
    rt:set("laminar/B747/irs/hdg_valid", i, 1)
    rt:set("laminar/B747/irs/nav_valid", i, 1)
    rt:set("laminar/B747/ra/valid", i, 1)
end
rt:set("laminar/B747/flt_ctrls/stab_trim/autotrim_valid", 0, 1)
rt:set("laminar/B747/flt_ctrls/stab_trim/autotrim_valid", 1, 1)
rt:set("laminar/B747/flt_ctrls/stab_trim/srm_valid", 0, 1)
rt:set("laminar/B747/flt_ctrls/stab_trim/srm_valid", 1, 1)
rt:set("laminar/B747/fms/fmc_ok", 0, 1)
rt:set("laminar/B747/fms/fmc_ok", 1, 1)
rt:set("sim/flightmodel/position/local_vy", 0)
rt:callout("flight_start")
local function frames(n) for _ = 1, n or 3 do rt:frame(1 / 30) end end
frames(30)
local function status(ch) return rt:get("laminar/B747/autopilot/cmd_" .. ch .. "_mode/status") end

T.equal(rt:get(ADVISORY, 248) + rt:get(ADVISORY, 246), 0, "nothing failed: no NO LAND 3 or NO AUTOLAND")
-- the F/D L ON (its modes: V/S and HDG HOLD in the air)
rt:set(FD, 23, 1)
frames()
T.equal(rt:get("laminar/B747/autopilot/fd/roll_bar"), 1, "F/D L ON: its roll bar")
rt:command(CMD .. "cmd_L")
frames()
T.equal(status("L"), 1, "CMD L engaged")

-- FCC L failed: L drops, AUTOPILOT DISC, NO LAND 3 (advisory: no LAND 3
-- or 2 shown), the F/D's modes go on
rt:set(FCC, 0, 1)
frames()
T.check(status("L") == 0 and rt:get(SERVOS) == 0, "FCC L failed: CMD L disengaged")
T.equal(rt:get(DISC, 0), 1, "AUTOPILOT DISC (ATA22 p.382: the A/P disengaged)")
T.equal(rt:get(ADVISORY, 248), 1, ">NO LAND 3, the advisory [248] (ATA22 p.384: one FCC failure)")
T.equal(rt:get(ADVISORY, 246), 0, "not NO AUTOLAND")
T.equal(rt:get("laminar/B747/autopilot/fd/roll_bar"), 1, "the F/D's roll bar stays")
rt:command(CMD .. "yoke_disengage_capt")
frames()
T.equal(rt:get(DISC, 0), 0, "the wheel switch resets AUTOPILOT DISC")
rt:command(CMD .. "cmd_L")
frames()
T.equal(status("L"), 0, "CMD L pushed with FCC L failed: not engaged")
rt:command(CMD .. "cmd_C")
frames()
T.equal(status("C"), 1, "CMD C engages")

-- FCC SERVO R too: two of the kind, NO AUTOLAND; CMD R refused
rt:set(SERVO, 2, 1)
frames()
T.check(rt:get(ADVISORY, 246) == 1 and rt:get(ADVISORY, 248) == 0, "FCC L and FCC SERVO R: >NO AUTOLAND [246] (ATA22 p.384)")
T.equal(status("C"), 1, "C stays engaged")
rt:command(CMD .. "cmd_R")
frames()
T.equal(status("R"), 0, "CMD R with its servos failed: not engaged")

-- FCC SERVO C with C engaged: the last channel drops, AUTOPILOT DISC
rt:set(SERVO, 1, 1)
frames()
T.check(status("C") == 0 and rt:get(DISC, 0) == 1, "FCC SERVO C with C engaged: disengaged, AUTOPILOT DISC")
T.equal(rt:get("laminar/B747/autopilot/fd/roll_bar"), 1, "the F/D still (MMEL p.58: the F/D stays)")

-- repaired: no NO LAND 3 or NO AUTOLAND, CMD L engages
rt:command(CMD .. "yoke_disengage_capt")
for i = 0, 2 do rt:set(FCC, i, 0); rt:set(SERVO, i, 0) end
frames()
T.equal(rt:get(ADVISORY, 248) + rt:get(ADVISORY, 246), 0, "all repaired: no NO LAND 3 or NO AUTOLAND")
rt:command(CMD .. "cmd_L")
frames()
T.equal(status("L"), 1, "repaired: CMD L engages")

-- the TO/GA switches: the engines module's command (as
-- tests/engines/engine_display_module_test.lua: P&W running, EGT 640 in the
-- amber band, white after a TO/GA push: FCOM p.872)
-- (2026-12-04, X-Plane s485) the failure is xtlua_keysystems' dataref: read
-- as XTLua reads another plugin's (a read gives the value fetched at the
-- previous read). Read in the command alone, the first push went through
local en = xtlua.new({lagged = {"laminar/B747/autopilot/fail/toga_switches"}})
en:load("plugins/xtlua/scripts/B747.40.xt.engines/B747.40.xt.engines.lua")
en:set("laminar/B747/simconfig", '{"PLANE":{"engines":"PW4056"}}')
en:set("laminar/B747/newsimconfig", 1)
en:set("laminar/B747/engines/type", 0)
en:callout("flight_start")
local function eframes(n) for _ = 1, n or 30 do en:frame(1 / 30) end end
for i = 0, 3 do
    en:set("laminar/B747/fuel/fuel_control/toggle_sw_pos", i, 1)
    en:set("sim/flightmodel/engine/ENGN_running", i, 1)
    en:set("laminar/B747/engines/display_EGT", i, 640)
end
eframes()
local PUSHES, AMBER = "laminar/B747/autopilot/toga_pushes", "laminar/B747/engines/EGT/amber_on"
local TOGA_FAIL = "laminar/B747/autopilot/fail/toga_switches"
T.equal(en:get(AMBER, 0), 1, "EGT 640: amber")
en:set(TOGA_FAIL, 1)
eframes(3)
local n0 = en:get(PUSHES)
en:command("sim/engines/TOGA_power")
en:command("sim/autopilot/take_off_go_around")
eframes()
T.equal(en:get(PUSHES), n0, "TO/GA SWITCHES (BOTH) failed: no push counted (no G/A, no A/T TO/GA: MMEL p.62)")
T.equal(en:get(AMBER, 0), 1, "nor the EGT's amber inhibit: still amber")
en:set(TOGA_FAIL, 0)
eframes(3)
en:command("sim/engines/TOGA_power")
eframes()
T.equal(en:get(PUSHES), n0 + 1, "repaired: the push counted")
T.equal(en:get(AMBER, 0), 0, "and the EGT's amber inhibit (FCOM p.872): white")

T.done()
