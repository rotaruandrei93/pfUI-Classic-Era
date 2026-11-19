-- Outfits: sets of gear worn with one click, accessory sets worn over them, and special outfits put
-- on by themselves (riding, dining, swimming, a city, a battleground, the Argent Dawn zones, a
-- stance or form, and Pepo's outfits for the target: boss, level 63, trash, beast / undead / demon
-- trash, critter). Takes the place of pfUI's equipment manager (which needs the game's equipment
-- sets: on the 1.14 Classic Era client they are switched off).
--
-- From Outfitter (by Baylord / John Stephen; pepopo978's version with Pepo's target outfits),
-- rebuilt for the 1.14 client in pfUI's look:
--  * the outfit list is laid out as Outfitter's (groups that fold, a tick and a menu arrow per
--    outfit, New Outfit under the list) in a pfUI panel inside the character window (in the stats
--    panel's place while open), opened with the Outfits button on it or /outfitter; the slots of an
--    outfit are ticked on the character window itself, as in Outfitter;
--  * an outfit keeps each item's link (its enchant too) and finds it in the bags or another slot;
--  * armour cannot be changed in combat, dead or while casting on 1.14: those changes wait and
--    happen as soon as possible; weapons change in combat;
--  * left out: its Ace2 libraries, minimap button, stat-based outfit builder (TankPoints) and
--    item-by-stat sorting.
pfUI:RegisterModule("outfitter", function ()
  if not pfUI_Compat114 then return end
  if IsAddOnLoaded("Outfitter") then return end

  _G.pfUI_outfitter = _G.pfUI_outfitter or {}
  local db = _G.pfUI_outfitter
  db.outfits = db.outfits or {}  -- { name, kind = "complete" | "partial" | "special", special, items = { [slot] = link | false } }
  db.worn = db.worn or {}        -- [name] = true: outfits worn by hand
  db.specialOff = db.specialOff or {} -- [special] = true: special outfit switched off

  pfUI.outfitter = pfUI.outfitter or {}
  local of = pfUI.outfitter
  of.db = db

  local SLOTS = { 1, 2, 3, 15, 5, 4, 19, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
  local SLOT_NAMES = {
    [1] = "HeadSlot", [2] = "NeckSlot", [3] = "ShoulderSlot", [4] = "ShirtSlot", [5] = "ChestSlot",
    [6] = "WaistSlot", [7] = "LegsSlot", [8] = "FeetSlot", [9] = "WristSlot", [10] = "HandsSlot",
    [11] = "Finger0Slot", [12] = "Finger1Slot", [13] = "Trinket0Slot", [14] = "Trinket1Slot",
    [15] = "BackSlot", [16] = "MainHandSlot", [17] = "SecondaryHandSlot", [18] = "RangedSlot", [19] = "TabardSlot",
  }
  local WEAPONS = { [16] = true, [17] = true, [18] = true }
  local function Print(msg) DEFAULT_CHAT_FRAME:AddMessage("|cff33ffccpf|rUI Outfitter: " .. msg) end
  local function ItemID(link) return link and tonumber(link:match("item:(%d+)")) end

  _G.BINDING_HEADER_PFOUTFITTER = T["pfUI: Outfits"]
  for i = 1, 10 do _G["BINDING_NAME_PFOUTFIT" .. i] = format(T["Outfit %d"], i) end

  -- [[ special outfits ]] (Outfitter's, with Pepo's target outfits) --------------------------------
  -- in the order they are worn over each other (later ones win a slot)
  local _, class = UnitClass("player")
  local specials = {
    { id = "ArgentDawn", name = T["Argent Dawn (Plaguelands)"] },
    { id = "City", name = T["City"] },
    { id = "Battleground", name = T["Battleground"] },
    { id = "AV", name = T["Alterac Valley"] },
    { id = "AB", name = T["Arathi Basin"] },
    { id = "WSG", name = T["Warsong Gulch"] },
    { id = "Trash", name = T["Trash (target)"] },
    { id = "BeastTrash", name = T["Beast Trash (target)"] },
    { id = "UndeadTrash", name = T["Undead Trash (target)"] },
    { id = "DemonTrash", name = T["Demon Trash (target)"] },
    { id = "Critter", name = T["Critter (target)"] },
    { id = "Lvl63", name = T["Level 63 (target)"] },
    { id = "Boss", name = T["Boss (target)"] },
  }
  local classSpecials = {
    WARRIOR = { { "Battle", T["Battle Stance"] }, { "Defensive", T["Defensive Stance"] }, { "Berserker", T["Berserker Stance"] } },
    DRUID = { { "Bear", T["Bear Form"] }, { "Cat", T["Cat Form"] }, { "Aquatic", T["Aquatic Form"] }, { "Travel", T["Travel Form"] }, { "Moonkin", T["Moonkin Form"] } },
    PRIEST = { { "Shadowform", T["Shadowform"] } },
    ROGUE = { { "Stealth", T["Stealth"] } },
    SHAMAN = { { "GhostWolf", T["Ghost Wolf"] } },
    HUNTER = { { "Monkey", T["Aspect of the Monkey"] }, { "Hawk", T["Aspect of the Hawk"] }, { "Cheetah", T["Aspect of the Cheetah"] },
      { "Pack", T["Aspect of the Pack"] }, { "Beast", T["Aspect of the Beast"] }, { "Wild", T["Aspect of the Wild"] } },
    MAGE = { { "Evocate", T["Evocation"] } },
  }
  for _, s in ipairs(classSpecials[class] or {}) do table.insert(specials, { id = s[1], name = s[2] }) end
  for _, s in ipairs({ { "Dining", T["Dining"] }, { "Swimming", T["Swimming"] }, { "Riding", T["Riding"] }, { "Spirit", T["Spirit (dead)"] } }) do
    table.insert(specials, { id = s[1], name = s[2] })
  end
  of.specials = specials

  -- (English names, as in Outfitter's own lists)
  local zones = {
    ["Western Plaguelands"] = "ArgentDawn", ["Eastern Plaguelands"] = "ArgentDawn", ["Stratholme"] = "ArgentDawn",
    ["Scholomance"] = "ArgentDawn", ["Naxxramas"] = "ArgentDawn",
    ["Stormwind City"] = "City", ["Ironforge"] = "City", ["Darnassus"] = "City",
    ["Orgrimmar"] = "City", ["Thunder Bluff"] = "City", ["Undercity"] = "City",
    ["Alterac Valley"] = "AV", ["Arathi Basin"] = "AB", ["Warsong Gulch"] = "WSG",
  }
  local auras = {
    ["Food"] = "Dining", ["Drink"] = "Dining", ["Refreshment"] = "Dining",
    ["Shadowform"] = "Shadowform", ["Ghost Wolf"] = "GhostWolf",
    ["Aspect of the Monkey"] = "Monkey", ["Aspect of the Hawk"] = "Hawk", ["Aspect of the Cheetah"] = "Cheetah",
    ["Aspect of the Pack"] = "Pack", ["Aspect of the Beast"] = "Beast", ["Aspect of the Wild"] = "Wild",
  }
  local forms = {
    ["Battle Stance"] = "Battle", ["Defensive Stance"] = "Defensive", ["Berserker Stance"] = "Berserker",
    ["Bear Form"] = "Bear", ["Dire Bear Form"] = "Bear", ["Cat Form"] = "Cat", ["Aquatic Form"] = "Aquatic",
    ["Travel Form"] = "Travel", ["Moonkin Form"] = "Moonkin",
  }
  -- Pepo's boss trash: mobs fought in the boss outfit (BossTrash.lua)
  local bossTrash = {
    ["Core Rager"] = true, ["Firesworn"] = true, ["Flamewaker"] = true, ["Flamewaker Protector"] = true,
    ["Flamewaker Healer"] = true, ["Flamewaker Elite"] = true, ["Flamewaker Priest"] = true,
    ["Razzashi Cobra"] = true, ["Zealot Zath"] = true, ["Zealot Lor'Khan"] = true, ["Witherbark Speaker"] = true,
    ["Vilebranch Speaker"] = true, ["Grethok the Controller"] = true, ["Blackwing Guardsman"] = true,
    ["Sartura's Royal Guard"] = true, ["Crypt Guard"] = true, ["Deathknight Understudy"] = true,
    ["Naxxramas Combat Dummy"] = true, ["Naxxramas Follower"] = true, ["Naxxramas Worshipper"] = true,
    ["Soldier of the Frozen Wastes"] = true, ["Soul Weaver"] = true, ["Unstoppable Abomination"] = true,
  }

  -- which special outfits apply now
  local targetState = {}
  local function TargetSpecials()
    wipe(targetState)
    if not UnitExists("target") or UnitIsDead("target") or UnitIsPlayer("target") then return end
    local level, kind = UnitLevel("target"), UnitCreatureType("target")
    if level == -1 then
      targetState.Boss, targetState.Lvl63 = true, true
    elseif level >= 63 then
      targetState.Lvl63 = true
    elseif kind == "Critter" then
      targetState.Critter = true
    elseif level > 0 then
      if bossTrash[UnitName("target")] then
        targetState.Boss, targetState.Lvl63 = true, true
      else
        targetState.Trash = true
        if kind == "Beast" then targetState.BeastTrash = true
        elseif kind == "Undead" then targetState.UndeadTrash = true
        elseif kind == "Demon" then targetState.DemonTrash = true end
      end
    end
  end

  local function ActiveSpecials()
    local on = {}
    for k in pairs(targetState) do on[k] = true end
    local zone = zones[GetRealZoneText() or ""]
    if zone then on[zone] = true end
    local _, instance = IsInInstance()
    if instance == "pvp" then on.Battleground = true end
    if IsMounted() then on.Riding = true end
    if IsSwimming() then on.Swimming = true end
    if UnitIsGhost("player") then on.Spirit = true end
    if IsStealthed() then on.Stealth = true end
    for i = 1, 40 do
      local name = UnitBuff("player", i)
      if not name then break end
      if auras[name] then on[auras[name]] = true end
    end
    local form = GetShapeshiftForm()
    if form and form > 0 then
      local _, name = GetShapeshiftFormInfo(form)
      if name and forms[name] then on[forms[name]] = true end
    end
    if UnitChannelInfo("player") == "Evocation" then on.Evocate = true end
    return on
  end
  of.ActiveSpecials = ActiveSpecials

  -- [[ outfits ]] --------------------------------------------------------------------------------
  local function Find(name)
    for i, o in ipairs(db.outfits) do if o.name == name then return o, i end end
  end
  local function Special(id)
    for _, o in ipairs(db.outfits) do if o.special == id then return o end end
  end
  of.Find, of.Special = Find, Special

  local function Count(o)
    local n = 0
    for _ in pairs(o.items) do n = n + 1 end
    return n
  end

  -- the gear wanted now: the complete outfit worn, the accessory outfits over it, the special
  -- outfits that apply over those; [slot] = link, or false for "empty"
  -- A special outfit ends (off the mount, out of the city): its slots go back to the outfits worn
  -- by hand, or, where none of those has the slot, to what was worn before it (db.restore, as
  -- Outfitter kept it).
  db.restore = db.restore or {} -- [slot] = link | false
  local function Wanted()
    local want, base = {}, {}
    for _, o in ipairs(db.outfits) do
      if o.kind == "complete" and db.worn[o.name] then for slot, link in pairs(o.items) do base[slot] = link end end
    end
    for _, o in ipairs(db.outfits) do
      if o.kind == "partial" and db.worn[o.name] then for slot, link in pairs(o.items) do base[slot] = link end end
    end
    for slot, link in pairs(base) do want[slot] = link end
    local covered = {}
    local active = ActiveSpecials()
    for _, s in ipairs(specials) do
      local o = Special(s.id)
      if o and active[s.id] and not db.specialOff[s.id] and next(o.items) then
        for slot, link in pairs(o.items) do want[slot] = link; covered[slot] = true end
      end
    end
    for slot in pairs(covered) do
      if base[slot] == nil and db.restore[slot] == nil then
        db.restore[slot] = GetInventoryItemLink("player", slot) or false
      end
    end
    -- (forgotten in Apply once it is back on: a change that has to wait keeps it)
    local restoring = {}
    for slot, link in pairs(db.restore) do
      if not covered[slot] then
        if base[slot] == nil then want[slot] = link; restoring[slot] = true else db.restore[slot] = nil end
      end
    end
    return want, restoring
  end
  of.Wanted = Wanted

  -- [[ wearing ]] --------------------------------------------------------------------------------
  local function FindItem(link, avoid)
    local id = ItemID(link)
    local loose
    for bag = 0, 4 do
      for slot = 1, GetContainerNumSlots(bag) do
        local l = GetContainerItemLink(bag, slot)
        if l and not avoid[bag .. ":" .. slot] then
          if l == link then return "bag", bag, slot end
          if not loose and ItemID(l) == id then loose = { "bag", bag, slot } end
        end
      end
    end
    for _, inv in ipairs(SLOTS) do
      local l = GetInventoryItemLink("player", inv)
      if l and not avoid["inv:" .. inv] then
        if l == link then return "inv", inv end
        if not loose and ItemID(l) == id then loose = { "inv", inv } end
      end
    end
    if loose then return unpack(loose) end
  end

  local function FreeBagSlot()
    for bag = 0, 4 do
      for slot = 1, GetContainerNumSlots(bag) do
        if not GetContainerItemLink(bag, slot) then return bag, slot end
      end
    end
  end

  local pending, missing = nil, {}
  local function CanChange(slot)
    if UnitIsDeadOrGhost("player") and not UnitIsGhost("player") then return false end
    if UnitCastingInfo("player") or UnitChannelInfo("player") then return false end
    if InCombatLockdown() or UnitAffectingCombat("player") then return WEAPONS[slot] or false end
    return true
  end

  -- puts on what is wanted; slots that cannot change now wait (combat, casting, dead)
  local Refresh
  local function Apply()
    if CursorHasItem() then return end
    pending = nil
    local want, restoring = Wanted()
    local used = {}
    -- (the main hand before the off hand: a two-hand weapon frees the off hand)
    for _, slot in ipairs(SLOTS) do
      local link = want[slot]
      if link ~= nil then
        local worn = GetInventoryItemLink("player", slot)
        local same = link and worn and (worn == link or ItemID(worn) == ItemID(link))
        local done = same or (link == false and not worn)
        if link == false and worn then
          if CanChange(slot) then
            local bag = FreeBagSlot()
            if bag then
              PickupInventoryItem(slot)
              if bag == 0 then PutItemInBackpack() else PutItemInBag(ContainerIDToInventoryID(bag)) end
              done = true
            end
          else
            pending = true
          end
        elseif link and not same then
          if CanChange(slot) then
            local where, a, b = FindItem(link, used)
            if where == "bag" then
              used[a .. ":" .. b] = true
              PickupContainerItem(a, b)
              EquipCursorItem(slot)
              done = true
            elseif where == "inv" and a ~= slot then
              used["inv:" .. a] = true
              PickupInventoryItem(a)
              PickupInventoryItem(slot)
              done = true
            elseif not where then
              -- (an item no longer in the bags: nothing to wait for; said once)
              if not missing[link] then missing[link] = true; Print(format(T["%s is not in your bags"], link)) end
              done = true
            end
          else
            pending = true
          end
        end
        if done and restoring[slot] then db.restore[slot] = nil end
      end
    end
    ClearCursor()
    if Refresh then Refresh() end
  end
  of.Apply = Apply

  -- [[ the outfits' actions ]] -------------------------------------------------------------------
  local function Snapshot(o, onlyIncluded)
    local items = {}
    for _, slot in ipairs(SLOTS) do
      if not onlyIncluded or o.items[slot] ~= nil then
        items[slot] = GetInventoryItemLink("player", slot) or false
      end
    end
    o.items = items
  end

  -- empty: no slots yet (they are chosen on the character window); otherwise a complete outfit
  -- starts from all that is worn, an accessory outfit from the neck, rings, trinkets and back
  local ACCESSORIES = { 2, 11, 12, 13, 14, 15 }
  function of.New(name, kind, empty)
    name = strtrim(name or "")
    if name == "" or Find(name) then Print(T["give the outfit a name not used yet"]) return end
    local o = { name = name, kind = kind == "partial" and "partial" or "complete", items = {} }
    if empty then
    elseif o.kind == "partial" then
      for _, slot in ipairs(ACCESSORIES) do
        local link = GetInventoryItemLink("player", slot)
        if link then o.items[slot] = link end
      end
    else
      for _, slot in ipairs(SLOTS) do
        local link = GetInventoryItemLink("player", slot)
        if link then o.items[slot] = link end
      end
    end
    table.insert(db.outfits, o)
    if Refresh then Refresh() end
    return o
  end

  function of.Wear(name)
    local o = Find(name)
    if not o then return end
    if o.kind == "complete" then
      -- one complete outfit at a time
      for _, other in ipairs(db.outfits) do if other.kind == "complete" then db.worn[other.name] = nil end end
      db.worn[name] = true
    elseif o.kind == "partial" then
      db.worn[name] = not db.worn[name] or nil
    end
    wipe(missing)
    Apply()
    if pending then Print(T["the rest goes on after combat (or the cast)"]) end
  end

  function of.WearIndex(i)
    local n = 0
    for _, o in ipairs(db.outfits) do
      if o.kind ~= "special" then
        n = n + 1
        if n == i then of.Wear(o.name) return end
      end
    end
  end

  function of.Update(o) Snapshot(o, true); Print(format(T["%s updated from what you wear"], o.name)) end
  function of.Delete(o)
    local _, i = Find(o.name)
    if i then table.remove(db.outfits, i) end
    db.worn[o.name] = nil
    if Refresh then Refresh() end
  end
  function of.Rename(o, name)
    name = strtrim(name or "")
    if name == "" or Find(name) then return end
    if db.worn[o.name] then db.worn[o.name] = nil; db.worn[name] = true end
    o.name = name
    if Refresh then Refresh() end
  end
  -- a slot of an outfit: ticked keeps what is worn there now (or "empty"), unticked leaves it alone
  function of.ToggleSlot(o, slot)
    if o.items[slot] ~= nil then
      o.items[slot] = nil
    else
      o.items[slot] = GetInventoryItemLink("player", slot) or false
    end
    if Refresh then Refresh() end
  end

  -- the special outfits exist from the start (empty: they do nothing until slots are ticked)
  for _, s in ipairs(specials) do
    local o = Special(s.id)
    if not o then
      table.insert(db.outfits, { name = s.name, kind = "special", special = s.id, items = {} })
    else
      o.name = s.name
    end
  end

  -- [[ the panel ]] ------------------------------------------------------------------------------
  -- Laid out as Outfitter's own on 1.12: a list in three groups that fold away (complete outfits,
  -- accessories, special occasions), each outfit with a tick (worn) and an arrow opening its menu
  -- (wear, rename, update, choose slots, disable, delete), and New Outfit under the list opening
  -- a small dialog (name, kind, start from what is worn or empty).
  db.folded = db.folded or {}
  local panel = CreateFrame("Frame", "pfOutfitterPanel", PaperDollFrame)
  panel:SetWidth(200)
  -- (part of the character window, inside its border, as the stats panel; a line parts it)
  panel.line = panel:CreateTexture(nil, "ARTWORK")
  panel.line:SetWidth(1)
  panel.line:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -4)
  panel.line:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 0, 4)
  panel.line:SetColorTexture(GetStringColor(C.appearance.border.color))
  panel:Hide()
  of.panel = panel
  local editing, menu, dialog

  -- (the stats panel shares the place: it steps aside while the outfits are open)
  panel:SetScript("OnShow", pfScript("OnShow", function()
    -- (inside the character window's border, which grows round it; room left by the window manager)
    ExtendWindow(CharacterFrame, "outfits", panel, true)
    if pfUI.charpanel and pfUI.charpanel.panel then pfUI.charpanel.panel:SetAlpha(0) end
    Refresh()
  end))
  panel:SetScript("OnHide", pfScript("OnHide", function()
    ExtendWindow(CharacterFrame, "outfits", panel, false)
    if pfUI.charpanel and pfUI.charpanel.panel then pfUI.charpanel.panel:SetAlpha(1) end
    editing = nil
    if menu then menu:Hide() end
    if dialog then dialog:Hide() end
    if Refresh then Refresh() end
  end))

  local toggle = CreateFrame("Button", "pfOutfitterToggle", PaperDollFrame)
  toggle:SetSize(64, 18)
  SkinButton(toggle)
  toggle:SetText(T["Outfits"])
  -- (top left, where the portrait was: clear of the close button and of the centred name and level)
  toggle:SetPoint("TOPLEFT", CharacterFrame.backdrop or CharacterFrame, "TOPLEFT", 8, -8)
  toggle:SetScript("OnClick", pfScript("OnClick", function() panel:SetShown(not panel:IsShown()) end))
  of.toggle = toggle

  local title = panel:CreateFontString(nil, "OVERLAY")
  title:SetFont(pfUI.font_default, 13, "OUTLINE")
  title:SetTextColor(1, .82, 0)
  title:SetPoint("TOP", panel, "TOP", 0, -10)
  title:SetText(T["Outfitter"])

  local scroll = CreateFrame("ScrollFrame", nil, panel, "pfUIScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, -30)
  scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -4, 34)
  local content = scroll.Content
  local rows, headers = {}, {}
  of.rows, of.headers = rows, headers
  local ROW = 18

  -- [ the outfit's menu ] (pfUI's own small menu: Blizzard's drop down lists are left alone)
  menu = CreateFrame("Frame", "pfOutfitterMenu", panel)
  menu:SetFrameStrata("DIALOG")
  menu:SetWidth(150)
  CreateBackdrop(menu, nil, true)
  menu:EnableMouse(true)
  menu:Hide()
  menu.items = {}
  of.menu = menu
  local function MenuItem(i)
    local b = menu.items[i]
    if b then return b end
    b = CreateFrame("Button", nil, menu)
    b:SetHeight(16)
    b:SetPoint("TOPLEFT", menu, "TOPLEFT", 4, -4 - (i - 1) * 16)
    b:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -4, -4 - (i - 1) * 16)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("LEFT", b, "LEFT", 6, 0)
    b.hl = b:CreateTexture(nil, "BACKGROUND")
    b.hl:SetAllPoints()
    local r, g, bl = GetHighlightColor()
    b.hl:SetColorTexture(r, g, bl, .3)
    b.hl:Hide()
    b:SetScript("OnEnter", pfScript("OnEnter", function(self) self.hl:Show() end))
    b:SetScript("OnLeave", pfScript("OnLeave", function(self) self.hl:Hide() end))
    b:SetScript("OnClick", pfScript("OnClick", function(self)
      menu:Hide()
      if self.fn then self.fn() end
    end))
    menu.items[i] = b
    return b
  end

  local OpenDialog
  local function OpenMenu(owner, o)
    if menu:IsShown() and menu.outfit == o then menu:Hide() return end
    menu.outfit = o
    local list = {}
    if o.kind == "special" then
      table.insert(list, { db.specialOff[o.special] and T["Enable"] or T["Disable"], function()
        db.specialOff[o.special] = not db.specialOff[o.special] or nil
        Apply()
      end })
    else
      table.insert(list, { db.worn[o.name] and T["Take off"] or T["Wear"], function()
        if db.worn[o.name] then db.worn[o.name] = nil; Refresh() else of.Wear(o.name) end
      end })
      table.insert(list, { T["Rename"], function() OpenDialog(o) end })
    end
    table.insert(list, { T["Update from what I wear"], function() of.Update(o); Refresh() end })
    table.insert(list, { editing == o and T["Done choosing slots"] or T["Choose slots"], function()
      editing = editing ~= o and o or nil
      Refresh()
    end })
    if o.kind ~= "special" then
      table.insert(list, { "|cffff5555" .. DELETE .. "|r", function()
        if editing == o then editing = nil end
        of.Delete(o)
      end })
    end
    for i, e in ipairs(list) do
      local b = MenuItem(i)
      b.text:SetText(e[1])
      b.fn = e[2]
      b:Show()
    end
    for i = #list + 1, #menu.items do menu.items[i]:Hide() end
    menu:SetHeight(#list * 16 + 8)
    menu:ClearAllPoints()
    menu:SetPoint("TOPRIGHT", owner, "BOTTOMRIGHT", 0, -2)
    menu:Show()
  end
  -- (a click anywhere else on the panel closes it)
  panel:SetScript("OnMouseDown", pfScript("OnMouseDown", function() menu:Hide() end))
  panel:EnableMouse(true)

  -- wears, takes off, or (special) switches on and off: the tick and a click on the name
  local function Toggle(o)
    menu:Hide()
    if o.kind == "special" then
      db.specialOff[o.special] = not db.specialOff[o.special] or nil
      Apply()
    elseif db.worn[o.name] then
      db.worn[o.name] = nil
      Refresh()
    else
      of.Wear(o.name)
    end
  end

  local function Row(i)
    local row = rows[i]
    if row then return row end
    row = CreateFrame("Button", nil, content)
    row:SetHeight(ROW)
    row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
    row.check:SetSize(14, 14)
    row.check:SetPoint("LEFT", row, "LEFT", 14, 0)
    SkinCheckbox(row.check, 12)
    row.arrow = CreateFrame("Button", nil, row)
    SkinArrowButton(row.arrow, "down", 14)
    row.arrow:SetPoint("RIGHT", row, "RIGHT", -3, 0)
    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.text:SetPoint("LEFT", row.check, "RIGHT", 5, 0)
    row.text:SetPoint("RIGHT", row.arrow, "LEFT", -4, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    -- worn (or choosing its slots): the row is lit, as in Outfitter
    row.lit = row:CreateTexture(nil, "BACKGROUND")
    row.lit:SetAllPoints()
    row.hover = row:CreateTexture(nil, "BACKGROUND")
    row.hover:SetAllPoints()
    row.hover:SetColorTexture(1, 1, 1, .06)
    row.hover:Hide()
    row.check:SetScript("OnClick", pfScript("OnClick", function() if row.outfit then Toggle(row.outfit) end end))
    row:SetScript("OnClick", pfScript("OnClick", function() if row.outfit then Toggle(row.outfit) end end))
    row.arrow:SetScript("OnClick", pfScript("OnClick", function() if row.outfit then OpenMenu(row.arrow, row.outfit) end end))
    row:SetScript("OnEnter", pfScript("OnEnter", function(self)
      self.hover:Show()
      local o = self.outfit
      if not o then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(o.name, 1, 1, 1)
      for _, slot in ipairs(SLOTS) do
        local link = o.items[slot]
        if link then GameTooltip:AddLine(link) elseif link == false then GameTooltip:AddLine("|cff999999" .. T["(empty)"] .. "|r") end
      end
      if not next(o.items) then GameTooltip:AddLine(T["no slots yet: open its menu (the arrow) and choose them"], .8, .8, .8, true) end
      GameTooltip:Show()
    end))
    row:SetScript("OnLeave", pfScript("OnLeave", function(self) self.hover:Hide(); GameTooltip:Hide() end))
    rows[i] = row
    return row
  end

  -- the groups' headers: [+] / [-] folds the group away and back
  local function Header(i)
    local h = headers[i]
    if h then return h end
    h = CreateFrame("Button", nil, content)
    h:SetHeight(ROW)
    h.sign = h:CreateFontString(nil, "OVERLAY")
    h.sign:SetFont(pfUI.font_default, 12, "OUTLINE")
    h.sign:SetPoint("LEFT", h, "LEFT", 2, 0)
    h.sign:SetWidth(10)
    h.text = h:CreateFontString(nil, "OVERLAY")
    h.text:SetFont(pfUI.font_default, 12, "OUTLINE")
    h.text:SetPoint("LEFT", h.sign, "RIGHT", 2, 0)
    h:SetScript("OnClick", pfScript("OnClick", function(self)
      db.folded[self.kind] = not db.folded[self.kind] or nil
      menu:Hide()
      Refresh()
    end))
    headers[i] = h
    return h
  end

  -- the slot ticks on the character window while an outfit's slots are chosen
  local ticks = {}
  local function Tick(slot)
    if ticks[slot] then return ticks[slot] end
    local button = _G["Character" .. SLOT_NAMES[slot]]
    if not button then return end
    local cb = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    cb:SetSize(16, 16)
    cb:SetFrameStrata("HIGH")
    cb:SetPoint("TOPRIGHT", button, "TOPRIGHT", 2, 2)
    SkinCheckbox(cb, 14)
    cb:SetScript("OnClick", pfScript("OnClick", function() if editing then of.ToggleSlot(editing, slot) end end))
    ticks[slot] = cb
    return cb
  end

  -- New Outfit (or Done while slots are chosen)
  local newButton = CreateFrame("Button", "pfOutfitterNewButton", panel)
  newButton:SetHeight(20)
  newButton:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 8, 8)
  newButton:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -6, 8)
  SkinButton(newButton)
  newButton:SetText(T["New Outfit"])
  newButton:SetScript("OnClick", pfScript("OnClick", function()
    menu:Hide()
    if editing then editing = nil; Refresh() return end
    OpenDialog()
  end))
  of.newButton = newButton

  -- [ the New Outfit / Rename dialog ]
  dialog = CreateFrame("Frame", "pfOutfitterDialog", panel)
  dialog:SetFrameStrata("DIALOG")
  dialog:SetSize(188, 150)
  dialog:SetPoint("TOP", panel, "TOP", 0, -40)
  CreateBackdrop(dialog, nil, true)
  dialog:EnableMouse(true)
  dialog:Hide()
  of.dialog = dialog
  dialog.title = dialog:CreateFontString(nil, "OVERLAY")
  dialog.title:SetFont(pfUI.font_default, 12, "OUTLINE")
  dialog.title:SetTextColor(1, .82, 0)
  dialog.title:SetPoint("TOP", dialog, "TOP", 0, -8)
  dialog.label = dialog:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  dialog.label:SetPoint("TOPLEFT", dialog, "TOPLEFT", 10, -30)
  dialog.label:SetText(NAME .. ":")
  local nameBox = CreateFrame("EditBox", "pfOutfitterNameBox", dialog)
  nameBox:SetHeight(18)
  nameBox:SetPoint("TOPLEFT", dialog, "TOPLEFT", 10, -44)
  nameBox:SetPoint("TOPRIGHT", dialog, "TOPRIGHT", -10, -44)
  nameBox:SetAutoFocus(false)
  nameBox:SetFontObject(GameFontWhite)
  nameBox:SetTextInsets(4, 4, 0, 0)
  CreateBackdrop(nameBox, nil, true)
  of.nameBox = nameBox

  -- two choices of two: kind (complete / accessories) and start (what is worn / empty)
  local function Choice(y, labels)
    local set = {}
    for i, label in ipairs(labels) do
      local cb = CreateFrame("CheckButton", nil, dialog, "UICheckButtonTemplate")
      cb:SetSize(14, 14)
      cb:SetPoint("TOPLEFT", dialog, "TOPLEFT", i == 1 and 10 or 98, y)
      SkinCheckbox(cb, 12)
      cb.text = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      cb.text:SetPoint("LEFT", cb, "RIGHT", 3, 0)
      cb.text:SetText(label)
      cb:SetScript("OnClick", pfScript("OnClick", function()
        for j, other in ipairs(set) do other:SetChecked(j == i) end
        set.value = i
      end))
      set[i] = cb
    end
    function set:Set(i) self.value = i; for j, other in ipairs(self) do other:SetChecked(j == i) end end
    return set
  end
  local kindChoice = Choice(-70, { T["Complete"], T["Accessories"] })
  local startChoice = Choice(-90, { T["What I wear"], T["Empty"] })
  of.kindChoice, of.startChoice = kindChoice, startChoice

  local function DialogButton(label, point, x, fn)
    local b = CreateFrame("Button", nil, dialog)
    b:SetSize(80, 20)
    b:SetPoint(point, dialog, point, x, 10)
    SkinButton(b)
    b:SetText(label)
    b:SetScript("OnClick", pfScript("OnClick", fn))
    return b
  end
  local function Okay()
    local name = nameBox:GetText()
    if dialog.outfit then
      of.Rename(dialog.outfit, name)
    else
      of.New(name, kindChoice.value == 2 and "partial" or "complete", startChoice.value == 2)
    end
    nameBox:ClearFocus()
    dialog:Hide()
  end
  dialog.okay = DialogButton(OKAY, "BOTTOMLEFT", 10, Okay)
  dialog.cancel = DialogButton(CANCEL, "BOTTOMRIGHT", -10, function() nameBox:ClearFocus(); dialog:Hide() end)
  nameBox:SetScript("OnEscapePressed", pfScript("OnEscapePressed", function(self) self:ClearFocus(); dialog:Hide() end))
  nameBox:SetScript("OnEnterPressed", pfScript("OnEnterPressed", function() Okay() end))
  dialog:SetScript("OnHide", pfScript("OnHide", function() nameBox:ClearFocus() end))

  -- (o: rename that outfit; none: a new one)
  OpenDialog = function(o)
    menu:Hide()
    dialog.outfit = o
    dialog.title:SetText(o and T["Rename Outfit"] or T["New Outfit"])
    nameBox:SetText(o and o.name or "")
    for _, set in ipairs({ kindChoice, startChoice }) do for _, cb in ipairs(set) do cb:SetShown(not o) end end
    kindChoice:Set(1); startChoice:Set(1)
    dialog:SetHeight(o and 96 or 150)
    dialog:Show()
    nameBox:SetFocus()
  end
  of.OpenDialog = OpenDialog

  local GROUPS = {
    { "complete", T["Complete outfits"] }, { "partial", T["Accessories"] }, { "special", T["Special occasions"] },
  }
  Refresh = function()
    if not panel:IsShown() then
      for _, cb in pairs(ticks) do cb:Hide() end
      if of.display then of.display:Update() end
      return
    end
    local width = scroll:GetWidth() - 8
    if width <= 0 then width = 180 end
    local y, r = 0, 0
    local active = ActiveSpecials()
    local hr, hg, hb = GetHighlightColor()
    for gi, g in ipairs(GROUPS) do
      local h = Header(gi)
      h.kind = g[1]
      h:ClearAllPoints()
      h:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
      h:SetWidth(width)
      h.sign:SetText(db.folded[g[1]] and "+" or "-")
      h.text:SetText(g[2])
      y = y + ROW + 1
      if not db.folded[g[1]] then
        for _, o in ipairs(db.outfits) do
          if o.kind == g[1] then
            r = r + 1
            local row = Row(r)
            row.outfit = o
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
            row:SetWidth(width)
            local count = Count(o)
            local on
            if o.kind == "special" then
              on = not db.specialOff[o.special]
              row.text:SetTextColor(active[o.special] and count > 0 and .2 or 1, active[o.special] and count > 0 and 1 or .82, active[o.special] and count > 0 and .2 or 0)
            else
              on = db.worn[o.name] and true or false
              row.text:SetTextColor(1, .82, 0)
            end
            row.check:SetChecked(on)
            row.text:SetText(o.name)
            row.text:SetAlpha(o.kind == "special" and count == 0 and .5 or 1)
            if editing == o then
              row.lit:SetColorTexture(hr, hg, hb, .35); row.lit:Show()
            elseif on and o.kind ~= "special" then
              row.lit:SetColorTexture(1, .82, 0, .15); row.lit:Show()
            else
              row.lit:Hide()
            end
            row:Show()
            y = y + ROW + 1
          end
        end
      end
      y = y + 2
    end
    for i = r + 1, #rows do rows[i]:Hide() end
    content:SetHeight(math.max(1, y))
    if content.SetWidth then content:SetWidth(width) end
    scroll:UpdateScrollChildRect()
    for _, slot in ipairs(SLOTS) do
      local cb = Tick(slot)
      if cb then
        cb:SetShown(editing and true or false)
        if editing then cb:SetChecked(editing.items[slot] ~= nil) end
      end
    end
    title:SetText(editing and format(T["Slots of %s"], editing.name) or T["Outfitter"])
    newButton:SetText(editing and T["Done"] or T["New Outfit"])
    if of.display then of.display:Update() end
  end
  of.Refresh = Refresh

  -- [[ the outfits worn, on screen ]] (Pepo's display; moved in pfUI's unlock mode) --------
  local display = CreateFrame("Frame", "pfOutfitterDisplay", UIParent)
  display:SetSize(160, 14)
  display:SetPoint("TOP", UIParent, "TOP", 0, -120)
  display.text = display:CreateFontString(nil, "OVERLAY")
  display.text:SetFont(pfUI.font_default, 11, "OUTLINE")
  display.text:SetPoint("TOP", display, "TOP", 0, 0)
  function display:Update()
    if C.outfitter.display ~= "1" then self:Hide() return end
    local names = {}
    for _, o in ipairs(db.outfits) do
      if o.kind ~= "special" and db.worn[o.name] then table.insert(names, o.name) end
    end
    local active = ActiveSpecials()
    for _, s in ipairs(specials) do
      local o = Special(s.id)
      if o and active[s.id] and not db.specialOff[s.id] and next(o.items) then table.insert(names, "|cff33ff33" .. o.name .. "|r") end
    end
    self.text:SetText(table.concat(names, ", "))
    self:SetShown(#names > 0)
  end
  of.display = display
  UpdateMovable(display)

  -- [[ events ]] ---------------------------------------------------------------------------------
  local events = CreateFrame("Frame")
  for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_TARGET_CHANGED", "UNIT_AURA",
    "UPDATE_SHAPESHIFT_FORM", "PLAYER_REGEN_ENABLED", "PLAYER_UNGHOST", "PLAYER_ALIVE", "PLAYER_DEAD",
    "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_STOP", "MIRROR_TIMER_START",
    "MIRROR_TIMER_STOP", "UNIT_INVENTORY_CHANGED" }) do
    events:RegisterEvent(e)
  end
  local last
  local function State()
    local on = ActiveSpecials()
    local keys = {}
    for k in pairs(on) do table.insert(keys, k) end
    table.sort(keys)
    return table.concat(keys, ",")
  end
  events:SetScript("OnEvent", pfScript("OnEvent", function(_, event, unit)
    if unit and (event == "UNIT_AURA" or event == "UNIT_INVENTORY_CHANGED" or event:find("^UNIT_SPELLCAST")) and unit ~= "player" then return end
    if event == "PLAYER_TARGET_CHANGED" then
      if C.outfitter.target ~= "1" then wipe(targetState) else TargetSpecials() end
    end
    if event == "UNIT_INVENTORY_CHANGED" then Refresh() return end
    if C.outfitter.auto ~= "1" and not pending then Refresh() return end
    -- what applies changed, or changes were waiting: wear again
    local state = State()
    if state ~= last or pending or event == "PLAYER_REGEN_ENABLED" then
      last = state
      Apply()
    else
      Refresh()
    end
  end))
  -- (riding and swimming have no event of their own: looked at twice a second)
  local tick = 0
  events:SetScript("OnUpdate", pfScript("OnUpdate", function(_, elapsed)
    tick = tick + (elapsed or 0)
    if tick < .5 then return end
    tick = 0
    if C.outfitter.auto == "1" then
      local state = State()
      if state ~= last or pending then last = state; Apply() end
    end
  end))

  function of.UpdateConfig() Refresh() end

  _G.SLASH_PFOUTFITTER1 = "/outfitter"
  _G.SlashCmdList.PFOUTFITTER = function(msg)
    msg = strtrim(msg or "")
    if msg ~= "" then of.Wear(msg) return end
    -- (the character window is opened by the player: opening a game window from addon code
    -- taints the window layout)
    if PaperDollFrame:IsVisible() then panel:Show() else Print(T["open the character window (C) and press Outfits"]) end
  end
end)
