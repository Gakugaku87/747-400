-- 747-400 ILS receivers' signal in space without X-Plane (2026-12-15, the
-- user's 「ILS に進む」): where the localizer and glide slope of the station a
-- receiver is tuned to are received, by the coverage the ILS standard
-- requires (ICAO Annex 10 Vol I, 5th edition, Amendment 74; an external
-- standard, not in _ref), over X-Plane's own (its localizer only within
-- about 19.4 degrees of the course, its needle coming from 0 as that signal
-- comes back, its glide slope with no limit in azimuth). Logic, sources and
-- measurements: docs/overhaul/notes/ATA-34.md §26.
--
-- In front of the localizer antenna (within BACK_DEG of the front course):
--   the localizer (3.1.3.3.1, 3.1.3.7.4): within 10 degrees of the front
--     course to 25 NM, X-Plane's signal and needle; from 10 to 35 degrees to
--     17 NM, the needle full scale (the standard's DDM there is past full
--     scale), X-Plane's signal or not; none elsewhere (coverage outside 35
--     degrees is only "if provided": none assumed, estimate). The standard's
--     distances are its minimum; taken as the limit (estimate).
--   the glide slope (3.1.5.3.1): within 8 degrees of the course, seen from
--     the localizer antenna (estimate: seen from the glide slope antenna,
--     beside the runway, the sector would close over the threshold);
--     X-Plane's distance and heights (the standard's 10 NM is a minimum
--     made longer for the procedure; its false paths above are real).
-- Behind it: X-Plane's localizer as it is, the back course (the standard
--   leaves it to the station; the standby display's B/CRS uses it: FCOM
--   p.1049, p.1054); no glide slope (its coverage is in front, 3.1.5.3.1;
--   X-Plane's has no limit: in s509, 2026-12-15, the AFDS captured it 3.3 NM
--   behind 16R's localizer).
-- Acquisition: after a loss of LOSS_S or more, or a new frequency, a signal
--   is used ACQ_S after it is there (X-Plane's needle comes from 0 to its
--   value with a time constant of about 0.25 s: 2.47 of 2.5 dots after 1.1 s,
--   measured 2026-11-25; estimate). Shorter losses (X-Plane's flags flicker)
--   do not wait: the AFDS confirms a loss over 1 s.
--
--   local R = B747_ils_rx_model             -- in XTLua, after dofile
--   local R = dofile(".../B747.34.ils_rx_model.lua")   -- in the tests
--   local s = R.new()                       -- one per receiver (NAV 1, NAV 2)
--   local inp = R.inputs()                  -- fill it every frame
--   local out = R.update(s, inp, t)         -- t: X-Plane's clock, seconds
--   out.loc_lost  no localizer here, whatever X-Plane shows
--   out.loc_full  -1 or 1: the needle full scale to X-Plane's minus or plus
--                 side, valid without X-Plane's signal; 0 X-Plane's needle
--   out.gs_lost   no glide slope here, whatever X-Plane shows
--   out.off, out.dist  the airplane seen from the localizer antenna: degrees
--                 off the front course (plus left of it, as X-Plane's dots),
--                 NM; 0 and -1 with no station

local M = setmetatable({}, {})
B747_ils_rx_model = M

M.LOC_NARROW_DEG, M.LOC_NARROW_NM = 10, 25  -- 3.1.3.3.1 a)
M.LOC_WIDE_DEG, M.LOC_WIDE_NM = 35, 17      -- 3.1.3.3.1 b)
M.BACK_DEG = 90                             -- beyond: behind the antenna
M.GS_AZ_DEG = 8                             -- 3.1.5.3.1
M.LOSS_S, M.ACQ_S = 1.0, 1.5                -- estimate
M.NM_PER_RAD = 3440.065

local D2R = math.pi / 180

function M.inputs()
    return {
        xp_loc = false,     -- X-Plane's localizer signal (navN_display_horizontal)
        xp_gs = false,      -- X-Plane's glide slope (navN_display_vertical, no navN_flag_glideslope)
        xp_on = true,       -- X-Plane's receiver powered and not failed
        freq = 0,           -- the receiver's frequency (10 kHz)
        stn = false,        -- the station on that frequency known (the FMS bridge's)
        stn_lat = 0, stn_lon = 0,   -- its antenna, degrees
        stn_crs = 0,        -- its front course, degrees true
        lat = 0, lon = 0,   -- the airplane, degrees
    }
end

local function signal()
    return {up = false, down_at = -math.huge, wait = -math.huge}
end

function M.new()
    return {
        loc = signal(), gs = signal(),
        freq = false, tuned_wait = -math.huge,
        out = {loc_lost = false, loc_full = 0, gs_lost = false, off = 0, dist = -1},
    }
end

-- the bearing (degrees true, [0, 360)) and distance (NM) from 1 to 2
function M.bearing_dist(lat1, lon1, lat2, lon2)
    local p1, p2, dl = lat1 * D2R, lat2 * D2R, (lon2 - lon1) * D2R
    local b = math.atan2(math.sin(dl) * math.cos(p2),
        math.cos(p1) * math.sin(p2) - math.sin(p1) * math.cos(p2) * math.cos(dl)) / D2R
    local sp, sl = math.sin((p2 - p1) / 2), math.sin(dl / 2)
    local a = math.min(1, sp * sp + math.cos(p1) * math.cos(p2) * sl * sl)
    return b % 360, 2 * M.NM_PER_RAD * math.asin(math.sqrt(a))
end

-- the airplane's angle off the front course seen from the antenna, degrees
-- in [-180, 180) (plus: left of the course), and its distance (NM)
function M.geometry(lat, lon, stn_lat, stn_lon, crs)
    local brg, dist = M.bearing_dist(stn_lat, stn_lon, lat, lon)
    -- the bearing less the course's reciprocal (crs + 180), in [-180, 180)
    return (brg - crs) % 360 - 180, dist
end

-- X-Plane's signal `up` at t through the acquisition: true when usable
local function acquire(a, up, t)
    if up and not a.up then
        if t - a.down_at >= M.LOSS_S then a.wait = t + M.ACQ_S end
    elseif a.up and not up then
        a.down_at = t
    end
    a.up = up
    return up and t >= a.wait
end

function M.update(s, inp, t)
    if inp.freq ~= s.freq then
        if s.freq then s.tuned_wait = t + M.ACQ_S end
        s.freq = inp.freq
    end
    local tuned = t >= s.tuned_wait
    local loc_ok = acquire(s.loc, inp.xp_loc, t) and tuned
    local gs_ok = acquire(s.gs, inp.xp_gs, t) and tuned
    local out = s.out
    out.loc_full = 0
    if not inp.stn then
        out.loc_lost, out.gs_lost, out.off, out.dist = not loc_ok, not gs_ok, 0, -1
        return out
    end
    local off, dist = M.geometry(inp.lat, inp.lon, inp.stn_lat, inp.stn_lon, inp.stn_crs)
    out.off, out.dist = off, dist
    local a = math.abs(off)
    if a > M.BACK_DEG then
        out.loc_lost, out.gs_lost = not loc_ok, true
        return out
    end
    out.gs_lost = not (gs_ok and a <= M.GS_AZ_DEG)
    if a <= M.LOC_NARROW_DEG then
        out.loc_lost = not (loc_ok and dist <= M.LOC_NARROW_NM)
    elseif a <= M.LOC_WIDE_DEG and dist <= M.LOC_WIDE_NM and tuned and inp.xp_on then
        out.loc_lost = false
        out.loc_full = off > 0 and 1 or -1
    else
        out.loc_lost = true
    end
    return out
end

return M
