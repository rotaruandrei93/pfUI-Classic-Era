-- Action sets: the action bars saved as named sets and put back with one click or a macro
-- (/sas swap <name>), bar by bar.
--
-- From SimpleActionSets (Brodrick, Weird Vibes), rebuilt for the 1.14 client:
--  * The 1.14 client tells what is on a button (GetActionInfo: spell ID, macro, item ID), so a set
--    keeps those instead of tooltip texts, and puts them back with PickupSpell / PickupMacro /
--    PickupItem and PlaceAction.
--  * Action buttons cannot be changed in combat: a set chosen in combat is put on when it ends.
--  * The 120-button editor of SimpleActionSets is left out; sets are made from the bars as they are.
pfUI:RegisterModule("actionsets", function ()
  if not pfUI_Compat114 then return end
  if IsAddOnLoaded("SimpleActionSets") then return end

  local as = CreateFrame("Frame", "pfActionSets", UIParent)
  pfUI.actionsets = as
  local BARS, PERBAR = 10, 12

  local function DB()
    _G.pfUI_cache = _G.pfUI_cache or {}
    pfUI_cache.actionsets = pfUI_cache.actionsets or {}
    local key = (GetRealmName() or "?") .. ":" .. (UnitName("player") or "?")
    pfUI_cache.actionsets[key] = pfUI_cache.actionsets[key] or {}
    return pfUI_cache.actionsets[key]
  end
  as.DB = DB

  local BARNAMES = {
    T["Main Bar"], T["Main Bar, Page 2"], T["Right Bar"], T["Right Bar 2"], T["Bottom Right Bar"],
    T["Bottom Left Bar"], T["Stance 1 (Battle, Cat, Stealth)"], T["Stance 2 (Defensive)"],
    T["Stance 3 (Berserker, Bear)"], T["Stance 4 (Moonkin)"],
  }
  as.BARNAMES = BARNAMES

  -- [[ what is on one button ]] --
  function as.Read(slot)
    local kind, id = GetActionInfo(slot)
    if kind == "spell" and id then
      return { kind = "spell", id = id, name = GetSpellInfo(id) }
    elseif kind == "macro" and id then
      local name = GetMacroInfo(id)
      if name then return { kind = "macro", name = name } end
    elseif kind == "item" and id then
      return { kind = "item", id = id, name = GetItemInfo(id) }
    end
  end

  local function Same(a, b)
    if not a or not b then return a == b end
    if a.kind ~= b.kind then return false end
    if a.kind == "macro" then return a.name == b.name end
    return a.id == b.id
  end

  -- puts one action on a button; false when it is not there to be put (unknown spell, no macro)
  function as.Place(slot, action)
    if Same(as.Read(slot), action) then return true end
    ClearCursor()
    if not action then
      PickupAction(slot)
      ClearCursor()
      return true
    end
    if action.kind == "spell" then
      if not IsSpellKnown(action.id) then return false end
      PickupSpell(action.id)
    elseif action.kind == "macro" then
      if not GetMacroIndexByName(action.name) or GetMacroIndexByName(action.name) == 0 then return false end
      PickupMacro(action.name)
    elseif action.kind == "item" then
      PickupItem(action.id)
    end
    if not CursorHasSpell() and not CursorHasMacro() and not CursorHasItem() then
      ClearCursor()
      return false
    end
    PlaceAction(slot)
    ClearCursor()
    return true
  end

  -- [[ sets ]] --
  function as.Save(name, bars)
    if not name or name == "" then return end
    local set = { bars = {}, slots = {} }
    for bar = 1, BARS do
      if bars[bar] then
        set.bars[bar] = true
        for i = 1, PERBAR do
          local slot = (bar - 1) * PERBAR + i
          set.slots[slot] = as.Read(slot) or false
        end
      end
    end
    DB()[name] = set
    as.Refresh()
    return set
  end

  function as.Delete(name)
    DB()[name] = nil
    if as.selected == name then as.selected = nil end
    as.Refresh()
  end

  function as.Apply(name)
    local set = DB()[name]
    if not set then
      DEFAULT_CHAT_FRAME:AddMessage("|cff33ffccpf|rUI: " .. T["No action set named"] .. " '" .. tostring(name) .. "'")
      return
    end
    if InCombatLockdown() then
      UIErrorsFrame:AddMessage(T["The action set is put on after the fight"], 1, 1, 0)
      AfterCombat("actionsets", function() as.Apply(name) end)
      return
    end
    local missing = 0
    for bar in pairs(set.bars) do
      for i = 1, PERBAR do
        local slot = (bar - 1) * PERBAR + i
        local action = set.slots[slot] or nil
        if not (C.actionsets.skipempty == "1" and not action) then
          if not as.Place(slot, action) then missing = missing + 1 end
        end
      end
    end
    as.current = name
    if missing > 0 then
      DEFAULT_CHAT_FRAME:AddMessage("|cff33ffccpf|rUI: " .. string.format(T["Action set '%s': %d actions could not be put back (not known or no macro)"], name, missing))
    end
    as.Refresh()
  end

  -- [[ window ]] --
  local function Label(parent, text, size)
    local f = parent:CreateFontString(nil, "OVERLAY")
    f:SetFont(pfUI.font_default, size or C.global.font_size, "OUTLINE")
    f:SetText(text or "")
    return f
  end
  local function Button(parent, text, width, fn)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetWidth(width)
    b:SetHeight(20)
    b:SetText(text)
    SkinButton(b)
    b:SetScript("OnClick", pfScript("OnClick", fn))
    return b
  end

  local SETROWS = 12
  function as.CreateWindow()
    if as.window then return as.window end
    local f = CreateFrame("Frame", "pfActionSetsFrame", UIParent)
    as.window = f
    f:SetWidth(440)
    f:SetHeight(330)
    f:SetPoint("CENTER", 0, 60)
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", pfScript("OnDragStart", function(self) self:StartMoving() end))
    f:SetScript("OnDragStop", pfScript("OnDragStop", function(self) self:StopMovingOrSizing() end))
    CreateBackdrop(f, nil, nil, .8)
    CreateBackdropShadow(f)
    table.insert(UISpecialFrames, "pfActionSetsFrame")
    f:Hide()

    f.title = Label(f, T["Action Sets"], C.global.font_size + 2)
    f.title:SetPoint("TOP", 0, -8)
    f.close = CreateFrame("Button", nil, f)
    SkinCloseButton(f.close, f, -6, -6)
    f.close:SetScript("OnClick", pfScript("OnClick", function() f:Hide() end))

    -- left: the sets
    f.list = CreateFrame("Frame", nil, f)
    f.list:SetPoint("TOPLEFT", 10, -32)
    f.list:SetWidth(170)
    f.list:SetHeight(SETROWS * 20 + 4)
    CreateBackdrop(f.list, nil, true)
    f.list:EnableMouseWheel(true)
    f.list:SetScript("OnMouseWheel", pfScript("OnMouseWheel", function(self, delta)
      as.offset = (as.offset or 0) - delta
      as.Refresh()
    end))
    f.rows = {}
    for i = 1, SETROWS do
      local r = CreateFrame("Button", nil, f.list)
      r:SetHeight(20)
      r:SetPoint("TOPLEFT", 2, -2 - (i - 1) * 20)
      r:SetPoint("RIGHT", f.list, "RIGHT", -2, 0)
      r.text = Label(r, "")
      r.text:SetPoint("LEFT", 6, 0)
      r.text:SetPoint("RIGHT", -6, 0)
      r.text:SetJustifyH("LEFT")
      r.hl = r:CreateTexture(nil, "BACKGROUND")
      r.hl:SetAllPoints()
      local cr, cg, cb = GetHighlightColor()
      r.hl:SetColorTexture(cr, cg, cb, .25)
      r.hl:Hide()
      r:SetScript("OnClick", pfScript("OnClick", function(self)
        as.selected = self.name
        as.LoadChecks(self.name)
        f.name:SetText(self.name or "")
        as.Refresh()
      end))
      r:SetScript("OnDoubleClick", pfScript("OnDoubleClick", function(self) if self.name then as.Apply(self.name) end end))
      f.rows[i] = r
    end

    -- right: name, bars, buttons
    f.nameLabel = Label(f, T["Name"])
    f.nameLabel:SetPoint("TOPLEFT", f.list, "TOPRIGHT", 12, -2)
    f.name = CreateTextBox("pfActionSetsName", f)
    f.name:SetHeight(20)
    f.name:SetPoint("TOPLEFT", f.nameLabel, "BOTTOMLEFT", 0, -4)
    f.name:SetPoint("RIGHT", f, "RIGHT", -10, 0)
    f.name:SetScript("OnEscapePressed", pfScript("OnEscapePressed", function(self) self:ClearFocus() end))
    f.name:SetScript("OnEnterPressed", pfScript("OnEnterPressed", function(self) self:ClearFocus() end))

    f.checks = {}
    for bar = 1, BARS do
      local c = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
      c:SetWidth(18)
      c:SetHeight(18)
      c:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -6 - (bar - 1) * 19)
      SkinCheckbox(c, 14)
      c.label = Label(c, BARNAMES[bar], C.global.font_size - 1)
      c.label:SetPoint("LEFT", c, "RIGHT", 6, 0)
      c:SetChecked(true)
      f.checks[bar] = c
    end

    f.save = Button(f, T["Save"], 74, function()
      local name = f.name:GetText()
      if not name or name == "" then return end
      local bars = {}
      for bar = 1, BARS do bars[bar] = f.checks[bar]:GetChecked() and true or nil end
      as.Save(name, bars)
      as.selected = name
      as.Refresh()
    end)
    f.save:SetPoint("BOTTOMLEFT", f.list, "BOTTOMRIGHT", 12, 0)
    f.apply = Button(f, T["Apply"], 74, function() if as.selected then as.Apply(as.selected) end end)
    f.apply:SetPoint("LEFT", f.save, "RIGHT", 6, 0)
    f.delete = Button(f, DELETE or T["Delete"], 74, function() if as.selected then as.Delete(as.selected) end end)
    f.delete:SetPoint("LEFT", f.apply, "RIGHT", 6, 0)

    f.hint = Label(f, T["Macro: /sas swap <name>"], C.global.font_size - 1)
    f.hint:SetPoint("BOTTOMLEFT", 12, 10)
    f.hint:SetTextColor(.7, .7, .7)
    f.current = Label(f, "", C.global.font_size - 1)
    f.current:SetPoint("BOTTOMRIGHT", -12, 10)

    f:SetScript("OnShow", pfScript("OnShow", function() as.Refresh() end))
    return f
  end

  -- the bars a set was saved with are ticked when it is chosen
  function as.LoadChecks(name)
    local set = name and DB()[name]
    if not set or not as.window then return end
    for bar = 1, BARS do as.window.checks[bar]:SetChecked(set.bars[bar] and true or false) end
  end

  function as.Names()
    local names = {}
    for name in pairs(DB()) do table.insert(names, name) end
    table.sort(names, function(a, b) return string.lower(a) < string.lower(b) end)
    return names
  end

  function as.Refresh()
    local f = as.window
    if not f or not f:IsShown() then return end
    local names = as.Names()
    as.offset = math.max(0, math.min(as.offset or 0, table.getn(names) - SETROWS))
    for i = 1, SETROWS do
      local r = f.rows[i]
      local name = names[i + as.offset]
      r.name = name
      if name then
        r.text:SetText(name)
        if name == as.current then r.text:SetTextColor(.2, 1, .8) else r.text:SetTextColor(1, 1, 1) end
        if name == as.selected then r.hl:Show() else r.hl:Hide() end
        r:Show()
      else
        r:Hide()
      end
    end
    if as.selected then f.apply:Enable(); f.delete:Enable() else f.apply:Disable(); f.delete:Disable() end
    f.current:SetText(as.current and (T["Last applied"] .. ": " .. as.current) or "")
  end

  function as.Toggle()
    local f = as.CreateWindow()
    if f:IsShown() then f:Hide() else f:Show() end
  end

  -- [[ slash command: /sas, /sas swap <name>, /sas save <name>, /sas delete <name> ]] --
  _G.SLASH_PFACTIONSETS1 = "/sas"
  _G.SLASH_PFACTIONSETS2 = "/actionsets"
  SlashCmdList.PFACTIONSETS = function(msg)
    msg = msg or ""
    local cmd, rest = string.match(msg, "^%s*(%S*)%s*(.-)%s*$")
    cmd = string.lower(cmd or "")
    if cmd == "swap" or cmd == "load" or cmd == "apply" then
      as.Apply(rest)
    elseif cmd == "save" and rest ~= "" then
      local all = {}
      for bar = 1, BARS do all[bar] = true end
      as.Save(rest, all)
      DEFAULT_CHAT_FRAME:AddMessage("|cff33ffccpf|rUI: " .. T["Action set saved"] .. ": " .. rest)
    elseif cmd == "delete" and rest ~= "" then
      as.Delete(rest)
    else
      as.Toggle()
    end
  end
end)
