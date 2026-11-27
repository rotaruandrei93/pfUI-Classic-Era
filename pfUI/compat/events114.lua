-- pfUI 1.14 compat, part 2: event layer and modern-API helpers
--
-- Loaded right after compat114.lua. 1.14.2 has no EventUtil, and its
-- EventRegistry has no RegisterFrameEventAndCallback, so pfUI gets its own
-- implementation. Also here: TableIsEmpty, Enum.NumericRuleFormatRounding,
-- C_StringUtil.CreateNumericRuleFormatter, and the legacy group events.

local compat = _G.pfUI_Compat114
if not compat or compat.events114 then return end
compat.events114 = true

local _G = _G
local type, pairs, ipairs, pcall, select, unpack = type, pairs, ipairs, pcall, select, unpack
local tinsert, tremove = table.insert, table.remove
local function note(label) compat.filled[#compat.filled + 1] = label end

-- ============================================================================
-- Small globals
-- ============================================================================
if not _G.TableIsEmpty then
  _G.TableIsEmpty = function(t) return t == nil or next(t) == nil end
  note("TableIsEmpty")
end

if _G.Enum == nil then _G.Enum = {} end  -- never re-assign a Blizzard global: that taints it
if not Enum.NumericRuleFormatRounding then
  Enum.NumericRuleFormatRounding = { Down = 0, Nearest = 1, Up = 2 }
  note("Enum.NumericRuleFormatRounding")
end

-- ============================================================================
-- Legacy group events
-- ============================================================================
-- PARTY_MEMBERS_CHANGED / RAID_ROSTER_UPDATE do not exist on 1.14; the client
-- sends GROUP_ROSTER_UPDATE. Frames that registered a legacy name get their
-- handler called once per legacy name, with `event` set to that name, so
-- `if event == "RAID_ROSTER_UPDATE"` branches keep working.
local ALIAS = {
  PARTY_MEMBERS_CHANGED = "GROUP_ROSTER_UPDATE",
  RAID_ROSTER_UPDATE = "GROUP_ROSTER_UPDATE",
  -- ClassicAPI unit events
  UNIT_AURA_DELTA = "UNIT_AURA",
  UNIT_DYNAMIC_FLAGS = "UNIT_FLAGS",
  -- 1.12 / ClassicAPI events 1.14 reports through other ones (Blizzard's own 1.14.2 frames
  -- listen to these: BuffFrame UNIT_AURA, ComboFrame UNIT_POWER_FREQUENT, ReputationFrame
  -- UPDATE_FACTION, Minimap ZONE_CHANGED)
  PLAYER_AURAS_CHANGED = "UNIT_AURA",
  BUFF_UPDATE_DURATION_SELF = "UNIT_AURA",
  DEBUFF_UPDATE_DURATION_SELF = "UNIT_AURA",
  PLAYER_COMBO_POINTS = "UNIT_POWER_FREQUENT",
  UNIT_COMBO_POINTS = "UNIT_POWER_FREQUENT",
  FACTION_STANDING_CHANGED = "UPDATE_FACTION",
  MINIMAP_ZONE_CHANGED = "ZONE_CHANGED",
  PLAYER_PET_CHANGED = "UNIT_PET",
  -- Nampower's auto attack events: 1.14's own
  START_AUTOATTACK = "PLAYER_ENTER_COMBAT",
  STOP_AUTOATTACK = "PLAYER_LEAVE_COMBAT",
}
-- legacy names that stand for one unit of the real event (its first argument)
local ALIAS_UNIT = {
  PLAYER_AURAS_CHANGED = "player", BUFF_UPDATE_DURATION_SELF = "player", DEBUFF_UPDATE_DURATION_SELF = "player",
  PLAYER_COMBO_POINTS = "player", UNIT_COMBO_POINTS = "player", PLAYER_PET_CHANGED = "player",
}
compat.eventAliasUnit = ALIAS_UNIT
-- legacy names that stand for one kind of the real event (its second argument): a combo point event
-- is UNIT_POWER_FREQUENT for the player's combo points, not every energy tick
local ALIAS_KIND = { PLAYER_COMBO_POINTS = "COMBO_POINTS", UNIT_COMBO_POINTS = "COMBO_POINTS" }
compat.eventAliasKind = ALIAS_KIND
local ALIAS_TARGET = {}
for _, real in pairs(ALIAS) do ALIAS_TARGET[real] = true end
compat.eventAlias = ALIAS
compat.legacyEvents = setmetatable({}, { __mode = "k" })   -- frame -> { legacyName = true }
compat.realRoster = setmetatable({}, { __mode = "k" })     -- frames that registered GROUP_ROSTER_UPDATE itself
compat.rejectedEvents = {}                                  -- unknown events we swallowed

-- Per-frame, not on the shared metatables: Blizzard's own RegisterEvent calls must not
-- run through addon code (taint). compat114's shim() calls compat.onShim for every
-- frame pfUI creates or hooks.
do
  local function evShim(f)
    local oReg, oUnreg, oRegUnit = f.RegisterEvent, f.UnregisterEvent, f.RegisterUnitEvent
    if oReg then
      f.RegisterEvent = function(self, ev, ...)
        local real = ALIAS[ev]
        if real then
          local set = compat.legacyEvents[self]
          if not set then set = {}; compat.legacyEvents[self] = set end
          set[ev] = true
          ev = real
        elseif ALIAS_TARGET[ev] then
          local real = compat.realRoster[self]
          if type(real) ~= "table" then real = {}; compat.realRoster[self] = real end
          real[ev] = true
        end
        local ok = pcall(oReg, self, ev, ...)
        if not ok then compat.rejectedEvents[ev] = true end
      end
    end
    if oUnreg then
      f.UnregisterEvent = function(self, ev, ...)
        local real = ALIAS[ev]
        if real then
          local set = compat.legacyEvents[self]
          if set then set[ev] = nil end
          -- drop the real event too, unless another legacy name or the frame itself still needs it
          local needed = type(compat.realRoster[self]) == "table" and compat.realRoster[self][real]
          if set and not needed then
            for legacy in pairs(set) do
              if ALIAS[legacy] == real then needed = true end
            end
          end
          if not needed then pcall(oUnreg, self, real, ...) end
          return
        end
        if ALIAS_TARGET[ev] and type(compat.realRoster[self]) == "table" then compat.realRoster[self][ev] = nil end
        pcall(oUnreg, self, ev, ...)
      end
    end
    if oRegUnit then
      f.RegisterUnitEvent = function(self, ev, ...)
        local real = ALIAS[ev]
        if real then
          local set = compat.legacyEvents[self]
          if not set then set = {}; compat.legacyEvents[self] = set end
          set[ev] = true
          ev = real
        elseif ALIAS_TARGET[ev] then
          local reg = compat.realRoster[self]
          if type(reg) ~= "table" then reg = {}; compat.realRoster[self] = reg end
          reg[ev] = true
        end
        local ok = pcall(oRegUnit, self, ev, ...)
        if not ok then compat.rejectedEvents[ev] = true end
      end
    end
  end
  compat.onShim = evShim
  compat.evShim = evShim
  -- frames shimmed before this file loaded
  if compat.ScanFrames then compat.ScanFrames(true) end
  note("safe RegisterEvent + legacy group events (per frame)")
end

-- ============================================================================
-- Event dispatcher shared by EventUtil and pfUI.events
-- ============================================================================
local Dispatcher = {}
Dispatcher.__index = Dispatcher

-- run fn(owner, ...) through the error handler so one bad listener can't stop the rest
local function safecall(fn, owner, ...)
  local ok, err = pcall(fn, owner, ...)
  if not ok then geterrorhandler()(err) end
end

-- the combat log event: ClassicAPI passes its fields as the event's arguments; the 1.14 client
-- passes none and gives them through CombatLogGetCurrentEventInfo. Listeners get the fields
-- either way (combo points, totems, Innervate call, heal prediction read them as arguments).
local function withCombatLog(ev, ...)
  if ev == "COMBAT_LOG_EVENT_UNFILTERED" and select("#", ...) == 0 and _G.CombatLogGetCurrentEventInfo then
    return _G.CombatLogGetCurrentEventInfo()
  end
  return ...
end
compat.withCombatLog = withCombatLog

function Dispatcher:New()
  local o = setmetatable({ game = {}, custom = {} }, self)
  o.frame = CreateFrame("Frame")
  o.frame:SetScript("OnEvent", function(_, ev, ...) o:FireGame(ev, withCombatLog(ev, ...)) end)
  return o
end

-- copies of the listener lists, one per depth (a listener may fire another event), kept: a new
-- table for every event was garbage many times a frame in a fight
local snaps, snapDepth = {}, 0
function Dispatcher:FireGame(ev, ...)
  local list = self.game[ev]
  if not list then return end
  -- copy: a listener may unregister itself (RegisterOnce) while we iterate
  snapDepth = snapDepth + 1
  local snap = snaps[snapDepth]
  if not snap then snap = {}; snaps[snapDepth] = snap end
  local n = #list
  for i = 1, n do snap[i] = list[i] end
  for i = 1, n do
    local l = snap[i]
    if not l.dead and (not l.unit or (...) == l.unit) and (not l.kind or select(2, ...) == l.kind) then
      if l.once then self:Remove(ev, l) end
      safecall(l.func, l.owner, ...)
    end
  end
  for i = 1, n do snap[i] = nil end
  snapDepth = snapDepth - 1
end

function Dispatcher:AddGame(ev, func, owner, once)
  local real = ALIAS[ev] or ev
  local l = { func = func, owner = owner, once = once }
  -- legacy names are stored under the real event; a legacy listener fires once per
  -- GROUP_ROSTER_UPDATE, which is what a single 1.12 event amounted to
  local list = self.game[real]
  if not list then
    list = {}
    self.game[real] = list
    local ok = pcall(self.frame.RegisterEvent, self.frame, real)
    if not ok then compat.rejectedEvents[real] = true end
  end
  tinsert(list, l)
  l.event = real
  l.unit = ALIAS_UNIT[ev]
  l.kind = ALIAS_KIND[ev]
  return setmetatable({ Unregister = function() self:Remove(real, l) end },
    { __index = function() return function() end end })
end

function Dispatcher:Remove(ev, l)
  l.dead = true
  local list = self.game[ev]
  if not list then return end
  for i = #list, 1, -1 do
    if list[i] == l then tremove(list, i) break end
  end
  if #list == 0 then
    self.game[ev] = nil
    pcall(self.frame.UnregisterEvent, self.frame, ev)
  end
end

-- ============================================================================
-- EventUtil
-- ============================================================================
local util = Dispatcher:New()
compat.util = util

if _G.EventUtil == nil then _G.EventUtil = {} end  -- never re-assign a Blizzard global: that taints it
local EU = _G.EventUtil

local function setfn(name, fn)
  if EU[name] == nil then EU[name] = fn; note("EventUtil." .. name) end
end

setfn("RegisterOnceFrameEventAndCallback", function(ev, func, owner)
  return util:AddGame(ev, func, owner, true)
end)

setfn("RegisterFrameEventAndCallback", function(ev, func, owner)
  return util:AddGame(ev, func, owner, false)
end)

setfn("ContinueOnAddOnLoaded", function(addon, func)
  if IsAddOnLoaded and IsAddOnLoaded(addon) then return func() end
  local handle
  handle = util:AddGame("ADDON_LOADED", function(_, name)
    if name == addon then
      if handle then handle:Unregister() end
      func()
    end
  end)
end)

setfn("ContinueOnPlayerLogin", function(func)
  if IsLoggedIn and IsLoggedIn() then return func() end
  util:AddGame("PLAYER_LOGIN", func, nil, true)
end)

setfn("ContinueAfterAllEvents", function(func, ...)
  local pending, n = {}, select("#", ...)
  if n == 0 then return func() end
  for i = 1, n do pending[(select(i, ...))] = true end
  local left = n
  for ev in pairs(pending) do
    util:AddGame(ev, function()
      if pending[ev] then pending[ev] = nil; left = left - 1; if left == 0 then func() end end
    end, nil, true)
  end
end)

-- ============================================================================
-- pfUI.events: game events + custom callbacks (replaces CreateFromMixins(EventRegistry))
-- ============================================================================
-- Callback signature matches Blizzard's: func(owner, ...eventargs)
function _G.pfUI_CreateEventRegistry()
  local reg = Dispatcher:New()

  function reg:OnLoad() end

  function reg:RegisterFrameEventAndCallback(ev, func, owner)
    self:AddGame(ev, func, owner, false)
  end

  function reg:RegisterFrameEventAndCallbackWithHandle(ev, func, owner)
    return self:AddGame(ev, func, owner, false)
  end

  function reg:UnregisterFrameEventAndCallback(ev, owner)
    local real = ALIAS[ev] or ev
    local list = self.game[real]
    if not list then return end
    for i = #list, 1, -1 do
      if list[i].owner == owner then self:Remove(real, list[i]) end
    end
  end

  function reg:RegisterCallback(name, func, owner)
    local list = self.custom[name]
    if not list then list = {}; self.custom[name] = list end
    tinsert(list, { func = func, owner = owner })
    return owner
  end

  function reg:UnregisterCallback(name, owner)
    local list = self.custom[name]
    if not list then return end
    for i = #list, 1, -1 do
      if list[i].owner == owner then tremove(list, i) end
    end
  end

  function reg:TriggerEvent(name, ...)
    local list = self.custom[name]
    if not list then return end
    snapDepth = snapDepth + 1
    local snap = snaps[snapDepth]
    if not snap then snap = {}; snaps[snapDepth] = snap end
    local n = #list
    for i = 1, n do snap[i] = list[i] end
    for i = 1, n do safecall(snap[i].func, snap[i].owner, ...) end
    for i = 1, n do snap[i] = nil end
    snapDepth = snapDepth - 1
  end

  return reg
end

-- ============================================================================
-- C_StringUtil.CreateNumericRuleFormatter
-- ============================================================================
-- Breakpoints: { threshold, format, step, rounding, components = { {div, mod, step, rounding} } }
-- The breakpoint with the highest threshold <= value is used.
if _G.C_StringUtil == nil then _G.C_StringUtil = {} end  -- never re-assign a Blizzard global: that taints it
if not C_StringUtil.CreateNumericRuleFormatter then
  local R = Enum.NumericRuleFormatRounding
  local floor, ceil, fmod = math.floor, math.ceil, math.fmod

  local function snap(v, step, rounding)
    if not step or step <= 0 then return v end
    local q = v / step
    if rounding == R.Up then q = ceil(q - 1e-9)
    elseif rounding == R.Nearest then q = floor(q + 0.5)
    else q = floor(q + 1e-9) end
    return q * step
  end

  local Fmt = {}
  Fmt.__index = Fmt
  function Fmt:SetBreakpoints(list)
    self.bp = {}
    for _, b in ipairs(list or {}) do tinsert(self.bp, b) end
    table.sort(self.bp, function(a, b) return (a.threshold or 0) < (b.threshold or 0) end)
  end
  function Fmt:AddBreakpoint(b)
    self.bp = self.bp or {}
    tinsert(self.bp, b)
    table.sort(self.bp, function(a, c) return (a.threshold or 0) < (c.threshold or 0) end)
  end
  function Fmt:FormatNumber(value)
    value = tonumber(value) or 0
    local pick
    for _, b in ipairs(self.bp or {}) do
      if value >= (b.threshold or 0) then pick = b end
    end
    pick = pick or (self.bp and self.bp[1])
    if not pick then return tostring(value) end
    local comps = pick.components
    if not comps then comps = { { step = pick.step, rounding = pick.rounding } } end
    local vals = {}
    for i, c in ipairs(comps) do
      local v = value / (c.div or 1)
      if c.mod then v = fmod(v, c.mod) end
      vals[i] = snap(v, c.step, c.rounding)
    end
    local ok, s = pcall(string.format, pick.format or "%s", unpack(vals))
    return ok and s or tostring(value)
  end
  C_StringUtil.CreateNumericRuleFormatter = function() return setmetatable({ bp = {} }, Fmt) end
  note("C_StringUtil.CreateNumericRuleFormatter")
end
