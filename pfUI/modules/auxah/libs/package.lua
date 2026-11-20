-- aux's module system (each file runs in its own environment, M.x exports x), under pfUI's names:
-- pfUI_aux_module / pfUI_aux_require instead of the globals module / require, so nothing of other
-- addons is replaced. Each environment also has pfScript (the 1.12-style script handler wrapper
-- of pfUI's compatibility layer).
if pfUI_aux_module then return end
local _G, setfenv, setmetatable = getfenv(0), setfenv, setmetatable
local environments, interfaces = {}, {}

local function pass() end
local pfScript = pfUI_Compat114 and pfUI_Compat114.WrapScript or function(_, fn) return fn end

-- the 1.12 auction functions aux was written for, made from the 1.14 ones (compat114.lua); they are
-- seen only by aux's files, never put into the global table
pfUI_aux_shim = pfUI_aux_shim or {}
local shim = pfUI_aux_shim
-- Lua 5.0's table sizes (aux was written for them): setn gave a table a size that holes (nil values)
-- did not change, and getn / tinsert / tremove / unpack used it. 5.1 counts with # (up to a hole): a
-- T.map('value', nil, 'next_push', t) lost every value after the nil. A size given with setn is kept
-- here (weak keys); tables without one count with #, as before.
do
	local sizes = setmetatable({}, {__mode='k'})
	local insert, remove, unpack_ = table.insert, table.remove, unpack
	function shim.setn(t, n)
		if n and n > 0 then sizes[t] = n else sizes[t] = nil end
	end
	function shim.getn(t)
		return sizes[t] or #t
	end
	function shim.tinsert(t, a, b)
		local n = sizes[t]
		if not n then
			if b == nil then return insert(t, a) end
			return insert(t, a, b)
		end
		local pos, v = n + 1, a
		if b ~= nil then pos, v = a, b end
		for i = n, pos, -1 do t[i + 1] = t[i] end
		t[pos] = v
		sizes[t] = n + 1
	end
	function shim.tremove(t, pos)
		local n = sizes[t]
		if not n then
			if pos == nil then return remove(t) end
			return remove(t, pos)
		end
		if n == 0 then return nil end
		pos = pos or n
		local v = t[pos]
		for i = pos, n - 1 do t[i] = t[i + 1] end
		t[n] = nil
		shim.setn(t, n - 1)
		return v
	end
	function shim.unpack(t, i, j)
		return unpack_(t, i or 1, j or sizes[t] or #t)
	end
	shim.table = setmetatable({getn=shim.getn, setn=shim.setn, insert=shim.tinsert, remove=shim.tremove}, {__index=table})
end

-- frames through pfUI's CreateFrame (its 1.14 adjustments: 1.12 colour textures, edit boxes, ...)
if pfUI_Compat114 and pfUI_Compat114.CreateFrame then shim.CreateFrame = pfUI_Compat114.CreateFrame end
local environment_mt = {__index=function(_, k)
	local v = shim[k]
	if v ~= nil then return v end
	return _G[k]
end}

local function create_module(name)
	local environment = setmetatable({_G=_G, pass=pass, pfScript=pfScript}, environment_mt)
	local exports = {}
	environment.M = setmetatable({}, {
		__metatable=false,
		__newindex=function(_, k, v)
			environment[k], exports[k] = v, v
		end,
	})
	environment._M = environment
	environments[name] = environment
	interfaces[name] = setmetatable({}, {__metatable=false, __index=exports, __newindex=pass})
end

function pfUI_aux_module(name)
	local defined = not not environments[name]
	if not defined then
		create_module(name)
	end
	setfenv(2, environments[name])
	return defined
end

function pfUI_aux_require(name)
    if not interfaces[name] then
        create_module(name)
    end
	return interfaces[name]
end
