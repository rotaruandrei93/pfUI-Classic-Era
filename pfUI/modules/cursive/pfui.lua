if pfUI_Cursive_off then return end setfenv(1, pfUI_Cursive_env)
-- Cursive on the 1.14 client, the parts that are not Cursive's own (see compat114.lua for the units):
--
--  * Nampower's spell events, made from 1.14's cast events and the combat log, and sent to Cursive's
--    handlers through AceEvent as Nampower sent them:
--      SPELL_START_SELF     a cast with a cast time starts (UNIT_SPELLCAST_START)
--      SPELL_GO_SELF        a cast goes out (UNIT_SPELLCAST_SUCCEEDED), with the number of targets it hit
--                           and missed: the combat log's SPELL_MISSED for it says which (it comes in the
--                           same moment, so the event waits for the end of that frame)
--      SPELL_FAILED_SELF    a cast fails or is interrupted
--      SPELL_MISS_SELF      the combat log's SPELL_MISSED of the player's spell
--      SPELL_CHANNEL_START  a channel starts (Dark Harvest), with its target and length
--      SPELL_DAMAGE_EVENT_SELF  the combat log's SPELL_DAMAGE of the player's spell (travel time spells)
--      SPELLCAST_CHANNEL_START / _STOP, SPELLCAST_INTERRUPTED  (1.12's own)
--    The mob a cast goes at: the combat log's SPELL_CAST_SUCCESS names it; before that, the unit the
--    cast was sent at (the bar's secure button that was clicked, else the unit with the name the
--    client gives in UNIT_SPELLCAST_SENT).
--  * SuperWoW's UNIT_COMBAT_GUID / UNIT_MODEL_CHANGED_GUID, which let Cursive find the mobs around:
--    nameplates that show up, units in combat, the combat log's mobs fighting the player or the group.
--  * Clicking a bar: an addon cannot target on 1.14, so a secure button for each unit that can show a
--    mob (target, focus, the nameplates, the group's targets) lies over the bar of the mob that unit
--    shows: left click targets it, right click targets and attacks (as Cursive's BarClick did). The
--    button is fixed to its unit; an insecure frame it is anchored to moves onto the bar, also in combat.
--    The button is that unit's frame, so hovering a bar makes the mob the mouseover unit (SuperWoW's
--    SetMouseoverUnit): [@mouseover] macros cast at the bar under the cursor.
--  * Cursive's pick: /cursive multicurse and target choose a mob but cannot cast or target by
--    themselves; its bar lights up instead, to click or hover-cast.
--  * Cursive's pages in pfUI's settings (kit.lua) and its menus in pfUI's look.

local AceEvent = AceLibrary("AceEvent-2.0")
local function Fire(event, ...) AceEvent:TriggerEvent(event, ...) end

local player = UnitGUID("player")

-- [[ the unit a cast was sent at ]]
local sentUnit -- set by a bar's secure button just before its click casts or targets
local function UnitNamed(name)
  if not name or name == "" then return end
  for _, unit in ipairs({ "target", "mouseover", "focus", "targettarget" }) do
    if UnitName(unit) == name then return unit end
  end
  if C_NamePlate and C_NamePlate.GetNamePlates then
    for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
      local unit = plate.namePlateUnitToken
      if unit and UnitName(unit) == name then return unit end
    end
  end
end

local casts = {} -- [castGUID] = { spellID, target guid }
local lastCast = {} -- [spell name] = the rank the player cast last (the combat log names the spell only)
local pending = {} -- casts that went out, waiting for the end of the frame: { spellID, guid, missed }

local events = CreateFrame("Frame")
events:RegisterEvent("UNIT_SPELLCAST_SENT")
events:RegisterEvent("UNIT_SPELLCAST_START")
events:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
events:RegisterEvent("UNIT_SPELLCAST_FAILED")
events:RegisterEvent("UNIT_SPELLCAST_INTERRUPTED")
events:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START")
events:RegisterEvent("UNIT_SPELLCAST_CHANNEL_STOP")
events:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
events:RegisterEvent("NAME_PLATE_UNIT_ADDED")
events:RegisterEvent("UNIT_COMBAT")
events:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
events:RegisterEvent("PLAYER_TARGET_CHANGED")
events:RegisterEvent("UNIT_TARGET")
events:RegisterEvent("PLAYER_LOGIN")

local function CastTarget(castGUID)
  local c = casts[castGUID]
  return c and c.guid
end

local function AddGuid(guid)
  if guid and Cursive.core and Cursive.db and Cursive.db.profile.enabled then Cursive.core.addGuid(guid) end
end

events:SetScript("OnEvent", pfScript("OnEvent", function()
  if event == "COMBAT_LOG_EVENT_UNFILTERED" then
    local _, sub, _, src, _, srcFlags, _, dst, _, dstFlags, _, spellID, spellName, _, a15 = CombatLogGetCurrentEventInfo()
    if src == player then
      if spellID == 0 or not spellID then spellID = lastCast[spellName] or pfUI_Cursive_SpellID(spellName, dst) end
      if sub == "SPELL_CAST_SUCCESS" then
        -- (the mob the cast went at, for the cast that waits for the end of the frame)
        for _, p in ipairs(pending) do
          if p.spellID == spellID and dst and dst ~= "" then p.guid = dst end
        end
      elseif sub == "SPELL_MISSED" then
        for _, p in ipairs(pending) do
          if p.spellID == spellID and not p.missed then p.missed = true break end
        end
        Fire("SPELL_MISS_SELF", src, dst, spellID, a15)
      elseif sub == "SPELL_DAMAGE" or sub == "SPELL_PERIODIC_DAMAGE" then
        if sub == "SPELL_DAMAGE" then Fire("SPELL_DAMAGE_EVENT_SELF", dst, src, spellID, a15) end
      end
    end
    -- (mobs fighting the player or the group)
    if dst and dst ~= player and bit.band(dstFlags or 0, COMBATLOG_OBJECT_REACTION_HOSTILE) > 0
      and bit.band(srcFlags or 0, COMBATLOG_OBJECT_AFFILIATION_OUTSIDER) == 0 then
      AddGuid(dst)
    elseif src and src ~= player and bit.band(srcFlags or 0, COMBATLOG_OBJECT_REACTION_HOSTILE) > 0
      and bit.band(dstFlags or 0, COMBATLOG_OBJECT_AFFILIATION_OUTSIDER) == 0 then
      AddGuid(src)
    end
    if src then pfUI_Cursive_Active(src) end
    if dst then pfUI_Cursive_Active(dst) end
    if sub == "UNIT_DIED" and dst then pfUI_Cursive_Forget(dst) end
    return
  end

  if event == "NAME_PLATE_UNIT_ADDED" or event == "PLAYER_TARGET_CHANGED" or event == "UPDATE_MOUSEOVER_UNIT" then
    pfUI_Cursive_Dirty()
    if event == "PLAYER_TARGET_CHANGED" then return end
  end
  if event == "NAME_PLATE_UNIT_ADDED" or event == "UNIT_COMBAT" then
    AddGuid(UnitGUID(arg1))
    return
  elseif event == "UPDATE_MOUSEOVER_UNIT" then
    AddGuid(UnitGUID("mouseover"))
    return
  elseif event == "UNIT_TARGET" then
    if arg1 ~= "player" then AddGuid(UnitGUID(arg1 .. "target")) end
    return
  elseif event == "PLAYER_LOGIN" then
    player = UnitGUID("player")
    return
  end

  if arg1 ~= "player" then return end
  if event == "UNIT_SPELLCAST_SENT" then
    -- (arg2: the name of the target, arg3: the cast, arg4: the spell)
    local unit = sentUnit or UnitNamed(arg2)
    casts[arg3] = { spellID = arg4, guid = unit and UnitGUID(unit) }
    sentUnit = nil
  elseif event == "UNIT_SPELLCAST_START" then
    local _, _, _, startMs, endMs = UnitCastingInfo("player")
    Fire("SPELL_START_SELF", 0, arg3, player, CastTarget(arg2), 0, (endMs or 0) - (startMs or 0))
  elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
    -- (arg2: the cast, arg3: the spell)
    local name = GetSpellInfo(arg3)
    if name then lastCast[name] = arg3 end
    table.insert(pending, { spellID = arg3, guid = CastTarget(arg2) })
    casts[arg2] = nil
  elseif event == "UNIT_SPELLCAST_FAILED" or event == "UNIT_SPELLCAST_INTERRUPTED" then
    if casts[arg2] then
      Fire("SPELL_FAILED_SELF", arg3, 0, false)
      casts[arg2] = nil
    end
    if event == "UNIT_SPELLCAST_INTERRUPTED" then Fire("SPELLCAST_INTERRUPTED") end
  elseif event == "UNIT_SPELLCAST_CHANNEL_START" then
    local _, _, _, startMs, endMs = UnitChannelInfo("player")
    Fire("SPELLCAST_CHANNEL_START")
    Fire("SPELL_CHANNEL_START", arg3, CastTarget(arg2) or UnitGUID("target"), (endMs or 0) - (startMs or 0))
  elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" then
    Fire("SPELLCAST_CHANNEL_STOP")
  end
end))

-- the casts that went out this frame, with what the combat log said about them
events:SetScript("OnUpdate", pfScript("OnUpdate", function()
  if not pending[1] then return end
  local list = pending
  pending = {}
  for _, p in ipairs(list) do
    if p.guid then
      Fire("SPELL_GO_SELF", 0, p.spellID, player, p.guid, 0, p.missed and 0 or 1, p.missed and 1 or 0)
    end
  end
end))

-- [[ Cursive's pick ]]
local pick
function pfUI_Cursive_Pick(guid) pick = guid end

-- [[ clicking and hovering a bar ]]
local TOKENS = { "target", "focus", "targettarget", "pettarget" }
for i = 1, 40 do table.insert(TOKENS, "nameplate" .. i) end
for i = 1, 4 do table.insert(TOKENS, "party" .. i .. "target") end
for i = 1, 40 do table.insert(TOKENS, "raid" .. i .. "target") end
local isToken = {}
for _, t in ipairs(TOKENS) do isToken[t] = true end

local clickers = {} -- [unit] = { proxy, button, bar }
local function Away(c)
  if c.bar == false then return end
  c.bar = false
  c.proxy:ClearAllPoints()
  c.proxy:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", -100, -100)
end

local function MakeClickers()
  for _, unit in ipairs(TOKENS) do
    if not clickers[unit] then
      local proxy = CreateFrame("Frame", nil, UIParent)
      proxy:SetSize(1, 1)
      local button = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
      button:SetAllPoints(proxy)
      button:SetFrameStrata("MEDIUM")
      button:SetFrameLevel(20)
      button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
      button:SetAttribute("unit", unit)
      button:SetAttribute("type1", "target")
      button:SetAttribute("type2", "macro")
      button:SetAttribute("macrotext2", "/target [@" .. unit .. "]\n/startattack")
      local c = { proxy = proxy, button = button }
      -- (the bar's own hover: its border lights up, the mob's tooltip shows)
      button:HookScript("OnEnter", pfScript("OnEnter", function()
        local bar = c.bar
        if bar then
          local f = bar:GetScript("OnEnter")
          if f then f(bar) end
        end
      end))
      button:HookScript("OnLeave", pfScript("OnLeave", function()
        local bar = c.bar
        if bar then
          local f = bar:GetScript("OnLeave")
          if f then f(bar) end
        end
      end))
      button:HookScript("PreClick", pfScript("PreClick", function() sentUnit = unit end))
      clickers[unit] = c
      Away(c)
    end
  end
end

local placed = {}
local function Place()
  local ui = Cursive.ui
  for k in pairs(placed) do placed[k] = nil end
  -- (click through: the bars take no clicks, nor do their buttons)
  local through = Cursive.db.profile.clickthrough
  for _, rows in pairs(ui and ui.unitFrames or {}) do
    for _, frame in pairs(rows) do
      local section = frame.secondSection
      if frame:IsShown() and frame.guid and frame.guid ~= 0 and section then
        local unit = pfUI_Cursive_ResolveGUID(frame.guid)
        local c = unit and isToken[unit] and clickers[unit]
        if c and not placed[unit] and not through then
          placed[unit] = true
          if c.bar ~= section then
            c.bar = section
            c.proxy:ClearAllPoints()
            c.proxy:SetAllPoints(section)
          end
        end
        -- (the pick's light)
        local glow = frame.pfPick
        if pick and frame.guid == pick then
          if not glow then
            glow = section:CreateTexture(nil, "OVERLAY")
            glow:SetAllPoints(section)
            glow:SetColorTexture(1, 1, 1, .25)
            frame.pfPick = glow
          end
          if not glow:IsShown() then glow:Show() end
        elseif glow and glow:IsShown() then
          glow:Hide()
        end
      end
    end
  end
  for unit, c in pairs(clickers) do
    if not placed[unit] then Away(c) end
  end
end

-- The title ("Cursive") is its window's handle: it shows while bars do, and while pfUI's unlock
-- mode or settings are open to move the window; else it stood alone in the middle of the screen
local function UpdateTitle()
  local root = Cursive.ui and Cursive.ui.rootBarFrame
  if not root or not root.caption then return end
  local any = false
  for _, rows in pairs(Cursive.ui.unitFrames or {}) do
    for _, frame in pairs(rows) do
      if frame:IsShown() then any = true break end
    end
    if any then break end
  end
  local moving = (pfUI.unlock and pfUI.unlock:IsShown()) or (pfUI.gui and pfUI.gui:IsShown())
  local show = Cursive.db.profile.showtitle and (any or moving) and true or false
  if root.caption:IsShown() ~= show then root.caption:SetShown(show) end
end

local placer = CreateFrame("Frame")
placer:SetScript("OnUpdate", pfScript("OnUpdate", function()
  if (this.tick or 0) > GetTime() then return end
  this.tick = GetTime() + .1
  if Cursive.ui and Cursive.db and Cursive.db.profile.enabled then
    Place()
    UpdateTitle()
  end
end))

-- the clickers are made out of combat (a secure button's unit is set once, when it is made)
pfUI.api.AfterCombat("cursive_clickers", MakeClickers)

function pfUI_Cursive_On()
  return Cursive and Cursive.db and Cursive.db.profile and Cursive.db.profile.enabled and true or false
end

-- [[ pfUI's settings and look ]]
pfUI:RegisterModule("cursive", function()
  -- while Cursive is on, pfUI's mark tracking is hidden: both list the marked mobs, and only one at a time
  local function Sync()
    if pfUI.marktracking and pfUI.marktracking.SetSuppressed then pfUI.marktracking:SetSuppressed(pfUI_Cursive_On()) end
  end
  if Cursive.core and not Cursive.core.pfSynced then
    Cursive.core.pfSynced = true
    local enable, disable = Cursive.core.enable, Cursive.core.disable
    Cursive.core.enable = function(...) enable(...) Sync() end
    Cursive.core.disable = function(...) disable(...) Sync() end
  end
  Sync()
  pfUI_Cursive_FlushPages()
end)
