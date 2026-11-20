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
  local before = {}
  for k in pairs(G) do before[k] = true end
  if name == "FrameXML" then runItems(u, uisrc, nil) else runItems(u, uisrc, nil, name, {}) end
  if mock.snapshotTables then
    local new = {}
    for k in pairs(G) do if not before[k] then new[k] = true end end
    mock.snapshotTables(new)
  end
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
-- the shop window (Blizzard_StoreUI, the secure store the client loads with its own code) is not in
-- the mock; the window manager asks it whether it is open before placing any panel (ShowUIPanel ->
-- FramePositionDelegate -> StoreFrame_IsShown). A closed stand-in lets ShowUIPanel work as in the game.
if not G.StoreFrame then
  G.StoreFrame = G.CreateFrame("Frame", "StoreFrame", G.UIParent)
  G.StoreFrame:Hide()
  G.StoreFrame:SetAttribute("isshown", false)
end
-- set by ChatFrame1's OnLoad in the client, which the mock cannot run completely
if not G.DEFAULT_CHAT_FRAME then G.DEFAULT_CHAT_FRAME = G.ChatFrame1 end
if not G.SELECTED_CHAT_FRAME then G.SELECTED_CHAT_FRAME = G.ChatFrame1 end

-- Blizzard's global tables (mixins, data tables, namespaces) and the functions in them, taken
-- before pfUI loads and after each Blizzard addon loads: a function pfUI puts in their place
-- later is a replaced Blizzard function (the end-of-session scan reports it)
local blzTables = {}
mock.blzTables = blzTables
local function snapshotTables(keys)
  for k in pairs(keys) do
    local v = rawget(G, k)
    if type(k) == "string" and type(v) == "table" and not mock.D(v) and not blzTables[v] then
      local fns = {}
      for fk, fv in pairs(v) do if type(fk) == "string" and type(fv) == "function" then fns[fk] = fv end end
      blzTables[v] = { name = k, fns = fns }
    end
  end
end
mock.snapshotTables = snapshotTables

-- ---------------------------------------------------------------- addon (pfUI)
local blzKeys = {}
for k in pairs(G) do blzKeys[k] = true end
snapshotTables(blzKeys)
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
local templatesBefore = {}
for k in pairs(mock.templates) do templatesBefore[k] = true end
runItems({ items = pf.items }, addonRoot, proxy, "pfUI", {})
mock.addonTemplates = {}
for k in pairs(mock.templates) do if not templatesBefore[k] then mock.addonTemplates[k] = true end end

-- PROFILE=<name>: start with one of pfUI's built-in profiles, as loading it in the config does
-- (pfUI_config = a copy of the profile, the rest filled with defaults when pfUI loads it)
local profile = os.getenv("PROFILE")
-- CONFIG_FILE=<file>: start with that saved config (a Lua chunk returning the table), as written by
-- DUMP_CONFIG=<file> at the end of an earlier session; ALLON=1 turns every "0"/"1" option on
local configFile = os.getenv("CONFIG_FILE")
if configFile and configFile ~= "" then
  local cfg = assert(loadfile(configFile))()
  if os.getenv("ALLON") == "1" then
    local function flip(t, path)
      for k, v in pairs(t) do
        if type(v) == "table" then
          -- positions and other addons' settings stay as they are
          if k ~= "position" and k ~= "disabled" and k ~= "thirdparty" then flip(v, path .. "." .. k) end
        -- (click-cast slots are spell names or actions, not switches)
        -- ("disable..." and "hide..." switches stay off: they would take code out, not run more)
        elseif v == "0" and not (type(k) == "string" and (k:find("^clickcast.") or k:find("^disable") or k:find("^hide"))) then t[k] = "1" end
      end
    end
    flip(cfg, "")
  end
  G.pfUI_config = cfg
  G.pfUI_init = G.pfUI_init or {}
  print("== config: " .. configFile .. (os.getenv("ALLON") == "1" and " (every option on)" or ""))
elseif profile and profile ~= "" then
  assert(G.pfUI_profiles and G.pfUI_profiles[profile], "no such profile: " .. profile)
  G.pfUI_config = G.CopyTable(G.pfUI_profiles[profile])
  G.pfUI_init = G.pfUI_init or {}
  print("== profile: " .. profile)
end
-- SKINS_OFF=1: every pfUI skin turned off (the layout check's baseline: Blizzard's own layout)
if os.getenv("SKINS_OFF") == "1" and G.pfUI and G.pfUI.skins then
  G.pfUI_config = G.pfUI_config or {}
  G.pfUI_config.disabled = G.pfUI_config.disabled or {}
  for _, name in ipairs(G.pfUI.skins) do G.pfUI_config.disabled["skin_" .. name] = "1" end
  print("== every pfUI skin off")
end
-- pfQuest's saved variables as a second session finds them (the game sets them before ADDON_LOADED):
-- the scenario checks pfQuest keeps them (it had replaced them with empty tables, so its welcome
-- screen came back on every reload)
if G.pfQuest_config == nil then
  G.pfQuest_config = { welcome = "1", pfUI_saved = true }
  G.pfQuest_history = { [1] = { 0, 1 }, pfUI_saved = true }
  G.pfQuest_colors = { pfUI_saved = true }
  G.pfBrowser_fav = { units = {}, objects = {}, items = {}, quests = {}, pfUI_saved = true }
end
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


-- DUMP_CONFIG=<file>: the config pfUI ended the session with (its defaults filled in)
if os.getenv("DUMP_CONFIG") and G.pfUI_config then
  local out = assert(io.open(os.getenv("DUMP_CONFIG"), "w"))
  local function ser(v, ind)
    if type(v) == "table" then
      local keys = {}
      for k in pairs_(v) do keys[#keys + 1] = k end
      table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
      local parts = {}
      for _, k in ipairs(keys) do
        local kv = v[k]
        if type(kv) == "table" or type(kv) == "string" or type(kv) == "number" or type(kv) == "boolean" then
          parts[#parts + 1] = ind .. "  [" .. string.format("%q", k) .. "] = " .. ser(kv, ind .. "  ") .. ","
        end
      end
      return "{\n" .. table.concat(parts, "\n") .. "\n" .. ind .. "}"
    elseif type(v) == "string" then return string.format("%q", v)
    else return tostring(v) end
  end
  out:write("return " .. ser(G.pfUI_config, ""))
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
-- end-of-session scan: functions written in pfUI's files that now sit where Blizzard had its own
-- function (a field of a Blizzard global table or object), or that hide a widget method of a
-- Blizzard object. hooksecurefunc's wrappers are the client's, not pfUI's, so hooks do not count.
do
  local function fromPfUI(f)
    -- through hooksecurefunc's wrappers to the function they call first
    while mock.hookInner and mock.hookInner[f] do f = mock.hookInner[f] end
    local info = debug.getinfo(f, "S")
    return info and info.source and info.source:find("AddOns/pfUI/", 1, true) and info.source:match("AddOns/pfUI/(.*)")
  end
  local function report(kind, name, f)
    while mock.hookInner and mock.hookInner[f] do f = mock.hookInner[f] end
    local info = debug.getinfo(f, "S")
    local where = "pfUI/" .. tostring(fromPfUI(f)) .. ":" .. tostring(info.linedefined)
    mock.taint[kind .. " " .. name] = { kind = kind, where = where, name = name }
  end
  for t, info in pairs_(mock.blzTables) do
    for k, orig in pairs_(info.fns) do
      local cur = rawget_(t, k)
      if cur ~= orig and type(cur) == "function" and fromPfUI(cur) and not fromPfUI(orig) then report("overwrite", info.name .. "." .. k, cur) end
    end
  end
  for ud, d in pairs_(mock.byUD) do
    local o = d.obj
    if mock.blizzard[o] then
      local methods = getmetatable(o) and getmetatable(o).__index
      local orig = mock.blzFrameFns[o]
      for k, v in pairs_(o) do
        if type(k) == "string" and type(v) == "function" and fromPfUI(v) then
          local pd = d.parent and mock.D(d.parent)
          local oname = (d.name or ("<anon " .. tostring(d.type) .. " in " .. tostring(pd and pd.name or "?") .. ">")) .. "." .. k
          if orig and orig[k] ~= nil and orig[k] ~= v and not fromPfUI(orig[k]) then report("overwrite", oname, v)
          elseif type(methods) == "table" and methods[k] ~= nil then report("method", oname, v) end
        end
      end
    end
  end
end
local tt = sortedValues(mock.taint)
-- what the rules forbid first: Blizzard globals re-assigned, Blizzard functions / widget methods
-- replaced, protected calls; then the new fields pfUI adds to Blizzard frames
local bad, added = {}, {}
for _, t in ipairs(tt) do if t.kind == "field" then added[#added + 1] = t else bad[#bad + 1] = t end end
-- the documented exceptions (PORTING_NOTES.md, build 38 and 39, and 1.0.1): the font constants only the
-- engine reads, and the chat frames' AddMessage (Blizzard's own chat filter API puts addon code at
-- the same place in the same handler)
local function allowed(t)
  if t.kind == "global" and (t.name == "STANDARD_TEXT_FONT" or t.name == "DAMAGE_TEXT_FONT" or
    t.name == "NAMEPLATE_FONT" or t.name == "UNIT_NAME_FONT") then return true end
  if t.kind == "overwrite" and t.name:match("^ChatFrame%d+%.AddMessage$") then return true end
  -- an entry's click action, which Blizzard's UIDropDownMenu_AddButton stores on the shared list's
  -- button: how every addon fills a drop down (each menu that opens sets its own again)
  if t.kind == "overwrite" and t.name:match("^DropDownList%d+Button%d+%.func$") then return true end
end
local unexpected = 0
for _, t in ipairs(bad) do if not allowed(t) then unexpected = unexpected + 1 end end
print(("== taint: Blizzard globals, functions or methods pfUI replaced, protected calls: %d, not allowed: %d"):format(#bad, unexpected))
for _, t in ipairs(bad) do print(("  %-16s %-40s %s%s"):format(t.kind, t.name, t.where, allowed(t) and "  (documented exception)" or "")) end
do
  local list = {}
  for t in pairs(mock.missingTextures or {}) do list[#list + 1] = t end
  table.sort(list)
  print(("== pictures in pfUI's folder that pfUI set and that are not there (1.14 draws them green): %d"):format(#list))
  for _, t in ipairs(list) do print("  " .. t) end
end
print(("== new fields pfUI added to Blizzard frames: %d"):format(#added))
if os.getenv("FIELDS") then for _, t in ipairs(added) do print(("  %-16s %-40s %s"):format(t.kind, t.name, t.where)) end end
do
  -- LAYOUT_DUMP=<file>: write the findings' keys; LAYOUT_BASELINE=<file>: leave out the findings
  -- that file lists (the same layout with pfUI's skins off: Blizzard's own)
  local function key(t) return t.window .. "|" .. t.kind .. "|" .. t.what end
  if os.getenv("LAYOUT_DUMP") then
    local out = assert(io.open(os.getenv("LAYOUT_DUMP"), "w"))
    for _, t in pairs(mock.layoutIssues or {}) do out:write(key(t), "\n") end
    out:close()
  end
  local baseline = {}
  local bf = os.getenv("LAYOUT_BASELINE") and io.open(os.getenv("LAYOUT_BASELINE"))
  if bf then for l in bf:lines() do baseline[l] = true end bf:close() end
  local mine = {}
  for k, t in pairs(mock.layoutIssues or {}) do
    -- (a finding with one of pfUI's own frames, pf..., is never Blizzard's: the baseline run has
    -- pfUI's modules on, so it would hide the finding there, as it hid the Outfits button over the
    -- character window's close button)
    local pfOwn = t.what:find("%f[%w]pf%u") ~= nil
    if not baseline[key(t)] or t.kind == "tabs overlap" or pfOwn then mine[k] = t end
  end
  local li = sortedValues(mine, function(a, b) return (a.window .. a.kind .. a.what) < (b.window .. b.kind .. b.what) end)
  local placed, unplaced, windows = 0, 0, 0
  for _, st in pairs(mock.layoutStats or {}) do placed, unplaced, windows = placed + st.placed, unplaced + st.unplaced, windows + 1 end
  print(("== layout findings in skinned windows: %d (%d windows, %d items placed, %d not placeable)"):format(#li, windows, placed, unplaced))
  if os.getenv("LAYOUT_STATS") then
    for k, st in pairs(mock.layoutStats or {}) do print(("  stats %-26s placed %4d  not %4d"):format(k, st.placed, st.unplaced)) end
  end
  for _, t in ipairs(li) do print(("  %-22s %-16s %-60s %s"):format(t.window, t.kind, t.what, t.detail)) end
end
print(("== Blizzard UI errors in the mock (not pfUI): %d (at boot %d)"):format(mock.blzErrors, mock.notes.blizzardBootErrors))
if os.getenv("BLZ") then for _, e in ipairs(mock.blzErrorList) do print("  " .. e) end end
os.exit(#errs == 0 and 0 or 1)
