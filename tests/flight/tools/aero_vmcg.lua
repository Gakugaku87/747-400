-- An engine failure on the takeoff run (tests/flight/measure/aero_vmcg*.json)
-- for comparing the custom acf's directional control with VMCG (FCOM p.236
-- (PI.10.10); PROGRESS.md 5f, notes/AERO.md):
--   luajit tests/flight/tools/aero_vmcg.lua <run folder>
-- From the first mark (the failure): the IAS there, the heading's largest
-- swing from the heading at the failure and when, the heading 10 s on, and
-- the lateral path from the groundspeed and the heading (still air: the
-- track is the heading) up to 10 s and its largest deviation. The
-- certification's deviation limit is not in the sources: printed only.
local dir = arg[1]
assert(dir, "usage: aero_vmcg.lua <run folder>")
dir = dir:gsub("[/\\]$", "")

local function read_csv(path)
    local f = assert(io.open(path, "rb"), "no " .. path)
    local col, n = {}, 0
    for name in f:read("*l"):gmatch("[^,]+") do n = n + 1; col[name] = n end
    local rows = {}
    for line in f:lines() do
        local v, k = {}, 0
        for x in (line .. ","):gmatch("([^,]*),") do k = k + 1; v[k] = tonumber(x) or x end
        rows[#rows + 1] = v
    end
    f:close()
    return col, rows
end
local col, rows = read_csv(dir .. "/session.csv")
for _, c in ipairs({"t", "ias", "hdg_mag", "gs_kt", "roll", "on_ground"}) do assert(col[c], "no column " .. c) end
local ecol, events = read_csv(dir .. "/events.csv")
local marks = {}
for _, e in ipairs(events) do
    if e[ecol.state] == "mark" then marks[#marks + 1] = tonumber(e[ecol.t]) end
end
assert(#marks >= 1, "no mark (the failure)")
local tf = marks[1]

local function wrap(d) return (d + 180) % 360 - 180 end
local r0
for r = 1, #rows do
    if rows[r][col.t] >= tf then r0 = r; break end
end
assert(r0, "the failure is after the recording")
local h0 = rows[r0][col.hdg_mag]
local worst, worst_t, side, side_max, last_h = 0, 0, 0, 0, nil
local h10, ias10
-- both sides' largest (the first swing is toward the failed engine, the
-- certification's 30 ft is that side's lateral deviation with the rudder)
local hmin, hmin_t, hmax, hmax_t, smin, smin_t, smax, smax_t = 0, 0, 0, 0, 0, 0, 0, 0
for r = r0 + 1, #rows do
    local v, p = rows[r], rows[r - 1]
    local t = v[col.t] - tf
    if t > 10 then break end
    local d = wrap(v[col.hdg_mag] - h0)
    if math.abs(d) > math.abs(worst) then worst, worst_t = d, t end
    local dt = v[col.t] - p[col.t]
    side = side + v[col.gs_kt] * 1.68781 * math.sin(math.rad(d)) * dt  -- ft
    if math.abs(side) > math.abs(side_max) then side_max = side end
    if d < hmin then hmin, hmin_t = d, t end
    if d > hmax then hmax, hmax_t = d, t end
    if side < smin then smin, smin_t = side, t end
    if side > smax then smax, smax_t = side, t end
    h10, ias10 = d, v[col.ias]
end
print(string.format("%s: engine failure at t %.1f s, IAS %.1f kt, heading %.1f", dir, tf, rows[r0][col.ias], h0))
if marks[2] then print(string.format("rudder %.1f s after the failure", marks[2] - tf)) end
print(string.format("heading swing: largest %+.1f deg at %.1f s; %+.1f deg at 10 s (IAS %.1f kt)", worst, worst_t,
    h10 or 0, ias10 or 0))
print(string.format("lateral path (+ right): largest %+.0f ft; %+.0f ft at 10 s", side_max, side))
print(string.format("each side's largest in the 10 s: heading %+.1f deg at %.1f s and %+.1f deg at %.1f s; lateral %+.0f ft at %.1f s and %+.0f ft at %.1f s",
    hmin, hmin_t, hmax, hmax_t, smin, smin_t, smax, smax_t))
print("FCOM p.236 (PI.10.10): VMCG 121 KIAS at sea level, 15 C, max takeoff thrust (the deviation limit is not in the sources)")

-- The recorder's v15 (2026-12-04, GAP N19-AERO-05: notes/AERO.md §3.33):
-- the yaw moments X-Plane's flight model has about the centre of gravity
-- (the aerodynamic with the rudders, the engines', the gear's) each half
-- second from the failure. The rudders' own moment is read where the
-- airplane neither slips nor yaws (sideslip and yaw rate under 0.5 deg and
-- 0.5 deg/s, the rudders over 5 deg): the coefficient for a degree, and
-- with it the speed at which the rudders at the acf's largest angle would
-- hold the engines' run-down moment (5 s and more after the failure) with
-- no sideslip and no force of the tyres, the moment in proportion to the
-- angle (on the ground 17 and 32 deg gave the same for a degree within
-- 5 %, 2026-12-04). The certification's VMCG is the failure speed with a 30 ft
-- deviation while the takeoff goes on, near this static speed (estimate).
if col.n_aero and col.n_prop and col.xrud_lwr then
    local S, B = 5500 * 0.09290304, 195.68 * 0.3048
    local RUD_MAX = 32          -- acf/_rudd1_lf, _rt, _rudd2_lf, _rt of the custom acf
    local function rud(v) return (v[col.xrud_lwr] + v[col.xrud_upr]) / 2 end
    local dmax = 0
    for r = r0, #rows do
        if rows[r][col.t] - tf > 10 then break end
        dmax = math.max(dmax, math.abs(rud(rows[r])))
    end
    print(string.format("yaw moments (kN m, nose right plus); the rudders up to %.1f deg", dmax))
    print("   t   IAS  pedal rudder   beta      r   N aero   N prop   N gear     Cn    Cn/deg")
    local nextt = 0
    local ks, kn, kd = 0, 0, 0          -- the rudders' own: sum of Cn per degree, rows, sum of the angle
    local ps, pn, pv = 0, 0, 0          -- the engines' run-down moment and the speed there
    for r = r0, #rows do
        local v = rows[r]
        local t = v[col.t] - tf
        if t > 10 then break end
        local q = 0.5 * 1.225 * (v[col.ias] * 0.514444) ^ 2
        local cn = v[col.n_aero] / (q * S * B)
        local own = math.abs(rud(v)) >= 5 and math.abs(v[col.beta]) < 0.5 and math.abs(v[col.r]) < 0.5
        local per = own and cn / rud(v) or nil
        if per then ks, kn, kd = ks + per, kn + 1, kd + math.abs(rud(v)) end
        if t >= 5 then ps, pn, pv = ps + math.abs(v[col.n_prop]), pn + 1, pv + v[col.ias] end
        if t >= nextt then
            print(string.format("%4.1f %5.1f %6.2f %6.1f %6.2f %6.2f %8.0f %8.0f %8.0f %7.4f  %s", t, v[col.ias],
                col.pedal and v[col.pedal] or 0, rud(v), v[col.beta], v[col.r], v[col.n_aero] / 1000, v[col.n_prop] / 1000,
                (col.n_gear and v[col.n_gear] or 0) / 1000, cn, per and string.format("%.5f", per) or "-"))
            nextt = nextt + 0.5
        end
    end
    if kn > 0 and pn > 0 then
        local per, np = math.abs(ks / kn), ps / pn
        local full = per * RUD_MAX
        local vbal = math.sqrt(np / (full * 0.5 * 1.225 * S * B)) / 0.514444
        print(string.format("the rudders' own moment (no sideslip, no yaw rate; %d rows, %.1f deg on the mean): Cn %.5f a degree, %.4f at %d deg",
            kn, kd / kn, per, full, RUD_MAX))
        print(string.format("the engines' moment 5 s and more after the failure: %.0f kN m (IAS %.0f kt on the mean)", np / 1000, pv / pn))
        print(string.format("the rudders at %d deg hold it from %.0f kt (no sideslip, no tyres; FCOM VMCG 121)", RUD_MAX, vbal))
    end
end
