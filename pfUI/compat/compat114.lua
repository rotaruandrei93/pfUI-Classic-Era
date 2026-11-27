-- pfUI 1.14 compatibility layer
--
-- Loaded before everything else (see pfUI.toc). This fork of pfUI was written
-- for the 1.12 client plus the ClassicAPI DLL, which backports a modern
-- (retail-style) API onto 1.12. A 1.14 / Classic Era client already has most of
-- that natively, so this file only fills the remaining gaps:
--
--   1. Lua 5.0 leftovers              math.mod, gfind, getn, table.wipe ...
--   2. Script handler globals         this / event / arg1..arg9 inside
--                                     SetScript / HookScript handlers
--   3. SetBackdrop on plain frames    needs BackdropTemplate on 1.14
--   4. Legacy 1.12 global functions   GetNumRaidMembers, GetSpellName ...
--   5. The `ClassicAPI` table         strsplit, UnitPosition, unit menu
--   6. C_* namespace backfills        only members the client lacks
--
-- Everything is feature-detected: a member the client already has is never
-- replaced. Run /pfcompat in game to list what is still missing.

if pfUI_Compat114 then return end

local compat = { version = "0.1", filled = {} }

-- Probe frames: the compat files create one frame of every widget type to find its metatable.
-- A visible orphan EditBox grabs the keyboard on 1.14 (WASD / Enter stop working), so probes
-- are hidden at once and never autofocus.
compat.probe = function(t)
  local f = CreateFrame(t)
  if f then
    if t == "EditBox" then
      if f.SetAutoFocus then f:SetAutoFocus(false) end
      if f.ClearFocus then f:ClearFocus() end
    end
    if f.Hide then f:Hide() end
  end
  return f
end
pfUI_Compat114 = compat

local _G = _G
local select, type, pairs, ipairs, pcall = select, type, pairs, ipairs, pcall

local function note(label) compat.filled[#compat.filled + 1] = label end

-- set tbl[key] = fn only when the client has no such member
local function fill(tbl, key, fn, label)
  if tbl[key] == nil and fn ~= nil then
    tbl[key] = fn
    note(label or key)
  end
end

local function namespace(name)
  if type(_G[name]) ~= "table" then
    _G[name] = {}
    note(name .. " (namespace)")
  end
  return _G[name]
end

-- ============================================================================
-- 1. Lua 5.0 leftovers
-- ============================================================================
fill(math, "mod", math.fmod, "math.mod")
fill(_G, "mod", math.fmod)
fill(string, "gfind", string.gmatch, "string.gfind")
fill(table, "getn", function(t) return #t end, "table.getn")
fill(_G, "getn", table.getn)
fill(table, "setn", function() end, "table.setn")
fill(table, "wipe", _G.wipe, "table.wipe")
fill(_G, "gcinfo", function() return collectgarbage("count") end)
-- native on 10.x-based clients. The fallback keeps its contract: an error goes
-- to the error handler instead of unwinding the caller, so one broken pfUI
-- module or skin can't stop the ones after it.
fill(_G, "securecallfunction", function(f, ...)
  local function done(ok, ...)
    if not ok then geterrorhandler()((...)) return end
    return ...
  end
  return done(pcall(f, ...))
end)

-- ============================================================================
-- 2. Script handler globals
-- ============================================================================
-- 1.12 handlers are bare `function() ... end` that read the globals `this`,
-- `event` and `arg1`..`arg9`. 1.14 passes (self, ...) instead and sets none of
-- them. The widget SetScript / HookScript methods are wrapped so a handler is
-- called with the globals set, and the previous values are restored afterwards
-- (the 1.12 engine also nested them, e.g. Show() firing OnShow mid-handler).
-- A handler written as function(self, ...) keeps working unchanged.
--
-- A wrapper called with no `self` (pfUI does GetScript("OnEvent")() in a few
-- places) leaves the globals alone, as a manual call did on 1.12.
--
-- To switch this off (e.g. if it causes taint complaints), set
-- pfUI_Compat114_NoScriptShim = true in a file loaded before this one.
compat.fullAuraUpdate = { isFullUpdate = true }
if not _G.pfUI_Compat114_NoScriptShim then
  local wrapped = setmetatable({}, { __mode = "k" })  -- wrapper -> original

  -- Handlers run protected so this/event/arg1 are restored even when one fails (a nested
  -- handler's error used to leave them pointing at its frame). The error is passed on with the
  -- stack of the failing handler attached; a plain pcall + rethrow would only show this file.
  local function tracer(e)
    local stack = _G.debugstack and _G.debugstack(2) or (debug and debug.traceback and debug.traceback("", 2)) or ""
    return tostring(e) .. "\n" .. stack
  end
  -- Every handler of pfUI's runs through here, many times a frame in a fight: nothing is made per
  -- call. A handler's values go into a table kept for its depth (handlers run inside handlers: a
  -- Show() runs OnShow), and xpcall runs a function made once per handler, which reads them there.
  local depth, pool = 0, {}
  local function fill(a, ...)
    local n = select("#", ...)
    a.n = n
    a[1], a[2], a[3], a[4], a[5], a[6], a[7], a[8], a[9], a[10], a[11], a[12] = ...
    if n > 12 then
      -- (the combat log has about 24: in one assignment, not one select per value)
      a[13], a[14], a[15], a[16], a[17], a[18], a[19], a[20], a[21], a[22], a[23], a[24] = select(13, ...)
      for i = 25, n do a[i] = (select(i, ...)) end
    end
  end
  local function runner(fn)
    return function()
      local a = pool[depth]
      return fn(unpack(a, 1, a.n))
    end
  end
  local function invoke(run, ...)
    depth = depth + 1
    local a = pool[depth]
    if not a then a = {}; pool[depth] = a end
    fill(a, ...)
    local ok, r1, r2 = xpcall(run, tracer)
    -- (the values are let go: a frame or a table kept here would stay in memory)
    for i = 1, a.n do a[i] = nil end
    depth = depth - 1
    return ok, r1, r2
  end

  -- arg10..arg24 for events with that many values (1.12 handlers read the combat log so); the
  -- global names are made once
  local function setExtraArgs(...)
    arg10, arg11, arg12, arg13, arg14, arg15, arg16, arg17, arg18, arg19, arg20, arg21, arg22, arg23, arg24 =
      select(10, ...)
    return true
  end
  local function clearExtraArgs()
    arg10, arg11, arg12, arg13, arg14, arg15, arg16, arg17, arg18, arg19, arg20, arg21, arg22, arg23, arg24 = nil
  end

  local function wrapEvent(fn)
    local run = runner(fn)
    local function w(self, ev, ...)
      if self == nil then return fn(self, ev, ...) end
      -- GROUP_ROSTER_UPDATE stands in for the 1.12 party/raid events (events114.lua)
      -- events that stand in for 1.12 / ClassicAPI ones (events114.lua): the handler is called
      -- with the name the frame registered
      local alias = compat.eventAlias
      local set = alias and compat.legacyEvents and compat.legacyEvents[self]
      if set and not alias[ev] then
        local hit, stands
        for legacy in pairs(set) do
          local unit = compat.eventAliasUnit and compat.eventAliasUnit[legacy]
          local kind = compat.eventAliasKind and compat.eventAliasKind[legacy]
          if alias[legacy] == ev then stands = true end
          if alias[legacy] == ev and (not unit or (...) == unit) and (not kind or select(2, ...) == kind) then
            hit = true
            if legacy == "UNIT_AURA_DELTA" then
              -- ClassicAPI passes a change list as second argument; 1.14.2 has none: "everything changed"
              w(self, legacy, (...), compat.fullAuraUpdate)
            else
              w(self, legacy, ...)
            end
          end
        end
        -- the frame only asked for the legacy names: it has no handler for the real one
        -- (also when the real event was for another unit than the legacy name stands for)
        if hit or stands then
          local real = compat.realRoster and compat.realRoster[self]
          if not (type(real) == "table" and real[ev]) then return end
        end
      end
      -- (the combat log's fields as arguments, as ClassicAPI gives them; events114.lua)
      -- (passed straight on: a table of the fields for every line and handler was garbage)
      if ev == "COMBAT_LOG_EVENT_UNFILTERED" and select("#", ...) == 0 and _G.CombatLogGetCurrentEventInfo
        and CombatLogGetCurrentEventInfo() ~= nil then
        return w(self, ev, CombatLogGetCurrentEventInfo())
      end
      local s0, s1 = this, event
      local a1, a2, a3, a4, a5, a6, a7, a8, a9 = arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9
      this, event = self, ev
      arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9 = ...
      -- events with more values (the combat log): arg10 and on too, as the 1.12 client set them
      local extra = select("#", ...) > 9 and setExtraArgs(...)
      local ok, r1, r2 = invoke(run, self, ev, ...)
      if extra then clearExtraArgs() end
      this, event = s0, s1
      arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9 = a1, a2, a3, a4, a5, a6, a7, a8, a9
      if not ok then error(r1, 0) end
      return r1, r2
    end
    wrapped[w] = fn
    return w
  end

  -- OnUpdate is the hot path: only arg1 (elapsed) is ever read there
  local function wrapUpdate(fn)
    local function w(self, elapsed, ...)
      if self == nil then return fn(self, elapsed, ...) end
      local s0, s1 = this, arg1
      this, arg1 = self, elapsed
      local ok, r1, r2 = pcall(fn, self, elapsed, ...)
      this, arg1 = s0, s1
      if not ok then error(r1, 0) end
      return r1, r2
    end
    wrapped[w] = fn
    return w
  end

  local function wrapGeneric(fn)
    local run = runner(fn)
    local function w(self, ...)
      if self == nil then return fn(...) end
      local s0 = this
      local a1, a2, a3, a4, a5, a6, a7, a8, a9 = arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9
      this = self
      arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9 = ...
      local ok, r1, r2 = invoke(run, self, ...)
      this = s0
      arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9 = a1, a2, a3, a4, a5, a6, a7, a8, a9
      if not ok then error(r1, 0) end
      return r1, r2
    end
    wrapped[w] = fn
    return w
  end

  local function wrap(name, fn)
    if type(fn) ~= "function" or wrapped[fn] then return fn end
    if name == "OnEvent" then return wrapEvent(fn) end
    if name == "OnUpdate" then return wrapUpdate(fn) end
    return wrapGeneric(fn)
  end

  -- The script shim used to replace SetScript/HookScript on the shared frame
  -- metatables. That put addon code into Blizzard's own SetScript calls and caused
  -- "forbidden object from code tainted by an AddOn". It is now per frame: only
  -- frames pfUI creates (through its environment's CreateFrame) and the unprotected
  -- Blizzard frames that already exist get the wrapper methods.
  local patched = {}
  local function patch(obj)
    local mt = obj and getmetatable(obj)
    local idx = mt and mt.__index
    if type(idx) ~= "table" or patched[idx] then return idx end
    patched[idx] = true
    return idx
  end

  -- 1.12: SetTexture(r, g, b, a) painted a texture one colour. 1.14 reads a number as a texture file
  -- (none: the game's missing-texture green) and has SetColorTexture for that. A texture given to
  -- this takes both: three or four numbers are a colour, one number or a path a texture. (Only
  -- textures of frames pfUI made, through ShimFrame: Blizzard's own are never changed.)
  function compat.ColorTextures(tex)
    if type(tex) == "table" and tex.SetColorTexture and not rawget(tex, "pfColorTexture") then
      tex.pfColorTexture = true
      local oTex = tex.SetTexture
      tex.SetTexture = function(t, a, b, c, d, ...)
        if type(a) == "number" and type(b) == "number" and type(c) == "number" then
          return t:SetColorTexture(a, b, c, d or 1)
        end
        return oTex(t, a, b, c, d, ...)
      end
    end
    return tex
  end

  local shimmed = setmetatable({}, { __mode = "k" })
  local shim
  shim = function(f)
    if shimmed[f] then return f end
    shimmed[f] = true
    local oSet, oHook, oAG = f.SetScript, f.HookScript, f.CreateAnimationGroup
    -- 1.12: a frame with key scripts still let key bindings (WASD, Enter) through. Since 8.2 a
    -- keyboard frame with OnKeyDown/OnKeyUp swallows every key unless propagation is on.
    local function propagate(self, name)
      if (name == "OnKeyDown" or name == "OnKeyUp") and self.SetPropagateKeyboardInput then
        pcall(self.SetPropagateKeyboardInput, self, true)
      end
    end
    if oSet then
      f.SetScript = function(self, name, fn, ...) propagate(self, name); return oSet(self, name, wrap(name, fn), ...) end
    end
    if oHook then
      f.HookScript = function(self, name, fn, ...) propagate(self, name); return oHook(self, name, wrap(name, fn), ...) end
    end
    if compat.onShim then compat.onShim(f) end
    -- 1.12: SetTexture(r, g, b, a) painted a texture one colour (see compat.ColorTextures): the
    -- textures this frame makes, and the button textures it hands back, take that form too
    local oCT = f.CreateTexture
    if oCT then
      f.CreateTexture = function(self, ...) return compat.ColorTextures(oCT(self, ...)) end
    end
    for _, getter in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture",
      "GetCheckedTexture", "GetDisabledTexture", "GetDisabledCheckedTexture", "GetStatusBarTexture",
      "GetThumbTexture" }) do
      local oGet = f[getter]
      if oGet then
        f[getter] = function(self, ...) return compat.ColorTextures(oGet(self, ...)) end
      end
    end
    if oAG then
      f.CreateAnimationGroup = function(self, ...)
        local g = oAG(self, ...)
        if g then
          shim(g)
          local oCA = g.CreateAnimation
          if oCA then
            g.CreateAnimation = function(gs, ...)
              local a = oCA(gs, ...)
              if a then shim(a) end
              return a
            end
          end
        end
        return g
      end
    end
    return f
  end
  compat.ShimFrame = shim

  -- pfScript(name, fn): the handler with this/event/arg1..9 set while it runs. pfUI passes every
  -- handler through it at the call site (tools/wrapscripts.py), so Blizzard frames are never patched.
  compat.WrapScript = function(name, fn) return wrap(name, fn) end

  -- pfUI.env.CreateFrame
  compat.CreateFrame = function(...)
    -- the retail dropdown widget is built by compat/menu114.lua
    local t, name, parent, template = ...
    if t == "DropdownButton" and compat.BuildDropdown then return compat.BuildDropdown(name, parent) end
    local f = CreateFrame(...)
    if f then
      pcall(shim, f)
      -- frames a template creates (parentKey children, scroll children) are made by the engine,
      -- not through this function; shim them too
      if template then
        local function walk(frame, depth)
          if depth > 6 or not frame.GetChildren then return end
          for _, child in ipairs({ frame:GetChildren() }) do
            local prot = child.IsProtected and child:IsProtected()
            if not prot then pcall(shim, child) end
            if child.SetDataProvider and compat.AdaptScrollBox then compat.AdaptScrollBox(child) end
            walk(child, depth + 1)
          end
        end
        pcall(walk, f, 1)
      end
      -- 1.14 edit boxes grab the keyboard as soon as they are shown; pfUI always turned that off by hand
      if (...) == "EditBox" and f.SetAutoFocus then pcall(f.SetAutoFocus, f, false) end
      -- 1.14's InputBoxTemplate draws its border with three textures; pfUI gives these boxes its own backdrop
      if template == "InputBoxTemplate" then
        for _, key in ipairs({ "Left", "Middle", "Right" }) do
          local tex = f[key] or (name and _G[name .. key])
          if type(tex) == "table" and tex.SetAlpha then pcall(tex.SetAlpha, tex, 0) end
        end
      end
    end
    return f
  end

  -- Blizzard frames are left alone: writing SetScript/HookScript/RegisterEvent onto them made
  -- Blizzard's own calls run addon code (taint). pfUI wraps its handlers with pfScript instead.
  compat.ScanFrames = function() end

  local types = {
    "Frame", "Button", "CheckButton", "StatusBar", "Slider", "EditBox",
    "ScrollFrame", "SimpleHTML", "MessageFrame", "ScrollingMessageFrame",
    "Cooldown", "Model", "PlayerModel", "DressUpModel", "TabardModel",
    "ColorSelect", "GameTooltip",
  }
  local backdropTargets = {}
  for _, t in ipairs(types) do
    local ok, f = pcall(compat.probe, t)
    if ok and f then backdropTargets[#backdropTargets + 1] = patch(f) end
  end
  do
    local ok, ag = pcall(UIParent.CreateAnimationGroup, UIParent)
    if ok and ag then
      patch(ag)
      local ok2, anim = pcall(ag.CreateAnimation, ag)
      if ok2 and anim then patch(anim) end
    end
  end
  compat.backdropTargets = backdropTargets
  note("script shim (this/event/arg1..9)")
end

-- ============================================================================
-- 3. SetBackdrop on plain frames
-- ============================================================================
-- Since 9.0 only frames created with the BackdropTemplate (or mixed in with
-- BackdropTemplateMixin) have SetBackdrop & co. pfUI calls them on frames from
-- a bare CreateFrame, and on Blizzard frames. Add the methods to every frame
-- type; the first call mixes the template in, exactly as the XML template does.
do
  local names = {
    "SetBackdrop", "GetBackdrop", "SetBackdropColor", "GetBackdropColor",
    "SetBackdropBorderColor", "GetBackdropBorderColor", "ClearBackdrop",
    "HasBackdropInfo", "ApplyBackdrop", "SetBorderBlendMode", "GetEdgeSize",
    "SetupTextureCoordinates", "SetupPieceVisuals", "OnBackdropLoaded",
    "OnBackdropSizeChanged",
  }

  local function lazy(self)
    if self.__pfBackdrop then return end
    Mixin(self, BackdropTemplateMixin)
    self.__pfBackdrop = true
    self:HookScript("OnSizeChanged", self.OnBackdropSizeChanged)
  end

  local function install(idx)
    if type(idx) ~= "table" or idx.SetBackdrop then return end
    for _, name in ipairs(names) do
      if idx[name] == nil then
        idx[name] = function(self, ...)
          lazy(self)
          -- call the mixin function directly: no way to recurse into this wrapper
          return BackdropTemplateMixin[name](self, ...)
        end
      end
    end
    note("SetBackdrop family")
  end

  if BackdropTemplateMixin then
    local targets = compat.backdropTargets
    if not targets then   -- script shim disabled: collect the metatables here
      targets = {}
      for _, t in ipairs({ "Frame", "Button", "CheckButton", "StatusBar", "Slider",
        "EditBox", "ScrollFrame", "SimpleHTML", "MessageFrame", "ScrollingMessageFrame",
        "Cooldown", "Model", "PlayerModel", "DressUpModel", "TabardModel", "ColorSelect",
        "GameTooltip" }) do
        local ok, f = pcall(compat.probe, t)
        local mt = ok and f and getmetatable(f)
        if mt then targets[#targets + 1] = mt.__index end
      end
    end
    -- not the 3D model types (Model, PlayerModel, DressUpModel, TabardModel): pfUI never gives a
    -- model a backdrop, and other code that finds SetBackdrop on one calls it. The Turtle / Ravencraft
    -- shop's cards, 3D models, then got the template's border textures, and the game crashed when it
    -- opened (since this was added).
    local models = {}
    for _, t in ipairs({ "Model", "PlayerModel", "DressUpModel", "TabardModel", "CinematicModel" }) do
      local ok, f = pcall(compat.probe, t)
      local mt = ok and f and getmetatable(f)
      if mt and mt.__index then models[mt.__index] = true end
    end
    for _, idx in ipairs(targets) do
      if not models[idx] then install(idx) end
    end
  end
end

-- ============================================================================
-- 4. Legacy 1.12 global functions
-- ============================================================================
fill(_G, "GetNumRaidMembers", function()
  return (IsInRaid and IsInRaid()) and GetNumGroupMembers() or 0
end)
fill(_G, "GetNumPartyMembers", function()
  if IsInRaid and IsInRaid() then return 0 end
  return (IsInGroup and IsInGroup()) and (GetNumGroupMembers() - 1) or 0
end)
fill(_G, "UnitIsPartyLeader", function(unit) return UnitIsGroupLeader(unit) end)
fill(_G, "IsRaidLeader", function()
  return IsInRaid() and UnitIsGroupLeader("player") or false
end)
fill(_G, "IsRaidOfficer", function()
  return IsInRaid() and UnitIsGroupAssistant("player") or false
end)
fill(_G, "UnitClassBase", function(unit) return (select(2, UnitClass(unit))) end)
fill(_G, "UnitManaMax", function(unit) return UnitPowerMax(unit, 0) end)
fill(_G, "TakeScreenshot", _G.Screenshot)
fill(_G, "IsPlayerGuid", function(v) return v == "player" or v == UnitGUID("player") end)
fill(_G, "UnitHasIncomingResurrection", function() return false end)
fill(_G, "UnitInLineOfSight", function() return nil end)
fill(_G, "UnitSubName", function() return nil end)
fill(_G, "UnitIsFeignDeath", function(unit)
  local fd = GetSpellInfo(5384)
  for i = 1, 40 do
    local name = UnitBuff(unit, i)
    if not name then return false end
    if name == fd then return true end
  end
  return false
end)

fill(_G, "GetDifficultyColor", function(level)
  if GetQuestDifficultyColor then return GetQuestDifficultyColor(level) end
  local diff = level - UnitLevel("player")
  if diff >= 5 then return { r = 1, g = 0.1, b = 0.1 }
  elseif diff >= 3 then return { r = 1, g = 0.5, b = 0.25 }
  elseif diff >= -2 then return { r = 1, g = 1, b = 0 }
  elseif diff >= -GetQuestGreenRange() then return { r = 0.25, g = 0.75, b = 0.25 }
  end
  return { r = 0.5, g = 0.5, b = 0.5 }
end)

-- spellbook slot -> name, rank (1.12 form)
fill(_G, "GetSpellName", function(slot, bookType)
  if GetSpellBookItemName then return GetSpellBookItemName(slot, bookType) end
  if C_SpellBook and C_SpellBook.GetSpellBookItemName then
    return C_SpellBook.GetSpellBookItemName(slot, bookType == "pet" and 1 or 0)
  end
end)

-- CastSpell(slot, bookType): cast by the name the slot resolves to
fill(_G, "CastSpell", function(slot, bookType)
  local name, rank = GetSpellName(slot, bookType)
  if name then CastSpellByName(rank and rank ~= "" and (name .. "(" .. rank .. ")") or name) end
end)

fill(_G, "CooldownFrame_SetTimer", function(cd, start, duration, enable)
  if CooldownFrame_Set then return CooldownFrame_Set(cd, start, duration, enable) end
  if start and start > 0 and duration and duration > 0 and (enable == nil or enable ~= 0) then
    cd:SetCooldown(start, duration)
  else
    cd:Hide()
  end
end)

-- bag functions: 1.14.4+ keeps them in C_Container only
if type(_G.C_Container) == "table" then
  local C = _G.C_Container
  fill(_G, "GetContainerNumSlots", C.GetContainerNumSlots)
  fill(_G, "GetContainerItemLink", C.GetContainerItemLink)
  fill(_G, "GetContainerNumFreeSlots", C.GetContainerNumFreeSlots)
  fill(_G, "PickupContainerItem", C.PickupContainerItem)
  fill(_G, "UseContainerItem", C.UseContainerItem)
  fill(_G, "GetContainerItemCooldown", C.GetContainerItemCooldown)
  fill(_G, "GetContainerItemInfo", function(bag, slot)
    local i = C.GetContainerItemInfo(bag, slot)
    if not i then return nil end
    return i.iconFileID, i.stackCount, i.isLocked, i.quality, i.isReadable,
      i.hasLoot, i.hyperlink, i.isFiltered, i.hasNoValue, i.itemID, i.isBound
  end, "GetContainerItemInfo (legacy tuple)")
end

-- ============================================================================
-- 5. The ClassicAPI table
-- ============================================================================
-- pfUI reads two fields and calls one global from the DLL.
_G.ClassicAPI = _G.ClassicAPI or {}
fill(ClassicAPI, "strsplit", _G.strsplit, "ClassicAPI.strsplit")
fill(ClassicAPI, "UnitPosition", _G.UnitPosition or function() return nil end, "ClassicAPI.UnitPosition")

-- ClassicAPI_ToggleUnitMenu(unit): open the standard right-click unit menu
fill(_G, "ClassicAPI_ToggleUnitMenu", function(unit)
  if not unit or not UnitExists(unit) then return end
  local which
  if UnitIsUnit(unit, "player") then which = "SELF"
  elseif UnitIsUnit(unit, "pet") then which = "PET"
  elseif UnitInRaid and UnitInRaid(unit) then which = "RAID_PLAYER"
  elseif UnitInParty(unit) then which = "PARTY"
  elseif UnitIsPlayer(unit) then which = "PLAYER"
  else which = "TARGET" end

  -- 11.x-based clients: context menus
  if UnitPopup_OpenMenu then
    UnitPopup_OpenMenu(which, { unit = unit, name = UnitName(unit) })
    return
  end

  -- 9.x/10.x-based clients: dropdown frames
  local frame = (unit == "player" and PlayerFrameDropDown)
    or (unit == "pet" and PetFrameDropDown)
    or ((unit == "target" or unit == "focus") and TargetFrameDropDown)
  if frame then
    ToggleDropDownMenu(1, nil, frame, "cursor")
  elseif FriendsDropDown and UnitPopup_ShowMenu then
    local name = UnitName(unit)
    FriendsDropDown.name = name
    FriendsDropDown.unit = unit
    FriendsDropDown.displayMode = "MENU"
    FriendsDropDown.initialize = function()
      UnitPopup_ShowMenu(UIDROPDOWNMENU_OPEN_MENU, which, unit, name)
    end
    ToggleDropDownMenu(1, nil, FriendsDropDown, "cursor")
  end
end)

-- ============================================================================
-- 6. C_* namespace backfills
-- ============================================================================
-- ---- C_UnitAuras ------------------------------------------------------------
-- pfUI reads auras by "slot": GetAuraSlots(unit, filter, max, token, buf) fills
-- buf and returns (token, n); UnitAuraBySlot(unit, slot) returns the positional
-- UnitAura tuple.
do
  local CUA = namespace("C_UnitAuras")

  if CUA.GetAuraSlots and CUA.GetAuraDataBySlot then
    -- modern client: adapt to the fill-a-table form and the positional read
    local native = CUA.GetAuraSlots
    local function collect(buf, n, token, ...)
      local count = select("#", ...)
      for i = 1, count do buf[i] = (select(i, ...)) end
      for i = count + 1, #buf do buf[i] = nil end
      return token, count
    end
    CUA.GetAuraSlots = function(unit, filter, max, token, buf)
      if buf then return collect(buf, 0, native(unit, filter, max, token)) end
      return native(unit, filter, max, token)
    end
    note("C_UnitAuras.GetAuraSlots (buffer form)")

    fill(CUA, "UnitAuraBySlot", function(unit, slot)
      local a = CUA.GetAuraDataBySlot(unit, slot)
      if not a then return nil end
      return a.name, a.icon, a.applications, a.dispelName, a.duration, a.expirationTime,
        a.sourceUnit, a.isStealable, a.nameplateShowPersonal, a.spellId
    end, "C_UnitAuras.UnitAuraBySlot")
  else
    -- client without slot enumeration: emulate slots with UnitAura indexes. A
    -- slot id is the aura index, +1000 when it belongs to the harmful list.
    local function parse(filter)
      filter = filter or "HELPFUL"
      return string.find(filter, "HARMFUL", 1, true) and "HARMFUL" or "HELPFUL",
        string.find(filter, "PLAYER", 1, true) and "|PLAYER" or ""
    end
    CUA.GetAuraSlots = function(unit, filter, max, token, buf)
      local kind, extra = parse(filter)
      local off = (kind == "HARMFUL") and 1000 or 0
      local n = 0
      buf = buf or {}
      for i = 1, (max or 40) do
        if not UnitAura(unit, i, kind .. extra) then break end
        n = n + 1
        buf[n] = i + off
      end
      for i = n + 1, #buf do buf[i] = nil end
      return nil, n
    end
    CUA.UnitAuraBySlot = function(unit, slot)
      if not slot then return nil end
      local kind = slot >= 1000 and "HARMFUL" or "HELPFUL"
      local index = slot >= 1000 and (slot - 1000) or slot
      local name, icon, count, dtype, duration, expiration, source, stealable, _, spellId = UnitAura(unit, index, kind)
      if not name then return nil end
      return name, icon, count, dtype, duration, expiration, source, stealable, nil, spellId
    end
    note("C_UnitAuras slot emulation")
  end

  local function toData(index, filter, unit)
    local name, icon, count, dtype, duration, expiration, source, stealable, _, spellId = UnitAura(unit, index, filter)
    if not name then return nil end
    return {
      name = name, icon = icon, applications = count or 0, dispelName = dtype,
      duration = duration or 0, expirationTime = expiration or 0, sourceUnit = source,
      isStealable = stealable, spellId = spellId, auraInstanceID = index,
      isFromPlayerOrPlayerPet = source == "player" or source == "pet",
      sourceGUID = source and UnitGUID(source) or nil,
    }
  end
  fill(CUA, "GetAuraDataByIndex", function(unit, index, filter)
    return toData(index, filter or "HELPFUL", unit)
  end, "C_UnitAuras.GetAuraDataByIndex")
  fill(CUA, "GetAuraDataBySpellName", function(unit, spellName, filter)
    for i = 1, 40 do
      local d = toData(i, filter or "HELPFUL", unit)
      if not d then return nil end
      if d.name == spellName then return d end
    end
  end, "C_UnitAuras.GetAuraDataBySpellName")
end

-- ---- C_Spell ----------------------------------------------------------------
do
  local CS = namespace("C_Spell")
  local function id(spell) return type(spell) == "number" and spell or select(7, GetSpellInfo(spell)) end

  fill(CS, "GetSpellName", function(spell) return (GetSpellInfo(spell)) end)
  fill(CS, "GetSpellSubtext", function(spell)
    return GetSpellSubtext and GetSpellSubtext(spell) or select(2, GetSpellInfo(spell))
  end)
  fill(CS, "GetSpellTexture", function(spell) return (select(3, GetSpellInfo(spell))) end)
  fill(CS, "GetSpellInfo", function(spell)
    local name, rank, icon, castTime, minRange, maxRange, spellID = GetSpellInfo(spell)
    if not name then return nil end
    return { name = name, iconID = icon, castTime = castTime, minRange = minRange,
      maxRange = maxRange, spellID = spellID }
  end)
  fill(CS, "GetSpellCooldown", function(spell)
    local s, d, e = GetSpellCooldown(spell)
    if not s then return nil end
    return { startTime = s, duration = d, isEnabled = e ~= 0, modRate = 1 }
  end)
  fill(CS, "IsSpellInRange", function(spell, unit) return IsSpellInRange(GetSpellInfo(spell), unit) end)
  fill(CS, "IsSpellUsable", function(spell) return IsUsableSpell(spell) end)
  fill(CS, "IsSpellPassive", function(spell) return IsPassiveSpell(spell) end)
  fill(CS, "CancelSpellByID", function(spellID)
    local name = GetSpellInfo(spellID)
    if name then CancelSpellByName(name) end
  end)
  fill(CS, "GetSpellPowerCost", function(spell)
    local cost = GetSpellPowerCost and GetSpellPowerCost(spell)
    return cost or {}
  end)
  fill(CS, "GetSchoolString", function(school) return _G.GetSchoolString and GetSchoolString(school) or "" end)

  -- positional cast tuples (retail's UnitCastingInfo shape)
  fill(CS, "UnitCastingInfo", _G.UnitCastingInfo or function() return nil end)
  fill(CS, "UnitChannelInfo", _G.UnitChannelInfo or function() return nil end)
  fill(CS, "CastingInfo", _G.CastingInfo or function() return UnitCastingInfo("player") end)

  -- the on-next-swing abilities of Classic, by name (every rank shares it): Heroic Strike,
  -- Cleave, Maul, Raptor Strike
  local nextSwing
  fill(CS, "IsNextMeleeSpell", function(spell)
    if not nextSwing then
      nextSwing = {}
      for _, id in ipairs({ 78, 845, 6807, 2973 }) do
        local name = GetSpellInfo(id)
        if name then nextSwing[name] = true end
      end
    end
    local name = type(spell) == "string" and spell or (spell and GetSpellInfo(spell))
    return name and nextSwing[name] or false
  end)
  -- (no GetSpellEffectInfo stub: a nil-returning one hid the totem bar; totems.lua reads the
  -- spellbook the 1.14 way instead)
  fill(CS, "GetSpellReagents", function() return nil end)
end

-- ---- C_Container ------------------------------------------------------------
if type(_G.C_Container) == "table" then
  local C = _G.C_Container
  fill(C, "GetContainerItemCharges", function() return nil end)
  fill(C, "GetContainerItemEquipmentSetInfo", function() return false end)
  fill(C, "IsContainerItemOpenable", function() return false end)
  fill(C, "MoveItem", function(sb, ss, db, ds)
    ClearCursor()
    C.PickupContainerItem(sb, ss)
    C.PickupContainerItem(db, ds)
  end)
  fill(C, "SwapItems", function(sb, ss, db, ds) return C.MoveItem(sb, ss, db, ds) end)
  -- (no SortBags stub: 1.14 has no native sorter, bags.lua sorts with libs/libbagsort.lua then)
end

-- ---- C_Item -----------------------------------------------------------------
do
  local CI = namespace("C_Item")
  fill(CI, "GetItemSellPriceByID", function(itemID) return (select(11, GetItemInfo(itemID))) end)
  fill(CI, "GetItemSetID", function() return nil end)
end

-- ---- C_MerchantFrame (junk selling) -------------------------------------------
do
  local CM = namespace("C_MerchantFrame")
  local function junk()
    local list = {}
    for bag = 0, 4 do
      for slot = 1, (C_Container and C_Container.GetContainerNumSlots(bag) or GetContainerNumSlots(bag)) do
        local info = C_Container and C_Container.GetContainerItemInfo(bag, slot)
        if info and info.quality == 0 and not info.hasNoValue then
          list[#list + 1] = { bag, slot }
        end
      end
    end
    return list
  end
  fill(CM, "GetNumJunkItems", function() return #junk() end)
  fill(CM, "SellAllJunkItems", function()
    local list, i = junk(), 0
    local frame = CreateFrame("Frame")
    frame:SetScript("OnUpdate", function(self)   -- one sale per frame, like the DLL
      i = i + 1
      local e = list[i]
      if not e or not MerchantFrame:IsShown() then self:SetScript("OnUpdate", nil) return end
      C_Container.UseContainerItem(e[1], e[2])
    end)
  end)
end

-- ---- features with no 1.14 equivalent: inert stubs ---------------------------
-- These keep the modules that use them from erroring; the features themselves
-- (loot history list, swing range, class cache, map overlays) stay empty.
do
  local LH = namespace("C_LootHistory")
  fill(LH, "GetNumItems", function() return 0 end)
  fill(LH, "GetItem", function() return nil end)
  fill(LH, "GetPlayerInfo", function() return nil end)
  fill(LH, "Clear", function() end)

  -- C_PlayerCache.GetPlayerInfoByName (ClassicAPI's name -> class cache) is built in
  -- compat/playercache114.lua from chat senders and the group / guild rosters.

  local ST = namespace("C_SwingTimer")
  fill(ST, "EnableRangeCheck", function() end)
  fill(ST, "IsTargetWithinSwingRange", function() return nil end)

  -- (no C_Map.GetMapOverlays / GetUnexploredMapTextures stubs: map reveal is off on 1.14,
  -- which only reports explored overlays)

  local PD = namespace("C_PaperDollInfo")
  do
    local names = { "HeadSlot", "NeckSlot", "ShoulderSlot", "ShirtSlot", "ChestSlot", "WaistSlot", "LegsSlot",
      "FeetSlot", "WristSlot", "HandsSlot", "Finger0Slot", "Finger1Slot", "Trinket0Slot", "Trinket1Slot",
      "BackSlot", "MainHandSlot", "SecondaryHandSlot", "RangedSlot", "TabardSlot" }
    -- returns slot id, empty-slot texture, checkRelic, slot name (e.g. "HeadSlot")
    fill(PD, "GetInventorySlotInfoForInvSlot", function(slot)
      local name = names[slot]
      if not name then return nil end
      local ok, id, texture, relic = pcall(GetInventorySlotInfo, name)
      if not ok then return nil end
      return id, texture, relic, name
    end)
  end

  local SB = namespace("C_SpellBook")
  fill(SB, "GetPlayerSpellsByAura", function() return {} end)
end

-- ---- C_Macro / C_QuestLog / C_Reputation --------------------------------------
do
  local CM = namespace("C_Macro")
  fill(CM, "CreateMacro", function(name, icon, body, perChar) return CreateMacro(name, icon, body, perChar) end)
  fill(CM, "EditMacro", function(index, name, icon, body) return EditMacro(index, name, icon, body) end)

  local CQ = namespace("C_QuestLog")
  fill(CQ, "GetQuestIDForLogIndex", function(index)
    local title, _, _, isHeader, _, _, _, questID = GetQuestLogTitle(index)
    -- nil ends pfUI's "while true" scan, so only a missing entry may return it
    -- (1.14 reports questID 0, not nil, past the end of the log)
    if not title then return nil end
    if isHeader then return 0 end
    return questID or 0
  end)
  fill(CQ, "GetQuestDetails", function() return nil end)

  local CR = namespace("C_Reputation")
  fill(CR, "GetFactionDataByIndex", function(index)
    local name, description, standingID, barMin, barMax, barValue, atWar, canToggleAtWar,
      isHeader, isCollapsed, hasRep, isWatched, isChild, factionID = GetFactionInfo(index)
    if not name then return nil end
    return { name = name, description = description, reputationStandingID = standingID,
      currentReputationThreshold = barMin, nextReputationThreshold = barMax,
      currentStanding = barValue, atWarWith = atWar, canToggleAtWar = canToggleAtWar,
      isHeader = isHeader, isCollapsed = isCollapsed, isHeaderWithRep = hasRep,
      isWatched = isWatched, isChild = isChild, factionID = factionID }
  end)
end

-- ---- C_EncodingUtil (profile sharing) -----------------------------------------
-- Base64 is the only piece pfUI's share module needs from it.
do
  local CE = namespace("C_EncodingUtil")
  local b = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
  fill(CE, "EncodeBase64", function(data)
    return ((data:gsub(".", function(x)
      local r, byte = "", x:byte()
      for i = 8, 1, -1 do r = r .. (byte % 2 ^ i - byte % 2 ^ (i - 1) > 0 and "1" or "0") end
      return r
    end) .. "0000"):gsub("%d%d%d?%d?%d?%d?", function(x)
      if #x < 6 then return "" end
      local c = 0
      for i = 1, 6 do c = c + (x:sub(i, i) == "1" and 2 ^ (6 - i) or 0) end
      return b:sub(c + 1, c + 1)
    end) .. ({ "", "==", "=" })[#data % 3 + 1])
  end)
  fill(CE, "DecodeBase64", function(data)
    data = string.gsub(data, "[^" .. b .. "=]", "")
    return (data:gsub(".", function(x)
      if x == "=" then return "" end
      local r, f = "", (b:find(x, 1, true) - 1)
      for i = 6, 1, -1 do r = r .. (f % 2 ^ i - f % 2 ^ (i - 1) > 0 and "1" or "0") end
      return r
    end):gsub("%d%d%d?%d?%d?%d?%d?%d?", function(x)
      if #x ~= 8 then return "" end
      local c = 0
      for i = 1, 8 do c = c + (x:sub(i, i) == "1" and 2 ^ (8 - i) or 0) end
      return string.char(c)
    end))
  end)
end

-- ============================================================================
-- Diagnostics
-- ============================================================================
SLASH_PFCOMPAT1 = "/pfcompat"
SlashCmdList["PFCOMPAT"] = function(msg)
  local out = DEFAULT_CHAT_FRAME
  if msg and string.find(msg, "focus") then
    local lines = { compat.FocusInfo(), compat.releasedFocus and ("released at login: " .. compat.releasedFocus) or "(nothing released at login)", "history:" }
    for _, l in ipairs(compat.focusLog or {}) do lines[#lines + 1] = "  " .. l end
    compat.ShowLog(table.concat(lines, "\n"))
    return
  end
  if msg and string.find(msg, "inspect") then compat.ShowInspectTrace() return end
  if msg and string.find(msg, "mod") then compat.ShowModules() return end
  if msg and string.find(msg, "log") then compat.ShowLog() return end
  if msg and string.find(msg, "err") then
    local list = compat.errors or {}
    out:AddMessage("|cff33ffccpfUI 1.14 compat|r first " .. math.min(#list, 12) .. " of " .. #list .. " distinct errors:")
    for i = 1, math.min(#list, 12) do out:AddMessage("|cffff5555" .. i .. ".|r " .. list[i]) end
    return
  end
  out:AddMessage("|cff33ffccpfUI 1.14 compat|r v" .. compat.version)
  local _, build, _, toc = GetBuildInfo()
  out:AddMessage("  client build " .. tostring(build) .. ", interface " .. tostring(toc))
  out:AddMessage("  backfilled (" .. #compat.filled .. "): " .. table.concat(compat.filled, ", "))
  if pfUI_Compat114_Required then
    local missing = {}
    for _, name in ipairs(pfUI_Compat114_Required) do
      local ok, cur = true, _G
      for part in string.gmatch(name, "[^.]+") do
        if type(cur) ~= "table" then ok = false break end
        cur = cur[part]
        if cur == nil then ok = false break end
      end
      if not ok then missing[#missing + 1] = name end
    end
    if #missing == 0 then
      out:AddMessage("  |cff00ff00all APIs pfUI calls are present|r")
    else
      out:AddMessage("  |cffff5555still missing (" .. #missing .. "):|r " .. table.concat(missing, ", "))
    end
  end
end
