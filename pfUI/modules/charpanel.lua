-- Character panel: enchants beside the equipment slots and a stats panel beside the character window.
--
-- From two 1.12 addons, rebuilt for the 1.14 client inside pfUI's rules:
--  * Better Character Panel (Walter Bennet, rotaruandrei93; public domain): the enchant of each item
--    next to its slot on the character and inspect windows, the weapon's temporary enchant, and a mark
--    on items that could be enchanted but are not. Its enchant database and translations are kept as
--    data (charpanel_data.lua, made by tools/charpanel_data.py).
--  * Better Character Stats (moh, Bennylava, Lexie, Spit, Pepopo, MarcelineVQ; USS Enterprise
--    edition): the stats the game's window does not show (hit, crit, spell power by school, mana
--    regeneration, avoidance, the numbers against a level 63 boss), in categories.
--
-- What changed for 1.14: the 1.12 addons replaced the game's character window functions
-- (CharacterFrame_OnShow, PaperDollFrame_OnShow, ...) and needed the Nampower DLL to read items, and
-- the stats addon read most numbers out of item, talent and buff tooltips. Here nothing of Blizzard's
-- is replaced (hooks only), items are read from their links and GetItemInfo, the temporary enchant
-- from GetWeaponEnchantInfo, and the stats from the client's own functions (GetCritChance,
-- GetSpellBonusDamage, GetHitModifier, ...), which also count talents and buffs.
pfUI:RegisterModule("charpanel", function ()
  if not pfUI_Compat114 then return end
  local data = pfUI.charpanel_data
  if not data then return end
  -- the 1.12 addons themselves (loaded as out of date AddOns) would draw on the same windows
  if IsAddOnLoaded("BetterCharacterPanel") or IsAddOnLoaded("BetterCharacterStats") then return end

  -- (the settings are read where they are used: C.charpanel is the live table)
  local BS = data.Slot

  pfUI.charpanel = pfUI.charpanel or {}
  local charpanel = pfUI.charpanel

  -- [[ items ]] ----------------------------------------------------------------------------------

  -- the equipped item as Nampower's GetEquippedItem gave it, from the 1.14 link and item info:
  -- itemId, permanentEnchantId, quality, level, class / subclass, equip location. Nil while the
  -- client has not loaded the item's data yet (GET_ITEM_INFO_RECEIVED refreshes the slots then).
  local function ItemInfo(unit, slot)
    local link = GetInventoryItemLink(unit, slot)
    if not link then return nil end
    local itemId, enchantId = link:match("item:(%d+):(%-?%d*)")
    itemId = tonumber(itemId)
    if not itemId then return nil end
    local _, _, quality, level, _, _, _, _, equipLoc, _, _, classId, subclassId = GetItemInfo(link)
    return {
      itemId = itemId,
      permanentEnchantId = tonumber(enchantId) or 0,
      quality = quality, level = level, equipLoc = equipLoc,
      class = classId, subclass = subclassId,
      complete = quality ~= nil,
    }
  end
  charpanel.ItemInfo = ItemInfo

  -- the weapons' temporary enchants (the player's only: the client tells nothing about another
  -- player's). 1.14 returns four values per weapon: has, time left, charges, enchant ID.
  local function TempEnchantId(unit, slot)
    if not UnitIsUnit(unit, "player") then return nil end
    local info = { GetWeaponEnchantInfo() }
    local index = slot == BS.MainHand and 0 or slot == BS.OffHand and 1 or slot == BS.Range and 2
    if not index or not info[index * 4 + 1] then return nil end
    return info[index * 4 + 4]
  end

  -- [ which slots could carry a permanent enchant ] (BetterCharacterPanel's rules)
  local slotRules = {
    [BS.Head] = { data.HeadPermanentEnchants },
    [BS.Neck] = { data.NeckPermanentEnchants },
    [BS.Shoulder] = { data.ShoulderPermanentEnchants },
    [BS.Chest] = { data.ChestPermanentEnchants },
    [BS.Belt] = { data.BeltPermanentEnchants },
    [BS.Legs] = { data.LegsPermanentEnchants },
    [BS.Feet] = { data.FeetPermanentEnchants },
    [BS.Wrist] = { data.WristPermanentEnchants },
    [BS.Hands] = { data.HandsPermanentEnchants },
    [BS.Finger1] = { data.FingerPermanentEnchants },
    [BS.Finger2] = { data.FingerPermanentEnchants },
    [BS.Cloak] = { data.CloakPermanentEnchants },
    [BS.MainHand] = { data.OneHandedPermanentEnchants, data.TwoHandedPermanentEnchants },
    [BS.OffHand] = { data.OneHandedPermanentEnchants },
    [BS.Range] = { data.RangedPermanentEnchants },
  }

  -- the phases a realm has opened (the database knows Turtle WoW's realms; elsewhere enchants that
  -- belong to a later phase are not expected)
  local realmPhases = {
    ["Nordanaar"] = data.PhaseTWOWNordanaar, ["Tel'Abim"] = data.PhaseTWOWTelAbim,
    ["Ambershire"] = data.PhaseTWOWAmbershire, ["Eversong Wilds"] = data.PhaseTWOWEversongWilds,
  }
  local missingCache = {}

  -- true when the item could carry a permanent enchant and has none
  local function IsMissingEnchant(slot, item)
    if not item or not item.complete or item.permanentEnchantId ~= 0 then return false end
    local rules = slotRules[slot]
    if not rules then return false end
    local key = slot .. ":" .. item.itemId
    if missingCache[key] ~= nil then return missingCache[key] end

    -- Turtle WoW's own enchants count on a Turtle WoW server (IsTurtleServer); its phases are known
    -- for Turtle WoW's realms, and taken as all open on the other Turtle WoW servers
    local turtle = IsTurtleServer()
    local phases = realmPhases[GetRealmName() or ""]
    local subclass = item.subclass
    -- (the database shares one number range for weapons and armour: armour types are +100)
    if item.class == 4 and subclass then subclass = subclass + 100 end
    local level = item.level or 0

    local result = false
    for _, list in ipairs(rules) do
      for _, rule in pairs(list) do
        local types, levelReq, phase, turtleOnly = rule[1], rule[2], rule[3], rule[4]
        local phaseOpen = not phase or (phases and phases[phase]) or (turtle and not phases)
        if (not turtleOnly or turtle) and phaseOpen and level >= (levelReq or 0) then
          local typeOk = not types or #types == 0
          if not typeOk then
            for _, t in ipairs(types) do
              if t == subclass then typeOk = true break end
            end
          end
          if typeOk then result = true break end
        end
      end
      if result then break end
    end
    missingCache[key] = result
    return result
  end
  charpanel.IsMissingEnchant = IsMissingEnchant

  -- the enchant texts of a slot: permanent (green) and temporary (yellow), and whether to mark it
  local function EnchantTexts(unit, slot, inspect)
    local item = ItemInfo(unit, slot)
    if not item then return "", "", false, true end
    local perm, temp, missing = "", "", false
    local showPerm = C.charpanel[inspect and "inspect_perm" or "perm"] == "1"
    -- (another player's temporary enchants are not sent to the client: the character window only)
    local showTemp = not inspect and C.charpanel.temp == "1"

    if item.permanentEnchantId ~= 0 then
      if showPerm then
        local entry = data.PermanentEnchants[item.permanentEnchantId]
        perm = "|cff44ee44" .. (entry and entry[2] or T["Enchanted"]) .. "|r"
      end
    elseif C.charpanel.missing == "1" and item.quality and item.quality >= (tonumber(C.charpanel.missing_quality) or 3)
      and (C.charpanel.missing_level60 ~= "1" or (UnitLevel(unit) or 0) >= 60) then
      missing = IsMissingEnchant(slot, item)
    end

    local tempId = showTemp and TempEnchantId(unit, slot)
    if tempId and tempId ~= 0 then
      local entry = data.TemporaryEnchants[tempId]
      temp = "|cffffff44" .. (entry and entry[2] or T["Temporary Enchant"]) .. "|r"
    end
    return perm, temp, missing, item.complete
  end
  charpanel.EnchantTexts = EnchantTexts

  -- [[ slot texts ]] -----------------------------------------------------------------------------

  -- where the texts go: beside the left column, beside the right column, and around the weapons
  -- (main hand: left of it; off hand: above and below; ranged: right of the ammo slot)
  local layout = {
    [BS.Head] = "left", [BS.Neck] = "left", [BS.Shoulder] = "left", [BS.Cloak] = "left",
    [BS.Chest] = "left", [BS.Shirt] = "left", [BS.Tabard] = "left", [BS.Wrist] = "left",
    [BS.Hands] = "right", [BS.Belt] = "right", [BS.Legs] = "right", [BS.Feet] = "right",
    [BS.Finger1] = "right", [BS.Finger2] = "right", [BS.Trinket1] = "right", [BS.Trinket2] = "right",
    [BS.MainHand] = "mainhand", [BS.OffHand] = "offhand", [BS.Range] = "ranged",
  }
  local slotNames = {
    [1] = "HeadSlot", [2] = "NeckSlot", [3] = "ShoulderSlot", [4] = "ShirtSlot", [5] = "ChestSlot",
    [6] = "WaistSlot", [7] = "LegsSlot", [8] = "FeetSlot", [9] = "WristSlot", [10] = "HandsSlot",
    [11] = "Finger0Slot", [12] = "Finger1Slot", [13] = "Trinket0Slot", [14] = "Trinket1Slot",
    [15] = "BackSlot", [16] = "MainHandSlot", [17] = "SecondaryHandSlot", [18] = "RangedSlot",
    [19] = "TabardSlot",
  }
  charpanel.slotNames = slotNames

  -- the texts of each slot button, kept here (nothing is written onto Blizzard's buttons)
  local overlays = setmetatable({}, { __mode = "k" })
  charpanel.overlays = overlays

  local function Overlay(button, slot, prefix)
    local o = overlays[button]
    if o then return o end
    o = CreateFrame("Frame", nil, button)
    o:SetAllPoints(button)
    o:SetFrameLevel(button:GetFrameLevel() + 3)
    local size = tonumber(C.charpanel.font_size) or 10
    o.perm = o:CreateFontString(nil, "OVERLAY")
    o.temp = o:CreateFontString(nil, "OVERLAY")
    for _, fs in ipairs({ o.perm, o.temp }) do
      fs:SetFont(pfUI.font_default, size, "OUTLINE")
      fs:SetWordWrap(false)
      fs:SetWidth(90)
    end
    -- the mark of a missing enchant: a red bar on the slot's outer side
    o.missing = o:CreateTexture(nil, "OVERLAY")
    o.missing:SetColorTexture(1, .15, .15, .9)
    o.missing:SetSize(3, button:GetHeight() > 0 and button:GetHeight() or 37)
    o.missing:Hide()

    local side = layout[slot] or "left"
    if side == "left" then
      o.perm:SetPoint("LEFT", button, "RIGHT", 4, 6); o.perm:SetJustifyH("LEFT")
      o.temp:SetPoint("LEFT", button, "RIGHT", 4, -6); o.temp:SetJustifyH("LEFT")
      o.missing:SetPoint("RIGHT", button, "LEFT", -1, 0)
    elseif side == "right" then
      o.perm:SetPoint("RIGHT", button, "LEFT", -4, 6); o.perm:SetJustifyH("RIGHT")
      o.temp:SetPoint("RIGHT", button, "LEFT", -4, -6); o.temp:SetJustifyH("RIGHT")
      o.missing:SetPoint("LEFT", button, "RIGHT", 1, 0)
    elseif side == "mainhand" then
      o.perm:SetWidth(56); o.temp:SetWidth(56)
      o.perm:SetPoint("BOTTOMRIGHT", button, "LEFT", -4, 1); o.perm:SetJustifyH("RIGHT")
      o.temp:SetPoint("TOPRIGHT", button, "LEFT", -4, -1); o.temp:SetJustifyH("RIGHT")
      o.missing:SetPoint("RIGHT", button, "LEFT", -1, 0)
    elseif side == "offhand" then
      o.perm:SetWidth(120); o.temp:SetWidth(120)
      o.perm:SetPoint("BOTTOM", button, "TOP", 0, 3); o.perm:SetJustifyH("CENTER")
      o.temp:SetPoint("TOP", button, "BOTTOM", 0, -3); o.temp:SetJustifyH("CENTER")
      o.missing:SetPoint("RIGHT", button, "LEFT", -1, 0)
    else -- ranged: right of the ammo slot when there is one
      local ammo = _G[prefix .. "AmmoSlot"]
      local anchor = ammo and ammo:IsShown() and ammo or button
      o.perm:SetWidth(64); o.temp:SetWidth(64)
      o.perm:SetPoint("BOTTOMLEFT", anchor, "RIGHT", 4, 1); o.perm:SetJustifyH("LEFT")
      o.temp:SetPoint("TOPLEFT", anchor, "RIGHT", 4, -1); o.temp:SetJustifyH("LEFT")
      o.missing:SetPoint("LEFT", button, "RIGHT", 1, 0)
    end
    overlays[button] = o
    return o
  end

  -- the items whose data had not arrived yet: the slots are drawn again when one of them arrives.
  -- (Any item's data arriving, for any addon, redrew all slots, which asked for the missing item
  -- again: an item the game cannot load (one the server has and the client does not) did that every
  -- frame while the window was open. An item the game says it cannot load is not waited for again.)
  local waiting = {}
  local gaveUp = {}
  local function UpdateSlot(button, unit, slot, prefix, inspect)
    if not button or not slot or not slotNames[slot] then return end
    local o = Overlay(button, slot, prefix)
    if not unit or not UnitExists(unit) then
      o.perm:SetText(""); o.temp:SetText(""); o.missing:Hide()
      return
    end
    local perm, temp, missing, complete = EnchantTexts(unit, slot, inspect)
    o.perm:SetText(perm)
    o.temp:SetText(temp)
    o.missing:SetShown(missing)
    if not complete then
      local id = GetInventoryItemID and GetInventoryItemID(unit, slot)
      if id and not gaveUp[id] then waiting[id] = true end
    end
  end

  local function UpdateAll(prefix, unit, inspect)
    for slot, name in pairs(slotNames) do
      local button = _G[prefix .. name]
      if button then UpdateSlot(button, unit, slot, prefix, inspect) end
    end
  end

  local function InspectUnit()
    return InspectFrame and InspectFrame:IsShown() and InspectFrame.unit or nil
  end

  local function RefreshVisible()
    for id in pairs(waiting) do waiting[id] = nil end
    if PaperDollFrame and PaperDollFrame:IsVisible() then UpdateAll("Character", "player") end
    local unit = InspectUnit()
    if unit and C.charpanel.inspect_enchants == "1" then UpdateAll("Inspect", unit, true) end
  end
  charpanel.RefreshVisible = RefreshVisible

  -- the character window: every slot Blizzard updates, and all of them when the window opens
  if C.charpanel.enchants == "1" then
    hooksecurefunc("PaperDollItemSlotButton_Update", function(button)
      button = button or this
      if button and button:GetParent() == PaperDollFrame then
        UpdateSlot(button, "player", button:GetID(), "Character")
      end
    end)
    PaperDollFrame:HookScript("OnShow", pfScript("OnShow", function() UpdateAll("Character", "player") end))
  end

  -- the inspect window (Blizzard_InspectUI loads when first used)
  if C.charpanel.inspect_enchants == "1" then
    HookAddon("Blizzard_InspectUI", function()
      if _G.InspectPaperDollItemSlotButton_Update then
        hooksecurefunc("InspectPaperDollItemSlotButton_Update", function(button)
          button = button or this
          local unit = InspectUnit()
          if button and unit then UpdateSlot(button, unit, button:GetID(), "Inspect", true) end
        end)
      end
      if InspectPaperDollFrame then
        InspectPaperDollFrame:HookScript("OnShow", pfScript("OnShow", function()
          local unit = InspectUnit()
          if unit then UpdateAll("Inspect", unit, true) end
        end))
      end
    end)
  end

  -- temporary enchants come and go without an item update; item data arrives late on a fresh login
  local events = CreateFrame("Frame")
  events:RegisterEvent("UNIT_INVENTORY_CHANGED")
  events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
  events:RegisterEvent("PLAYER_LEVEL_UP")
  -- (an inspected player's items, with their enchants, are complete once the game says so)
  events:RegisterEvent("INSPECT_READY")
  events:SetScript("OnEvent", pfScript("OnEvent", function(_, event, unit, success)
    if event == "GET_ITEM_INFO_RECEIVED" then
      -- (unit is the item's ID here)
      if not waiting[unit] then return end
      waiting[unit] = nil
      if success == false then gaveUp[unit] = true return end
    end
    if event == "INSPECT_READY" then
      local iu = InspectUnit()
      if iu and _G.InspectPaperDollFrame and InspectPaperDollFrame:IsVisible() then UpdateAll("Inspect", iu, true) end
      return
    end
    if event == "UNIT_INVENTORY_CHANGED" and unit ~= "player" and unit ~= InspectUnit() then return end
    RefreshVisible()
  end))

  -- [[ stats panel ]] -----------------------------------------------------------------------------
  if C.charpanel.stats ~= "1" then return end

  local function pct(v) return format("%.2f%%", v or 0) end

  local function MainSkill()
    local base, mod, offBase, offMod = UnitAttackBothHands("player")
    return (base or 0) + (mod or 0), (offBase or 0) + (offMod or 0)
  end

  local function DualWield()
    local off = GetInventoryItemLink("player", BS.OffHand)
    if not off then return false end
    local _, _, _, _, _, _, _, _, equipLoc = GetItemInfo(off)
    return equipLoc == "INVTYPE_WEAPON" or equipLoc == "INVTYPE_WEAPONOFFHAND"
  end

  -- [ against a level 63 boss ] (Better Character Stats' formulas: Turtle WoW's on a Turtle WoW
  -- server, the 1.12 game's elsewhere)
  local function MissChance(skill, dual)
    local diff = skill - 315
    local hit = GetHitModifier() or 0
    local miss
    if IsTurtleServer() then
      miss = 5 - diff * 0.2 - hit
    else
      miss = diff < -10 and 5 - diff * 0.2 or 5 - diff * 0.1
      if diff < -10 and hit > 0 then hit = hit - 1 end
      miss = miss - hit
    end
    miss = miss + (dual and 19 or 0)
    return math.max(0, math.min(miss, 60))
  end
  local function GlanceReduction(skill)
    -- (Better Character Stats gives the damage a glancing blow keeps; shown here as the damage lost)
    -- (kept between 0 and 100: below level 60 the weapon skill is far from the formulas' range, and
    -- Turtle WoW's gave -619% at level 1)
    -- (Turtle WoW's formula holds from 300 skill; below it the game's own, which has floors:
    -- Turtle's gave "-100%" at level 1, all damage lost)
    if IsTurtleServer() and skill >= 300 then
      return math.max(0, math.min(100, 100 - (65 + (skill - 300) * 2)))
    end
    local diff = 315 - skill
    local low = math.max(math.min(1.3 - 0.05 * diff, 0.91), 0.01)
    local high = math.max(math.min(1.2 - 0.03 * diff, 0.99), 0.2)
    return math.max(0, math.min(100, 100 - 100 * ((high - low) / 2 + low)))
  end
  local function BossDodge(skill) return math.max(5 + (315 - skill) * 0.1, 0) end
  local function CritCap(skill, dual)
    return math.max(0, math.min(100, 100 - MissChance(skill, dual) - 40 - BossDodge(skill)))
  end
  local function Avoidance(levelDiff)
    local base, mod = UnitDefense("player")
    local miss = 5 + ((base or 0) + (mod or 0) - UnitLevel("player") * 5) * 0.04
    local cut = 5 * levelDiff * 0.04
    local total = miss
    for _, v in ipairs({ GetDodgeChance() or 0, GetParryChance() or 0, GetBlockChance() or 0 }) do
      total = total + math.max(0, v - cut)
    end
    return math.max(0, total), cut
  end
  charpanel.MissChance, charpanel.CritCap, charpanel.Avoidance = MissChance, CritCap, Avoidance

  local schools = { { 7, 6 }, { 3, 2 }, { 5, 4 }, { 2, 1 }, { 4, 3 }, { 6, 5 } } -- {client school, SPELL_SCHOOLn_CAP}

  local function Stat(i)
    local _, value, pos, neg = UnitStat("player", i)
    local color = (neg or 0) < 0 and "|cffff5050" or (pos or 0) > 0 and "|cff50ff50" or ""
    return _G["SPELL_STAT" .. i .. "_NAME"], color .. (value or 0)
  end

  -- each category: a title and its rows { label, value, tooltip }; a row returning nil is left out
  local categories = {
    { key = "base", title = T["Base Stats"], rows = {
      function() return Stat(1) end, function() return Stat(2) end, function() return Stat(3) end,
      function() return Stat(4) end, function() return Stat(5) end,
      function()
        local _, armor = UnitArmor("player")
        local level = UnitLevel("player")
        return ARMOR, armor, format(T["Reduces physical damage from a level %d attacker by %s"],
          level, pct(100 * armor / (armor + 400 + 85 * level)))
      end,
    } },
    { key = "melee", title = T["Melee"], rows = {
      function()
        local main, off = MainSkill()
        return T["Weapon Skill"], DualWield() and (main .. " | " .. off) or main
      end,
      function()
        local lo, hi, offLo, offHi = UnitDamage("player")
        local text = format("%d - %d", lo or 0, hi or 0)
        if DualWield() and offLo then text = text .. format(" | %d - %d", offLo, offHi) end
        return DAMAGE, text
      end,
      function()
        local main, off = UnitAttackSpeed("player")
        return SPEED, off and format("%.2f | %.2f", main, off) or format("%.2f", main or 0)
      end,
      function()
        local base, pos, neg = UnitAttackPower("player")
        return T["Attack Power"], (base or 0) + (pos or 0) + (neg or 0)
      end,
      function() return T["Hit"], pct(GetHitModifier()) end,
      function() return T["Crit"], pct(GetCritChance()) end,
    } },
    { key = "meleeboss", title = T["Melee vs. Boss"], rows = {
      function()
        local main, off = MainSkill()
        local dual = DualWield()
        return T["Miss"], dual and (pct(MissChance(main, true)) .. " | " .. pct(MissChance(off, true))) or pct(MissChance(main)),
          T["Chance to miss a level 63 boss (dual wield: +19%)"]
      end,
      function()
        local main = MainSkill()
        return T["Dodged"], pct(BossDodge(main)), T["Chance that a level 63 boss dodges"]
      end,
      function()
        local main = MainSkill()
        return T["Glancing"], "-" .. format("%.1f%%", GlanceReduction(main)), T["Damage lost on a glancing blow against a level 63 boss (40% of hits)"]
      end,
      function()
        local main = MainSkill()
        return T["Crit Cap"], pct(CritCap(main, DualWield())), T["The most crit that counts against a level 63 boss"]
      end,
      function()
        local main = MainSkill()
        return T["Crit vs. Boss"], pct(math.min((GetCritChance() or 0) - 3, CritCap(main, DualWield()))),
          T["Your crit against a level 63 boss: 3% less, up to the crit cap"]
      end,
    } },
    { key = "ranged", title = T["Ranged"], rows = {
      function()
        if not GetInventoryItemLink("player", BS.Range) then return nil end
        local base, mod = UnitRangedAttack("player")
        return T["Weapon Skill"], (base or 0) + (mod or 0)
      end,
      function()
        if not GetInventoryItemLink("player", BS.Range) then return nil end
        local speed, lo, hi = UnitRangedDamage("player")
        return DAMAGE, format("%d - %d", lo or 0, hi or 0), nil, speed
      end,
      function()
        if not GetInventoryItemLink("player", BS.Range) then return nil end
        local speed = UnitRangedDamage("player")
        return SPEED, format("%.2f", speed or 0)
      end,
      function()
        if not GetInventoryItemLink("player", BS.Range) then return nil end
        local base, pos, neg = UnitRangedAttackPower("player")
        return T["Attack Power"], (base or 0) + (pos or 0) + (neg or 0)
      end,
      function()
        if not GetInventoryItemLink("player", BS.Range) then return nil end
        return T["Crit"], pct(GetRangedCritChance())
      end,
    } },
    { key = "spell", title = T["Spell"], rows = {
      function()
        local best = 0
        for _, s in ipairs(schools) do best = math.max(best, GetSpellBonusDamage(s[1]) or 0) end
        return T["Spell Power"], best
      end,
      function() return T["Healing"], GetSpellBonusHealing() or 0 end,
      function() return T["Hit"], pct(GetSpellHitModifier()) end,
      function()
        local best = 0
        for _, s in ipairs(schools) do best = math.max(best, GetSpellCritChance(s[1]) or 0) end
        return T["Crit"], pct(best)
      end,
      function()
        if UnitPowerType("player") ~= 0 then return nil end
        local base, casting = GetManaRegen()
        return T["Mana Regen"], format("%d | %d", (base or 0) * 5, (casting or 0) * 5),
          T["Mana every 5 seconds: not casting | while casting"]
      end,
      function()
        local pen = GetSpellPenetration and GetSpellPenetration() or 0
        if pen == 0 then return nil end
        return T["Spell Penetration"], pen
      end,
    } },
    { key = "schools", title = T["Spell Schools"], rows = {} },
    { key = "defense", title = DEFENSE, rows = {
      function() local _, armor = UnitArmor("player"); return ARMOR, armor end,
      function() local base, mod = UnitDefense("player"); return DEFENSE, (base or 0) + (mod or 0) end,
      function() return DODGE, pct(GetDodgeChance()) end,
      function() return PARRY, pct(GetParryChance()) end,
      function() return BLOCK, pct(GetBlockChance()) end,
      function()
        local value = GetShieldBlock and GetShieldBlock() or 0
        if value == 0 then return nil end
        return T["Block Value"], value
      end,
      function() return T["Avoidance"], pct((Avoidance(0))), T["Miss, dodge, parry and block together"] end,
    } },
    { key = "defenseboss", title = T["Defense vs. Boss"], rows = {
      function() return DODGE, pct(math.max(0, (GetDodgeChance() or 0) - 0.6)) end,
      function() return PARRY, pct(math.max(0, (GetParryChance() or 0) - 0.6)) end,
      function() return BLOCK, pct(math.max(0, (GetBlockChance() or 0) - 0.6)) end,
      function() return T["Avoidance"], pct((Avoidance(3))), T["Against a level 63 boss: dodge, parry and block 0.6% lower each"] end,
    } },
  }
  for _, s in ipairs(schools) do
    table.insert(categories[6].rows, function()
      return _G["SPELL_SCHOOL" .. s[2] .. "_CAP"], GetSpellBonusDamage(s[1]) or 0,
        format(T["Critical strike chance: %s"], pct(GetSpellCritChance(s[1])))
    end)
  end
  charpanel.categories = categories

  -- [ the panel ]: right of the character window, shown with its Character tab
  local rawborder, border = GetBorderSize()
  local panel = CreateFrame("Frame", "pfCharacterStatsPanel", PaperDollFrame)
  panel:SetWidth(tonumber(C.charpanel.stats_width) or 180)
  -- (no border of its own and no line: it is part of the character window, inside the window's border)
  charpanel.panel = panel


  -- resistances: five icons with their values across the top
  -- (the game's order and icons: arcane, fire, nature, frost, shadow; the crops of pfUI's character
  -- skin; resIndex is UnitResistance's index for each)
  local resCoords = {
    { 0.21875, 0.78125, 0.25, 0.3203125 }, { 0.21875, 0.78125, 0.0234375, 0.09375 },
    { 0.21875, 0.78125, 0.13671875, 0.20703125 }, { 0.21875, 0.78125, 0.36328125, 0.43359375 },
    { 0.21875, 0.78125, 0.4765625, 0.546875 },
  }
  local resIndex = { 6, 2, 3, 4, 5 }
  local resRow = CreateFrame("Frame", nil, panel)
  resRow:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, -6)
  -- (clear of the window's close button, at the border's top right corner beside it)
  resRow:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -6, -6)
  resRow:SetHeight(24)
  charpanel.resRow = resRow
  resRow.icons = {}
  for i = 1, 5 do
    local f = CreateFrame("Frame", nil, resRow)
    f:SetSize(24, 24)
    CreateBackdrop(f, nil, true)
    f.tex = f:CreateTexture(nil, "ARTWORK")
    SetAllPointsOffset(f.tex, f, 2)
    f.tex:SetTexture("Interface\\PaperDollInfoFrame\\UI-Character-ResistanceIcons")
    f.tex:SetTexCoord(unpack(resCoords[i]))
    f.text = f:CreateFontString(nil, "OVERLAY")
    f.text:SetFont(pfUI.font_default, 11, "OUTLINE")
    f.text:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 2)
    f:EnableMouse(true)
    f:SetScript("OnEnter", pfScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(_G["RESISTANCE" .. resIndex[i] .. "_NAME"] or "", 1, 1, 1)
      GameTooltip:Show()
    end))
    f:SetScript("OnLeave", pfScript("OnLeave", function() GameTooltip:Hide() end))
    resRow.icons[i] = f
  end
  -- (close together, 6 px apart, centred over the cards under them -- the cards are the scroll
  -- frame's width less its bar; spread over the whole row they reached the close button)
  local function PlaceResistances()
    local gap = 6
    local group = 5 * 24 + 4 * gap
    local scrollW = (panel:GetWidth() or 180) - 6 - 4
    local cards = scrollW - 7 - 6
    local x = 6 + 1 + (cards - group) / 2
    for i, f in ipairs(resRow.icons) do
      f:ClearAllPoints()
      f:SetPoint("TOPLEFT", panel, "TOPLEFT", x + (i - 1) * (24 + gap), -6)
    end
  end
  PlaceResistances()
  resRow:SetScript("OnSizeChanged", pfScript("OnSizeChanged", PlaceResistances))
  panel:HookScript("OnSizeChanged", pfScript("OnSizeChanged", PlaceResistances))

  -- the categories: pfUI's scroll frame (the config window's: it glides, slim bar)
  local scroll = CreateFrame("ScrollFrame", nil, panel, "pfUIScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", resRow, "BOTTOMLEFT", 0, -8)
  scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -4, 6)
  local content = scroll.Content
  charpanel.scroll = scroll
  -- (the bar over the cards, and room left for it: the cards covered it, so no bar showed)
  -- the panel's own slim bar: in the game the client's scroll bar code drives the template's bar
  -- and it stayed hidden (reported twice); this one is drawn from the scroll position itself, and a
  -- click or drag on it scrolls. The template's bar is not used.
  if scroll.ScrollBar then scroll.ScrollBar:SetAlpha(0); scroll.ScrollBar:EnableMouse(false) end
  local bar = CreateFrame("Frame", nil, panel)
  bar:SetWidth(7)
  bar:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", 0, 0)
  bar:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT", 0, 0)
  bar:SetFrameLevel(content:GetFrameLevel() + 10)
  bar.track = bar:CreateTexture(nil, "BACKGROUND")
  bar.track:SetAllPoints()
  bar.track:SetColorTexture(0, 0, 0, .4)
  bar.thumb = bar:CreateTexture(nil, "ARTWORK")
  bar.thumb:SetWidth(7)
  do local r, g, b = GetHighlightColor(); bar.thumb:SetColorTexture(r, g, b, .8) end
  charpanel.bar = bar
  local function Range()
    local view = scroll:GetHeight() or 0
    return math.max(scroll:GetVerticalScrollRange() or 0, (content:GetHeight() or 0) - view), view
  end
  local function UpdateBar()
    local range, view = Range()
    local th = bar:GetHeight() or 0
    if range <= 0 or th <= 0 then bar.thumb:Hide() return end
    local h = math.max(20, th * view / (view + range))
    local off = math.min(range, scroll:GetVerticalScroll() or 0)
    bar.thumb:ClearAllPoints()
    bar.thumb:SetPoint("TOP", bar, "TOP", 0, -((th - h) * off / range))
    bar.thumb:SetHeight(h)
    bar.thumb:Show()
  end
  charpanel.UpdateBar = UpdateBar
  -- the mouse wheel glides (as pfUI's settings window): 40 px a step, reached over about a tenth of
  -- a second; steps taken while it moves add up. (pfUI's own scroll frame: its wheel script is set)
  local glide = CreateFrame("Frame", nil, scroll)
  glide:Hide()
  glide:SetScript("OnUpdate", pfScript("OnUpdate", function(self, elapsed)
    local cur = scroll:GetVerticalScroll() or 0
    local diff = (self.target or cur) - cur
    if math.abs(diff) < .5 then
      scroll:SetVerticalScroll(self.target or cur)
      self:Hide()
    else
      scroll:SetVerticalScroll(cur + diff * math.min(1, (elapsed or 0) * 14))
    end
    UpdateBar()
  end))
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", pfScript("OnMouseWheel", function(_, delta)
    local range = Range()
    local from = glide:IsShown() and glide.target or (scroll:GetVerticalScroll() or 0)
    glide.target = math.max(0, math.min(range, from - (delta or 0) * 40))
    glide:Show()
  end))
  charpanel.glide = glide
  scroll:HookScript("OnVerticalScroll", pfScript("OnVerticalScroll", UpdateBar))
  scroll:HookScript("OnScrollRangeChanged", pfScript("OnScrollRangeChanged", UpdateBar))
  scroll:HookScript("OnSizeChanged", pfScript("OnSizeChanged", UpdateBar))
  -- a click or drag on the bar: that point of the list
  local function ScrollTo()
    local range = Range()
    local top, th = bar:GetTop(), bar:GetHeight()
    if range <= 0 or not top or not th or th <= 0 then return end
    local _, y = GetCursorPosition()
    y = y / bar:GetEffectiveScale()
    local f = math.max(0, math.min(1, (top - y) / th))
    scroll:SetVerticalScroll(f * range)
    UpdateBar()
  end
  bar:EnableMouse(true)
  bar:SetScript("OnMouseDown", pfScript("OnMouseDown", function(self)
    ScrollTo()
    self:SetScript("OnUpdate", pfScript("OnUpdate", function() if IsMouseButtonDown("LeftButton") then ScrollTo() else self:SetScript("OnUpdate", nil) end end))
  end))

  local size = tonumber(C.charpanel.stats_font_size) or 11
  local rowHeight = size + 4
  local cards = {}

  local function RowTooltip(row)
    if not row.tip then return end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetText(row.label:GetText() or "", 1, 1, 1)
    GameTooltip:AddLine(row.tip, nil, nil, nil, true)
    GameTooltip:Show()
  end

  local function Row(card, i)
    card.rowFrames = card.rowFrames or {}
    local row = card.rowFrames[i]
    if row then return row end
    row = CreateFrame("Frame", nil, card)
    row:SetHeight(rowHeight)
    row.label = row:CreateFontString(nil, "OVERLAY")
    row.label:SetFont(pfUI.font_default, size, "OUTLINE")
    row.label:SetPoint("LEFT", row, "LEFT", 4, 0)
    row.label:SetJustifyH("LEFT")
    row.label:SetTextColor(.8, .8, .8)
    row.value = row:CreateFontString(nil, "OVERLAY")
    row.value:SetFont(pfUI.font_default, size, "OUTLINE")
    row.value:SetPoint("RIGHT", row, "RIGHT", -4, 0)
    row.value:SetJustifyH("RIGHT")
    row:EnableMouse(true)
    row:SetScript("OnEnter", pfScript("OnEnter", RowTooltip))
    row:SetScript("OnLeave", pfScript("OnLeave", function() GameTooltip:Hide() end))
    card.rowFrames[i] = row
    return row
  end

  local function Update()
    if not panel:IsVisible() then return end
    for i, f in ipairs(resRow.icons) do
      local _, total, pos, neg = UnitResistance("player", resIndex[i])
      -- (as the game colours them: red when lowered, green when raised)
      local color = math.abs(neg or 0) > (pos or 0) and "|cffff5050" or (pos or 0) > math.abs(neg or 0) and "|cff50ff50" or ""
      f.text:SetText(color .. (total or 0))
    end

    local barWidth = 7
    local width = scroll:GetWidth() - barWidth - 6
    if width <= 0 then width = panel:GetWidth() - 22 - barWidth end
    local y = 0
    for ci, cat in ipairs(categories) do
      local card = cards[ci]
      if not card then
        card = CreateFrame("Frame", nil, content)
        CreateBackdrop(card, nil, true, .5)
        card.title = card:CreateFontString(nil, "OVERLAY")
        card.title:SetFont(pfUI.font_default, size + 1, "OUTLINE")
        card.title:SetPoint("TOP", card, "TOP", 0, -4)
        card.title:SetJustifyH("CENTER")
        card.title:SetTextColor(1, .82, 0)
        cards[ci] = card
      end
      local shown = 0
      if C.charpanel["cat_" .. cat.key] == "1" then
        card.title:SetText(cat.title)
        for _, fn in ipairs(cat.rows) do
          local label, value, tip = fn()
          if label then
            shown = shown + 1
            local row = Row(card, shown)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", card, "TOPLEFT", 0, -(size + 8) - (shown - 1) * rowHeight)
            row:SetPoint("RIGHT", card, "RIGHT", 0, 0)
            row.label:SetText(label)
            row.value:SetText(tostring(value))
            row.tip = tip
            row:Show()
          end
        end
      end
      for i = shown + 1, #(card.rowFrames or {}) do card.rowFrames[i]:Hide() end
      if shown > 0 then
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", content, "TOPLEFT", 1, -y - 1)
        card:SetWidth(width)
        card:SetHeight(size + 10 + shown * rowHeight)
        card:Show()
        y = y + card:GetHeight() + 6
      else
        card:Hide()
      end
    end
    content:SetHeight(math.max(1, y))
    scroll:UpdateScrollChildRect()
    UpdateBar()
    -- (measured again once the cards are laid out)
    if RunNextFrame then RunNextFrame(function() scroll:UpdateScrollChildRect(); UpdateBar() end) end
  end
  charpanel.Update = Update

  -- updates: on show, and (at most once a frame) when stats, items, auras or talents change
  local pending
  -- (part of the character window while it shows: inside its border, which grows round it; the
  -- window manager leaves room for it, or the next window would open under it)
  panel:SetScript("OnShow", pfScript("OnShow", function() ExtendWindow(CharacterFrame, "stats", panel, true); Update() end))
  panel:SetScript("OnHide", pfScript("OnHide", function() ExtendWindow(CharacterFrame, "stats", panel, false) end))
  panel:SetScript("OnUpdate", pfScript("OnUpdate", function()
    if pending then pending = nil; Update() end
  end))
  local statEvents = CreateFrame("Frame")
  for _, e in ipairs({ "UNIT_STATS", "UNIT_RESISTANCES", "UNIT_ATTACK_POWER", "UNIT_RANGED_ATTACK_POWER",
    "UNIT_ATTACK_SPEED", "UNIT_DAMAGE", "UNIT_RANGEDDAMAGE", "UNIT_DEFENSE", "UNIT_AURA", "UNIT_LEVEL",
    "UNIT_INVENTORY_CHANGED", "PLAYER_EQUIPMENT_CHANGED", "SKILL_LINES_CHANGED", "CHARACTER_POINTS_CHANGED",
    "COMBAT_RATING_UPDATE", "PLAYER_DAMAGE_DONE_MODS", "UPDATE_SHAPESHIFT_FORM" }) do
    statEvents:RegisterEvent(e)
  end
  statEvents:SetScript("OnEvent", pfScript("OnEvent", function(_, event, unit)
    if unit and type(unit) == "string" and unit:find("^%a") and event:find("^UNIT_") and unit ~= "player" then return end
    pending = true
  end))

  -- the game's own stat boxes and resistance icons: the panel shows all of them; the model takes
  -- their place (it grows down to where the stat boxes ended)
  if C.charpanel.hide_blizzard == "1" then
    if CharacterAttributesFrame then HideBlizzard(CharacterAttributesFrame, true) end
    if CharacterResistanceFrame then HideBlizzard(CharacterResistanceFrame, true) end
    if CharacterModelFrame and CharacterAttributesFrame then
      AfterCombat(CharacterModelFrame, function() CharacterModelFrame:SetHeight(290) end)
    end
  end
end)
