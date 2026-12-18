-- Run from the repository root with LuaJIT: luajit tests/static/xtlua_namespace_test.lua
-- (2026-12-18, notes/ATA-34-61-FMC.md section 218) XTLua's namespace
-- functions (init.lua, the worker's, and init/init.lua, the init scripts',
-- in each of the four plugins) keep their temporaries ftable, vtable, func
-- and var local. Every global a module reads or writes goes through
-- namespace_read or namespace_write; as globals of the Lua state the four
-- were stored at every access, and LuaJIT recorded the stores into every
-- trace through a module's code. Each file is run in an environment that
-- counts the global writes; the namespace still reads and writes as before.
-- The four plugins' copies stay the same.
local T = dofile("tests/lib/check.lua")("xtlua_namespace")
local src = dofile("tests/lib/source.lua")

local PLUGINS = {"xtlua", "xtlua_fdr", "xtlua_keysystems", "xtlua_nd"}
local NAMES = {"ftable", "vtable", "func", "var"}

local function load_init(path)
    local store, writes = {}, {}
    local env = setmetatable({}, {
        __index = function(_, k)
            local v = store[k]
            if v == nil then v = _G[k] end
            return v
        end,
        __newindex = function(_, k, v)
            writes[k] = (writes[k] or 0) + 1
            store[k] = v
        end,
    })
    local chunk = assert(loadstring(src.read(path), "@" .. path))
    setfenv(chunk, env)
    chunk()
    return env, writes
end

for _, rel in ipairs({"/init.lua", "/init/init.lua"}) do
    local first = nil
    for _, plugin in ipairs(PLUGINS) do
        local path = "plugins/" .. plugin .. rel
        local text = src.read(path)
        first = first or text
        T.check(text == first, path .. ": the same as plugins/" .. PLUGINS[1] .. rel)

        local env, writes = load_init(path)
        local ns = env.create_namespace()
        for k in pairs(writes) do writes[k] = nil end   -- the load's and create_namespace's own

        -- namespace_write: a value, a property, the property's __set
        ns.plain = 5
        ns.prop = {v = 7,
            __get = function(self) return self.v end,
            __set = function(self, v) self.v = v end}
        ns.prop = 9
        ns[1], ns[2] = "a", "b"
        -- namespace_read: the values, the property's __get, the parent, a miss
        T.check(ns.plain == 5, path .. ": a value read back")
        T.check(ns.prop == 9, path .. ": a property read through __get after __set")
        T.check(ns.math == math, path .. ": a name of the parent (_G)")
        T.check(ns.nothing_here == nil, path .. ": a missing name nil")
        -- namespace_pairs, namespace_ipairs, namespace_len (LuaJIT 2.1 here
        -- ignores __pairs and __len: called as XTLua's LuaJIT would)
        local seen = {}
        local next_fn, t, k = env.namespace_pairs(ns)
        local v
        k, v = next_fn(t, k)
        while k ~= nil do
            seen[k] = v
            k, v = next_fn(t, k)
        end
        T.check(seen.plain == 5 and seen.prop == 9 and seen[1] == "a", path .. ": pairs over the namespace")
        T.check(env.namespace_len(ns) == 2, path .. ": the length through ipairs")

        local bad = {}
        for _, name in ipairs(NAMES) do
            if writes[name] then bad[#bad + 1] = name .. " " .. writes[name] end
        end
        T.check(#bad == 0, path .. ": no global ftable, vtable, func or var written (" .. table.concat(bad, ", ") .. ")")
    end
end
T.done()
