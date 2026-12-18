-- The FMC's position (the comparison's candidate 13, 2026-12-16;
-- notes/ATA-34-61-FMC.md §206): its error from the airplane's position, in
-- NM north and east, from the IRUs' errors (B747.34.irs_model.lua: each
-- IRU's position taken at its alignment and its drift) and the updating
-- (B747.68.navperf_model.lua's source). The simulation has one FMC, the
-- left (its position the CDU's, LNAV's and the ND's); the right one is
-- kept beside it for VERIFY POSITION. Logic and sources:
--  - the IRS position: with three IRUs their weighted average (FMSPG p.28;
--    ATA34_2 p.601), with two each FMC one of them (the left FMC the L or
--    C IRU, the right the C or R: ATA34_2 p.601), with one both FMCs that
--    one, position and velocity (ATA34_2 p.602). In polar operation (the
--    glue: past 84 degrees) the IRU farthest from the three's average is
--    left out and each FMC takes one of the other two, its own side's
--    first, then C; the FMC position goes slowly to that IRU's (ATA34_2
--    p.602).
--  - an IRU whose position differs from the three's last average by 30 NM
--    or more (north or east), or whose velocity differs from the three's
--    average by more than 20 kt, for five seconds is not used for the rest
--    of the flight (FMSPG p.28; ATA34_2 p.601-602).
--  - the FMC position: the IRS position and a bias the updating finds; with
--    no updating the bias is held, so the FMC position drifts with the IRS
--    position (FMSPG p.28: the FMC position relative to the IRS positions
--    is kept until GPS or radio updating comes again). GPS, DME-DME and
--    VOR/DME (with or without LOC) update it; LOC alone across the
--    localizer's course only (ATA34_2 p.601: normal to the approach path;
--    FCOM p.1240-1241); on the ground GPS only (FCOM p.1240: on the ground
--    the FMC's position from the IRS and/or GPS). DME-DME updating corrects
--    the velocity too (ATA34_2 p.602): the FMC's velocity the airplane's,
--    its position error no longer growing with the IRS's drift; with none
--    of that the FMC's velocity the IRS's (its error out for LNAV's track
--    and ground speed). PURGE's CONFIRM: the mixed IRS position (FCOM
--    p.1240; FMSPG p.75). The TO/GA switch on the ground when GPS is not
--    updating: the runway threshold or the POS SHIFT position (FCOM p.1240;
--    FMSPG p.108: the glue gives the place). No IRS position: no FMC
--    position (FCOM p.1240).
--  - VERIFY POSITION: the updating sensor's position and the FMC's differ,
--    or the left and right FMCs' positions differ (FCOM p.1435; ATA34_2
--    p.602: two IRUs' positions over a variable threshold).
-- Estimates (none in the sources): equal weights in the mix; the checks
-- of the IRUs with three in the mix only (two cannot tell which is wrong);
-- a rejected IRU used again once it is aligned again (its next flight); an
-- updating sensor's position is the airplane's (no errors of its own); the
-- FMC position goes to it with a time constant of M.TAU_S, and in polar
-- operation to its IRU's with the same; GPS updating corrects the
-- velocity as DME-DME does (VOR/DME and LOC do not: the source names
-- DME-DME only); VERIFY POSITION in the air while a difference is over the
-- RNP (a condition: it goes as the positions come together, or with CLR);
-- a change of the IRUs used (one rejected or lost) keeps the FMC position
-- where it was.
--
--   local M = B747_fmcpos_model            -- in XTLua, after dofile
--   local s = M.new()
--   local inp = M.inputs()                 -- fill it every frame
--   local out = M.update(s, inp)

local math = math  -- an upvalue: XTLua finds a global through init.lua's namespace_read (notes section 217)
local M = setmetatable({}, {})
B747_fmcpos_model = M

M.REJ_POS_NM = 30           -- FMSPG p.28; ATA34_2 p.601
M.REJ_VEL_KT = 20           -- FMSPG p.28; ATA34_2 p.602
M.REJ_S = 5                 -- ATA34_2 p.601-602
M.POLAR_LAT = 84            -- ATA34_2 p.602 (the glue's)
-- estimates
M.TAU_S = 30                -- the updating's time constant

-- the updating sources (B747.68.navperf_model.lua) that give a position
local FULL = {GPS = true, LOC_GPS = true, DD = true, LOC_DD = true, VD = true, LOC_VD = true}
local GPS = {GPS = true, LOC_GPS = true}
-- and that correct the velocity too
local VEL = {GPS = true, LOC_GPS = true, DD = true, LOC_DD = true}

local function three(v) return {v, v, v} end

function M.inputs()
    local iru = {}
    for i = 1, 3 do iru[i] = {nav = false, en = 0, ee = 0, vn = 0, ve = 0} end
    return {
        dt = 0,                 -- seconds since the last update (X-Plane's time)
        iru = iru,              -- each IRU: navigating, its position error (NM north, east), velocity error (kt)
        polar = false,          -- polar operation
        ground = true,
        src = nil,              -- the updating source (navperf's; nil or "IRS": none)
        loc_crs = nil,          -- the localizer's course (true), LOC updating alone
        rnp = 1,                -- the RNP (VERIFY POSITION)
        purge = false,          -- PURGE's CONFIRM, this update
        toga = nil,             -- the TO/GA switch's position, this update: {n, e} (its error, NM)
    }
end

-- one FMC: its IRUs, its bias (the FMC position from the IRS position) and
-- its position's error
local function fmc()
    return {used = nil, b_n = 0, b_e = 0, off_n = 0, off_e = 0, vn = 0, ve = 0,
        valid = false, vel = false}
end

function M.new()
    return {
        rej = three(false),     -- rejected for the rest of the flight
        pos_t = three(0), vel_t = three(0),
        avg_n = 0, avg_e = 0,   -- the three's last average position error
        L = fmc(), R = fmc(),
        out = {valid = false, off_n = 0, off_e = 0, vn = 0, ve = 0, irs = nil,
            mix_n = 0, mix_e = 0, r_off_n = 0, r_off_e = 0, rej = three(false),
            verify = false, updating = false},
    }
end

-- the IRUs a side's FMC takes: "3" for the mix, else the one's name
local NAMES = {"L", "C", "R"}
local ORDER = {L = {1, 2, 3}, R = {3, 2, 1}}
local function pick(s, inp, side)
    local ok = {}
    for i = 1, 3 do ok[i] = inp.iru[i].nav and not s.rej[i] end
    if ok[1] and ok[2] and ok[3] then
        if not inp.polar then return "3", ok end
        -- polar: the one farthest from the three's average out
        local an, ae = 0, 0
        for i = 1, 3 do an, ae = an + inp.iru[i].en, ae + inp.iru[i].ee end
        an, ae = an / 3, ae / 3
        -- (R first: alike, the right's own one out, the left keeps L)
        local far, fd = nil, -1
        for i = 3, 1, -1 do
            local d = (inp.iru[i].en - an) ^ 2 + (inp.iru[i].ee - ae) ^ 2
            if d > fd then far, fd = i, d end
        end
        local o = {ok[1], ok[2], ok[3]}
        o[far] = false
        for _, i in ipairs(ORDER[side or "L"]) do if o[i] then return NAMES[i], ok end end
    end
    for _, i in ipairs(ORDER[side or "L"]) do if ok[i] then return NAMES[i], ok end end
    return nil, ok
end
M.pick = pick

-- the rejection checks (three IRUs in the mix)
local function checks(s, inp, dt)
    local all = true
    for i = 1, 3 do all = all and inp.iru[i].nav and not s.rej[i] end
    if not all then
        for i = 1, 3 do s.pos_t[i], s.vel_t[i] = 0, 0 end
        return
    end
    local vn, ve = 0, 0
    for i = 1, 3 do vn, ve = vn + inp.iru[i].vn, ve + inp.iru[i].ve end
    vn, ve = vn / 3, ve / 3
    for i = 1, 3 do
        local u = inp.iru[i]
        if math.abs(u.en - s.avg_n) >= M.REJ_POS_NM or math.abs(u.ee - s.avg_e) >= M.REJ_POS_NM then
            s.pos_t[i] = s.pos_t[i] + dt
        else
            s.pos_t[i] = 0
        end
        if math.abs(u.vn - vn) > M.REJ_VEL_KT or math.abs(u.ve - ve) > M.REJ_VEL_KT then
            s.vel_t[i] = s.vel_t[i] + dt
        else
            s.vel_t[i] = 0
        end
        if s.pos_t[i] >= M.REJ_S or s.vel_t[i] >= M.REJ_S then s.rej[i] = true end
    end
    -- the next checks' reference: this average (in polar operation too)
    local an, ae = 0, 0
    for i = 1, 3 do an, ae = an + inp.iru[i].en, ae + inp.iru[i].ee end
    s.avg_n, s.avg_e = an / 3, ae / 3
end

-- the IRS position's error and velocity error for the IRUs used
local function irs_of(inp, used)
    if used == "3" then
        local n, e, vn, ve = 0, 0, 0, 0
        for i = 1, 3 do
            local u = inp.iru[i]
            n, e, vn, ve = n + u.en, e + u.ee, vn + u.vn, ve + u.ve
        end
        return n / 3, e / 3, vn / 3, ve / 3
    end
    for i = 1, 3 do
        if NAMES[i] == used then
            local u = inp.iru[i]
            return u.en, u.ee, u.vn, u.ve
        end
    end
end

-- one FMC's update: its position's error; the difference from the
-- updating sensor's (nil when none updates)
local function side(f, inp, used, k)
    local mn, me, mvn, mve = irs_of(inp, used)
    if not f.valid then
        -- a new FMC position: the IRS position's
        f.b_n, f.b_e, f.valid, f.vel = 0, 0, true, false
    elseif used ~= f.used then
        -- other IRUs: the FMC position where it was
        f.b_n, f.b_e = f.off_n - mn, f.off_e - me
    end
    f.used = used
    local jump = inp.purge or inp.toga
    if inp.purge then f.b_n, f.b_e = 0, 0 end
    if inp.toga then f.b_n, f.b_e = inp.toga[1] - mn, inp.toga[2] - me end
    local on, oe = mn + f.b_n, me + f.b_e

    -- the updating: to the sensor's position (the airplane's)
    local src = inp.src
    local full = src and FULL[src] and (GPS[src] or not inp.ground)
    local loc = not full and src == "LOC" and not inp.ground and inp.loc_crs
    local vel = full and VEL[src] or false
    local diff = nil
    if full then
        -- the velocity corrected: the error where it was, not grown with
        -- the IRS position's since
        if vel and f.vel and not jump then on, oe = f.off_n, f.off_e end
        diff = math.sqrt(on * on + oe * oe)
        on, oe = on - on * k, oe - oe * k
    elseif loc then
        -- across the localizer's course only
        local c = math.rad(inp.loc_crs)
        local pn, pe = -math.sin(c), math.cos(c)
        local x = on * pn + oe * pe
        diff = math.abs(x)
        on, oe = on - pn * x * k, oe - pe * x * k
    elseif inp.polar and used ~= "3" and not jump then
        -- polar: slowly to its IRU's position
        on, oe = mn + f.b_n * (1 - k), me + f.b_e * (1 - k)
    end
    f.b_n, f.b_e = on - mn, oe - me
    f.off_n, f.off_e = on, oe
    f.vel = vel
    if vel then f.vn, f.ve = 0, 0 else f.vn, f.ve = mvn, mve end
    return diff, mn, me
end

function M.update(s, inp)
    local out = s.out
    local dt = inp.dt or 0
    -- a rejected IRU back once it is aligned again
    for i = 1, 3 do if not inp.iru[i].nav then s.rej[i], s.pos_t[i], s.vel_t[i] = false, 0, 0 end end
    checks(s, inp, dt)
    local used = pick(s, inp, "L")
    local used_r = pick(s, inp, "R")
    out.verify, out.updating = false, false
    if not used then
        s.L.valid, s.L.used, s.R.valid, s.R.used = false, nil, false, nil
        out.valid, out.irs, out.vn, out.ve = false, nil, 0, 0
        return out
    end
    local k = 1 - math.exp(-dt / M.TAU_S)
    local diff, mn, me = side(s.L, inp, used, k)
    side(s.R, inp, used_r, k)

    -- VERIFY POSITION: in the air, a difference over the RNP
    local rnp = (inp.rnp or 1) + 1e-9
    local dlr = math.sqrt((s.L.off_n - s.R.off_n) ^ 2 + (s.L.off_e - s.R.off_e) ^ 2)
    out.verify = not inp.ground and ((diff ~= nil and diff > rnp) or dlr > rnp)

    out.valid, out.irs = true, used
    out.off_n, out.off_e = s.L.off_n, s.L.off_e
    out.vn, out.ve = s.L.vn, s.L.ve
    out.r_off_n, out.r_off_e = s.R.off_n, s.R.off_e
    out.mix_n, out.mix_e = mn, me
    out.updating = diff ~= nil
    for i = 1, 3 do out.rej[i] = s.rej[i] end
    return out
end

-- the airplane's position (degrees) moved by an error (NM north, east)
function M.moved(lat, lon, n, e)
    local k = 60 * math.max(math.cos(math.rad(lat)), 0.01)
    return lat + n / 60, (lon + e / k + 540) % 360 - 180
end
-- the error (NM north, east) of a place (degrees) from the airplane's
function M.error_of(lat, lon, plat, plon)
    local k = 60 * math.max(math.cos(math.rad(lat)), 0.01)
    return (plat - lat) * 60, ((plon - lon + 540) % 360 - 180) * k
end

return M
