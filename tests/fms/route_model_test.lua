-- Run from the repository root with LuaJIT: luajit tests/fms/route_model_test.lua
-- The FMC's route (6-1/6-2 step 5a; notes/ATA-34-61-FMC.md §18):
-- plugins/xtlua_keysystems/scripts/B747.68.xt.fms/B747.68.route_model.lua
-- on the synthetic navigation data in tests/fms/data/navdb (airway Z1
-- ALPHA-BRAVO-CHARL-DELTA, CHARL to DELTA one way, BRAVO-ZZV shared with
-- Z2): ORIGIN, DEST and RUNWAY (FCOM p.1288-1289), the RTE pages' DIRECT
-- and airway segments, the airways' intersection, ROUTE FULL (FCOM
-- p.1296-1298, p.1435; FMSPG p.82-83), ACTIVATE, MOD, EXEC and ERASE (FCOM
-- p.1238, p.1290), X-Plane's flight plan file, the holds (step 7b: HOLD AT,
-- PPOS, the entries, EXIT HOLD, DELETE).
local T = dofile("tests/lib/check.lua")("route_model")
local N = dofile("plugins/xtlua_keysystems/scripts/B747.68.xt.fms/B747.68.navdb.lua")
local R = dofile("plugins/xtlua_keysystems/scripts/B747.68.xt.fms/B747.68.route_model.lua")

local db = N.new(function(name) return io.open("tests/fms/data/navdb/" .. name, "rb") end)
while not N.load(db) do end
local function fix(ident) return N.find(db, ident, 35.5, 140.5)[1] end
local function segs(st)
    local out = {}
    for _, s in ipairs(R.segments(R.shown(st))) do
        out[#out + 1] = s.disc and "DISC" or (s.via .. " " .. (s.to or "[]"))
    end
    return table.concat(out, ", ")
end
local function idents(st)
    local out = {}
    for _, l in ipairs(R.legs(R.shown(st))) do out[#out + 1] = l.fix and l.fix.ident or (l.pending and "[]" or "DISC") end
    return table.concat(out, " ")
end

-- RTE page 1
local st = R.new(N, db)
T.equal(R.status(st), "", "a new route: inactive (no ACT, no MOD)")
T.check(not R.exec_lit(st), "no EXEC")
T.equal(R.set_origin(st, "ZZXX"), R.NOT_IN_DATA_BASE, "ORIGIN not in the database (FCOM p.1288)")
T.equal(R.set_origin(st, "ZZAA"), nil, "ORIGIN ZZAA")
T.equal(R.shown(st).origin.ident, "ZZAA", "the origin")
T.equal(R.set_runway(st, "XX"), R.INVALID_ENTRY, "RUNWAY XX: not a runway")
T.equal(R.set_runway(st, "99"), R.NOT_IN_DATA_BASE, "RUNWAY 99: not ZZAA's (FCOM p.1289)")
T.equal(R.set_runway(st, "16R"), nil, "RUNWAY 16R")
T.equal(R.shown(st).runway.ident, "RW16R", "RW16R")
T.equal(R.set_runway(st, "RW34L"), nil, "RW34L")
T.equal(R.set_dest(st, "ZZBB"), nil, "DEST ZZBB")
T.equal(R.shown(st).dest.ident, "ZZBB", "the destination")

-- the RTE pages' segments
T.equal(R.add_via(st, "Z1"), R.INVALID_ENTRY, "an airway first, no TO before it: INVALID ENTRY (the airway intercept is not made: estimate)")
T.equal(R.add_to(st, fix("ALPHA")), nil, "TO ALPHA on the dashes")
T.equal(segs(st), "DIRECT ALPHA", "DIRECT ALPHA (FCOM p.1297: dashes change to DIRECT)")
T.equal(R.add_via(st, "Z9"), R.NOT_IN_DATA_BASE, "airway Z9: NOT IN DATA BASE (FMSPG p.83)")
T.equal(R.add_via(st, "Z1"), nil, "VIA Z1")
T.equal(segs(st), "DIRECT ALPHA, Z1 []", "Z1 with boxes for its TO")
T.equal(R.add_to(st, fix("ZZD")), R.INVALID_ENTRY, "TO ZZD: not on Z1 (FMSPG p.83)")
T.equal(R.add_to(st, fix("CHARL")), nil, "TO CHARL")
T.equal(segs(st), "DIRECT ALPHA, Z1 CHARL", "Z1 to CHARL")
T.equal(idents(st), "ALPHA BRAVO CHARL", "the legs: Z1's points from ALPHA (FMSPG p.83: the LEGS pages show them)")
T.equal(R.add_via(st, "Z2"), R.INVALID_ENTRY, "Z2 does not contain CHARL: INVALID ENTRY (FCOM p.1297)")

-- (2026-11-13; the 2026-11-12 review FMC-7, 案 20) the RTE pages' VIA
-- DELETE and TO entries (FMSPG p.82)
T.equal(R.rte_via_delete(st, 1, false), R.INVALID_DELETE, "DELETE on DIRECT ALPHA: INVALID DELETE")
T.equal(R.rte_via_delete(st, 2, false), nil, "DELETE on VIA Z1")
T.equal(segs(st), "DIRECT ALPHA, DIRECT CHARL", "Z1's segment DIRECT to its TO CHARL (estimate)")
T.equal(idents(st), "ALPHA CHARL", "BRAVO, Z1's point, gone")
T.equal(R.rte_to_entry(st, 2, fix("DELTA"), false), nil, "TO DELTA over CHARL (a previous leg termination)")
T.equal(idents(st), "ALPHA DELTA DISC CHARL", "DELTA inserted, a discontinuity before CHARL (as the LEGS pages)")
T.equal(R.rte_to_entry(st, 3, fix("CHARL"), false), nil, "CHARL into the discontinuity's boxes")
T.equal(idents(st), "ALPHA DELTA CHARL", "the discontinuity closed")
R.add_via(st, "Z1")
T.equal(segs(st), "DIRECT ALPHA, DIRECT DELTA, DIRECT CHARL, Z1 []", "an airway entered, its TO not yet")
T.equal(R.rte_via_delete(st, 4, false), nil, "DELETE on the pending airway")
T.equal(segs(st), "DIRECT ALPHA, DIRECT DELTA, DIRECT CHARL", "it goes")

-- two airways without a TO: their intersection (FCOM p.1297)
st = R.new(N, db)
R.set_origin(st, "ZZAA")
R.add_to(st, fix("ALPHA"))
R.add_via(st, "Z1")
T.equal(R.add_via(st, "Z2"), nil, "VIA Z1 then VIA Z2")
T.equal(segs(st), "DIRECT ALPHA, Z1 XZ2, Z2 []", "Z1's TO: the crossing waypoint XZ2 (FCOM p.1250)")
local x = R.legs(R.shown(st))[2]
T.check(x.intc and x.fix.lat == 36 and x.fix.lon == 140.5, "at the point they share (BRAVO's)")
T.equal(R.add_to(st, fix("ZZV")), nil, "Z2 to ZZV")
T.equal(idents(st), "ALPHA XZ2 ZZV", "the legs")

-- a one-way segment: not against its way
st = R.new(N, db)
R.set_origin(st, "ZZAA")
R.add_to(st, fix("DELTA"))
T.equal(R.add_via(st, "Z1"), nil, "Z1 contains DELTA")
T.equal(R.add_to(st, fix("CHARL")), R.INVALID_ENTRY, "DELTA to CHARL against Z1's one way: INVALID ENTRY")

-- ROUTE FULL (120 waypoints; here 3)
R.MAX_WPTS = 3
st = R.new(N, db)
R.set_origin(st, "ZZAA")
R.add_to(st, fix("ALPHA"))
R.add_via(st, "Z1")
T.equal(R.add_to(st, fix("DELTA")), R.ROUTE_FULL, "ALPHA to DELTA on Z1: 4 waypoints, ROUTE FULL (FCOM p.1435)")
T.equal(idents(st), "ALPHA []", "the route as it was")
T.equal(R.add_to(st, fix("CHARL")), nil, "to CHARL: 3")
T.equal(R.add_to(st, fix("DELTA")), R.ROUTE_FULL, "a fourth: ROUTE FULL")
R.MAX_WPTS = 120

-- ACTIVATE, EXEC, MOD, ERASE
st = R.new(N, db)
T.equal(R.activate(st), R.INVALID_ENTRY, "ACTIVATE without an origin and a destination")
R.set_origin(st, "ZZAA")
R.set_dest(st, "ZZBB")
R.add_to(st, fix("ALPHA"))
T.check(not R.exec_lit(st), "inactive route changes: no EXEC (FCOM p.1290)")
T.equal(R.activate(st), nil, "ACTIVATE")
T.check(R.exec_lit(st), "EXEC lit")
T.equal(R.status(st), "", "not active until EXEC")
T.check(R.exec(st), "EXEC")
T.equal(R.status(st), "ACT", "ACT RTE 1")
T.check(not R.exec_lit(st), "EXEC out")
T.equal(R.add_to(st, fix("BRAVO")), nil, "a change on the active route")
T.equal(R.status(st), "MOD", "MOD RTE 1 (FCOM p.1238)")
T.check(R.exec_lit(st), "EXEC lit")
T.equal(idents(st), "ALPHA BRAVO", "the pages show the modification")
T.equal(#st.rte.legs, 1, "the active route as it was")
R.erase(st)
T.equal(R.status(st), "ACT", "ERASE: the active route back")
T.equal(idents(st), "ALPHA", "without the change")
R.add_to(st, fix("CHARL"))
T.check(R.exec(st), "EXEC the change")
T.equal(idents(st), "ALPHA CHARL", "the active route changed")
T.check(not R.exec(st), "nothing more to execute")
T.equal(R.set_origin(st, "ZZBB"), nil, "a new origin")
T.equal(R.status(st), "MOD", "on the active route: a modification")
T.equal(idents(st), "", "the route erased (FCOM p.1288)")
T.equal(R.shown(st).dest, nil, "with the destination")

-- SELECT DESIRED WPT: the candidates nearest first, the airports' terminal
-- waypoints with them
st = R.new(N, db)
R.set_origin(st, "ZZAA")
R.set_dest(st, "ZZBB")
local c = R.candidates(st, "ZA001", 36, 141)
T.check(#c == 2 and c[1].terminal == "ZZBB" and c[2].terminal == "ZZAA", "ZA001: ZZBB's then ZZAA's (FCOM p.1335)")
c = R.candidates(st, "ALPHA", 35, 140)
T.check(#c == 2 and c[1].region == "ZZ" and c[2].region == "YY", "ALPHA: the near one first")

-- the LEGS pages (step 5c): a waypoint later in the route, another one, a
-- discontinuity closed, DELETE
st = R.new(N, db)
R.set_origin(st, "ZZAA")
R.set_dest(st, "ZZBB")
R.add_to(st, fix("ALPHA"))
R.add_via(st, "Z1")
R.add_to(st, fix("CHARL"))
T.equal(idents(st), "ALPHA BRAVO CHARL", "ALPHA, Z1 to CHARL")
T.equal(R.legs_entry(st, 2, fix("CHARL")), nil, "CHARL over BRAVO")
T.equal(idents(st), "ALPHA CHARL", "a waypoint later in the route: the legs before it go")
T.equal(R.legs(R.shown(st))[2].via, R.DIRECT, "DIRECT to it")
T.equal(R.legs_entry(st, 2, fix("ZZD")), nil, "ZZD over CHARL")
T.equal(idents(st), "ALPHA ZZD DISC CHARL", "another waypoint: inserted, a ROUTE DISCONTINUITY after it (FMSPG p.91)")
T.equal(segs(st), "DIRECT ALPHA, DIRECT ZZD, DISC, DIRECT CHARL", "the RTE pages")
T.equal(R.legs_delete(st, 3), R.INVALID_DELETE, "a discontinuity: not deleted (estimate)")
T.equal(R.legs_entry(st, 3, fix("CHARL")), nil, "CHARL over the boxes")
T.equal(idents(st), "ALPHA ZZD CHARL", "the discontinuity closed (FMSPG p.91)")
T.equal(R.legs_delete(st, 2), nil, "DELETE ZZD")
T.equal(idents(st), "ALPHA CHARL", "the waypoints before and after joined (estimate)")
T.equal(R.legs_delete(st, 5), R.INVALID_DELETE, "DELETE where there is no waypoint")
T.equal(R.legs_entry(st, 3, fix("DELTA")), nil, "DELTA on the dashes after the end")
T.equal(idents(st), "ALPHA CHARL DELTA", "added at the end (no discontinuity after it)")

-- DIRECT TO and INTC CRS (FMSPG p.141-144)
T.equal(R.direct_to(st, fix("CHARL")), R.INVALID_ENTRY, "DIRECT TO on an inactive route")
R.activate(st)
R.exec(st)
T.equal(R.direct_to(st, fix("CHARL")), nil, "DIRECT TO CHARL")
T.equal(R.status(st), "MOD", "a modification")
T.equal(idents(st), "CHARL DELTA", "the legs before it gone")
T.check(R.legs(R.shown(st))[1].dto, "from the airplane's position")
T.equal(R.intc_crs(st, 222), nil, "INTC CRS 222")
T.equal(R.legs(R.shown(st))[1].crs, 222, "the course into CHARL")
T.equal(R.intc_crs(st, 361), R.INVALID_ENTRY, "INTC CRS 361")
R.exec(st)
T.equal(R.intc_crs(st, 100), R.INVALID_ENTRY, "INTC CRS without a direct-to modification")

-- speed and altitude constraints (FCOM p.1332; FMSPG p.125-128)
T.equal(R.set_constraint(st, 1, {spd = 250}, 35000), R.INVALID_ENTRY, "a speed alone without an altitude constraint")
T.equal(R.set_constraint(st, 1, {alt = 10000, akind = "A"}, 35000), nil, "10000A")
T.equal(R.constraint_text(R.legs(R.shown(st))[1], 18000), "/10000A", "shown /10000A")
T.equal(R.set_constraint(st, 1, {spd = 250}, 35000), nil, "250/ over the altitude constraint")
T.equal(R.constraint_text(R.legs(R.shown(st))[1], 18000), "250/10000A", "250/10000A")
T.equal(R.set_constraint(st, 1, {spd = 90, alt = 5000}, 35000), R.INVALID_ENTRY, "a speed below 100 kt")
T.equal(R.set_constraint(st, 1, {alt = 35000}, 35000), R.INVALID_ENTRY, "not below the cruise altitude")
T.equal(R.set_constraint(st, 1, {alt = 24000, akind = "B"}, 35000), nil, "24000B")
T.equal(R.constraint_text(R.legs(R.shown(st))[1], 18000), "/FL240B", "the old speed dropped (FMSPG p.128), FL above the transition")
T.equal(R.set_constraint(st, 2, {alt = 22000, alt2 = 24000, akind = "AB"}, 35000), nil, "a block")
T.equal(R.constraint_text(R.legs(R.shown(st))[2], 18000), "/FL220AFL240B", "the block")
T.equal(R.delete_constraint(st, 1), nil, "DELETE the constraint")
T.equal(R.constraint_text(R.legs(R.shown(st))[1], 18000), nil, "the speed and the altitude both gone")
T.equal(R.delete_constraint(st, 1), R.INVALID_DELETE, "DELETE where there is none")
-- (2026-11-13; the 2026-11-12 review FMC-10) the CLB and DES pages' 1R
-- DELETE: the altitude constraint alone off the leg (FMSPG p.114)
T.equal(R.set_constraint(st, 1, {spd = 250, alt = 10000, akind = "A"}, 35000), nil, "250/10000A again")
T.equal(R.delete_alt_constraint(st, 1), nil, "the 1R DELETE")
T.equal(R.constraint_text(R.legs(R.shown(st))[1], 18000), "250/", "the altitude gone, the speed kept")
T.equal(R.delete_alt_constraint(st, 1), R.INVALID_DELETE, "no altitude constraint: INVALID DELETE")
R.delete_constraint(st, 1)

-- (2026-11-05) a planned step climb "XXXS" (FCOM p.1332; p.1257)
T.equal(R.set_step(st, 1, 37000, 35000), nil, "370S at CHARL")
T.equal(R.constraint_text(R.legs(R.shown(st))[1], 18000), "/FL370S", "shown /FL370S")
T.equal(R.set_step(st, 1, 35000, 35000), R.INVALID_ENTRY, "a step to the cruise altitude")
T.equal(R.set_step(st, 1, 47000, 35000), R.INVALID_ENTRY, "above 45,100 ft")
T.equal(R.set_step(st, 1, 37000, nil), R.INVALID_ENTRY, "without a cruise altitude")
T.equal(R.set_step(st, 2, 39000, 35000), nil, "390S at DELTA over its block")
T.equal(R.constraint_text(R.legs(R.shown(st))[2], 18000), "/FL390S", "the block replaced")
T.equal(R.set_constraint(st, 2, {alt = 20000}, 35000), nil, "a constraint over the step")
T.equal(R.legs(R.shown(st))[2].step, nil, "the step replaced")
T.equal(R.set_constraint(st, 1, {spd = 250}, 35000), R.INVALID_ENTRY, "a speed alone over a step")
R.shown(st).legs[1].proc = "STAR"
T.equal(R.set_step(st, 1, 39000, 35000), R.INVALID_ENTRY, "not on a procedure's waypoint")
R.shown(st).legs[1].proc = nil
T.equal(R.delete_constraint(st, 1), nil, "DELETE the step")
T.equal(R.constraint_text(R.legs(R.shown(st))[1], 18000), nil, "the step gone")
R.delete_constraint(st, 2)

-- (2026-12-16) the constraints a cruise altitude takes (FMSPG p.127
-- (3.3-18): below it, at it only on a holding pattern's leg and not a
-- block) and a cruise altitude entry deleting the others (FMSPG p.131
-- (3.4-2): a hold's above it, the other waypoints' at or above it)
T.check(R.above_crz({}, 12000, "A", 12000), "a waypoint's 12000A under CRZ ALT FL120: not taken")
T.check(not R.above_crz({}, 11900, "", 12000), "11900: taken")
T.check(not R.above_crz({pt = "HM"}, 12000, "", 12000), "a hold's 12000: taken")
T.check(R.above_crz({pt = "HM"}, 12000, "AB", 12000), "a hold's block up to 12000: not taken")
T.check(R.above_crz({pt = "HM"}, 12100, "B", 12000), "a hold's 12100B: not taken")
T.check(not R.above_crz({}, 45000, "", nil), "no cruise altitude: taken")
do
    local s = {rte = {legs = {
        {alt = 12000, akind = "A", spd = 230},                 -- at the CRZ ALT
        {alt = 11000, alt2 = 15000, akind = "AB"},             -- a block reaching above it
        {alt = 10000, akind = "B", spd = 250},                 -- below it
        {pt = "HM", alt = 12000, akind = ""},                  -- a hold's at it
        {pt = "HM", alt = 13000, akind = "B"},                 -- a hold's above it
        {pt = "HM", alt = 11000, alt2 = 12000, akind = "AB"},  -- a hold's block up to it
        {alt = 14000, akind = "A", altterm = true},            -- a leg ending at an altitude
        {step = 37000},                                        -- a planned step
        {disc = true},
    }}, mod = {legs = {{alt = 20000, akind = "", spd = 280}, {alt = 9000, akind = ""}}}}
    T.check(R.delete_above_crz(s, 12000), "CRZ ALT FL120 entered: constraints deleted")
    local l = s.rte.legs
    T.check(l[1].alt == nil and l[1].akind == nil and l[1].spd == nil, "12000A deleted, its speed with it")
    T.check(l[2].alt == nil and l[2].alt2 == nil, "the block up to 15000 deleted")
    T.check(l[3].alt == 10000 and l[3].akind == "B" and l[3].spd == 250, "250/10000B kept")
    T.equal(l[4].alt, 12000, "the hold's 12000 kept")
    T.equal(l[5].alt, nil, "the hold's 13000B deleted")
    T.equal(l[6].alt, nil, "the hold's block up to 12000 deleted")
    T.equal(l[7].alt, 14000, "a leg ending at 14000 kept (no constraint: FMSPG p.127)")
    T.equal(l[8].step, 37000, "the planned step kept")
    T.check(s.mod.legs[1].alt == nil and s.mod.legs[1].spd == nil and s.mod.legs[2].alt == 9000,
        "the modification's alike: 280/20000 deleted, 9000 kept")
    T.check(not R.delete_above_crz(s, 12000), "again: none left")
    T.check(not R.delete_above_crz(s, 35000), "a higher one: none")
    T.check(not R.delete_above_crz({rte = {legs = {}}}, 12000), "no legs, no modification: none")
end

-- X-Plane's flight plan file for its FMS (xtlua/loadtoFMS)
st = R.new(N, db)
R.set_origin(st, "ZZAA")
R.set_runway(st, "16R")
R.set_dest(st, "ZZBB")
R.add_to(st, fix("ZZV"))
R.add_via(st, "Z2")
R.add_to(st, fix("BRAVO"))
local fms = R.to_fms(R.shown(st), "2610")
T.check(fms:find("^I\n1100 Version\nCYCLE 2610\nADEP ZZAA\nDEPRWY RW16R\nADES ZZBB\nNUMENR 5\n"), "the header: " .. fms:sub(1, 80))
T.check(fms:find("\n1 ZZAA ADEP 100%.000000 35%.000000 140%.000000\n", 1, false), "the origin as an airport")
T.check(fms:find("\n1 ZZAA ADEP [^\n]*\n28 RW16R DRCT %d+%.000000 "), "the departure runway after the origin, by its name and elevation (as X-Plane's DEP ARR puts it)")
T.check(fms:find("\n3 ZZV DRCT 0%.000000 35%.200000 140%.200000\n"), "a VOR, DIRECT")
T.check(fms:find("\n11 BRAVO Z2 0%.000000 36%.000000 140%.500000\n"), "a fix on Z2")
T.check(fms:find("\n1 ZZBB ADES 50%.000000 36%.000000 141%.000000\n$"), "the destination last")
T.equal(R.set_constraint(st, 1, {alt = 5000, akind = "A"}, 35000), nil, "5000A at ZZV")
T.check(R.to_fms(R.shown(st), "2610"):find("\n3 ZZV DRCT 5000%.000000 35%.200000 140%.200000\n"),
    "its altitude in X-Plane's flight plan (the ND's DATA shows it: FCOM p.1148)")

-- the active waypoint and X-Plane's flight plan (step 5e): the rows' map,
-- the legs passed as the AFDS's current waypoint moves on (FMSPG p.119;
-- FCOM p.1331), the flight plan the same
st = R.new(N, db)
R.set_origin(st, "ZZAA")
R.set_runway(st, "16R")
R.set_dest(st, "ZZBB")
R.add_to(st, fix("ALPHA"))
R.add_via(st, "Z1")
R.add_to(st, fix("DELTA"))
local text, map = R.to_fms(R.shown(st), "2610")
T.check(map.n == 7 and map.ident[1] == "ZZAA" and map.ident[2] == "RW16R" and map.ident[3] == "ALPHA"
    and map.ident[7] == "ZZBB", "the rows: the origin, its runway, ALPHA BRAVO CHARL DELTA, the destination")
T.check(map.leg[3] == 1 and map.row[1] == 3 and map.leg[6] == 4 and not map.leg[2] and not map.leg[7], "the rows' legs")
T.equal(R.active_row(R.shown(st), map), 3, "the active waypoint's row: ALPHA's")
T.check(not R.sequence(st, 1), "an inactive route does not sequence")
R.activate(st)
R.exec(st)
T.check(R.sequence(st, 2), "the AFDS at CHARL: ALPHA and BRAVO passed")
T.equal(idents(st), "CHARL DELTA", "the LEGS pages from the active waypoint")
T.equal(segs(st), "Z1 DELTA", "the RTE pages from the active leg")
local text2, map2 = R.to_fms(R.shown(st), "2610")
T.equal(text2, text, "X-Plane's flight plan the same: the passed legs before the active one")
T.check(map2.leg[5] == 1 and not map2.leg[3] and R.active_row(R.shown(st), map2) == 5, "CHARL's row the active one")
T.equal(R.leg_from(R.shown(st), 1).ident, "BRAVO", "the active leg from the last passed waypoint")
T.check(R.sequence(st, 5) and idents(st) == "DELTA", "never past the last leg: DELTA active")
T.check(not R.sequence(st, 1), "the active leg stays")

-- (2026-11-11) legs passed in the descent (the glue's sequencing in DES)
-- marked des_seq, a modification's with them: the predictions keep their
-- constraints behind the airplane (the glue's behind_list)
st = R.new(N, db)
R.set_origin(st, "ZZAA")
R.set_dest(st, "ZZBB")
R.add_to(st, fix("ALPHA"))
R.add_via(st, "Z1")
R.add_to(st, fix("DELTA"))
R.activate(st)
R.exec(st)
T.check(R.sequence(st, 1), "ALPHA passed out of the descent")
R.legs_delete(st, 3)
T.check(R.sequence(st, 1, nil, true) and idents(st) == "CHARL", "BRAVO passed in the descent (a modification pending)")
T.check(st.rte.passed[1].des_seq == nil and st.rte.passed[2].des_seq == true,
    "the route's: ALPHA not des_seq, BRAVO des_seq")
T.check(st.mod.passed[#st.mod.passed].fix.ident == "BRAVO" and st.mod.passed[#st.mod.passed].des_seq == true,
    "the modification's BRAVO des_seq too")

-- a modification sequences with the route when it starts with the same
-- legs; a direct-to's keeps its own
st = R.new(N, db)
R.set_origin(st, "ZZAA")
R.set_dest(st, "ZZBB")
R.add_to(st, fix("ALPHA"))
R.add_via(st, "Z1")
R.add_to(st, fix("DELTA"))
R.activate(st)
R.exec(st)
R.legs_delete(st, 4)
T.check(R.sequence(st, 1) and idents(st) == "BRAVO CHARL", "DELTA deleted in the modification, ALPHA passed: BRAVO CHARL")
-- (2026-11-11) a sequencing not in the descent leaves the legs unmarked
T.check(st.rte.passed[1].des_seq == nil and st.mod.passed[1].des_seq == nil, "ALPHA passed out of the descent: not des_seq")
R.exec(st)
T.equal(table.concat({st.rte.passed[1].fix.ident, #st.rte.passed}, " "), "ALPHA 1", "EXEC: ALPHA passed")
T.equal(R.direct_to(st, fix("CHARL"), nil, {lat = 35.9, lon = 140.4}), nil, "DIRECT TO CHARL")
T.check(R.sequence(st, 1) and idents(st) == "CHARL" and st.rte.legs[1].fix.ident == "CHARL",
    "BRAVO passed on the route, the direct-to's modification as it was")
R.exec(st, {lat = 35.95, lon = 140.45})
local text3, map3 = R.to_fms(R.shown(st), "2610")
T.check(text3:find("\n11 BRAVO Z1 [^\n]*\n28 DTOPOS DRCT 0%.000000 35%.950000 140%.450000\n11 CHARL DRCT "),
    "the direct-to from the airplane's position at EXEC (estimate): DTOPOS before CHARL")
T.check(map3.ident[4] == "DTOPOS" and not map3.leg[4] and R.active_row(R.shown(st), map3) == 5, "CHARL's row active, DTOPOS no leg's")
T.equal(R.leg_from(R.shown(st), 1).lat, 35.95, "the direct-to's leg from its start")
T.check(not R.legs(R.shown(st))[1].dto_exec, "set once")

-- the legs' shape in X-Plane's flight plan (step 6d): the conditional
-- legs' ends by their names where predicted, an arc's points "~", a
-- passed conditional leg where it ended
st = R.new(N, db)
R.set_origin(st, "ZZAA")
R.set_dest(st, "ZZBB")
st.rte.legs = {
    {pt = "VA", via = "ZULU1", crs = 337, alt = 600, altterm = true, name = "(600)", proc = "SID"},
    {pt = "VI", via = "ZULU1", crs = 45, name = "(INTC)", proc = "SID"},
    {pt = "CF", via = "ZULU1", fix = fix("ZZV"), crs = 90, proc = "SID"},
}
local shape = {{at = {lat = 35.01, lon = 140.0}}, {at = {lat = 35.1, lon = 140.1}}, {pts = {{lat = 35.15, lon = 140.15}}}}
text, map = R.to_fms(st.rte, "2610", shape)
T.check(text:find("\n28 %(600%) DRCT 0%.000000 35%.010000 140%.000000\n28 %(INTC%) DRCT 0%.000000 35%.100000 140%.100000\n"
    .. "28 ~ DRCT 0%.000000 35%.150000 140%.150000\n3 ZZV DRCT "),
    "(600) and (INTC) where predicted, an arc's point ~, then ZZV: " .. text:gsub("\n", " | "))
T.check(map.leg[2] == 1 and map.leg[3] == 2 and not map.leg[4] and map.leg[5] == 3, "the conditional legs' rows theirs, ~ no leg's")
T.equal(R.active_row(st.rte, map), 2, "the active waypoint (600)'s row")
T.check(not R.to_fms(st.rte, "2610"):find("%(600%)"), "without the shape: no conditional rows (as before step 6d)")
st.active = true
T.check(R.sequence(st, 1, {lat = 35.02, lon = 140.01}), "(600) passed at an altitude")
T.check(st.rte.passed[1].end_at.lat == 35.02 and st.rte.legs[1].start.lat == 35.02, "where it ended: its end, the next leg's start")
text = R.to_fms(st.rte, "2610", {{at = {lat = 35.1, lon = 140.1}}})
T.check(text:find("\n28 %(600%) DRCT 0%.000000 35%.020000 140%.010000\n28 %(INTC%) "), "the passed (600) where it ended")
-- at most 100 rows (X-Plane's FMS): the arcs' points left out first, then
-- the passed legs but the last
st = R.new(N, db)
R.set_origin(st, "ZZAA")
R.set_dest(st, "ZZBB")
local many, pts = {}, {}
for k = 1, 60 do many[k] = {via = "DIRECT", fix = {ident = "P" .. k, kind = "WPT", lat = 35 + k / 100, lon = 140}} end
for k = 1, 40 do pts[k] = {lat = 35, lon = 140 + k / 100} end
st.rte.legs = many
text, map = R.to_fms(st.rte, "2610", {[30] = {pts = pts}})
T.equal(map.n, 62, "102 rows with the arc's 40 points: 62 without them")
T.check(not text:find("\n28 ~ "), "no arc points")
st.rte.passed = {}
for k = 1, 50 do st.rte.passed[k] = {via = "DIRECT", fix = {ident = "Q" .. k, kind = "WPT", lat = 34, lon = 140 + k / 100}} end
text, map = R.to_fms(st.rte, "2610")
T.equal(map.n, 63, "112 rows with 50 passed legs: the last passed one kept")
T.check(text:find("\n11 Q50 DRCT ") and not text:find("\n11 Q49 DRCT "), "Q50, the last passed, kept")
-- (2026-11-05 review 3) still over 100 rows (150 legs, a long oceanic
-- route): the far legs left out, the destination last, 100 rows (before,
-- all: X-Plane kept 100 and the FMC's sync waited for ever)
many = {}
for k = 1, 150 do many[k] = {via = "DIRECT", fix = {ident = "W" .. k, kind = "WPT", lat = 35 + k / 100, lon = 141}} end
st.rte.legs = many
text, map = R.to_fms(st.rte, "2610")
T.equal(map.n, 100, "152 rows: 100")
T.check(text:find("NUMENR 100\n", 1, true) ~= nil, "NUMENR 100")
T.check(text:find("\n1 ZZBB ADES [^\n]*\n$") ~= nil, "the destination the last row")
T.equal(map.ident[100], "ZZBB", "and in the map")
T.check(map.row[1] == 3 and map.row[97] == 99 and map.row[98] == nil, string.format("after ZZAA and Q50, W1 to W97 in (rows %s to %s), W98 on later", tostring(map.row[1]), tostring(map.row[97])))
T.equal(R.active_row(st.rte, map), map.row[1], "the active row: W1's")

-- INTC CRS: the start on the course into the waypoint, as far from it as
-- the airplane (estimate)
st = R.new(N, db)
R.set_origin(st, "ZZAA")
R.set_dest(st, "ZZBB")
R.add_to(st, fix("ALPHA"))
R.add_to(st, fix("DELTA"))
R.activate(st)
R.exec(st)
local delta = fix("DELTA")
-- (2026-12-01; the MOD audit's 4-4) a direct-to not yet executed: where
-- EXEC would start it now, for the ND's line (estimate); the leg's own
-- start left to EXEC
T.equal(R.dto_pending_from(st, {lat = 35.6, lon = 140.6}), nil, "no modification: no pending direct-to")
R.direct_to(st, delta, nil, {lat = 35.5, lon = 140.5})
do
    local p = R.dto_pending_from(st, {lat = 35.6, lon = 140.6})
    T.check(p ~= nil and p.lat == 35.6 and p.lon == 140.6, "a pending DIRECT TO: from the airplane's position now")
    T.check(st.mod.legs[1].from.lat == 35.5, "the leg's start still the entry's")
    T.equal(R.dto_pending_from(st, nil), nil, "no position: none")
end
R.intc_crs(st, 90)
local pend = R.dto_pending_from(st, {lat = 35.6, lon = 140.6})
R.exec(st, {lat = 35.6, lon = 140.6})
local from = R.legs(R.shown(st))[1].from
T.check(pend ~= nil and math.abs(pend.lat - from.lat) < 1e-9 and math.abs(pend.lon - from.lon) < 1e-9,
    "with an INTC CRS: where EXEC starts it (on the course into DELTA)")
T.equal(R.dto_pending_from(st, {lat = 35.6, lon = 140.6}), nil, "executed: none")
local var = N.variation(db, delta.lat, delta.lon) or 0
local back, d = R.course(delta.lat, delta.lon, from.lat, from.lon)
local _, d0 = R.course(35.6, 140.6, delta.lat, delta.lon)
T.check(math.abs(d - d0) < 0.1 and math.abs((back - (90 + var + 180) + 180) % 360 - 180) < 0.1,
    string.format("INTC CRS 090: from %.1f nm on the course into DELTA (%.1f true back; the airplane %.1f nm)", d, back, d0))

-- the holds (step 7b; FCOM p.1413-1419; FMSPG p.157-163, p.221-223)
st = R.new(N, db)
R.set_origin(st, "ZZAA")
R.set_dest(st, "ZZBB")
R.set_runway(st, "16R")
R.add_to(st, fix("ALPHA"))
R.add_via(st, "Z1")
R.add_to(st, fix("CHARL"))
local h, err = R.hold_at(st, 2, nil)
T.check(h == 3 and not err, "HOLD AT BRAVO on the inactive route: the hold after the leg to BRAVO (FMSPG p.158)")
local hl = R.shown(st).legs[3]
T.check(R.is_hold(hl) and hl.pt == "HM" and hl.fix.ident == "BRAVO" and hl.turn == "R" and hl.time == 1.0,
    "a hold ended by the crew (HM), right turns, 1.0 minute")
T.equal(hl.crs, 7, "inbound the leg's course into BRAVO: north, 007 magnetic (FMSPG p.160)")
T.equal(idents(st), "ALPHA BRAVO BRAVO CHARL", "the legs")
T.equal(segs(st), "DIRECT ALPHA, Z1 CHARL", "the RTE segments as before: the hold in Z1's")
T.check(select(2, R.hold_at(st, 3, nil)) == R.INVALID_ENTRY and select(2, R.hold_at(st, 2, nil)) == R.INVALID_ENTRY,
    "not at a hold, nor twice")
T.equal(R.find_fix(R.shown(st), fix("BRAVO")), 2, "BRAVO's leg, not its hold")
T.equal(table.concat(R.holds(R.shown(st)), " "), "3", "the holds")
-- (2026-11-12 review FMC-8) the hold's SPD/TGT ALT at the cruise altitude
-- (FMSPG p.127 (3.3-18): a holding pattern at the cruise altitude takes
-- it; before, INVALID ENTRY as for any waypoint, so a hold at the cruise
-- altitude took no speed), not above it, not as a block's top; a waypoint
-- not a hold still not at the cruise altitude
T.equal(R.set_constraint(st, 3, {spd = 230, alt = 35000}, 35000), nil, "the hold at the cruise altitude: 230/FL350")
T.equal(R.shown(st).legs[3].spd, 230, "its speed")
T.equal(R.set_constraint(st, 3, {alt = 37000}, 35000), R.INVALID_ENTRY, "the hold above the cruise altitude")
T.equal(R.set_constraint(st, 3, {alt = 33000, alt2 = 35000, akind = "AB"}, 35000), R.INVALID_ENTRY, "a block up to the cruise altitude at the hold")
T.equal(R.set_constraint(st, 2, {alt = 35000}, 35000), R.INVALID_ENTRY, "BRAVO, not a hold, at the cruise altitude")
R.delete_constraint(st, 3)
-- the default leg time (FMSPG p.222-223)
R.set_constraint(st, 2, {alt = 15000, akind = "A"}, nil)
R.hold_at(st, 4, nil)
T.equal(R.shown(st).legs[5].time, 1.0, "at CHARL, nothing above 14,000 ft: 1.0")
st.rte.legs[4].alt = 15000
table.remove(st.rte.legs, 5)
R.hold_at(st, 4, nil)
T.equal(R.shown(st).legs[5].time, 1.5, "CHARL at or above 15,000: 1.5 minutes")
table.remove(st.rte.legs, 5)
st.rte.legs[4].alt = nil
R.hold_at(st, 4, 35000)
T.equal(R.shown(st).legs[5].time, 1.5, "no constraint, cruise FL350: 1.5 minutes (estimate)")
table.remove(st.rte.legs, 5)
-- its entries
T.equal(R.hold_set(st, 3, {radial = 330}), nil, "QUAD/RADIAL 330")
T.check(hl.crs == 150 and hl.radial == 330, "the inbound course 150")
R.hold_set(st, 3, {crs = 90, turn = "L"})
T.check(hl.crs == 90 and hl.radial == nil and hl.turn == "L", "INBD CRS/DIR 090/L: no radial")
R.hold_set(st, 3, {dist = 5})
T.check(hl.dist == 5 and hl.time == nil, "LEG DIST: no time")
R.hold_set(st, 3, {time = 2})
T.check(hl.time == 2 and hl.dist == nil, "LEG TIME: no distance")
T.equal(R.hold_set(st, 2, {time = 2}), R.INVALID_ENTRY, "not a hold")
T.equal(R.hold_exit(st, 3), R.INVALID_ENTRY, "EXIT HOLD: not on the inactive route")
-- X-Plane's flight plan: the hold's fix, its racetrack, the fix again
local hpts = {{lat = 36.01, lon = 140.52}, {lat = 36.02, lon = 140.55}}
text, map = R.to_fms(st.rte, "2610", {[3] = {pts = hpts}})
T.check(text:find("\n11 BRAVO Z1 [^\n]*\n11 BRAVO DRCT [^\n]*\n28 ~ DRCT 0.000000 36.010000 140.520000\n28 ~ DRCT 0.000000 36.020000 140.550000\n28 ~ DRCT 0.000000 36.000000 140.500000\n11 CHARL Z1 "),
    "BRAVO, the hold's BRAVO, its points and BRAVO again, CHARL")
T.equal(map.leg[map.row[3]], 3, "the hold's row: its fix's")
T.equal(map.ident[map.row[3]], "BRAVO", "BRAVO")
-- active: the hold flown, EXIT HOLD, DELETE (FCOM p.1416, p.1419)
R.activate(st)
R.exec(st)
T.check(R.sequence(st, 2), "ALPHA and BRAVO passed: the hold active")
T.check(R.is_hold(st.rte.legs[1]), "the hold first")
T.equal(R.hold_exit(st, 1), nil, "EXIT HOLD")
T.check(st.mod and st.mod.legs[1].exit and not st.rte.legs[1].exit, "armed in the modification")
R.exec(st)
T.check(st.rte.legs[1].exit, "EXEC: armed")
T.equal(R.hold_exit(st, 1), R.INVALID_ENTRY, "once")
T.equal(R.legs_delete(st, 1), nil, "DELETE the hold flown")
local nx = st.mod.legs[1]
T.check(nx.fix.ident == "CHARL" and nx.dto and nx.dto_exec, "CHARL direct (FCOM p.1416)")
-- (2026-12-01; 4-4) pending: from the airplane's position now (the ND's line)
T.check(R.dto_pending_from(st, {lat = 36.05, lon = 140.55}).lat == 36.05, "the hold's DELETE pending: direct from the airplane now")
R.exec(st, {lat = 36.1, lon = 140.6})
T.check(st.rte.legs[1].from.lat == 36.1, "from where the airplane is at EXEC")
-- PPOS (FCOM p.1415): its fix at EXEC, N36E140
h, err = R.hold_ppos(st, {lat = 36.2, lon = 140.7, trk = 52.4}, nil)
T.check(h == 1 and not err and st.mod.legs[1].fix.ident == R.PPOS and st.mod.legs[1].crs == 52, "PPOS: the hold first, inbound the track")
T.check(not st.mod.legs[2].dto and st.mod.legs[2].from == nil, "the leg on from its fix")
R.exec(st, {lat = 36.25, lon = 140.75, trk = 60})
local pp = st.rte.legs[1]
T.check(pp.fix.ident == "N36E140" and pp.fix.lat == 36.25 and pp.fix.kind == "LL", "EXEC: the fix there, N36E140")
T.equal(pp.crs, 60, "inbound the track at EXEC (estimate)")
T.check(R.sequence(st, 1), "the hold sequenced (LNAV: its exit)")
T.check(st.rte.passed[#st.rte.passed] == pp and st.rte.legs[1].fix.ident == "CHARL", "CHARL next")
T.equal(select(2, R.hold_ppos(R.new(N, db), {lat = 36, lon = 140})), R.INVALID_ENTRY, "PPOS: not without an active route")
-- (2026-12-01, MOD audit 3-4) an entered INBD CRS kept at EXEC: only the
-- default follows the track; no track (EXEC without one): PPOS>'s
R.hold_ppos(st, {lat = 36.3, lon = 140.8, trk = 10}, nil)
T.equal(R.hold_set(st, 1, {crs = 200}), nil, "INBD CRS 200 on the PPOS hold")
R.exec(st, {lat = 36.35, lon = 140.85, trk = 120})
T.equal(st.rte.legs[1].crs, 200, "the entered course kept at EXEC")
T.check(R.sequence(st, 1), "(sequenced)")
R.hold_ppos(st, {lat = 36.4, lon = 140.9, trk = 33.4}, nil)
R.exec(st, {lat = 36.45, lon = 140.95})
T.equal(st.rte.legs[1].crs, 33, "EXEC without a track: PPOS>'s")

-- CRS REVERSAL AT FA FIX (step 7c; FCOM p.1435): the route coming to the
-- final approach fix against the final approach course
local function rev(legs)
    local s2 = R.new(N, db)
    s2.rte.legs, s2.rte.runway = legs, {ident = "RW", lat = 35.3, lon = 139.8}
    return R.crs_reversal(s2, s2.rte)
end
local FAF = {ident = "FAFX", kind = "WPT", lat = 35.0, lon = 140.0}
local RWX = {ident = "RWX", kind = "RWY", lat = 34.92, lon = 140.04}
local SOUTH = {ident = "SOUTH", kind = "WPT", lat = 34.8, lon = 140.1}
local NORTH = {ident = "NORTH", kind = "WPT", lat = 35.1, lon = 139.95}
T.check(not rev({{via = "DIRECT", fix = NORTH}, {via = "APPR", pt = "CF", fix = FAF, crs = 164, faf = true}, {via = "APPR", fix = RWX}}),
    "from the north on to the runway south-south-east: no reversal")
T.check(rev({{via = "DIRECT", fix = SOUTH}, {via = "APPR", pt = "CF", fix = FAF, crs = 164, faf = true}, {via = "APPR", fix = RWX}}),
    "from the south, the final course back south: CRS REVERSAL AT FA FIX")
T.check(not rev({{via = "DIRECT", fix = SOUTH}, {via = "APPR", fix = FAF}, {via = "APPR", pt = "PI", fix = FAF, crs = 300, turn = "L"},
    {via = "APPR", pt = "CF", fix = FAF, crs = 164, faf = true}, {via = "APPR", fix = RWX}}), "with a procedure turn at it: none")
T.check(not rev({{via = "DIRECT", fix = SOUTH}, {via = "APPR", fix = FAF}, {via = "APPR", pt = "HF", fix = FAF, crs = 164},
    {via = "APPR", pt = "CF", fix = FAF, crs = 164, faf = true}, {via = "APPR", fix = RWX}}), "with a hold in lieu of it: none")
T.check(not rev({{via = "DIRECT", fix = SOUTH}}), "no final approach fix: none")

-- the lateral offset (step 7d; FCOM p.1298-1299; FMSPG p.155-156)
local function off_legs(legs)
    local s3 = R.new(N, db)
    s3.rte.legs, s3.rte.runway = legs, {ident = "RW", lat = 34.9, lon = 140.0}
    return R.offset_legs(s3.rte)
end
local P1, P2 = {ident = "P1", kind = "WPT", lat = 35.0, lon = 140.0}, {ident = "P2", kind = "WPT", lat = 35.5, lon = 140.0}
local P3, P4 = {ident = "P3", kind = "WPT", lat = 35.5, lon = 140.6}, {ident = "P4", kind = "WPT", lat = 35.1, lon = 140.05}
T.equal(off_legs({{via = "DIRECT", fix = P1}, {via = "J1", fix = P2}, {via = "J1", fix = P3}}), 3, "to the end of the route")
T.equal(off_legs({{via = "DIRECT", fix = P1}, {via = "J1", fix = P2}, {via = "STAR1", proc = "STAR", pt = "TF", fix = P3}}), 2, "not into a STAR")
T.equal(off_legs({{via = "DIRECT", fix = P1}, {disc = true}, {via = "DIRECT", fix = P2}}), 1, "not past a discontinuity")
T.equal(off_legs({{via = "DIRECT", fix = P1}, {via = "DIRECT", fix = P2}, {via = "DIRECT", pt = "HM", fix = P2}, {via = "DIRECT", fix = P3}}), 2, "not into a hold")
T.equal(off_legs({{via = "DIRECT", fix = P1}, {via = "DIRECT", fix = P2}, {via = "DIRECT", fix = P4}}), 2, "a course change of 135 or more ends it after its leg")
T.equal(off_legs({{via = "DIRECT", fix = P1}, {via = "APPR", pt = "VA", crs = 90, alt = 3000}, {via = "DIRECT", fix = P2}}), 1, "not a heading leg")
st = R.new(N, db)
R.set_origin(st, "ZZAA")
R.set_dest(st, "ZZBB")
R.add_to(st, fix("ALPHA"))
R.add_via(st, "Z1")
R.add_to(st, fix("CHARL"))
T.equal(R.set_offset(st, 20, true), R.INVALID_ENTRY, "OFFSET: not on the inactive route")
R.activate(st)
R.exec(st)
T.check(not R.offset_allowed(st, false), "not on the ground")
T.equal(R.set_offset(st, 20, false), R.INVALID_ENTRY, "INVALID ENTRY on the ground")
T.equal(R.set_offset(st, 20, true), nil, "R20 in the air")
T.check(st.mod and st.mod.offset == 20 and not st.rte.offset, "in the modification")
R.exec(st)
T.equal(st.rte.offset, 20, "EXEC: the active route's")
T.equal(R.set_offset(st, 100, true), R.INVALID_ENTRY, "100: INVALID ENTRY")
T.equal(R.set_offset(st, -5, true), nil, "L5")
T.equal(st.mod.offset, -5, "left: negative")
R.erase(st)
T.equal(R.set_offset(st, 0, true), nil, "0 cancels it")
R.exec(st)
T.equal(st.rte.offset, nil, "cancelled")
T.equal(R.set_offset(st, 0, true), R.INVALID_DELETE, "nothing to cancel: INVALID DELETE")
R.set_offset(st, 10, true)
R.exec(st)
R.direct_to(st, fix("CHARL"), nil, {lat = 35.5, lon = 140.5})
T.equal(st.mod.offset, nil, "DIRECT TO cancels it (FCOM p.1299)")
R.exec(st, {lat = 35.5, lon = 140.5})
T.check(R.offset_allowed(st, true), "a new one on the direct-to's leg (FCOM p.1298: not on a SID, STAR or transition)")
st.rte.offset = 10
R.hold_ppos(st, {lat = 35.6, lon = 140.5, trk = 0})
T.equal(st.mod.offset, nil, "PPOS deletes it (FMSPG p.158)")
R.erase(st)
st.rte.legs[1].proc = "SID"
T.check(not R.offset_allowed(st, true), "not on a SID (FMSPG p.155)")

-- ABEAM PTS (step 7e2; FCOM p.1333-1334; FMSPG p.136-139): ALPHA, BRAVO,
-- CHARL and DELTA north along 140.5 E; the airplane east of ALPHA, direct
-- to DELTA
st = R.new(N, db)
R.set_origin(st, "ZZAA")
R.set_dest(st, "ZZBB")
R.add_to(st, fix("ALPHA"))
R.add_via(st, "Z1")
R.add_to(st, fix("DELTA"))
R.activate(st)
R.exec(st)
local ppos = {lat = 35.5, lon = 141.0}
T.check(not R.abeam_offered(st), "no ABEAM PTS without a direct-to")
R.direct_to(st, fix("DELTA"), nil, ppos)
T.equal(idents(st), "DELTA", "DIRECT TO DELTA: ALPHA, BRAVO and CHARL passed by")
T.check(R.abeam_offered(st) and not R.abeam_selected(st), "ABEAM PTS> offered (FCOM p.1334)")
T.equal(R.abeam_points(st, ppos), nil, "ABEAM PTS")
T.equal(idents(st), "ALP01 BRA02 CHA03 DELTA", "their abeam points: the first three characters and a number (FCOM p.1250)")
T.check(R.abeam_selected(st) and not R.abeam_offered(st), "SELECTED (FMSPG p.138)")
local legs = R.legs(R.shown(st))
local crs0, len0 = R.course(ppos.lat, ppos.lon, 37.0, 140.5)
local ok_line = true
for k = 1, 3 do
    local f = legs[k].fix
    local c, d = R.course(ppos.lat, ppos.lon, f.lat, f.lon)
    if math.abs(c - crs0) > 0.01 or d >= len0 then ok_line = false end
end
T.check(ok_line, "on the direct path to DELTA, before it")
local a1 = legs[1].fix
local brg, dist = R.course(35.5, 140.5, a1.lat, a1.lon)
local cpt = R.course(a1.lat, a1.lon, 37.0, 140.5)
T.check(a1.kind == "PBD" and a1.place.ident == "ALPHA" and math.abs(brg - a1.brg) < 1e-6 and math.abs(dist - a1.dist) < 1e-6,
    "ALP01: from ALPHA, its bearing and distance")
T.check(math.abs(((brg - cpt) % 360) - 90) < 0.5, "abeam ALPHA: square to the path (FMSPG p.136)")
T.check(legs[1].dto and legs[1].dto_exec and not legs[4].dto and not legs[4].dto_exec, "the direct-to's first leg the first abeam point's")
T.check(not legs[2].alt and not legs[2].spd, "no constraints (FMSPG p.137)")
T.equal(R.intc_crs(st, 300), R.INVALID_ENTRY, "no INTC CRS after it (FMSPG p.139's figure)")
T.equal(R.abeam_points(st, ppos), R.INVALID_ENTRY, "once")
R.exec(st, {lat = 35.51, lon = 140.99})
T.check(R.legs(st.rte)[1].from.lat == 35.51, "EXEC: from where the airplane is then")
local xp = R.to_fms(st.rte, "2610")
T.check(xp:find("\n28 ALP01 DRCT ") and xp:find("\n28 CHA03 DRCT ") and xp:find("\n11 DELTA DRCT "), "X-Plane's flight plan: the abeam points as lat/lon rows")
-- another direct-to past ALP01 and BRA02: a new point from ALPHA, the
-- lowest number free (estimate)
R.direct_to(st, R.legs(st.rte)[3].fix, nil, {lat = 35.6, lon = 141.2})
R.abeam_points(st, {lat = 35.6, lon = 141.2})
T.equal(idents(st), "ALP04 BRA05 CHA03 DELTA", "ALP01's from ALPHA again (FMSPG p.136); 01-03 still the active route's: 04 and 05")
R.erase(st)
-- a change removes the prompt (FCOM p.1334); INTC CRS too
R.direct_to(st, fix("DELTA"), nil, ppos)
R.set_constraint(st, 1, {alt = 10000}, 35000)
T.check(not R.abeam_offered(st), "another change: no ABEAM PTS>")
R.erase(st)
R.direct_to(st, fix("DELTA"), nil, ppos)
R.intc_crs(st, 10)
T.check(not R.abeam_offered(st), "INTC CRS: no ABEAM PTS> (FCOM p.1334)")
R.erase(st)
-- a direct-to waypoint not in the route: none passed by
R.direct_to(st, fix("ZZV"), nil, ppos)
local before = idents(st)
T.equal(R.abeam_points(st, ppos), nil, "ABEAM PTS to ZZV, not in the route")
T.check(idents(st) == before and R.abeam_selected(st), "no points: SELECTED (estimate)")
R.erase(st)
-- procedures: not their points but a departure's last (FMSPG p.137)
st.rte.legs[1].proc, st.rte.legs[2].proc, st.rte.legs[3].proc = "SID", "SID", nil
R.direct_to(st, fix("DELTA"), nil, ppos)
R.abeam_points(st, ppos)
T.equal((idents(st):gsub("%d", "#")), "BRA## CHA## DELTA", "ALPHA a SID's point: none; BRAVO the SID's last: one")
R.erase(st)
-- a lat/lon waypoint's a lat/lon one; 700 nm across at most (FMSPG p.136-137)
st = R.new(N, db)
st.rte.legs = {{via = "DIRECT", fix = {kind = "LL", ident = "N40E148", lat = 40, lon = 148}},
    {via = "DIRECT", fix = {kind = "WPT", ident = "FARAW", lat = 41, lon = 157}},
    {via = "DIRECT", fix = {kind = "WPT", ident = "ENDPT", lat = 45, lon = 140.5}}}
st.active = true
R.direct_to(st, st.rte.legs[3].fix, nil, {lat = 35, lon = 140.5})
R.abeam_points(st, {lat = 35, lon = 140.5})
T.check(idents(st):match("^N4%dE140 ENDPT$"), "N40E148 abeam: a lat/lon waypoint (N4xE140); FARAW 750 nm across: none: " .. idents(st))

-- the waypoints the crew defines (step 7e3a; FCOM p.1245, p.1249-1250)
local ll = R.parse_latlon("N47W008")
T.check(ll and ll.kind == "LL" and ll.ident == "N47W008" and ll.lat == 47 and ll.lon == -8, "N47W008")
ll = R.parse_latlon("N4715.4W00803.4")
T.check(ll and ll.ident == "N47W008" and math.abs(ll.lat - (47 + 15.4 / 60)) < 1e-9 and math.abs(ll.lon + (8 + 3.4 / 60)) < 1e-9,
    "N4715.4W00803.4: shown N47W008 (FCOM p.1250)")
ll = R.parse_latlon("S3330.0E151")
T.check(ll and ll.ident == "S33E151" and math.abs(ll.lat + 33.5) < 1e-9 and ll.lon == 151, "the minutes on one part only: S3330.0E151")
T.check(not R.parse_latlon("N47W08") and not R.parse_latlon("N4760.0W008") and not R.parse_latlon("N91E000")
    and not R.parse_latlon("N47W181") and not R.parse_latlon("ALPHA") and not R.parse_latlon("N4715W008"),
    "not: two digits of longitude, 60 minutes, 91 N, 181 W, an identifier, minutes without the tenth")
local e = R.parse_pbd("SEA330/10")
T.check(e and e.place == "SEA" and e.brg == 330 and e.dist == 10 and not e.place2, "SEA330/10")
e = R.parse_pbd("ABC180.0/026.4")
T.check(e and e.place == "ABC" and e.brg == 180 and math.abs(e.dist - 26.4) < 1e-9, "ABC180.0/026.4 (FIX INFO's copy: FCOM p.1359)")
e = R.parse_pbd("SEA240/OLM320")
T.check(e and e.place == "SEA" and e.brg == 240 and e.place2 == "OLM" and e.brg2 == 320 and not e.dist, "SEA240/OLM320")
e = R.parse_pbd("ZA001090/5")
T.check(e and e.place == "ZA001" and e.brg == 90 and e.dist == 5, "a place with digits: ZA001090/5")
e = R.parse_pbd("SEA360/7")
T.check(e and e.brg == 0, "360: north")
T.check(not R.parse_pbd("SEA361/10") and not R.parse_pbd("SEA330/0") and not R.parse_pbd("SEA33/10") and not R.parse_pbd("330/10")
    and not R.parse_pbd("250/10000A") and not R.parse_pbd("SEA330/1000") and not R.parse_pbd("ABCDEF330/10"),
    "not: 361, distance 0, two digits of bearing, no place, a constraint, 1000 nm, a place of six")
st = R.new(N, db)
R.set_origin(st, "ZZAA")
R.set_dest(st, "ZZBB")
local alpha, bravo = fix("ALPHA"), fix("BRAVO")
local f1 = R.pbd_fix(st, R.parse_pbd("ALPHA097/10"), alpha)
local c1, d1 = R.course(alpha.lat, alpha.lon, f1.lat, f1.lon)
T.check(f1.kind == "PBD" and f1.ident == "ALP01" and math.abs(d1 - 10) < 1e-6 and math.abs(c1 - 90) < 1e-6,
    "ALPHA097/10: ALP01, 10 nm on 090 true (097 magnetic, the variation 7 W)")
R.add_to(st, f1)
T.equal(R.pbd_fix(st, R.parse_pbd("ALPHA180/5"), alpha).ident, "ALP02", "the next number (FCOM p.1250)")
local cands = R.candidates(st, "ALP01", 35, 140)
T.check(#cands == 1 and cands[1] == f1, "ALP01 by its name: the route's")
T.equal(#R.candidates(st, "ALP01", 35, 140, true), 0, "but not for the database's points alone (REF NAV DATA, FIX INFO)")
-- place bearing/place bearing: ALPHA 097 (090 true) and BRAVO 142 (135
-- true) meet east of ALPHA
local f2 = R.pbd_fix(st, R.parse_pbd("ALPHA097/BRAVO142"), alpha, bravo)
local ca = R.course(alpha.lat, alpha.lon, f2.lat, f2.lon)
local cb = R.course(bravo.lat, bravo.lon, f2.lat, f2.lon)
T.check(f2.ident == "ALP02" and math.abs(ca - 90) < 0.01 and math.abs(cb - 135) < 0.01,
    "ALPHA097/BRAVO142: on both radials (" .. string.format("%.3f %.3f", ca, cb) .. ")")
T.equal(R.pbd_fix(st, R.parse_pbd("ALPHA097/BRAVO007"), alpha, bravo), nil, "radials that do not meet: none")

-- FIX INFO's geometry (step 7e3b; FCOM p.1358-1359; FMSPG p.166-169): the
-- route RW16R, ALPHA, BRAVO, CHARL; the airplane at 35 N 140 E, just
-- short of RW16R; a fix 12.9 nm east of ALPHA-BRAVO
st = R.new(N, db)
R.set_origin(st, "ZZAA")
R.set_dest(st, "ZZBB")
R.set_runway(st, "16R")
R.add_to(st, fix("ALPHA"))
R.add_via(st, "Z1")
R.add_to(st, fix("CHARL"))
local here = {lat = 35, lon = 140}
T.equal(R.fix_path(st, here), nil, "no active route: no path")
R.activate(st)
R.exec(st)
local path = R.fix_path(st, here)
T.check(path and #path.segs == 3, "the path: RW16R-ALPHA, ALPHA-BRAVO, BRAVO-CHARL")
T.check(path.at < 0 and path.at > -1, "the airplane just short of the first segment's start: " .. path.at)
local seg1 = select(2, R.course(35.01, 140.005, 35.5, 140.5))
local fx = {lat = 35.95, lon = 140.7646}
local across = (140.7646 - 140.5) * 60 * math.cos(math.rad(35.95))
local ab = R.fix_abeam(path, fx)
local _, ab_d = R.course(fx.lat, fx.lon, ab.lat, ab.lon)
T.check(math.abs(ab.lon - 140.5) < 1e-6 and math.abs(ab.lat - 35.95) < 0.01, "ABEAM: on ALPHA-BRAVO at the fix's latitude")
T.near(ab_d, across, 0.1, "square to it: " .. string.format("%.2f", ab_d) .. " nm")
T.near(ab.dtg, seg1 + (ab.lat - 35.5) * 60 - path.at, 0.1, "its distance to go along the path")
local rx = R.fix_radial(path, fx, 270, 512)
T.check(rx and math.abs(rx.lon - 140.5) < 1e-6 and math.abs(rx.lat - 35.95) < 0.01, "the radial 270 true: across ALPHA-BRAVO")
T.equal(R.fix_radial(path, fx, 90, 512), nil, "090: away from the route: none")
T.equal(R.fix_radial(path, fx, 270, 10), nil, "beyond the radial's reach: none")
local cx = R.fix_circle(path, fx, 20)
local _, cx_d = R.course(fx.lat, fx.lon, cx.lat, cx.lon)
local h = math.sqrt(20 ^ 2 - across ^ 2) / 60
T.check(math.abs(cx.lon - 140.5) < 1e-6 and math.abs(cx.lat - (35.95 - h)) < 0.01 and math.abs(cx_d - 20) < 0.01,
    "the circle of 20 nm: the nearer crossing, on ALPHA-BRAVO (FCOM p.1358: the closest of the two)")
T.equal(R.fix_circle(path, fx, 5), nil, "a circle short of the route: none")
T.equal(R.fix_abeam(path, {lat = 34.5, lon = 142.0}), nil, "no segment square to it: none (FMSPG p.168: INVALID ENTRY)")
local fx2 = {lat = 35.15, lon = 140.40}
local past = R.fix_path(st, {lat = 35.45, lon = 140.45})
T.check(past.at > 0 and R.fix_abeam(past, fx2).dtg < 0, "a fix abeam the first leg, the airplane past it: negative (FMSPG p.168)")

-- along-track waypoints (2026-12-16; FCOM p.1251; FMSPG p.141, p.212-214)
local a = R.parse_along("VAMPS/25")
T.check(a and a.place == "VAMPS" and a.dist == 25, "VAMPS/25: 25 nm after VAMPS (FCOM p.1251)")
a = R.parse_along("ELN/-30")
T.check(a and a.place == "ELN" and a.dist == -30, "ELN/-30: 30 nm before ELN")
a = R.parse_along("SFO/-35.5")
T.check(a and a.place == "SFO" and a.dist == -35.5, "SFO/-35.5: a tenth")
T.check(not R.parse_along("VAMPS/0") and not R.parse_along("VAMPS/-0") and not R.parse_along("VAMPS/1000")
    and not R.parse_along("/25") and not R.parse_along("ABCDEF/10") and not R.parse_along("1ABC/10")
    and not R.parse_along("VAMPS/+25") and not R.parse_along("VAMPS/25A") and not R.parse_along("N47W008/10")
    and not R.parse_along("VAMPS") and not R.parse_along("SEA330/10"),
    "not: 0, -0, 1000 nm, no place, a place of six, a digit first, a plus, a letter after, a lat/lon, no slash, a place/bearing/distance")
-- the route RW16R, ALPHA, Z1 to DELTA: 30 nm legs north along 140.5 E
st = R.new(N, db)
R.set_origin(st, "ZZAA")
R.set_dest(st, "ZZBB")
R.set_runway(st, "16R")
R.add_to(st, fix("ALPHA"))
R.add_via(st, "Z1")
R.add_to(st, fix("DELTA"))
T.equal(idents(st), "ALPHA BRAVO CHARL DELTA", "the route")
local err, af = R.along_entry(st, 2, R.parse_along("BRAVO/10"))
T.check(not err and af.kind == "PBD" and af.ident == "BRA01" and af.along == 10 and af.place.ident == "BRAVO",
    "BRAVO/10 over BRAVO: BRA01 (FCOM p.1251)")
local function from_to(p, lat, lon) return R.course(lat, lon, p.lat, p.lon) end
local c_b, d_b = from_to(af, 36, 140.5)
T.check(math.abs(d_b - 10) < 1e-6 and math.abs((c_b + 180) % 360 - 180) < 1e-6, "10 nm after BRAVO, on the way to CHARL (north)")
T.equal(idents(st), "ALPHA BRAVO BRA01 CHARL DELTA", "inserted after BRAVO, no discontinuity")
T.equal(segs(st), "DIRECT ALPHA, Z1 DELTA", "on Z1's leg: the RTE page's segments as before (estimate)")
err, af = R.along_entry(st, 4, R.parse_along("CHARL/-5"))
local c_c, d_c = from_to(af, 36.5, 140.5)
T.check(not err and af.ident == "CHA02" and math.abs(d_c - 5) < 1e-6 and math.abs(c_c - 180) < 1e-6 and af.along == -5,
    "CHARL/-5 over CHARL: CHA02 5 nm before it, the next number (FCOM p.1250)")
T.equal(idents(st), "ALPHA BRAVO BRA01 CHA02 CHARL DELTA", "inserted before CHARL")
T.equal(R.along_entry(st, 2, R.parse_along("BRAVO/10")), R.INVALID_ENTRY, "BRAVO/10 again: on BRA01 (FMSPG p.214: not on another waypoint)")
T.equal(R.along_entry(st, 2, R.parse_along("BRAVO/12")), R.INVALID_ENTRY, "BRAVO/12: past BRA01 (FCOM p.1251: less than the way to the next)")
T.equal(R.along_entry(st, 6, R.parse_along("DELTA/5")), R.INVALID_ENTRY, "DELTA/5: no waypoint after DELTA")
local rw = R.shown(st).runway
local _, to_alpha = R.course(rw.lat, rw.lon, 35.5, 140.5)
err, af = R.along_entry(st, 1, R.parse_along("ALPHA/-5"))
T.check(not err and af.ident == "ALP03" and math.abs(select(2, R.course(af.lat, af.lon, 35.5, 140.5)) - 5) < 1e-6,
    "ALPHA/-5: on the way from the runway (estimate: the first leg's start as the previous waypoint)")
T.equal(R.along_entry(st, 2, R.parse_along("ALPHA/-" .. math.ceil(to_alpha))), R.INVALID_ENTRY, "ALPHA/-" .. math.ceil(to_alpha) .. ": before the runway")
T.equal(R.shown(st).legs[1].via, R.DIRECT, "ALP03's leg DIRECT, as ALPHA's")
T.equal(R.shown(st).legs[4].via, "Z1", "BRA01's on Z1")
R.add_to(st, R.parse_latlon("N37E141"))
T.equal(R.along_entry(st, 8, {place = "N37E141", dist = -5}), R.INVALID_ENTRY, "not from a latitude/longitude waypoint (FCOM p.1251)")
R.legs_entry(st, 3, fix("ZZV"))
T.equal(idents(st), "ALP03 ALPHA ZZV DISC BRAVO BRA01 CHA02 CHARL DELTA N37E141", "ZZV inserted, a discontinuity after it")
T.equal(R.along_entry(st, 3, R.parse_along("ZZV/1")), R.INVALID_ENTRY, "ZZV/1: a discontinuity after it")
T.equal(R.along_entry(st, 5, R.parse_along("BRAVO/-1")), R.INVALID_ENTRY, "BRAVO/-1: a discontinuity before it")
-- the active route: an along-track waypoint on the first line is a DIRECT
-- TO it (FMSPG p.141; the LEGS page's entry: B744.fms.pages.legs.lua)
st = R.new(N, db)
R.set_origin(st, "ZZAA")
R.set_dest(st, "ZZBB")
R.add_to(st, fix("ALPHA"))
R.add_via(st, "Z1")
R.add_to(st, fix("DELTA"))
R.activate(st)
R.exec(st)
T.equal(R.along_place(R.shown(st), "CHARL"), 3, "CHARL the third leg")
err, af = R.along_entry(st, 3, R.parse_along("CHARL/-10"))
T.check(not err and af.ident == "CHA01" and R.status(st) ~= "", "CHARL/-10 on the active route: CHA01 in a modification")
T.equal(R.direct_to(st, af, nil, {lat = 35.2, lon = 140.4}), nil, "then DIRECT TO it")
T.equal(idents(st), "CHA01 CHARL DELTA", "the legs before it gone, no discontinuity")
T.check(R.shown(st).legs[1].dto and not R.shown(st).legs[2].dto, "the direct-to its leg, CHARL's from CHA01")

-- latitude or longitude reporting points (2026-12-16; FCOM p.1251
-- (11.31.17)): the form
local rp = R.parse_report("W060-10")
T.check(rp and rp.lon and rp.value == -60 and rp.step == 10, "W060-10: W060, then every ten degrees (FCOM p.1251)")
rp = R.parse_report("N50-5")
T.check(rp and not rp.lon and rp.value == 50 and rp.step == 5, "N50-5: N50, every five degrees of latitude")
rp = R.parse_report("S33-3")
T.check(rp and not rp.lon and rp.value == -33 and rp.step == 3, "S33-3: south negative")
rp = R.parse_report("E170-10")
T.check(rp and rp.lon and rp.value == 170, "E170-10")
T.check(R.parse_report("W60-10") == false and R.parse_report("N050-5") == false and R.parse_report("W060-0") == false
    and R.parse_report("W181-10") == false and R.parse_report("N91-1") == false and R.parse_report("W060-100") == false,
    "of the form, out of range: false (INVALID ENTRY): two longitude digits, three latitude digits, 0, W181, N91, 100")
T.check(R.parse_report("W060/10") == nil and R.parse_report("W060") == nil and R.parse_report("W060-") == nil
    and R.parse_report("N47W008") == nil and R.parse_report("VAMPS/25") == nil and R.parse_report("X060-10") == nil
    and R.parse_report("W060-1.5") == nil,
    "other entries: nil (a slash, no increment, a latitude/longitude waypoint, along-track, X, a tenth)")

-- the great circle's latitude at a longitude (the test's own formula,
-- Ed Williams' Aviation Formulary "latitude of a point on a great circle")
local function gc_lat(a, b, lon)
    local r = math.pi / 180
    local p1, p2, l1, l2, l = a.lat * r, b.lat * r, a.lon * r, b.lon * r, lon * r
    return math.atan((math.sin(p1) * math.cos(p2) * math.sin(l - l2) - math.sin(p2) * math.cos(p1) * math.sin(l - l1))
        / (math.cos(p1) * math.cos(p2) * math.sin(l1 - l2))) / r
end
local function ll(s) return R.parse_latlon(s) end
local function ll_route(points)
    local s = R.new(N, db)
    R.set_origin(s, "ZZAA")
    R.set_dest(s, "ZZBB")
    for _, p in ipairs(points) do R.add_to(s, ll(p)) end
    return s
end
local function name(lat, lon)
    return string.format("%s%02d%s%03d", lat >= 0 and "N" or "S", math.floor(math.abs(lat)), lon >= 0 and "E" or "W", math.floor(math.abs(lon)))
end
-- westbound over the North Atlantic: N50W008, N52W033, N50W057, N45W065
st = ll_route({"N50W008", "N52W033", "N50W057", "N45W065"})
local P = {ll("N50W008"), ll("N52W033"), ll("N50W057"), ll("N45W065")}
T.equal(idents(st), "N50W008 N52W033 N50W057 N45W065", "a route of latitude/longitude waypoints")
local want = {
    name(gc_lat(P[1], P[2], -20), -20), name(gc_lat(P[1], P[2], -30), -30), "N52W033",
    name(gc_lat(P[2], P[3], -40), -40), name(gc_lat(P[2], P[3], -50), -50), "N50W057",
    name(gc_lat(P[3], P[4], -60), -60), "N45W065"}
local n
err, n = R.report_entry(st, 2, R.parse_report("W020-10"))
T.check(not err and n == 5, "W020-10 on N52W033's line: five waypoints (FCOM p.1251): " .. tostring(err or n))
T.equal(idents(st), "N50W008 " .. table.concat(want, " "), "W020, W030, W040, W050, W060 in the route's order, to the end")
local legs = R.shown(st).legs
T.check(legs[2].fix.kind == "LL" and legs[2].fix.lon == -20 and math.abs(legs[2].fix.lat - gc_lat(P[1], P[2], -20)) < 1e-6,
    "the W020 point on the great circle N50W008-N52W033 at W020 exactly: " .. legs[2].fix.lat)
T.check(math.abs(legs[8].fix.lat - gc_lat(P[3], P[4], -60)) < 1e-6 and legs[8].fix.lon == -60, "and W060 on N50W057-N45W065")
T.equal(legs[2].via, R.DIRECT, "on a DIRECT leg: DIRECT")
T.equal(R.status(st), "", "the route not active: changed as it is (no MOD)")
-- before the first reporting point only (FCOM p.1251)
st = ll_route({"N50W008", "N52W033", "N50W057", "N45W065"})
T.equal(R.report_entry(st, 3, R.parse_report("W020-10")), R.INVALID_ENTRY,
    "W020-10 on N50W057's line: W020 not from there on (FCOM p.1251: on a line before the first)")
T.equal(R.report_entry(st, 2, R.parse_report("W070-10")), R.INVALID_ENTRY, "W070-10: the route never at W070")
T.equal(R.report_entry(st, 2, false), R.INVALID_ENTRY, "an entry of the form out of range: INVALID ENTRY")
T.equal(R.report_entry(st, 6, R.parse_report("W020-10")), R.INVALID_ENTRY, "on the line after the end")
T.equal(idents(st), "N50W008 N52W033 N50W057 N45W065", "the route as it was")
-- a waypoint on a crossing is that point (estimate)
st = ll_route({"N50W008", "N52W030", "N50W057", "N45W065"})
err, n = R.report_entry(st, 2, R.parse_report("W020-10"))
local Q = {ll("N50W008"), ll("N52W030"), ll("N50W057")}
T.check(not err and n == 4, "W020-10 with N52W030 on W030: four new (W030 the waypoint): " .. tostring(err or n))
T.equal(idents(st), table.concat({"N50W008", name(gc_lat(Q[1], Q[2], -20), -20), "N52W030", name(gc_lat(Q[2], Q[3], -40), -40),
    name(gc_lat(Q[2], Q[3], -50), -50), "N50W057", name(gc_lat(Q[3], ll("N45W065"), -60), -60), "N45W065"}, " "),
    "N52W030 not repeated")
st = ll_route({"N50W020", "N52W030", "N50W040"})
T.equal(R.report_entry(st, 2, R.parse_report("W030-10")), R.INVALID_ENTRY, "W030-10 with W030 and W040 waypoints already: none to add (estimate)")
T.equal(R.report_entry(st, 3, R.parse_report("W030-10")), R.INVALID_ENTRY, "on N50W040's line: its leg starts on W030, not ahead")
T.equal(R.report_entry(st, 2, R.parse_report("W020-10")), R.INVALID_ENTRY, "W020-10 on the line after N50W020: its leg starts on W020, not ahead")
-- latitude, southbound: N54-2 from N55W020 to N49W025
st = ll_route({"N55W020", "N49W025"})
err, n = R.report_entry(st, 2, R.parse_report("N54-2"))
legs = R.shown(st).legs
T.check(not err and n == 3 and legs[2].fix.lat == 54 and legs[3].fix.lat == 52 and legs[4].fix.lat == 50,
    "N54-2 southbound: N54, N52, N50 (every two degrees on the route's way): " .. idents(st))
T.check(legs[2].fix.ident:sub(1, 4) == "N54W" and legs[4].fix.ident:sub(1, 4) == "N50W", "named by their whole degrees: " .. legs[2].fix.ident)
-- across 180 eastbound: E170-10 from N35E160 to N45W160
st = ll_route({"N35E160", "N45W160"})
err, n = R.report_entry(st, 2, R.parse_report("E170-10"))
legs = R.shown(st).legs
local A, B = ll("N35E160"), ll("N45W160")
T.check(not err and n == 3, "E170-10 across 180: E170, 180, W170 (W160 the waypoint): " .. tostring(err or n))
T.check(legs[2].fix.lon == 170 and legs[3].fix.lon == -180 and legs[4].fix.lon == -170,
    "the longitudes 170, -180 (180) and -170: " .. idents(st))
T.check(math.abs(legs[3].fix.lat - gc_lat(A, B, 180)) < 1e-6, "180 on the great circle")
-- a discontinuity ends it (estimate: no path beyond)
st = ll_route({"N50W008", "N52W033"})
R.add_to(st, ll("N50W057"))
R.legs_entry(st, 3, ll("N48W050"))
T.check(idents(st):find("N52W033 N48W050 DISC N50W057"), "a discontinuity after N48W050: " .. idents(st))
err, n = R.report_entry(st, 2, R.parse_report("W020-10"))
T.check(not err and n == 3 and idents(st):find("W040 N48W050 DISC N50W057$"),
    "W020-10: W020, W030 and W040, none past the discontinuity: " .. idents(st))
-- ROUTE FULL
st = ll_route({"N50W008", "N52W033", "N50W057", "N45W065"})
local max = R.MAX_WPTS
R.MAX_WPTS = 8
T.equal(R.report_entry(st, 2, R.parse_report("W020-10")), R.ROUTE_FULL, "five more than the route can hold: ROUTE FULL")
R.MAX_WPTS = max
-- the active route: its first leg ahead of the airplane only
st = ll_route({"N50W008", "N52W033", "N50W057", "N45W065"})
R.activate(st)
R.exec(st)
local here = {lat = 50.5, lon = -15}
R.direct_to(st, ll("N52W033"), nil, here)
R.exec(st, here)
T.check(idents(st) == "N52W033 N50W057 N45W065" and R.shown(st).legs[1].dto, "the active route: DIRECT TO N52W033 from N50.5 W015")
local past = {lat = 51.0, lon = -22}
T.equal(R.report_entry(st, 1, R.parse_report("W020-10"), past), R.INVALID_ENTRY,
    "the airplane past W020: W020-10 on the active waypoint's line, W020 behind: INVALID ENTRY")
err, n = R.report_entry(st, 1, R.parse_report("W030-10"), past)
legs = R.shown(st).legs
T.check(not err and n == 4 and legs[1].fix.lon == -30 and legs[2].fix.ident == "N52W033",
    "W030-10: W030 ahead on the active leg, the new active waypoint (FCOM p.1251: sequenced by the FMC): " .. idents(st))
T.check(legs[1].dto and legs[1].from and not legs[2].dto, "the direct-to's leg now W030's, N52W033's from W030")
local from = legs[1].from
T.check(math.abs(legs[1].fix.lat - gc_lat(from, ll("N52W033"), -30)) < 1e-6, "on the direct-to's great circle")
T.equal(R.status(st), "MOD", "a modification of the active route")

T.done()
