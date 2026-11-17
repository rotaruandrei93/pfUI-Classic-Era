-- Boot the mock 1.14 client with the real Blizzard UI, then load an addon.
-- usage (from the repo root): lua5.1 test/client/boot.lua <ui-source> <resources> <gen dir> [scenario.lua]
local uisrc, resources, gen, scenario = arg[1], arg[2], arg[3], arg[4]
assert(uisrc and resources and gen, "usage: boot.lua <ui-source> <resources> <gen dir> [scenario]")

local here = debug.getinfo(1, "S").source:match("^@(.*)/[^/]*$") or "."
package.path = here .. "/?.lua;" .. package.path
local chunk = assert(loadfile(here .. "/mock.lua"))
-- mock.lua reads mock.resources at load: pass it through a global set before the call
local mockTbl
do
  local env = setmetatable({}, { __index = _G })
  -- the mock is plain Lua; it just needs `mock.resources` available while it loads
  local orig = chunk
  local pre = { resources = resources, uisrc = uisrc }
  -- patch: mock.lua creates `local mock = {...}`; inject the paths via a global it reads
  _G.__MOCK_PRE = pre
end
local src = io.open(here .. "/mock.lua"):read("*a")
src = src:gsub("local mock = {", "local mock = { resources = __MOCK_PRE.resources, uisrc = __MOCK_PRE.uisrc,", 1)
local mock = assert(loadstring(src, "@" .. here .. "/mock.lua"))()
_G.__MOCK_PRE = nil
assert(loadfile(here .. "/api.lua"))(mock)
_G.MOCK = mock
local G, D = _G, mock.D
local print = function(...) io.write(table.concat({ ... }, " "), "\n") end

-- C-side frames
mock.newObject("Frame", "WorldFrame", nil, true)

-- ---------------------------------------------------------------- Blizzard UI
mock.addonList, mock.addonByName = {}, {}
local units = dofile(gen .. "/ui.lua")
local unitByName = {}
for _, u in ipairs(units) do
  unitByName[u.name] = u
  if u.name ~= "FrameXML" then
    local a = { name = u.name, lod = u.lod, security = "SECURE", unit = u, blizzard = true }
    mock.addonList[#mock.addonList + 1] = a; mock.addonByName[u.name] = a
  end
end

local function runItems(u, root, envFor, addonName, addonTable)
  for _, it in ipairs(u.items) do
    local kind, val = it[1], it[2]
    if os.getenv("TRACE") then io.stderr:write("[load] ", tostring(kind == "xml" and ("xml " .. tostring(val.n)) or val):sub(1, 80), "\n") end
    if kind == "lua" then
      local path = root .. "/" .. val
      local fn, err = loadfile(path)
      if not fn then
        mock.recordError(err, err, "load " .. val)
      else
        if envFor then setfenv(fn, envFor) end
        mock.ops = 0
        local ok, e = xpcall(function() return fn(addonName, addonTable) end, function(e) return { e = e, tb = debug.traceback(tostring(e), 2) } end)
        if not ok then mock.recordError(e.e, e.tb, "load " .. val) end
      end
    elseif kind == "inline" then
      local fn = loadstring(val)
      if fn then pcall(fn) end
    else
      local node = val
      local parent = node.par and G[node.par] or nil
      local ok, e = xpcall(function() return mock.Instantiate(node, parent) end, function(e) return { e = e, tb = debug.traceback(tostring(e), 2) } end)
      if not ok then mock.recordError(e.e, e.tb, "xml " .. tostring(node.n)) end
    end
  end
end

local function loadUnit(name)
  local a = mock.addonByName[name]
  if a and a.loaded then return true end
  local u = unitByName[name]
  if not u then return false, "MISSING" end
  if u.deps and u.deps ~= "" then for d in u.deps:gmatch("[%w_]+") do loadUnit(d) end end
  if a then a.loaded = true end
  -- FrameXML files get no varargs; Blizzard addons get (name, table) like any addon
  if name == "FrameXML" then runItems(u, uisrc, nil) else runItems(u, uisrc, nil, name, {}) end
  if name ~= "FrameXML" and mock.events.ADDON_LOADED then mock.FireEvent("ADDON_LOADED", name, false) end
  return true
end
function mock.LoadBlizzardAddOn(name)
  if mock.addonByName[name] and not mock.addonByName[name].blizzard then return true end
  local ok, why = loadUnit(name)
  if not ok then return false, why end
  return true
end

loadUnit("FrameXML")
for _, u in ipairs(units) do if u.name ~= "FrameXML" and not u.lod then loadUnit(u.name) end end
mock.notes.blizzardBootErrors = mock.blzErrors
-- set by ChatFrame1's OnLoad in the client, which the mock cannot run completely
if not G.DEFAULT_CHAT_FRAME then G.DEFAULT_CHAT_FRAME = G.ChatFrame1 end
if not G.SELECTED_CHAT_FRAME then G.SELECTED_CHAT_FRAME = G.ChatFrame1 end

-- ---------------------------------------------------------------- addon (pfUI)
local blzKeys = {}
for k in pairs(G) do blzKeys[k] = true end
mock.blzKeys = blzKeys
local proxy = {}
local proxyMT = {
  __index = function(_, k) if k == "_G" then return proxy end return G[k] end,
  __newindex = function(_, k, v)
    if blzKeys[k] and type(k) == "string" then
      local isAddon = mock.fromAddon()
      if isAddon or true then
        local tb = debug.traceback("", 2)
        local where = tb:match("AddOns/pfUI/([^:]+:%d+)")
        if where then
          local key = "global " .. k
          if not mock.taint[key] then mock.taint[key] = { kind = "global", where = "pfUI/" .. where, name = k } end
        end
      end
    end
    G[k] = v
  end,
}
setmetatable(proxy, proxyMT)
mock.proxy = proxy
local rawset_, rawget_, next_, pairs_ = rawset, rawget, next, pairs
G.rawset = function(t, k, v) if t == proxy then proxyMT.__newindex(t, k, v); return t end return rawset_(t, k, v) end
G.rawget = function(t, k) if t == proxy then return rawget_(G, k) end return rawget_(t, k) end
G.next = function(t, k) if t == proxy then return next_(G, k) end return next_(t, k) end
G.pairs = function(t) if t == proxy then return next_, G, nil end return pairs_(t) end
local getfenv_ = getfenv
G.getfenv = function(f) local e = getfenv_(type(f) == "number" and (f == 0 and 0 or f + 1) or f); if e == G then return proxy end return e end

local addonRoot = "Interface/AddOns/pfUI"
local pf = dofile(gen .. "/pfui.lua")[1]
local a = { name = "pfUI", title = "pfUI", lod = false, security = "INSECURE", loaded = true, toc = addonRoot .. "/pfUI.toc" }
mock.addonList[#mock.addonList + 1] = a; mock.addonByName.pfUI = a
-- loadfile chunk names must contain AddOns/pfUI/ so errors are attributed to the addon
local realLoadfile = loadfile
runItems({ items = pf.items }, addonRoot, proxy, "pfUI", {})

mock.FireEvent("ADDON_LOADED", "pfUI", false)
mock.FireEvent("SPELLS_CHANGED")
mock.FireEvent("VARIABLES_LOADED")
mock.loggedIn = true
mock.FireEvent("PLAYER_LOGIN")
mock.FireEvent("PLAYER_ENTERING_WORLD", true, false)
mock.FireEvent("UPDATE_BINDINGS")
mock.Tick(30)

if scenario then assert(loadfile(scenario))(mock) end

-- every name the running client + compat layer + pfUI environment define (for tools/apicheck.py);
-- after the scenario, which loads every load-on-demand Blizzard addon, so their frames count too
if os.getenv("DUMP_NAMES") then
  local out = assert(io.open(os.getenv("DUMP_NAMES"), "w"))
  local seen = {}
  local function emit(n) if not seen[n] then seen[n] = true; out:write(n, "\n") end end
  local function dumpTable(prefix, t, depth)
    for k, v in pairs_(t) do
      if type(k) == "string" then
        emit(prefix .. k)
        if type(v) == "table" and depth > 0 and not mock.D(v) and (k:find("^C_") or k:find("Util$") or k:find("Mixin$") or prefix == "Enum." or k == "Enum") then
          dumpTable(prefix .. k .. ".", v, depth - 1)
        end
      end
    end
  end
  dumpTable("", G, 2)
  if G.pfUI and G.pfUI.env then for k in pairs_(G.pfUI.env) do if type(k) == "string" then emit(k) end end end
  out:close()
end


-- ---------------------------------------------------------------- report
local function sortedValues(t, f)
  local out = {}
  for _, v in pairs(t) do out[#out + 1] = v end
  table.sort(out, f or function(a, b) return tostring(a.where or a.err) < tostring(b.where or b.err) end)
  return out
end
local errs = sortedValues(mock.errors, function(a, b) return a.order < b.order end)
print(("== pfUI errors: %d distinct"):format(#errs))
for _, e in ipairs(errs) do
  print(("  [%dx] %s"):format(e.count, e.err))
  print("        in " .. tostring(e.context))
  if os.getenv("TB") then print(e.tb) end
end
local log = G.pfUI and G.pfUI.loadlog
if log then
  local failed = {}
  for _, k in ipairs(log.order) do if log.status[k] ~= "ok" then failed[#failed + 1] = k end end
  print(("== pfUI modules/skins that failed to load: %d of %d"):format(#failed, #log.order))
  for _, k in ipairs(failed) do print("  " .. k .. ": " .. tostring(log.status[k]):match("^[^\n]*")) end
end
local bl = sortedValues(mock.blocked)
print(("== protected frame changes during combat from pfUI: %d"):format(#bl))
for _, b in ipairs(bl) do print(("  [%dx] %s %s:%s()"):format(b.count, b.where, tostring(b.frame), b.op)) end
local tt = sortedValues(mock.taint)
print(("== taint (writes to Blizzard globals/frames, protected calls): %d"):format(#tt))
for _, t in ipairs(tt) do print(("  %-16s %-40s %s"):format(t.kind, t.name, t.where)) end
print(("== Blizzard UI errors in the mock (not pfUI): %d (at boot %d)"):format(mock.blzErrors, mock.notes.blizzardBootErrors))
if os.getenv("BLZ") then for _, e in ipairs(mock.blzErrorList) do print("  " .. e) end end
os.exit(#errs == 0 and 0 or 1)
