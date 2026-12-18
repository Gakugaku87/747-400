-- Wanna use STP with XLua?  Copy StackTracePlus.lua to be next to init.lua in the same folder
-- https://github.com/ignacio/StackTracePlus

-- Grab STP conditionally, do not squawk if it is missing.
--if pcall(
--	function()
--		local STP_chunk = XLuaGetCode("../../StackTracePlus.lua")
--		local STP = STP_chunk()
--		debug.traceback = STP.stacktrace
--	end)
--then
--	print("Using STP as debugger.")
--end



function dump(o)
   if type(o) == 'table' then
      local s = '{ '
      for k,v in pairs(o) do
         if type(k) ~= 'number' then k = '"'..k..'"' end
         s = s .. '['..k..'] = ' .. dump(v) .. ','
      end
      return s .. '} '
   else
      return tostring(o)
   end
end

--------------------------------------------------------------------------------
-- DATAREF LUA GLUE
--------------------------------------------------------------------------------
-- This code creates property objects (or MT-enhanced tables) for arrays that
-- let authors work with 


function dref_array_read(table,key)
	idx = tonumber(key)
	if idx == nil then
		return nil
	end
	return XTLuaGetArray(table.dref,idx)
end

function dref_array_write(table,key,value)
	idx = tonumber(key)
	if idx == nil then
		return
	end
	XTLuaSetArray(table.dref,idx,value)
end

function wrap_dref_array(in_dref, dim)
	dr = {
		dref = in_dref,
		len = dim
	}
	mt = { __index = dref_array_read, __newindex = dref_array_write }
	setmetatable(dr,mt)
	return dr
end



function wrap_dref_number(in_dref)
	return {
		__get = function(self)
			return XTLuaGetNumber(self.dref)
		end,
		__set = function(self,v)
			XTLuaSetNumber(self.dref,v)
		end,
		dref = in_dref
	}
end

function wrap_dref_string(in_dref)
	return {
		__get = function(self)
			return XTLuaGetString(self.dref)
		end,
		__set = function(self,v)
			XTLuaSetString(self.dref,v)
		end,
		dref = in_dref
	}
end



function wrap_dref_any_deferred(in_dref)
	--[[
		This function builds a property object for a dataref where we do not
		know the type of dataref at wrapping time.  The callbacks inspect the 
		dataref on the fly and call the right callbacks basde on what they find.
		
		One special case: if we have an array we need to return a table so the client
		can then run the [] operator on the table.  We cache our table object after
		the first time we find it in "arr" and if askesd again we can just return it
		immediately and not leak out a huge number of tables to be GCed later.
		
		Right now I only expose the table in the read function, because in theory
		dr[4] = 5
		shows up as a "read" of DR in the global namespace - the write happens when the [4] = 5
		is applied to the subtable.  If we wake up one day and blow up in the write CB, 
		maybe I have reasoned wrong, but in the test code we write into the anonymous 
		dataref and it works.
	--]]
	return {
		__get = function(self)
			if self.arr ~= nil then
				return self.arr
			end
			t = XTLuaGetDataRefType(self.dref)
			b = string.find(t,"%[")
			if b ~= nil then
				dim = tonumber(string.sub(t,b+1,-2))
				if dim == nil then
					return nil
				end
				self.arr = wrap_dref_array(self.dref,dim)
				return self.arr
			end
			if t == "string" then
				return XTLuaGetString(self.dref)
			elseif t == "number" then
				return XTLuaGetNumber(self.dref)
			else
				return 0.0
			end			
		end,
		__set = function(self,v)
			if self.arr ~= nil then
				return self.arr
			end
			t = XTLuaGetDataRefType(self.dref)
			if t == "string" then
				return XTLuaSetString(self.dref,v)
			elseif t == "number" then
				return XTLuaSetNumber(self.dref,v)
			else
				return 0.0
				--error("Previously unresolved dataref is being written to but is an array or is still undefined.")
			end			
		end,	
		dref = in_dref,
		arr = nil,
	}	
end
	
function wrap_dref_any(dref,t)	
	b = string.find(t,"%[")
	if b ~= nil then
		dim = tonumber(string.sub(t,b+1,-2))
		if dim == nil then
			return nil
		end
		return wrap_dref_array(dref,dim)
	end
	if t == "string" then
		return wrap_dref_string(dref)
	end
	if t == "number" then
		return wrap_dref_number(dref)
	end
	return wrap_dref_any_deferred(dref)
end

function find_dataref(name)	
	dref = XTLuaFindDataRef(name)
	t = XTLuaGetDataRefType(dref)
	return wrap_dref_any(dref,t)
end

function create_dataref(name,type,notifier)
  error("create_dataref unsupported - use init script")
	--[[if notifier == nil then
		dref = XLuaCreateDataRef(name,type,"no",nil)
	else
		dref = XLuaCreateDataRef(name,type,"yes",notifier)
	end
	return wrap_dref_any(dref,type)
  ]]
end

--------------------------------------------------------------------------------
-- COMMAND LUA GLUE
--------------------------------------------------------------------------------

function make_command_obj(in_cmd, in_name)
	return { 
		start = function(self)
			if self.cmd == nil then
				self.cmd = XTLuaFindCommand(self.name)
				if self.cmd == nil then
					error("Unable to find command:"..name)
				end
			end
			XTLuaCommandStart(self.cmd)
		end,
		stop = function(self)
			if self.cmd == nil then
				self.cmd = XTLuaFindCommand(self.name)
				if self.cmd == nil then
					error("Unable to find command:"..name)
				end
			end
			XTLuaCommandStop(self.cmd)
		end,
		once = function(self)
			if self.cmd == nil then
				self.cmd = XTLuaFindCommand(self.name)
				if self.cmd == nil then
					error("Unable to find command:"..name)
				end
			end
			XTLuaCommandOnce(self.cmd)
		end,
		cmd = in_cmd,
		name = in_name
	}
end

function find_command(name)
	c = XTLuaFindCommand(name)
	return make_command_obj(c,name)
end

-- (747-400 overhaul, 2026-11-05) the user's freezes ("with this airplane
-- only, an operation now and then freezes the screen for a while"): a
-- callout, a timer's function or a command's handler taking over SLOW_S of
-- wall time goes to Output/B747_hitches.txt with its module's script, what
-- it was and its time (the FMS bridge writes X-Plane's long frames to the
-- same file), SLOW_MAX lines a module a load. os.clock: the wall clock on
-- Windows (the C library's clock())
local SLOW_S, SLOW_MAX = 0.2, 60
local slow_n, module_file = 0, "?"
local clock = os and os.clock
local function slow_note(what, dt)
	if dt <= SLOW_S or slow_n >= SLOW_MAX then return end
	slow_n = slow_n + 1
	local log = io and io.open("Output/B747_hitches.txt", "a")
	if log then
		log:write((os.date and os.date("%Y-%m-%d %H:%M:%S ")) or "", "xtlua ", module_file, " ", tostring(what),
			string.format(" %.2f s", dt), "\n")
		log:close()
	end
end
-- a function's script (its file's name: XTLua names a module's chunk by
-- its path, "@" in front for a file) and line, for the note
local function fn_where(fn)
	local i = debug and debug.getinfo and debug.getinfo(fn, "S")
	if not i then return "?" end
	local src = string.gsub(tostring(i.source or i.short_src or "?"), "^[@=]", "")
	return tostring(string.match(src, "[^/\\\r\n]*$")) .. ":" .. tostring(i.linedefined)
end
-- a function timed as above (its first result returned)
local function timed(fn, what)
	if type(fn) ~= "function" or not clock then return fn end
	return function(...)
		local t0 = clock()
		local r = fn(...)
		slow_note(what, clock() - t0)
		return r
	end
end

function replace_command(name, func)
	c = XTLuaFindCommand(name)
	XTLuaReplaceCommand(c,timed(func, "command " .. tostring(name)))
	return make_command_obj(c)
end	

function wrap_command(name, before, after)
	c = XTLuaFindCommand(name)
	XTLuaWrapCommand(c,timed(before, "command " .. tostring(name) .. " before"),timed(after, "command " .. tostring(name) .. " after"))
	return make_command_obj(c)
end

--------------------------------------------------------------------------------
-- TIMER UTILITIES
--------------------------------------------------------------------------------

function run_timer(func,delay,rep)
	tobj = all_timers[func]
	if tobj == nil then
		tobj = XTLuaCreateTimer(timed(func, "timer " .. fn_where(func)))
		all_timers[func] = tobj
	end
	XTLuaRunTimer(tobj,delay,rep)
end

function stop_timer(func)
	tobj = all_timers[func]
	if tobj ~= nil then
		XTLuaRunTimer(tobj, -1.0, -1.0)
	end
end

function is_timer_scheduled(func)
	tobj = all_timers[func]
	if tobj == nil then
		return false
	end
	return XTLuaIsTimerScheduled(tobj)
end

function run_at_interval(func, interval)
	run_timer(func,interval,interval)
end

function run_after_time(func,delay)
	run_timer(func,delay,-1.0)
end

--------------------------------------------------------------------------------
-- NAMESPACE UTILITIES
--------------------------------------------------------------------------------
-- These put all script actions in a private namespace with meta-table 
-- enhancements.

function seems_like_prop(p)
	if type(p) ~= "table" then
		return false
	end
	gfunc = rawget(p,"__get")
	sfunc = rawget(p,"__set")
	if type(gfunc) ~= "function" then
		return false
	end
	if type(sfunc) ~= "function" then
		return false
	end
	return true
end

function seems_like_object(p)
	if type(p) ~= "table" then
		return false
	end
	if getmetatable(p) ~= nil	 then
		return true
	end
	for k,vv in pairs(p) do
		if type(vv) == "function" then
			return true
		end
	end
end


-- (747-400 overhaul, 2026-12-18) the namespace functions below keep
-- ftable, vtable, func and var local. Every global a module reads or
-- writes comes through namespace_read or namespace_write: as globals of
-- this state the four were stored at every access, and LuaJIT recorded
-- the stores into every trace through a module's code
-- (docs/overhaul/notes/ATA-34-61-FMC.md section 218)
function namespace_ipairs(table, i)
	local function namespace_iter(table, i)
		i = i + 1
		local ftable = rawget(table,'functions')
		local vtable = rawget(table,'values')
		local fv = ftable[i]
		if fv ~= nil then
			return i,fv.__get(fv)
		else
			local vv = vtable[i]
			if vv ~= nil then
				return i,vv
			end
		end
	end
	return namespace_iter, table, 0
end

function namespace_len(table)
	local count = 0
	for _ in namespace_ipairs(table) do count = count + 1 end
	return count
end
  

function namespace_pairs(table, key, value)
	local function namespace_next(table, index)
		local ftable = rawget(table,'functions')
		local vtable = rawget(table,'values')
		if index == nil then
			idx_f,key_f = next(ftable, nil)
			if idx_f == nil then
				idx_v,key_v = next(vtable, nil)
				return idx_v,key_v
			else
				return idx_f,key_f.__get(key_f)
			end
		else
			if ftable[index] ~= nil then
				idx_f,key_f = next(ftable,index)
				if idx_f == nil then
					return next(vtable, nil)
				else
					return idx_f,key_f.__get(key_f)
				end
			else
				return next(vtable, index)
			end
		end
	end

	return namespace_next, table, nil
end

function namespace_write(table, key, value)
	--print("Namespace write of "..key)
	local ftable = rawget(table,'functions')
	local vtable = rawget(table,'values')

	local func = ftable[key]
	if func ~= nil then
		func.__set(func,value)
	else
		if seems_like_prop(value) then
			ftable[key] = value
		else
			if not seems_like_object(value) and type(value) == "table" and getmetatable(value) == nil then
				--print("Bare table wrap for "..key)
				v = {
					functions = {},
					values = {},
					parent = nil
				}
				for k,vv in pairs(value) do
					if seems_like_prop(vv) then
						v.functions[k] = vv						
					else
						v.values[k] = vv
					end
				end
				setmetatable(v,getmetatable(table))
				vtable[key] = v
			else
				--print("copy for "..key)			
				vtable[key] = value
			end
		end
	end
end

function namespace_read(table,key)
	local ftable = rawget(table,'functions')
	local vtable = rawget(table,'values')
	local func = ftable[key]
	if func ~= nil then
		return func.__get(func)
	end
	local var = vtable[key]
	if var ~= nil then
		return var
	end
	if table.parent ~= nil then
		return table.parent[key]
	end
	return nil
end

function create_namespace()
	ret = { 
		functions = {}, 
		values = {},
		create_prop = function(self,name, func)
			self.functions[name] = func
		end,
		parent = _G
	}
	-- TODO: use __len operator to restore # for Jim
	-- TODO: look at __pairs, __ipairs support
	mt = { __index = namespace_read, __newindex = namespace_write, __pairs = namespace_pairs, __ipairs = namespace_ipairs, __len = namespace_len }
	setmetatable(ret,mt)
	return ret
end

-- Build a custom-built closure replacement for dofile that uses get-path to
-- find same-dir scripts and does a setfenv to our NS
function get_run_file_in_namespace(ns)
	return function(fname)
		chunk = XLuaGetCode(fname)
		if chunk == nil then
			print("Error: unable to load the file '"..full_path.."' for dofile.")
			print(debug.traceback())
			print("")
		else
			setfenv(chunk,ns)
			chunk()
		end
	end
end

--------------------------------------------------------------------------------

function run_module_in_namespace(fn)
	n = create_namespace()
	all_timers = { }
	module_file = string.match(fn_where(fn), "^(.*):") or "?"
	
	n.make_prop = function(name,func)
		n:create_prop(name,func)
	end
	
	n.find_dataref = find_dataref
	if create_command then
		n.create_command = function(name, desc, handler)
			return create_command(name, desc, timed(handler, "command " .. tostring(name)))
		end
	end
	n.find_command = find_command
	n.wrap_command = wrap_command
	n.replace_command = replace_command
	
	n.run_timer = run_timer
	n.stop_timer = stop_timer
	n.is_timer_scheduled = is_timer_scheduled
	n.run_after_time = run_after_time
	n.run_at_interval = run_at_interval
	n.dofile = get_run_file_in_namespace(n)
	
	setfenv(fn,n)
	fn()
end

function setup_callback_var(var_name,var_value)
	n[var_name] = var_value
end

-- (747-400 overhaul, 2026-11-12 review D-1) XTLua's worker thread calls
-- before_physics and after_physics every 20 ms or so with SIM_PERIOD the
-- constant 0.02, whether X-Plane's frames go on or not (upstream XTLua
-- lua_helpers.cpp, xlua.cpp). While X-Plane's main thread stood still (a
-- long scenery load) the modules integrated on frozen inputs and the
-- first frame after showed it at once: pitch_cmd +3 deg after 10 s, the
-- A/T's THR to HOLD, an autostart aborted as a hung start. A module's
-- physics now keep to X-Plane's clock (sim/time/total_running_time_sec,
-- which stands still with X-Plane and in a pause): they run only while
-- the time this module has integrated (SIM_PERIOD a tick) is less than
-- TICK_AHEAD_MAX ahead of X-Plane's; the time it lags is counted to
-- TICK_AHEAD_MAX at most (a stall lets it catch up 2 x 0.06 s, no more).
-- The worker is a little slower than X-Plane (21 ms a tick: 94.6 % of
-- X-Plane's time on the development PC) and does not wait in a normal
-- flight; below X-Plane's 19.9 fps floor (X-Plane's time slower than the
-- wall clock) it waits with X-Plane. The flight's other callouts, the
-- commands and the timers (X-Plane's clock) are not gated.
local TICK_AHEAD_MAX = 0.06
local tick_clock, tick_last, tick_ahead, tick_run = nil, nil, 0, true
local function tick_gate()
	if not tick_clock then tick_clock = XTLuaFindDataRef("sim/time/total_running_time_sec") end
	local now = XTLuaGetNumber(tick_clock)
	if type(now) ~= "number" then tick_run = true return end
	if tick_last then
		local d = now - tick_last
		if d < 0 then tick_ahead = 0 else tick_ahead = tick_ahead - d end   -- (a new clock: from 0)
	end
	tick_last = now
	tick_run = tick_ahead < TICK_AHEAD_MAX
	if tick_run then tick_ahead = tick_ahead + ((n and n.SIM_PERIOD) or 0.02) end
	if tick_ahead < -TICK_AHEAD_MAX then tick_ahead = -TICK_AHEAD_MAX end
end

-- (747-400 overhaul) a callout's Lua error: XTLua prints it only to its
-- console, in no log, and stops every module of this plugin. It also goes
-- to Output/B747_xtlua_errors.txt with its traceback, then on to XTLua as
-- before (tests/flight/run_scenario.ps1 fails a scenario on it)
function do_callout(fname)
	if fname == "before_physics" then tick_gate() end
	if not tick_run and (fname == "before_physics" or fname == "after_physics") then return end
	func=n[fname]
	if func ~= nil then
		if STP ~= nil then
			STP.add_known_function(func, fname)
		end
		local t0 = clock and clock()
		local ok, err = xpcall(func, debug and debug.traceback or tostring)
		if t0 then slow_note(fname, clock() - t0) end
		if not ok then
			local log = io and io.open("Output/B747_xtlua_errors.txt", "a")
			if log then
				log:write((os and os.date and os.date("%Y-%m-%d %H:%M:%S ")) or "", tostring(fname), ": ", tostring(err), "\n")
				log:close()
			end
			error(err, 0)
		end
	end
end
