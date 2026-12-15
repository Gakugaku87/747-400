-- Run from the repository root with LuaJIT: luajit tests/nav/gpws_rwy_test.lua
-- (2026-12-15, GAP NAV-62) the GPWC's runway data base without X-Plane
-- (plugins/xtlua/scripts/B747.34.xt.nav/B747.34.gpws_rwy.lua; notes/
-- ATA-34.md §31): the CIFP's runway records (the ends paired, the
-- displaced thresholds, the runways shorter than 3,500 ft left out: ATA34_2
-- p.197), earth_aptmeta.dat read a little at a time, the airports within
-- 20 NM searched every 10 s or 2 NM, the CIFPs read once, an airport
-- without one at its reference point, the nearest runway's distances, the
-- nearest airport at any distance (its elevation: the look-ahead's height
-- reference beyond the search). The test navigation data:
-- tests/fms/data/navdb.
local T = dofile("tests/lib/check.lua")("gpws_rwy")
local R = dofile("plugins/xtlua/scripts/B747.34.xt.nav/B747.34.gpws_rwy.lua")

local function lines(t)
    local i = 0
    return function() i = i + 1 return t[i] end
end
-- the point d NM from (lat, lon) on the true course crs (the sphere)
local function dest(lat, lon, crs, d)
    local p, l, c, a = math.rad(lat), math.rad(lon), math.rad(crs), d / R.EARTH_NM
    local p2 = math.asin(math.sin(p) * math.cos(a) + math.cos(p) * math.sin(a) * math.cos(c))
    local l2 = l + math.atan2(math.sin(c) * math.sin(a) * math.cos(p), math.cos(a) - math.sin(p) * math.sin(p2))
    return math.deg(p2), math.deg(l2)
end
local function course(lat1, lon1, lat2, lon2)
    local p1, p2, dl = math.rad(lat1), math.rad(lat2), math.rad(lon2 - lon1)
    return math.deg(math.atan2(math.sin(dl) * math.cos(p2),
        math.cos(p1) * math.sin(p2) - math.sin(p1) * math.cos(p2) * math.cos(dl))) % 360
end

-- positions and distances
T.near(R.dms("N35481872"), 35 + 48 / 60 + 18.72 / 3600, 1e-9, "N35481872: 35 48 18.72")
T.near(R.dms("W075003000"), -(75 + 30 / 3600), 1e-9, "W075003000: west negative")
T.equal(R.dms("RW16L"), nil, "not a position")
T.near(R.distance(35, 140, 36, 140), 60.04, 0.01, "a degree of latitude: 60 NM")

-- the CIFP's runways
local t16 = {lat = R.dms("N35003600"), lon = R.dms("E140001800")}
local t34 = {lat = R.dms("N34590000"), lon = R.dms("E140010000")}
local list = R.parse_runways(lines({
    "APPCH:010,A,I16R,IZA,RW16R,ZZ,P,G,GY M,,,,IF,...;",
    "RWY:RW16R,     ,      ,00100, ,IZA ,3,   ;N35003600,E140001800,0000;",
    "RWY:RW34L,     ,      ,00098, ,    , ,   ;N34590000,E140010000,0500;\r",
    "RWY:RW09,     ,      ,00050, ,    , ,   ;N36000000,E140570000,0000;",
    "RWY:RW05,     ,      ,00010, ,    , ,   ;N36100000,E140000000,0000;",
    "RWY:RW23,     ,      ,00010, ,    , ,   ;N36101000,E140001000,0000;",
}))
T.equal(#list, 2, "16R/34L paired, 09 alone; 05/23 (1,300 ft) left out (3,500 ft: ATA34_2 p.197)")
local r = list[1]
local d_thr = R.distance(t16.lat, t16.lon, t34.lat, t34.lon)
T.near(r.len_ft, d_thr * R.NM_FT + 500, 1, "16R/34L: the thresholds' distance and 34L's 500 ft displacement")
T.near(R.distance(r.lat1, r.lon1, r.lat2, r.lon2) * R.NM_FT, r.len_ft, 2, "its ends that far apart")
T.near(R.distance(r.lat2, r.lon2, t34.lat, t34.lon) * R.NM_FT, 500, 1, "34L's end 500 ft behind its threshold")
T.check(r.lat2 < t34.lat, "away from 16R (south)")
T.near(R.distance(r.lat1, r.lon1, t16.lat, t16.lon), 0, 1e-9, "16R's end at its threshold (no displacement)")
T.equal(r.elev, 99, "the thresholds' mean elevation")
T.check(list[2].len_ft == 0 and list[2].lat1 == list[2].lat2 and list[2].elev == 50,
    "09 without 27: a point of unknown length, kept (estimate)")
local t = R.parse_runways(lines({
    "RWY:RW08T,     ,      ,00010, ,    , ,   ;N36000000,E140000000,0000;",
    "RWY:RW26T,     ,      ,00012, ,    , ,   ;N36000000,E140020000,0000;",
    "RWY:RW36C,     ,      ,00020, ,    , ,   ;N36000000,E141000000,0000;",
    "RWY:RW18C,     ,      ,00020, ,    , ,   ;N36010000,E141000000,0000;",
}))
T.check(#t == 2 and t[1].len_ft > 9000 and t[2].len_ft > 6000, "08T/26T and 36C/18C paired (+18; T, C as they are)")

-- the data base: tests/fms/data/navdb (ZZAA 35N 140E: 16R/34L; ZZBB
-- 36N 141E: 09 alone; ZZSS)
local opened = {}
local hide = {}
local function opener(name)
    opened[name] = (opened[name] or 0) + 1
    if hide[name] then return nil end
    return io.open("tests/fms/data/navdb/" .. name, "rb")
end
local db = R.new(opener)
R.step(db, 35.0, 140.1, 0)
T.check(db.loaded and not db.failed and db.n == 3, "earth_aptmeta.dat read: 3 airports")
T.check(not db.ready, "no search yet")
T.check(not R.nearest(db, 35.0, 140.1, 0).apt_found, "no search yet: no nearest airport")
R.step(db, 35.0, 140.1, 0)
T.check(db.ready and #db.near == 1 and opened["CIFP/ZZAA.dat"] == 1, "ZZAA within 20 NM: its CIFP read, 16R/34L")
T.equal(opened["CIFP/ZZBB.dat"], nil, "ZZBB (73 NM): not read")
-- 5 NM out on 34L's extended centre line, flying north
local la, lo = dest(t34.lat, t34.lon, course(t16.lat, t16.lon, t34.lat, t34.lon), 5)
local n = R.nearest(db, la, lo, 340)
T.check(n.found, "a runway near")
T.near(n.seg_nm, 5 - 500 / R.NM_FT, 0.01, "5 NM from 34L's threshold: 4.92 NM from its end (displaced 500 ft)")
T.check(n.ahead, "flying toward it: ahead")
T.near(n.tcf_nm, n.seg_nm, 0.01, "the TCF's: its centre less half its length, the same here")
T.equal(n.elev, 99, "its elevation")
R.nearest(db, la, lo, 160, n)
T.check(not n.ahead, "flying away: not ahead")
-- abeam the runway's middle, 3 NM east
local cla, clo = (r.lat1 + r.lat2) / 2, (r.lon1 + r.lon2) / 2
la, lo = dest(cla, clo, course(t34.lat, t34.lon, t16.lat, t16.lon) + 90, 3)
R.nearest(db, la, lo, 0, n)
T.near(n.seg_nm, 3, 0.01, "3 NM abeam its middle: 3 NM")
T.near(n.tcf_nm, 3 - r.len_ft / R.NM_FT / 2, 0.01, "the TCF's: 3 NM less half its length")
-- over the runway
R.nearest(db, cla, clo, 0, n)
T.check(n.seg_nm < 0.01 and n.ahead, "over the runway: 0, ahead")
-- (2026-12-16) over it beside its centre line, flying along it: the nearest
-- point abeam, 90 degrees off the track, and still ahead (s114's landing
-- lost the look-ahead's runway cap past the threshold)
local rcrs = course(t34.lat, t34.lon, t16.lat, t16.lon)
la, lo = dest(cla, clo, rcrs + 90, 30 / R.NM_FT)
R.nearest(db, la, lo, rcrs, n)
T.check(n.seg_nm > 0.004 and n.ahead, "30 ft beside its centre line, flying along it: ahead")
la, lo = dest(cla, clo, rcrs - 90, 250 / R.NM_FT)
R.nearest(db, la, lo, rcrs + 180, n)
T.check(n.ahead, "250 ft the other side, flying the other way: ahead (within OVER_NM)")
la, lo = dest(cla, clo, rcrs + 90, 0.2)
R.nearest(db, la, lo, rcrs, n)
T.check(not n.ahead, "0.2 NM beside it, flying along it: not ahead (abeam)")
-- just past its threshold on the centre line (34L's end 500 ft behind it)
la, lo = dest(t34.lat, t34.lon, rcrs, 0.02)
R.nearest(db, la, lo, rcrs, n)
T.check(n.ahead, "landing on 34L, 0.02 NM past its threshold: ahead")

-- the search's cadence
R.step(db, 35.0, 140.1, 5)
T.equal(db.search_t, 0, "5 s later, not moved: no new search")
R.step(db, 35.0, 140.1, 10)
T.check(db.search_t == 10 and db.ready, "10 s: searched again")
T.equal(opened["CIFP/ZZAA.dat"], 1, "its CIFP not read again (kept)")
R.step(db, 35.0, 140.15, 11)
T.equal(db.search_t, 11, "2.5 NM on: searched again")
-- far from all: none near
R.step(db, 30.0, 130.0, 12)
R.nearest(db, 30.0, 130.0, 0, n)
T.check(db.ready and not n.found and n.tcf_nm == math.huge, "no airport within 20 NM: no runway")
-- the nearest airport at any distance (the look-ahead's height reference:
-- Honeywell p.29)
T.check(n.apt_found and n.apt_elev == 100, "600 NM away: ZZAA the nearest airport, 100 ft (ZZBB 676 NM)")
R.step(db, 35.0, 142.0, 13)
R.nearest(db, 35.0, 142.0, 0, n)
T.check(not n.found and n.apt_found and n.apt_elev == 50, "east of both: ZZBB (78 NM) the nearest, 50 ft (ZZAA 98 NM)")
R.step(db, 35.0, 140.1, 14)
R.nearest(db, 35.0, 140.1, 0, n)
T.check(n.found and n.apt_elev == 100, "back near ZZAA: it again")
-- ZZBB without its CIFP: its reference point
local db2 = R.new(opener)
hide["CIFP/ZZBB.dat"] = true
for i = 1, 3 do R.step(db2, 36.0, 141.1, i * 0.02) end
R.nearest(db2, 36.0, 141.1, 270, n)
T.check(db2.ready and n.found and n.elev == 50, "ZZBB without a CIFP: a runway at its reference point (estimate)")
T.near(n.seg_nm, R.distance(36.0, 141.1, 36.0, 141.0), 0.01, "its distance")
T.near(n.tcf_nm, n.seg_nm, 1e-6, "of unknown length: the TCF's from the point")
-- one CIFP a frame
hide = {}
local db3 = R.new(function(name)
    if name == "earth_aptmeta.dat" then
        local lines3 = {"ZZAA ZZ 35.0 140.0 100 C", "ZZCC ZZ 35.1 140.0 10 C", "ZZDD ZZ 35.0 140.1 20 C"}
        local i = 0
        return {read = function() i = i + 1 return lines3[i] end, close = function() end}
    end
    return opener(name)
end)
R.step(db3, 35.05, 140.05, 0)
R.step(db3, 35.05, 140.05, 0)
T.check(not db3.ready and db3.pending_i == 2, "three airports near: one file a frame (ZZAA)")
R.step(db3, 35.05, 140.05, 0.02)
R.step(db3, 35.05, 140.05, 0.04)
T.check(db3.ready and #db3.near == 3, "three frames: 16R/34L and the two without a CIFP")
-- a three-character identifier is written a space in (the 2611 cycle's
-- " 00C K2  37.203177778 -107.869194444  6684 C ...": about 2,700 airports)
local db5 = R.new(function(name)
    if name == "earth_aptmeta.dat" then
        local lines5 = {"I", "", " ZZE ZZ  35.200000000  140.300000000    77 C  5000 0 18000 FL180",
            "ZZAA ZZ  35.000000000  140.000000000   100 C 12000 I 14000 FL140", "99"}
        local i = 0
        return {read = function() i = i + 1 return lines5[i] end, close = function() end}
    end
    return opener(name)
end)
R.step(db5, 35.2, 140.3, 0)
T.check(db5.loaded and db5.n == 2, "a three-character identifier a space in: read (2 airports)")
T.check(db5.icao[1] == "ZZE" and db5.lat[1] == 35.2 and db5.lon[1] == 140.3 and db5.elev[1] == 77,
    "its identifier, position and elevation")
-- no airports' file: never ready (no TCF on an empty data base)
local db4 = R.new(function() return nil end)
for i = 1, 3 do R.step(db4, 35.0, 140.0, i) end
T.check(db4.failed and not db4.ready, "no earth_aptmeta.dat: failed, never ready")
T.done()
