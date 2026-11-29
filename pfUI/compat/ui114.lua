-- pfUI 1.14 compat, part 4: widgets, mixins, map helpers, cooldown numbers.
-- Everything is feature-detected; nothing the client already has is replaced.

local compat = _G.pfUI_Compat114
if not compat or compat.ui114 then return end
compat.ui114 = true

local _G = _G
local type, pairs, pcall, select = type, pairs, pcall, select
local function note(label) compat.filled[#compat.filled + 1] = label end
local function fill(t, key, fn, label)
  if t[key] == nil and fn ~= nil then t[key] = fn; note(label or key) end
end

-- ---------------------------------------------------------------- scheduling
fill(_G, "RunNextFrame", function(fn) C_Timer.After(0, fn) end)

-- ------------------------------------------------------------------ map API
-- 1.12's world map is gone; WorldMapFrame is the modern map with a ScrollContainer.
fill(_G, "GetPlayerMapPosition", function(unit)
  if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return 0, 0 end
  local id = C_Map.GetBestMapForUnit(unit or "player")
  if not id then return 0, 0 end
  local pos = C_Map.GetPlayerMapPosition(id, unit or "player")
  if not pos then return 0, 0 end
  return pos:GetXY()
end)

fill(_G, "SetMapToCurrentZone", function()
  if not (C_Map and C_Map.GetBestMapForUnit and WorldMapFrame and WorldMapFrame.SetMapID) then return end
  local id = C_Map.GetBestMapForUnit("player")
  if id then WorldMapFrame:SetMapID(id) end
end)

-- ------------------------------------------------------------------- mixins
fill(_G, "MenuStyleMixin", {}, "MenuStyleMixin (stub)")
fill(_G, "MenuVariants", {}, "MenuVariants (stub)")

fill(_G, "SmoothStatusBarMixin", {
  SetSmoothedValue = function(self, v) self:SetValue(v) end,
  ResetSmoothedValue = function(self, v) if v then self:SetValue(v) end end,
  SetMinMaxSmoothedValue = function(self, lo, hi) self:SetMinMaxValues(lo, hi) end,
}, "SmoothStatusBarMixin (no smoothing)")

fill(_G, "DirtiableMixin", {
  SetDirtyMethod = function(self, fn) self.__dirtyMethod = fn end,
  IsDirty = function(self) return self.__dirty and true or false end,
  Clean = function(self) self.__dirty = false end,
  MarkDirty = function(self)
    self.__dirty = true
    if self.__dirtyQueued then return end
    self.__dirtyQueued = true
    C_Timer.After(0, function()
      self.__dirtyQueued = false
      if self.__dirty then
        self.__dirty = false
        if self.__dirtyMethod then self.__dirtyMethod(self) end
      end
    end)
  end,
  CleanIfDirty = function(self)
    if self.__dirty then
      self.__dirty = false
      if self.__dirtyMethod then self.__dirtyMethod(self) end
    end
  end,
}, "DirtiableMixin")

-- --------------------------------------------- Button text methods (ClassicAPI)
local function buttonFontString(self)
  local fs = self:GetFontString()
  if not fs then
    fs = self:CreateFontString(nil, "OVERLAY")
    fs:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 12)
    fs:SetPoint("CENTER")
    self:SetFontString(fs)
  end
  return fs
end

for _, t in ipairs({ "Button", "CheckButton" }) do
  local ok, f = pcall(compat.probe, t)
  local idx = ok and f and getmetatable(f) and getmetatable(f).__index
  if type(idx) == "table" then
    fill(idx, "SetTextColor", function(self, ...) buttonFontString(self):SetTextColor(...) end, t .. ".SetTextColor")
    fill(idx, "SetFont", function(self, ...) buttonFontString(self):SetFont(...) end, t .. ".SetFont")
    fill(idx, "SetJustifyH", function(self, ...) buttonFontString(self):SetJustifyH(...) end, t .. ".SetJustifyH")
    fill(idx, "SetJustifyV", function(self, ...) buttonFontString(self):SetJustifyV(...) end, t .. ".SetJustifyV")
    fill(idx, "SetShadowColor", function(self, ...) buttonFontString(self):SetShadowColor(...) end, t .. ".SetShadowColor")
    fill(idx, "SetShadowOffset", function(self, ...) buttonFontString(self):SetShadowOffset(...) end, t .. ".SetShadowOffset")
  end
end

-- ------------------------------------------------ Cooldown countdown numbers
-- ClassicAPI gave Cooldown frames their own countdown text and formatter. Here
-- pfUI's cooldowns (the ones with pfCooldownKind) draw their own text, updated
-- ten times a second from one shared frame.
do
  local ok, f = pcall(compat.probe, "Cooldown")
  local idx = ok and f and getmetatable(f) and getmetatable(f).__index
  if type(idx) == "table" and idx.SetCooldown then
    local native = {
      hide = idx.SetHideCountdownNumbers,
      min = idx.SetMinimumCountdownDuration,
    }

    fill(idx, "GetCountdownFontString", function(self)
      if not self.__cdText then
        local fs = self:CreateFontString(nil, "OVERLAY")
        fs:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 12, "OUTLINE")
        fs:SetPoint("CENTER", self, "CENTER", 0, 0)
        self.__cdText = fs
      end
      return self.__cdText
    end, "Cooldown.GetCountdownFontString")

    fill(idx, "SetCountdownFormatter", function(self, fmt) self.__cdFormatter = fmt end, "Cooldown.SetCountdownFormatter")
    -- the native one takes milliseconds too; keep ours for the text threshold
    local origMin = idx.SetMinimumCountdownDuration
    idx.SetMinimumCountdownDuration = function(self, ms, ...)
      self.__cdMin = (ms or 0) / 1000
      if origMin then return origMin(self, ms, ...) end
    end
    if not origMin then note("Cooldown.SetMinimumCountdownDuration") end

    local active = {}
    local driver = CreateFrame("Frame")
    local acc = 0
    driver:Hide()
    driver:SetScript("OnUpdate", function(_, elapsed)
      acc = acc + (elapsed or 0)
      if acc < 0.1 then return end
      acc = 0
      local now = GetTime()
      local any = false
      for cd in pairs(active) do
        local rem = cd.__cdStart + cd.__cdDur - now
        local fs = cd.__cdText
        if rem <= 0 or not fs then
          if fs then fs:SetText("") end
          active[cd] = nil
        else
          any = true
          local fmt = cd.__cdFormatter
          fs:SetText(fmt and fmt:FormatNumber(rem) or string.format("%d", rem + .5))
        end
      end
      if not any then driver:Hide() end
    end)

    local function showNumbers(cd)
      local cfg, key = cd.pfCooldownConfig, cd.pfCooldownKey
      local mode = cfg and key and cfg[key]
      return mode == "text" or mode == "both"
    end

    hooksecurefunc(idx, "SetCooldown", function(self, start, duration)
      if not self.pfCooldownKind then return end
      -- numbers are ours; keep any native ones off
      if native.hide then native.hide(self, true) end
      local fs = self.__cdText
      if not (start and duration and start > 0 and duration > 0) then
        active[self] = nil
        if fs then fs:SetText("") end
        return
      end
      local minimum = self.__cdMin or 0
      -- no numbers for the global cooldown on spell cooldowns
      local gcd = self.pfCooldownKind == "spell" and duration <= 1.5
      if not showNumbers(self) or duration < minimum or gcd then
        active[self] = nil
        if fs then fs:SetText("") end
        return
      end
      self:GetCountdownFontString()
      self.__cdStart, self.__cdDur = start, duration
      active[self] = true
      driver:Show()
    end)
    note("Cooldown countdown text (pfUI cooldowns)")
  end
end

-- ------------------------------------------------ retail-only widget methods
do
  local function addTo(idx, label)
    if type(idx) ~= "table" then return end
    fill(idx, "GetFrameType", function(self) return self:GetObjectType() end, label .. ".GetFrameType")
    fill(idx, "IsFrameType", function(self, t) return self:IsObjectType(t) end, label .. ".IsFrameType")
    fill(idx, "GetUnscaledWidth", function(self) return self:GetWidth() end, label .. ".GetUnscaledWidth")
    fill(idx, "GetUnscaledHeight", function(self) return self:GetHeight() end, label .. ".GetUnscaledHeight")
    -- SetResizeBounds(minW, minH, maxW, maxH): 1.14.2 has SetMinResize / SetMaxResize instead
    if idx.SetMinResize then
      fill(idx, "SetResizeBounds", function(self, minW, minH, maxW, maxH)
        self:SetMinResize(minW or 0, minH or 0)
        if maxW and self.SetMaxResize then self:SetMaxResize(maxW, maxH or maxW) end
      end, label .. ".SetResizeBounds")
    end
  end
  for _, t in ipairs({ "Frame", "Button", "CheckButton", "StatusBar", "Slider", "EditBox", "ScrollFrame",
    "Cooldown", "GameTooltip", "MessageFrame", "ScrollingMessageFrame", "Model", "PlayerModel" }) do
    local ok, f = pcall(compat.probe, t)
    local mt = ok and f and getmetatable(f)
    if mt then addTo(mt.__index, t) end
    if ok and f and t == "Frame" then
      local okT, tex = pcall(f.CreateTexture, f)
      local mtT = okT and tex and getmetatable(tex)
      if mtT then addTo(mtT.__index, "Texture") end
      local okF, fs = pcall(f.CreateFontString, f)
      local mtF = okF and fs and getmetatable(fs)
      if mtF then addTo(mtF.__index, "FontString") end
    end
    if ok and f and t == "Cooldown" then
      local idx = getmetatable(f).__index
      fill(idx, "Clear", function(self) self:SetCooldown(0, 0) end, "Cooldown.Clear")
    end
  end
end

-- retail dropdown / menu mixins. The real widgets (DropdownButton, ScrollBox,
-- MenuUtil) don't exist on 1.14.2; these empty mixins only let ui-widgets.lua
-- finish loading. The widgets themselves still need compat implementations.
fill(_G, "ButtonStateBehaviorMixin", { OnLoad = function() end, IsOver = function() return false end },
  "ButtonStateBehaviorMixin (stub)")
fill(_G, "DropdownSelectionTextMixin", { OnLoad = function() end }, "DropdownSelectionTextMixin (stub)")

-- ------------------------------------------------------------ error recorder
-- Another addon owns the error handler on some setups, so instead of seterrorhandler
-- this watches the chat frame for pfUI error lines. /pfcompat log opens them in a
-- copyable box (the chat scrolls the first, most useful, errors away).
do
  local log, seen = {}, {}
  compat.errors = log
  -- pfUI's errors, and the game's own (its windows' code can fail because of something pfUI did, and
  -- "no pfUI errors" then hid the one error that mattered; reported for the inspect window)
  local function record(msg)
    if type(msg) ~= "string" then return end
    local game = msg:find("AddOns[/\\]Blizzard_") or msg:find("FrameXML") or msg:find("SharedXML")
    if not msg:find("pfUI", 1, true) and not game then return end
    if not (msg:find("ERROR", 1, true) or msg:find("%.lua:%d+")) then return end
    if game and not msg:find("pfUI", 1, true) then msg = "(game) " .. msg end
    compat.lastGameError = { time = GetTime(), text = msg }
    local text = msg:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    if seen[text] or #log >= 80 then return end
    seen[text] = true
    log[#log + 1] = text
  end
  hooksecurefunc(DEFAULT_CHAT_FRAME, "AddMessage", function(_, msg) record(msg) end)
  local old = geterrorhandler()
  seterrorhandler(function(msg) record("ERROR: " .. tostring(msg)); if old then return old(msg) end end)

  local box
  function compat.ShowLog(text)
    if not box then
      box = CreateFrame("Frame", "pfCompatLog", UIParent, "BackdropTemplate")
      box:SetSize(640, 360); box:SetPoint("CENTER"); box:SetFrameStrata("DIALOG")
      box:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
      box:SetBackdropColor(0, 0, 0, .9); box:SetBackdropBorderColor(.3, 1, .8, 1)
      box:EnableMouse(true)
      local sf = CreateFrame("ScrollFrame", "pfCompatLogScroll", box, "UIPanelScrollFrameTemplate")
      sf:SetPoint("TOPLEFT", 10, -10); sf:SetPoint("BOTTOMRIGHT", -30, 36)
      local eb = CreateFrame("EditBox", nil, sf)
      eb:SetMultiLine(true); eb:SetAutoFocus(false); eb:SetFontObject(ChatFontNormal); eb:SetWidth(590)
      eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
      sf:SetScrollChild(eb); box.edit = eb
      local close = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
      close:SetSize(80, 22); close:SetPoint("BOTTOMRIGHT", -10, 8); close:SetText("Close")
      close:SetScript("OnClick", function() box:Hide() end)
    end
    box.edit:SetText(text or (#log == 0 and "(no pfUI or game errors recorded yet)" or table.concat(log, "\n\n")))
    box:Show()
    box.edit:SetFocus(); box.edit:HighlightText()
  end
end

-- ------------------------------------------------------------ inspect trace
-- The inspect window opens in steps: InspectUnit -> InspectFrame_Show (CanInspect, NotifyInspect) ->
-- the server's INSPECT_READY with the unit's GUID -> ShowUIPanel. Reported in game: for some players it
-- does not open with pfUI loaded, without an error. Each step is noted here (hooks only); when the
-- window has not opened three seconds after InspectUnit, one chat line says so and
-- /pfcompat inspect shows the steps.
do
  local trace, started = {}, nil
  compat.inspectTrace = trace
  local function note(text)
    if #trace >= 60 then table.remove(trace, 1) end
    trace[#trace + 1] = format("%.2f  %s", GetTime(), text)
  end
  local function who(unit)
    if not unit then return "nil" end
    local race = UnitRace(unit)
    return format("%s (%s, %s, %s, guid %s)", tostring(unit), tostring(UnitName(unit)), tostring(race),
      tostring(UnitSex(unit)), tostring(UnitGUID(unit)))
  end
  -- (the window's own show / hide, hooked when Blizzard_InspectUI loads)
  local function HookWindow()
    if not InspectFrame or compat.inspectHooked then return end
    compat.inspectHooked = true
    InspectFrame:HookScript("OnShow", function() note("window shown") end)
    -- (runs after the game's InspectFrame_Show: if it stopped part-way -- an error, or CanInspect
    -- with its error flag said no -- this line is missing or tells which)
    if _G.InspectFrame_Show then
      hooksecurefunc("InspectFrame_Show", function(unit)
        note("InspectFrame_Show ran to its end: CanInspect(" .. tostring(unit) .. ", true) " ..
          tostring(CanInspect(unit, true)) .. ", window unit " .. tostring(InspectFrame.unit))
      end)
    end
    InspectFrame:HookScript("OnHide", function() note("window hidden") end)
  end
  hooksecurefunc("InspectUnit", function(unit)
    HookWindow()
    wipe(trace)
    started = GetTime()
    note("InspectUnit " .. who(unit) .. ", CanInspect " .. tostring(CanInspect(unit, false)) ..
      ", in range " .. tostring(CheckInteractDistance(unit, 1)))
    C_Timer.After(3, function()
      if started and InspectFrame and not InspectFrame:IsShown() then
        note("the window did not open within 3 seconds; window unit " .. tostring(InspectFrame.unit) ..
          ", the server's INSPECT_READY " .. (compat.inspectReadyAt and compat.inspectReadyAt >= (started or 0) and "came" or "did not come"))
        -- (the last game error, if one came meanwhile: an error in Blizzard's inspect code)
        local last = compat.lastGameError
        if last and last.time and last.time >= (started or 0) - .1 then note("game error: " .. tostring(last.text)) end
        DEFAULT_CHAT_FRAME:AddMessage("|cff33ffccpf|rUI: " .. "the inspect window did not open; please send the text of /pfcompat inspect")
      end
      started = nil
    end)
  end)
  hooksecurefunc("NotifyInspect", function(unit) note("NotifyInspect " .. who(unit)) end)
  hooksecurefunc("ClearInspectPlayer", function() note("ClearInspectPlayer (from " .. (tostring(debugstack(3, 1, 0)):match("([^\n]+)") or "?") .. ")") end)
  local f = CreateFrame("Frame")
  f:RegisterEvent("ADDON_LOADED")
  f:RegisterEvent("INSPECT_READY")
  f:RegisterEvent("ADDON_ACTION_BLOCKED")
  f:RegisterEvent("ADDON_ACTION_FORBIDDEN")
  f:SetScript("OnEvent", function(_, event, a, b)
    if event == "ADDON_LOADED" then
      if a == "Blizzard_InspectUI" then HookWindow() end
    elseif event == "INSPECT_READY" then
      compat.inspectReadyAt = GetTime()
      local unit = InspectFrame and InspectFrame.unit
      note(format("INSPECT_READY %s; window unit %s, its guid %s, shown %s", tostring(a), tostring(unit),
        tostring(unit and UnitGUID(unit)), tostring(InspectFrame and InspectFrame:IsShown())))
    elseif started then
      note(event .. " " .. tostring(a) .. " " .. tostring(b))
    end
  end)
  function compat.ShowInspectTrace()
    compat.ShowLog(#trace == 0 and "(no inspect yet: inspect a player first)" or table.concat(trace, "\n"))
  end
end

-- constants / functions the 1.12-era code reads
fill(_G, "NUM_SHAPESHIFT_SLOTS", _G.NUM_STANCE_SLOTS or 10, "NUM_SHAPESHIFT_SLOTS")
fill(_G, "IsSpellOverlayed", function() return false end, "IsSpellOverlayed (stub)")

-- hooksecurefunc callbacks written for 1.12 read the global `this` (the frame the
-- hooked function ran for). On 1.14 that frame is the first argument.
do
  local orig = _G.hooksecurefunc
  if orig and not compat.hookWrapped then
    compat.hookWrapped = true
    -- pfUI's own environment only (pfUI.lua). Replacing the global made every Blizzard call of
    -- hooksecurefunc run as addon code ("forbidden object" when Chat Channels loaded Communities).
    compat.envExtras = compat.envExtras or {}
    compat.envExtras.hooksecurefunc = function(a, b, c)
      local tbl, name, fn
      if type(a) == "table" then tbl, name, fn = a, b, c else name, fn = a, b end
      if type(fn) ~= "function" then return orig(a, b, c) end
      local function w(first, ...)
        local saved = _G.this
        if type(first) == "table" and first.GetObjectType then _G.this = first end
        local ok, err = pcall(fn, first, ...)
        _G.this = saved
        if not ok then error(err, 0) end
      end
      if tbl then return orig(tbl, name, w) end
      return orig(name, w)
    end
    note("hooksecurefunc (sets this)")
  end
end

-- the old world map frame; the modern map's scroll container stands in for it
if _G.WorldMapButton == nil and _G.WorldMapFrame then
  _G.WorldMapButton = WorldMapFrame.ScrollContainer or WorldMapFrame
  note("WorldMapButton (alias)")
end

-- ----------------------------------------------------- chat links (LinkUtil)
-- pfUI registers a handler for its own "url:" hyperlinks. 1.14.2 has no LinkUtil;
-- SetItemRef is what the chat frame calls for any clicked hyperlink.
if not _G.LinkUtil then
  local handlers = {}
  _G.LinkUtil = {
    RegisterLinkHandler = function(linkType, fn) handlers[linkType] = fn end,
  }
  if _G.SetItemRef then
    hooksecurefunc("SetItemRef", function(link, text)
      if type(link) ~= "string" then return end
      local kind, opts = link:match("^([^:]+):(.*)$")
      local h = kind and handlers[kind]
      if h then h(link, text, { type = kind, options = opts }) end
    end)
  end
  note("LinkUtil.RegisterLinkHandler")
end

-- ----------------------------------------------------------- misc 1.12 names
if not _G.ManaBarColor then
  _G.ManaBarColor = setmetatable({}, { __index = function(_, k) return _G.PowerBarColor and _G.PowerBarColor[k] end })
  note("ManaBarColor")
end

do
  local function toggle(cvar, value)
    return function() if SetCVar then pcall(SetCVar, cvar, value) end end
  end
  fill(_G, "ShowNameplates", toggle("nameplateShowEnemies", 1))
  fill(_G, "HideNameplates", toggle("nameplateShowEnemies", 0))
  fill(_G, "ShowFriendNameplates", toggle("nameplateShowFriends", 1))
  fill(_G, "HideFriendNameplates", toggle("nameplateShowFriends", 0))
end

-- GameTooltip:HasItem() (ClassicAPI): true while the tooltip shows an item
do
  local ok, tip = pcall(compat.probe, "GameTooltip")
  local idx = ok and tip and getmetatable(tip) and getmetatable(tip).__index
  if type(idx) == "table" then
    fill(idx, "HasItem", function(self) return (self:GetItem()) ~= nil end, "GameTooltip.HasItem")
    -- and HasSpell, the same for a spell (the tooltip's spell ID option uses it)
    fill(idx, "HasSpell", function(self) return (self:GetSpell()) ~= nil end, "GameTooltip.HasSpell")
  end
end

-- Alpha:SetChange(delta): fade by a relative amount (1.14 only has From/To alpha)
do
  local ok, f = pcall(compat.probe, "Frame")
  local okG, g = pcall(function() return f:CreateAnimationGroup() end)
  local okA, a = pcall(function() return g:CreateAnimation("Alpha") end)
  local idx = okA and a and getmetatable(a) and getmetatable(a).__index
  if type(idx) == "table" and idx.SetFromAlpha and idx.SetToAlpha then
    fill(idx, "SetChange", function(self, delta)
      delta = delta or 0
      if delta < 0 then self:SetFromAlpha(1); self:SetToAlpha(math.max(0, 1 + delta))
      else self:SetFromAlpha(math.max(0, 1 - delta)); self:SetToAlpha(1) end
    end, "Animation.SetChange")
  end
end

-- /pfcompat modules: how each pfUI module and skin loaded
function compat.ShowModules()
  local pf = _G.pfUI
  local out = {}
  local cfg = _G.pfUI_config
  out[#out + 1] = "pfUI " .. tostring(pf and pf.version and pf.version.string) .. "  bootup=" .. tostring(pf and pf.bootup)
  out[#out + 1] = "config loaded: " .. tostring(cfg ~= nil) .. "  init: " .. tostring(_G.pfUI_init ~= nil)
  if cfg and cfg.disabled then
    local d = {}
    for k, v in pairs(cfg.disabled) do if v == "1" then d[#d + 1] = k end end
    table.sort(d)
    out[#out + 1] = "disabled in config: " .. (#d > 0 and table.concat(d, ", ") or "(none)")
  end
  local log = pf and pf.loadlog
  if not log then out[#out + 1] = "(no load log: pfUI.lua did not run)"
  else
    local okc, bad = 0, {}
    local okn = {}
    for _, key in ipairs(log.order) do
      local st = log.status[key]
      if st == "ok" then okc = okc + 1; okn[#okn + 1] = key
      else bad[#bad + 1] = key .. ": " .. tostring(st) end
    end
    out[#out + 1] = "loaded ok (" .. okc .. "): " .. table.concat(okn, ", ")
    out[#out + 1] = "FAILED (" .. #bad .. "):"
    for _, b in ipairs(bad) do out[#out + 1] = b end
    local registered = (pf.modules and #pf.modules or 0) + (pf.skins and #pf.skins or 0)
    out[#out + 1] = "registered modules+skins: " .. registered .. ", attempted: " .. #log.order
  end
  compat.ShowLog(table.concat(out, "\n"))
end

-- ------------------------------------------------------------- chat edit box
-- 1.12 had one global ChatFrameEditBox; 1.14 has one edit box per chat frame
-- (ChatFrame1EditBox ...). The default chat frame's box stands in for it.
if not _G.ChatFrameEditBox then
  local box = _G.ChatFrame1EditBox or (DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.editBox)
  if box then
    _G.ChatFrameEditBox = box
    note("ChatFrameEditBox (= ChatFrame1EditBox)")
  end
end
if not _G.ChatFrameEditBoxLanguage and _G.ChatFrame1EditBoxLanguage then
  _G.ChatFrameEditBoxLanguage = _G.ChatFrame1EditBoxLanguage
end

-- ----------------------------------------------------------- keyboard focus
-- If something is holding the keyboard right after login (movement keys stop
-- working), release it. Nobody is typing at that moment.
function compat.FocusInfo()
  local f = _G.GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
  if not f then return "no frame has keyboard focus" end
  local name = f.GetName and f:GetName() or tostring(f)
  local parent = f.GetParent and f:GetParent()
  local pname = parent and parent.GetName and parent:GetName() or "?"
  return "keyboard focus: " .. tostring(name) .. " (parent " .. tostring(pname) .. ")"
end

-- (the automatic report at login is gone now that the keyboard works; /pfcompat focus still prints it)

-- ScrollUtil.InitScrollFrameWithScrollBar: only this one, for pfUI's plain scroll frames with a
-- classic slider. The ScrollBox list API is still missing.
if not (_G.ScrollUtil and ScrollUtil.InitScrollFrameWithScrollBar) then
  if _G.ScrollUtil == nil then _G.ScrollUtil = {} end  -- never re-assign a Blizzard global: that taints it
  -- Works with a classic Slider bar, or with pfUI's EventFrame bar (bar.Track.Thumb): mouse wheel,
  -- and a thumb sized and placed from the scroll range.
  ScrollUtil.InitScrollFrameWithScrollBar = function(sf, bar)
    if not sf then return end
    local slider = bar and bar.SetMinMaxValues and bar.SetValue
    local track = bar and bar.Track
    local thumb = track and track.Thumb
    local content = sf.Content

    -- pfUI's template stretches the content frame over the scroll frame and relies on ClassicAPI
    -- measuring the scroll range from what is inside it. 1.14 takes the range from the content
    -- frame's own height (always 0 here). The content frame is left exactly as it is; the range
    -- is measured from its lowest shown child and kept here.
    local ownRange
    local function measure()
      if not content then return end
      local top = content:GetTop()
      if not top then return end
      local lowest = top
      local function scan(...)
        for i = 1, select("#", ...) do
          local o = select(i, ...)
          if o and o.IsShown and o:IsShown() and o.GetBottom then
            local bottom = o:GetBottom()
            if bottom and bottom < lowest then lowest = bottom end
          end
        end
      end
      scan(content:GetChildren())
      scan(content:GetRegions())
      -- (a height the panel gave its content counts too: children placed this very frame have no
      -- edges yet, and the range came out 0 -- the stats panel's bar stayed hidden)
      local given = content:GetHeight() or 0
      local view = sf:GetHeight() or 0
      ownRange = math.max(0, (top - lowest + 8) - view, given > 1 and (given - view) or 0)
    end
    local function getRange()
      if content then return ownRange or 0 end
      return sf:GetVerticalScrollRange() or 0
    end

    local function refresh()
      local range = getRange()
      local off = sf:GetVerticalScroll() or 0
      if slider then
        bar:SetMinMaxValues(0, range); bar:SetValue(off)
      elseif thumb then
        local th = track:GetHeight() or 0
        if range <= 0 or th <= 0 then
          if bar then bar:Hide() end
          return
        end
        bar:Show()
        local view = sf:GetHeight() or 0
        local h = math.max(20, th * view / (view + range))
        thumb:SetHeight(h)
        thumb:ClearAllPoints()
        thumb:SetPoint("TOP", track, "TOP", 0, -((th - h) * math.min(1, off / range)))
      end
    end

    local nativeUpdate = sf.UpdateScrollChildRect
    local function update()
      if nativeUpdate then pcall(nativeUpdate, sf) end
      measure()
      local range = getRange()
      if (sf:GetVerticalScroll() or 0) > range then sf:SetVerticalScroll(range) end
      refresh()
    end
    if content then
      sf.UpdateScrollChildRect = update
      sf:HookScript("OnShow", function()
        update()
        if C_Timer and C_Timer.After then C_Timer.After(0, update); C_Timer.After(0.2, update) end
      end)
    end

    sf:HookScript("OnScrollRangeChanged", refresh)
    sf:HookScript("OnVerticalScroll", refresh)
    sf:HookScript("OnSizeChanged", content and update or refresh)
    sf:EnableMouseWheel(true)
    sf:HookScript("OnMouseWheel", function(self, delta)
      if content then measure() end
      local range = getRange()
      local v = math.min(range, math.max(0, (self:GetVerticalScroll() or 0) - (delta or 0) * 40))
      self:SetVerticalScroll(v)
      refresh()
    end)

    -- drag the thumb / click the track
    if thumb and track then
      local function toCursor(grab)
        local range = getRange()
        local th, h = track:GetHeight() or 0, thumb:GetHeight() or 0
        local top = track:GetTop()
        if range <= 0 or th <= h or not top then return end
        local _, y = GetCursorPosition()
        y = y / (track:GetEffectiveScale() or 1)
        local pos = (top - y - (grab or h / 2)) / (th - h)
        sf:SetVerticalScroll(range * math.min(1, math.max(0, pos)))
        refresh()
      end
      thumb:EnableMouse(true)
      thumb:HookScript("OnMouseDown", function(self)
        local _, y = GetCursorPosition()
        y = y / (self:GetEffectiveScale() or 1)
        local grab = (self:GetTop() or y) - y
        self:SetScript("OnUpdate", function() toCursor(grab) end)
      end)
      thumb:HookScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
      thumb:HookScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
      track:EnableMouse(true)
      track:HookScript("OnMouseDown", function() toCursor() end)
    end
    if slider then bar:HookScript("OnValueChanged", function(_, v) sf:SetVerticalScroll(v or 0) end) end
  end
  note("ScrollUtil.InitScrollFrameWithScrollBar")
end

-- 1.12 localisation helper: TEXT("key") returned the localised string for a global-string name
fill(_G, "TEXT", function(s) return s end, "TEXT")

-- PlaySound("igBackPackOpen") took a sound NAME in 1.12; 1.14 wants a SoundKit id. Only pfUI's
-- environment gets this wrapper (compat.PlaySound), the global PlaySound stays Blizzard's.
do
  local lookup
  local function build()
    lookup = {}
    if type(_G.SOUNDKIT) == "table" then
      for k, id in pairs(SOUNDKIT) do lookup[(k:gsub("_", "")):lower()] = id end
    end
  end
  compat.PlaySound = function(sound, ...)
    if type(sound) == "string" then
      if not lookup then build() end
      local id = lookup[(sound:gsub("_", "")):lower()]
      if id then return _G.PlaySound(id, ...) end
      return nil
    end
    return _G.PlaySound(sound, ...)
  end
end

-- ------------------------------------------------------------ unit tap state
-- 1.12: UnitIsTapped = tapped by anyone, UnitIsTappedByPlayer = the player has the tap.
-- 1.14: UnitIsTapDenied = tapped by somebody else. pfUI only uses "tapped and not by player".
fill(_G, "UnitIsTapped", function(unit) return _G.UnitIsTapDenied and UnitIsTapDenied(unit) or false end, "UnitIsTapped (= UnitIsTapDenied)")
fill(_G, "UnitIsTappedByPlayer", function() return false end, "UnitIsTappedByPlayer")

-- StatusBar:SetColorFill(r,g,b,a): a flat colour as the bar fill
do
  local ok, sb = pcall(compat.probe, "StatusBar")
  local idx = ok and sb and getmetatable(sb) and getmetatable(sb).__index
  if type(idx) == "table" then
    fill(idx, "SetColorFill", function(self, r, g, b, a) self:SetStatusBarColor(r, g, b, a or 1) end, "StatusBar.SetColorFill")
  end
end

-- C_Item.GetItemInventoryType: the 1.14 version takes an ItemLocation object; pfUI passes
-- { equipmentSlotIndex = slot } (or an item link). Only pfUI's environment sees this wrapper.
do
  local equipLocToType = {
    INVTYPE_HEAD = 1, INVTYPE_NECK = 2, INVTYPE_SHOULDER = 3, INVTYPE_BODY = 4, INVTYPE_CHEST = 5,
    INVTYPE_ROBE = 20, INVTYPE_WAIST = 6, INVTYPE_LEGS = 7, INVTYPE_FEET = 8, INVTYPE_WRIST = 9,
    INVTYPE_HAND = 10, INVTYPE_FINGER = 11, INVTYPE_TRINKET = 12, INVTYPE_WEAPON = 13, INVTYPE_SHIELD = 14,
    INVTYPE_RANGED = 15, INVTYPE_RANGEDRIGHT = 26, INVTYPE_CLOAK = 16, INVTYPE_2HWEAPON = 17, INVTYPE_BAG = 18,
    INVTYPE_QUIVER = 18, INVTYPE_TABARD = 19, INVTYPE_WEAPONMAINHAND = 21, INVTYPE_WEAPONOFFHAND = 22,
    INVTYPE_HOLDABLE = 23, INVTYPE_AMMO = 24, INVTYPE_THROWN = 25, INVTYPE_RELIC = 28,
  }
  local native = _G.C_Item and C_Item.GetItemInventoryType
  local proxy = setmetatable({}, { __index = function(_, k) return _G.C_Item and C_Item[k] end })
  proxy.GetItemInventoryType = function(arg)
    local link
    if type(arg) == "table" and arg.equipmentSlotIndex then
      link = GetInventoryItemLink("player", arg.equipmentSlotIndex)
      if not link then return nil end
    elseif type(arg) == "string" or type(arg) == "number" then
      link = arg
    elseif native then
      local ok, r = pcall(native, arg)
      return ok and r or nil
    else
      return nil
    end
    local _, _, _, equipLoc = GetItemInfoInstant(link)
    return equipLoc and equipLocToType[equipLoc] or nil
  end
  compat.C_Item = proxy
end


-- ---------------------------------------------------------------- Update 7
-- UnitReactionColor: the 1.12 global table (index = UnitReaction result 1..8)
if not _G.UnitReactionColor then
  local F = _G.FACTION_BAR_COLORS
  local defaults = {
    [1] = { r = 0.9, g = 0.0, b = 0.0 }, [2] = { r = 0.9, g = 0.0, b = 0.0 },
    [3] = { r = 0.9, g = 0.5, b = 0.0 }, [4] = { r = 0.9, g = 0.9, b = 0.0 },
    [5] = { r = 0.0, g = 0.9, b = 0.0 }, [6] = { r = 0.0, g = 0.9, b = 0.0 },
    [7] = { r = 0.0, g = 0.9, b = 0.0 }, [8] = { r = 0.0, g = 0.9, b = 0.0 },
  }
  _G.UnitReactionColor = setmetatable({}, { __index = function(t, k)
    local c = (F and F[k]) or defaults[k] or defaults[4]
    return { r = c.r, g = c.g, b = c.b }
  end })
  note("UnitReactionColor")
end

-- icon picker data (equipment manager / macro icons)
if not _G.IconDataProviderExtraType then
  _G.IconDataProviderExtraType = { Spellbook = 1, Equipment = 2 }
  _G.IconDataProviderIconType = { Spell = 1, Item = 2 }
end
if not _G.CreateAndInitFromMixin then
  _G.CreateAndInitFromMixin = function(mixin, ...)
    local o = {}
    for k, v in pairs(mixin) do o[k] = v end
    if o.Init then o:Init(...) end
    return o
  end
end
if not _G.IconDataProviderMixin then
  _G.IconDataProviderMixin = {}
  function IconDataProviderMixin:Init(extraType)
    self.extraType = extraType
    self.types = nil
    self.icons = nil
  end
  function IconDataProviderMixin:SetIconTypes(types)
    self.types = types
    self.icons = nil
  end
  function IconDataProviderMixin:Build()
    local list, seen = {}, {}
    local function add(src)
      for _, v in ipairs(src) do
        if not seen[v] then seen[v] = true; list[#list + 1] = v end
      end
    end
    local want = {}
    if self.types then for _, t in ipairs(self.types) do want[t] = true end end
    local all = not self.types
    if all or want[1] then
      local t = {}
      if _G.GetLooseMacroIcons then pcall(GetLooseMacroIcons, t) end
      if _G.GetMacroIcons then pcall(GetMacroIcons, t) end
      add(t)
    end
    if all or want[1] then
      -- the player's own spells (the server's spells, as Crusader Strike, are not in the game's
      -- macro icon list), and every spell's icon once pfUI's icon names are built (extraIcons)
      local t = {}
      if _G.GetNumSpellTabs and _G.GetSpellTabInfo and _G.GetSpellBookItemTexture then
        for tab = 1, GetNumSpellTabs() do
          local _, _, offset, count = GetSpellTabInfo(tab)
          for i = (offset or 0) + 1, (offset or 0) + (count or 0) do
            local tex = GetSpellBookItemTexture(i, BOOKTYPE_SPELL or "spell")
            if tex then t[#t + 1] = tex end
          end
        end
      end
      if compat.extraIcons then
        for _, v in ipairs(compat.extraIcons) do t[#t + 1] = v end
      end
      add(t)
    end
    if all or want[2] then
      local t = {}
      if _G.GetLooseMacroItemIcons then pcall(GetLooseMacroItemIcons, t) end
      if _G.GetMacroItemIcons then pcall(GetMacroItemIcons, t) end
      add(t)
    end
    self.icons = list
  end
  function IconDataProviderMixin:GetNumIcons()
    if not self.icons then self:Build() end
    return #self.icons
  end
  function IconDataProviderMixin:GetIconByIndex(i)
    if not self.icons then self:Build() end
    local v = self.icons[i]
    if type(v) == "number" then return v end
    if type(v) == "string" and not v:find("[\\/]") then return "Interface\\Icons\\" .. v end
    return v
  end
  function IconDataProviderMixin:Release() self.icons = nil end
  note("IconDataProviderMixin")
end

-- /pfcpu: which frames' scripts used the most time (for a slowdown: open what is slow, then
-- /pfcpu). Needs the game's script timing on: /pfcpu on, then /reload (it costs a little speed
-- while on: /pfcpu off afterwards). /pfcpu reset starts measuring again from now.
SLASH_PFCPU1 = "/pfcpu"
SlashCmdList["PFCPU"] = function(msg)
  msg = strlower(strtrim(msg or ""))
  local out = DEFAULT_CHAT_FRAME
  if msg == "on" then
    SetCVar("scriptProfile", "1")
    out:AddMessage("|cff33ffccpfUI|r: script timing on - /reload, do what is slow, then /pfcpu")
    return
  elseif msg == "off" then
    SetCVar("scriptProfile", "0")
    out:AddMessage("|cff33ffccpfUI|r: script timing off - /reload")
    return
  end
  if msg == "map" then
    -- the world map opening, step by step: every function of pfQuest's map, route, tracker
    -- and quest log tables is timed (debugprofilestop; no script timing needed) for 5 seconds
    -- from the command, then the steps that took longest are printed
    local mt = compat.mapTiming
    if not mt then
      mt = { times = {}, counts = {} }
      compat.mapTiming = mt
      local function pack(...) return { n = select("#", ...), ... } end
      local function wrap(tbl, label)
        if type(tbl) ~= "table" then return end
        for key, fn in pairs(tbl) do
          if type(fn) == "function" and type(key) == "string" then
            local name = label .. "." .. key
            tbl[key] = function(...)
              if not mt.armed then return fn(...) end
              local t0 = debugprofilestop()
              local r = pack(fn(...))
              mt.times[name] = (mt.times[name] or 0) + debugprofilestop() - t0
              mt.counts[name] = (mt.counts[name] or 0) + 1
              return unpack(r, 1, r.n)
            end
          end
        end
      end
      wrap(_G.pfMap, "pfMap")
      wrap(_G.pfQuest and pfQuest.route, "route")
      wrap(_G.pfQuest and pfQuest.tracker, "tracker")
      wrap(_G.pfQuest, "pfQuest")
      wrap(_G.pfDatabase, "pfDatabase")
    end
    -- (timed from now for 5 seconds: open the map right after the command)
    mt.armed = true
    mt.times, mt.counts = {}, {}
    C_Timer.After(5, function()
      mt.armed = nil
      local list = {}
      for name, ms in pairs(mt.times) do list[#list + 1] = { ms, name } end
      table.sort(list, function(a, b) return a[1] > b[1] end)
      out:AddMessage("|cff33ffccpfUI|r: 5 seconds of pfQuest's map work, the slowest steps (time includes the steps they call):")
      for i = 1, math.min(12, #list) do
        out:AddMessage(format("  %.1f ms  %s (x%d)", list[i][1], list[i][2], mt.counts[list[i][2]]))
      end
    end)
    out:AddMessage("|cff33ffccpfUI|r: open the world map now - the timings follow in 5 seconds")
    return
  end
  if GetCVar("scriptProfile") ~= "1" or not GetFrameCPUUsage then
    out:AddMessage("|cff33ffccpfUI|r: script timing is off - /pfcpu on, then /reload (or /pfcpu map: the map's opening)")
    return
  end
  if msg == "reset" then
    ResetCPUUsage()
    out:AddMessage("|cff33ffccpfUI|r: measuring from now - do what is slow, then /pfcpu")
    return
  end
  UpdateAddOnCPUUsage()
  local list = {}
  local f = EnumerateFrames()
  while f do
    local ms = GetFrameCPUUsage(f, false)
    if ms and ms > 0 then
      -- (a frame without a name: its parent's name, its kind and size, to tell what it is)
      local name = f:GetName()
      if not name or name == "" then
        local p = f:GetParent()
        name = format("%s > %s %dx%d", p and (p:GetName() or (p.GetDebugName and p:GetDebugName())) or "?",
          f:GetObjectType(), f:GetWidth() or 0, f:GetHeight() or 0)
      end
      list[#list + 1] = { ms, name }
    end
    f = EnumerateFrames(f)
  end
  table.sort(list, function(a, b) return a[1] > b[1] end)
  out:AddMessage(format("|cff33ffccpfUI|r: %.0f ms in pfUI's scripts; the frames that used most:", GetAddOnCPUUsage("pfUI") or 0))
  for i = 1, math.min(12, #list) do
    out:AddMessage(format("  %.0f ms  %s", list[i][1], list[i][2]))
  end
end

-- /pfdump <FrameName>   (or just /pfdump while the mouse is over a frame)
-- prints the textures (name, file or atlas, alpha, shown) and child frames of a frame, so skins can be fixed exactly
SLASH_PFDUMP1 = "/pfdump"
SlashCmdList["PFDUMP"] = function(msg)
  local say = function(t) DEFAULT_CHAT_FRAME:AddMessage("|cff33ffccdump|r " .. t) end
  local f
  msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if msg ~= "" then f = _G[msg] else f = GetMouseFocus and GetMouseFocus() end
  if not f or not f.GetRegions then say("no frame (usage: /pfdump FrameName)"); return end
  say((f.GetName and f:GetName() or "?") .. " <" .. f:GetObjectType() .. "> shown=" .. tostring(f:IsShown()) ..
    " parent=" .. tostring(f:GetParent() and f:GetParent().GetName and f:GetParent():GetName()))
  for _, r in ipairs({ f:GetRegions() }) do
    local ot = r:GetObjectType()
    if ot == "Texture" then
      say("  tex " .. tostring(r:GetName()) .. " " .. tostring(r.GetAtlas and r:GetAtlas() or r:GetTexture()) ..
        " a=" .. string.format("%.1f", r:GetAlpha()) .. " " .. (r:IsShown() and "shown" or "hidden"))
    elseif ot == "FontString" then
      say("  text " .. tostring(r:GetName()))
    end
  end
  for _, c in ipairs({ f:GetChildren() }) do
    say("  child " .. tostring(c.GetName and c:GetName()) .. " <" .. c:GetObjectType() .. "> " .. (c:IsShown() and "shown" or "hidden"))
  end
end
