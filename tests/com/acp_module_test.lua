-- Run from the repository root with LuaJIT: luajit tests/com/acp_module_test.lua
-- The audio control panels in the communications module as XTLua runs it
-- (B747.15.xt.acp.lua on the panel model; notes/ATA-23.md §12): each seat
-- on its own, the receiver lights, 121.5, X-Plane's pilot's (the
-- Captain's panel) and copilot's (the F/O's) audio panels.
local T = dofile("tests/lib/check.lua")("acp_module")
local xtlua = dofile("tests/lib/xtlua.lua")

local rt = xtlua.new()
rt:load("plugins/xtlua/scripts/B747.15.xt.com/B747.15.xt.com.lua")
rt:set("sim/operation/prefs/startup_running", 1)
rt:set("laminar/B747/electrical/bus/bat_main", 1)
rt:set("laminar/B747/electrical/bus/bat_apu", 1)
for i = 0, 3 do rt:set("laminar/B747/electrical/bus/dc", i, 1) end
rt:set("sim/cockpit2/radios/actuators/com1_frequency_hz_833", 118100)
rt:set("sim/cockpit2/radios/actuators/com2_frequency_hz_833", 128800)
rt:callout("flight_start")
rt:frame(1 / 30)
rt:frame(1 / 30)

local function get(name, i) return rt:get(name, i) end
local function cmd(name) rt:command(name); rt:frame(1 / 30) end
local XA = "sim/cockpit2/radios/actuators/"
local function ap(seat, ch, what) return get("laminar/B747/ap_" .. seat .. "/" .. ch .. "/" .. what) end

-- the start: the Captain's VHF L transmitter (ATA23 p.30: none at power-up;
-- the flight start selects it, as before)
T.equal(ap("L", "vhf_L", "xmt_status"), 1, "start: L's VHF L MIC light")
T.check(ap("C", "vhf_L", "xmt_status") == 0 and ap("R", "vhf_L", "xmt_status") == 0, "start: C's and R's not selected (before, linked: COM-02)")
T.equal(get(XA .. "audio_selection_com1"), 1, "pilot: COM1 heard (the transmitter's receiver)")
T.equal(get(XA .. "audio_com_selection_man"), 6, "pilot: transmits on COM1")
T.equal(ap("L", "vhf_L", "audio_status"), 0, "L's VHF L receiver light out: on by the transmitter, not by hand (COM-13)")
T.equal(get(XA .. "audio_selection_com_auto"), 0, "pilot: X-Plane's automatic listening off")

-- each seat on its own (COM-02)
cmd("laminar/B747/ap_C/vhf_R/xmt_sel_switch")
T.check(ap("C", "vhf_R", "xmt_status") == 1 and ap("L", "vhf_L", "xmt_status") == 1 and ap("R", "vhf_R", "xmt_status") == 0,
    "C selects VHF R: only C's")
cmd("laminar/B747/ap_R/vhf_R/xmt_sel_switch")
T.equal(get(XA .. "audio_com_selection_man_copilot"), 7, "copilot (the F/O's panel): transmits on COM2")
T.equal(get(XA .. "audio_selection_com2_copilot"), 1, "copilot: COM2 heard")
T.equal(get(XA .. "audio_selection_com2"), 0, "pilot: COM2 not heard")

-- the receivers: on and off by hand, the light; not off while the
-- transmitter (FCOM p.685)
cmd("laminar/B747/ap_L/vhf_R/audio_sel_switch")
T.check(get(XA .. "audio_selection_com2") == 1 and ap("L", "vhf_R", "audio_status") == 1, "L's VHF R receiver on: heard, its light")
cmd("laminar/B747/ap_L/vhf_R/audio_sel_switch")
T.check(get(XA .. "audio_selection_com2") == 0 and ap("L", "vhf_R", "audio_status") == 0, "pushed again: off")
-- (2026-11-12 review SM-4) the SAT R receiver's light, each seat (before,
-- its dataref bound under a misspelt name: never lit)
for _, seat in ipairs({"L", "C", "R"}) do
    cmd("laminar/B747/ap_" .. seat .. "/sat_R/audio_sel_switch")
    T.equal(ap(seat, "sat_R", "audio_status"), 1, seat .. "'s SAT R receiver on: its light")
    cmd("laminar/B747/ap_" .. seat .. "/sat_R/audio_sel_switch")
    T.equal(ap(seat, "sat_R", "audio_status"), 0, seat .. "'s SAT R receiver off: out")
end
cmd("laminar/B747/ap_L/vhf_L/audio_sel_switch")
cmd("laminar/B747/ap_L/vhf_L/audio_sel_switch")
T.check(ap("L", "vhf_L", "audio_status") == 1 and get(XA .. "audio_selection_com1") == 1, "L's VHF L (its transmitter): not off")

-- 121.5 on VHF L: heard at every seat (ATA23 p.26)
T.equal(get(XA .. "audio_selection_com1_copilot"), 0, "copilot: COM1 not heard")
rt:set(XA .. "com1_frequency_hz_833", 121500)
rt:frame(1 / 30)
T.equal(get(XA .. "audio_selection_com1_copilot"), 1, "COM1 on 121.500: heard by the copilot too")
rt:set(XA .. "com1_frequency_hz_833", 118100)
rt:frame(1 / 30)

-- the navigation audio (COM-07): VOR L is X-Plane's NAV3 (before, NAV1:
-- the ILS), the filter V takes the identifier out, MKR not filtered
local L = "laminar/B747/ap_L/"
rt:set(L .. "vor_adf_rcvr/sel_dial_pos", 0)
rt:set(L .. "nav_filter/sel_dial_pos", 1)
rt:set(L .. "app_rcvr/sel_dial_pos", 0)
cmd("laminar/B747/ap_L/vor_adf/audio_sel_switch")
T.check(get(XA .. "audio_selection_nav3") == 1 and get(XA .. "audio_selection_nav1") == 0, "VOR L, filter B: X-Plane's NAV3 (not NAV1)")
cmd("laminar/B747/ap_L/vor_adf_rcvr/sel_dial_up")
cmd("laminar/B747/ap_L/vor_adf_rcvr/sel_dial_up")
cmd("laminar/B747/ap_L/vor_adf_rcvr/sel_dial_up")
T.check(get(XA .. "audio_selection_adf2") == 1 and get(XA .. "audio_selection_nav3") == 0, "ADF R: ADF2")
T.equal(get("laminar/B747/ap_C/vor_adf_rcvr/sel_dial_pos"), 0, "C's selector stays (before, all three turned: COM-02)")
cmd("laminar/B747/ap_L/app_mkr/audio_sel_switch")
T.equal(get(XA .. "audio_selection_nav1"), 1, "APP L: X-Plane's NAV1 (ILS L; before, the markers only)")
cmd("laminar/B747/ap_L/nav_filter/sel_dial_dn")
T.check(get(XA .. "audio_selection_adf2") == 0 and get(XA .. "audio_selection_nav1") == 0, "filter V: no identifiers")
rt:set(L .. "app_rcvr/sel_dial_pos", 3)
rt:frame(1 / 30)
T.equal(get(XA .. "audio_marker_enabled"), 1, "MKR with filter V: the markers (not filtered)")

-- the volume knobs: one seat's (COM-14)
local v0 = get(L .. "vhf_L/audio_vol")
local c0 = get("laminar/B747/ap_C/vhf_L/audio_vol")
cmd("laminar/B747/comm/ap_L/vhf_L_audio/vol_up")
T.equal(get(L .. "vhf_L/audio_vol"), v0 + 1, "L's VHF L volume up")
T.equal(get("laminar/B747/ap_C/vhf_L/audio_vol"), c0, "C's VHF L volume stays (before, linked)")
T.near(get(XA .. "audio_volume_com1"), (v0 + 1 - 30) / 300, 1e-6, "pilot: COM1's volume from L's knob")

-- (7-1c) the CALL lights (ATA23 p.31, p.68; FCOM p.684, p.719): on every
-- panel, the chime; reset by the transmitter selector, or (selected) R/T;
-- FLT by INT, or after 30 s
local C = "laminar/B747/comm/"
rt:set("laminar/B747/gear/air_ground/pri_gnd", 1)
cmd(C .. "call/vhf_C")
T.check(ap("L", "vhf_C", "call_status") == 1 and ap("R", "vhf_C", "call_status") == 1 and ap("C", "vhf_C", "call_status") == 1,
    "a VHF C call: the CALL light on every panel")
T.equal(get(C .. "call_chime"), 1, "the chime")
rt:frame(1.1)
T.equal(get(C .. "call_chime"), 0, "the chime a second")
cmd("laminar/B747/ap_R/vhf_C/xmt_sel_switch")
T.check(ap("L", "vhf_C", "call_status") == 0 and ap("R", "vhf_C", "call_status") == 0, "the F/O selects VHF C: the call reset on every panel")
cmd(C .. "call/vhf_C")
cmd("laminar/B747/ap_R/vhf_C/xmt_sel_switch")
T.equal(ap("L", "vhf_C", "call_status"), 1, "VHF C already selected: its selector does not reset")
cmd("laminar/B747/ap_R/ptt/sel_switch_up")
T.equal(ap("L", "vhf_C", "call_status"), 0, "R/T keyed with VHF C selected: reset")
cmd(C .. "call/flt")
cmd("laminar/B747/ap_L/ptt/sel_switch_dn")
T.equal(ap("L", "flt", "call_status"), 0, "a FLT call: INT resets it")
cmd(C .. "call/flt")
for _ = 1, 31 * 30 do rt:frame(1 / 30) end
T.equal(ap("L", "flt", "call_status"), 0, "a FLT call: out after 30 s (FCOM p.719)")
-- the chime inhibited on the takeoff roll (FCOM p.1588)
rt:set("sim/cockpit2/gauges/indicators/airspeed_kts_pilot", 100)
cmd(C .. "call/cab")
T.check(ap("L", "cab", "call_status") == 1 and get(C .. "call_chime") == 0, "a cabin call at 100 kt on the ground: the light, no chime")
rt:set("sim/cockpit2/gauges/indicators/airspeed_kts_pilot", 0)
-- (2026-11-23 review NAV-1) below 75 kt: any engine in the takeoff thrust
-- range (FCOM p.1593; the takeoff configuration warning's, which the flight
-- controls module writes) inhibits it, X-Plane's throttle ratio (the
-- hardware throttle the A/T does not move) not. Before, the throttle ratio
-- at 0.6
local RANGE, XTHR = "laminar/B747/flt_ctrls/takeoff_thrust_range", "sim/cockpit2/engine/actuators/throttle_ratio"
cmd("laminar/B747/ap_L/cab/xmt_sel_switch")
rt:frame(1.1)
rt:set(XTHR, 0, 0.45)
rt:set(RANGE, 1, 1)
cmd(C .. "call/cab")
T.equal(get(C .. "call_chime"), 0, "engine 2 in the takeoff thrust range at 40 kt, X-Plane's throttle 0.45 (an A/T takeoff): no chime")
cmd("laminar/B747/ap_L/ptt/sel_switch_up")      -- R/T on CAB: the call reset
rt:frame(1.1)
rt:set(RANGE, 1, 0)
rt:set(XTHR, 0, 0.7)
cmd(C .. "call/cab")
T.equal(get(C .. "call_chime"), 1, "no engine in the range, X-Plane's throttle left at 0.7: the chime")
rt:set(XTHR, 0, 0)
rt:frame(1.1)

-- (N19-COM-01) the freighter's call panel (FCOM p.697-698, p.720; COMM p.7,
-- p.8, p.12): a call from the nose wheel well lights GND, the FLT CALL and
-- the chime; both out after 60 s; the FLT microphone resets them; the GND
-- switch's horn 3 s, on the ground only; the panel on the APU battery bus
local P = "laminar/B747/call_pnl/"
rt:set("laminar/B747/freighter", 1)
cmd("laminar/B747/ap_L/vhf_L/xmt_sel_switch")
rt:frame(1.1)
cmd(P .. "grnd/call_in")
T.check(get(P .. "grnd/call_status") == 1 and ap("L", "flt", "call_status") == 1 and ap("R", "flt", "call_status") == 1,
    "freighter, a ground call: GND lit, the FLT CALL on every panel")
T.equal(get(C .. "call_chime"), 1, "the chime")
for _ = 1, 59 * 2 do rt:frame(0.5) end
T.check(get(P .. "grnd/call_status") == 1 and ap("L", "flt", "call_status") == 1, "59 s: still lit (before, the FLT CALL out after 30 s)")
for _ = 1, 4 do rt:frame(0.5) end
T.check(get(P .. "grnd/call_status") == 0 and ap("L", "flt", "call_status") == 0, "61 s: out")
cmd(P .. "cargo/call_in")
cmd(P .. "crw_rst_L/call_in")
T.check(get(P .. "cargo/call_status") == 1 and get(P .. "crw_rst_L/call_status") == 1, "CARGO and CREW REST L lit")
cmd("laminar/B747/ap_L/ptt/sel_switch_dn")
T.check(get(P .. "cargo/call_status") == 0 and get(P .. "crw_rst_L/call_status") == 0 and ap("L", "flt", "call_status") == 0,
    "INT keyed: the FLT CALL and the panel's lights reset (COMM p.12)")
rt:set("laminar/B747/electrical/bus/bat_apu", 0)
cmd(P .. "cargo/call_in")
rt:set("laminar/B747/electrical/bus/bat_apu", 1)
rt:frame(1 / 30)
T.check(get(P .. "cargo/call_status") == 0 and ap("L", "flt", "call_status") == 0, "no APU battery bus: the call lost")
cmd(P .. "grnd/call_switch")
T.equal(get(P .. "grnd/horn"), 1, "the GND switch on the ground: the horn")
rt:frame(3.1)
T.equal(get(P .. "grnd/horn"), 0, "the horn 3 s")
rt:set("laminar/B747/gear/air_ground/pri_gnd", 0)
cmd(P .. "grnd/call_switch")
T.equal(get(P .. "grnd/horn"), 0, "in the air: no horn (the ground safety relay)")
rt:set("laminar/B747/gear/air_ground/pri_gnd", 1)
rt:frame(3.1)
-- a passenger airplane: the ground call's FLT CALL only
rt:set("laminar/B747/freighter", 0)
cmd(P .. "grnd/call_in")
T.check(get(P .. "grnd/call_status") == 0 and ap("L", "flt", "call_status") == 1, "passenger, a ground call: the FLT CALL, no GND light")
cmd("laminar/B747/ap_L/ptt/sel_switch_dn")
rt:frame(1.1)

-- (7-1c) the panels' power: the Captain's audio on the main battery bus
rt:set("laminar/B747/electrical/bus/bat_main", 0)
rt:frame(1 / 30)
T.equal(get(XA .. "audio_selection_com1"), 0, "no main battery bus: the pilot's audio panel silent")
rt:set("laminar/B747/electrical/bus/bat_main", 1)
rt:frame(1 / 30)

-- (7-1c) the memo VHF DATA OFF (FCOM p.776)
local MEMO = "laminar/B747/CAS/memo_status"
T.equal(get(MEMO, 37), 0, "VHF C in data mode: no VHF DATA OFF")
cmd("laminar/B747/rtp_C/freq_txfr/sel_switch")
T.equal(get(MEMO, 37), 1, "VHF C in voice mode: VHF DATA OFF")
cmd("laminar/B747/rtp_C/freq_txfr/sel_switch")
T.equal(get(MEMO, 37), 0, "VHF C back in data mode: gone")
T.done()
