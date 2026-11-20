pfUI:RegisterModule("cursive", function ()
  -- Cursive (Pepopo, Heallios; KameleonUK's version): the enemies around you, one bar each, with your
  -- damage over time spells and curses on them and the time they have left. Its spell durations per
  -- class are Cursive's (modules/cursive_data.lua).
  --
  -- On 1.14 the enemies are the units the game names: your target, focus, mouseover, the enemy
  -- nameplates and your group's targets (Cursive used ClassicAPI's GUID scan). A debuff's time is
  -- read from the unit when it has a name (exact), else kept from the combat log with Cursive's
  -- durations. A click works through a secure button per unit name (target, nameplate1-40), made
  -- out of combat and never changed, that follows the bar showing that unit (see modules/rinse.lua):
  -- left click targets the mob, right click casts the spell set in the options on it. A mob that has
  -- no nameplate and is not your target has no unit name: its bar shows, but cannot be clicked
  -- (Cursive's /cursive curse and multicurse cast by themselves: an addon cannot cast on 1.14).
  local rawborder, border = GetBorderSize()
  local _, playerClass = UnitClass("player")

  local function cfg() return C.cursive end
  local function num(key, default) return tonumber(cfg()[key]) or default end

  -- [[ the spells tracked: the player's class, and with "others' debuffs" the shared ones ]]
  local tracked, shared = {}, {}
  local function LoadSpells()
    for k in pairs(tracked) do tracked[k] = nil end
    for k in pairs(shared) do shared[k] = nil end
    local data = pfUI.cursive_data or {}
    for id, duration in pairs(data[playerClass] or {}) do
      local name = GetSpellInfo(id)
      if name and (not tracked[name] or duration > tracked[name]) then tracked[name] = duration end
    end
    for id, duration in pairs(data.SHARED or {}) do
      local name = GetSpellInfo(id)
      if name then shared[name] = duration end
    end
  end

  -- [[ the mobs, by GUID ]]
  local mobs = {}
  local function Mob(guid)
    local m = mobs[guid]
    if not m then
      m = { guid = guid, debuffs = {}, seen = 0 }
      mobs[guid] = m
    end
    return m
  end

  local function Ignored(name)
    local list = cfg().ignorelist or ""
    if list == "" or not name then return end
    for part in string.gmatch(list, "[^,]+") do
      part = string.gsub(string.gsub(part, "^%s+", ""), "%s+$", "")
      if part ~= "" and string.find(string.lower(name), string.lower(part), 1, true) then return true end
    end
  end

  -- what a unit with a name shows now: health, mark, and (exact) the debuffs
  local function ReadUnit(unit, now)
    if not UnitExists(unit) or not UnitCanAttack("player", unit) or UnitIsDead(unit) then return end
    local guid = UnitGUID(unit)
    if not guid then return end
    local m = Mob(guid)
    m.name = UnitName(unit)
    m.hp, m.hpmax = UnitHealth(unit), UnitHealthMax(unit)
    m.mark = GetRaidTargetIndex(unit)
    m.combat = UnitAffectingCombat(unit)
    m.seen = now
    if not m.token or string.find(unit, "^nameplate") or unit == "target" then
      if m.token ~= "target" or string.find(unit, "^nameplate") then m.token = unit end
    end
    local fresh = {}
    for i = 1, 40 do
      local name, icon, _, _, duration, expires, source = UnitDebuff(unit, i)
      if not name then break end
      local mine = source == "player" or source == "pet"
      if (mine and tracked[name]) or (cfg().shared == "1" and shared[name]) then
        local d = duration and duration > 0 and duration or (tracked[name] or shared[name])
        local e = expires and expires > 0 and expires or (m.debuffs[name] and m.debuffs[name].expires) or (now + d)
        fresh[name] = { icon = icon, duration = d, expires = e, mine = mine }
      end
    end
    m.debuffs = fresh
    return m
  end

  local tokens = {}
  local function Tokens()
    for i = table.getn(tokens), 1, -1 do tokens[i] = nil end
    for _, u in ipairs({ "target", "focus", "mouseover" }) do table.insert(tokens, u) end
    if C_NamePlate and C_NamePlate.GetNamePlates then
      for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
        if plate.namePlateUnitToken then table.insert(tokens, plate.namePlateUnitToken) end
      end
    end
    if IsInRaid() then
      for n = 1, GetNumGroupMembers() do table.insert(tokens, "raid" .. n .. "target") end
    else
      for n = 1, GetNumSubgroupMembers() do table.insert(tokens, "party" .. n .. "target") end
    end
    return tokens
  end

  -- [[ the combat log: debuffs on mobs that no unit names now ]]
  local log = CreateFrame("Frame")
  log:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
  log:SetScript("OnEvent", pfScript("OnEvent", function()
    local _, sub, _, sourceGUID, _, _, _, destGUID, destName, _, _, _, spellName = CombatLogGetCurrentEventInfo()
    if sub == "UNIT_DIED" or sub == "UNIT_DESTROYED" then
      mobs[destGUID or ""] = nil
      return
    end
    local mine = sourceGUID == UnitGUID("player") or sourceGUID == UnitGUID("pet")
    local duration = (mine and tracked[spellName]) or (cfg().shared == "1" and shared[spellName])
    if not duration or not destGUID then return end
    if sub == "SPELL_AURA_APPLIED" or sub == "SPELL_AURA_REFRESH" then
      local m = Mob(destGUID)
      m.name = m.name or destName
      m.seen = GetTime()
      local _, _, icon = GetSpellInfo(spellName)
      m.debuffs[spellName] = { icon = icon, duration = duration, expires = GetTime() + duration, mine = mine }
    elseif sub == "SPELL_AURA_REMOVED" and mobs[destGUID] then
      mobs[destGUID].debuffs[spellName] = nil
    end
  end))

  -- [[ the bars ]]
  local cursive = CreateFrame("Frame", "pfCursive", UIParent)
  pfUI.cursive = cursive
  cursive:SetFrameStrata("MEDIUM")
  cursive:SetPoint("CENTER", UIParent, "CENTER", 300, 0)
  cursive:SetClampedToScreen(true)
  cursive:SetWidth(200)
  cursive:SetHeight(20)
  UpdateMovable(cursive)
  cursive.bars = {}
  cursive.mobs = mobs

  local MAXBARS, MAXICONS = 20, 6
  local function Bar(i)
    if cursive.bars[i] then return cursive.bars[i] end
    local bar = CreateFrame("Frame", nil, cursive)
    bar.mark = bar:CreateTexture(nil, "ARTWORK")
    bar.mark:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
    bar.health = CreateFrame("StatusBar", nil, bar)
    bar.health:SetStatusBarTexture(pfUI.media["img:bar"])
    bar.health:SetStatusBarColor(.8, .15, .15, .9)
    bar.health:SetMinMaxValues(0, 1)
    CreateBackdrop(bar.health)
    bar.name = bar.health:CreateFontString(nil, "OVERLAY")
    bar.name:SetFont(pfUI.font_default, C.global.font_size, "OUTLINE")
    bar.name:SetPoint("LEFT", bar.health, "LEFT", 3, 0)
    bar.name:SetJustifyH("LEFT")
    bar.pct = bar.health:CreateFontString(nil, "OVERLAY")
    bar.pct:SetFont(pfUI.font_default, C.global.font_size, "OUTLINE")
    bar.pct:SetPoint("RIGHT", bar.health, "RIGHT", -3, 0)
    bar.name:SetPoint("RIGHT", bar.pct, "LEFT", -2, 0)
    bar.target = bar:CreateTexture(nil, "OVERLAY")
    bar.target:SetColorTexture(1, 1, 1, .9)
    bar.target:SetWidth(3)
    -- the next mob to curse: an outline in pfUI's accent colour round its health bar
    bar.next = CreateFrame("Frame", nil, bar)
    bar.next:SetPoint("TOPLEFT", bar.health, "TOPLEFT", -2, 2)
    bar.next:SetPoint("BOTTOMRIGHT", bar.health, "BOTTOMRIGHT", 2, -2)
    bar.next:SetBackdrop({ edgeFile = "Interface\\BUTTONS\\WHITE8X8", edgeSize = 2 })
    bar.next:SetBackdropBorderColor(.2, 1, .8, 1)
    bar.next:SetFrameLevel(bar.health:GetFrameLevel() + 4)
    bar.next:Hide()
    bar.icons = {}
    for j = 1, MAXICONS do
      local icon = CreateFrame("Frame", nil, bar)
      icon.tex = icon:CreateTexture(nil, "ARTWORK")
      icon.tex:SetAllPoints()
      icon.tex:SetTexCoord(.08, .92, .08, .92)
      icon.time = icon:CreateFontString(nil, "OVERLAY")
      icon.time:SetFont(pfUI.font_default, C.global.font_size, "OUTLINE")
      icon.time:SetPoint("CENTER", icon, "CENTER", 0, 0)
      CreateBackdrop(icon)
      bar.icons[j] = icon
    end
    bar:Hide()
    cursive.bars[i] = bar
    return bar
  end

  function cursive.Layout()
    local width, height = num("width", 180), num("height", 16)
    cursive:SetScale(num("scale", 1))
    cursive:SetWidth(height + width + MAXICONS * (height + 2) + 4)
    for i = 1, MAXBARS do
      local bar = Bar(i)
      bar:ClearAllPoints()
      if cfg().upwards == "1" then
        bar:SetPoint("BOTTOMLEFT", cursive, "BOTTOMLEFT", 0, (i - 1) * (height + 3))
      else
        bar:SetPoint("TOPLEFT", cursive, "TOPLEFT", 0, -(i - 1) * (height + 3))
      end
      bar:SetHeight(height)
      bar:SetWidth(height + width + 2)
      bar.mark:SetSize(height, height)
      bar.mark:SetPoint("LEFT", bar, "LEFT", 0, 0)
      bar.health:ClearAllPoints()
      bar.health:SetPoint("LEFT", bar.mark, "RIGHT", 2, 0)
      bar.health:SetSize(width, height)
      bar.target:ClearAllPoints()
      bar.target:SetPoint("TOPRIGHT", bar.mark, "TOPLEFT", -2, 0)
      bar.target:SetPoint("BOTTOMRIGHT", bar.mark, "BOTTOMLEFT", -2, 0)
      for j, icon in ipairs(bar.icons) do
        icon:SetSize(height, height)
        icon:ClearAllPoints()
        icon:SetPoint("LEFT", bar.health, "RIGHT", 3 + (j - 1) * (height + 2), 0)
      end
    end
    cursive:SetHeight(math.max(height, num("maxbars", 8) * (height + 3)))
  end

  -- [[ the click layer: one secure button per unit name ]]
  local CLICK_UNITS = { "target" }
  for i = 1, 40 do table.insert(CLICK_UNITS, "nameplate" .. i) end
  local clickers = {}
  local function Away(proxy)
    proxy:ClearAllPoints()
    proxy:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", -100, -100)
  end
  local function MakeClickers()
    for _, unit in ipairs(CLICK_UNITS) do
      local c = clickers[unit]
      if not c then
        local proxy = CreateFrame("Frame", nil, UIParent)
        proxy:SetSize(1, 1)
        Away(proxy)
        local button = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
        button:SetAllPoints(proxy)
        button:SetFrameStrata("HIGH")
        button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        button:SetAttribute("unit", unit)
        button:SetAttribute("type1", "target")
        -- (a frame with a unit attribute is the game's mouseover while the mouse is on it: a key bound
        -- to "/cast [@mouseover,harm] <spell>" casts on the bar under the mouse, as Cursive's hover did)
        c = { proxy = proxy, button = button }
        clickers[unit] = c
      end
      local spell = cfg().rightspell or ""
      if spell ~= "" then
        c.button:SetAttribute("type2", "spell")
        c.button:SetAttribute("spell2", spell)
      else
        c.button:SetAttribute("type2", nil)
      end
    end
  end
  cursive.clickers = clickers

  -- [[ the next mob to curse (Cursive's multicurse priorities) ]]
  -- 1.14 lets no addon cast or target by itself in combat: the mob multicurse would pick is marked
  -- on its bar instead (a click or a hover key casts on it, see the options)
  local MARKSCORE = {
    RAID_MARK = function(m) return m or 0 end,
    RAID_MARK_SQUARE = function(m)
      if m == 8 then return -1 elseif m == 7 then return 0 elseif not m then return -2 end
      return m
    end,
    INVERSE_RAID_MARK = function(m) return m and (9 - m) or -1 end,
  }
  local PRIORITIES = {
    HIGHEST_HP = function(a, b) return (a.hp or 0) > (b.hp or 0) end,
    LOWEST_HP = function(a, b) return (a.hp or 0) < (b.hp or 0) end,
  }
  for name, score in pairs(MARKSCORE) do
    PRIORITIES[name] = function(a, b)
      local sa, sb = score(a.mark), score(b.mark)
      if sa ~= sb then return sa > sb end
      return (a.hp or 0) > (b.hp or 0)
    end
  end
  PRIORITIES.HIGHEST_HP_RAID_MARK = PRIORITIES.RAID_MARK
  PRIORITIES.HIGHEST_HP_RAID_MARK_SQUARE = PRIORITIES.RAID_MARK_SQUARE
  PRIORITIES.HIGHEST_HP_INVERSE_RAID_MARK = PRIORITIES.INVERSE_RAID_MARK
  cursive.PRIORITIES = PRIORITIES

  local function NextMob(list)
    local spell = cfg().rightspell or ""
    if spell == "" or cfg().highlightnext ~= "1" then return end
    local best
    local better = PRIORITIES[cfg().priority or "HIGHEST_HP"] or PRIORITIES.HIGHEST_HP
    for _, m in ipairs(list) do
      if m.token and clickers[m.token] and not m.debuffs[spell]
        and (not IsSpellInRange or IsSpellInRange(spell, m.token) ~= 0) then
        if not best or better(m, best) then best = m end
      end
    end
    return best
  end

  -- [[ sounds: a resist, and a spell of yours about to run out (as Cursive's) ]]
  local warned = {}
  local function Sound(id) if id then PlaySound(id, "Master") end end
  local resist = CreateFrame("Frame")
  resist:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
  resist:SetScript("OnEvent", pfScript("OnEvent", function()
    if cfg().resistsound ~= "1" then return end
    local _, sub, _, sourceGUID, _, _, _, _, _, _, _, _, spellName, _, missType = CombatLogGetCurrentEventInfo()
    if sub == "SPELL_MISSED" and sourceGUID == UnitGUID("player") and tracked[spellName] then
      Sound(847) -- (igQuestFailed)
    end
  end))

  -- [[ refresh ]]
  local list = {}
  local placed = {}
  local function Refresh()
    if cursive.unlocked then return end
    local now = GetTime()
    for guid, m in pairs(mobs) do m.token = nil end
    for _, unit in ipairs(Tokens()) do ReadUnit(unit, now) end
    local targetGUID = UnitGUID("target")

    for i = table.getn(list), 1, -1 do list[i] = nil end
    for guid, m in pairs(mobs) do
      for name, d in pairs(m.debuffs) do
        if d.expires <= now then m.debuffs[name] = nil end
      end
      local active = next(m.debuffs) ~= nil
      if now - m.seen > 10 and not active then
        mobs[guid] = nil
      elseif not Ignored(m.name) and (active or m.combat or cfg().combatonly ~= "1" or guid == targetGUID) then
        table.insert(list, m)
      end
    end
    table.sort(list, function(a, b)
      if (a.mark or 0) ~= (b.mark or 0) then return (a.mark or 0) > (b.mark or 0) end
      if (a.hpmax or 0) ~= (b.hpmax or 0) then return (a.hpmax or 0) > (b.hpmax or 0) end
      return a.guid < b.guid
    end)

    local nextMob = NextMob(list)
    local nowPlaced = {}
    local maxbars = math.min(num("maxbars", 8), MAXBARS)
    for i = 1, MAXBARS do
      local bar = Bar(i)
      local m = i <= maxbars and list[i]
      if m then
        bar.name:SetText(m.name or "?")
        local pct = m.hpmax and m.hpmax > 0 and m.hp / m.hpmax or 1
        bar.health:SetValue(pct)
        bar.pct:SetText(math.ceil(pct * 100) .. "%")
        if m.mark then
          SetRaidTargetIconTexture(bar.mark, m.mark)
          bar.mark:Show()
        else
          bar.mark:Hide()
        end
        bar.target:SetShown(m.guid == targetGUID)
        bar.next:SetShown(m == nextMob)
        local j = 0
        for name, d in pairs(m.debuffs) do
          j = j + 1
          if j > MAXICONS then break end
          local icon = bar.icons[j]
          icon.tex:SetTexture(d.icon)
          local left = d.expires - now
          icon.time:SetText(left >= 10 and math.floor(left) or string.format("%.1f", left))
          icon.time:SetTextColor(left < 3 and 1 or 1, left < 3 and .3 or 1, left < 3 and .3 or 1)
          icon:SetAlpha(d.mine and 1 or .6)
          -- (a sound once when a spell of yours has three seconds left)
          if d.mine and cfg().expiresound == "1" and left < 3 then
            local key = m.guid .. name .. math.floor(d.expires)
            if not warned[key] then warned[key] = true Sound(8959) end
          end
          icon:Show()
        end
        for k = j + 1, MAXICONS do if bar.icons[k]:IsShown() then bar.icons[k]:Hide() end end
        -- (a mob with a unit name can be clicked: its secure button comes to this bar)
        local c = m.token and clickers[m.token]
        if c then
          c.proxy:ClearAllPoints()
          c.proxy:SetAllPoints(bar)
          nowPlaced[c] = true
        end
        bar:SetAlpha(c and 1 or .7)
        bar:Show()
      elseif bar:IsShown() then
        bar:Hide()
      end
    end
    for c in pairs(placed) do
      if not nowPlaced[c] then Away(c.proxy) end
    end
    placed = nowPlaced
  end
  cursive.Refresh = Refresh
  cursive.tracked = tracked
  cursive.MakeClickers = MakeClickers

  local updater = CreateFrame("Frame")
  updater:RegisterEvent("PLAYER_ENTERING_WORLD")
  updater:RegisterEvent("SPELLS_CHANGED")
  updater:RegisterEvent("PLAYER_REGEN_ENABLED")
  updater:SetScript("OnEvent", pfScript("OnEvent", function()
    if event == "PLAYER_REGEN_ENABLED" then
      -- (out of combat: mobs that are not fighting any more go, unless a debuff of yours is on them)
      Refresh()
      return
    end
    LoadSpells()
    cursive.Layout()
    pfUI.api.AfterCombat("cursive_clickers", MakeClickers)
  end))
  updater:SetScript("OnUpdate", pfScript("OnUpdate", function()
    this.wait = (this.wait or 0) - arg1
    if this.wait > 0 then return end
    this.wait = .1
    Refresh()
  end))

  if pfUI.unlock then
    pfUI.unlock:HookScript("OnShow", pfScript("OnShow", function()
      cursive.unlocked = true
      for c in pairs(placed) do Away(c.proxy) end
      placed = {}
      for i = 1, MAXBARS do Bar(i):Hide() end
    end))
    pfUI.unlock:HookScript("OnHide", pfScript("OnHide", function()
      cursive.unlocked = nil
      Refresh()
    end))
  end

  function cursive.UpdateConfig()
    LoadSpells()
    cursive.Layout()
    pfUI.api.AfterCombat("cursive_clickers", MakeClickers)
    Refresh()
  end

  _G.SLASH_PFCURSIVE1 = "/cursive"
  SlashCmdList.PFCURSIVE = function()
    if pfUI.gui then pfUI.gui:Show() pfUI.gui:OpenPage("combat.cursive") end
  end
end)
