-- Run from the repository root with LuaJIT:
--   luajit tests/flight/tools/roll_rate.lua <run dir> [bank change]
-- The roll response to the control wheel's steps in a kit recording
-- (2026-12-04, GAP N19-FCTL-02/03: tests/flight/measure/aero_roll_rate_*.json,
-- against the 747-100's roll rates, NASA_SIM p.416: the time from 30 degrees
-- of bank one way to 30 the other with the wheel at 25, 50 and 80 degrees,
-- the average and the largest roll rate). A step is where the wheel
-- (custom_roll_ratio, 1 = 90 degrees) leaves the neutral by more than 0.15
-- with the A/P off. From there: the time until the bank has changed by the
-- change asked (60), the average roll rate over it, the largest roll rate
-- (P) in it, the time to the first 5 degrees (the start's lag), and the IAS,
-- TAS, altitude and Mach-free dynamic pressure (from the IAS) at the step.
local dir, change = arg[1], tonumber(arg[2] or "60")
assert(dir, "usage: roll_rate.lua <run dir> [bank change]")
local f = assert(io.open(dir .. "/session.csv", "rb"))
local h, n = {}, 0
for name in f:read("*l"):gmatch("[^,]+") do n = n + 1; h[name:gsub("\r", "")] = n end
for _, k in ipairs{"sim_t", "roll", "p", "roll_ratio", "servos_on", "ias", "tas", "alt"} do assert(h[k], "no column " .. k) end
local rows = {}
for line in f:lines() do
    local c, k = {}, 0
    for v in (line .. ","):gmatch("([^,]*),") do k = k + 1; c[k] = tonumber(v) end
    if c[h.sim_t] and c[h.roll] and c[h.roll_ratio] then rows[#rows + 1] = c end
end
f:close()
print(string.format("%-8s %6s %6s %6s %6s %7s %7s %6s %6s %6s", "t", "wheel", "ias", "tas", "alt",
    "t_chg", "p_avg", "p_max", "t_5deg", "phi0"))
local i = 2
while i <= #rows do
    local c, prev = rows[i], rows[i - 1]
    local w, wp = c[h.roll_ratio], prev[h.roll_ratio]
    if math.abs(w) > 0.15 and math.abs(wp) <= 0.15 and c[h.servos_on] < 0.5 then
        local t0, phi0, sign = prev[h.sim_t], prev[h.roll], w > 0 and 1 or -1
        local wheel, pmax, t5, tchg = 0, 0, nil, nil
        local j = i
        while j <= #rows do
            local r = rows[j]
            local d = (r[h.roll] - phi0) * sign
            wheel = math.max(wheel, math.abs(r[h.roll_ratio]) * 90)
            pmax = math.max(pmax, r[h.p] * sign)
            if not t5 and d >= 5 then t5 = r[h.sim_t] - t0 end
            if d >= change then tchg = r[h.sim_t] - t0; break end
            if r[h.roll_ratio] * sign < 0.1 or r[h.sim_t] - t0 > 40 then break end
            j = j + 1
        end
        print(string.format("%-8.1f %6.1f %6.1f %6.1f %6.0f %7s %7s %6.1f %6s %6.1f", t0, wheel, prev[h.ias],
            prev[h.tas] * 1.943844, prev[h.alt], tchg and string.format("%.2f", tchg) or "-",
            tchg and string.format("%.1f", change / tchg) or "-", pmax, t5 and string.format("%.2f", t5) or "-", phi0))
        i = j + 1
    else
        i = i + 1
    end
end
