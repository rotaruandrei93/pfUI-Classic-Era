-- Global API of the mock client. Every name in GlobalAPI.lua exists (as a stub returning the
-- documented default); the functions the boot path depends on are implemented.
local mock = ...
local G = mock.G
local state = mock.state
local D = mock.D
local res = mock.resources

-- ---------------------------------------------------------------- WoW's Lua extensions
local function strsplit(sep, s, limit)
  if s == nil then error("bad argument #2 to 'strsplit' (string expected, got nil)", 2) end
  s = tostring(s)
  local out, pos, n = {}, 1, 0
  while true do
    n = n + 1
    if limit and n >= limit then out[#out + 1] = s:sub(pos); break end
    local a, b = nil, nil
    for i = pos, #s do if sep:find(s:sub(i, i), 1, true) then a = i; break end end
    if not a then out[#out + 1] = s:sub(pos); break end
    out[#out + 1] = s:sub(pos, a - 1); pos = a + 1
  end
  return unpack(out)
end
G.strsplit = strsplit
G.strjoin = function(sep, ...) local t = { ... }; for i = 1, select("#", ...) do t[i] = tostring(t[i]) end return table.concat(t, sep) end
G.strconcat = function(...) return table.concat({ ... }) end
G.strtrim = function(s, chars)
  chars = chars and ("[" .. chars:gsub("[%]%^%-]", "%%%0") .. "]") or "%s"
  return (s:gsub("^" .. chars .. "+", ""):gsub(chars .. "+$", ""))
end
G.string.trim = G.strtrim; G.string.split = function(s, sep, ...) return strsplit(sep, s, ...) end
G.string.join = G.strjoin
G.strlen, G.strlower, G.strupper, G.strsub, G.strfind, G.strmatch, G.strbyte, G.strchar, G.strrep, G.strrev, G.gsub, G.format =
  string.len, string.lower, string.upper, string.sub, string.find, string.match, string.byte, string.char, string.rep, string.reverse, string.gsub, string.format
G.strlenutf8 = string.len
G.strcmputf8i = function(a, b) a, b = a:lower(), b:lower(); return a < b and -1 or (a > b and 1 or 0) end
G.gmatch = string.gmatch
G.tinsert, G.tremove, G.sort, G.getn = table.insert, table.remove, table.sort, table.getn
G.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
G.table.wipe = G.wipe
G.tContains = nil -- FrameXML defines it
G.floor, G.ceil, G.abs, G.max, G.min, G.sqrt, G.exp, G.log, G.log10, G.random = math.floor, math.ceil, math.abs, math.max, math.min, math.sqrt, math.exp, math.log, math.log10, math.random
G.mod = math.fmod; G.fmod = math.fmod; G.frexp = math.frexp; G.ldexp = math.ldexp
G.sin = function(d) return math.sin(math.rad(d)) end; G.cos = function(d) return math.cos(math.rad(d)) end
G.tan = function(d) return math.tan(math.rad(d)) end
G.asin = function(x) return math.deg(math.asin(x)) end; G.acos = function(x) return math.deg(math.acos(x)) end
G.atan = function(x) return math.deg(math.atan(x)) end; G.atan2 = function(y, x) return math.deg(math.atan2(y, x)) end
G.deg, G.rad, G.PI = math.deg, math.rad, math.pi
G.date, G.time, G.difftime = os.date, os.time, os.difftime
G.tostringall = function(...) local t = { ... }; for i = 1, select("#", ...) do t[i] = tostring(t[i]) end return unpack(t, 1, select("#", ...)) end
G.debugstack = function() return debug.traceback() end
G.debuglocals = function() return "" end
G.debugprofilestop = function() return state.time * 1000 end
G.debugprofilestart = function() end
-- the default handler reports like the client's error window: into the mock's error list
local errhandler = function(e) mock.recordError(e, debug.traceback(tostring(e), 2), "error handler"); return e end
G.geterrorhandler = function() return errhandler end
-- a handler set by an addon (pfUI's "errors to chat / hidden" setting) still reports to the
-- mock first: every error reaching a handler counts, whatever the player chose to see
G.seterrorhandler = function(f)
  errhandler = function(e) mock.recordError(e, debug.traceback(tostring(e), 2), "error handler"); return f(e) end
end
-- secure while no addon code is on the stack (the engine's view, approximated)
G.issecure = function() return not mock.fromAddon() end
G.issecurevariable = function(t, k) return true, nil end
G.securecall = function(f, ...) if type(f) == "string" then f = G[f] end return f(...) end
G.securecallfunction = function(f, ...) return f(...) end
G.secureexecuterange = function(t, f, ...) for k, v in pairs(t) do f(k, v, ...) end end
G.forceinsecure = function() end
G.scrub = function(...) return ... end
G.getglobal = function(n) return G[n] end
G.setglobal = function(n, v) G[n] = v end
G.hooksecurefunc = function(t, name, fn)
  if type(t) == "string" then t, name, fn = G, t, name end
  if t == mock.proxy then t = G end  -- the addon's view of _G
  local old = t[name]
  if type(old) ~= "function" then error("hooksecurefunc(): " .. tostring(name) .. " is not a function", 2) end
  local wrapper = function(...) local r = { old(...) }; fn(...); return unpack(r) end
  -- the function under the hook, for the taint scan (a hook on a function pfUI put in place still
  -- leaves pfUI's function there)
  mock.hookInner = mock.hookInner or setmetatable({}, { __mode = "k" })
  mock.hookInner[wrapper] = old
  rawset(t, name, wrapper)
end
G.newproxy = newproxy
G.loadstring_untainted = loadstring
-- bit library (Lua BitOp subset)
local function tobit(x) x = math.floor(x) % 4294967296; return x end
local function bop(a, b, f)
  a, b = tobit(a), tobit(b); local r, p = 0, 1
  for _ = 1, 32 do local x, y = a % 2, b % 2; if f(x, y) then r = r + p end a, b, p = (a - x) / 2, (b - y) / 2, p * 2 end
  return r
end
G.bit = {
  band = function(a, b, ...) local r = bop(a, b, function(x, y) return x == 1 and y == 1 end); if ... then return G.bit.band(r, ...) end return r end,
  bor = function(a, b, ...) local r = bop(a, b or 0, function(x, y) return x == 1 or y == 1 end); if ... then return G.bit.bor(r, ...) end return r end,
  bxor = function(a, b) return bop(a, b, function(x, y) return x ~= y end) end,
  bnot = function(a) return 4294967295 - tobit(a) end,
  lshift = function(a, n) return tobit(a * 2 ^ n) end,
  rshift = function(a, n) return math.floor(tobit(a) / 2 ^ n) end,
  arshift = function(a, n) return math.floor(tobit(a) / 2 ^ n) end,
  tobit = tobit, mod = math.fmod,
}

-- ---------------------------------------------------------------- reference lists
local function list(file)
  local t = {}
  local s = assert(io.open(res .. "/" .. file)):read("*a")
  for n in s:gmatch('\n%s*"([^"]+)",') do t[#t + 1] = n end
  return t
end
mock.GlobalAPI = list("GlobalAPI.lua")
for _, e in ipairs(list("Events.lua")) do mock.events[e] = true end

-- documented return types for C_ functions
local docs = {}
do
  local dummy = { AddDocumentationTable = function(_, t)
    for _, f in ipairs(t.Functions or {}) do
      docs[(t.Namespace and (t.Namespace .. ".") or "") .. f.Name] = f.Returns or {}
    end
  end }
  G.APIDocumentation = dummy
  local dir = mock.uisrc .. "/Interface/AddOns/Blizzard_APIDocumentation/"
  local p = io.popen('ls "' .. dir .. '"')
  for f in p:lines() do
    if f:match("Documentation%.lua$") and f ~= "Blizzard_APIDocumentation.lua" then
      local chunk = loadfile(dir .. f)
      if chunk then pcall(chunk) end
    end
  end
  p:close()
  G.APIDocumentation = nil
end
local function defaultFor(ret)
  if ret.Nilable then return nil end
  local t = ret.Type
  if t == "bool" then return false elseif t == "number" then return 0 elseif t == "string" or t == "cstring" then return ""
  elseif t == "table" then return {} end
  return nil
end
local function makeStub(full)
  local rets = docs[full]
  if rets and #rets > 0 then
    return function()
      local out = {}
      for i, r in ipairs(rets) do out[i] = defaultFor(r) end
      return unpack(out, 1, #rets)
    end
  end
  return function() end
end
for _, full in ipairs(mock.GlobalAPI) do
  local ns, fn = full:match("^([%w_]+)%.([%w_]+)$")
  if ns then
    G[ns] = rawget(G, ns) or {}
    if G[ns][fn] == nil then G[ns][fn] = makeStub(full) end
  elseif rawget(G, full) == nil then
    G[full] = makeStub(full)
  end
end

-- Enum, CVars, strings
dofile(res .. "/LuaEnum.lua")
do
  local chunk = assert(loadfile(res .. "/CVars.lua"))
  local env = setmetatable({}, { __index = G })
  setfenv(chunk, env)
  local ok, cv = pcall(chunk)
  local CVars = (ok and type(cv) == "table") and cv or env.CVars
  if CVars and CVars.var then for k, v in pairs(CVars.var) do state.cvars[k:lower()] = { name = k, value = tostring(v[1]) } end end
  if CVars and CVars.command then end
end
dofile(res .. "/GlobalStrings.lua")

-- ---------------------------------------------------------------- implemented functions
G.CreateFrame = mock.CreateFrame
G.GetTime = function() return state.time end
G.GetServerTime = function() return os.time() end
G.time = os.time
G.GetBuildInfo = function() return unpack(state.build) end
G.GetLocale = function() return state.locale end
G.GetRealmName = function() return "Mockrealm" end
G.GetNormalizedRealmName = function() return "Mockrealm" end
G.InCombatLockdown = function() return state.combat end
G.GetCVar = function(n) local c = state.cvars[tostring(n):lower()]; return c and c.value or nil end
G.GetCVarDefault = G.GetCVar
G.GetCVarBool = function(n) return G.GetCVar(n) == "1" end
G.SetCVar = function(n, v) local k = tostring(n):lower(); state.cvars[k] = state.cvars[k] or { name = n }; state.cvars[k].value = tostring(v == true and 1 or v == false and 0 or v); return true end
-- the client's UI scale settings always exist
state.cvars.uiscale = state.cvars.uiscale or { name = "uiScale", value = "1" }
state.cvars.useuiscale = state.cvars.useuiscale or { name = "useUiScale", value = "0" }
G.RegisterCVar = function(n, v) local k = tostring(n):lower(); if not state.cvars[k] then state.cvars[k] = { name = n, value = tostring(v or "") } end end
if G.C_CVar then
  G.C_CVar.GetCVar = G.GetCVar; G.C_CVar.SetCVar = G.SetCVar; G.C_CVar.GetCVarBool = G.GetCVarBool
  G.C_CVar.GetCVarDefault = G.GetCVar; G.C_CVar.RegisterCVar = G.RegisterCVar
end
G.GetScreenWidth = function() return 1920 end
G.GetScreenHeight = function() return 1080 end
G.GetPhysicalScreenSize = function() return 1920, 1080 end
G.GetCursorPosition = function() return 500, 500 end
G.GetFramerate = function() return 60 end
G.GetNetStats = function() return 0, 0, 50, 50 end
G.GetMouseFocus = function() return nil end
G.GetCurrentKeyBoardFocus = function() return mock.focus end
G.IsShiftKeyDown = function() return false end
G.IsControlKeyDown = function() return false end
G.IsAltKeyDown = function() return false end
G.IsModifierKeyDown = function() return false end
G.IsMouseButtonDown = function() return false end
G.GetMoney = function() return 123456 end
G.CreateFont = function(name)
  local f = mock.newObject("Font", name, nil, false)
  return f
end
if G.C_Item then
  G.C_Item.DoesItemExistByID = function(id) return type(id) == "number" or (type(id) == "string" and id ~= "") end
  G.C_Item.IsItemDataCachedByID = function() return true end
  G.C_Item.IsItemDataCached = function() return true end
end
G.GetCoinTextureString = function(m) return tostring(m) .. "c" end
G.GetCoinText = function(m) return tostring(m) .. " Copper" end
G.UnitName = function(u) if u == "player" then return state.player.name end if u == "target" and state.target then return "Target" end end
G.UnitGUID = function(u) if u == "player" then return state.player.guid end end
G.UnitClass = function(u) if u == "player" or (u == "target" and state.target) then return state.player.class, state.player.classFile, 8 end end
G.UnitClassBase = function(u) if u == "player" then return state.player.classFile, 8 end end
G.UnitRace = function(u) if u == "player" then return state.player.race, state.player.raceFile, 1 end end
G.UnitLevel = function(u) if u == "player" or (u == "target" and state.target) then return state.player.level end return 0 end
G.UnitEffectiveLevel = G.UnitLevel
G.UnitFactionGroup = function(u) if u == "player" then return state.player.faction, state.player.faction end end
G.UnitSex = function() return 2 end
G.UnitExists = function(u) return u == "player" or (u == "target" and state.target) or false end
G.UnitIsUnit = function(a, b) return a == b end
G.UnitIsPlayer = function(u) return u == "player" end
G.UnitIsConnected = function(u) return G.UnitExists(u) end
G.UnitIsDead = function() return false end
G.UnitIsGhost = function() return false end
G.UnitIsDeadOrGhost = function() return false end
G.UnitIsAFK = function() return false end
G.UnitHealth = function(u) return G.UnitExists(u) and 1000 or 0 end
G.UnitHealthMax = function(u) return G.UnitExists(u) and 1000 or 0 end
G.UnitPower = function(u) return G.UnitExists(u) and 500 or 0 end
G.UnitPowerMax = function(u) return G.UnitExists(u) and 1000 or 0 end
G.UnitPowerType = function() return 0, "MANA" end
G.UnitXP = function() return 100 end
G.UnitXPMax = function() return 1000 end
G.GetXPExhaustion = function() return nil end
G.UnitReaction = function() return 4 end
G.UnitCanAttack = function() return false end
G.UnitCanAssist = function() return true end
G.UnitAffectingCombat = function() return state.combat end
G.UnitInRaid = function() return nil end
G.UnitInParty = function() return false end
G.IsInGroup = function() return false end
G.IsInRaid = function() return false end
G.GetNumGroupMembers = function() return 0 end
G.GetNumSubgroupMembers = function() return 0 end
G.UnitCreatureType = function() return "Humanoid" end
G.UnitClassification = function() return "normal" end
G.UnitAura = function() return nil end
G.UnitBuff = function() return nil end
G.UnitDebuff = function() return nil end
G.UnitCastingInfo = function() return nil end
G.UnitChannelInfo = function() return nil end
G.CastingInfo = function() return nil end
G.ChannelInfo = function() return nil end
G.GetNumAddOns = function() return #mock.addonList end
G.GetAddOnInfo = function(i)
  local a = type(i) == "number" and mock.addonList[i] or mock.addonByName[i]
  if not a then return nil end
  return a.name, a.title or a.name, a.notes or "", a.loadable ~= false, a.reason, a.security or "INSECURE", false
end
G.GetAddOnMetadata = function(a, f)
  local x = mock.addonByName[type(a) == "number" and mock.addonList[a].name or a]
  if x and not x.meta and x.toc then
    x.meta = {}
    for line in io.lines(x.toc) do
      local k, v = line:match("^## ([%w%-]+):%s*(.-)%s*$")
      if k then x.meta[k] = v end
    end
  end
  return x and x.meta and x.meta[f]
end
G.IsAddOnLoaded = function(a) local x = mock.addonByName[type(a) == "number" and mock.addonList[a] and mock.addonList[a].name or a]; return x and x.loaded or false, x and x.loaded or false end
G.IsAddOnLoadOnDemand = function(a) local x = mock.addonByName[a]; return x and x.lod or false end
G.GetAddOnEnableState = function(_, a) return mock.addonByName[a] and 2 or 0 end -- an addon that is not installed is off
G.LoadAddOn = function(a) return mock.LoadBlizzardAddOn(a) end
G.UIParentLoadAddOn = function(a) return mock.LoadBlizzardAddOn(a) end
G.EnableAddOn = function() end; G.DisableAddOn = function() end
G.GetAddOnDependencies = function() return nil end
G.GetBindingKey = function(cmd) return mock.state.bindings[cmd] end
G.GetBindingText = function(k) return k or "" end
G.GetBindingAction = function() return "" end
G.GetNumBindings = function() return 0 end
G.GetCurrentBindingSet = function() return 1 end
G.SetBinding = function() return true end
G.SetBindingClick = function() return true end
G.SetOverrideBinding = function() end
G.SetOverrideBindingClick = function() end
G.ClearOverrideBindings = function() end
G.C_Timer = G.C_Timer or {}
G.C_Timer.After = function(s, fn) table.insert(state.timers, { at = state.time + (s or 0), fn = fn }) end
G.C_Timer.NewTimer = function(s, fn)
  local h = { cancelled = false }
  function h:Cancel() self.cancelled = true end
  function h:IsCancelled() return self.cancelled end
  table.insert(state.timers, { at = state.time + s, fn = function() if not h.cancelled then fn(h) end end, handle = h })
  return h
end
G.C_Timer.NewTicker = function(s, fn, n)
  local h = { cancelled = false, left = n }
  function h:Cancel() self.cancelled = true end
  function h:IsCancelled() return self.cancelled end
  local function run()
    if h.cancelled then return end
    fn(h)
    if h.left then h.left = h.left - 1; if h.left <= 0 then return end end
    table.insert(state.timers, { at = state.time + s, fn = run })
  end
  table.insert(state.timers, { at = state.time + s, fn = run })
  return h
end
G.PlaySound = function(id) if type(id) ~= "number" and not tonumber(id) then error("PlaySound: invalid sound kit id " .. tostring(id), 2) end return true end
G.PlaySoundFile = function() return true end
-- 1.14 keeps string.gfind only to say it was renamed (desktop Lua 5.1 still runs it)
string.gfind = function() error("'string.gfind' was renamed to 'string.gmatch'", 2) end
G.StopSound = function() end
G.GetSpellInfo = function(id) if id then return "Spell" .. tostring(id), nil, 136243, 0, 0, 0, tonumber(id) or 1 end end
G.GetSpellTexture = function() return 136243 end
G.GetSpellCooldown = function() return 0, 0, 1, 1 end
G.GetNumBankSlots = function() return 0, false end
-- (as the client: an item ID, a name or a link, else a usage error; nothing is cached in the mock)
G.GetItemInfo = function(item)
  if type(item) ~= "number" and type(item) ~= "string" then error('Usage: GetItemInfo(itemID|"name"|"itemlink")', 2) end
  return nil
end
G.GetItemIcon = function() return 134400 end
G.GetItemInfoInstant = function(item)
  local id = tonumber(item) or (type(item) == "string" and tonumber(item:match("item:(%d+)")))
  if id then return id, "Miscellaneous", "Junk", "", 134400, 15, 0 end
end
G.GetInventoryItemLink = function() return nil end
G.GetInventorySlotInfo = function(name) return 1, "Interface\\Icons\\INV_Misc_QuestionMark" end
G.GetContainerNumSlots = function(b) if b == 0 then return 16 end if b and b >= 1 and b <= 4 then return 0 end return 0 end
G.GetContainerNumFreeSlots = function() return 0, 0 end
G.GetContainerItemInfo = function() return nil end
G.GetContainerItemLink = function() return nil end
G.GetContainerItemCooldown = function() return 0, 0, 0 end
G.GetActionInfo = function() return nil end
G.HasAction = function() return false end
G.GetActionTexture = function() return nil end
G.GetActionCooldown = function() return 0, 0, 0 end
G.GetActionCount = function() return 0 end
G.IsUsableAction = function() return false, false end
G.IsActionInRange = function() return nil end
G.GetActionBarPage = function() return 1 end
G.GetBonusBarOffset = function() return 0 end
G.GetNumShapeshiftForms = function() return 0 end
G.GetShapeshiftForm = function() return 0 end
G.PetHasActionBar = function() return false end
G.GetPetActionInfo = function() return nil end
G.GetNumSpellTabs = function() return 0 end
G.GetSpellTabInfo = function() return nil end
G.GetNumMacros = function() return 0, 0 end
G.GetMacroInfo = function() return nil end
-- the client appends icon names (or file ids) to the table it is given
local function appendIcons(list) return function(t) for _, v in ipairs(list) do t[#t + 1] = v end; return t end end
G.GetMacroIcons = appendIcons({ "Spell_Holy_Heal", "Ability_Warrior_Charge", 135940 })
G.GetMacroItemIcons = appendIcons({ "INV_Sword_04", "INV_Misc_Bag_08" })
G.GetLooseMacroIcons = appendIcons({ "INV_Misc_QuestionMark" })
G.GetLooseMacroItemIcons = appendIcons({})
G.GetLooseMacroItemIcons = function(t) return t end
G.GetNumSkillLines = function() return 0 end
G.GetNumQuestLogEntries = function() return 0, 0 end
G.GetQuestLogTitle = function() return nil end
G.GetNumTrackingTypes = function() return 0 end
G.GetTrackingInfo = function() return nil end
G.GetTrackingTexture = function() return nil end
G.GetNumFriends = function() return 0 end
G.GetZoneText = function() return "Elwynn Forest" end
G.GetRealZoneText = G.GetZoneText
G.GetSubZoneText = function() return "" end
G.GetMinimapZoneText = G.GetZoneText
G.GetZonePVPInfo = function() return nil end
G.GetGameTime = function() return 12, 0 end
G.GetNumWorldStateUI = function() return 0 end
G.GetChannelList = function() return end
G.GetChatWindowInfo = function(i) return "Chat" .. i, 14, 0, 0, 0, 1, i == 1 or i == 2, 0, 0 end
G.GetChatWindowMessages = function() return end
G.GetChatWindowChannels = function() return end
G.GetChatTypeIndex = function() return 1 end
G.ChatTypeInfo = nil
G.GetNumLanguages = function() return 1 end
G.GetLanguageByIndex = function() return "Common", 7 end
G.GetDefaultLanguage = function() return "Common", 7 end
G.GetAlternativeDefaultLanguage = function() return nil end
G.GetGuildInfo = function() return nil end
G.IsInGuild = function() return false end
G.GetNumRaidMembers = nil
G.GetNumPartyMembers = nil
G.GetRaidRosterInfo = function() return nil end
G.GetLootMethod = function() return "freeforall" end
G.GetLootThreshold = function() return 2 end
G.GetNumLootItems = function() return 0 end
G.GetComboPoints = function() return 0 end
G.GetPlayerFacing = function() return 0 end
G.GetCurrentResolution = function() return 1 end
G.GetScreenResolutions = function() return "1920x1080" end
G.GetMirrorTimerInfo = function() return "UNKNOWN", 0, 0, 0, false, "" end
G.GetMirrorTimerProgress = function() return 0 end
G.GetFileIDFromPath = function() return 1 end
G.SecureCmdOptionParse = function(s) return s end
G.GetClassInfo = function(i) local c = { "Warrior", "Paladin", "Hunter", "Rogue", "Priest", "", "Shaman", "Mage", "Warlock", "", "Druid" }; local f = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "", "SHAMAN", "MAGE", "WARLOCK", "", "DRUID" }; if c[i] and c[i] ~= "" then return c[i], f[i], i end end
G.GetNumClasses = function() return 11 end
G.FillLocalizedClassList = function(t) for i = 1, 11 do local n, f = G.GetClassInfo(i); if f then t[f] = n end end return t end
G.GetText = function(s) return G[s] or s end
G.IsLoggedIn = function() return mock.loggedIn or false end
G.IsTrialAccount = function() return false end
G.IsVeteranTrialAccount = function() return false end
G.GetExpansionLevel = function() return 0 end
G.GetClassicExpansionLevel = function() return 0 end
G.GetMaxPlayerLevel = function() return 60 end
G.GetAccountExpansionLevel = function() return 0 end
G.IsPublicBuild = function() return true end
G.IsOnGlueScreen = function() return false end
G.Is64BitClient = function() return true end
G.IsMacClient = function() return false end
G.IsWindowsClient = function() return true end
G.IsLinuxClient = function() return false end
G.IsTestBuild = function() return false end
G.IsBetaBuild = function() return false end
G.IsGMClient = function() return false end
G.GetCurrentRegion = function() return 3 end
G.GetCurrentRegionName = function() return "EU" end
G.GetTimePreferences = function() return 0 end
G.GetDefaultScale = function() return 1 end
G.GetMinimapShape = nil
G.GetMaxBattlefieldID = function() return 2 end
G.GetBattlefieldStatus = function() return "none" end
G.GetNumBattlefieldScores = function() return 0 end
G.GetNumTalentTabs = function() return 3 end
G.GetTalentTabInfo = function() return "Tab", 136243, 0, "bg" end
G.GetPVPLifetimeStats = function() return 0, 0, 0 end
G.GetPVPRankInfo = function() return "", 0 end
G.UnitPVPRank = function() return 0 end
G.GetRepairAllCost = function() return 0, false end
G.CanMerchantRepair = function() return false end
G.GetMerchantNumItems = function() return 0 end
G.GetNumWhoResults = function() return 0, 0 end
G.GetNumGuildMembers = function() return 0, 0 end
G.GetNumIgnores = function() return 0 end
G.GetNumMapLandmarks = function() return 0 end
G.GetMapInfo = function() return nil end
G.GetDungeonDifficultyID = function() return 1 end
G.GetInstanceInfo = function() return "Azeroth", "none", 0, "", 5, 0, false, 0, 0 end
G.IsInInstance = function() return false, "none" end
G.GetNumDisplayChannels = function() return 0 end
G.GetSelectedDisplayChannel = function() return nil end
G.ChannelPulloutRoster = nil
-- one map with one art layer (Azeroth-sized), enough for the map canvas to lay itself out
G.C_Map = G.C_Map or {}
G.C_Map.GetMapArtLayers = function() return { { layerWidth = 1002, layerHeight = 668, tileWidth = 256, tileHeight = 256,
  minScale = 1, maxScale = 1, additionalZoomSteps = 0 } } end
G.GetItemCount = function() return 0 end  -- nothing in the bags
G.GetQuestGreenRange = function() return 8 end  -- the client always has a green range
G.C_Club = G.C_Club or {}
-- a player in no community: the lists are empty tables, not nil
G.C_Club.GetSubscribedClubs = function() return {} end
G.C_Club.GetInvitationsForSelf = function() return {} end
G.C_Club.GetClubInfo = function() return nil end
G.C_Club.GetMemberInfoForSelf = function() return nil end
G.C_Club.ShouldAllowClubType = function() return true end
G.GetAutoCompleteRealms = function(t) return t or {} end
G.GetPetExperience = function() return 0, 0 end
G.HasPetUI = function() return false, false end
G.GetPetHappiness = function() return nil end
G.UnitHasRelicSlot = function() return false end
G.GetInventoryItemTexture = function() return nil end
G.GetInventoryItemQuality = function() return nil end
G.GetInventoryItemCount = function() return 0 end
G.GetInventoryItemDurability = function() return nil end
G.GetInventoryItemBroken = function() return false end
G.GetInventoryItemCooldown = function() return 0, 0, 0 end
G.GetWeaponEnchantInfo = function() return nil end
G.GetPlayerBuff = nil
G.GetCombatRating = function() return 0 end
G.UnitStat = function() return 10, 10, 0, 0 end
G.UnitArmor = function() return 100, 100, 100, 0, 0 end
G.UnitAttackPower = function() return 100, 0, 0 end
G.UnitRangedAttackPower = function() return 100, 0, 0 end
G.UnitAttackSpeed = function() return 2, 2 end
G.UnitDamage = function() return 10, 20, 0, 0, 0, 0, 1 end
G.UnitRangedDamage = function() return 0, 0, 0, 0, 0, 1 end
G.UnitResistance = function() return 0, 0, 0, 0 end
G.GetCritChance = function() return 5 end
G.GetDodgeChance = function() return 5 end
G.GetParryChance = function() return 5 end
G.GetBlockChance = function() return 5 end
G.GetSpellCritChance = function() return 5 end
G.GetRangedCritChance = function() return 5 end
G.GetManaRegen = function() return 0, 0 end
G.GetSpellBonusDamage = function() return 0 end
G.GetSpellBonusHealing = function() return 0 end
G.GetHitModifier = function() return 0 end
G.GetSpellHitModifier = function() return 0 end
G.GetCombatRatingBonus = function() return 0 end
G.GetShieldBlock = function() return 0 end
G.UnitDefense = function() return 300, 0 end
-- (the weapon skills: main hand base / modifier, off hand base / modifier; ranged base / modifier.
-- Blizzard's paperdoll compares them, so a nil stub broke its OnShow and every hook after it)
G.UnitAttackBothHands = function() return 300, 0, 300, 0 end
G.BNGetNumFriends = function() return 0, 0, 0, 0 end -- (no Battle.net friends: FriendsList_Update does arithmetic on these)
G.BNGetNumFriendInvites = function() return 0 end
G.GetSummonFriendCooldown = function() return 0, 0 end
G.Kiosk = G.Kiosk or { IsEnabled = function() return false end }
G.UnitRangedAttack = function() return 300, 0 end
G.GetLifetimeHonorableKills = nil
G.GetPVPSessionStats = function() return 0, 0 end
G.GetPVPYesterdayStats = function() return 0, 0, 0 end
G.GetPVPThisWeekStats = function() return 0, 0 end
G.GetPVPLastWeekStats = function() return 0, 0, 0, 0 end
G.GetHonorCurrency = nil
G.GetRaidTargetIndex = function() return nil end
-- spellbook: mock.state.spellbook = { spellID, ... } (scenarios fill it)
G.GetSpellBookItemName = function(i) local id = state.spellbook and state.spellbook[i]; if id then return "Spell" .. id, "Rank 1" end end
G.GetSpellBookItemInfo = function(i) local id = state.spellbook and state.spellbook[i]; if id then return "SPELL", id end end
G.GetSpellBookItemTexture = function(i) if state.spellbook and state.spellbook[i] then return 136243 end end
G.IsPassiveSpell = function() return false end
G.GetTotemInfo = function(slot) return false, "", 0, 0, "" end
if G.C_NamePlate then G.C_NamePlate.GetNamePlates = function() return {} end end
G.IsFrameWidget = function(f)
  local d = mock.D(f)
  return d and mock.methodsOf[d.type] and mock.methodsOf[d.type].SetScript and mock.methodsOf[d.type].CreateTexture and true or false
end
if G.C_Widget then G.C_Widget.IsFrameWidget = G.IsFrameWidget end
G.HasPetSpells = function() return nil end
G.UnitIsTapDenied = function() return false end
G.UnitPlayerControlled = function() return false end
G.UnitThreatSituation = function() return nil end
G.UnitDetailedThreatSituation = function() return nil end
G.GetUnitSpeed = function() return 0, 7, 7, 4.7 end
G.UnitOnTaxi = function() return false end
G.IsResting = function() return false end
G.GetRestState = function() return 1, "Normal", 1 end
G.IsFlying = function() return false end
G.IsMounted = function() return false end
G.IsStealthed = function() return false end
G.IsSwimming = function() return false end
G.IsFalling = function() return false end
G.IsIndoors = function() return false end
G.IsOutdoors = function() return true end
G.HasFullControl = function() return true end
G.GetCursorInfo = function() return nil end
G.CursorHasItem = function() return false end
G.SpellIsTargeting = function() return false end
G.GetNumFactions = function() return 0 end
G.GetWatchedFactionInfo = function() return nil end
G.GetNumQuestWatches = function() return 0 end
G.GetNumPartyMembers = nil
G.CanInspect = function() return false end
G.CheckInteractDistance = function() return false end
G.UnitPosition = function() return 0, 0, 0, 0 end
G.GetPlayerInfoByGUID = function() return nil end
G.GetPlayerMapPosition = nil
G.GetCurrentMapAreaID = nil
G.GetNumSavedInstances = function() return 0 end
G.GetCVarInfo = function(n) local v = G.GetCVar(n); return v, v, false, false, false end
G.GetAuctionItemSubClasses = function() return end
G.GetAuctionItemClasses = function() return end
G.GetBagName = function() return nil end
G.GetInventoryItemID = function() return nil end
G.GetNumCompanions = nil
G.GetLFGListInfo = nil

-- C-side constants Blizzard's Lua reads (not in the dumps)
local quality = { 0.62, 0.62, 0.62, 1, 1, 1, 0.12, 1, 0, 0, 0.44, 0.87, 0.64, 0.21, 0.93, 1, 0.5, 0, 0.9, 0.8, 0.5, 0, 0.8, 1, 0, 0.8, 1 }
G.GetItemQualityColor = function(q)
  q = tonumber(q) or 1
  local i = q * 3 + 1
  local r, g, b = quality[i] or 1, quality[i + 1] or 1, quality[i + 2] or 1
  return r, g, b, string.format("|cff%02x%02x%02x", r * 255, g * 255, b * 255)
end
G.NUM_LE_ITEM_QUALITYS = 9
for i, n in ipairs({ "POOR", "COMMON", "UNCOMMON", "RARE", "EPIC", "LEGENDARY", "ARTIFACT", "HEIRLOOM", "WOW_TOKEN" }) do
  G["LE_ITEM_QUALITY_" .. n] = i - 1
end
do -- any other LE_* constant Blizzard's Lua uses gets a distinct number
  local n = 1000
  local p = io.popen('grep -rhoE "\\bLE_[A-Z0-9_]+\\b" "' .. mock.uisrc .. '/Interface" "' .. mock.uisrc .. '/Interface_Vanilla" | sort -u')
  for name in p:lines() do
    if G[name] == nil then n = n + 1; G[name] = n end
  end
  p:close()
end
if G.C_ScriptedAnimations then G.C_ScriptedAnimations.GetAllScriptedAnimationEffects = function() return {} end end

-- protected functions: Blizzard-only on 1.14. A call from addon code is recorded.
for _, name in ipairs({ "TargetUnit", "CastSpellByName", "CastSpellByID", "CastSpell", "UseAction", "UseContainerItem",
  "UseInventoryItem", "CastShapeshiftForm", "CastPetAction", "TogglePetAutocast", "PetAttack", "AssistUnit", "FocusUnit",
  "ClearFocus", "ClearTarget", "TargetNearestEnemy", "TargetLastTarget", "SpellStopCasting", "SpellTargetUnit",
  "PickupAction", "PlaceAction", "PickupPetAction", "ChangeActionBarPage", "RunMacroText", "RunMacro", "SitStandOrDescendStart",
  "MoveForwardStart", "JumpOrAscendStart", "AttackTarget", "StartAttack", "StopAttack", "TargetNearest", "UseItemByName",
  "CancelShapeshiftForm", "SetRaidTarget", "CopyToClipboard" }) do
  G[name] = function()
    local isAddon, src = mock.fromAddon()
    if isAddon then
      local tb = debug.traceback("", 2)
      local where = tb:match("AddOns/pfUI/([^:]+:%d+)") or "?"
      local key = where .. " " .. name
      mock.taint["call " .. key] = { kind = "protected call", where = "pfUI/" .. where, name = name .. "()" }
    end
  end
end
G.SetRaidTarget = nil  -- not protected on 1.14
for _, full in ipairs(mock.GlobalAPI) do if full == "SetRaidTarget" then G.SetRaidTarget = function() end end end

-- the mock must not invent API: whatever above is not in the client's lists goes again
do
  local real = {}
  for _, n in ipairs(mock.GlobalAPI) do real[n] = true end
  for _, f in ipairs({ "FrameXML.lua" }) do
    local s = io.open(res .. "/" .. f):read("*a")
    for n in s:gmatch('\n%s*"([^"]+)",') do real[n] = true end
  end
  for _, n in ipairs({ "GetAuctionItemClasses", "GetMapInfo", "GetNumFriends", "GetNumIgnores", "GetNumMapLandmarks",
    "GetNumWhoResults", "GetNumWorldStateUI", "GetTimePreferences", "IsBetaBuild", "UnitEffectiveLevel" }) do
    if not real[n] then G[n] = nil end
  end
end
