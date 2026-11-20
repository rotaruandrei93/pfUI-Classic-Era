pfUI:RegisterModule("rinse", function ()
  -- Rinse (Otari98, Spit's version): a list of the group's debuffs you can remove, click a line to
  -- remove that debuff. Its lists of cures, debuffs it never shows, debuffs it shows first and the
  -- skip / priority lists by name are Rinse's.
  --
  -- On 1.14 an addon cannot cast by itself; a click on a secure button can, and a secure button's
  -- unit and spell cannot change in combat. So every unit Rinse may list (player, pet, party1-4,
  -- raid1-40, their pets, the target) has a secure button per cure spell, made out of combat and
  -- never changed, each anchored to a frame of its own (not secure). A line of the list that shows
  -- a unit's debuff puts that unit's frame for the cure on itself, and the secure button follows;
  -- the frames of units not listed sit off the screen. (Rinse's key binding picked the unit when the
  -- key was pressed: no key can change its unit in combat on 1.14, so the list is clicked.)
  local rawborder, border = GetBorderSize()
  local _, playerClass = UnitClass("player")

  local function cfg() return C.rinse end
  local function num(key, default) return tonumber(cfg()[key]) or default end

  -- the cures, by debuff type: the first one known is used (spell IDs: the client's own names)
  local CURES = {
    PALADIN = { Magic = { 4987 }, Poison = { 4987, 1152 }, Disease = { 4987, 1152 } },
    DRUID   = { Curse = { 2782 }, Poison = { 2893, 8946 } },
    PRIEST  = { Magic = { 527 }, Disease = { 552, 528 } },
    SHAMAN  = { Poison = { 526 }, Disease = { 2870 } },
    MAGE    = { Curse = { 475 } },
  }
  -- the Abolish buffs: a unit with one is left to it (Rinse's "ignore abolish")
  local ABOLISH = { Poison = 2893, Disease = 552 }

  -- debuffs never shown (removing them does harm or nothing; they keep others of their type from
  -- showing, as in Rinse), and debuffs shown first (Rinse's lists, by spell ID where the game has one)
  local BLACKLIST_NAMES = {
    "Curse of Recklessness", "Delusions of Jin'do", "Dread of Outland", "Curse of Legion", "Phase Shifted",
    "Unstable Mana", "Seed of Corruption", "Mutating Injection", "Sanctum Mind Decay", "Wyvern Sting",
    "Poison Mushroom", "Gastronomic Guilt",
  }
  local PRIORITY_NAMES = {
    "Tranquilizing Poison", "Wyrmkins Venom", "Slowing Poison", "Crippling Poison", "Mana Buildup",
    "Enveloped Flames", "Poison Charge", "Arcane Focus", "Freezing Chill", "Dominate Mind",
  }
  -- debuffs not worth showing (do not block others): world buffs that count as debuffs, ...
  local FILTER_NAMES = {
    "Icicles", "Arcane Overload", "Dreamless Sleep", "Greater Dreamless Sleep", "Songflower Serenade",
    "Mol'dar's Moxie", "Fengus' Ferocity", "Slip'kik's Savvy", "Thunderfury", "Magma Shackles",
  }
  local function Set(list) local t = {} for _, n in ipairs(list) do t[n] = true end return t end
  local BLACKLIST, PRIORITY, FILTER = Set(BLACKLIST_NAMES), Set(PRIORITY_NAMES), Set(FILTER_NAMES)

  local TYPECOLOR = {
    Magic = { .2, .6, 1 }, Curse = { .6, 0, 1 }, Disease = { .6, .4, 0 }, Poison = { 0, .6, 0 },
  }

  -- [[ the cures the player knows ]]
  local cures = {} -- [debuffType] = spell name
  local function UpdateCures()
    for k in pairs(cures) do cures[k] = nil end
    for debuffType, ids in pairs(CURES[playerClass] or {}) do
      for _, id in ipairs(ids) do
        local name = GetSpellInfo(id)
        -- (GetSpellInfo by name answers for spells in the spell book only)
        if name and GetSpellInfo(name) then cures[debuffType] = name break end
      end
    end
  end

  -- [[ the list ]]
  local rinse = CreateFrame("Frame", "pfRinse", UIParent)
  pfUI.rinse = rinse
  rinse:SetFrameStrata("MEDIUM")
  rinse:SetPoint("CENTER", UIParent, "CENTER", 0, 200)
  rinse:SetClampedToScreen(true)
  CreateBackdrop(rinse, nil, nil, .8)
  CreateBackdropShadow(rinse)
  UpdateMovable(rinse)
  rinse:Hide()

  rinse.title = rinse:CreateFontString(nil, "OVERLAY")
  rinse.title:SetFont(pfUI.font_default, C.global.font_size, "OUTLINE")
  rinse.title:SetPoint("TOPLEFT", rinse, "TOPLEFT", 4, -3)
  rinse.title:SetText("Rinse")
  rinse.title:SetTextColor(.2, 1, .8)

  local MAXROWS = 15
  rinse.rows = {}
  local function Row(i)
    if rinse.rows[i] then return rinse.rows[i] end
    local row = CreateFrame("Frame", nil, rinse)
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetPoint("LEFT", row, "LEFT", 1, 0)
    row.icon:SetTexCoord(.08, .92, .08, .92)
    row.text = row:CreateFontString(nil, "OVERLAY")
    row.text:SetFont(pfUI.font_default, C.global.font_size, "OUTLINE")
    row.text:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
    row.text:SetPoint("RIGHT", row, "RIGHT", -4, 0)
    row.text:SetJustifyH("LEFT")
    CreateBackdrop(row, nil, true)
    row:Hide()
    rinse.rows[i] = row
    return row
  end

  function rinse.Layout()
    local width, height, rows = num("width", 220), num("height", 18), math.min(num("buttons", 5), MAXROWS)
    local header = cfg().header == "1" and (C.global.font_size + 6) or 0
    rinse.title:SetShown(header > 0)
    rinse:SetWidth(width)
    rinse:SetScale(num("scale", 1))
    for i = 1, MAXROWS do
      local row = Row(i)
      row:ClearAllPoints()
      local offset = header + 2 + (i - 1) * (height + 2)
      if cfg().flip == "1" then
        row:SetPoint("BOTTOMLEFT", rinse, "BOTTOMLEFT", 2, offset)
      else
        row:SetPoint("TOPLEFT", rinse, "TOPLEFT", 2, -offset)
      end
      row:SetWidth(width - 4)
      row:SetHeight(height)
      row.icon:SetWidth(height - 2)
      row.icon:SetHeight(height - 2)
      if i > rows then row:Hide() end
    end
    rinse:SetHeight(header + 2 + rows * (height + 2))
  end

  -- [[ the click layer: a secure button per unit and cure, following its own frame ]]
  local UNITS = { "player", "pet", "target" }
  for i = 1, 4 do table.insert(UNITS, "party" .. i) table.insert(UNITS, "partypet" .. i) end
  for i = 1, 40 do table.insert(UNITS, "raid" .. i) table.insert(UNITS, "raidpet" .. i) end

  local clickers = {} -- [unit .. spell] = { proxy =, button = }
  local function Away(proxy)
    proxy:ClearAllPoints()
    proxy:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", -100, -100)
  end
  local function MakeClickers()
    for _, spell in pairs(cures) do
      for _, unit in ipairs(UNITS) do
        local key = unit .. "|" .. spell
        if not clickers[key] then
          local proxy = CreateFrame("Frame", nil, UIParent)
          proxy:SetSize(1, 1)
          Away(proxy)
          local button = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
          button:SetAllPoints(proxy)
          button:SetFrameStrata("HIGH")
          button:RegisterForClicks("LeftButtonUp")
          button:SetAttribute("unit", unit)
          button:SetAttribute("type1", "spell")
          button:SetAttribute("spell1", spell)
          clickers[key] = { proxy = proxy, button = button }
        end
      end
    end
  end

  -- [[ scanning ]]
  local function Names(text)
    local t = {}
    for name in string.gmatch(text or "", "[^,]+") do
      name = string.gsub(string.gsub(name, "^%s+", ""), "%s+$", "")
      if name ~= "" then t[name] = true end
    end
    return t
  end

  local function HasBuff(unit, spellID)
    local wanted = GetSpellInfo(spellID)
    if not wanted then return end
    for i = 1, 32 do
      local name = UnitBuff(unit, i)
      if not name then return end
      if name == wanted then return true end
    end
  end

  local found = {}
  local placed = {} -- the clickers' proxies put on a line now
  local function Scan()
    for i = table.getn(found), 1, -1 do found[i] = nil end
    if not next(cures) then return end
    local skip, prio = Names(cfg().skiplist), Names(cfg().priolist)
    local seen = {}
    for _, unit in ipairs(UNITS) do
      local isPet = string.find(unit, "pet") ~= nil
      if UnitExists(unit) and UnitIsFriend("player", unit) and not UnitIsDeadOrGhost(unit) and UnitIsVisible(unit)
        and not (isPet and cfg().pets ~= "1") and not (unit == "target" and UnitInParty("target"))
        and not (unit == "target" and cfg().target ~= "1") then
        local guid = UnitGUID(unit)
        local name = UnitName(unit)
        if guid and not seen[guid] and not skip[name or ""] then
          seen[guid] = true
          local blocked = {}
          local best
          for i = 1, 16 do
            local dname, icon, _, dtype = UnitDebuff(unit, i)
            if not dname then break end
            if dtype and BLACKLIST[dname] then blocked[dtype] = true end
            if dtype and cures[dtype] and not blocked[dtype] and not FILTER[dname]
              and cfg()["type_" .. string.lower(dtype)] ~= "0"
              and not (cfg().ignoreabolish == "1" and ABOLISH[dtype] and HasBuff(unit, ABOLISH[dtype])) then
              local score = (PRIORITY[dname] and 2 or 0) + (prio[name or ""] and 4 or 0)
              if not best or score > best.score then
                best = { unit = unit, name = name, debuff = dname, icon = icon, type = dtype, score = score,
                  spell = cures[dtype], class = select(2, UnitClass(unit)) }
              end
            end
          end
          if best and blocked[best.type] then best = nil end
          if best then
            best.range = IsSpellInRange(best.spell, unit) == 1 or unit == "player"
            table.insert(found, best)
          end
        end
      end
    end
    -- in range first, then by priority, then the group's order
    for i, f in ipairs(found) do f.order = i end
    table.sort(found, function(a, b)
      if a.range ~= b.range then return a.range end
      if a.score ~= b.score then return a.score > b.score end
      return a.order < b.order
    end)
  end

  local shownBefore = 0
  local function Refresh()
    if rinse.unlocked then return end
    Scan()
    local rows = math.min(num("buttons", 5), MAXROWS)
    local nowPlaced = {}
    local count = 0
    for i = 1, rows do
      local row = Row(i)
      local f = found[i]
      if f then
        count = count + 1
        local c = TYPECOLOR[f.type] or { .5, .5, .5 }
        row.bg:SetColorTexture(c[1], c[2], c[3], .6)
        row.icon:SetTexture(f.icon)
        local cc = RAID_CLASS_COLORS[f.class or ""] or { r = 1, g = 1, b = 1 }
        row.text:SetText(string.format("|cff%02x%02x%02x%s|r - %s", cc.r * 255, cc.g * 255, cc.b * 255, f.name or "?", f.debuff))
        row:SetAlpha(f.range and 1 or .4)
        row:Show()
        local clicker = clickers[f.unit .. "|" .. f.spell]
        if clicker then
          clicker.proxy:ClearAllPoints()
          clicker.proxy:SetAllPoints(row)
          nowPlaced[clicker] = true
        end
      else
        row:Hide()
      end
    end
    for clicker in pairs(placed) do
      if not nowPlaced[clicker] then Away(clicker.proxy) end
    end
    placed = nowPlaced
    if count > 0 then
      rinse:Show()
      if count > shownBefore and cfg().sound == "1" then PlaySound(SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959, "Master") end
    elseif not rinse.unlocked then
      rinse:Hide()
    end
    shownBefore = count
  end
  rinse.Refresh = Refresh
  rinse.Scan = Scan
  rinse.found = found
  rinse.clickers = clickers
  rinse.cures = cures
  rinse.MakeClickers = MakeClickers

  -- [[ events ]]
  local function Setup()
    UpdateCures()
    rinse.Layout()
    pfUI.api.AfterCombat("rinse_clickers", MakeClickers)
    Refresh()
  end

  local events = CreateFrame("Frame")
  events:RegisterEvent("PLAYER_ENTERING_WORLD")
  events:RegisterEvent("SPELLS_CHANGED")
  events:RegisterEvent("LEARNED_SPELL_IN_TAB")
  events:RegisterEvent("GROUP_ROSTER_UPDATE")
  events:RegisterEvent("UNIT_AURA")
  events:RegisterEvent("PLAYER_TARGET_CHANGED")
  events:SetScript("OnEvent", pfScript("OnEvent", function()
    if event == "UNIT_AURA" or event == "PLAYER_TARGET_CHANGED" or event == "GROUP_ROSTER_UPDATE" then
      events.dirty = true
    else
      Setup()
    end
  end))
  -- (debuffs change many times a second in a raid: one refresh per tenth of a second, as Rinse)
  events:SetScript("OnUpdate", pfScript("OnUpdate", function()
    this.wait = (this.wait or 0) - arg1
    if this.wait > 0 then return end
    this.wait = .1
    -- (range changes without an event: every half second at least)
    this.range = (this.range or 0) - .1
    if this.dirty or this.range <= 0 then
      this.dirty = nil
      this.range = .5
      Refresh()
    end
  end))

  -- unlock mode: the list shows as a placeholder to move it
  if pfUI.unlock then
    pfUI.unlock:HookScript("OnShow", pfScript("OnShow", function()
      rinse.unlocked = true
      rinse:Show()
    end))
    pfUI.unlock:HookScript("OnHide", pfScript("OnHide", function()
      rinse.unlocked = nil
      Refresh()
    end))
  end

  function rinse.UpdateConfig()
    rinse.Layout()
    Refresh()
  end

  _G.SLASH_PFRINSE1 = "/rinse"
  SlashCmdList.PFRINSE = function()
    if pfUI.gui then pfUI.gui:Show() pfUI.gui:OpenPage("combat.rinse") end
  end
end)
