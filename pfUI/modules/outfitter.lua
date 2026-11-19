-- Outfits: sets of gear worn with one click, accessory sets worn over them, and special outfits put
-- on by themselves (riding, dining, swimming, a city, a battleground, the Argent Dawn zones, a
-- stance or form, and Pepo's outfits for the target: boss, level 63, trash, beast / undead / demon
-- trash, critter). Takes the place of pfUI's equipment manager (which needs the game's equipment
-- sets: on the 1.14 Classic Era client they are switched off).
--
-- From Outfitter (by Baylord / John Stephen; pepopo978's version with Pepo's target outfits),
-- rebuilt for the 1.14 client in pfUI's look:
--  * the outfit list is a pfUI panel beside the character window (in the stats panel's place while
--    open), opened with the Outfits button on the character window or /outfitter; the slots of an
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

  local pending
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
              -- (an item no longer in the bags: nothing to wait for)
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

  function of.New(name, kind)
    name = strtrim(name or "")
    if name == "" or Find(name) then Print(T["give the outfit a name not used yet"]) return end
    local o = { name = name, kind = kind == "partial" and "partial" or "complete", items = {} }
    -- a complete outfit starts from what is worn; an accessory outfit with no slots (tick them)
    if o.kind == "complete" then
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
    Apply()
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
  local panel = CreateFrame("Frame", "pfOutfitterPanel", PaperDollFrame)
  panel:SetWidth(200)
  CreateBackdrop(panel, nil, nil, .85)
  CreateBackdropShadow(panel)
  panel:Hide()
  of.panel = panel
  local selected, editing

  local function PlacePanel()
    local anchor = CharacterFrame.backdrop or CharacterFrame
    local _, border = GetBorderSize()
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", anchor, "TOPRIGHT", border * 2 + 2, 0)
    panel:SetPoint("BOTTOMLEFT", anchor, "BOTTOMRIGHT", border * 2 + 2, 0)
  end

  -- (the stats panel shares the place: it steps aside while the outfits are open)
  panel:SetScript("OnShow", pfScript("OnShow", function()
    PlacePanel()
    -- (the window manager leaves room for the panel, or the next window opens under it)
    local _, border = GetBorderSize()
    ReserveWindowSpace(CharacterFrame, "outfits", panel:GetWidth() + border * 2 + 4)
    if pfUI.charpanel and pfUI.charpanel.panel then pfUI.charpanel.panel:SetAlpha(0) end
    Refresh()
  end))
  panel:SetScript("OnHide", pfScript("OnHide", function()
    ReserveWindowSpace(CharacterFrame, "outfits", nil)
    if pfUI.charpanel and pfUI.charpanel.panel then pfUI.charpanel.panel:SetAlpha(1) end
    editing = nil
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
  title:SetPoint("TOP", panel, "TOP", 0, -8)
  title:SetText(T["Outfits"])

  local scroll = CreateFrame("ScrollFrame", nil, panel, "pfUIScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, -28)
  scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -4, 84)
  local content = scroll.Content
  local rows, headers = {}, {}

  local function Row(i)
    local row = rows[i]
    if row then return row end
    row = CreateFrame("Button", nil, content)
    row:SetHeight(18)
    row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
    row.check:SetSize(16, 16)
    row.check:SetPoint("LEFT", row, "LEFT", 2, 0)
    SkinCheckbox(row.check, 14)
    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontWhite")
    row.text:SetPoint("LEFT", row.check, "RIGHT", 4, 0)
    row.text:SetPoint("RIGHT", row, "RIGHT", -4, 0)
    row.text:SetJustifyH("LEFT")
    row.hl = row:CreateTexture(nil, "BACKGROUND")
    row.hl:SetAllPoints()
    row.hl:SetColorTexture(1, .82, 0, .15)
    row.check:SetScript("OnClick", pfScript("OnClick", function(self)
      local o = row.outfit
      if not o then return end
      if o.kind == "special" then
        db.specialOff[o.special] = not self:GetChecked() or nil
        Apply()
      elseif o.kind == "complete" and not self:GetChecked() then
        db.worn[o.name] = nil
        Refresh()
      else
        of.Wear(o.name)
      end
    end))
    row:SetScript("OnClick", pfScript("OnClick", function()
      selected = row.outfit
      Refresh()
    end))
    row:SetScript("OnEnter", pfScript("OnEnter", function(self)
      local o = self.outfit
      if not o then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(o.name, 1, 1, 1)
      for _, slot in ipairs(SLOTS) do
        local link = o.items[slot]
        if link then GameTooltip:AddLine(link) elseif link == false then GameTooltip:AddLine("|cff999999" .. T["(empty)"] .. "|r") end
      end
      if not next(o.items) then GameTooltip:AddLine(T["no slots yet: select it, press Slots and tick them on the character"], .8, .8, .8, true) end
      GameTooltip:Show()
    end))
    row:SetScript("OnLeave", pfScript("OnLeave", function() GameTooltip:Hide() end))
    rows[i] = row
    return row
  end

  local function Header(i, text)
    local h = headers[i]
    if not h then
      h = content:CreateFontString(nil, "OVERLAY")
      h:SetFont(pfUI.font_default, 12, "OUTLINE")
      h:SetTextColor(1, .82, 0)
      headers[i] = h
    end
    h:SetText(text)
    return h
  end

  -- the slot ticks on the character window while an outfit's slots are edited
  local ticks = {}
  local function Tick(slot)
    if ticks[slot] then return ticks[slot] end
    local button = _G["Character" .. SLOT_NAMES[slot]]
    if not button then return end
    local cb = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    cb:SetSize(16, 16)
    cb:SetFrameStrata("HIGH")
    cb:SetPoint("TOPLEFT", button, "TOPLEFT", -2, 2)
    SkinCheckbox(cb, 14)
    cb:SetScript("OnClick", pfScript("OnClick", function() if editing then of.ToggleSlot(editing, slot) end end))
    ticks[slot] = cb
    return cb
  end

  -- the buttons under the list
  local function Btn(label, x, y, fn)
    local b = CreateFrame("Button", nil, panel)
    b:SetSize(60, 18)
    b:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", x, y)
    SkinButton(b)
    b:SetText(label)
    b:SetScript("OnClick", pfScript("OnClick", fn))
    return b
  end
  local nameBox = CreateFrame("EditBox", nil, panel)
  nameBox:SetSize(188, 18)
  nameBox:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 6, 58)
  nameBox:SetAutoFocus(false)
  nameBox:SetFontObject(GameFontWhite)
  CreateBackdrop(nameBox, nil, true)
  nameBox:SetScript("OnEscapePressed", pfScript("OnEscapePressed", function(self) self:ClearFocus() end))
  nameBox:SetScript("OnEnterPressed", pfScript("OnEnterPressed", function(self) self:ClearFocus() end))
  of.nameBox = nameBox
  local function BoxName() return nameBox:GetText() end
  Btn(T["New"], 6, 32, function() selected = of.New(BoxName(), "complete") or selected; nameBox:SetText("") end)
  Btn(T["New Acc."], 70, 32, function() selected = of.New(BoxName(), "partial") or selected; nameBox:SetText("") end)
  Btn(T["Rename"], 134, 32, function() if selected and selected.kind ~= "special" then of.Rename(selected, BoxName()); nameBox:SetText("") end end)
  Btn(T["Slots"], 6, 8, function()
    if not selected then return end
    editing = editing ~= selected and selected or nil
    Refresh()
  end)
  Btn(T["Update"], 70, 8, function() if selected then of.Update(selected); Refresh() end end)
  Btn(DELETE, 134, 8, function() if selected and selected.kind ~= "special" then of.Delete(selected); selected = nil end end)

  Refresh = function()
    if not panel:IsShown() then
      for _, cb in pairs(ticks) do cb:Hide() end
      if of.display then of.display:Update() end
      return
    end
    local width = scroll:GetWidth() - 10
    if width <= 0 then width = 180 end
    local y, r = 0, 0
    local groups = {
      { "complete", T["Outfits"] }, { "partial", T["Accessories"] }, { "special", T["Special Occasions"] },
    }
    local active = ActiveSpecials()
    for gi, g in ipairs(groups) do
      local h = Header(gi, g[2])
      h:ClearAllPoints()
      h:SetPoint("TOPLEFT", content, "TOPLEFT", 2, -y)
      y = y + 16
      for _, o in ipairs(db.outfits) do
        if o.kind == g[1] then
          r = r + 1
          local row = Row(r)
          row.outfit = o
          row:ClearAllPoints()
          row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
          row:SetWidth(width)
          local count = Count(o)
          local name = o.name
          if o.kind == "special" then
            row.check:SetChecked(not db.specialOff[o.special])
            if active[o.special] and count > 0 then name = "|cff33ff33" .. name .. "|r" end
          else
            row.check:SetChecked(db.worn[o.name] and true or false)
          end
          row.text:SetText(name .. (count > 0 and (" |cff999999(" .. count .. ")|r") or ""))
          row.text:SetAlpha(o.kind == "special" and count == 0 and .5 or 1)
          row.hl:SetShown(o == selected)
          row:Show()
          y = y + 19
        end
      end
      y = y + 4
    end
    for i = r + 1, #rows do rows[i]:Hide() end
    content:SetHeight(math.max(1, y))
    scroll:UpdateScrollChildRect()
    for _, slot in ipairs(SLOTS) do
      local cb = Tick(slot)
      if cb then
        cb:SetShown(editing and true or false)
        if editing then cb:SetChecked(editing.items[slot] ~= nil) end
      end
    end
    title:SetText(editing and format(T["Slots of %s"], editing.name) or T["Outfits"])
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
