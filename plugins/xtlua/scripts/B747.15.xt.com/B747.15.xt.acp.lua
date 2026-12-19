-- The audio control panels in the aircraft (7-1b;
-- docs/overhaul/notes/ATA-23.md §12) on B747.15.acp_model.lua: the panels'
-- commands (transmitter selectors, receivers, volume knobs, the receiver
-- selectors and the filter), their MIC and receiver lights, and X-Plane's
-- audio panels: the Captain's panel the pilot's, the F/O's the copilot's
-- (X-Plane has two; the observer's panel is not heard). Before, all three
-- panels moved together on VHF L and R, the volume knobs and the receiver
-- selectors (COM-02), the VOR audio opened X-Plane's NAV1 and NAV2 (the ILS
-- receivers; the VORs are NAV3 and NAV4: COM-07), the APP selector opened
-- the markers only, and some knobs moved another panel's (COM-14).
-- Handlers by name: the com module registers the commands with them.
dofile("B747.15.acp_model.lua")
local AM = B747_acp_model
local acpState = AM.new()
local NS = getfenv(1)
local btnTarget = {}
-- the com module's button animation targets (a local table there)
function B747_acp_bind(btn) btnTarget = btn end

local XPA = "sim/cockpit2/radios/actuators/"
local XP_NAMES = {"audio_selection_com1", "audio_selection_com2", "audio_volume_com1", "audio_volume_com2",
    "audio_selection_nav1", "audio_selection_nav2", "audio_selection_nav3", "audio_selection_nav4",
    "audio_volume_nav1", "audio_volume_nav2", "audio_volume_nav3", "audio_volume_nav4",
    "audio_selection_adf1", "audio_selection_adf2", "audio_volume_adf1", "audio_volume_adf2",
    "audio_marker_enabled", "audio_volume_mark", "audio_com_selection_man", "audio_selection_com_auto"}
local XP_SIDE = {L = "", R = "_copilot"}
for seat, sfx in pairs(XP_SIDE) do
    for _, n in ipairs(XP_NAMES) do NS["simDR_acp_" .. seat .. "_" .. n] = find_dataref(XPA .. n .. sfx) end
end
simDR_acp_com1_freq = find_dataref(XPA .. "com1_frequency_hz_833")
simDR_acp_com2_freq = find_dataref(XPA .. "com2_frequency_hz_833")
B747DR_acp_vhf_C_active = find_dataref("laminar/B747/comm/vhf_C/active_khz")
-- X-Plane's receivers: the ILS L and R NAV1 and NAV2, the VOR L and R NAV3
-- and NAV4 (notes/ATA-34.md), the ADFs ADF1 and ADF2; no ILS C
local XP_NAV = {ils_L = "nav1", ils_R = "nav2", vor_L = "nav3", vor_R = "nav4", adf_L = "adf1", adf_R = "adf2"}

-- 121.500 on a VHF: heard everywhere, its receiver not off
local function held121()
    return {
        vhf_L = math.abs(simDR_acp_com1_freq - 121500) < 1,
        vhf_R = math.abs(simDR_acp_com2_freq - 121500) < 1,
        vhf_C = math.abs(B747DR_acp_vhf_C_active - 121500) < 1,
    }
end

-- (7-1c) the panels' power: the Captain's audio on the main battery bus,
-- the F/O's on the APU battery bus (FCOM p.819-820): X-Plane's pilot's and
-- copilot's audio panels silent without it
B747DR_acp_bus_bat_main = find_dataref("laminar/B747/electrical/bus/bat_main")
B747DR_acp_bus_bat_apu = find_dataref("laminar/B747/electrical/bus/bat_apu")
local function seat_powered(seat)
    if seat == "L" then return B747DR_acp_bus_bat_main > 0.5 end
    return B747DR_acp_bus_bat_apu > 0.5
end

-- (7-1c) the CALL chime (laminar/B747/comm/call_chime, 1 for a second: the
-- .snd's cockpit chime) as a call comes, not from takeoff thrust to 400 ft
-- RA nor from 800 ft RA to 75 kt (FCOM p.1588, p.1599-1601: the attendant
-- call's; for SELCAL and ACARS the same, ATA31 p.218). Takeoff thrust: any
-- engine in the takeoff thrust range (FCOM p.1593), as the takeoff
-- configuration warning's (laminar/B747/flt_ctrls/takeoff_thrust_range:
-- the N1 indication above the takeoff value, the airplane's thrust lever
-- not closed, the reverser stowed; estimate. 2026-11-23 review NAV-1:
-- before, X-Plane's throttle ratio at 0.6, which the A/T does not move);
-- no chime afterwards for a call that came inhibited (estimate)
B747DR_acp_call_chime = find_dataref("laminar/B747/comm/call_chime")
simDR_acp_time = find_dataref("sim/time/total_running_time_sec")
simDR_acp_ra = find_dataref("sim/cockpit2/gauges/indicators/radio_altimeter_height_ft_pilot")
simDR_acp_ias = find_dataref("sim/cockpit2/gauges/indicators/airspeed_kts_pilot")
simDR_acp_vs = find_dataref("sim/flightmodel/position/vh_ind_fpm")
B747DR_acp_to_thrust_range = find_dataref("laminar/B747/flt_ctrls/takeoff_thrust_range")
B747DR_acp_pseu_gnd = find_dataref("laminar/B747/gear/air_ground/pri_gnd")
-- (WARN-08) RADIO TRANSMIT, advisory slot 328 (the warning scripts' tables):
-- the GE airplane's (FCOM p.775: the 570's; P&W and RR fly the 109, without
-- it: the engine type 0 PW, 1 GE, 2 RR)
B747DR_acp_engine_type = find_dataref("laminar/B747/engines/type")
B747DR_acp_CAS_advisory = find_dataref("laminar/B747/CAS/advisory_status")
local ADV_RADIO_TRANSMIT = 328
local CHIME_S = 1
local chimeT = nil
local function chime_inhibited()
    if B747DR_acp_pseu_gnd > 0.5 then
        if simDR_acp_ias > 75 then return true end
        for i = 0, 3 do if B747DR_acp_to_thrust_range[i] > 0.5 then return true end end
        return false
    end
    if simDR_acp_vs >= 0 then return simDR_acp_ra < 400 end
    return simDR_acp_ra < 800
end
-- a call raised (the sim's entry: commands laminar/B747/comm/call/<channel>)
function B747_acp_call(ch)
    if AM.call(acpState, ch, simDR_acp_time) and not chime_inhibited() then chimeT = simDR_acp_time end
end
for _, ch in ipairs(AM.CALLS) do
    deferred_command("laminar/B747/comm/call/" .. ch, "Raise a " .. ch .. " call (CALL light and chime)", function(phase, duration)
        if phase == 0 then B747_acp_call(ch) end
    end)
end
-- (WARN-20, 2026-12-19; notes/ATA-31-warning.md §25) a VHF or HF
-- transceiver keyed through a powered panel (ATA34_2 p.481: its key event
-- to the FMCs' crew alertness monitor): laminar/B747/fms/crew_action (the
-- FMS's, xtlua_keysystems) changed to 4,000,000 and this module's count
-- (B747.68.xt.fms.lua's update_alertness)
B747DR_acp_crew_action = find_dataref("laminar/B747/fms/crew_action")
local crewKeys = 0
local function crew_key(seat, kind)
    if AM.radio_keyed(acpState, seat, kind) and seat_powered(seat) then
        crewKeys = (crewKeys + 1) % 1000000
        B747DR_acp_crew_action = 4000000 + crewKeys
    end
end
-- a PTT keyed (the com module's PTT handlers): R/T or INT resets a call;
-- (COM-06) the microphone keyed until released
function B747_acp_ptt(seat, kind)
    AM.ptt(acpState, seat, kind)
    if AM.key(acpState, seat, kind, simDR_acp_time) then crew_key(seat, kind) end
end
function B747_acp_ptt_hold(seat, kind)
    AM.key(acpState, seat, kind, simDR_acp_time)
end
function B747_acp_ptt_release(seat)
    AM.unkey(acpState, seat)
end

-- (COM-06) X-Plane's microphone: R/T with VHF L or R keys X-Plane's ATC
-- (sim/operation/contact_atc_ptt) on COM1 or COM2, the pilot's transmit
-- selector the keying seat's while it is keyed (X-Plane has one user); INT,
-- or R/T with FLT, X-Plane's intercom (sim/operation/intercom_ptt). The
-- user's own X-Plane PTT (their hardware on X-Plane's commands) is the
-- Captain's control wheel MIC/INT switch (FCOM p.691): it resets the calls
-- as the panel's R/T and INT (ATA23 p.112), the panel's switch not moved.
-- Before, the PTT switches moved and reset the calls only
simCMD_acp_atc_ptt = find_command("sim/operation/contact_atc_ptt")
simCMD_acp_int_ptt = find_command("sim/operation/intercom_ptt")
local xpAtcSeat, xpInt = nil, false
local ownAtcT, ownIntT = -10, -10
-- X-Plane calls these for our own starts too (a frame or more later): a
-- press within 1 s of ours is ours
local OWN_S = 1
-- (WARN-08) the user's press keys the Captain's wheel switch until released
-- (RADIO TRANSMIT; the module's own presses' hold and release find none)
wrap_command("sim/operation/contact_atc_ptt", function(phase, duration)
    if phase == 0 and xpAtcSeat == nil and simDR_acp_time - ownAtcT > OWN_S then
        AM.ptt(acpState, "L", "rt")
        if AM.wheel_key(acpState, simDR_acp_time) then crew_key("L", "rt") end
    elseif phase == 1 then
        AM.wheel_hold(acpState, simDR_acp_time)
    elseif phase == 2 then
        AM.wheel_unkey(acpState)
    end
end, null_command)
wrap_command("sim/operation/intercom_ptt", function(phase, duration)
    if phase == 0 and not xpInt and simDR_acp_time - ownIntT > OWN_S then AM.ptt(acpState, "L", "int") end
end, null_command)
local function xp_ptt()
    local seat, xmt = AM.xp_transmit(acpState, simDR_acp_time, B747DR_acp_pseu_gnd > 0.5, seat_powered)
    if seat and not xpAtcSeat then
        simCMD_acp_atc_ptt:start()
        ownAtcT = simDR_acp_time
    elseif xpAtcSeat and not seat then
        simCMD_acp_atc_ptt:stop()
    end
    xpAtcSeat = seat
    local int = AM.xp_intercom(acpState, seat_powered) ~= nil
    if int and not xpInt then
        simCMD_acp_int_ptt:start()
        ownIntT = simDR_acp_time
    elseif xpInt and not int then
        simCMD_acp_int_ptt:stop()
    end
    xpInt = int
    return xmt
end
-- the aircraft unloaded: X-Plane's microphone keys let go
function B747_acp_unload()
    if xpAtcSeat then simCMD_acp_atc_ptt:stop() end
    if xpInt then simCMD_acp_int_ptt:stop() end
    xpAtcSeat, xpInt = nil, false
    AM.wheel_unkey(acpState)
end

-- (N19-COM-01) the freighter's call panel (FCOM p.697-698, p.720; COMM
-- p.7, p.8, p.12): calls from the stations (the sim's entry: commands
-- laminar/B747/call_pnl/<station>/call_in; the sim has no ground crew nor
-- cargo handler to call), the GND switch's horn (laminar/B747/call_pnl/
-- grnd/horn, 1 while it sounds: no sound wired), the panel on the APU
-- battery bus (its circuit breakers C91065 and C91094: COMM p.7, p.8; a
-- call without it is lost: estimate). A passenger airplane: the ground
-- call's FLT CALL only (FCOM p.719), not through this panel
B747DR_acp_freighter = find_dataref("laminar/B747/freighter")
B747DR_acp_gnd_horn = find_dataref("laminar/B747/call_pnl/grnd/horn")
local function freighter() return B747DR_acp_freighter > 0.5 end
local function panel_powered() return B747DR_acp_bus_bat_apu > 0.5 end
function B747_acp_station_call(st)
    if freighter() and not panel_powered() then return end
    if AM.station_call(acpState, st, simDR_acp_time, freighter()) and not chime_inhibited() then chimeT = simDR_acp_time end
end
for _, st in ipairs(AM.STATIONS) do
    deferred_command("laminar/B747/call_pnl/" .. st .. "/call_in", "Call the flight deck from " .. st .. " (call panel light, FLT CALL, chime)", function(phase, duration)
        if phase == 0 then B747_acp_station_call(st) end
    end)
end
-- the GND switch (the 3D panel has none to click: the command)
deferred_command("laminar/B747/call_pnl/grnd/call_switch", "Call panel GND switch: 3 s horn in the nose wheel well", function(phase, duration)
    if phase == 0 and panel_powered() then AM.gnd_push(acpState, simDR_acp_time) end
end)
local PANEL_KEY = {}
for _, st in ipairs(AM.PANEL) do PANEL_KEY[st] = "B747DR_call_pnl_" .. st .. "_call_status" end

-- the volume knobs' animation (30 to 330, as before) as X-Plane's ratio
local VOL_MIN, VOL_MAX = 30, 330
local function ratio(v) return math.max(0, math.min(1, (v - VOL_MIN) / (VOL_MAX - VOL_MIN))) end

-- the handlers
local BTN_BASE = {L = 0, C = 10, R = 20}
for _, seat in ipairs(AM.SEATS) do
    local pre = "B747_ap_" .. seat .. "_"
    local dr = "B747DR_ap_" .. seat .. "_"
    for i, ch in ipairs(AM.XMT) do
        local b = BTN_BASE[seat] + i - 1
        NS[pre .. ch .. "_xmt_sel_switch_CMDhandler"] = function(phase, duration)
            if phase == 0 then
                btnTarget[b] = 1
                AM.xmt(acpState, seat, ch)
            elseif phase == 2 then
                btnTarget[b] = 0
            end
        end
    end
    for _, ch in ipairs(AM.RCV) do
        NS[pre .. ch .. "_audio_sel_switch_CMDhandler"] = function(phase, duration)
            if phase == 0 then AM.rcv(acpState, seat, ch, held121()[ch]) end
        end
        local key = dr .. ch .. "_audio_vol"
        local function vol(d)
            return function(phase, duration)
                if phase == 0 or (phase == 1 and duration > 0.5) then
                    NS[key] = math.max(VOL_MIN, math.min(VOL_MAX, NS[key] + d))
                end
            end
        end
        NS[pre .. ch .. "_audio_vol_up_CMDhandler"] = vol(1)
        NS[pre .. ch .. "_audio_vol_dn_CMDhandler"] = vol(-1)
    end
    for _, sel in ipairs({{"vor_adf_rcvr", 3}, {"nav_filter", 2}, {"app_rcvr", 3}}) do
        local key = dr .. sel[1] .. "_sel_dial_pos"
        NS[pre .. sel[1] .. "_sel_dial_up_CMDhandler"] = function(phase, duration)
            if phase == 0 then NS[key] = math.min(NS[key] + 1, sel[2]) end
        end
        NS[pre .. sel[1] .. "_sel_dial_dn_CMDhandler"] = function(phase, duration)
            if phase == 0 then NS[key] = math.max(NS[key] - 1, 0) end
        end
    end
end

-- a new flight: no receiver by hand (ATA23 p.30: no transmitter at
-- power-up; the flight starts with the Captain's VHF L, as before)
function B747_acp_reset()
    acpState = AM.new()
    AM.xmt(acpState, "L", "vhf_L")
end

-- every frame: the lights and X-Plane's audio panels
local function flag(v) return v and 1 or 0 end
local sel = {}
function B747_acp_update()
    local held = held121()
    AM.calls_update(acpState, simDR_acp_time, freighter())
    local pnl = freighter() and panel_powered()
    for st, key in pairs(PANEL_KEY) do NS[key] = flag(pnl and acpState.panel[st]) end
    B747DR_acp_gnd_horn = flag(pnl and B747DR_acp_pseu_gnd > 0.5 and AM.horn(acpState, simDR_acp_time))
    for _, seat in ipairs(AM.SEATS) do
        local p = acpState.seat[seat]
        local dr = "B747DR_ap_" .. seat .. "_"
        for _, ch in ipairs(AM.XMT) do NS[dr .. ch .. "_xmt_status"] = flag(p.xmt == ch) end
        for _, ch in ipairs(AM.RCV) do NS[dr .. ch .. "_audio_status"] = flag(p.man[ch]) end
        for _, ch in ipairs(AM.CALLS) do NS[dr .. ch .. "_call_status"] = flag(acpState.call[ch]) end
    end
    B747DR_acp_call_chime = flag(chimeT and simDR_acp_time - chimeT < CHIME_S)
    local keyXmt = xp_ptt()
    -- (WARN-08) RADIO TRANSMIT (counted on every airplane, shown on the GE)
    local radioTx = AM.radio_transmit(acpState, simDR_acp_time, seat_powered)
    B747DR_acp_CAS_advisory[ADV_RADIO_TRANSMIT] = flag(radioTx and B747DR_acp_engine_type == 1)
    for seat in pairs(XP_SIDE) do
        local x = "simDR_acp_" .. seat .. "_"
        local dr = "B747DR_ap_" .. seat .. "_"
        local on = seat_powered(seat)
        NS[x .. "audio_selection_com_auto"] = 0
        NS[x .. "audio_selection_com1"] = flag(on and AM.hears(acpState, seat, "vhf_L", held.vhf_L))
        NS[x .. "audio_selection_com2"] = flag(on and AM.hears(acpState, seat, "vhf_R", held.vhf_R))
        NS[x .. "audio_volume_com1"] = ratio(NS[dr .. "vhf_L_audio_vol"])
        NS[x .. "audio_volume_com2"] = ratio(NS[dr .. "vhf_R_audio_vol"])
        local xmt = acpState.seat[seat].xmt
        if seat == "L" and keyXmt then xmt = keyXmt end -- (COM-06) the keying seat's
        if xmt == "vhf_L" then NS[x .. "audio_com_selection_man"] = 6
        elseif xmt == "vhf_R" then NS[x .. "audio_com_selection_man"] = 7 end
        sel.vor_adf = NS[dr .. "vor_adf_rcvr_sel_dial_pos"]
        sel.app = NS[dr .. "app_rcvr_sel_dial_pos"]
        sel.filter = NS[dr .. "nav_filter_sel_dial_pos"]
        local na = on and AM.nav_audio(acpState, seat, sel) or {}
        for rcv, xp in pairs(XP_NAV) do
            local ch = na[rcv]
            NS[x .. "audio_selection_" .. xp] = flag(ch)
            if ch then NS[x .. "audio_volume_" .. xp] = ratio(NS[dr .. ch .. "_audio_vol"]) end
        end
        NS[x .. "audio_marker_enabled"] = flag(na.mkr)
        if na.mkr then NS[x .. "audio_volume_mark"] = ratio(NS[dr .. "app_mkr_audio_vol"]) end
    end
end
