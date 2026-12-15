-- 747-400 GPWC's runway data base without X-Plane (2026-12-15, GAP NAV-62;
-- docs/overhaul/notes/ATA-34.md §31): the runways the terrain clearance
-- floor (TCF) and the look-ahead alerts' phases (B747.34.gpws_model.lua)
-- measure from. The GPWC's own data base holds the hard runways of 3,500 ft
-- and more (ATA34_2 p.197); here X-Plane's navigation data, as the FMC's
-- (Custom Data's when it has them, else Resources/default data):
-- earth_aptmeta.dat's airports, and the runways in the CIFP of each airport
-- within NEAR_NM (ARINC 424's runway records: the landing thresholds, their
-- elevations and displacements; the other end by its number + 18, L and R
-- swapped, as B747.68.navdb.lua's runway_length). Also the nearest airport
-- at any distance, its elevation the look-ahead's height reference beyond
-- the search (Honeywell's MK V and MK VII EGPWS Pilot's Guide Rev H p.29:
-- the look-down distance is "a function of the aircraft's altitude with
-- respect to the nearest or destination runway"). Estimates (no source): an
-- airport without a CIFP is a runway of unknown length at its reference
-- point, and so is a runway end without its other end (kept: so that the
-- TCF does not sound on the way to them); the search's radius and cadence;
-- the nearest airport by its reference point.
--
--   local R = B747_gpws_rwy                  -- in XTLua, after dofile
--   local R = dofile(".../B747.34.gpws_rwy.lua")   -- in the tests
--   local db = R.new(open)                   -- open(name): a file, or nil
--   R.step(db, lat, lon, now)                -- every frame: reads a little
--   local n = R.nearest(db, lat, lon, track) -- the nearest runways' distances

local M = setmetatable({}, {})   -- (a plain table assigned to a global becomes an XTLua namespace)
B747_gpws_rwy = M

M.MIN_LEN_FT = 3500     -- ATA34_2 p.197
M.NEAR_NM = 20          -- estimate: the airports searched within
M.SEARCH_S = 10         -- estimate: searched again every
M.MOVE_NM = 2           -- estimate: or after moving
M.LINES_FRAME = 1000    -- earth_aptmeta.dat's lines read a frame
-- (2026-12-16) over a runway: within this of its centre line the runway is
-- ahead whatever the bearing (estimate: half a 75 m runway and some 60 m
-- off its centre line). Past the threshold the nearest point is abeam, 90
-- degrees off the track: s114's landing lost the look-ahead's runway cap
-- there and had the warning
M.OVER_NM = 0.05
M.NM_FT = 6076.12
M.EARTH_NM = 3440.065

local rad, deg, sin, cos, sqrt, abs = math.rad, math.deg, math.sin, math.cos, math.sqrt, math.abs
local atan2, asin, huge = math.atan2, math.asin, math.huge

-- "N35481872" (degrees, minutes, seconds and hundredths) in degrees
function M.dms(s)
    local h, d, m, sec = (s or ""):match("^([NSEW])(%d+)(%d%d)(%d%d%d%d)$")
    if not h then return nil end
    local v = tonumber(d) + tonumber(m) / 60 + tonumber(sec) / 360000
    return (h == "S" or h == "W") and -v or v
end

-- the great circle distance in NM
function M.distance(lat1, lon1, lat2, lon2)
    local p1, p2 = rad(lat1), rad(lat2)
    local a = sin((p2 - p1) / 2) ^ 2 + cos(p1) * cos(p2) * sin(rad(lon2 - lon1) / 2) ^ 2
    return 2 * M.EARTH_NM * asin(math.min(1, sqrt(a)))
end

-- the initial true course from one point to another
local function course(lat1, lon1, lat2, lon2)
    local p1, p2, dl = rad(lat1), rad(lat2), rad(lon2 - lon1)
    return deg(atan2(sin(dl) * cos(p2), cos(p1) * sin(p2) - sin(p1) * cos(p2) * cos(dl))) % 360
end

-- the point d NM from (lat, lon) on the true course crs (flat: a few NM)
local function offset(lat, lon, crs, d)
    local c = rad(crs)
    return lat + d * cos(c) / 60, lon + d * sin(c) / (60 * cos(rad(lat)))
end

local OTHER_SIDE = {L = "R", R = "L", C = "C", T = "T", [""] = ""}

-- an airport's runways from its CIFP's lines (an iterator of strings): a
-- list of {lat1, lon1, lat2, lon2 (its ends, each threshold moved back by
-- its displacement), len_ft (0: unknown), elev (feet: the thresholds'
-- mean)}, the ones shorter than MIN_LEN_FT left out
function M.parse_runways(lines)
    local ends, order = {}, {}
    for line in lines do
        local rest = line:match("^RWY:(.*)$")
        if rest then
            -- RWY:RW16L,     ,      ,00135, ,ITM ,1,   ;N35481872,E140224119,0000;
            local head, la, lo, disp = rest:match("^([^;]*);([^,]*),([^,]*),([^;]*);")
            if head then
                local f = {}
                for v in (head .. ","):gmatch("([^,]*),") do f[#f + 1] = v:match("^%s*(.-)%s*$") end
                local lat, lon = M.dms(la), M.dms(lo)
                if f[1] and f[1] ~= "" and lat and lon and not ends[f[1]] then
                    ends[f[1]] = {lat = lat, lon = lon, elev = tonumber(f[4]) or 0,
                        disp = (tonumber(disp) or 0) / M.NM_FT}
                    order[#order + 1] = f[1]
                end
            end
        end
    end
    local list, done = {}, {}
    for _, id in ipairs(order) do
        if not done[id] then
            done[id] = true
            local e = ends[id]
            local num, side = id:match("^RW(%d%d)([LCRT]?)$")
            local oid = num and string.format("RW%02d%s", (tonumber(num) + 17) % 36 + 1, OTHER_SIDE[side])
            local o = oid and not done[oid] and ends[oid]
            if o then
                done[oid] = true
                local crs = course(e.lat, e.lon, o.lat, o.lon)
                local lat1, lon1 = offset(e.lat, e.lon, crs + 180, e.disp)
                local lat2, lon2 = offset(o.lat, o.lon, crs, o.disp)
                local len = (M.distance(e.lat, e.lon, o.lat, o.lon) + e.disp + o.disp) * M.NM_FT
                if len >= M.MIN_LEN_FT then
                    list[#list + 1] = {lat1 = lat1, lon1 = lon1, lat2 = lat2, lon2 = lon2, len_ft = len,
                        elev = (e.elev + o.elev) / 2}
                end
            else
                list[#list + 1] = {lat1 = e.lat, lon1 = e.lon, lat2 = e.lat, lon2 = e.lon, len_ft = 0, elev = e.elev}
            end
        end
    end
    return list
end

function M.new(open)
    return {
        open = open,
        icao = {}, lat = {}, lon = {}, elev = {}, n = 0,    -- the airports
        file = nil, loaded = false, failed = false,
        cache = {},             -- ICAO -> its runways
        pending = nil, pending_i = 1, building = nil,       -- a search under way
        search_t = nil, search_lat = 0, search_lon = 0,
        near = {},              -- the runways of the airports within NEAR_NM
        far_k = nil,            -- the nearest airport at any distance (its index)
        ready = false,          -- a search done
    }
end

-- earth_aptmeta.dat, LINES_FRAME lines a call
local function read_airports(db)
    if not db.file then
        db.file = db.open("earth_aptmeta.dat")
        if not db.file then db.loaded, db.failed = true, true; return end
    end
    for _ = 1, M.LINES_FRAME do
        local l = db.file:read("*l")
        if not l then
            db.file:close()
            db.file, db.loaded = nil, true
            return
        end
        -- "RJAA RJ  35.765277778  140.385555556   135 C 13100 I 14000 FL140";
        -- a three-character identifier a space in (" 00C K2  37.203177778 ...":
        -- about 2,700 of them, with 2,525 CIFPs, in the 2611 cycle)
        local icao, lat, lon, elev = l:match("^%s*(%S+)%s+%S+%s+(%S+)%s+(%S+)%s+(%S+)")
        lat, lon = tonumber(lat), tonumber(lon)
        if lat and lon then
            local n = db.n + 1
            db.n = n
            db.icao[n], db.lat[n], db.lon[n], db.elev[n] = icao, lat, lon, tonumber(elev) or 0
        end
    end
end

-- an airport's runways, its CIFP read once
local function airport_runways(db, k)
    local icao = db.icao[k]
    local list = db.cache[icao]
    if list then return list end
    local f = db.open("CIFP/" .. icao .. ".dat")
    if f then
        list = M.parse_runways(f:lines())
        f:close()
    else
        list = {{lat1 = db.lat[k], lon1 = db.lon[k], lat2 = db.lat[k], lon2 = db.lon[k], len_ft = 0,
            elev = db.elev[k]}}
    end
    db.cache[icao] = list
    return list
end

-- a frame's work: the airports' file a little at a time; then every
-- SEARCH_S (or after MOVE_NM) the airports within NEAR_NM, their runways
-- (the ones read before at once, a CIFP file a call)
function M.step(db, lat, lon, now)
    if not db.loaded then read_airports(db); return end
    if db.failed then return end
    if not db.pending then
        if db.search_t and now - db.search_t < M.SEARCH_S
            and M.distance(lat, lon, db.search_lat, db.search_lon) < M.MOVE_NM then return end
        db.search_t, db.search_lat, db.search_lon = now, lat, lon
        local p, dlat = {}, M.NEAR_NM / 60
        local cl = cos(rad(lat))
        local dlon = dlat / math.max(0.01, cl)
        local far_k, far_d2 = nil, huge
        for k = 1, db.n do
            local a = db.lat[k]
            local o = abs(db.lon[k] - lon)
            if o > 180 then o = 360 - o end
            -- the nearest at any distance: in degrees of latitude, flat
            local dy, dx = a - lat, o * cl
            local d2 = dy * dy + dx * dx
            if d2 < far_d2 then far_k, far_d2 = k, d2 end
            if abs(dy) <= dlat and o <= dlon and M.distance(lat, lon, a, db.lon[k]) <= M.NEAR_NM then
                p[#p + 1] = k
            end
        end
        db.far_k = far_k
        db.pending, db.pending_i, db.building = p, 1, {}
    end
    local read = false
    while db.pending_i <= #db.pending do
        local k = db.pending[db.pending_i]
        if not db.cache[db.icao[k]] then
            if read then return end
            read = true
        end
        for _, r in ipairs(airport_runways(db, k)) do db.building[#db.building + 1] = r end
        db.pending_i = db.pending_i + 1
    end
    db.near, db.pending, db.building, db.ready = db.building, nil, nil, true
end

-- the nearest runways from (lat, lon) flying the true track `track`, in
-- `out` (a table kept): found (any runway near), seg_nm (to the nearest
-- runway's nearest point) and that runway's elev (feet) and ahead (the
-- point within 90 degrees of the track, or the airplane over the runway:
-- within OVER_NM of its centre line), tcf_nm (the
-- least distance to a runway's centre less half its length: the TCF's);
-- apt_found and apt_elev (feet): the nearest airport at any distance, as
-- the last search found it
function M.nearest(db, lat, lon, track, out)
    out = out or {}
    out.found, out.seg_nm, out.elev, out.ahead, out.tcf_nm = false, huge, 0, false, huge
    local k = db.ready and db.far_k or nil
    out.apt_found, out.apt_elev = k ~= nil, k and db.elev[k] or 0
    local cl = cos(rad(lat))
    for _, r in ipairs(db.near) do
        -- a plane in NM about the airplane (x east, y north)
        local d1, d2 = r.lon1 - lon, r.lon2 - lon
        if d1 > 180 then d1 = d1 - 360 elseif d1 < -180 then d1 = d1 + 360 end
        if d2 > 180 then d2 = d2 - 360 elseif d2 < -180 then d2 = d2 + 360 end
        local x1, y1 = d1 * 60 * cl, (r.lat1 - lat) * 60
        local x2, y2 = d2 * 60 * cl, (r.lat2 - lat) * 60
        local dx, dy = x2 - x1, y2 - y1
        local l2 = dx * dx + dy * dy
        local u = l2 > 0 and math.max(0, math.min(1, -(x1 * dx + y1 * dy) / l2)) or 0
        local px, py = x1 + u * dx, y1 + u * dy
        local seg = sqrt(px * px + py * py)
        if seg < out.seg_nm then
            out.seg_nm, out.elev = seg, r.elev
            out.ahead = seg < M.OVER_NM or abs((deg(atan2(px, py)) - track + 540) % 360 - 180) < 90
        end
        local cx, cy = (x1 + x2) / 2, (y1 + y2) / 2
        local tcf = sqrt(cx * cx + cy * cy) - r.len_ft / M.NM_FT / 2
        if tcf < out.tcf_nm then out.tcf_nm = tcf end
        out.found = true
    end
    return out
end

return M
