-- Run from the repository root with LuaJIT: luajit tests/lighting/light_model_test.lua
-- The exterior lights' model (B747.90.light_model.lua; notes/ATA-33.md §12):
-- each light from its switch, its bus, the gear lever and the ground mode.
local T = dofile("tests/lib/check.lua")("light_model")
local L = dofile("plugins/xtlua_keysystems/scripts/B747.90.xt.lighting/B747.90.light_model.lua")

-- all switches on (or as given), all buses powered, gear lever DOWN, ground
local function input(o)
    o = o or {}
    local sw = {landing = o.landing or {true, true, true, true}, turnoff = o.turnoff or {true, true}}
    for _, k in ipairs({"taxi", "beacon", "beacon_both", "nav", "strobe", "wing", "logo"}) do
        if o[k] == nil then sw[k] = true else sw[k] = o[k] end
    end
    local ac = o.ac or {true, true, true, true}
    local function default(v, d) if v == nil then return d end return v end
    return {sw = sw, ac = ac, gsb = default(o.gsb, true), ground = default(o.ground, true),
        gear_down = default(o.gear_down, true)}
end
local NAMES = {"OUTBD L", "INBD L", "INBD R", "OUTBD R"}
local function landing(out, want, what)
    for i = 1, 4 do T.near(out.landing[i], want[i], 1e-9, what .. ": " .. NAMES[i]) end
end

-- everything on
local out = L.update(input())
landing(out, {1, 1, 1, 1}, "all on, lever DOWN: the landing lights bright")
T.check(out.turnoff[1] == 1 and out.turnoff[2] == 1 and out.taxi == 1, "on the ground: the turnoff and taxi lights on")
T.check(out.beacon == 1 and out.nav == 1 and out.strobe == 1 and out.wing == 1 and out.logo == 1,
    "the ground service bus: beacon, nav, strobe, wing, logo on")

-- the landing lights' dimming (ATA33 p.328, p.330): the lever not DOWN and the
-- side's INBD switch ON dim that side to 70 % (before, all four at 50 %)
landing(L.update(input({gear_down = false})), {0.7, 0.7, 0.7, 0.7}, "lever UP, all on: 70 %")
landing(L.update(input({gear_down = false, landing = {true, false, true, true}})), {1, 0, 0.7, 0.7},
    "lever UP, INBD L OFF: OUTBD L bright, the right dimmed")
landing(L.update(input({gear_down = false, landing = {false, false, true, false}})), {0, 0, 0.7, 0},
    "lever UP, INBD R alone: 70 %")
landing(L.update(input({gear_down = false, landing = {true, false, false, true}})), {1, 0, 0, 1},
    "lever UP, the OUTBDs alone: bright")
landing(L.update(input({landing = {true, false, false, true}})), {1, 0, 0, 1}, "lever DOWN, the OUTBDs alone: bright")
T.equal(L.LANDING_DIM, 0.7, "the dimmed ratio")

-- their AC buses (ATA33 p.330-331): INBD AC 1, OUTBD AC 3
landing(L.update(input({ac = {false, true, true, true}})), {1, 0, 0, 1}, "AC bus 1 off: the INBDs out")
landing(L.update(input({ac = {true, true, false, true}})), {0, 1, 1, 0}, "AC bus 3 off: the OUTBDs out")
landing(L.update(input({ac = {true, false, true, false}})), {1, 1, 1, 1}, "AC buses 2 and 4 off: all lit")
landing(L.update(input({gsb = false})), {1, 1, 1, 1}, "no ground service bus: the landing lights lit")

-- the ground service bus (ATA33 p.326, p.334, p.340, p.348, p.354, p.358)
out = L.update(input({gsb = false}))
for _, k in ipairs({"taxi", "beacon", "nav", "strobe", "wing", "logo"}) do
    T.equal(out[k], 0, "no ground service bus: " .. k .. " out")
end
T.check(out.turnoff[1] == 0 and out.turnoff[2] == 0, "no ground service bus: the turnoff lights out")

-- the ground mode (ATA33 p.334; FCOM p.451, p.500): turnoff and taxi only
out = L.update(input({ground = false}))
T.check(out.turnoff[1] == 0 and out.turnoff[2] == 0 and out.taxi == 0, "in the air: the turnoff and taxi lights out")
T.check(out.beacon == 1 and out.nav == 1 and out.strobe == 1 and out.wing == 1 and out.logo == 1,
    "in the air: beacon, nav, strobe, wing, logo on")
landing(out, {1, 1, 1, 1}, "in the air, lever DOWN: the landing lights bright")

-- each switch its light
out = L.update(input({landing = {false, false, false, false}, turnoff = {true, false}, taxi = false,
    beacon = false, nav = true, strobe = false, wing = true, logo = false}))
landing(out, {0, 0, 0, 0}, "the landing switches OFF")
T.check(out.turnoff[1] == 1 and out.turnoff[2] == 0, "turnoff L on, R off")
T.check(out.taxi == 0 and out.beacon == 0 and out.strobe == 0 and out.logo == 0, "taxi, beacon, strobe, logo off")
T.check(out.nav == 1 and out.wing == 1, "nav and wing on")

-- (LIGHT-12; notes/ATA-33.md §17) the beacons: LWR the lower one, BOTH the
-- upper and the lower (FCOM p.451-452; ATA33 p.348-349)
out = L.update(input({beacon = true, beacon_both = true}))
T.check(out.beacon == 1 and out.beacon_lower == 1 and out.beacon_upper == 1, "BOTH: the upper and lower beacons")
out = L.update(input({beacon = true, beacon_both = false}))
T.check(out.beacon == 1 and out.beacon_lower == 1 and out.beacon_upper == 0, "LWR: the lower beacon only")
out = L.update(input({beacon = false, beacon_both = false}))
T.check(out.beacon == 0 and out.beacon_lower == 0 and out.beacon_upper == 0, "OFF: no beacon")
out = L.update(input({beacon = true, beacon_both = true, gsb = false}))
T.check(out.beacon_lower == 0 and out.beacon_upper == 0, "BOTH without the ground service bus: no beacon")
out = L.update(input({beacon = true, beacon_both = true, ground = false}))
T.check(out.beacon_lower == 1 and out.beacon_upper == 1, "BOTH in the air: both beacons")

-- the flashes: about 48 a minute (ATA33 p.342, p.348, p.354), the first at
-- once (estimate); each flash X-Plane's own strobe flash, full brightness for
-- about 0.065 s (measured in X-Plane, notes/ATA-33.md §17), the beacons the
-- same (xenon flashtubes too: ATA33 p.342)
T.near(L.FLASH_PERIOD, 1.25, 1e-9, "the flash period: 60/48 s")
T.near(L.FLASH_LIT, 0.065, 1e-9, "a flash lit 0.065 s (X-Plane's own strobe flash)")
T.near(L.flash(0.06, L.BEACON_FLASH), 1, 1e-9, "a beacon's flash full at 0.06 s")
T.equal(L.flash(0.07, L.BEACON_FLASH), 0, "a beacon's flash over at 0.07 s")
for _, s in ipairs({{"beacon", L.BEACON_FLASH}, {"strobe", L.STROBE_FLASH}}) do
    local name, shape = s[1], s[2]
    T.equal(L.flash(nil, shape), 0, name .. ": not powered, dark")
    T.check(L.flash(0, shape) > 0.5, name .. ": a flash at once")
    T.equal(L.flash(L.FLASH_PERIOD * 0.6, shape), 0, name .. ": dark between flashes")
    T.check(L.flash(L.FLASH_PERIOD * 3 + 0.001, shape) > 0.5, name .. ": a flash each period")
    -- 60 s at 100 frames a second: 48 flashes, each lit about as long as
    -- the shape says
    local flashes, lit, was = 0, 0, false
    for i = 0, 5999 do
        local on = L.flash(i / 100, shape) > 0.5
        if on and not was then flashes = flashes + 1 end
        if on then lit = lit + 1 end
        was = on
    end
    T.equal(flashes, 48, name .. ": 48 flashes in 60 s")
    T.near(lit / 100 / 48, L.FLASH_LIT, 0.011, name .. string.format(": each flash lit %.3f s", lit / 100 / 48))
end

-- (7-2d) the emergency lights (ATA33 p.264-268; FCOM p.452-453, p.547)
local E = {[L.EMER_OFF] = "OFF", [L.EMER_ARMED] = "ARMED", [L.EMER_ON] = "ON"}
for _, c in ipairs({
    -- P5, cabin, DC bus 4 -> lit, >EMER LIGHTS
    {L.EMER_ARMED, false, true, false, false},
    {L.EMER_ARMED, false, false, true, false},
    {L.EMER_OFF, false, false, false, true},
    {L.EMER_OFF, false, true, false, true},
    {L.EMER_ON, false, true, true, true},
    {L.EMER_ARMED, true, true, true, true},
    {L.EMER_OFF, true, true, true, true},
}) do
    local lit, msg = L.emer(c[1], c[2], c[3])
    local what = E[c[1]] .. (c[2] and ", cabin ON" or "") .. (c[3] and ", DC bus 4" or ", no DC bus 4")
    T.equal(lit, c[4], what .. ": lit")
    T.equal(msg, c[5], what .. ": >EMER LIGHTS")
end

-- (7-2e) the flight deck lighting's power (ATA33 p.20-50, p.70-78; FCOM
-- p.438-441, p.501)
local function power(ac, stby, gsb, bat, storm)
    return L.cockpit({ac = ac, stby = stby, gsb = gsb, bat = bat, storm = storm})
end
local ALL = {true, true, true, true}
local c = power(ALL, true, true, true, false)
for _, k in ipairs({"capt_panel", "overhead", "fo_panel", "capt_flood", "fo_flood", "glareshield_flood",
    "aisle_flood", "dome", "maps"}) do
    T.equal(c[k], L.KNOB, "all buses: " .. k .. " by its knob")
end
c = power(ALL, true, true, true, true)
T.equal(c.capt_flood, L.MAX, "STORM: the captain's flood at its maximum")
T.equal(c.aisle_flood, L.MAX, "STORM: the aisle stand flood at its maximum")
T.equal(c.dome, L.MAX, "STORM: the dome past its knob")
T.equal(c.capt_panel, L.KNOB, "STORM: the panel lighting by its knob")
c = power({true, true, true, false}, true, true, true, false)
T.equal(c.capt_panel, L.FIXED, "AC bus 4 lost: the captain's panel fixed from the standby bus")
T.equal(c.overhead, L.FIXED, "AC bus 4 lost: the overhead fixed")
T.equal(c.capt_flood, L.FIXED, "AC bus 4 lost: the captain's flood fixed (R7734)")
T.equal(c.fo_panel, L.KNOB, "AC bus 4 lost: the F/O's panel by its knob (AC bus 3)")
c = power({true, true, true, false}, false, true, true, true)
T.equal(c.capt_panel, L.OFF, "AC bus 4 and the standby bus lost: the captain's panel off")
c = power({true, true, false, true}, true, true, true, true)
T.equal(c.fo_panel, L.OFF, "AC bus 3 lost: the F/O's panel off")
T.equal(c.fo_flood, L.OFF, "AC bus 3 lost: the F/O's flood off, STORM or not")
T.equal(c.maps, L.OFF, "AC bus 3 lost: the map lights off")
c = power(ALL, true, false, true, false)
T.equal(c.aisle_flood, L.FIXED, "the ground service bus lost: the aisle stand flood dim (fixed resistor)")
T.equal(c.dome, L.FIXED, "the ground service bus lost: the domes fixed from the battery bus")
c = power(ALL, true, false, true, true)
T.equal(c.dome, L.FIXED, "no ground service bus: STORM does not brighten the dome")
c = power({false, false, false, false}, true, false, true, true)
T.equal(c.capt_panel, L.FIXED, "the batteries and the standby bus alone: the standby panel lighting")
T.equal(c.aisle_flood, L.MAX, "the batteries alone, STORM: the aisle stand flood at its maximum")
T.equal(c.capt_flood, L.FIXED, "the batteries alone: the captain's flood fixed from the standby bus")
c = power({false, false, false, false}, false, false, false, true)
for _, k in ipairs({"capt_panel", "capt_flood", "aisle_flood", "dome", "maps"}) do
    T.equal(c[k], L.OFF, "no power: " .. k .. " off")
end
T.done()
