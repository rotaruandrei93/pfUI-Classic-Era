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
