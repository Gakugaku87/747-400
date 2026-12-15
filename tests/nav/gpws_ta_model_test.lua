-- Run from the repository root with LuaJIT: luajit tests/nav/gpws_ta_model_test.lua
-- (2026-12-15, GAP NAV-62) the GPWS model's look-ahead terrain alerts and
-- terrain clearance floor without X-Plane (plugins/xtlua/scripts/
-- B747.34.xt.nav/B747.34.gpws_model.lua; notes/ATA-34.md §31): the caution
-- within the RTC of the path 60 s ahead (8 NM at most), the warning at the
-- path 30 s ahead (4 NM at most), the RTC by phase and the descent, the
-- slope of the path, the runway's cap, the inhibits, the hold, the floors
-- for the NDs' solid terrain, the lights and voices (FCOM p.1573), the
-- NDs' message beside the PWS's; the TCF's envelope, its voice again for
-- each 20 % of radio altitude lost, its inhibits (ATA34_2 p.197-198;
-- Honeywell p.26-27). The GPWS's other modes: gpws_model_test.lua.
local T = dofile("tests/lib/check.lua")("gpws_ta_model")
local G = dofile("plugins/xtlua/scripts/B747.34.xt.nav/B747.34.gpws_model.lua")

local DT = 0.1
local s, inp, out
local function flat(ft) for k = 1, 40 do inp.ta_profile[k] = ft end end
local function hill(ft, k1, k2) for k = k1, k2 do inp.ta_profile[k] = ft end end
local function run(seconds, step)
    for _ = 1, math.floor(seconds / DT + 0.5) do
        if step then step() end
        out = G.update(s, inp, DT)
    end
end
-- in the air at alt (ft MSL) and gs kt, level, the radio altitude ra (2,500
-- ft), far from runways (the data base searched), terrain 3,000 ft below
local function fresh(alt, gs, ra)
    s, inp = G.new(), G.inputs()
    inp.ra, inp.ra_valid = ra or 2500, true
    inp.vs, inp.vs_valid = 0, true
    inp.alt, inp.alt_valid = alt, true
    inp.cas, inp.cas_valid = 250, true
    inp.roll_valid = true
    inp.relay_air = true
    inp.gs = gs or 300
    inp.ta_valid, inp.ta_bin_nm, inp.ta_off_nm = true, 0.25, 0
    inp.rwy_ready, inp.rwy_found = true, false
    flat(alt - 3000)
    out = G.update(s, inp, DT)
    run(2)
end

-- level en route at 10,000 ft, 300 kt: 60 s = 5 NM (bins 1-20), 30 s = 2.5 NM
fresh(10000)
T.equal(out.ta, G.TA_NONE, "terrain 3,000 ft below: no alert")
T.check(out.ta_floor_c[1] == G.TA_NO_FLOOR and out.ta_floor_w[1] == G.TA_NO_FLOOR, "no floors without an alert")
hill(9200, 1, 40)
run(0.2)
T.equal(out.ta, G.TA_NONE, "800 ft below: none (en route, level: 700 ft)")
hill(9400, 18, 20)
run(0.2)
T.equal(out.ta, G.TA_CAUTION, "600 ft below 4.25-5 NM ahead: the caution (40-60 s: FCOM p.1573)")
T.check(out.gnd_prox_light and not out.pull_up and not out.warning, "the GND PROX light only")
T.equal(out.voice, G.V_NONE, "no voice (no CAUTION TERRAIN recording)")
T.check(out.nd_alert == G.ND_WS_AMBER and out.nd_terrain, "amber TERRAIN on the NDs")
T.check(out.alert, "an alert (TCAS)")
T.equal(out.ta_floor_c[1], 9300, "the caution's floor: the path less 700 ft")
T.equal(out.ta_floor_c[20], 9300, "to 5 NM")
T.equal(out.ta_floor_c[21], G.TA_NO_FLOOR, "none beyond")
T.equal(out.ta_floor_w[1], G.TA_NO_FLOOR, "no warning floors with the caution")
hill(9200, 18, 20)
hill(9400, 21, 24)
run(2.5)
T.equal(out.ta, G.TA_NONE, "beyond 5 NM: none (after the 2 s hold)")
inp.gs = 480
run(0.2)
T.equal(out.ta, G.TA_CAUTION, "at 480 kt 60 s is 8 NM: the caution")
hill(9200, 21, 24)
hill(9400, 33, 34)
inp.gs = 600
run(2.5)
T.equal(out.ta, G.TA_NONE, "at 600 kt beyond 8 NM: none (8 NM at most: estimate)")

-- the warning: terrain at the path within 30 s (4 NM at most)
fresh(10000)
hill(10050, 9, 10)
run(0.2)
T.equal(out.ta, G.TA_WARNING, "above the path 2-2.5 NM ahead: the warning (20-30 s)")
T.check(out.pull_up and out.warning, "PULL UP on the PFDs, the master WARNING")
T.check(not out.gnd_prox_light, "no GND PROX light (FCOM p.1573 gives it to the caution)")
T.check(out.nd_alert == G.ND_WS_RED and out.nd_terrain, "red TERRAIN on the NDs")
T.equal(out.voice, G.V_TERRAIN, "TERRAIN, TERRAIN")
T.equal(out.ta_floor_w[10], 10000, "the warning's floor: the path")
T.equal(out.ta_floor_c[10], 9300, "the caution's floor kept (amber below the red)")
T.equal(out.ta_floor_w[11], G.TA_NO_FLOOR, "no warning floor beyond 2.5 NM")
run(3)
T.equal(out.voice, G.V_PULL_UP, "then PULL UP")
hill(9000, 9, 10)
hill(10050, 11, 12)
run(2.5)
T.equal(out.ta, G.TA_CAUTION, "above the path only beyond 2.5 NM: the caution")
inp.gs = 600
run(0.2)
T.equal(out.ta, G.TA_WARNING, "at 600 kt (30 s: 5 NM): the warning")
hill(9000, 11, 12)
hill(10050, 17, 18)
run(2.5)
T.equal(out.ta, G.TA_CAUTION, "beyond 4 NM at 600 kt: the caution only (Honeywell p.30)")

-- the path's slope (vertical speed over ground speed)
fresh(10000)
inp.vs = -6000                          -- 1,200 ft a NM down at 300 kt
run(8)
hill(8000, 1, 40)
run(0.2)
T.equal(out.ta, G.TA_WARNING, "6,000 fpm down toward terrain 2,000 ft below: the warning (the path below it 1.7 NM on)")
fresh(10000)
inp.vs = -3000                          -- 600 ft a NM
run(8)
hill(8000, 1, 40)
run(0.2)
T.equal(out.ta, G.TA_CAUTION, "3,000 fpm down: the caution only (at the terrain 3.3 NM on)")
T.near(out.ta_floor_c[1], 10000 - 0.25 * 600 - 500, 1, "the floor: the path at the bin's far end less 500 ft (descending)")
fresh(10000)
inp.vs = 3000                           -- 600 ft a NM up
run(8)
hill(10400, 9, 40)
run(0.2)
T.equal(out.ta, G.TA_NONE, "climbing 3,000 fpm: terrain 400 ft above 2 NM on cleared")
inp.vs = 0
run(3)
T.equal(out.ta, G.TA_WARNING, "level toward it: the warning")

-- the RTC by phase (TSO-C151; estimates: the phases by the runway's distance)
local r = G.inputs()
r.vs, r.alt, r.rwy_elev = 0, 5000, 0
T.equal(G.rtc(r), 700, "no runway near: en route 700 ft")
r.vs = -1000
T.equal(G.rtc(r), 500, "descending: 500 ft")
r.rwy_found, r.rwy_seg_nm = true, 10
T.equal(G.rtc(r), 300, "within 15 NM: terminal, descending 300 ft")
r.vs = 0
T.equal(G.rtc(r), 350, "level 350 ft")
r.rwy_seg_nm = 3
T.equal(G.rtc(r), 75, "3 NM: approach's 150 ft down to none at 1 NM")
r.vs = -1000
T.equal(G.rtc(r), 50, "descending: 100 ft down to none")
r.rwy_seg_nm = 0.5
T.equal(G.rtc(r), 0, "within 1 NM: none")
r.vs, r.rwy_seg_nm, r.alt, r.rwy_elev = 0, 10, 600, 100
T.equal(G.rtc(r), 250, "at most half the height above the runway (estimate)")
-- beyond the runway search: the nearest airport's elevation (Honeywell
-- p.29: the look-down "a function of the aircraft's altitude with respect
-- to the nearest or destination runway")
r.rwy_found, r.alt = false, 500
T.equal(G.rtc(r), 700, "no runway near, no airport known: 700 ft")
r.apt_found, r.apt_elev = true, 0
T.equal(G.rtc(r), 250, "500 ft above the nearest airport (any distance): 250 ft (estimate)")
r.alt = 3000
T.equal(G.rtc(r), 700, "3,000 ft above it: the full 700 ft")
r.rwy_found, r.rwy_seg_nm, r.rwy_elev, r.alt = true, 10, 1000, 1600
T.equal(G.rtc(r), 300, "a runway near: its elevation, not the far airport's (350 ft at most 300)")
-- level 500 ft over the sea far from runways: no caution once an airport is known
fresh(500, 150, 495)
flat(0)
run(0.2)
T.equal(out.ta, G.TA_CAUTION, "500 ft over the sea, no airport known: the caution (700 ft)")
inp.apt_found, inp.apt_elev = true, 60
run(2.5)
T.equal(out.ta, G.TA_NONE, "an airport at 60 ft (any distance): 220 ft, none")
-- 600 ft above a plateau 2,500 ft high, the nearest airport at sea level
fresh(3100, 250, 600)
inp.apt_found, inp.apt_elev = true, 0
flat(2500)
run(0.2)
T.equal(out.ta, G.TA_CAUTION, "600 ft above a plateau, 3,100 ft above the airport: the caution (700 ft)")
fresh(5000)
inp.rwy_found, inp.rwy_seg_nm, inp.rwy_ahead, inp.rwy_elev = true, 10, false, 0
run(0.2)
hill(4600, 4, 6)
run(0.2)
T.equal(out.ta, G.TA_NONE, "terminal (10 NM from a runway behind): 400 ft below, none")
hill(4700, 4, 6)
run(0.2)
T.equal(out.ta, G.TA_CAUTION, "300 ft below: the caution (level: 350 ft)")

-- the runway's cap: the look-ahead ends 1 NM before a runway ahead
fresh(3000, 240)
inp.rwy_found, inp.rwy_seg_nm, inp.rwy_ahead, inp.rwy_elev = true, 16, true, 0
run(0.2)
hill(2950, 13, 15)                      -- 3-3.75 NM
run(0.2)
T.equal(out.ta, G.TA_CAUTION, "16 NM from a runway: the caution 3 NM ahead")
inp.rwy_seg_nm = 3.5
run(2.5)
T.equal(out.ta, G.TA_NONE, "3.5 NM from a runway ahead: none past 2.5 NM (estimate)")
inp.rwy_ahead = false
run(0.2)
T.equal(out.ta, G.TA_CAUTION, "the runway behind: the full distance (approach: 94 ft)")

-- (2026-12-16) landing: s114's autoland in X-Plane had an alert between
-- LAND 3 and FLARE. A 3 degree path (800 fpm at 150 kt: 320 ft a NM) over
-- flat terrain at the runway's 140 ft, from 1.5 NM to 31 ft RA; past the
-- threshold over the runway (gpws_rwy: ahead within OVER_NM of its centre
-- line). The path is looked at within the distance capped 1 NM before the
-- runway, not to the far end of the bin it ends in (the first bin's 0.25
-- NM put the path 80 ft lower: below the runway from 80 ft RA)
local function landing(off)
    local d = 1.5
    fresh(140 + 50 + d * 320, 150, 50 + d * 320)
    inp.rwy_found, inp.rwy_ahead, inp.rwy_elev, inp.rwy_seg_nm = true, true, 140, d
    inp.ta_off_nm = off
    flat(140)
    inp.vs = -800
    local worst, at = G.TA_NONE, nil
    while inp.ra > 31 do
        d = d - 150 / 3600 * DT
        inp.alt = inp.alt - 800 / 60 * DT
        inp.ra = inp.alt - 140
        inp.rwy_seg_nm = math.max(d, 0.005)
        out = G.update(s, inp, DT)
        if out.ta > worst then worst, at = out.ta, inp.ra end
    end
    return worst, at
end
local worst, at = landing(0)
T.equal(worst, G.TA_NONE, "a 3 degree landing to 31 ft RA: no alert" .. (at and string.format(" (one at %.0f ft)", at) or ""))
worst, at = landing(0.02)
T.equal(worst, G.TA_NONE, "the same 0.02 NM past the profile's start (X-Plane's: made every 0.5 s): none" .. (at and string.format(" (one at %.0f ft)", at) or ""))
-- the same descent 1.5 NM short of the runway's path (670 ft 3 NM from it):
-- the path at the terrain 1.66 NM on, within the 2 NM looked at (to 1 NM
-- before the runway): the caution still; past the warning's 1.25 NM
fresh(140 + 50 + 1.5 * 320, 150, 50 + 1.5 * 320)
inp.rwy_found, inp.rwy_ahead, inp.rwy_elev, inp.rwy_seg_nm = true, true, 140, 3
flat(140)
inp.vs = -800
run(3)
T.equal(out.ta, G.TA_CAUTION, "1.5 NM short of the path, 3 NM from the runway: the caution (at the terrain 1.66 NM on)")

-- the profile: no data, the airplane's travel since it was made
fresh(10000)
hill(G.TA_NODATA, 1, 40)
run(0.2)
T.equal(out.ta, G.TA_NONE, "no terrain data: no alert")
fresh(10000)
hill(9500, 1, 2)
run(0.2)
T.equal(out.ta, G.TA_CAUTION, "terrain in the first 0.5 NM: the caution")
inp.ta_off_nm = 0.5
run(2.5)
T.equal(out.ta, G.TA_NONE, "flown 0.5 NM since: behind, none")

-- the inhibits
local function inhibited(what, set, reset)
    fresh(10000)
    hill(10050, 5, 6)
    run(0.2)
    T.equal(out.ta, G.TA_WARNING, what .. ": the warning first")
    set()
    run(0.2)
    T.check(out.ta == G.TA_NONE and not out.pull_up and out.ta_floor_w[5] == G.TA_NO_FLOOR, what .. ": none at once")
    if reset then
        reset()
        run(0.2)
        T.equal(out.ta, G.TA_WARNING, what .. " gone: the warning")
    end
end
inhibited("TERR OVRD (FCOM p.1573)", function() inp.terr_ovrd = true end, function() inp.terr_ovrd = false end)
inhibited("no GPS: TERR POS (p.1543)", function() inp.gps_valid = false end, function() inp.gps_valid = true end)
inhibited("a PWS warning (p.1531)", function() inp.pws = G.PWS_WARN_APP end, function() inp.pws = G.PWS_NONE end)
inhibited("the immediate windshear (p.1582)", function() inp.windshear = true; inp.ra = 1000 end)
inhibited("below 30 ft RA", function() inp.ra = 20 end, function() inp.ra = 2500 end)
inhibited("an old profile", function() inp.ta_valid = false end, function() inp.ta_valid = true end)
inhibited("the runways not searched", function() inp.rwy_ready = false end, function() inp.rwy_ready = true end)
inhibited("the GPWC unpowered", function() inp.power = false end)
-- the hold
fresh(10000)
hill(9500, 5, 6)
run(0.2)
hill(7000, 5, 6)
run(1.5)
T.equal(out.ta, G.TA_CAUTION, "the terrain gone: the caution held 2 s (estimate)")
run(0.6)
T.equal(out.ta, G.TA_NONE, "then none")
T.check(not out.gnd_prox_light and out.ta_floor_c[5] == G.TA_NO_FLOOR, "the light out, no floors")

-- (2026-12-16) the floors of the evaluation that last gave each alert and
-- its profile's number, kept while the alert lasts (s516 run 5: a warning
-- held, its floors over a newer profile with its bins in reach elsewhere,
-- painted no red)
fresh(10000)
T.check(out.ta_prof_c == 0 and out.ta_prof_w == 0, "no alert: no profile named")
inp.ta_prof = 7
hill(10050, 9, 10)
run(0.2)
T.equal(out.ta, G.TA_WARNING, "the warning from profile 7")
T.check(out.ta_prof_w == 7 and out.ta_prof_c == 7, "its floors named profile 7 (the warning's and the caution's)")
T.equal(out.ta_floor_w[10], 10000, "the warning's floor at bin 10: the path")
inp.ta_prof = 8
hill(9500, 9, 10)
inp.alt = 10100
run(1)
T.equal(out.ta, G.TA_WARNING, "profile 8 under the path, 100 ft higher: the warning held")
T.check(out.ta_prof_w == 7 and out.ta_floor_w[10] == 10000, "its floors those set on profile 7, named so")
T.check(out.ta_prof_c == 8 and out.ta_floor_c[10] == 9400, "the caution's from profile 8 (its path 100 ft higher)")
run(1.2)
T.equal(out.ta, G.TA_CAUTION, "after the hold: the caution")
T.check(out.ta_prof_w == 0 and out.ta_floor_w[10] == G.TA_NO_FLOOR, "no warning floors, none named")
T.equal(out.ta_prof_c, 8, "the caution's on profile 8")
inp.terr_ovrd = true
run(0.2)
T.check(out.ta == G.TA_NONE and out.ta_prof_c == 0 and out.ta_floor_c[10] == G.TA_NO_FLOOR,
    "TERR OVRD: none named, no floors")

-- the NDs' message beside the PWS's (estimate: the order)
fresh(10000)
inp.pws = G.PWS_CAUTION
hill(9500, 5, 6)
run(0.2)
T.check(out.ta == G.TA_CAUTION and out.nd_alert == G.ND_WS_AMBER and not out.nd_terrain,
    "PWS caution and look-ahead caution: amber WINDSHEAR")
hill(10050, 5, 6)
run(0.2)
T.check(out.nd_alert == G.ND_WS_RED and out.nd_terrain, "PWS caution and look-ahead warning: red TERRAIN")
T.equal(out.pws, G.ND_WS_AMBER, "the PWS's own still amber")

-- the terrain clearance floor (ATA34_2 p.197-198)
T.equal(G.tcf_floor(-1), 0, "TCF: within the envelope's start, none")
T.equal(G.tcf_floor(2), 200, "2 NM out: 200 ft")
T.equal(G.tcf_floor(4), 400, "4 NM: 400 ft")
T.equal(G.tcf_floor(10), 400, "to 12 NM: 400 ft")
T.equal(G.tcf_floor(13.5), 550, "13.5 NM: 550 ft")
T.equal(G.tcf_floor(15), 700, "15 NM: 700 ft")
T.equal(G.tcf_floor(math.huge), 700, "no runway: 700 ft")
fresh(2000, 160, 800)
-- in the landing configuration (no mode 4): the TCF alerts all the same
-- (ATA34_2 p.197)
inp.gear_down, inp.flaps_landing, inp.cas = true, true, 160
run(1)
T.check(not out.tcf and out.voice == G.V_NONE, "800 ft RA far from runways, landing configuration: none")
local voices = 0
local last = G.V_NONE
local function count()
    if out.voice == G.V_TOO_LOW_TERRAIN and last ~= G.V_TOO_LOW_TERRAIN then voices = voices + 1 end
    last = out.voice
end
local h = 800
local function down(to)                 -- 1,200 fpm: no mode 2
    return function()
        if h > to then h = h - 2 end
        inp.ra = h
        count()
    end
end
run(7.6, down(650))
T.check(out.tcf and out.gnd_prox_light and out.alert, "650 ft: below the 700 ft floor, the GND PROX light")
T.equal(voices, 1, "TOO LOW TERRAIN once, at 698 ft")
T.equal(out.voice, G.V_NONE, "not again")
T.check(out.gnd_prox_light, "the light on below the floor (p.198)")
run(7, down(510))
T.equal(voices, 2, "again after losing 20 % (698 to 558 ft: p.198)")
inp.ra = 750
run(0.2)
T.check(not out.tcf and not out.gnd_prox_light, "above the floor: over")
inp.rwy_found, inp.rwy_tcf_nm = true, 2.5         -- 2 NM out from the envelope's start
inp.ra = 250
run(0.2)
T.check(not out.tcf, "near a runway (floor 200 ft): 250 ft, none")
inp.ra = 150
run(0.2)
T.check(out.tcf, "150 ft: TOO LOW TERRAIN")
inp.terr_ovrd = true
run(0.2)
T.check(not out.tcf, "TERR OVRD: none (FCOM p.1573)")
inp.terr_ovrd = false
inp.ra = 25
run(0.2)
T.check(not out.tcf, "below 30 ft: none (p.198)")
inp.ra = 150
inp.gps_valid = false
run(0.2)
T.check(out.tcf, "no GPS: the IRS's position (p.197)")
inp.irs_pos_valid = false
run(0.2)
T.check(not out.tcf, "no position: none")
inp.irs_pos_valid = true
inp.rwy_ready = false
run(0.2)
T.check(not out.tcf, "the runways not searched: none")
-- 20 s after takeoff (p.198)
s, inp = G.new(), G.inputs()
inp.ra_valid, inp.vs_valid, inp.alt_valid, inp.cas_valid, inp.roll_valid = true, true, true, true, true
inp.rwy_ready = true
inp.cas = 150
run(1)
T.check(not out.in_air, "on the ground")
inp.relay_air, inp.ra = true, 100
run(19)
T.check(out.in_air and not out.tcf, "100 ft far from runways within 20 s of takeoff: none")
run(1.5)
T.check(out.tcf, "after 20 s: TOO LOW TERRAIN")
T.done()
