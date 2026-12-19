-- 747-400 audio control panels without X-Plane (7-1b;
-- docs/overhaul/notes/ATA-23.md §12): each seat's panel (L the Captain's,
-- C the observer's, R the F/O's) on its own (FCOM p.683-685; ATA23 p.30-31,
-- p.54):
--  - one transmitter selected (VHF L, C, R, FLT, CAB, PA, HF L, R, SAT L,
--    R), its MIC light; selecting it also puts its receiver on. Before, VHF
--    L and R pressed on one panel selected them on all three (COM-02)
--  - each receiver pushed on and off (its volume knob), its light showing
--    a receiver put on by hand (estimate: FCOM p.683, p.685; before, the
--    transmitter's own lit it too: COM-13). Not off while it is the seat's
--    transmitter, or a VHF's active frequency is 121.500 (FCOM p.685)
--  - the VOR/ADF and APP receiver selectors and the navigation filter per
--    seat (before, one panel's turned all three: COM-02)
--  - (7-1c) the CALL lights, on every panel: a call on a channel (SELCAL,
--    ACARS voice, the cabin, the ground crew, SATCOM: the sim gives none,
--    commands raise them) lights its CALL; pushing that transmitter
--    selector resets it, or with it selected (MIC lit) the seat's R/T;
--    FLT's by INT too (ATA23 p.31, p.68, p.112, p.118; FCOM p.684); the
--    ground crew's FLT call out after 30 s (FCOM p.719). PA has no CALL
--  - (N19-COM-01) the freighter's call panel on the aft aisle stand (FCOM
--    p.697-698, p.720; the airplane's schematics COMM p.7, p.8): a call
--    from the nose wheel well (GND), the main deck cargo area (CARGO) or an
--    upper deck crew rest (CREW REST L, R) lights its switch for 60 s, the
--    FLT CALL on every audio panel (out after 60 s on a freighter, 30 s on
--    a passenger airplane: FCOM p.719-720) and the LO chime; the FLT
--    microphone (the FLT transmitter selected, or R/T on it, or INT)
--    resets the FLT CALL and, through the audio management unit's FLT
--    RESET (COMM p.12), the panel's lights (all of them: estimate). The
--    GND switch sounds a 3 s horn in the nose wheel well, on the ground
--    only (the ground safety relay: COMM p.7). A passenger airplane's
--    ground call lights the FLT CALL only (FCOM p.719); its own call panel
--    (FCOM p.695-696) is not in the 3D cockpit, the freighter's lights stay
--    out
--  - (COM-06) each seat's PTT held: R/T keys the boom or oxygen mask
--    microphone on the seat's transmitter, INT on the flight interphone
--    whatever the transmitter (FCOM p.683-684; the control wheel MIC/INT
--    switch the same: FCOM p.689, p.691; ATA23 p.31, p.60). X-Plane has
--    two transmitters (COM1 VHF L, COM2 VHF R) and an intercom: the glue
--    keys them. Stuck microphone protection (FCOM p.715): on the ground a
--    VHF transmitting longer than 35 s is disabled until its microphone
--    switch is released (its warning beep: no sound here)
-- Pure: the glue gives the 121.5 VHF and maps the seats to X-Plane's
-- audio panels (the Captain's the pilot's, the F/O's the copilot's).
--   local A = B747_acp_model                     -- in XTLua, after dofile
--   local A = dofile(".../B747.15.acp_model.lua") -- in the tests
local M = setmetatable({}, {})
B747_acp_model = M

M.SEATS = {"L", "C", "R"}
M.XMT = {"vhf_L", "vhf_C", "vhf_R", "flt", "cab", "pa", "hf_L", "hf_R", "sat_L", "sat_R"}
M.RCV = {"vhf_L", "vhf_C", "vhf_R", "flt", "cab", "pa", "hf_L", "hf_R", "sat_L", "sat_R", "spkr", "vor_adf", "app_mkr"}
-- the selectors' positions (the datarefs' values)
M.VOR_ADF = {[0] = "vor_L", "vor_R", "adf_L", "adf_R"}
M.APP = {[0] = "ils_L", "ils_C", "ils_R", "mkr"}
M.FILTER = {[0] = "V", "B", "R"} -- voice, both, range (the identifier)
M.CALLS = {"vhf_L", "vhf_C", "vhf_R", "flt", "cab", "hf_L", "hf_R", "sat_L", "sat_R"}
M.FLT_CALL_S = 30       -- passenger (FCOM p.719)
M.FLT_CALL_FRT_S = 60   -- freighter (FCOM p.720)
-- (N19-COM-01) the call panel's lights (laminar/B747/call_pnl/<name>/
-- call_status), their 60 s (COMM p.8 note 1; FCOM p.720), the GND horn's
-- 3 s (FCOM p.698; COMM p.7)
M.PANEL = {"ud", "crw_rst_L", "crw_rst_R", "cargo", "grnd"}
M.STATIONS = {"crw_rst_L", "crw_rst_R", "cargo", "grnd"}
M.PANEL_S = 60
M.HORN_S = 3

function M.new()
    local s = {seat = {}}
    for _, seat in ipairs(M.SEATS) do s.seat[seat] = {xmt = nil, man = {}} end
    s.call = {}
    s.panel = {}
    s.key = {}
    return s
end

-- (N19-COM-01) the FLT CALL reset by the FLT microphone: the panel's lights
-- with it (the AMU's FLT RESET to the call panel's CALL LT RESET IN: COMM
-- p.12)
local function flt_reset(s)
    s.call.flt = nil
    s.panel = {}
end

-- a transmitter selector pushed (its call reset, unless already selected)
function M.xmt(s, seat, ch)
    local p = s.seat[seat]
    if p.xmt ~= ch then
        s.call[ch] = nil
        if ch == "flt" then flt_reset(s) end
    end
    p.xmt = ch
end

-- (7-1c) a call on a channel at time now: true when it is new
function M.call(s, ch, now)
    if s.call[ch] then return false end
    s.call[ch] = now
    return true
end

-- (7-1c) a PTT keyed: R/T ("rt") resets the call of the seat's
-- transmitter, INT ("int") FLT's
function M.ptt(s, seat, kind)
    if kind == "rt" then
        local x = s.seat[seat].xmt
        if x then s.call[x] = nil end
        if x == "flt" then flt_reset(s) end
    elseif kind == "int" then
        flt_reset(s)
    end
end

-- (COM-06) a seat's PTT held from now (kind "rt" or "int"; held again, it
-- keeps its start) and released. (WARN-08) x and xt: the transmitter it
-- keys and since when (M.radio_transmit). (WARN-20) true for a new key
M.STUCK_MIC_S = 35
function M.key(s, seat, kind, now)
    local k = s.key[seat]
    if k and k.kind == kind then return false end
    s.key[seat] = {kind = kind, t = now, x = s.seat[seat].xmt, xt = now}
    return true
end
function M.unkey(s, seat)
    s.key[seat] = nil
end

-- (COM-06) X-Plane's transmitter at time now: the seat keying R/T first
-- with VHF L or R its transmitter, and that transmitter; nil for none.
-- ground true on the ground: a VHF keyed there longer than STUCK_MIC_S
-- stays off until released (FCOM p.715; counted from the key or the
-- landing, the later: estimate). powered(seat), if given, false for a
-- panel without power
function M.xp_transmit(s, now, ground, powered)
    local best
    for _, seat in ipairs(M.SEATS) do
        local k, x = s.key[seat], s.seat[seat].xmt
        if k and k.kind == "rt" and (x == "vhf_L" or x == "vhf_C" or x == "vhf_R") then
            if ground then
                k.gt = k.gt or now
                if now - k.gt > M.STUCK_MIC_S then k.stuck = true end
            else
                k.gt = nil
            end
            if x ~= "vhf_C" and not k.stuck and (powered == nil or powered(seat))
                and (best == nil or k.t < s.key[best].t) then
                best = seat
            end
        end
    end
    if best then return best, s.seat[best].xmt end
    return nil
end

-- (COM-06) the flight interphone keyed: the first seat with INT held, or
-- R/T with FLT its transmitter; nil for none
function M.xp_intercom(s, powered)
    for _, seat in ipairs(M.SEATS) do
        local k = s.key[seat]
        if k and (k.kind == "int" or s.seat[seat].xmt == "flt")
            and (powered == nil or powered(seat)) then
            return seat
        end
    end
    return nil
end

-- (WARN-08) the Captain's control wheel MIC switch (FCOM p.689, p.691: the
-- user's own X-Plane PTT, COM-06) keyed from now, still held at now, and
-- released; held without a release past WHEEL_HOLD_S, it is let go (a
-- command without its release). (WARN-20) wheel_key true for a new key
M.WHEEL_HOLD_S = 0.5
function M.wheel_key(s, now)
    local new = s.wheel == nil
    if new then s.wheel = {t = now, x = s.seat.L.xmt, xt = now} end
    s.wheel.seen = now
    return new
end
function M.wheel_hold(s, now)
    if s.wheel then s.wheel.seen = now end
end
function M.wheel_unkey(s)
    s.wheel = nil
end

-- (WARN-08, 2026-12-19, notes/ATA-23.md §17) RADIO TRANSMIT (FCOM p.775
-- (5.40.1), the 570's advisory): a VHF or HF radio keyed 30 s or longer.
-- Keyed: a seat's R/T held with a VHF (L, C, R) or HF (L, R) its
-- transmitter, or the Captain's control wheel switch with the Captain's;
-- counted from when that switch keyed that transmitter (another selected
-- while held starts its count again: estimate). Kept while keyed after the
-- stuck microphone protection too (FCOM p.715: the VHF disabled, its
-- microphone switch still keyed: estimate). powered(seat), if given, false
-- for a panel without power (nothing keyed through it)
M.RADIO_TX_S = 30
local RADIO = {vhf_L = true, vhf_C = true, vhf_R = true, hf_L = true, hf_R = true}
local function keyed_long(k, x, now)
    if k.x ~= x then k.x, k.xt = x, now end
    return RADIO[x] ~= nil and now - k.xt >= M.RADIO_TX_S
end
-- (WARN-20, 2026-12-19; notes/ATA-31-warning.md §25) a key of kind
-- ("rt", "int") at a seat keys a VHF or HF transceiver: its key event goes
-- to the FMCs' crew alertness monitor (ATA34_2 p.481; FCOM p.1559: the
-- VHF/HF push-to-talk switches); R/T with VHF L, C, R or HF L, R its
-- transmitter
function M.radio_keyed(s, seat, kind)
    return kind == "rt" and RADIO[s.seat[seat].xmt] ~= nil
end
function M.radio_transmit(s, now, powered)
    local on = false
    for _, seat in ipairs(M.SEATS) do
        local k = s.key[seat]
        if k and k.kind == "rt" and keyed_long(k, s.seat[seat].xmt, now)
            and (powered == nil or powered(seat)) then
            on = true
        end
    end
    local w = s.wheel
    if w and now - w.seen > M.WHEEL_HOLD_S then
        s.wheel, w = nil, nil
    end
    if w and keyed_long(w, s.seat.L.xmt, now) and (powered == nil or powered("L")) then
        on = true
    end
    return on
end

-- (N19-COM-01) a call from a station to the flight deck (grnd, cargo,
-- crw_rst_L, crw_rst_R) at time now; freighter true on a freighter. True
-- when the LO chime sounds: on a freighter every call (the call panel's
-- annunciation output to the chime card, from each call input: COMM p.7,
-- p.8; a repeated call chimes again and starts the lights' times again:
-- estimate), on a passenger airplane a new ground call's FLT CALL
function M.station_call(s, st, now, freighter)
    if not freighter then
        if st ~= "grnd" then return false end
        return M.call(s, "flt", now)
    end
    s.panel[st] = now
    s.call.flt = now
    return true
end

-- (N19-COM-01) the GND switch pushed: the horn's 3 s from now
function M.gnd_push(s, now)
    s.horn = now
end

-- (N19-COM-01) the horn sounding (the glue adds the ground safety relay)
function M.horn(s, now)
    return s.horn ~= nil and now - s.horn < M.HORN_S
end

-- (7-1c) the calls with time: FLT's out after FLT_CALL_S (FLT_CALL_FRT_S on
-- a freighter), (N19-COM-01) the call panel's lights after PANEL_S
function M.calls_update(s, now, freighter)
    local flt_s = freighter and M.FLT_CALL_FRT_S or M.FLT_CALL_S
    if s.call.flt and now - s.call.flt >= flt_s then s.call.flt = nil end
    for st, t in pairs(s.panel) do
        if now - t >= M.PANEL_S then s.panel[st] = nil end
    end
end

-- a receiver pushed: on, or off unless it is the seat's transmitter or held
-- on (a VHF on 121.5)
function M.rcv(s, seat, ch, held)
    local p = s.seat[seat]
    if not p.man[ch] then
        p.man[ch] = true
    elseif p.xmt ~= ch and not held then
        p.man[ch] = false
    end
end

-- what a seat hears of a channel: by hand, its transmitter, or 121.5
function M.hears(s, seat, ch, held)
    local p = s.seat[seat]
    return (p.man[ch] or p.xmt == ch or held) and true or false
end

-- a seat's navigation audio (X-Plane's receivers: the glue's names):
-- returns {receiver = volume knob's channel} for the receivers heard. The
-- VOR/ADF receiver gives the selected VOR or ADF, the APP receiver the
-- selected ILS or the markers; the filter V (voice) takes the identifiers
-- out (X-Plane's navigation audio is the identifier: estimate), the
-- markers not filtered (ATA23 p.28, p.71-72)
function M.nav_audio(s, seat, sel)
    local out = {}
    local idents = M.FILTER[sel.filter] ~= "V"
    if M.hears(s, seat, "vor_adf") and idents then
        out[M.VOR_ADF[sel.vor_adf]] = "vor_adf"
    end
    if M.hears(s, seat, "app_mkr") then
        local a = M.APP[sel.app]
        if a == "mkr" or idents then out[a] = "app_mkr" end
    end
    return out
end

return M
