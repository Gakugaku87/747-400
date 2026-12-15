-- Run from the repository root with LuaJIT: luajit tests/static/bridge_gpws_ta_test.lua
-- (2026-12-15, GAP NAV-62) the FMS bridge's look-ahead terrain for the GPWS
-- (plugins/b747_fms_bridge/src/gpws_ta.c, notes/ATA-34.md §31): the
-- projected track and its turn, the ribbon's width (Honeywell p.29), a
-- profile's bins over towers on and off the track, no data, the probes a
-- frame and the period, the threat at a point against the GPWS's floors,
-- and the ND's picture with the threat's cells solid (FCOM p.1541).
-- Builds gpws_ta_test.c with the project's GCC (w64devkit, as docs/overhaul/
-- tools/build_fms_bridge.sh; W64DEVKIT overrides) into the TEMP folder and
-- runs it there. Without that GCC (another PC): skipped, and said so.
local T = dofile("tests/lib/check.lua")("bridge_gpws_ta")

-- Git Bash's /c/... as C:/...
local function win_path(p)
    if p and p:match("^/%a/") then return p:sub(2, 2) .. ":" .. p:sub(3) end
    return p
end

-- a command through cmd.exe (the line quoted once more keeps its own
-- quotes); true when it exits 0 (Lua 5.1's and 5.2's os.execute)
local function run(cmd)
    local a, _, c = os.execute('"' .. cmd .. '"')
    if type(a) == "number" then return a == 0 end
    return a == true or c == 0
end

local function slurp(path)
    local h = io.open(path, "rb")
    if not h then return "" end
    local s = h:read("*a")
    h:close()
    return s
end

local dir = win_path(os.getenv("W64DEVKIT")) or "C:/Users/gakug/tools/w64devkit"
local gcc = (dir .. "/bin/gcc.exe"):gsub("/", "\\")
local h = io.open(gcc, "rb")
if not h then
    print("skipped: no GCC at " .. gcc)
    T.done()
    return
end
h:close()
local tmp = (os.getenv("TEMP") or os.getenv("TMP") or "."):gsub("/", "\\")
local exe = tmp .. "\\b747_gpws_ta_test.exe"
local log = tmp .. "\\b747_gpws_ta_test.txt"
os.remove(exe)
local built = run('"' .. gcc .. '" -O2 -Wall -Wextra -Werror -std=c99 -o "' .. exe
    .. '" plugins/b747_fms_bridge/src/gpws_ta_test.c > "' .. log .. '" 2>&1')
T.check(built, "gpws_ta_test.c builds without a warning: " .. slurp(log))
if built then
    local ok = run('"' .. exe .. '" > "' .. log .. '" 2>&1')
    local out = slurp(log)
    local n = 0
    for line in out:gmatch("[^\r\n]+") do
        local mark, what = line:match("^(%a+)%s+(.*)$")
        if mark == "ok" or mark == "FAIL" then
            n = n + 1
            T.check(mark == "ok", what)
        end
    end
    T.check(n >= 27, "gpws_ta_test.c's checks all reported (" .. n .. ")")
    T.check(ok and out:find("all passed, 0 failed", 1, true) ~= nil, "gpws_ta_test.exe exits 0: " .. out)
end
os.remove(exe)
os.remove(log)
T.done()
