-- B747 weather probe for FlyWithLua NG+ (X-Plane 12): X-Plane's weather on a
-- grid around the airplane (XPLMGetWeatherAtLocation, through LuaJIT's FFI),
-- to see how finely it holds the precipitation that a weather radar shows.
-- Part of the 747-400 overhaul flight-test kit (docs/overhaul/TESTING.md).
-- The master copy lives in the aircraft repository at tests/flight/fwl/;
-- copy it to X-Plane 12/Resources/plugins/FlyWithLua/Scripts/ to use it.
--
-- Command (also reachable through the X-Plane Web API):
--   FlyWithLua/B747_wxr_probe/grid   sample a square grid centred on the airplane
-- Output/B747_flighttest/wxr_probe.txt (optional): "key=value" lines:
--   size_nm    side of the square, nm (default 80)
--   n          points a side (default 41)
--   alts_m     altitudes MSL, m, comma separated (default 1500,3000,6000,9000)
--   per_frame  calls a frame (default 20; the SDK asks for no calls every
--              frame, so this is a test tool only)
-- Output/B747_flighttest/wxr_probe.csv gets one line a point;
-- wxr_probe_done.txt the number of calls and their time when it is done.
-- It does nothing until commanded.

if not string.find(AIRCRAFT_PATH or "", "747-400", 1, true) then
    logMsg("B747 weather probe: not the 747-400, inactive")
    return
end

local ffi = require("ffi")
local OUT_DIR = SYSTEM_DIRECTORY .. "Output/B747_flighttest/"

-- XPLMWeatherInfo_t of the SDK 4.2 and later (XPLMWeather.h), own names so
-- that no other script's declarations clash
pcall(ffi.cdef, [[
typedef struct { float alt_msl, speed, direction, gust_speed, shear, turbulence; } b747wp_winds_t;
typedef struct { float cloud_type, coverage, alt_top, alt_base; } b747wp_clouds_t;
typedef struct {
    int structSize;
    float temperature_alt, dewpoint_alt, pressure_alt, precip_rate_alt, wind_dir_alt,
          wind_spd_alt, turbulence_alt, wave_height, wave_length;
    int wave_dir;
    float wave_speed, visibility, precip_rate, thermal_climb, pressure_sl;
    b747wp_winds_t wind_layers[13];
    b747wp_clouds_t cloud_layers[3];
    float temp_layers[13];
    float dewp_layers[13];
    float troposphere_alt, troposphere_temp, age, radius_nm, max_altitude_msl_ft;
} b747wp_info_t;
int b747wp_get_weather(double lat, double lon, double alt_m, b747wp_info_t *out) __asm__("XPLMGetWeatherAtLocation");
int b747wp_qpc(int64_t *) __asm__("QueryPerformanceCounter");
int b747wp_qpf(int64_t *) __asm__("QueryPerformanceFrequency");
]])
local XPLM = ffi.load("XPLM_64")
local K32 = ffi.load("kernel32")
local info = ffi.new("b747wp_info_t")
local qa, qb = ffi.new("int64_t[1]"), ffi.new("int64_t[1]")
K32.b747wp_qpf(qa)
local QPF = tonumber(qa[0])

dataref("B747WP_lat", "sim/flightmodel/position/latitude", "readonly")
dataref("B747WP_lon", "sim/flightmodel/position/longitude", "readonly")

local job                                     -- the grid being sampled, or nil

local function read_options()
    local o = { size_nm = 80, n = 41, alts_m = "1500,3000,6000,9000", per_frame = 20 }
    local f = io.open(OUT_DIR .. "wxr_probe.txt", "r")
    if f then
        for line in f:lines() do
            local k, v = line:match("^%s*([%w_]+)%s*=%s*([^#]-)%s*$")
            if k and o[k] ~= nil then o[k] = (k == "alts_m") and v or tonumber(v) or o[k] end
        end
        f:close()
    end
    local alts = {}
    for a in tostring(o.alts_m):gmatch("[%d%.%-]+") do alts[#alts + 1] = tonumber(a) end
    o.alts = alts
    o.n = math.max(2, math.min(201, math.floor(o.n)))
    o.per_frame = math.max(1, math.min(500, math.floor(o.per_frame)))
    return o
end

function B747WP_start()
    if job then return end
    local o = read_options()
    local f = io.open(OUT_DIR .. "wxr_probe.csv", "w")
    if not f then logMsg("B747 weather probe: cannot write " .. OUT_DIR); return end
    f:write("i,j,lat,lon,alt_m,ret,us,precip_rate_alt,turbulence_alt,precip_rate,visibility,",
            "radius_nm,age,max_alt_ft,wind_spd_alt,temperature_alt,",
            "c1_type,c1_cov,c1_base,c1_top,c2_type,c2_cov,c2_base,c2_top,c3_type,c3_cov,c3_base,c3_top\n")
    os.remove(OUT_DIR .. "wxr_probe_done.txt")
    job = { o = o, f = f, lat0 = B747WP_lat, lon0 = B747WP_lon, k = 0,
            total = o.n * o.n * #o.alts, calls = 0, us = 0, us_max = 0, ret1 = 0 }
    logMsg(string.format("B747 weather probe: %d points from %.4f %.4f", job.total, job.lat0, job.lon0))
end

function B747WP_frame()
    if not job then return end
    local o, n = job.o, job.o.n
    local step = o.size_nm / (n - 1)
    local coslat = math.cos(math.rad(job.lat0))
    for _ = 1, o.per_frame do
        if job.k >= job.total then break end
        local k = job.k
        local a = math.floor(k / (n * n)) + 1
        local r = k % (n * n)
        local j, i = math.floor(r / n), r % n
        local north = (j - (n - 1) / 2) * step
        local east = (i - (n - 1) / 2) * step
        local lat = job.lat0 + north / 60
        local lon = job.lon0 + east / (60 * coslat)
        ffi.fill(info, ffi.sizeof(info))
        info.structSize = ffi.sizeof(info)
        K32.b747wp_qpc(qa)
        local ret = XPLM.b747wp_get_weather(lat, lon, o.alts[a], info)
        K32.b747wp_qpc(qb)
        local us = tonumber(qb[0] - qa[0]) * 1e6 / QPF
        job.calls = job.calls + 1
        job.us = job.us + us
        if us > job.us_max then job.us_max = us end
        if ret == 1 then job.ret1 = job.ret1 + 1 end
        local c = info.cloud_layers
        job.f:write(string.format(
            "%d,%d,%.5f,%.5f,%.0f,%d,%.1f,%.5g,%.5g,%.5g,%.0f,%.1f,%.0f,%.0f,%.2f,%.1f,"
            .. "%.0f,%.3f,%.0f,%.0f,%.0f,%.3f,%.0f,%.0f,%.0f,%.3f,%.0f,%.0f\n",
            i, j, lat, lon, o.alts[a], ret, us, info.precip_rate_alt, info.turbulence_alt,
            info.precip_rate, info.visibility, info.radius_nm, info.age, info.max_altitude_msl_ft,
            info.wind_spd_alt, info.temperature_alt,
            c[0].cloud_type, c[0].coverage, c[0].alt_base, c[0].alt_top,
            c[1].cloud_type, c[1].coverage, c[1].alt_base, c[1].alt_top,
            c[2].cloud_type, c[2].coverage, c[2].alt_base, c[2].alt_top))
        job.k = k + 1
    end
    if job.k >= job.total then
        job.f:close()
        local d = io.open(OUT_DIR .. "wxr_probe_done.txt", "w")
        if d then
            d:write(string.format("calls %d mean_us %.1f max_us %.1f detailed %d\n",
                job.calls, job.us / math.max(1, job.calls), job.us_max, job.ret1))
            d:close()
        end
        logMsg(string.format("B747 weather probe: done, %d calls, mean %.1f us",
            job.calls, job.us / math.max(1, job.calls)))
        job = nil
    end
end

create_command("FlyWithLua/B747_wxr_probe/grid", "B747 weather probe: sample a grid",
    "B747WP_start()", "", "")
do_every_frame("B747WP_frame()")
