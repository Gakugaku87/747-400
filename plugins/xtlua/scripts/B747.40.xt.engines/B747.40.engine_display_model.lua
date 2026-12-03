-- 747-400 engine indications without X-Plane: the colour of each engine's
-- EGT indication (white, amber, red), the amber inhibit after a TO/GA push
-- and the EGT start limit line; N1, N2 and N3 red at their red lines and the
-- P&W EPR tape red at max EPR; the oil pressure, temperature and quantity
-- with their colours and messages; the vibration and its source; the
-- secondary engine exceedances (5-2 step 6b, the EICAS formats). Logic and
-- sources: docs/overhaul/notes/ATA-70-80.md §3.2, §3.4, §4.9-§4.11, §42
-- (FCOM 7.10, 7.11, 7.20 p.833-838, p.843-850, p.872-873, p.879, p.890,
-- p.901; ATA70_80 p.356-357, p.395, p.522, p.524 for the CF6; PW_PPM and
-- the TCDS for the PW4056 and the RB211). The red boxes are
-- B747.40.exceedance_model.lua.
-- B747.40.xt.engine_display.lua feeds it and writes the panel's datarefs.
--
--   local D = B747_engine_display_model
--   local s = D.new()
--   local inp = D.inputs()                 -- fill it every frame
--   local out = D.update(s, inp, dt)       -- the same table every frame

-- a table with a metatable: XTLua keeps it as it is when it goes in a global
-- (a bare table would be copied there before the functions are added)
local M = setmetatable({}, {})
B747_engine_display_model = M

-- EGT limits, °C (FCOM p.837-838): the start limit (red line while it is
-- shown), the continuous limit (the amber band) and the takeoff limit (the
-- red line). CF6-80C2: ATA70_80 p.395. PW4056: the takeoff and continuous
-- limits TCDS_PW4000 p.3 (its PW4056 column, which has no ground start
-- limit), the start limit PW_PPM p.474's start redline (its redline is 650:
-- N19-ENG-21, the user's call). RB211-524G/H: TCDS_RB211 p.16 (below 50 %
-- speed, takeoff, maximum continuous). The values are the previous code's,
-- their sources found on 2026-11-19 (notes/ATA-70-80.md §24); the PW start
-- and takeoff limits are also the start model's.
M.EGT = {
    GE = {start = 750, amber = 925, red = 960},
    PW = {start = 535, amber = 629, red = 654},
    RR = {start = 600, amber = 733, red = 785},
}
-- the indication stays white in the amber band for 5 minutes after the
-- TO/GA switch is pushed; P&W 10 minutes if an engine fails or is shut down
-- (FCOM p.838, p.872). RR as P&W (no source).
M.INHIBIT_S = 300
M.INHIBIT_ENG_OUT_S = 600

-- Oil limits, each engine type's own (FCOM p.846-849, p.901; 2026-12-04
-- N19-ENG-15, 16, 22, notes/ATA-70-80.md §42: before, the PW4056 and the
-- RB211 had the previous code's 70 psi, the CF6's 160/175 °C on the panel and
-- the same tank as the CF6).
--   press_red: the red line, psi (ENG n OIL PRESS at it where there is no
--     switch: FCOM p.901). CF6-80C2: from 10 psi at min idle to 35 psi at
--     112 % N2 (ATA70_80 p.395). PW4056: 70 psid, the TCDS's minimum
--     (TCDS_PW4000 p.3; PW_PPM p.484 has the readout red at 77 psi and the
--     message at 70 psid: not used, the user's call). RB211-524G/H: 25 psi
--     from ground idle to 70 % HP speed and 35 psi above (TCDS_RB211 p.20):
--     press_step, the HP (N3) % of the step.
--   press_amber: the CF6's amber band's top, from 15 psid at low idle to
--     34 psid at full power (ATA70_80 p.522; full power taken as 112 % N2,
--     an estimate)
--   switch: the CF6's low oil pressure switch: closes at 10 psid falling and
--     opens at 15 psid rising, ENG n OIL PRESS while closed (ATA70_80 p.522);
--     without it the message is the red line (FCOM p.901)
--   temp_low, temp_amber, temp_red: the oil temperature, °C: amber below
--     temp_low, amber above temp_amber (the amber band: ENG n OIL TEMP,
--     FCOM p.901), red at temp_red (the red line). CF6-80C2: normal 50-160,
--     amber above 160, red above 175 (ATA70_80 p.524; the TCDS's continuous
--     and 15 min transient limits, TCDS_CF6_EASA p.16). PW4056: amber above
--     163 or below 50, red above 177 (PW_PPM p.486; the TCDS's continuous and
--     20 min transient limits, TCDS_PW4000 p.3). RB211-524G/H: 171, its one
--     maximum (unrestricted, no transient limit: TCDS_RB211 p.17), both the
--     amber band and the red line (estimate: the others' amber bands are
--     their continuous limits and their red lines the transient ones; no
--     source gives the RB211's band); its lower edge 50 (no source: the
--     panel's previous value).
--   qty_full: the quantity shown with a full tank and the engine stopped, L
--     (the usable oil quantity: FCOM p.848). CF6-80C2: 37 L (no source: the
--     previous code's), shown in US quarts (quarts). PW4056: the tank's
--     capacity, about 8.6 US gal, 32.6 L (PW_PPM p.374; estimate: no source
--     gives the usable part). RB211-524G/H: the usable oil, 39.6 Imp pt,
--     22.5 L (TCDS_RB211 p.21; its tank holds 47.4 Imp pt, 26.9 L).
--   qty_low, qty_diff: the CF6's magenta quantities, US quarts: low, and in
--     cruise the lowest engine when it is that far below another (FCOM p.849,
--     p.890). The 109's low quantity (FCOM p.849) has no value in the manuals.
--   filt_status: STATUS ENG n OIL FILT with the message: the CF6 (ATA70_80
--     p.522); the PW4056's switch goes to the EIUs and the CMC as an
--     advisory (PW_PPM p.482), no STATUS in the manuals; RB211 none.
M.OIL = {
    GE = {press_red = {10, 35}, press_amber = {15, 34}, switch = {10, 15},
        temp_low = 50, temp_amber = 160, temp_red = 175,
        qty_full = 37, qty_low = 4, qty_diff = 6, quarts = true, filt_status = true},
    PW = {press_red = {70, 70}, temp_low = 50, temp_amber = 163, temp_red = 177, qty_full = 32.6},
    RR = {press_red = {25, 35}, press_step = 70, temp_low = 50, temp_amber = 171, temp_red = 171,
        qty_full = 22.5},
}
M.OIL_N2_IDLE = 61.6                        -- the CF6's min idle N2, % (ATA70_80 p.206)
M.OIL_N2_TOP = 112
-- The panel's oil tapes (the custom acf's secondary EICAS) draw their marks
-- at fixed places: the temperature tape's lower amber edge, amber band and
-- red line where its pointer reads 50, 160 and 175 °C, the pressure tape's
-- red line at 70 psi and its top at 300. The model gives each pointer a
-- value on that scale (oil_temp_tape, oil_press_tape) that reaches each mark
-- at the type's own limit, linear between them (2026-12-04).
M.OIL_TEMP_TAPE = {low = 50, amber = 160, red = 175}
M.OIL_PRESS_TAPE = {red = 70, top = 300}
-- Estimates (no source): the indications are X-Plane's oil pressure and
-- temperature, each engine a little apart (up to 1-6 psi and 1-10 °C at
-- 100 % N2, drawn at load). Each tank is between OIL_QTY_FILL of the type's
-- full quantity with the engine stopped and OIL_GULP of it less once the
-- engine turns (the oil in the engine; full at 15 % N1); X-Plane's oil
-- quantity ratio scales it. The fractions are the previous code's 33-37 L
-- and 7-11 L of the CF6's 37 (2026-12-04: before, those litres for every
-- type, past the PW4056's tank and the RB211's usable oil).
M.OIL_PRESS_SPREAD = {1, 6}
M.OIL_TEMP_SPREAD = {1, 10}
M.OIL_QTY_FILL = {33 / 37, 1}
M.OIL_GULP = {7 / 37, 11 / 37}
M.OIL_GULP_N1 = 15
M.QUARTS_PER_LITRE = 1 / 0.946353
M.OIL_FILT_N2 = 10             -- (2026-11-04) the oil flows above it (estimate)
-- (2026-11-04) the oil temperature failure (notes/ATA-70-80.md §12): with
-- the oil flowing, OIL_HOT_ADD_C more over OIL_HOT_S (past the amber band in
-- about 100 s from 80 °C; estimates: no sources give a rate)
M.OIL_HOT_ADD_C, M.OIL_HOT_S = 100, 60
-- Operating limits (red lines) of N1, N2 and N3, % (FCOM p.833-836,
-- p.843-844, p.873): the readout and the tape turn red there. CF6-80C2:
-- ATA70_80 p.395. PW4056: N1 111.4 % (4,012 rpm), N2 105.5 % (10,450 rpm)
-- (PW_PPM p.7, TCDS E24NE p.3; 2026-11-20 N19-ENG-02: before, N2 the
-- panel's 111.4). RB211: (2026-11-25, N19-ENG-23) N1 the TCDS's maximum
-- take-off LP speed, 110.5 % of 3,900 rpm (TCDS_RB211 p.10, p.18; the shown
-- N1's scale since that day; before, 111.4 %, P&W's); N2 (IP) 109.5 % and
-- N3 (HP) 101.5 % the panel's previous values, the TCDS's 20 s overspeed
-- limits (its take-off limits, 107.7 and 99.2, are not used: N3 is X-Plane's
-- N2, 98-99 % on a takeoff, an estimate that would sit on that red line).
M.RPM_RED = {
    GE = {n1 = 117.5, n2 = 112.5},
    PW = {n1 = 111.4, n2 = 105.5},
    RR = {n1 = 110.5, n2 = 109.5, n3 = 101.5},
}
-- The P&W EPR tape turns red when max EPR is reached (FCOM p.834, p.873);
-- the readout stays white (p.833). The EEC holds EPR within 0.002 of max EPR
-- at the forward stop, so red from 0.003 below it and white again 0.01
-- below (estimate). RR as P&W (no source).
M.EPR_RED_BELOW, M.EPR_WHITE_BELOW = 0.003, 0.01
-- Vibration (FCOM p.849-850): the source with the highest vibration and its
-- level; BB, the average, when the source is unknown (nothing here makes it
-- unknown). P&W: N1, N2; CF6: FAN, LPT, N2 (RR as P&W, no source). Estimate:
-- each source's level at 100 % of its rotor is drawn at load between 0.2 and
-- 1.2 units and goes with the square of the rotor speed (the CF6's high band
-- is 4.0 units, ATA70_80 p.395).
M.VIB_SOURCES = {PW = {"N1", "N2"}, GE = {"FAN", "LPT", "N2"}, RR = {"N1", "N2"}}
M.VIB_ROTOR = {N1 = "n1", FAN = "n1", LPT = "n1", N2 = "n2"}
M.VIB_UNITS = {0.2, 1.2}
-- the high band, where the vibration indications come up by themselves
-- (FCOM p.849): the CF6's 4.0 units (ATA70_80 p.395); P&W and RB211 the
-- same (no source)
M.VIB_HIGH = 4.0

local function four(v) return {v, v, v, v} end
local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end
local function draw(range, random) return range[1] + (range[2] - range[1]) * random() end

-- a limit that goes from min idle to 112 % N2 (the CF6's oil pressure), or
-- (step: the RB211's oil pressure red line) from its first value to its
-- second above that core speed
local function along(lim, n2, step)
    if step then
        if n2 > step then return lim[2] end
        return lim[1]
    end
    local f = clamp((n2 - M.OIL_N2_IDLE) / (M.OIL_N2_TOP - M.OIL_N2_IDLE), 0, 1)
    return lim[1] + (lim[2] - lim[1]) * f
end

-- the oil temperature on the panel's tape: each of the type's limits on the
-- tape's mark for it, linear between them (M.OIL_TEMP_TAPE)
local function temp_tape(lim, t)
    local tape = M.OIL_TEMP_TAPE
    if t >= lim.temp_red then return tape.red + (t - lim.temp_red) end
    if t > lim.temp_amber then
        return tape.amber + (t - lim.temp_amber) * (tape.red - tape.amber) / (lim.temp_red - lim.temp_amber)
    end
    if t >= lim.temp_low then
        return tape.low + (t - lim.temp_low) * (tape.amber - tape.low) / (lim.temp_amber - lim.temp_low)
    end
    return tape.low + (t - lim.temp_low)
end

-- the oil pressure on the panel's tape: the type's red line on the tape's,
-- the tape's top where it is (M.OIL_PRESS_TAPE)
local function press_tape(red, p)
    local tape = M.OIL_PRESS_TAPE
    if p < red then return tape.red + (p - red) end
    return tape.red + (p - red) * (tape.top - tape.red) / (tape.top - red)
end

function M.inputs()
    return {
        type = "PW",                        -- "PW", "GE" or "RR"
        egt = four(0),                      -- the displayed EGT, °C
        cutoff = four(true),                -- FUEL CONTROL at CUTOFF
        starting = four(false),             -- a start under way (the start model's phase is not off)
        running = four(false),              -- the engine runs (for the P&W ten minutes)
        toga = false,                       -- the TO/GA switch was pushed this frame
        n1 = four(0),                       -- the displayed N1, N2 and N3 (RB211), %
        n2 = four(0),
        n3 = four(0),
        epr = four(1),                      -- the displayed EPR and the EEC's max EPR (0: none)
        epr_max = four(0),
        oil_psi = four(0),                  -- X-Plane's oil pressure, psi
        -- (2026-11-04) failure: the oil filter clogging, its differential
        -- pressure switch closed (the CF6's scavenge filter at 33 psid:
        -- ATA70_80 p.522; the PW4056's main filter at 52 psid, open again
        -- at 48: PW_PPM p.382)
        oil_filter = four(false),
        oil_hot = four(false),              -- (2026-11-04) failure: the oil overheating
        oil_degc = four(15),                -- X-Plane's oil temperature, °C
        oil_ratio = four(1),                -- X-Plane's oil quantity ratio
        cruise = false,                     -- in the air with the flaps up (the CF6's oil differential)
    }
end

-- random: a function giving 0 to 1 (math.random if nil), for each engine's
-- oil and vibration spread
function M.new(random)
    random = random or math.random
    local s = {since_toga = nil}            -- seconds since the last TO/GA push; nil: none yet
    -- qty_f, gulp_f: each tank's fill and the oil in its engine, of the
    -- type's full quantity
    s.press_spread, s.temp_spread, s.qty_f, s.gulp_f = {}, {}, {}, {}
    s.vib_units = {}                        -- [n][source name]: level at 100 % of the rotor
    s.switch = four(true)                   -- the CF6's low oil pressure switch closed
    s.epr_red = four(false)
    s.oil_hot_c = four(0)                   -- (2026-11-04) the overheat failure's degrees
    for n = 1, 4 do
        s.press_spread[n] = draw(M.OIL_PRESS_SPREAD, random)
        s.temp_spread[n] = draw(M.OIL_TEMP_SPREAD, random)
        s.qty_f[n] = draw(M.OIL_QTY_FILL, random)
        s.gulp_f[n] = draw(M.OIL_GULP, random)
        s.vib_units[n] = {}
        for _, name in ipairs({"N1", "N2", "FAN", "LPT"}) do s.vib_units[n][name] = draw(M.VIB_UNITS, random) end
    end
    s.out = {white = four(true), amber = four(false), red = four(false), start_limit = four(true),
        inhibit = false,
        oil_psi = four(0), oil_red = four(false), oil_amber = four(false), oil_press_msg = four(false),
        oil_degc = four(15), oil_temp_msg = four(false),
        -- (2026-12-04) the oil temperature's colour (0 white, 1 amber, 2
        -- red) and the pointers' values on the panel's tapes
        oil_temp_color = four(0), oil_temp_tape = four(15), oil_press_tape = four(0),
        oil_filt_msg = four(false),         -- (2026-11-04) ENG n OIL FILT
        oil_filt_status = four(false),      -- (2026-12-04) its STATUS (the CF6's)
        oil_qty = four(0), oil_qty_magenta = four(false),
        vib = four(0), vib_source = four(0),
        n1_red = four(false), n2_red = four(false), n3_red = four(false), epr_red = four(false),
        exceed_n2 = false, exceed_oil = false, exceed_vib = false}
    return s
end

-- N1, N2 and N3 at their red lines; the P&W EPR tape at max EPR
local function rpm(s, inp, out)
    local lim = M.RPM_RED[inp.type] or M.RPM_RED.PW
    for n = 1, 4 do
        out.n1_red[n] = inp.n1[n] >= lim.n1
        out.n2_red[n] = inp.n2[n] >= lim.n2
        out.n3_red[n] = lim.n3 ~= nil and inp.n3[n] >= lim.n3
        local max = inp.epr_max[n]
        if inp.type == "GE" or max <= 0 then s.epr_red[n] = false
        elseif inp.epr[n] >= max - M.EPR_RED_BELOW then s.epr_red[n] = true
        elseif inp.epr[n] < max - M.EPR_WHITE_BELOW then s.epr_red[n] = false end
        out.epr_red[n] = s.epr_red[n]
    end
end

-- oil pressure, temperature and quantity (FCOM p.846-849, p.890, p.901)
local function oil(s, inp, out, dt)
    local lim = M.OIL[inp.type] or M.OIL.PW
    for n = 1, 4 do
        -- the core's speed: (2026-11-25) the RB211's N3, X-Plane's N2 (its
        -- shown N2 is the IP's: B747.42.xt.EEC.RR.lua)
        local n2 = inp.type == "RR" and inp.n3[n] or inp.n2[n]
        local f = clamp(n2 / 100, 0, 1)
        local p = math.max(0, inp.oil_psi[n] + s.press_spread[n] * f)
        out.oil_psi[n] = p
        -- white while the engine is shut down and during a start (FCOM p.846)
        local shown = not inp.cutoff[n] and not inp.starting[n]
        local red = along(lim.press_red, n2, lim.press_step)
        out.oil_red[n] = shown and p < red
        out.oil_amber[n] = shown and not out.oil_red[n] and lim.press_amber ~= nil
            and p < along(lim.press_amber, n2)
        if lim.switch then
            if p <= lim.switch[1] then s.switch[n] = true
            elseif p >= lim.switch[2] then s.switch[n] = false end
            out.oil_press_msg[n] = s.switch[n]
        else
            out.oil_press_msg[n] = p < red
        end
        out.oil_press_tape[n] = press_tape(red, p)
        -- the oil flowing: the core's speed above (2026-11-25: the RB211's
        -- N3; before its shown N2, the IP's since that day)
        local flowing = n2 > M.OIL_FILT_N2
        local hot = (inp.oil_hot[n] and flowing) and M.OIL_HOT_ADD_C or 0
        s.oil_hot_c[n] = s.oil_hot_c[n] + (hot - s.oil_hot_c[n]) * clamp((dt or 0) / M.OIL_HOT_S, 0, 1)
        local t = inp.oil_degc[n] + s.temp_spread[n] * f + s.oil_hot_c[n]
        out.oil_degc[n] = t
        out.oil_temp_msg[n] = t > lim.temp_amber
        -- (2026-12-04) the readout's and pointer's colour (FCOM p.847-848):
        -- red at the red line, amber in the amber band or below the lower
        -- edge (PW_PPM p.486; the panel's lower amber before for all types)
        if t >= lim.temp_red then out.oil_temp_color[n] = 2
        elseif out.oil_temp_msg[n] or t < lim.temp_low then out.oil_temp_color[n] = 1
        else out.oil_temp_color[n] = 0 end
        out.oil_temp_tape[n] = temp_tape(lim, t)
        -- ENG n OIL FILT: the filter's switch, with the oil flowing (the
        -- engine turning: estimate). (2026-11-04) the CF6's scavenge filter
        -- (ATA70_80 p.522; FCOM p.900, the 570); (2026-12-04, N19-ENG-17)
        -- the 109's too, the P&W's and the RB211's (FCOM p.901: the primary
        -- filter; PW_PPM p.382, p.482: the main filter's switch; MMEL p.276:
        -- filter warnings on all three types; the RB211's has no
        -- maintenance source). STATUS with it: the CF6's only (filt_status)
        out.oil_filt_msg[n] = inp.oil_filter[n] and flowing
        out.oil_filt_status[n] = out.oil_filt_msg[n] and lim.filt_status == true
        local litres = lim.qty_full * (s.qty_f[n] - s.gulp_f[n] * clamp(inp.n1[n] / M.OIL_GULP_N1, 0, 1))
            * inp.oil_ratio[n]
        litres = math.max(0, litres)
        if lim.quarts then out.oil_qty[n] = litres * M.QUARTS_PER_LITRE else out.oil_qty[n] = litres end
    end
    -- magenta: low, or in cruise the lowest engine that far below another
    local lo, hi, lowest = math.huge, -math.huge, 1
    for n = 1, 4 do
        if out.oil_qty[n] < lo then lo, lowest = out.oil_qty[n], n end
        hi = math.max(hi, out.oil_qty[n])
    end
    for n = 1, 4 do
        local low = lim.qty_low ~= nil and out.oil_qty[n] <= lim.qty_low
        local diff = lim.qty_diff ~= nil and inp.cruise and n == lowest and hi - lo >= lim.qty_diff
        out.oil_qty_magenta[n] = low or diff
    end
end

-- vibration: the highest source (FCOM p.849-850)
local function vibration(s, inp, out)
    local sources = M.VIB_SOURCES[inp.type] or M.VIB_SOURCES.PW
    for n = 1, 4 do
        local best, which = 0, 0
        for k, name in ipairs(sources) do
            local rotor = clamp(inp[M.VIB_ROTOR[name]][n] / 100, 0, 1.2)
            local v = s.vib_units[n][name] * rotor * rotor
            if v > best then best, which = v, k end
        end
        out.vib[n], out.vib_source[n] = best, which
    end
end

function M.update(s, inp, dt)
    local lim = M.EGT[inp.type] or M.EGT.PW
    if inp.toga then s.since_toga = 0
    elseif s.since_toga then s.since_toga = s.since_toga + dt end
    local engine_out = false
    for n = 1, 4 do engine_out = engine_out or not inp.running[n] end
    local window = M.INHIBIT_S
    if inp.type ~= "GE" and engine_out then window = M.INHIBIT_ENG_OUT_S end
    local out = s.out
    out.inhibit = s.since_toga ~= nil and s.since_toga < window
    for n = 1, 4 do
        -- the start limit line: shown at CUTOFF and until the start has settled
        -- at idle (the CF6 shows it until min idle: ATA70_80 p.356-357)
        out.start_limit[n] = inp.cutoff[n] or inp.starting[n]
        local egt = inp.egt[n]
        local red_at = lim.red
        -- (2026-11-11 review) red at the start limit while starting (ATA70_80
        -- p.356, 77-21: the readout and the bar red when the start limit is
        -- exceeded during starting); at CUTOFF the line shows (FCOM p.879) but
        -- an engine just shut down is not red by it. Before, red there too:
        -- the fire checklist's cutoff from high power kept the EGT, cooling
        -- (B747.42.egt_model.lua), above the start limit for 1 to 10 s, red,
        -- and its exceedance stored
        if inp.starting[n] then red_at = lim.start end
        out.red[n] = egt >= red_at
        out.amber[n] = not out.red[n] and egt >= lim.amber and not out.inhibit
        out.white[n] = not out.red[n] and not out.amber[n]
    end
    oil(s, inp, out, dt)
    vibration(s, inp, out)
    rpm(s, inp, out)
    -- the secondary engine exceedances of any engine, which bring up the
    -- partial format and the exceedance cue (FCOM p.839-840, p.852-854,
    -- p.874): N2 (the RB211's N3 too) at its operating limit; the oil
    -- pressure at its red line or in the CF6's amber band, the temperature
    -- in its amber band or above, the quantity magenta (low, the CF6's
    -- differential); the vibration at the high band
    out.exceed_n2, out.exceed_oil, out.exceed_vib = false, false, false
    for n = 1, 4 do
        if out.n2_red[n] or out.n3_red[n] then out.exceed_n2 = true end
        if out.oil_red[n] or out.oil_amber[n] or out.oil_temp_msg[n] or out.oil_qty_magenta[n] then
            out.exceed_oil = true
        end
        if out.vib[n] >= M.VIB_HIGH then out.exceed_vib = true end
    end
    return out
end

return M
