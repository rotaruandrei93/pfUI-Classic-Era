-- Outfits: sets of gear worn with one click, accessory sets worn over them, and special outfits put
-- on by themselves (riding, dining, swimming, a city, a battleground, the Argent Dawn zones, a
-- stance or form, and Pepo's outfits for the target: boss, level 63, trash, beast / undead / demon
-- trash, critter). Takes the place of pfUI's equipment manager (which needs the game's equipment
-- sets: on the 1.14 Classic Era client they are switched off).
--
-- From Outfitter (by Baylord / John Stephen; pepopo978's version with Pepo's target outfits),
-- rebuilt for the 1.14 client in pfUI's look:
--  * the window is Outfitter's as it looked with pfUI on 1.12 (its own pfUI skin): docked right of
--    the character window, its button above the right slot column, groups that fold, a tick and a
--    menu arrow per outfit, a click selecting an outfit to tick its slots on the character (Enable
--    all / none), the New Outfit dialog, the Outfitter / Options / About tabs; /outfitter opens it;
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

  -- Outfitter's groups: an outfit with every slot ticked is a complete wardrobe (worn alone);
  -- others are mix-n-match, or accessories when marked so in their menu (both worn over it)
  local function Recategorize(o)
    if o.kind == "special" then return end
    local all = true
    for _, slot in ipairs(SLOTS) do if o.items[slot] == nil then all = false break end end
    local kind = all and "complete" or "partial"
    if kind ~= o.kind and db.worn[o.name] and kind == "complete" then
      -- (one complete outfit at a time)
      for _, other in ipairs(db.outfits) do if other ~= o and other.kind == "complete" then db.worn[other.name] = nil end end
    end
    o.kind = kind
  end
  of.Recategorize = Recategorize
  -- (outfits of earlier builds, once: their "partial" ones were the accessory outfits)
  if not db.groups then
    for _, o in ipairs(db.outfits) do if o.kind == "partial" then o.accessory = true end end
    db.groups = true
  end
  for _, o in ipairs(db.outfits) do Recategorize(o) end

  -- empty: no slots yet (ticked on the character window); otherwise all that is worn
  -- (Outfitter's "Use Current Outfit" and "Create Empty Outfit")
  function of.New(name, empty)
    name = strtrim(name or "")
    if name == "" or Find(name) then Print(T["give the outfit a name not used yet"]) return end
    local o = { name = name, kind = "partial", items = {} }
    if not empty then
      for _, slot in ipairs(SLOTS) do o.items[slot] = GetInventoryItemLink("player", slot) or false end
    end
    Recategorize(o)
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

  function of.Update(o) Snapshot(o, true); Print(format(T["%s updated from what you wear"], o.name)); if Refresh then Refresh() end end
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
  function of.ToggleSlot(o, slot, on)
    if on == nil then on = o.items[slot] == nil end
    if on then
      if o.items[slot] == nil then o.items[slot] = GetInventoryItemLink("player", slot) or false end
    else
      o.items[slot] = nil
    end
    Recategorize(o)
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

  -- [[ the window ]] -----------------------------------------------------------------------------
  -- As Outfitter's on 1.12 with pfUI (its own pfUI skin): a window docked right of the character
  -- window (and of the stats panel), opened with Outfitter's button above the right slot column;
  -- the outfits in groups that fold (complete wardrobes, mix-n-match, accessories, special
  -- occasions), each with a tick (worn) and an arrow (its menu); a click on an outfit selects it:
  -- ticks on the character's slots choose its slots, with Enable all / Enable none; New Outfit opens
  -- Outfitter's dialog (name, Use Current Outfit / Create Empty Outfit); tabs Outfitter, Options and
  -- About under it.
  db.folded = db.folded or {}
  local WIDTH, HEIGHT, ROW = 300, 400, 22
  local panel = CreateFrame("Frame", "pfOutfitterFrame", PaperDollFrame)
  panel:SetSize(WIDTH, HEIGHT)
  panel:SetFrameStrata("HIGH")
  panel:EnableMouse(true)
  CreateBackdrop(panel, nil, nil, .75)
  CreateBackdropShadow(panel)
  panel:Hide()
  of.panel = panel
  local selected, menu, dialog

  local function Place()
    panel:ClearAllPoints()
    -- (right of the window's border, which also holds the stats panel when it shows)
    local _, border = GetBorderSize()
    panel:SetPoint("TOPLEFT", CharacterFrame.backdrop or CharacterFrame, "TOPRIGHT", 2 * border + 2, -40)
  end
  -- the window manager leaves room for it (a second window opens right of it)
  local function Reserve(shown)
    local extra = 0
    if shown then
      local stats = pfUI.charpanel and pfUI.charpanel.panel
      extra = (stats and stats:IsShown() and stats:GetWidth() or 0) + WIDTH + 8
    end
    ReserveWindowSpace(CharacterFrame, "outfits", shown and extra or nil)
  end

  panel:SetScript("OnShow", pfScript("OnShow", function()
    Place()
    Reserve(true)
    Refresh()
  end))
  panel:SetScript("OnHide", pfScript("OnHide", function()
    Reserve(false)
    selected = nil
    if menu then menu:Hide() end
    if dialog then dialog:Hide() end
    if Refresh then Refresh() end
  end))

  -- Outfitter's button (its pfUI look), above the right slot column
  local toggle = CreateFrame("Button", "pfOutfitterButton", PaperDollFrame)
  toggle:SetSize(48, 24)
  toggle:SetNormalTexture("Interface\\AddOns\\pfUI\\img\\outfitter\\button")
  toggle:GetNormalTexture():SetTexCoord(0, 1, 0, .5)
  toggle:SetPushedTexture("Interface\\AddOns\\pfUI\\img\\outfitter\\button")
  toggle:GetPushedTexture():SetTexCoord(0, 1, .5, 1)
  toggle:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
  toggle:SetPoint("BOTTOMRIGHT", CharacterHandsSlot, "TOPRIGHT", 4, 4)
  toggle:SetScript("OnClick", pfScript("OnClick", function() panel:SetShown(not panel:IsShown()) end))
  toggle:SetScript("OnEnter", pfScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(T["Outfitter"], 1, 1, 1)
    GameTooltip:Show()
  end))
  toggle:SetScript("OnLeave", pfScript("OnLeave", function() GameTooltip:Hide() end))
  of.toggle = toggle

  panel.title = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  panel.title:SetPoint("TOP", panel, "TOP", 0, -6)
  panel.title:SetText(T["Outfitter"])
  panel.close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
  SkinCloseButton(panel.close, panel.backdrop or panel, -6, -6)
  panel.close:SetScript("OnClick", pfScript("OnClick", function() panel:Hide() end))

  -- the pages: Outfitter (the list), Options, About
  local pages = {}
  local function Page()
    local p = CreateFrame("Frame", nil, panel)
    p:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -24)
    p:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", 0, 0)
    p.heading = p:CreateFontString(nil, "OVERLAY")
    p.heading:SetFont(pfUI.font_default, 18, "OUTLINE")
    p.heading:SetTextColor(1, .82, 0)
    p.heading:SetPoint("TOP", p, "TOP", 0, -6)
    p.heading:SetText(T["Outfitter"])
    table.insert(pages, p)
    return p
  end
  local list, options, about = Page(), Page(), Page()
  options.heading:SetText(T["Options"])
  about.heading:SetText(T["About Outfitter"])

  local tabs = {}
  local function ShowPage(i)
    for j, p in ipairs(pages) do
      p:SetShown(i == j)
      tabs[j]:SetAlpha(i == j and 1 or .65)
      tabs[j].text:SetTextColor(1, i == j and 1 or .82, i == j and 1 or 0)
    end
    if i ~= 1 then selected = nil; if menu then menu:Hide() end end
    if Refresh then Refresh() end
  end
  -- (right to left, as Outfitter's: Outfitter, Options, About)
  for i, label in ipairs({ T["Outfitter"], T["Options"], T["About"] }) do
    local tab = CreateFrame("Button", nil, panel)
    tab:SetSize(76, 22)
    SkinButton(tab)
    tab:SetText(label)
    tab.text = tab:GetFontString()
    if i == 1 then
      tab:SetPoint("TOPRIGHT", panel, "BOTTOMRIGHT", 0, -6)
    else
      tab:SetPoint("TOPRIGHT", tabs[i - 1], "TOPLEFT", -6, 0)
    end
    tab:SetScript("OnClick", pfScript("OnClick", function() ShowPage(i) end))
    tabs[i] = tab
  end
  of.tabs = tabs

  -- [ Options ]: the module's settings (also in pfUI's settings: Character > Outfits)
  do
    local y = -40
    for _, o in ipairs({
      { "auto", T["Wear Special Outfits By Themselves (Riding, City, Forms, ...)"] },
      { "target", T["Outfits For The Target (Boss, Level 63, Trash, ...)"] },
      { "display", T["Show The Outfits Worn On Screen"] },
    }) do
      local cb = CreateFrame("CheckButton", nil, options, "UICheckButtonTemplate")
      cb:SetSize(16, 16)
      cb:SetPoint("TOPLEFT", options, "TOPLEFT", 14, y)
      SkinCheckbox(cb, 14)
      cb.text = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      cb.text:SetPoint("LEFT", cb, "RIGHT", 6, 0)
      cb.text:SetPoint("RIGHT", options, "RIGHT", -10, 0)
      cb.text:SetJustifyH("LEFT")
      cb.text:SetText(o[2])
      cb:SetScript("OnShow", pfScript("OnShow", function(self) self:SetChecked(C.outfitter[o[1]] == "1") end))
      cb:SetScript("OnClick", pfScript("OnClick", function(self)
        C.outfitter[o[1]] = self:GetChecked() and "1" or "0"
        if o[1] == "target" and C.outfitter.target ~= "1" then wipe(targetState) end
        Apply()
      end))
      y = y - 26
    end
  end

  -- [ About ]
  do
    local t = about:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    t:SetPoint("TOPLEFT", about, "TOPLEFT", 14, -40)
    t:SetPoint("RIGHT", about, "RIGHT", -14, 0)
    t:SetJustifyH("LEFT")
    t:SetSpacing(3)
    t:SetText(T["Outfitter by John Stephen (Baylord), with pepopo978's outfits for the target, rebuilt as a pfUI module for the 1.14 client."] ..
      "\n\n" .. T["Tick an outfit to wear it. Click an outfit to choose its slots with the ticks on the character. The arrow opens its menu."] ..
      "\n\n" .. T["Key bindings: Outfit 1 to 10. Chat: /outfitter <name>."])
  end

  -- [ the list ]
  local scroll = CreateFrame("ScrollFrame", nil, list, "pfUIScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", list, "TOPLEFT", 8, -32)
  scroll:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT", -6, 34)
  local content = scroll.Content
  local rows, headers = {}, {}
  of.rows, of.headers = rows, headers

  -- [ menus ] (pfUI's own small menu: Blizzard's drop down lists are left alone)
  menu = CreateFrame("Frame", "pfOutfitterMenu", UIParent)
  menu:SetFrameStrata("FULLSCREEN_DIALOG")
  menu:SetWidth(170)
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
    b.check = b:CreateTexture(nil, "OVERLAY")
    b.check:SetSize(14, 14)
    b.check:SetPoint("LEFT", b, "LEFT", 2, 0)
    b.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("LEFT", b, "LEFT", 18, 0)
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
  -- entries: { text, fn, checked }
  local function ShowMenu(owner, key, entries, point, relPoint)
    if menu:IsShown() and menu.key == key then menu:Hide() return end
    menu.key = key
    for i, e in ipairs(entries) do
      local b = MenuItem(i)
      b.text:SetText(e[1])
      b.fn = e[2]
      b.check:SetShown(e[3] and true or false)
      b:Show()
    end
    for i = #entries + 1, #menu.items do menu.items[i]:Hide() end
    menu:SetHeight(#entries * 16 + 8)
    menu:ClearAllPoints()
    menu:SetPoint(point or "TOPRIGHT", owner, relPoint or "BOTTOMRIGHT", 0, -2)
    menu:Show()
  end
  of.ShowMenu = ShowMenu

  local OpenDialog
  -- an outfit's menu (Outfitter's: disable, rename, delete, update to the current outfit, its group)
  local function OutfitMenu(owner, o)
    local entries = {}
    if o.kind == "special" then
      table.insert(entries, { T["Disable"], function() db.specialOff[o.special] = not db.specialOff[o.special] or nil; Apply() end,
        db.specialOff[o.special] })
    else
      table.insert(entries, { T["Rename"], function() OpenDialog(o) end })
    end
    table.insert(entries, { T["Update to current outfit"], function() of.Update(o) end })
    if o.kind == "partial" then
      table.insert(entries, { T["Mix-n-match"], function() o.accessory = nil; Refresh() end, not o.accessory })
      table.insert(entries, { T["Accessories"], function() o.accessory = true; Refresh() end, o.accessory })
    end
    if o.kind ~= "special" then
      table.insert(entries, { "|cffff5555" .. DELETE .. "|r", function()
        if selected == o then selected = nil end
        of.Delete(o)
      end })
    end
    ShowMenu(owner, o, entries)
  end

  -- the tick: wears or takes off (special: switches on and off)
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
  -- a click on the outfit: selected, its slots ticked on the character (again: unselected)
  local function Select(o)
    menu:Hide()
    selected = selected ~= o and o or nil
    Refresh()
  end
  of.Select = Select

  local function Row(i)
    local row = rows[i]
    if row then return row end
    row = CreateFrame("Button", nil, content)
    row:SetHeight(ROW)
    row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
    row.check:SetSize(16, 16)
    row.check:SetPoint("LEFT", row, "LEFT", 16, 0)
    SkinCheckbox(row.check, 14)
    row.arrow = CreateFrame("Button", nil, row)
    SkinArrowButton(row.arrow, "down", 16)
    row.arrow:SetPoint("RIGHT", row, "RIGHT", -6, 0)
    row.text = row:CreateFontString(nil, "OVERLAY")
    row.text:SetFont(pfUI.font_default, 13, "OUTLINE")
    row.text:SetPoint("LEFT", row.check, "RIGHT", 8, 0)
    row.text:SetPoint("RIGHT", row.arrow, "LEFT", -4, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    -- selected: Outfitter's gold bar
    row.lit = row:CreateTexture(nil, "BACKGROUND")
    row.lit:SetAllPoints()
    row.lit:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    row.lit:SetBlendMode("ADD")
    row.lit:SetVertexColor(1, .82, 0, .8)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    row:GetHighlightTexture():SetAlpha(.25)
    row.check:SetScript("OnClick", pfScript("OnClick", function() if row.outfit then Toggle(row.outfit) end end))
    row:SetScript("OnClick", pfScript("OnClick", function() if row.outfit then Select(row.outfit) end end))
    row.arrow:SetScript("OnClick", pfScript("OnClick", function() if row.outfit then OutfitMenu(row.arrow, row.outfit) end end))
    row:SetScript("OnEnter", pfScript("OnEnter", function(self)
      local o = self.outfit
      if not o then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(o.name, 1, 1, 1)
      for _, slot in ipairs(SLOTS) do
        local link = o.items[slot]
        if link then GameTooltip:AddLine(link) elseif link == false then GameTooltip:AddLine("|cff999999" .. T["(empty)"] .. "|r") end
      end
      if not next(o.items) then GameTooltip:AddLine(T["no slots yet: click it and tick them on the character"], .8, .8, .8, true) end
      GameTooltip:Show()
    end))
    row:SetScript("OnLeave", pfScript("OnLeave", function() GameTooltip:Hide() end))
    rows[i] = row
    return row
  end

  -- the groups' headers: - / + folds the group away and back
  local function Header(i)
    local h = headers[i]
    if h then return h end
    h = CreateFrame("Button", nil, content)
    h:SetHeight(ROW)
    h.sign = CreateFrame("Frame", nil, h)
    h.sign:SetSize(12, 12)
    h.sign:SetPoint("LEFT", h, "LEFT", 2, 0)
    CreateBackdrop(h.sign, nil, true)
    h.sign.text = h.sign:CreateFontString(nil, "OVERLAY", "GameFontWhite")
    h.sign.text:SetPoint("CENTER", h.sign, "CENTER", 0, 1)
    h.text = h:CreateFontString(nil, "OVERLAY")
    h.text:SetFont(pfUI.font_default, 13, "OUTLINE")
    h.text:SetPoint("LEFT", h.sign, "RIGHT", 8, 0)
    h:SetScript("OnClick", pfScript("OnClick", function(self)
      db.folded[self.group] = not db.folded[self.group] or nil
      menu:Hide()
      Refresh()
    end))
    headers[i] = h
    return h
  end

  -- the slot ticks on the character window while an outfit is selected (Outfitter's slot enables)
  local ticks = {}
  local function Tick(slot)
    if ticks[slot] then return ticks[slot] end
    local button = _G["Character" .. SLOT_NAMES[slot]]
    if not button then return end
    local cb = CreateFrame("CheckButton", nil, button, "UICheckButtonTemplate")
    cb:SetSize(16, 16)
    cb:SetFrameLevel(button:GetFrameLevel() + 5)
    cb:SetPoint("TOPLEFT", button, "TOPLEFT", -2, 2)
    SkinCheckbox(cb, 14)
    cb:SetScript("OnClick", pfScript("OnClick", function(self) if selected then of.ToggleSlot(selected, slot, self:GetChecked() and true or false) end end))
    cb:Hide()
    ticks[slot] = cb
    return cb
  end
  of.ticks = ticks

  -- Enable none / Enable all, at the top of the character window while an outfit is selected
  local function TopButton(label, point, x, fn)
    local b = CreateFrame("Button", nil, PaperDollFrame)
    b:SetSize(82, 18)
    b:SetFrameLevel(PaperDollFrame:GetFrameLevel() + 10)
    -- (the character window's own area: its border runs 10 in from the left, 30 from the right)
    b:SetPoint(point, CharacterFrame, point, x, -16)
    SkinButton(b)
    b:SetText(label)
    b:SetScript("OnClick", pfScript("OnClick", fn))
    b:Hide()
    return b
  end
  local enableNone = TopButton(T["Enable none"], "TOPLEFT", 18, function()
    if selected then for _, slot in ipairs(SLOTS) do selected.items[slot] = nil end; Recategorize(selected); Refresh() end
  end)
  local enableAll = TopButton(T["Enable all"], "TOPRIGHT", -38, function()
    if selected then for _, slot in ipairs(SLOTS) do of.ToggleSlot(selected, slot, true) end end
  end)
  of.enableNone, of.enableAll = enableNone, enableAll

  -- New Outfit
  local newButton = CreateFrame("Button", "pfOutfitterNewButton", list)
  newButton:SetSize(140, 20)
  newButton:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT", -9, 8)
  SkinButton(newButton)
  newButton:SetText(T["New Outfit"])
  newButton:SetScript("OnClick", pfScript("OnClick", function() OpenDialog() end))
  of.newButton = newButton

  -- [ Outfitter's New Outfit dialog ]: Name, "Create using" (current outfit or empty), Okay, Cancel
  dialog = CreateFrame("Frame", "pfOutfitterDialog", UIParent)
  dialog:SetFrameStrata("DIALOG")
  dialog:SetToplevel(true)
  dialog:SetSize(290, 128)
  CreateBackdrop(dialog, nil, nil, .9)
  CreateBackdropShadow(dialog)
  dialog:EnableMouse(true)
  dialog:Hide()
  of.dialog = dialog
  table.insert(UISpecialFrames, "pfOutfitterDialog")
  dialog.title = dialog:CreateFontString(nil, "OVERLAY")
  dialog.title:SetFont(pfUI.font_default, 13, "OUTLINE")
  dialog.title:SetTextColor(1, .82, 0)
  dialog.title:SetPoint("TOP", dialog, "TOP", 0, -8)
  local nameLabel = dialog:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  nameLabel:SetPoint("TOPRIGHT", dialog, "TOPLEFT", 100, -38)
  nameLabel:SetText(T["Name:"])
  local nameBox = CreateFrame("EditBox", "pfOutfitterNameBox", dialog)
  nameBox:SetSize(165, 20)
  nameBox:SetPoint("LEFT", nameLabel, "RIGHT", 8, 0)
  nameBox:SetAutoFocus(false)
  nameBox:SetFontObject(GameFontWhite)
  nameBox:SetTextInsets(4, 4, 0, 0)
  CreateBackdrop(nameBox, nil, true)
  of.nameBox = nameBox
  local usingLabel = dialog:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  usingLabel:SetPoint("TOPRIGHT", dialog, "TOPLEFT", 100, -68)
  usingLabel:SetText(T["Create using:"])
  local using = CreateFrame("Button", "pfOutfitterCreateUsing", dialog)
  using:SetSize(165, 20)
  using:SetPoint("LEFT", usingLabel, "RIGHT", 8, 0)
  SkinButton(using)
  using.arrow = using:CreateTexture(nil, "OVERLAY")
  using.arrow:SetSize(10, 10)
  using.arrow:SetPoint("RIGHT", using, "RIGHT", -5, 0)
  using.arrow:SetTexture(pfUI.media["img:down"])
  using.value = 1
  local USING = { T["Use Current Outfit"], T["Create Empty Outfit"] }
  local function SetUsing(i) using.value = i; using:SetText(USING[i]) end
  using:SetScript("OnClick", pfScript("OnClick", function(self)
    ShowMenu(self, "using", {
      { USING[1], function() SetUsing(1) end, using.value == 1 },
      { USING[2], function() SetUsing(2) end, using.value == 2 },
    }, "TOPLEFT", "BOTTOMLEFT")
  end))
  of.using, of.SetUsing = using, SetUsing

  local function Okay()
    local name = nameBox:GetText()
    local o
    if dialog.outfit then
      of.Rename(dialog.outfit, name)
    else
      o = of.New(name, using.value == 2)
      if not o then return end
      -- (selected: its slots show on the character, as in Outfitter)
      selected = o
    end
    nameBox:ClearFocus()
    dialog:Hide()
    Refresh()
  end
  local function DialogButton(label, point, x, fn)
    local b = CreateFrame("Button", nil, dialog)
    b:SetSize(100, 20)
    b:SetPoint(point, dialog, point, x, 10)
    SkinButton(b)
    b:SetText(label)
    b:SetScript("OnClick", pfScript("OnClick", fn))
    return b
  end
  dialog.okay = DialogButton(OKAY, "BOTTOMLEFT", 30, Okay)
  dialog.cancel = DialogButton(CANCEL, "BOTTOMRIGHT", -30, function() dialog:Hide() end)
  nameBox:SetScript("OnEscapePressed", pfScript("OnEscapePressed", function() dialog:Hide() end))
  nameBox:SetScript("OnEnterPressed", pfScript("OnEnterPressed", function() Okay() end))
  dialog:SetScript("OnHide", pfScript("OnHide", function() nameBox:ClearFocus(); if menu.key == "using" then menu:Hide() end end))

  -- (o: rename that outfit; none: a new one)
  OpenDialog = function(o)
    menu:Hide()
    dialog.outfit = o
    dialog.title:SetText(o and T["Rename Outfit"] or T["New Outfit"])
    nameBox:SetText(o and o.name or "")
    usingLabel:SetShown(not o)
    using:SetShown(not o)
    SetUsing(1)
    dialog:SetHeight(o and 98 or 128)
    dialog:ClearAllPoints()
    dialog:SetPoint("TOP", panel, "TOP", 0, -60)
    dialog:Show()
    nameBox:SetFocus()
  end
  of.OpenDialog = OpenDialog

  local GROUPS = {
    { "complete", T["Complete wardrobes"] }, { "partial", T["Mix-n-match"] },
    { "accessory", T["Accessories"] }, { "special", T["Special occasions"] },
  }
  local function Group(o)
    if o.kind == "partial" and o.accessory then return "accessory" end
    return o.kind
  end
  Refresh = function()
    if not panel:IsShown() then selected = nil end
    -- the slot ticks and Enable all / none: while an outfit is selected
    for _, slot in ipairs(SLOTS) do
      local cb = Tick(slot)
      if cb then
        cb:SetShown(selected and true or false)
        if selected then cb:SetChecked(selected.items[slot] ~= nil) end
      end
    end
    enableNone:SetShown(selected and true or false)
    enableAll:SetShown(selected and true or false)
    if of.display then of.display:Update() end
    if not panel:IsShown() then return end

    local width = scroll:GetWidth() - 8
    if width <= 0 then width = WIDTH - 22 end
    local y, r = 0, 0
    local active = ActiveSpecials()
    for gi, g in ipairs(GROUPS) do
      local h = Header(gi)
      h.group = g[1]
      h:ClearAllPoints()
      h:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
      h:SetWidth(width)
      h.sign.text:SetText(db.folded[g[1]] and "+" or "-")
      h.text:SetText(g[2])
      y = y + ROW
      if not db.folded[g[1]] then
        for _, o in ipairs(db.outfits) do
          if Group(o) == g[1] then
            r = r + 1
            local row = Row(r)
            row.outfit = o
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
            row:SetWidth(width)
            local count = Count(o)
            if o.kind == "special" then
              row.check:SetChecked(not db.specialOff[o.special])
              if db.specialOff[o.special] then
                row.text:SetTextColor(1, .2, .2)
              elseif active[o.special] and count > 0 then
                row.text:SetTextColor(.2, 1, .2)
              else
                row.text:SetTextColor(1, .82, 0)
              end
              row.text:SetAlpha(count == 0 and .5 or 1)
            else
              row.check:SetChecked(db.worn[o.name] and true or false)
              row.text:SetTextColor(1, .82, 0)
              row.text:SetAlpha(1)
            end
            row.text:SetText(o.name)
            row.lit:SetShown(selected == o)
            row:Show()
            y = y + ROW
          end
        end
      end
    end
    for i = r + 1, #rows do rows[i]:Hide() end
    content:SetHeight(math.max(1, y))
    if content.SetWidth then content:SetWidth(width) end
    scroll:UpdateScrollChildRect()
  end
  of.Refresh = Refresh
  ShowPage(1)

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
    if PaperDollFrame:IsVisible() then panel:Show() else Print(T["open the character window (C) and press Outfitter's button"]) end
  end
end)
