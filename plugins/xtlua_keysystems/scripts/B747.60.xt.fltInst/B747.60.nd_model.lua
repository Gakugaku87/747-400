-- 747-400 ND orientation, heading and track (5-2 step 5a): what each pilot's
-- ND shows from that side's sources (the Captain's and the F/O's X-Plane AHRS
-- standing for the IRUs, as on the PFD: step 4a): the display orientation
-- by mode, X-Plane's map mode (its own map layer, the weather radar returns,
-- turns with it), the compass rose shown, the TRK, HDG, MAP and VTK flags,
-- the current heading pointer, the selected heading bug and its dashed line
-- and the wind arrow. Logic and sources: docs/overhaul/notes/ATA-31.md §22
-- (FCOM p.1109-1110, p.1141-1143, p.1033-1034). Step 5b: the VOR mode's
-- reference VOR (§25: ATA34_1 p.356-369, FCOM p.1144-1146): its flag,
-- deviation, course, TO/FROM, frequency or identifier and DME; the VOR and
-- ADF bearing pointers and the lower corner blocks (§26: FCOM p.1038-1040,
-- p.1144-1146, p.1034). The FMC its NAV source selector selects failed
-- (6-1/6-2 step 11d2b; notes/ATA-34-61-FMC.md §100; ATA34_2 p.630, p.633;
-- LH3460 p.114): the VTK flag at once, the MAP flag after MAP_FLAG_S, the
-- active waypoint's ETA and distance gone (`wpt_data`).
--
--   local N = B747_nd_model                -- in XTLua, after dofile
--   local N = dofile(".../B747.60.nd_model.lua")   -- in the tests
--   local s = N.new()
--   local inp = N.inputs()                 -- fill it every frame
--   local out = N.update(s, inp, dt)       -- the same table every frame

local M = setmetatable({}, {})
B747_nd_model = M

M.CAPT, M.FO = 1, 2
-- the MAP flag this long after the FMC the NAV source selector selects
-- fails (6-1/6-2 step 11d2b; ATA34_2 p.630; LH3460 p.114)
M.MAP_FLAG_S = 30
-- the ND mode selector (laminar/B747/nd/mode/<side>/sel_dial_pos)
M.APP, M.VOR, M.MAP, M.PLN = 0, 1, 2, 3
-- X-Plane's map modes (sim/cockpit2/EFIS/map_mode): APP heading up, MAP
-- track up, PLN north up
M.XP_APP, M.XP_MAP, M.XP_PLN = 0, 2, 4
-- the dashed line from the selected heading bug: in MAP with LNAV, LOC or
-- ROLLOUT engaged, removed 10 s after the selected heading moved (FCOM
-- p.1142)
M.HDG_LINE_S = 10
-- (2026-11-05) the expanded rose's selected heading bug and dashed line
-- only within this of the display's top: there they reach the display's
-- sides (the panel: 442 and 440 pixels from the airplane symbol, the
-- display 677 wide). Beyond, the panel's clipping turns with the rose and
-- they showed on the other ND (the user's report: the Captain's bug on
-- the F/O's ND with the selected heading well to the right)
M.HDG_BUG_ARC_DEG = 50
-- the wind data (here the arrow; the direction and speed in the FMS) with a
-- TAS over 100 kt and a wind over 5 kt (ATA34_2 p.504; no hysteresis
-- given); before (2026-12-18), from 100 kt IAS at any wind (the stock's
-- threshold, kept as an estimate)
M.WIND_TAS_KT = 100
M.WIND_MIN_KT = 5
-- the EFIS control panel's VOR/ADF switches, left (VOR L, ADF L) and right
-- (VOR R, ADF R)
M.SW_OFF, M.SW_VOR, M.SW_ADF = 0, 1, 2
-- the POS switch's VOR radials (step 5c) on the map's scale: the selected
-- range is 465 pixels (the map symbols': B747.61.xt.nd.lua's 640 units);
-- where no DME distance, to the display's edge (estimate: the expanded
-- map's range arc ahead, within the display's sides from the airplane
-- symbol, nothing behind it, as the map's symbols; the centred map's
-- symbols' circle)
M.PX_PER_RANGE = 465
M.RAD_ARC_PX = 465
M.RAD_LEFT_PX, M.RAD_RIGHT_PX = 329, 348
-- MAP CTR (2026-10-28, the real airplane's; FCOM p.1009's figure: the half
-- range's marks halfway to the compass rose): the selected range is the
-- rose, half the expanded map's pixels (before, as expanded), the map's
-- symbols within the centred mask's circle, 225 pixels (X-Plane's map
-- shows inside it; before, 250 of the old 640 units, 182 pixels), and the
-- track line and range scale (FCOM p.1143: MAP CTR); X-Plane's map one
-- range up for its half scale (sim/cockpit2/EFIS/map_range 0 to 6, 10 to
-- 640 NM: at 640 NM no step above, the panel's half-size map instead)
M.CTR_PX_PER_RANGE = M.PX_PER_RANGE / 2
M.RAD_CTR_PX = 225
M.RANGES_NM = {10, 20, 40, 80, 160, 320, 640}
-- the position trend vector (step 5e, FCOM p.1147): MAP and MAP CTR, from
-- the airplane symbol along the track, the positions at the end of 30, 60
-- and 90 s at the ground speed and the turn of the bank angle (a radius of
-- the ground speed squared over g tan bank), one 30 s segment for 10 NM,
-- two for 20, three beyond; each segment a dash over 70 % of it (estimate:
-- FCOM's figure), drawn as 3 straight pieces (the panel image's frames:
-- 1.5 pixels a step, 40)
M.TV_SEG_S = 30
M.TV_SEGS = 3
M.TV_DASH = 0.7
M.TV_PIECES = 3
M.TV_FRAME_PX, M.TV_FRAMES = 1.5, 40
M.TV_N = M.TV_SEGS * M.TV_PIECES
local G = 9.80665
local KT_MS = 1852 / 3600

local function side_in()
    return {
        mode = M.MAP,       -- the ND mode selector
        hdg = 0,            -- that side's heading, magnetic
        trk = 0,            -- that side's track, magnetic
        hdg_valid = true,   -- the PFD model's heading (step 4a)
        trk_valid = true,   -- the PFD model's track
        tas = 0,            -- that side's true airspeed, kt
        center = false,     -- the CTR (centred) display
        wxr = false,        -- WXR selected on that side's EFIS control panel
        tfc = false,        -- TFC selected
        -- the reference VOR (that side's: the glue picks it)
        vor_fail = false,   -- failed or unpowered: its bearing, frequency and course invalid
        vor_auto = false,   -- autotuned by the FMC (else manually tuned, with a course)
        vor_rx = false,     -- its bearing received (else no computed data)
        vor_to_from = 0,    -- X-Plane's indication: 0 none, 1 TO, 2 FROM
        vor_dme_rx = false, -- its DME distance received
        dme_fail = false,   -- the DME failed
        sw = {M.SW_OFF, M.SW_OFF}, -- that side's VOR/ADF switches, left and right
        pos = false,        -- POS selected on that side's EFIS control panel
        range_nm = 40,      -- that side's selected range
        roll_deg = 0,       -- that side's bank angle, right wing down positive
        fmc_ok = true,      -- the FMC its NAV source selector selects working (at a CDU: true)
    }
end

function M.inputs()
    return {
        side = {side_in(), side_in()},
        -- the bearing receivers, left and right (VOR L and R, ADF L and R)
        vor_ok = {true, true},          -- powered (X-Plane has no NAV3/4 failure)
        adf_ok = {true, true},          -- powered and not failed
        vor_brg_rx = {false, false},    -- the bearing received
        adf_brg_rx = {false, false},    -- the station received (its identifier)
        vor_rel = {0, 0},               -- relative bearings, degrees (X-Plane's)
        adf_rel = {0, 0},
        vor_dme_rx = {false, false},    -- the VORs' DME distance received
        vor_dme_nm = {0, 0},            -- their DME distances
        iru_nav = {false, false, false}, -- the IRUs L, C, R in NAV (a position)
        gps_ok = false,                 -- a GPS position
        map_valid = true,   -- the FMC's position (an IRU in NAV: estimate)
        wind_from = 0,      -- the wind direction, magnetic
        wind_kt = 0,        -- the wind speed, kt
        hdg_sel = 0,        -- the MCP selected heading
        roll_mode = 0,      -- the AFDS's roll mode (FMA: 2 LNAV, 3 LOC, 4 ROLLOUT)
        -- MAP track up: the airplanes built, the 109 (PW; RR as PW) and the
        -- 570 (GE: the user's choice, 2026-10-27); false is a 405's heading
        -- up, which no airplane uses
        track_map = true,
        -- (2026-11-05) PLAN as the CRT 405 and 570's (FCOM p.1029: the MAP's
        -- top portion): the GE with the livery's CRT displays; else the
        -- range circles (the 109's p.1028, the LCD 405 and 570's p.1027)
        pln_crt = false,
        gs_kt = 0,          -- the ground speed
    }
end

local function side_out()
    return {
        up = 0,             -- the display's top: heading, track or 0 (north)
        -- (2026-11-05) PLAN's picture: 0 not PLAN, 1 the range circles
        -- (centred), 2 the MAP's top portion (expanded); the map centred
        -- (the panel's centred groups, the symbols and the route line):
        -- CTR, or PLAN's circles
        pln_style = 0,
        centred = false,
        xp_mode = M.XP_MAP, -- X-Plane's map mode
        xp_range = 2,       -- X-Plane's map range, 0 to 6 (10 to 640 NM)
        xp_half = false,    -- X-Plane's map drawn at half size (MAP CTR at 640 NM)
        rose = false,       -- the compass rose and the digital heading or track
        box = 1,            -- the box at the top: 1 HDG, 2 TRK; 0 none (PLAN's circles)
        trk_flag = false,
        hdg_flag = false,
        map_flag = false,
        vtk_flag = false,
        wpt_data = true,    -- the active waypoint's ETA and distance (6-1/6-2 step 11d2b)
        hdg_ptr = false,    -- the current heading pointer (APP, VOR, MAP)
        hdg_ptr_pln = false, -- the old PLN one on a north-up rose: none since 2026-11-05
        hdg_bug = false,    -- the selected heading bug
        hdg_line = false,   -- its dashed line
        trk_line = false,   -- the expanded track line
        trk_line_ctr = false, -- MAP CTR's track line and range scale
        wind = false,       -- the wind arrow
        wind_deg = 0,       -- the wind arrow's direction on the display
        -- the VOR mode
        vor_flag = false,   -- the VOR flag
        vor_dev = false,    -- the deviation bar and scale
        vor_crs = 0,        -- 0 none, 1 dashes, 2 the course and its pointer
        vor_ref = 0,        -- 0 none, 2 the frequency or identifier
        to_from = 0,        -- 0 none, 1 TO, 2 FROM
        vor_dme = 0,        -- 0 dashes, 1 the distance, 2 the DME flag
        -- the bearing pointers and the lower corner blocks, left and right
        ptr = {0, 0},       -- the pointer: 0 none, 1 VOR, 2 ADF
        brg = {0, 0},       -- its direction on the display, degrees
        rad = {0, 0},       -- the block: 0 none, 1 VOR, 2 ADF
        rad_flag = {false, false}, -- the receiver's flag instead of its name
        rad_dme = {0, 0},   -- the VOR block's DME: 0 dashes, 1 the distance, 2 the DME flag
        -- the POS switch
        pos_iru = {false, false, false}, -- the IRUs' positions
        pos_gps = false,    -- the GPS position
        pos_rad = {false, false}, -- the VOR L and R radials
        pos_rad_brg = {0, 0}, -- their direction on the display, degrees
        pos_rad_len = {0, 0}, -- their length, pixels
        pos_rad_tick = {false, false}, -- the tick mark at the DME distance (the end)
        pos_rad_radial = {0, 0}, -- the radial, 1 to 360
        -- the position trend vector's pieces: shown, middle (pixels from the
        -- airplane symbol, up the display's top), direction (degrees from
        -- the top) and the image's frame
        tv_show = {}, tv_x = {}, tv_y = {}, tv_rot = {}, tv_frame = {},
    }
end

-- the trend vector's pieces into o (tv_*): along an arc from the airplane
-- symbol, or straight below half a degree of bank; it starts along the
-- track, dir_deg from the display's top (0 track up; a 405's heading up
-- MAP: the drift)
local function arc_point(a, r, sign)
    if r == nil then return 0, a end
    return sign * r * (1 - math.cos(a / r)), r * math.sin(a / r)
end
function M.trend(o, on, gs_kt, roll_deg, range_nm, dir_deg, px_per_range)
    dir_deg = dir_deg or 0
    local cd, sd = math.cos(math.rad(dir_deg)), math.sin(math.rad(dir_deg))
    local segs = (range_nm <= 10 and 1) or (range_nm <= 20 and 2) or M.TV_SEGS
    local gs = math.max(0, gs_kt) * KT_MS
    local r, sign = nil, roll_deg < 0 and -1 or 1
    if math.abs(roll_deg) >= 0.5 and gs > 0 then r = gs * gs / (G * math.tan(math.rad(math.abs(roll_deg)))) end
    local seg = gs * M.TV_SEG_S                     -- metres a segment
    local px_m = (px_per_range or M.PX_PER_RANGE) / (range_nm * 1852)
    local n = 0
    for k = 0, M.TV_SEGS - 1 do
        local a0 = k * seg
        local step = seg * M.TV_DASH / M.TV_PIECES
        for j = 0, M.TV_PIECES - 1 do
            n = n + 1
            local x1, y1 = arc_point(a0 + j * step, r, sign)
            local x2, y2 = arc_point(a0 + (j + 1) * step, r, sign)
            local dx, dy = (x2 - x1) * px_m, (y2 - y1) * px_m
            local len = math.sqrt(dx * dx + dy * dy)
            o.tv_show[n] = on and k < segs and len >= M.TV_FRAME_PX / 2
            local mx, my = (x1 + x2) / 2 * px_m, (y1 + y2) / 2 * px_m
            o.tv_x[n], o.tv_y[n] = mx * cd + my * sd, my * cd - mx * sd
            o.tv_rot[n] = math.deg(math.atan2(dx, dy)) + dir_deg
            o.tv_frame[n] = math.max(0, math.min(M.TV_FRAMES - 1, math.floor(len / M.TV_FRAME_PX + 0.5) - 1))
        end
    end
end

function M.new()
    return {out = {side_out(), side_out()}, line_t = M.HDG_LINE_S, last_sel = nil, last_roll = nil,
        fmc_t = {0, 0}}
end

local function wrap(a) return (a + 180) % 360 - 180 end

-- a radial's length to the display's edge in its direction (degrees from
-- the display's top), centred or expanded
function M.edge_px(dir, center)
    if center then return M.RAD_CTR_PX end
    local d = wrap(dir)
    if math.abs(d) > 90 then return 0 end
    local s = math.abs(math.sin(math.rad(d)))
    local side = d < 0 and M.RAD_LEFT_PX or M.RAD_RIGHT_PX
    if s * M.RAD_ARC_PX > side then return side / s end
    return M.RAD_ARC_PX
end

-- the display's top (FCOM p.1109-1110): MAP track up on the 109 (PW; RR as
-- PW: an estimate) and the 570 (GE), `track_map` (a 405's heading up when
-- false); VOR and APP heading up; PLN north up (FCOM: true north; the stock
-- map and symbols are magnetic north up, kept until the heading
-- reference, step 5d)
function M.orientation(mode, hdg, trk, track_map)
    if mode == M.MAP and track_map then return trk end
    if mode == M.PLN then return 0 end
    return hdg
end

function M.update(s, inp, dt)
    dt = dt or 0
    -- the selected heading moved or the roll mode changed: the dashed line
    -- shows again for 10 s (the stock also restarted it on a roll mode change)
    if s.last_sel ~= nil and (inp.hdg_sel ~= s.last_sel or inp.roll_mode ~= s.last_roll) then s.line_t = 0 end
    s.last_sel, s.last_roll = inp.hdg_sel, inp.roll_mode
    s.line_t = s.line_t + dt
    local lnav_loc = inp.roll_mode >= 2 and inp.roll_mode <= 4
    for p = M.CAPT, M.FO do
        local i, o = inp.side[p], s.out[p]
        local mode = i.mode
        local track_map = inp.track_map
        -- (2026-11-05) PLAN's picture (FCOM p.1027-1029; before, the
        -- expanded MAP's rose turned north up with an empty box, the centre
        -- waypoint at the expanded airplane symbol unless CTR was on, as no
        -- figure has it): the range circles centred, no compass, no box, no
        -- wind arrow (p.1142: none in the LCD's PLAN; the 109's figure has
        -- none); the CRT's MAP top portion (track up on the 570) over the
        -- route north up from the expanded centre (p.1029's figure), its
        -- route's scale MAP's
        o.pln_style = mode == M.PLN and (inp.pln_crt and 2 or 1) or 0
        local pln_top = o.pln_style == 2
        o.centred = o.pln_style == 1 or (mode ~= M.PLN and i.center)
        o.up = M.orientation(pln_top and M.MAP or mode, i.hdg, i.trk, track_map)
        o.xp_mode = (mode == M.MAP and (track_map and M.XP_MAP or M.XP_APP)) or (mode == M.PLN and M.XP_PLN) or M.XP_APP
        -- the box at the top and the orientation's source: MAP and PLAN the
        -- track (the 109 and the 570, FCOM p.1141: TRK), else the heading
        -- (a 405: HDG in all modes); PLN's rose is fixed, north up. Failed,
        -- the flag at the top (FCOM p.1033-1034: TRK in the MAP modes, HDG
        -- in VOR and APP; a 405's HDG)
        local map_modes = mode == M.MAP or mode == M.PLN
        local by_trk = map_modes and track_map
        local circles = o.pln_style == 1
        o.box = circles and 0 or (by_trk and 2 or 1)
        o.rose = not circles and ((by_trk and i.trk_valid) or (not by_trk and i.hdg_valid))
        -- (2026-11-05) the circles' PLAN has no heading/track box (FCOM
        -- p.1142: all modes but PLAN; p.1027-1028's figures: the north
        -- arrow), so no TRK flag there either (before, an amber TRK at the
        -- top of PLAN until the IRS aligned: the user's report); the CRT's
        -- MAP top portion has MAP's box and flag (p.1029)
        o.trk_flag = by_trk and not i.trk_valid and not circles
        o.hdg_flag = not by_trk and not i.hdg_valid
        -- the map and vertical track flags: the FMC's map data (estimate:
        -- its position, which needs an IRU in NAV); the FMC the NAV source
        -- selector selects failed: VTK at once, MAP after MAP_FLAG_S, the
        -- active waypoint's ETA and distance gone (step 11d2b)
        s.fmc_t[p] = i.fmc_ok and 0 or s.fmc_t[p] + dt
        -- (2026-11-05) PLAN draws the route about the STEP point and needs no
        -- position (ATA31 p.34: flight planning on the ground and in the
        -- air): without an IRU in NAV only MAP flags; PLAN's flag (ATA31
        -- p.37) the FMC's failure only (estimate: when it shows is not in
        -- the sources). Before, MAP stayed in the middle of PLAN until the
        -- IRS aligned (the user's report)
        o.map_flag = (mode == M.MAP and not inp.map_valid) or (map_modes and s.fmc_t[p] >= M.MAP_FLAG_S)
        o.vtk_flag = mode == M.MAP and (not inp.map_valid or not i.fmc_ok)
        o.wpt_data = inp.map_valid and i.fmc_ok
        -- the current heading pointer (FCOM p.1142): MAP, MAP CTR, PLAN (the
        -- CRT's MAP top portion: the circles' PLAN has no compass); in VOR
        -- and APP it stays under the heading box (FCOM p.1024's figures)
        o.hdg_ptr = (mode ~= M.PLN or pln_top) and o.rose and i.hdg_valid
        o.hdg_ptr_pln = false
        -- the selected heading: all modes but PLAN (FCOM p.1142); on the
        -- expanded rose within HDG_BUG_ARC_DEG of the top (above), the
        -- centred rose all round
        local rel = ((inp.hdg_sel - o.up + 540) % 360) - 180
        local on_rose = i.center or math.abs(rel) <= M.HDG_BUG_ARC_DEG
        o.hdg_bug = mode ~= M.PLN and o.rose and on_rose
        o.hdg_line = o.hdg_bug and not (mode == M.MAP and lnav_loc and s.line_t >= M.HDG_LINE_S)
        -- the expanded track line (FCOM p.1143, 109): MAP; VOR and APP with
        -- WXR or TFC on (the stock's rule); with a track
        o.trk_line = not i.center and o.rose and i.trk_valid
            and (mode == M.MAP or ((mode == M.VOR or mode == M.APP) and (i.wxr or i.tfc)))
        -- MAP CTR's (FCOM p.1143; p.1009's figure: through the airplane
        -- symbol both ways to the rose, the half range marked each way)
        local ctr_map = mode == M.MAP and i.center
        o.trk_line_ctr = ctr_map and o.rose and i.trk_valid
        -- X-Plane's map range: the selected one; MAP CTR one up (its
        -- half scale), at 640 NM the panel's half-size map
        local k = #M.RANGES_NM - 1
        for n, r in ipairs(M.RANGES_NM) do
            if i.range_nm <= r then k = n - 1 break end
        end
        o.xp_half = ctr_map and k == #M.RANGES_NM - 1
        o.xp_range = (ctr_map and not o.xp_half) and k + 1 or k
        local ppr = ctr_map and M.CTR_PX_PER_RANGE or M.PX_PER_RANGE
        -- the wind arrow with respect to the display orientation (FCOM
        -- p.1142): where the wind blows to
        o.wind = i.tas > M.WIND_TAS_KT and inp.wind_kt > M.WIND_MIN_KT and o.rose
        o.wind_deg = wrap(inp.wind_from + 180 - o.up)

        -- the VOR mode (ATA34_1 p.356-369): a failed receiver (invalid
        -- bearing, frequency and course) shows the VOR flag and removes the
        -- deviation, the TO/FROM, the course and the frequency (p.360,
        -- p.366); autotuned, the course is dashed and its pointer, the
        -- deviation and the TO/FROM go (p.368-369); without the bearing (out
        -- of range: no computed data) the deviation and the TO/FROM go
        -- (p.358)
        o.vor_flag = i.vor_fail
        o.vor_crs = i.vor_fail and 0 or (i.vor_auto and 1 or 2)
        o.vor_ref = i.vor_fail and 0 or 2
        o.vor_dev = not i.vor_fail and not i.vor_auto and i.vor_rx
        o.to_from = o.vor_dev and i.vor_to_from or 0
        -- the DME as in APP (FCOM p.1033-1034)
        o.vor_dme = i.dme_fail and 2 or (i.vor_dme_rx and 1 or 0)

        -- the VOR/ADF switches (FCOM p.1040): VOR shows the VOR pointer,
        -- frequency or identifier and DME, ADF the ADF pointer and
        -- frequency or identifier, in all modes except PLAN (FCOM p.1144
        -- lists PLAN for the pointers and omits APP: p.1040 and p.1145, the
        -- blocks, followed); a failed receiver's flag in its block (FCOM
        -- p.1034), the pointer only with the bearing (ATA34_1 p.358) and
        -- the heading it is drawn from
        local shown = mode ~= M.PLN
        for k = 1, 2 do
            local sw = shown and i.sw[k] or M.SW_OFF
            local vor, adf = sw == M.SW_VOR, sw == M.SW_ADF
            local ok = (vor and inp.vor_ok[k]) or (adf and inp.adf_ok[k])
            local rx = (vor and inp.vor_brg_rx[k]) or (adf and inp.adf_brg_rx[k])
            o.rad[k] = sw
            o.rad_flag[k] = sw ~= M.SW_OFF and not ok
            o.rad_dme[k] = vor and (i.dme_fail and 2 or (inp.vor_dme_rx[k] and 1 or 0)) or 0
            o.ptr[k] = (ok and rx and o.rose and i.hdg_valid) and sw or M.SW_OFF
            -- the bearing from the side's heading, on the display's top
            o.brg[k] = wrap((adf and inp.adf_rel[k] or inp.vor_rel[k]) + i.hdg - o.up)
        end

        -- the POS switch (FCOM p.1040, p.1145, p.1150), in MAP and MAP CTR:
        -- the IRU positions (each IRU in NAV) and the GPS position, drawn
        -- relative to the FMC's position (here all three are X-Plane's
        -- position: at the airplane symbol); the VOR raw data radials from
        -- the airplane to the CDU-tuned VORs (VOR L and R, the bearing
        -- received, drawn from that side's heading) with the radial, to the
        -- DME distance and its tick mark, else to the display's edge
        local pos = i.pos and mode == M.MAP
        for k = 1, 3 do o.pos_iru[k] = pos and inp.iru_nav[k] end
        o.pos_gps = pos and inp.gps_ok
        for k = 1, 2 do
            local on = pos and inp.vor_ok[k] and inp.vor_brg_rx[k] and o.rose and i.hdg_valid
            local brg = inp.vor_rel[k] + i.hdg
            o.pos_rad_brg[k] = wrap(brg - o.up)
            local radial = math.floor((brg + 180) % 360 + 0.5)
            o.pos_rad_radial[k] = radial == 0 and 360 or radial
            local edge = M.edge_px(o.pos_rad_brg[k], i.center)
            local dme = inp.vor_dme_rx[k] and not i.dme_fail
            local dme_px = dme and inp.vor_dme_nm[k] * ppr / i.range_nm or math.huge
            o.pos_rad[k] = on and edge > 0
            o.pos_rad_len[k] = o.pos_rad[k] and math.min(dme_px, edge) or 0
            o.pos_rad_tick[k] = o.pos_rad[k] and dme and dme_px <= edge
        end
        -- the position trend vector (step 5e), along the track on the
        -- display (a 405's heading up MAP: turned by the drift)
        M.trend(o, mode == M.MAP and o.rose and i.trk_valid, inp.gs_kt, i.roll_deg, i.range_nm, wrap(i.trk - o.up), ppr)
    end
    return s.out
end

return M
