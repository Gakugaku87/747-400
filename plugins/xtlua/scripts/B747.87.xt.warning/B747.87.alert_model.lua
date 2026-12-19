-- 747-400 crew alerting without X-Plane: the EICAS message list (order,
-- pages, CANC/RCL), the master WARNING/CAUTION lights, the aural each
-- warning asks for, and the inhibits of FCOM 15.20 for airplane 109. Logic
-- and sources: docs/overhaul/notes/ATA-31-warning.md §3.1-3.4, §4.1, §4.2,
-- §4.4. The sound files (fmod/747-400_custom.snd, the same as the local
-- 747-400.snd) play out.aural (bell, siren, wailer) and the beeper from
-- out.caution_beep, through the datarefs B747.87.xt.alerts.lua writes.
--
--   local A = B747_alert_model            -- in XTLua, after dofile
--   local A = dofile(".../B747.87.alert_model.lua")   -- in the tests
--   local s = A.new()
--   local inp = A.inputs()                -- fill it every frame
--   local out = A.update(s, inp, dt)

local M = setmetatable({}, {})
B747_alert_model = M

M.LINES = 11
M.RECALL_SHOW_S = 1          -- RECALL stays 1 s after RCL is released, FCOM p.1528
-- The STATUS cue waits from engine start until 30 min after lift-off, and
-- from RA 800 ft until 75 kt on landing (FCOM p.1593, p.1600)
M.STATUS_CUE_AFTER_LIFTOFF_S = 1800
M.STATUS_CUE_LANDING_RA, M.STATUS_CUE_LANDING_IAS = 800, 75

-- Message classes, matched on the name without its caret and engine number
-- ("ENG 1 FAIL" and "ELEC GEN OFF 1" both give their class).
-- Hidden on the ground while that engine's FUEL CONTROL is CUTOFF or its fire
-- switch is out (FCOM p.1586). (2026-11-12 review SF-3) ENG SHUTDOWN is not
-- one of them: it is the table's "For Message", the message that hides
-- these seven (ATA70_80 p.230: CUTOFF or the fire switch pulled shows it,
-- without master CAUTION or aural, and the other engine messages are
-- inhibited); before, it was hidden on the ground
M.PRESTART_HIDDEN = {["ELEC GEN OFF"] = true, ["ENG CONTROL"] = true,
    ["ENG EEC MODE"] = true, ["ENG FAIL"] = true, ["ENG OIL PRESS"] = true, ["HYD PRESS ENG"] = true,
    ["NAI VALVE"] = true}
-- Still shown during an engine start (FCOM p.1587). (2026-11-12 review
-- SF-5) the fuel valve's message is ENG n FUEL VLV (FCOM p.900), its class
-- "ENG FUEL VLV"; before, "ENG FUEL VALVE" matched no message and a fuel
-- valve disagreeing in a start waited for the start's end
M.START_SHOWN = {["BLEED"] = true, ["ENG AUTOSTART"] = true, ["ENG FUEL VLV"] = true,
    ["ENG SHUTDOWN"] = true, ["ENG START VLV"] = true, ["STARTER CUTOUT"] = true}
-- Cautions that do not light master CAUTION (FCOM p.902, p.1552):
M.NO_MASTER_CAUTION = {["ENG SHUTDOWN"] = true}
-- Advisories that sound the beeper, without master CAUTION (FCOM p.619):
M.ADVISORY_BEEPER = {["BLEED HP ENG"] = true, ["BLEED ISLN L"] = true, ["BLEED ISLN R"] = true}
-- Cautions that still light master CAUTION during the landing inhibit
-- (FCOM p.1600-1602):
M.LANDING_SHOWN = {["AUTOPILOT"] = true, ["AUTOTHROT DISC"] = true, ["NO AUTOLAND"] = true,
    ["SPEEDBRAKES EXT"] = true}

-- The aural of each warning (FCOM p.1550-1552, airplane 109 before the SB;
-- notes/ATA-31-warning.md §3.4). The bell and the resettable siren stop on
-- a master reset, the other siren only when the condition goes. CONFIG GEAR
-- caused by a closed thrust lever is resettable, by the flaps it is not
-- (FCOM p.1556): since 2026-11-20 (N19-WARN-02) the flight controls say
-- which (`inp.config_gear_lever`); before, never resettable (estimate). The
-- siren comes back when the flaps become a cause after the reset.
M.BELL = {["FIRE APU"] = true, ["FIRE CARGO AFT"] = true, ["FIRE CARGO FWD"] = true,
    ["FIRE ENG"] = true, ["FIRE WHEEL WELL"] = true}
-- (2026-12-19, WARN-03) the FIRE/OVHT TEST: its detectors' alarms ring the
-- bell through the master monitor cards as a fire does (FCOM p.919: the
-- fire bell rings and master WARNING lights; ATA31 p.173: the bell stops
-- with a master WARNING light pushed and sounds again for a new fire
-- warning). The test runs while a test message shows and a fire light is
-- lit (the detection powered: `inp.fire_lights`); one master reset silences
-- it for the rest of the test (TEST IN PROG becoming FIRE TEST PASS or FAIL
-- is the same test). Before, the .snd rang the bell from the test switch
-- itself, never stopped by the master reset
M.FIRE_TEST = {["TEST IN PROG"] = true, ["FIRE TEST PASS"] = true, ["FIRE TEST FAIL"] = true}
-- (2026-12-19) The 405 and 570 silence OVERSPEED's siren with the master
-- reset too (FCOM p.1552; the 109 before the SB not: p.1551), the GE
-- airplane's (`inp.overspeed_reset`); before, never (the 109's for all).
-- (WARN-20, 2026-12-19) PILOT RESPONSE's too (FCOM p.1552; the 405's and
-- 570's message only: the FMC writes it on the GE airplane)
M.SIREN_RESETTABLE = {["CABIN ALTITUDE"] = true, ["PILOT RESPONSE"] = true}
M.SIREN = {["CONFIG FLAPS"] = true, ["CONFIG GEAR"] = true, ["CONFIG GEAR CTR"] = true,
    ["CONFIG PARK BRK"] = true, ["CONFIG SPOILERS"] = true, ["CONFIG STAB"] = true,
    ["OVERSPEED"] = true}
-- The wailer sounds at least 1 s; the autopilot ends the message (second
-- push of the disconnect switch or re-engaging, FCOM p.1550, p.655). The
-- 570 sounds the siren instead, while the message shows (`inp.ap_siren`:
-- FCOM p.655, p.677, p.1551; 6-3 step 5b).
M.WAILER = {["AUTOPILOT DISC"] = true}
M.WAILER_MIN_S = 1
-- Hidden on the ground until an engine start (FCOM p.47 for NO AUTOLAND;
-- NO LAND 3 the same: estimate. M.classify takes its 3 for an engine's
-- number: its class is NO LAND)
M.PRESTART_HIDDEN_ANY = {["NO AUTOLAND"] = true, ["NO LAND"] = true}
-- (2026-12-04, the engines' request: ENGC) a STARTER CUTOUT that comes on
-- the ground holds every other new caution and advisory for 20 s (the
-- EIU's logic: PW_PPM p.523, ATA70_80 p.558; FCOM gives no word on it).
-- Held as in the engine start (shown when the hold ends); the ones shown
-- already stay (estimate: the sources say "inhibited" only)
M.CUTOUT_HOLD_S = 20

-- the class and engine number (1-4 or nil) of a message name
function M.classify(name)
    local bare = name:gsub("^>", "")
    local engine = tonumber(bare:match("%f[%d]([1-4])%f[%D]"))
    local class = bare:gsub("%s*%f[%d][1-4]%f[%D]", ""):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    return class, engine
end

function M.inputs()
    return {
        -- the alerts whose condition is true now: {name = "...", level =
        -- "warning"|"caution"|"advisory"|"memo"}
        active = {},
        cancel = false, recall = false,          -- CANC and RCL pushed this frame
        mawea = true,                            -- the MAWEA has power (WARN-22)
        recall_held = false,                     -- RCL held down
        master_reset = false,                    -- master WARNING/CAUTION reset pushed
        on_ground = true,                        -- PSEU
        fuel_cutoff = {true, true, true, true},  -- FUEL CONTROL CUTOFF
        fire_switch_out = {false, false, false, false},
        engine_start = false,                    -- an engine start is in progress (START pulled
                                                 -- until idle, abort or 5 min: FCOM p.1587)
        ias = 0, v1 = 0,                         -- kt; v1 0 = not set
        pitch = 0,                               -- deg, for the takeoff inhibit without V1
        radio_alt = 0,                           -- ft
        nose_gear_down = true,                   -- NG compressed (PSEU)
        land_2_3 = false,                        -- LAND 2 or LAND 3 on the PFD
        status_active = {},                      -- the STATUS messages raised now (names)
        status_page_shown = false,               -- the STATUS page on the secondary EICAS
        gpws_warning = false,                    -- PULL UP or WINDSHEAR on the PFDs (the GPWS)
        fire_lights = false,                     -- an engine or APU fire light lit (the fire detection)
        ap_siren = false,                        -- the 570 (GE): >AUTOPILOT DISC sounds the siren
        overspeed_reset = false,                 -- the 570 (GE): the master reset silences OVERSPEED's siren
        config_gear_lever = false,               -- CONFIG GEAR caused by a closed thrust lever only
    }
end

function M.new()
    return {
        t = 0,
        -- name -> {level, since, new, hidden, held (engine start), cancelled,
        -- pending (waits for a takeoff or landing inhibit to end), announced
        -- (lit its master light), silenced (master reset after that)}
        seen = {},
        order = {},           -- caution and advisory names in display order
        page = 1,
        recall_s = 0,
        master_warning = false, master_caution = false,
        gpws_warning = false,
        fire_test = false, fire_test_silenced = false,   -- the FIRE/OVHT TEST's bell (WARN-03)
        wailer_until = 0,
        takeoff_armed = false,   -- slow on the ground since the last flight
        to_caution = false, to_rotated_at = nil,
        to_warning = false, to_warning_at = nil,
        liftoff_at = nil, nose_liftoff_at = nil, was_on_ground = true,
        landing_at = nil,
        -- STATUS: name -> {since, viewed (shown on the STATUS page)}; the cue
        -- windows: since engine start, flown since then, landing
        status_seen = {},
        status_start = false, status_flown = false, status_landing = false,
        status_liftoff_at = nil,  -- the last lift-off since the engine start, kept on the ground
        cutout_until = nil,       -- the STARTER CUTOUT hold's end (M.CUTOUT_HOLD_S)
        out = nil,
    }
end

-- Inhibit windows of this frame. FCOM p.1586-1587, p.1593-1595, p.1600-1602.
local function phases(s, inp)
    local ph = {}
    local all_cutoff = inp.fuel_cutoff[1] and inp.fuel_cutoff[2] and inp.fuel_cutoff[3] and inp.fuel_cutoff[4]
    ph.prestart_caution = inp.on_ground and all_cutoff             -- master CAUTION and beeper
    ph.engine_start = inp.engine_start

    -- the takeoff inhibits arm on a takeoff roll only: the aircraft has been
    -- slow on the ground since it last flew (estimate; the landing roll
    -- passes 80 kt the other way)
    -- (2026-11-12 review SF-1) at 30 kt or less: the PFD's airspeed (the
    -- input) is held at 30 at the least (B747.34.xt.airdata.lua's MIN_IAS),
    -- so "under 30" never came and the takeoff inhibits never armed (FCOM
    -- p.1594-1595: master CAUTION 80 kt to 400 ft, master WARNING V1 to
    -- 400 ft; a caution in the roll beeped at once)
    if inp.on_ground and inp.ias <= 30 then s.takeoff_armed = true end
    if not inp.on_ground then s.takeoff_armed = false end

    -- takeoff, master CAUTION: from 80 kt to RA 400 ft or 20 s after
    -- rotation; after a rejected takeoff above 80 kt, until below 75 kt
    if s.takeoff_armed and inp.ias >= 80 and not s.to_caution then s.to_caution = true end
    if s.to_caution then
        if inp.on_ground and not inp.nose_gear_down and not s.to_rotated_at then s.to_rotated_at = s.t end
        if (inp.on_ground and inp.ias < 75) or (not inp.on_ground and inp.radio_alt > 400)
                or (s.to_rotated_at and s.t - s.to_rotated_at > 20) then
            s.to_caution, s.to_rotated_at = false, nil
        end
    end
    -- takeoff, master WARNING (siren and bell): from V1 (or 5 deg of pitch
    -- without V1) to RA 400 ft or 25 s later (ATA31 p.180, p.196)
    local at_v1 = (inp.v1 > 0 and inp.ias >= inp.v1) or (inp.v1 <= 0 and inp.pitch > 5)
    if s.takeoff_armed and inp.on_ground and at_v1 and not s.to_warning_at then
        s.to_warning, s.to_warning_at = true, s.t
    end
    if s.to_warning and ((not inp.on_ground and inp.radio_alt > 400) or s.t - s.to_warning_at > 25) then
        s.to_warning = false
    end
    if inp.on_ground and inp.ias <= 30 then s.to_warning, s.to_warning_at = false, nil end
    ph.to_caution = s.to_caution
    ph.to_warning = s.to_warning

    -- lift-off and nose gear lift-off, for the message inhibits
    if s.was_on_ground and not inp.on_ground then s.liftoff_at = s.t end
    if inp.on_ground then s.liftoff_at = nil end
    if inp.nose_gear_down then s.nose_liftoff_at = nil
    elseif not s.nose_liftoff_at then s.nose_liftoff_at = s.t end
    s.was_on_ground = inp.on_ground
    -- messages hidden: CONFIG GEAR from lift-off to RA 800 ft or 140 s after
    -- the nose gear lifted off; ENG FAIL on the ground; TCAS OFF on the
    -- ground and below RA 400 ft; WINDSHEAR SYS from 80 kt to RA 400 ft and
    -- back
    ph.config_gear_hidden = s.liftoff_at ~= nil and inp.radio_alt <= 800
        and s.nose_liftoff_at ~= nil and s.t - s.nose_liftoff_at <= 140
    ph.eng_fail_hidden = inp.on_ground
    ph.tcas_off_hidden = inp.on_ground or inp.radio_alt < 400
    ph.windshear_sys_hidden = (inp.on_ground and inp.ias >= 80) or (not inp.on_ground and inp.radio_alt < 400)

    -- landing, master CAUTION: from LAND 2/3 below RA 200 ft until 75 kt,
    -- 40 s, or a go-around through RA 800 ft
    if not s.landing_at and inp.land_2_3 and not inp.on_ground and inp.radio_alt <= 200 then
        s.landing_at = s.t
    end
    if s.landing_at and ((inp.on_ground and inp.ias < 75) or s.t - s.landing_at > 40
            or (not inp.on_ground and inp.radio_alt > 800)) then
        s.landing_at = nil
    end
    ph.landing_caution = s.landing_at ~= nil

    -- STATUS cue: from engine start, taken as a FUEL CONTROL in RUN on the
    -- ground (estimate), until 30 min after lift-off, or until all are
    -- CUTOFF again on the ground; after a flight a new start begins it
    -- again. And from RA 800 ft until 75 kt on landing (FCOM p.1593, p.1600).
    -- (2026-11-23 review WARN-6) the lift-off's time kept after the landing
    -- (liftoff_at goes at the touchdown): the 30 min end on the ground too.
    -- Before, after a flight of less than 30 min the cue stayed inhibited
    -- until every FUEL CONTROL was CUTOFF
    if not inp.on_ground and s.liftoff_at then s.status_liftoff_at = s.liftoff_at end
    if s.status_liftoff_at and s.t - s.status_liftoff_at >= M.STATUS_CUE_AFTER_LIFTOFF_S then s.status_start = false end
    if inp.on_ground then
        if all_cutoff then s.status_flown, s.status_start, s.status_liftoff_at = false, false, nil
        elseif not s.status_flown then s.status_start = true end
        if inp.ias < M.STATUS_CUE_LANDING_IAS then s.status_landing = false end
    else
        s.status_flown = true
        s.status_landing = not s.status_start and inp.radio_alt < M.STATUS_CUE_LANDING_RA
    end
    ph.status_cue_inhibit = s.status_start or s.status_landing
    return ph
end

-- whether a message is hidden from the list now
local function hidden(name, ph, inp)
    local class, engine = M.classify(name)
    if engine and M.PRESTART_HIDDEN[class] and inp.on_ground
            and (inp.fuel_cutoff[engine] or inp.fire_switch_out[engine]) then
        return true
    end
    if M.PRESTART_HIDDEN_ANY[class] and ph.prestart_caution then return true end
    if class == "ENG FAIL" and ph.eng_fail_hidden then return true end
    if class == "CONFIG GEAR" and ph.config_gear_hidden then return true end
    if class == "TCAS OFF" and ph.tcas_off_hidden then return true end
    if class == "WINDSHEAR SYS" and ph.windshear_sys_hidden then return true end
    return false
end

-- cautions and advisories: cautions first, each newest first
local function alert_order(s)
    return function(a, b)
        local ra, rb = s.seen[a], s.seen[b]
        if ra.level ~= rb.level then return ra.level == "caution" end
        if ra.since ~= rb.since then return ra.since > rb.since end
        return a < b
    end
end

-- the pages shown: warnings on top of every page, then the page's share of
-- cautions and advisories; memos fill the last page from the bottom, newest
-- lowest (FCOM p.1528, p.1548-1549). Memos that do not fit get a page of
-- their own (estimate: FCOM does not say).
local function layout(warnings, list, memos)
    local W = math.min(#warnings, M.LINES)
    local per_page = M.LINES - W
    local alert_pages = (per_page <= 0) and 1 or math.max(1, math.ceil(#list / per_page))
    local pages = {}
    for p = 1, alert_pages do
        local lines = {}
        for i = 1, W do lines[#lines + 1] = {text = warnings[i], level = "warning"} end
        if per_page > 0 then
            for i = (p - 1) * per_page + 1, math.min(#list, p * per_page) do
                lines[#lines + 1] = {text = list[i].name, level = list[i].level}
            end
        end
        pages[p] = lines
    end
    if per_page > 0 and #memos > 0 then
        local last = pages[#pages]
        if M.LINES - #last < #memos then
            last = {}
            for i = 1, W do last[#last + 1] = {text = warnings[i], level = "warning"} end
            pages[#pages + 1] = last
        end
        local first_memo = math.max(1, #memos - (M.LINES - #last) + 1)
        local blanks = M.LINES - #last - (#memos - first_memo + 1)
        for _ = 1, blanks do last[#last + 1] = false end
        for i = first_memo, #memos do last[#last + 1] = {text = memos[i], level = "memo"} end
    end
    return pages, per_page
end

function M.update(s, inp, dt)
    s.t = s.t + dt
    local ph = phases(s, inp)

    -- new and cleared alerts ---------------------------------------------
    local now = {}
    for _, a in ipairs(inp.active) do now[a.name] = a.level end
    for name in pairs(s.seen) do
        if not now[name] then s.seen[name] = nil end
    end
    -- a new STARTER CUTOUT on the ground: the 20 s hold (M.CUTOUT_HOLD_S)
    if inp.on_ground then
        for name in pairs(now) do
            if not s.seen[name] and M.classify(name) == "STARTER CUTOUT" then
                s.cutout_until = s.t + M.CUTOUT_HOLD_S
            end
        end
    end
    local cutout = s.cutout_until ~= nil and s.t < s.cutout_until
    -- a new caution/advisory waits for the end of an engine start (but the
    -- start's own) and of the STARTER CUTOUT hold (but STARTER CUTOUT)
    local function start_held(name, level)
        if level ~= "caution" and level ~= "advisory" then return false end
        local class = M.classify(name)
        if class == "STARTER CUTOUT" then return false end
        return cutout or (ph.engine_start and not M.START_SHOWN[class])
    end
    for name, level in pairs(now) do
        local rec = s.seen[name]
        -- (WARN-20, 2026-12-19) a message of the same text at another
        -- level (the tables' PILOT RESPONSE, NO AUTOLAND, ELEC GEN OFF n,
        -- ...: each level its own message, FCOM p.1606): the other one,
        -- new. Before, it kept the first one's level (PILOT RESPONSE's
        -- warning neither the master WARNING nor the siren)
        if rec and rec.level ~= level then
            s.seen[name] = nil
            rec = nil
            -- (2026-12-19 review) out of the kept order too: the new
            -- message goes to the top of its own group (FCOM p.1548).
            -- Before, it kept the old one's place (a caution left under
            -- newer advisories). s.order is last frame's list, handed
            -- out nowhere
            for i = #s.order, 1, -1 do
                if s.order[i] == name then table.remove(s.order, i) end
            end
        end
        if not rec then
            local held = start_held(name, level)
            rec = {level = level, since = s.t, new = true, held = held, cancelled = false}
            s.seen[name] = rec
        elseif rec.held and not start_held(name, level) then
            rec.held, rec.since, rec.new = false, s.t, true
        elseif ph.engine_start and rec.hidden and not rec.held and (level == "caution" or level == "advisory")
                and not M.START_SHOWN[(M.classify(name))] then
            -- (2026-11-12 review SF-4) hidden before the start (CUTOFF):
            -- held to the start's end too when RUN ends the pre-start
            -- inhibit (FCOM p.1587: from START to idle no new caution or
            -- advisory but the exceptions; p.1586's inhibit ends at RUN).
            -- Before, ELEC GEN OFF n came up at RUN for some 30 s
            rec.held = true
        end
        rec.hidden = rec.held or hidden(name, ph, inp)
    end

    -- master lights (FCOM p.1532). During the takeoff and landing inhibits a
    -- new alert does not light them, and lights them when the inhibit ends if
    -- still there (FCOM p.1594-1595); during the pre-start inhibit it does not
    -- light master CAUTION at all. The beeper sounds for each caution that
    -- lights master CAUTION, also when it is lit already (FCOM p.1552), and
    -- for the advisories of M.ADVISORY_BEEPER, which wait out the same
    -- inhibits (estimate: FCOM gives no inhibits for them).
    local beep = false
    -- (2026-11-24, the 2026-11-23 review's WARN-3) CONFIG GEAR by the
    -- thrust levers: a further lever closed while it stands is a new alert,
    -- the master WARNING and the siren again after a reset (ATA31 p.209,
    -- p.214; FCOM has no word on it). The flight controls give 1 + the
    -- further levers closed (inp.config_gear_lever_n)
    local leverN = inp.config_gear_lever_n or 0
    if leverN > (s.cfg_lever_n or 0) and (s.cfg_lever_n or 0) > 0 then
        for name, rec in pairs(s.seen) do
            if not rec.hidden and M.classify(name) == "CONFIG GEAR" then rec.new, rec.silenced = true, false end
        end
    end
    s.cfg_lever_n = leverN
    local function announce(name, rec)
        rec.announced, rec.pending = true, false
        if rec.level == "warning" then
            s.master_warning = true
            if M.WAILER[(M.classify(name))] and not inp.ap_siren then s.wailer_until = s.t + M.WAILER_MIN_S end
        elseif rec.level == "caution" then
            s.master_caution, beep = true, true
        else
            beep = true
        end
    end
    for name, rec in pairs(s.seen) do
        if not rec.hidden then
            local class = M.classify(name)
            -- lights a master light or sounds the beeper
            local calls = rec.level == "warning" or (rec.level == "caution" and not M.NO_MASTER_CAUTION[class])
                or (rec.level == "advisory" and M.ADVISORY_BEEPER[class])
            local inhibited
            if rec.level == "warning" then
                inhibited = ph.to_warning and class ~= "CONFIG GEAR"
            else
                inhibited = ph.to_caution or (ph.landing_caution and not M.LANDING_SHOWN[class])
            end
            if rec.new then
                rec.new = false
                if calls then
                    if inhibited then
                        rec.pending = true
                    elseif rec.level == "warning" or not ph.prestart_caution then
                        announce(name, rec)
                    end
                end
            elseif rec.pending and not inhibited then
                announce(name, rec)
            end
        end
    end
    -- PULL UP and WINDSHEAR light master WARNING too, until reset or gone
    -- (FCOM p.1532, p.1555; not an EICAS message, so without its inhibits)
    if inp.gpws_warning and not s.gpws_warning then s.master_warning = true end
    s.gpws_warning = inp.gpws_warning
    -- (WARN-03) the FIRE/OVHT TEST: a new test rings the bell again
    local fire_test = false
    if inp.fire_lights then
        for name, rec in pairs(s.seen) do
            if rec.announced and not rec.hidden and M.FIRE_TEST[(M.classify(name))] then fire_test = true end
        end
    end
    if fire_test and not s.fire_test then s.fire_test_silenced = false end
    s.fire_test = fire_test
    -- (2026-11-12 review SF-6) not within the takeoff inhibits: the lights
    -- lit before them cannot be put out until they end, and what came up in
    -- them announces at their end (FCOM p.1594-1595); before, a push put the
    -- lights out and dropped what was waiting (no beeper, no bell at 400
    -- ft). The landing inhibit as before (its >AUTOTHROT DISC reset)
    local inhibit = ph.to_caution or ph.to_warning
    if inp.master_reset and not inhibit then
        -- (2026-12-19 review) the MAWEA without power keeps no reset: the
        -- push puts out the EIUs' master CAUTION only, and the warnings
        -- light master WARNING and sound when it powers up (notes/
        -- ATA-31-warning.md section 26; ATA31 p.132, p.144: the master
        -- WARNING light and its reset are the master monitor card's).
        -- Before, a push then left them silenced: never announced
        local mawea = inp.mawea ~= false
        s.master_caution = false
        if mawea then
            s.master_warning = false
            s.fire_test_silenced = true
        end
        for _, rec in pairs(s.seen) do
            if mawea or rec.level ~= "warning" then
                rec.pending = false
                if rec.announced then rec.silenced = true end
            end
        end
    end
    local any_warning, any_caution = inp.gpws_warning, false
    for _, rec in pairs(s.seen) do
        if not rec.hidden and rec.level == "warning" then any_warning = true end
        if not rec.hidden and rec.level == "caution" then any_caution = true end
    end
    if not any_warning then s.master_warning = false end
    if not any_caution then s.master_caution = false end

    -- the aurals of the warnings shown (FCOM p.1550-1552)
    local bell, siren = false, false
    local wailer = s.t < s.wailer_until
    for name, rec in pairs(s.seen) do
        if rec.announced and not rec.hidden and rec.level == "warning" then
            local class = M.classify(name)
            if M.BELL[class] and not rec.silenced then bell = true end
            local resettable = M.SIREN_RESETTABLE[class] or (class == "CONFIG GEAR" and inp.config_gear_lever)
                or (class == "OVERSPEED" and inp.overspeed_reset)
            if resettable then
                if not rec.silenced then siren = true end
            elseif M.SIREN[class] then
                siren = true
            end
            if M.WAILER[class] then
                if inp.ap_siren then siren = true else wailer = true end
            end
        end
    end
    if s.fire_test and not s.fire_test_silenced then bell = true end

    -- the list ---------------------------------------------------------------
    local warnings, memos = {}, {}
    for name, rec in pairs(s.seen) do
        if not rec.hidden and rec.level == "warning" then warnings[#warnings + 1] = name end
        if not rec.hidden and rec.level == "memo" then memos[#memos + 1] = name end
    end
    table.sort(warnings, function(a, b)
        if s.seen[a].since ~= s.seen[b].since then return s.seen[a].since > s.seen[b].since end
        return a < b
    end)
    table.sort(memos, function(a, b)       -- oldest first: the newest is the lowest line
        if s.seen[a].since ~= s.seen[b].since then return s.seen[a].since < s.seen[b].since end
        return a < b
    end)
    local per_page = M.LINES - math.min(#warnings, M.LINES)

    -- cautions and advisories keep their place between frames; a new one
    -- goes on the page being looked at, at the top of its priority group:
    -- a caution at the top of the page, an advisory under the cautions
    -- (FCOM p.1548-1549. Before, an advisory could go above older cautions)
    local list = {}
    local listed = {}
    for _, name in ipairs(s.order) do
        local rec = s.seen[name]
        if rec and not rec.hidden and not rec.cancelled and rec.level ~= "warning" and rec.level ~= "memo" then
            list[#list + 1] = name
            listed[name] = true
        end
    end
    local fresh = {}
    for name, rec in pairs(s.seen) do
        if not listed[name] and not rec.hidden and not rec.cancelled
                and (rec.level == "caution" or rec.level == "advisory") then
            fresh[#fresh + 1] = name
        end
    end
    table.sort(fresh, alert_order(s))
    if #fresh > 0 then
        local top = #list + 1
        if per_page > 0 then top = math.min(top, (s.page - 1) * per_page + 1) end
        for i = #fresh, 1, -1 do        -- from the oldest: the newest ends up first
            local at = top
            if s.seen[fresh[i]].level == "advisory" then
                while at <= #list and s.seen[list[at]].level == "caution" do at = at + 1 end
            end
            table.insert(list, at, fresh[i])
        end
    end

    local function entries(names)
        local e = {}
        for i, name in ipairs(names) do e[i] = {name = name, level = s.seen[name].level} end
        return e
    end
    local pages = layout(warnings, entries(list), memos)

    -- CANC: next page, and on the last page the cautions and advisories go
    -- (warnings and memos stay). RCL: everything back, in order, page 1.
    -- With warnings filling the page, CANC does nothing. (FCOM p.1530, p.1549)
    if inp.recall then
        for _, rec in pairs(s.seen) do rec.cancelled = false end
        list = {}
        for name, rec in pairs(s.seen) do
            if not rec.hidden and (rec.level == "caution" or rec.level == "advisory") then list[#list + 1] = name end
        end
        table.sort(list, alert_order(s))
        s.page = 1
        pages = layout(warnings, entries(list), memos)
    elseif inp.cancel and per_page > 0 then
        if s.page < #pages then
            s.page = s.page + 1
        else
            for _, name in ipairs(list) do s.seen[name].cancelled = true end
            list = {}
            s.page = 1
            pages = layout(warnings, {}, memos)
        end
    end
    if inp.recall or inp.recall_held then
        s.recall_s = M.RECALL_SHOW_S
    else
        s.recall_s = math.max(0, s.recall_s - dt)
    end
    s.order = list
    if s.page > #pages then s.page = #pages end
    local cancelled = false
    for _, rec in pairs(s.seen) do
        if rec.cancelled and not rec.hidden then cancelled = true end
    end

    -- STATUS messages: the newest on top, 11 lines a page; the cue while one
    -- has not been shown on the STATUS page, outside its inhibits (FCOM
    -- p.1528, p.1545, p.1549). (N19-WARN-03) inp.status_active is the EIUs'
    -- list, latched messages included, oldest first
    -- (B747.87.status_nvm_model.lua): messages first seen in the same update
    -- (the EIUs' start) keep that order, the later on top (LH_MAN p.52);
    -- before, by name
    local status_now = {}
    for i, name in ipairs(inp.status_active) do status_now[name] = i end
    for name in pairs(s.status_seen) do
        if not status_now[name] then s.status_seen[name] = nil end
    end
    local status_list = {}
    for name in pairs(status_now) do
        local rec = s.status_seen[name]
        if not rec then
            rec = {since = s.t, viewed = false}
            s.status_seen[name] = rec
        end
        if inp.status_page_shown then rec.viewed = true end
        status_list[#status_list + 1] = name
    end
    table.sort(status_list, function(a, b)
        local ra, rb = s.status_seen[a], s.status_seen[b]
        if ra.since ~= rb.since then return ra.since > rb.since end
        return status_now[a] > status_now[b]
    end)
    local status_pages = {}
    for p = 1, math.max(1, math.ceil(#status_list / M.LINES)) do
        local lines = {}
        for i = (p - 1) * M.LINES + 1, math.min(#status_list, p * M.LINES) do lines[#lines + 1] = status_list[i] end
        status_pages[p] = lines
    end
    local status_cue = false
    if not ph.status_cue_inhibit then
        for _, rec in pairs(s.status_seen) do
            if not rec.viewed then status_cue = true end
        end
    end

    local out = {
        pages = pages,
        page = s.page,
        num_pages = #pages,
        show_page_number = #pages > 1,
        recall = s.recall_s > 0,
        cancelled = cancelled,        -- cautions or advisories hidden by CANC
        master_warning = s.master_warning,
        master_caution = s.master_caution,
        caution_beep = beep,          -- a caution lit master CAUTION in this update
        aural = {bell = bell, siren = siren, wailer = wailer},
        status_pages = status_pages,  -- lists of names, 11 a page
        status_num_pages = #status_pages,
        status_cue = status_cue,
        phases = ph,
    }
    s.out = out
    return out
end

return M
