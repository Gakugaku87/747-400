-- Run from the repository root with LuaJIT: luajit tests/static/local_math_test.lua
-- (2026-12-18, notes/ATA-34-61-FMC.md section 217) the FMS module's files
-- hold `math` as an upvalue. XTLua runs a module in a namespace whose
-- __index is init.lua's namespace_read, a Lua function: every `math.sin`
-- looked up as a global ran it (about 35 bytecodes, with writes to the
-- globals ftable, vtable, func and var), and LuaJIT recorded it into every
-- trace. The traces through the path and LNAV models grew too long or
-- unrolled loops too far and were aborted, each abort 27 to 40 ms, the
-- FMC's frame 0.3 to 1.0 s (s206: the hitch log's nd line and preds).
-- Every B747.68 file of the FMS module's folder that uses math. declares
-- `local math = math` at its top level before the first use, except the
-- main chunk B747.68.xt.fms.lua (at Lua's limit of 200 locals).
local T = dofile("tests/lib/check.lua")("local_math")
local src = dofile("tests/lib/source.lua")

local DIR = "plugins/xtlua_keysystems/scripts/B747.68.xt.fms/"
local SKIP = {
    ["B747.68.xt.fms.lua"] = true,   -- the main chunk at 200 locals
}

local n_files, n_using = 0, 0
for _, path in ipairs(src.lua_files()) do
    local name = path:match("([^/]+)$")
    if path:sub(1, #DIR) == DIR and name:match("^B747%.68%..+%.lua$") and not SKIP[name] then
        n_files = n_files + 1
        local decl, first, n = nil, nil, 0
        for line in (src.read(path) .. "\n"):gmatch("([^\n]*)\n") do
            n = n + 1
            local code = line:gsub("%-%-.*$", "")
            if not decl and code:match("^local math = math%s*$") then decl = n end
            if not first and code:find("%f[%w_]math%.") then first = n end
        end
        if first then
            n_using = n_using + 1
            T.check(decl ~= nil and decl < first,
                name .. ": local math = math before its first math. (line " .. first .. "; declared at " .. tostring(decl) .. ")")
        end
    end
end
T.check(n_files >= 40, "B747.68 files found in the FMS folder (" .. n_files .. ")")
T.check(n_using >= 35, "files using math checked (" .. n_using .. ")")
T.done()
