-- Cursive (Pepopo, Heallios; KameleonUK's version) on the 1.14 client: its own files, each run in
-- pfUI_Cursive_env (see setfenv at their top), which puts these before the global table:
--
--  * GUIDs as units: Cursive asks the game about a mob by its GUID (UnitHealth(guid), GetRaidTargetIndex(guid),
--    C_UnitAuras by GUID, ...), as SuperWoW / ClassicAPI let it on 1.12. 1.14 names units only: target,
--    mouseover, focus, the nameplates, the group and its targets. A GUID is answered through the unit that
--    shows that mob now (ResolveGUID; built once a frame); a mob no unit shows is not there for the game.
--  * C_UnitAuras / C_Spell (ClassicAPI's) from 1.14's UnitAura / GetSpellTexture / IsSpellInRange.
--  * Nampower's events (SPELL_GO_SELF, SPELL_START_SELF, SPELL_MISS_SELF, SPELL_CHANNEL_START, ...) and
--    SuperWoW's GUID events, made from 1.14's spell cast events and the combat log (pfui.lua). Classic's
--    combat log gives no spell IDs: the ID is filled in from Cursive's spell tables by name.
--  * Casting and targeting by GUID are left to secure buttons (pfui.lua): an addon cannot cast or target
--    by itself on 1.14.
local function addonOn(name)
  if IsAddOnLoaded(name) then return true end
  local state = GetAddOnEnableState and GetAddOnEnableState(UnitName("player"), name)
  return type(state) == "number" and state > 0
end
pfUI_Cursive_off = not pfUI_Compat114 or addonOn("Cursive") or nil
if pfUI_Cursive_off then return end

local compat = pfUI_Compat114
local shim = {}
pfUI_Cursive_shim = shim
pfUI_Cursive_env = setmetatable({}, {
  __index = function(_, k)
    local v = shim[k]
    if v ~= nil then return v end
    return _G[k]
  end,
  __newindex = function(_, k, v) _G[k] = v end,
})
shim.pfScript = compat.WrapScript
-- (a frame named like an addon table, the "Cursive" frame of core.lua, would replace the table's global
-- on 1.14: such a frame gets no name; Cursive only reaches it as Cursive.core)
shim.CreateFrame = function(kind, name, ...)
  local old = name and rawget(_G, name)
  if type(old) == "table" and type(old.GetObjectType) ~= "function" then name = nil end
  return compat.CreateFrame(kind, name, ...)
end

-- [[ GUIDs as units ]]
-- A mob no unit shows any more (its nameplate went off the screen, the target changed) keeps what was
-- last seen of it for FORGET seconds, as SuperWoW's GUID units kept a mob the client still knew: its
-- timers and bar stay while the camera turns away. UnitIsVisible says whether a unit shows it now.
local FORGET = 60
local function IsGUID(s) return type(s) == "string" and string.find(s, "-", 1, true) ~= nil end

local map, marks, mapTime = {}, {}, -1
local seen = {} -- [guid] = what was last read of a tracked mob
local function Tracked(guid)
  return Cursive and ((Cursive.core and Cursive.core.guids[guid]) or (Cursive.curses and Cursive.curses.guids[guid]))
end
local function Snapshot(guid, unit, now)
  local c = seen[guid] or {}
  seen[guid] = c
  c.time = now
  c.name = UnitName(unit)
  c.hp, c.hpmax = UnitHealth(unit), UnitHealthMax(unit)
  c.dead = UnitIsDead(unit)
  c.player = UnitIsPlayer(unit)
  c.combat = UnitAffectingCombat(unit)
  c.classif = UnitClassification(unit)
  c.level = UnitLevel(unit)
  c.class, c.classFile = UnitClass(unit)
  c.ctype = UnitCreatureType(unit)
  c.reaction = UnitReaction(unit, "player")
  c.enemy = UnitIsEnemy("player", unit)
  c.attack = UnitCanAttack("player", unit)
  c.denied = UnitIsTapDenied and UnitIsTapDenied(unit)
  c.icon = GetRaidTargetIndex(unit) or false
end
local function Add(unit, now)
  local guid = UnitGUID(unit)
  if not guid or map[guid] then return end
  map[guid] = unit
  local icon = GetRaidTargetIndex(unit)
  if icon and not marks[icon] then marks[icon] = guid end
  if Tracked(guid) then Snapshot(guid, unit, now) end
end
local function Rebuild(now)
  for k in pairs(map) do map[k] = nil end
  for k in pairs(marks) do marks[k] = nil end
  -- (nameplates first: a mob's nameplate is the unit a secure button can click)
  if C_NamePlate and C_NamePlate.GetNamePlates then
    for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
      if plate.namePlateUnitToken then Add(plate.namePlateUnitToken, now) end
    end
  end
  Add("target", now) Add("mouseover", now) Add("focus", now) Add("player", now) Add("pet", now)
  Add("targettarget", now) Add("pettarget", now)
  if IsInRaid() then
    for n = 1, GetNumGroupMembers() do Add("raid" .. n, now) Add("raid" .. n .. "target", now) end
  else
    for n = 1, GetNumSubgroupMembers() do Add("party" .. n, now) Add("party" .. n .. "target", now) end
  end
  for guid, c in pairs(seen) do
    if now - c.time > FORGET then seen[guid] = nil end
  end
  -- (a mark on a mob seen earlier: the mark stays with it until a unit shows the mark elsewhere)
  for guid, c in pairs(seen) do
    if c.icon and not marks[c.icon] and not c.dead then marks[c.icon] = guid end
  end
end
-- (rebuilt at most 10 times a second: in a raid it asks ~90 units, and every combat log line asked
-- it again; a new target or nameplate rebuilds it at once, pfui.lua)
local function Fresh()
  local now = GetTime()
  if now - mapTime >= .1 then mapTime = now Rebuild(now) end
end
function pfUI_Cursive_Dirty() mapTime = -1 end
-- the unit that shows a mob now, or nil
function pfUI_Cursive_ResolveGUID(guid)
  Fresh()
  return map[guid]
end
-- what was last seen of a mob no unit shows now, or nil
local function Seen(guid)
  Fresh()
  local c = seen[guid]
  if c and not c.dead then return c end
end
pfUI_Cursive_Seen = Seen
-- a mob in a combat log line (pfui.lua): it is still fighting
function pfUI_Cursive_Active(guid)
  local c = seen[guid]
  if c then c.active = GetTime() end
end
-- a mob that died is gone for good
function pfUI_Cursive_Forget(guid) seen[guid] = nil end

-- a unit token, a GUID or SuperWoW's markN as (unit, guid): unit nil when no unit shows that mob
local function U(u)
  if type(u) ~= "string" then return u end
  local _, _, mark = string.find(u, "^mark(%d)$")
  if mark then
    Fresh()
    local guid = marks[tonumber(mark)]
    return guid and map[guid], guid
  end
  if IsGUID(u) then
    Fresh()
    return map[u], u
  end
  return u
end
pfUI_Cursive_Unit = U

-- name = function(unit, ...) with what to answer for a mob seen earlier (from its snapshot)
-- (the game's function is looked up at the call: other addons may hook it after Cursive loaded)
local function Unit1(name, fromSeen)
  if not _G[name] then return end
  shim[name] = function(u, ...)
    local unit, guid = U(u)
    if unit then return _G[name](unit, ...) end
    local c = guid and Seen(guid)
    if c and fromSeen then return fromSeen(c, ...) end
  end
end
Unit1("UnitExists", function() return true end)
Unit1("UnitIsDead", function(c) return c.dead end)
Unit1("UnitIsDeadOrGhost", function(c) return c.dead end)
Unit1("UnitHealth", function(c) return c.hp end)
Unit1("UnitHealthMax", function(c) return c.hpmax end)
-- (SuperWoW answered 0 for a GUID the client no longer knew; Cursive's bars set their range from it)
for _, name in ipairs({ "UnitHealth", "UnitHealthMax" }) do
  local get = shim[name]
  if get then shim[name] = function(u, ...) return get(u, ...) or 0 end end
end
Unit1("UnitName", function(c) return c.name end)
Unit1("UnitIsPlayer", function(c) return c.player end)
-- (a mob no unit shows is taken as still fighting while the combat log shows it busy: 6 seconds after
-- its last line it counts as out of combat, as it would to SuperWoW, and its bar goes)
Unit1("UnitAffectingCombat", function(c)
  return c.combat and GetTime() - math.max(c.time, c.active or 0) < 6 or false
end)
Unit1("UnitClassification", function(c) return c.classif end)
Unit1("UnitLevel", function(c) return c.level end)
Unit1("UnitClass", function(c) return c.class, c.classFile end)
Unit1("UnitCreatureType", function(c) return c.ctype end)
Unit1("GetRaidTargetIndex", function(c) return c.icon or nil end)
Unit1("UnitIsVisible", nil)
Unit1("UnitPowerType", nil)
Unit1("CheckInteractDistance", nil)

-- the player's view of a seen mob, for the two-unit questions Cursive asks (player, mob) or (mob, player)
local function Unit2(name, fromSeen)
  if not _G[name] then return end
  shim[name] = function(a, b, ...)
    local ua, ga = U(a)
    local ub, gb = U(b)
    if ua and ub then return _G[name](ua, ub, ...) end
    local other = ua and ga == nil and ua or ub and gb == nil and ub
    local c = Seen(ga or gb)
    if c and fromSeen and (other == "player" or (other and UnitIsUnit(other, "player"))) then return fromSeen(c) end
  end
end
Unit2("UnitReaction", function(c) return c.reaction end)
Unit2("UnitIsEnemy", function(c) return c.enemy end)
Unit2("UnitCanAttack", function(c) return c.attack end)
Unit2("UnitIsFriend", function(c) return not c.enemy end)
shim.UnitIsUnit = function(a, b)
  local ua, ga = U(a)
  local ub, gb = U(b)
  if ua and ub then return UnitIsUnit(ua, ub) end
  ga = ga or (ua and UnitGUID(ua))
  gb = gb or (ub and UnitGUID(ub))
  return ga ~= nil and ga == gb
end
shim.UnitGUID = function(u)
  local unit, guid = U(u)
  if guid then return (unit or Seen(guid)) and guid or nil end
  return UnitGUID(u)
end
-- SuperWoW's unit tokens (markN) and 1.14's
local TOKENS = { player = 1, pet = 1, target = 1, focus = 1, mouseover = 1, none = 1, vehicle = 1 }
shim.IsUnitToken = function(s)
  if type(s) ~= "string" then return false end
  local base = string.gsub(s, "target$", "")
  while base ~= s and string.find(base, "target$") do s = base base = string.gsub(s, "target$", "") end
  if base == "" then return true end
  if TOKENS[base] or string.find(base, "^party%d$") or string.find(base, "^partypet%d$")
    or string.find(base, "^raid%d+$") or string.find(base, "^raidpet%d+$") or string.find(base, "^nameplate%d+$")
    or string.find(base, "^mark%d$") then
    return true
  end
  return false
end
-- distance: 1.14 tells it for the group only. A mob in reach of the 28 yd check, or with its nameplate on
-- the screen, is near; a mob seen earlier is not
shim.UnitDistanceSquared = function(u)
  local unit, guid = U(u)
  if not unit then
    if guid and Seen(guid) then return 10000, true end
    return nil, false
  end
  local d, checked = UnitDistanceSquared(unit)
  if checked then return d, checked end
  if CheckInteractDistance(unit, 4) then return 28 * 28, true end
  if string.find(unit, "^nameplate") then return 40 * 40, true end
  return 10000, true
end
-- 1.12's tap API: 1.14 has UnitIsTapDenied (tapped by someone else)
shim.UnitIsTapped = function(u)
  local unit, guid = U(u)
  if not unit then local c = guid and Seen(guid) return c and c.denied or nil end
  if UnitIsTapped then return UnitIsTapped(unit) end
  return UnitIsTapDenied and UnitIsTapDenied(unit) or nil
end
shim.UnitIsTappedByPlayer = function(u)
  local unit, guid = U(u)
  if not unit then local c = guid and Seen(guid) return c and not c.denied or nil end
  if UnitIsTappedByPlayer then return UnitIsTappedByPlayer(unit) end
  return not (UnitIsTapDenied and UnitIsTapDenied(unit))
end
-- 1.12: GetComboPoints() on the target; 1.14: GetComboPoints(unit, target)
shim.GetComboPoints = function(a, b) return GetComboPoints(a or "player", b or "target") or 0 end

-- 1.12 GUIDs (0xF130 <npc id: 6 hex> <spawn>) in Cursive's lists of special mobs: on 1.14 a mob's GUID
-- is Creature-0-<server>-<instance>-<zone>-<npc id>-<spawn>, so the lists are matched by npc id
local npcSets = setmetatable({}, { __mode = "k" })
function pfUI_Cursive_InGUIDList(list, guid)
  if not list or not guid then return false end
  if list[guid] then return true end
  local set = npcSets[list]
  if not set then
    set = {}
    for g in pairs(list) do
      local id = tonumber(string.sub(g, 7, 12), 16)
      if id then set[id] = true end
    end
    npcSets[list] = set
  end
  local _, _, id = string.find(guid, "^%a+%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
  return id and set[tonumber(id)] or false
end

-- an addon cannot target or attack by itself on 1.14: the mob is marked as Cursive's pick instead
-- (its bar lights up; the bar's secure button targets it on a click, pfui.lua)
local function Pick(u)
  local unit, guid = U(u)
  guid = guid or (unit and UnitGUID(unit))
  if guid and pfUI_Cursive_Pick then pfUI_Cursive_Pick(guid) end
end
shim.TargetUnit = Pick
shim.AttackTarget = function() end

-- [[ ClassicAPI's C_UnitAuras / C_Spell ]]
local function AuraInfo(unit, i, filter)
  local name, icon, count, dispelType, duration, expires, source, _, _, spellId = UnitAura(unit, i, filter)
  if not name then return end
  return { name = name, icon = icon, applications = count or 0, dispelName = dispelType, duration = duration or 0,
    expirationTime = expires or 0, sourceUnit = source, spellId = spellId, isHarmful = filter == "HARMFUL" }
end
shim.C_UnitAuras = {
  GetUnitAuraBySpellID = function(u, spellID, filter)
    u = U(u)
    if not u then return nil end
    filter = filter or "HARMFUL"
    local harm = string.find(filter, "HARMFUL") and "HARMFUL" or "HELPFUL"
    local mine = string.find(filter, "|PLAYER", 1, true) and not string.find(filter, "!PLAYER", 1, true)
    local notMine = string.find(filter, "!PLAYER", 1, true)
    for i = 1, 40 do
      local a = AuraInfo(u, i, harm)
      if not a then break end
      local own = a.sourceUnit == "player" or a.sourceUnit == "pet"
      if a.spellId == spellID and (not mine or own) and (not notMine or not own) then return a end
    end
  end,
  -- every aura, buffs and debuffs (Cursive counts the slots to tell a full aura list)
  GetUnitAuras = function(u)
    u = U(u)
    local list = {}
    if not u then return list end
    for _, f in ipairs({ "HELPFUL", "HARMFUL" }) do
      for i = 1, 40 do
        local a = AuraInfo(u, i, f)
        if not a then break end
        table.insert(list, a)
      end
    end
    return list
  end,
}
shim.C_Spell = setmetatable({
  GetSpellTexture = function(id) return GetSpellTexture(id) end,
  IsSpellInRange = function(spell, u)
    u = U(u)
    if not u then return nil end
    if type(spell) == "number" then spell = GetSpellInfo(spell) end
    local r = IsSpellInRange(spell, u)
    if r == nil then return nil end
    return r == 1
  end,
  -- (an addon cannot cast on 1.14: Cursive's curse / multicurse commands report that they did nothing)
  CastAtUnit = function(_, u) Pick(u) return false end,
}, { __index = C_Spell })

-- [[ 1.12's frame functions the menu library (Dewdrop) calls ]]
shim.GetFullScreenFrame = function() return UIParent end

-- [[ its addon details ]]
-- Cursive's files are pfUI's here: the Ace libraries read the addon's title, notes and version from
-- the files' addon (the minimap button's tooltip said "pfUI"); Cursive's own are given for it
local META = { Title = "Cursive", Author = "Pepopo & Heallios", Version = "3.3.0",
  Notes = "Uses GUIDs to show units in combat and track curses" }
shim.GetAddOnMetadata = function(addon, field)
  if addon == "pfUI" or addon == "Cursive" then return META[field] end
  return GetAddOnMetadata(addon, field)
end

-- [[ Nampower and its settings ]]
shim.GetNampowerVersion = function() return 2, 99, 0 end
shim.GetCVar = function(name)
  if type(name) == "string" and string.find(name, "^NP_") then return "1" end
  return GetCVar(name)
end
shim.SetCVar = function(name, ...)
  if type(name) == "string" and string.find(name, "^NP_") then return end
  return SetCVar(name, ...)
end

-- [[ the combat log's spell IDs ]]
-- Classic's combat log gives 0 for a spell's ID; Cursive keys its records by ID. The ID is taken from the
-- record of that spell on that mob, else from its spell tables by name (the highest rank)
local byName
local function IDsByName()
  if byName then return byName end
  byName = {}
  local c = Cursive and Cursive.curses
  for _, t in ipairs({ c and c.trackedCurseIds or {} }) do
    for id, data in pairs(t) do
      local name = GetSpellInfo(id)
      if name and (not byName[name] or (data.rank or 0) > (byName[name].rank or 0)) then
        byName[name] = { id = id, rank = data.rank or 0 }
      end
    end
  end
  for _, group in pairs(c and c.sharedDebuffs or {}) do
    for id, data in pairs(group) do
      local name = GetSpellInfo(id)
      if name and not byName[name] then byName[name] = { id = id, rank = data.rank or 0 } end
    end
  end
  return byName
end
function pfUI_Cursive_ResetSpellIDs() byName = nil end
function pfUI_Cursive_SpellID(name, destGUID)
  if not name then return 0 end
  local c = Cursive and Cursive.curses
  local guidCurses = c and destGUID and c.guids[destGUID]
  if guidCurses then
    for _, data in pairs(guidCurses) do
      local id = data.appliedSpellID or data.spellID
      if id and GetSpellInfo(id) == name then return id end
    end
  end
  local e = IDsByName()[name]
  return e and e.id or 0
end
shim.CombatLogGetCurrentEventInfo = function()
  local a = { CombatLogGetCurrentEventInfo() }
  local n = select("#", CombatLogGetCurrentEventInfo())
  if a[12] == 0 and a[13] then a[12] = pfUI_Cursive_SpellID(a[13], a[8]) end
  return unpack(a, 1, n)
end
