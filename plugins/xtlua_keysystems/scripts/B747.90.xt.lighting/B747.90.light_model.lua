-- 747-400 exterior lights without X-Plane (7-2b; docs/overhaul/notes/
-- ATA-33.md §12): each light on from its P5 switch, its power and, for
-- some, the gear lever or the ground mode (ATA33 p.318-358; FCOM p.450-452,
-- p.500):
--  - landing (OUTBD L, INBD L, INBD R, OUTBD R): R INBD on AC bus 1, R
--    OUTBD on AC bus 3 (ATA33 p.330-331; the left the same: estimate).
--    With the gear lever not DOWN, the INBD switch ON dims that side's
--    INBD and OUTBD to 70 % (R1042); with the INBD switch OFF the OUTBD is
--    bright whatever the lever (ATA33 p.328, p.330; the left the same:
--    estimate. Before, all four at 50 % with the lever not DOWN)
--  - runway turnoff L and R: the ground service bus, the ground mode only
--    (R7333: ATA33 p.334-335; the PSEU's primary ground relay: estimate)
--  - taxi: the ground mode only (FCOM p.451; its power not in the sources:
--    the ground service bus, estimate)
--  - nav, beacon (LWR or BOTH), strobe, logo, wing: the ground service bus
--    (ATA33 p.326, p.340, p.348, p.354, p.358)
--  - (LIGHT-12; notes/ATA-33.md §17) the red anti-collision beacons: LWR
--    the lower one, BOTH the upper and the lower (FCOM p.451-452; ATA33
--    p.348-349: the BEACON switch's two poles)
-- and the anti-collision lights' flashes (M.flash).
-- Pure: the glue gives the switches (on or not), the buses and the PSEU's
-- ground, and writes X-Plane's lights.
--   local L = B747_light_model                     -- in XTLua, after dofile
--   local L = dofile(".../B747.90.light_model.lua") -- in the tests
local M = setmetatable({}, {})
B747_light_model = M

M.LANDING_DIM = 0.7
-- the landing lights in X-Plane's order (landing_lights_switch[0..3]):
-- OUTBD L, INBD L, INBD R, OUTBD R; their AC buses (1-4) and their side's
-- INBD light
M.LANDING_BUS = {3, 1, 1, 3}
M.LANDING_INBD = {2, 2, 3, 3}

-- inp: sw = {landing = {OBL, IBL, IBR, OBR}, turnoff = {L, R}, taxi, beacon
-- (LWR or BOTH), beacon_both (BOTH), nav, strobe, wing, logo} (true: on),
-- ac = {AC buses 1-4 powered}, gsb (the ground service bus), ground (the
-- PSEU's), gear_down (the lever DOWN). Returns {landing = {4 ratios},
-- turnoff = {L, R}, taxi, beacon (either beacon), beacon_lower,
-- beacon_upper, nav, strobe, wing, logo} (0 or 1)
function M.update(inp)
    local sw = inp.sw
    local out = {landing = {}, turnoff = {}}
    for i = 1, 4 do
        local lit = sw.landing[i] and inp.ac[M.LANDING_BUS[i]]
        local dim = not inp.gear_down and sw.landing[M.LANDING_INBD[i]]
        out.landing[i] = lit and (dim and M.LANDING_DIM or 1) or 0
    end
    local gsb = inp.gsb
    local function on(v) return v and 1 or 0 end
    for i = 1, 2 do out.turnoff[i] = on(sw.turnoff[i] and gsb and inp.ground) end
    out.taxi = on(sw.taxi and gsb and inp.ground)
    out.beacon = on(sw.beacon and gsb)
    out.beacon_lower = out.beacon
    out.beacon_upper = on(sw.beacon and sw.beacon_both and gsb)
    out.nav = on(sw.nav and gsb)
    out.strobe = on(sw.strobe and gsb)
    out.wing = on(sw.wing and gsb)
    out.logo = on(sw.logo and gsb)
    return out
end

-- (LIGHT-12; notes/ATA-33.md §17) the anti-collision lights' flashes: the
-- two red beacons and the three white strobes are all xenon flashtubes,
-- each with its own power supply giving about 48 flashes a minute (ATA33
-- p.342, p.348, p.354). Each flasher counts from its own power-on, its first
-- flash at once (estimate: the supply's charging time is not in the
-- sources). The flash is X-Plane's own strobe flash: full brightness for
-- about 0.065 s (measured in X-Plane 12, §17; X-Plane's own strobes flash 60
-- a minute, its own beacons swell and fade like a rotating beacon, about 38
-- a minute)
M.FLASH_PERIOD = 60 / 48
M.FLASH_LIT = 0.065
M.BEACON_FLASH = {{0, 1}, {M.FLASH_LIT, 1}, {M.FLASH_LIT, 0}}
M.STROBE_FLASH = M.BEACON_FLASH
-- a flasher's brightness `age` seconds after its power came on (nil: not
-- powered, 0): the shape's points {t, brightness} over a period, the first
-- at 0, straight between them
function M.flash(age, shape)
    if not age then return 0 end
    local t = age % M.FLASH_PERIOD
    for i = 2, #shape do
        local a, b = shape[i - 1], shape[i]
        if t < b[1] then return a[2] + (b[2] - a[2]) * (t - a[1]) / (b[1] - a[1]) end
    end
    return shape[#shape][2]
end

-- the emergency lights (7-2d; notes/ATA-33.md §14): P5's EMER LIGHTS
-- (OFF, ARMED, ON) and the cabin's switch (door 1L). Lit by the cabin's
-- switch, by ON, or ARMED when DC bus 4 fails (ATA33 p.264, p.266; FCOM
-- p.452-453, p.504); >EMER LIGHTS when P5 is not ARMED or the cabin's
-- switch lit them (FCOM p.547; ATA33 p.268). The packs' 15 minutes and
-- more (FCOM p.504) are not modelled
M.EMER_OFF, M.EMER_ARMED, M.EMER_ON = 0, 1, 2
-- sw: P5's position; cabin: the cabin's switch on; dc4: DC bus 4 powered.
-- Returns lit, the >EMER LIGHTS advisory
function M.emer(sw, cabin, dc4)
    local lit = cabin or sw == M.EMER_ON or (sw == M.EMER_ARMED and not dc4)
    return lit, sw ~= M.EMER_ARMED or cabin
end

-- the flight deck lighting's power (7-2e, LIGHT-07; notes/ATA-33.md §2.1,
-- §4.1; ATA33 p.20-50, p.70-78; FCOM p.438-441, p.501). Each group's mode:
-- M.KNOB (its knob), M.FIXED (a fixed brightness from the standby or the
-- battery bus), M.MAX (STORM) or M.OFF.
--  - the captain's panel, overhead, glareshield and aisle stand integral
--    lighting on AC bus 4; without it the main standby bus lights a fixed
--    set (ATA33 p.24, p.36, p.42, p.50);
--  - the F/O's panel on AC bus 3 (ATA33 p.28-30; on its loss: not in the
--    sources, off);
--  - the captain's and centre floods: their dimmer on AC bus 3 through
--    R7734, which AC bus 4 energises; without AC bus 4 the standby bus,
--    fixed (ATA33 p.20, p.26; without AC bus 3 alone: estimate, off);
--  - the F/O's and glareshield floods on AC bus 3 (ATA33 p.30, p.36);
--  - STORM (the battery bus's R236 and R8068) puts the floods at their
--    maximum (ATA33 p.20, p.28, p.32, p.72; FCOM p.438);
--  - the aisle stand flood on the main battery bus: its knob through the
--    ground service bus, a fixed resistor (dim) without it, STORM straight
--    from the battery bus (ATA33 p.46, p.72; FCOM p.501);
--  - the dome on the ground service bus, STORM past its knob; without the
--    bus the captain's and F/O's domes from the battery bus, fixed (ATA33
--    p.70-73; STORM then not at the maximum: estimate);
--  - the map, chart and observer's lights on AC bus 3 (ATA33 p.74-78).
M.OFF, M.KNOB, M.FIXED, M.MAX = 0, 1, 2, 3
-- inp: ac = {AC buses 1-4 powered}, stby (the main standby bus), gsb (the
-- ground service bus), bat (the main battery bus), storm (STORM on)
function M.cockpit(inp)
    local ac3, ac4 = inp.ac[3], inp.ac[4]
    local storm = inp.storm and inp.bat
    local out = {}
    local integral = ac4 and M.KNOB or (inp.stby and M.FIXED or M.OFF)
    out.capt_panel, out.overhead, out.glareshield, out.aisle_stand = integral, integral, integral, integral
    out.fo_panel = ac3 and M.KNOB or M.OFF
    if not ac4 then out.capt_flood = inp.stby and M.FIXED or M.OFF
    elseif not ac3 then out.capt_flood = M.OFF
    else out.capt_flood = storm and M.MAX or M.KNOB end
    local ac3_flood = ac3 and (storm and M.MAX or M.KNOB) or M.OFF
    out.fo_flood, out.glareshield_flood = ac3_flood, ac3_flood
    if not inp.bat then out.aisle_flood = M.OFF
    elseif storm then out.aisle_flood = M.MAX
    elseif inp.gsb then out.aisle_flood = M.KNOB
    else out.aisle_flood = M.FIXED end
    if inp.gsb then out.dome = storm and M.MAX or M.KNOB
    elseif inp.bat then out.dome = M.FIXED
    else out.dome = M.OFF end
    out.maps = ac3 and M.KNOB or M.OFF
    return out
end

return M
