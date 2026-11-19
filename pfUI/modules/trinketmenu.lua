-- Trinket bar: the two equipped trinkets as buttons, a menu of the trinkets in the bags to swap
-- in, and an auto queue that swaps in the next trinket when one goes on cooldown.
--
-- From TrinketMenu (by Gello and Torio; 3.5, fixed by Ogrisch, jrc13245's version), rebuilt for the
-- 1.14 client in pfUI's look:
--  * the equipped trinkets are secure item buttons: using an item from addon code is not allowed
--    on 1.14 (TrinketMenu called UseInventoryItem); a click or a key binding (Key Bindings >
--    pfUI: Trinkets) uses them. TrinketMenu also replaced the game's UseInventoryItem and UseAction
--    to notice a trinket being used; here the cooldown events tell.
--  * swaps: out of combat at once (EquipItemByName); in combat, while dead or casting they wait and
--    happen as soon as they can (the game does not allow changing trinkets then), as before.
--  * the auto queue keeps TrinketMenu's rules: a trinket within 30 seconds of ready counts as
--    ready; when the worn one goes on cooldown the first ready trinket of the slot's list goes in;
--    Priority swaps in even over a ready worn one; Delay waits that many seconds after the worn one
--    was used; Pause Queue stops the slot's queue while that trinket is worn; a merged list serves
--    both slots. Profiles save and load the lists.
--  * no minimap button (pfUI's settings and /trinketmenu open the queue), moved in pfUI's unlock
--    mode instead of its own docking and rotating.
pfUI:RegisterModule("trinketmenu", function ()
  if not pfUI_Compat114 then return end
  if IsAddOnLoaded("TrinketMenu") then return end

  _G.pfUI_trinketmenu = _G.pfUI_trinketmenu or {}
  local db = _G.pfUI_trinketmenu
  db.sort = db.sort or {}
  for i = 0, 2 do db.sort[i] = db.sort[i] or {} end
  db.stats = db.stats or {}        -- [itemID] = { priority, keep, delay }
  db.enabled = db.enabled or {}    -- [0 / 1] = auto queue on for the top / bottom slot
  db.profiles = db.profiles or {}  -- [name] = { [0] = list, [1] = list, [2] = list, merged }

  pfUI.trinketmenu = pfUI.trinketmenu or {}
  local tm = pfUI.trinketmenu
  tm.db = db

  local SLOTS = { [0] = 13, [1] = 14 }
  local READY = 30 -- seconds: a trinket this close to ready counts as ready

  -- the key bindings (Bindings.xml: CLICK bindings run the secure buttons)
  _G.BINDING_HEADER_PFTRINKETS = T["pfUI: Trinkets"]
  _G["BINDING_NAME_CLICK pfTrinketMenu0:LeftButton"] = T["Use Top Trinket"]
  _G["BINDING_NAME_CLICK pfTrinketMenu1:LeftButton"] = T["Use Bottom Trinket"]

  local function ItemID(link) return link and tonumber(link:match("item:(%d+)")) end
  local function Num(key, default) return tonumber(C.trinketmenu[key]) or default end

  -- [[ the bags' trinkets ]] -------------------------------------------------------------------
  local bagged = {}
  local function ScanBags()
    wipe(bagged)
    for bag = 0, 4 do
      for slot = 1, GetContainerNumSlots(bag) do
        local link = GetContainerItemLink(bag, slot)
        local id = ItemID(link)
        if id then
          local _, _, _, _, _, _, _, _, equipLoc, texture = GetItemInfo(link)
          if equipLoc == "INVTYPE_TRINKET" then
            table.insert(bagged, { bag = bag, slot = slot, id = id, link = link, texture = texture })
          end
        end
      end
    end
    return bagged
  end
  tm.ScanBags = ScanBags

  local function FindBagged(id)
    for _, t in ipairs(bagged) do if t.id == id then return t end end
  end

  local function SecondsLeft(start, duration)
    if not start or start == 0 or not duration then return 0 end
    return math.max(0, duration - (GetTime() - start))
  end

  -- [[ swapping ]] ------------------------------------------------------------------------------
  local combatQueue = {} -- [0 / 1] = item ID waiting to go in
  tm.combatQueue = combatQueue
  local Refresh

  local function CanSwap()
    return not InCombatLockdown() and not UnitIsDeadOrGhost("player")
      and not UnitCastingInfo("player") and not UnitChannelInfo("player")
  end

  local function Equip(id, which)
    if not id or not SLOTS[which] then return end
    if ItemID(GetInventoryItemLink("player", SLOTS[which])) == id then
      combatQueue[which] = nil
      return
    end
    if CanSwap() then
      combatQueue[which] = nil
      EquipItemByName(id, SLOTS[which])
    else
      combatQueue[which] = id
    end
    if Refresh then Refresh() end
  end
  tm.Equip = Equip

  local function RunCombatQueue()
    if not CanSwap() then return end
    for which = 0, 1 do
      if combatQueue[which] then Equip(combatQueue[which], which) end
    end
  end

  -- [[ the auto queue ]] (TrinketMenu's rules) ------------------------------------------------
  local function ListFor(which) return db.merged and db.sort[2] or db.sort[which] end

  local function NearReady(start, duration)
    return SecondsLeft(start, duration) <= READY
  end

  local function ProcessQueue(which)
    local inv = SLOTS[which]
    local wornID = ItemID(GetInventoryItemLink("player", inv))
    if not wornID or IsInventoryItemLocked(inv) then return end
    local start, duration, enable = GetInventoryItemCooldown("player", inv)
    local stats = db.stats[wornID]
    tm.state = tm.state or {}
    tm.state[which] = nil
    if stats and stats.keep and (enable ~= 1 or SecondsLeft(start, duration) < 31) then
      tm.state[which] = "paused"
      return
    end
    if stats and stats.delay and start > 0 and SecondsLeft(start, duration) > READY
      and (GetTime() - start) < tonumber(stats.delay) then
      tm.state[which] = "waiting"
      return
    end

    local ready = NearReady(start, duration)
    local list = ListFor(which)
    local rank
    for i, id in ipairs(list) do
      if id == 0 then rank = i break end
      if ready and id == wornID then rank = i break end
    end
    rank = rank or #list
    local otherID = ItemID(GetInventoryItemLink("player", SLOTS[1 - which]))
    for i = 1, rank do
      local id = list[i]
      if id ~= 0 and id ~= wornID and id ~= otherID
        and (not ready or enable == 0 or (db.stats[id] and db.stats[id].priority)) then
        local t = FindBagged(id)
        if t and NearReady(GetContainerItemCooldown(t.bag, t.slot)) then
          if combatQueue[which] ~= id then Equip(id, which) end
          break
        end
      end
    end
  end
  tm.ProcessQueue = ProcessQueue

  -- [[ the bar ]] ------------------------------------------------------------------------------
  local bar = CreateFrame("Frame", "pfTrinketMenu", UIParent)
  bar:SetFrameStrata("MEDIUM")
  bar:SetPoint("CENTER", UIParent, "CENTER", 0, -200)
  tm.bar = bar

  local menu -- the swap menu, made below
  local buttons = {}
  tm.buttons = buttons

  -- the action bars' look: their slot background (Actionbar > General) and their white glow on
  -- mouse-over
  local glowBackdrop = { edgeFile = pfUI.media["img:glow"], edgeSize = 8 }
  local function ActionLook(b)
    if pfUI.slotbackground and pfUI.slotbackground.ApplyBar then pfUI.slotbackground.ApplyBar(b) end
    b.glow = CreateFrame("Frame", nil, b, BackdropTemplateMixin and "BackdropTemplate" or nil)
    b.glow:SetBackdrop(glowBackdrop)
    b.glow:SetBackdropBorderColor(1, 1, 1, .8)
    b.glow:SetAllPoints()
    b.glow:Hide()
    b:HookScript("OnEnter", pfScript("OnEnter", function(self) self.glow:Show() end))
    b:HookScript("OnLeave", pfScript("OnLeave", function(self) self.glow:Hide() end))
  end

  local function Tooltip(self, setter, ...)
    if C.trinketmenu.tooltips ~= "1" then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip[setter](GameTooltip, ...)
    GameTooltip:Show()
  end

  for which = 0, 1 do
    local b = CreateFrame("Button", "pfTrinketMenu" .. which, bar, "SecureActionButtonTemplate")
    b:RegisterForClicks("AnyUp")
    -- use the worn trinket with either mouse button; Alt+click switches the slot's auto queue
    -- (an empty type does nothing: the PostClick below then runs alone)
    b:SetAttribute("type", "item")
    b:SetAttribute("item", tostring(SLOTS[which]))
    b:SetAttribute("alt-type1", "")
    b:SetAttribute("alt-type2", "")
    -- Shift+click links the trinket in chat (as on 1.12: it does not use it)
    b:SetAttribute("shift-type1", "")
    b:SetAttribute("shift-type2", "")
    CreateBackdrop(b) -- (as the action bars: the box on its own frame below, so the slot background shows)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    SetAllPointsOffset(b.icon, b, 2)
    b.icon:SetTexCoord(.08, .92, .08, .92)
    b.cd = CreateCooldown(b, "spell", C.cooldown, "blizzard_timers", "pfTrinketMenu" .. which .. "Cooldown")
    b.cd:SetAllPoints(b.icon)
    b.hotkey = b:CreateFontString(nil, "OVERLAY")
    b.hotkey:SetFont(pfUI.font_default, 10, "OUTLINE")
    b.hotkey:SetPoint("TOPRIGHT", b, "TOPRIGHT", -2, -2)
    -- the auto queue's mark: gold running, grey waiting (Delay), red paused
    b.queue = b:CreateTexture(nil, "OVERLAY")
    b.queue:SetTexture("Interface\\AddOns\\pfUI\\img\\trinketmenu\\gear")
    b.queue:SetSize(14, 14)
    b.queue:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 2, 2)
    -- the trinket waiting to go in (combat)
    b.waiting = b:CreateTexture(nil, "OVERLAY")
    b.waiting:SetSize(14, 14)
    b.waiting:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
    b:SetScript("PostClick", pfScript("PostClick", function()
      if IsAltKeyDown() then
        db.enabled[which] = not db.enabled[which] or nil
        Refresh()
      elseif IsShiftKeyDown() then
        local link = GetInventoryItemLink("player", SLOTS[which])
        if link then ChatEdit_InsertLink(link) end
      end
    end))
    b:SetScript("OnEnter", pfScript("OnEnter", function(self)
      Tooltip(self, "SetInventoryItem", "player", SLOTS[which])
      if C.trinketmenu.tooltips == "1" then
        GameTooltip:AddLine(T["Alt+Click: Auto Queue On / Off.  Shift+Click: Link."], .6, .6, .6, true)
        GameTooltip:Show()
      end
      if menu then menu:Open() end
    end))
    b:SetScript("OnLeave", pfScript("OnLeave", function() GameTooltip:Hide() end))
    ActionLook(b)
    buttons[which] = b
  end

  -- [[ the menu ]] -----------------------------------------------------------------------------
  -- (on UIParent: the bar holds secure buttons, and a frame inside it would share their combat limits)
  menu = CreateFrame("Frame", "pfTrinketMenuMenu", UIParent)
  menu:SetFrameStrata("HIGH")
  CreateBackdrop(menu, nil, nil, .85)
  menu:Hide()
  menu.items = {}
  tm.menu = menu

  local function MenuItem(i)
    local b = menu.items[i]
    if b then return b end
    b = CreateFrame("Button", nil, menu)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    CreateBackdrop(b)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    SetAllPointsOffset(b.icon, b, 2)
    b.icon:SetTexCoord(.08, .92, .08, .92)
    b.cd = CreateCooldown(b, "spell", C.cooldown, "blizzard_timers")
    b.cd:SetAllPoints(b.icon)
    -- left: into the top slot, right: into the bottom slot
    b:SetScript("OnClick", pfScript("OnClick", function(self, button)
      if not self.trinket then return end
      Equip(self.trinket.id, button == "RightButton" and 1 or 0)
      if C.trinketmenu.stoponswap == "1" then db.enabled[0], db.enabled[1] = nil, nil end
      if C.trinketmenu.keepopen ~= "1" then menu:Hide() end
    end))
    b:SetScript("OnEnter", pfScript("OnEnter", function(self)
      if self.trinket then Tooltip(self, "SetBagItem", self.trinket.bag, self.trinket.slot) end
    end))
    b:SetScript("OnLeave", pfScript("OnLeave", function() GameTooltip:Hide() end))
    ActionLook(b)
    menu.items[i] = b
    return b
  end

  function menu:Open()
    if C.trinketmenu.menuonshift == "1" and not IsShiftKeyDown() then return end
    ScanBags()
    if #bagged == 0 then self:Hide() return end
    local size, gap = Num("size", 34), Num("spacing", 4)
    local cols = Num("columns", 0)
    if cols < 1 then
      cols = #bagged > 24 and 5 or #bagged > 18 and 4 or #bagged > 12 and 3 or #bagged > 4 and 2 or 1
    end
    local side = C.trinketmenu.menuside or "TOP"
    local vertical = side == "TOP" or side == "BOTTOM"
    for i, t in ipairs(bagged) do
      local b = MenuItem(i)
      b.trinket = t
      b:SetSize(size, size)
      b.icon:SetTexture(t.texture)
      local start, duration = GetContainerItemCooldown(t.bag, t.slot)
      b.cd:SetCooldown(start or 0, duration or 0)
      local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
      if not vertical then col, row = row, col end
      b:ClearAllPoints()
      b:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", gap + col * (size + gap), gap + row * (size + gap))
      b:Show()
    end
    for i = #bagged + 1, #self.items do self.items[i]:Hide() end
    local rows = math.ceil(#bagged / cols)
    local w, h = cols, rows
    if not vertical then w, h = rows, cols end
    self:SetSize(gap + w * (size + gap), gap + h * (size + gap))
    self:ClearAllPoints()
    local anchors = {
      TOP = { "BOTTOMLEFT", "TOPLEFT", 0, 4 }, BOTTOM = { "TOPLEFT", "BOTTOMLEFT", 0, -4 },
      LEFT = { "BOTTOMRIGHT", "BOTTOMLEFT", -4, 0 }, RIGHT = { "BOTTOMLEFT", "BOTTOMRIGHT", 4, 0 },
    }
    local a = anchors[side] or anchors.TOP
    self:SetPoint(a[1], bar, a[2], a[3], a[4])
    self:Show()
    self.left = nil
  end

  -- the menu closes half a second after the mouse left the bar and the menu (Shift keeps it open)
  menu:SetScript("OnUpdate", pfScript("OnUpdate", function(self, elapsed)
    if C.trinketmenu.keepopen == "1" or IsShiftKeyDown() then return end
    if MouseIsOverHitRect(self) or MouseIsOverHitRect(bar) then
      self.left = nil
    else
      self.left = (self.left or 0) + (elapsed or 0)
      if self.left > .5 then self:Hide() end
    end
  end))

  -- [[ updates ]] ------------------------------------------------------------------------------
  local wasCooling = {}
  -- size, order and visibility of the secure buttons: out of combat only (queued until then)
  local function Layout()
    local size = Num("size", 34)
    -- (Actionbar > Trinkets > Button Spacing: the room between the two buttons)
    local space = Num("spacing", 4)
    local vertical = C.trinketmenu.orientation == "VERTICAL"
    for which = 0, 1 do
      local b = buttons[which]
      b:SetSize(size, size)
      b:ClearAllPoints()
      if which == 0 then
        b:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
      elseif vertical then
        b:SetPoint("TOP", buttons[0], "BOTTOM", 0, -space)
      else
        b:SetPoint("LEFT", buttons[0], "RIGHT", space, 0)
      end
    end
    bar:SetSize(vertical and size or size * 2 + space, vertical and size * 2 + space or size)
    bar:SetShown(C.trinketmenu.hide ~= "1")
  end

  Refresh = function()
    for which = 0, 1 do
      local b, inv = buttons[which], SLOTS[which]
      local texture = GetInventoryItemTexture("player", inv)
      b.icon:SetTexture(texture or "Interface\\PaperDoll\\UI-PaperDoll-Slot-Trinket")
      b.icon:SetDesaturated(not texture)
      -- (an empty slot shows the action bars' background, as an empty action button does)
      b.icon:SetShown(texture ~= nil or (C.bars.slotbg_texture or "none") == "none")
      local start, duration = GetInventoryItemCooldown("player", inv)
      b.cd:SetCooldown(start or 0, duration or 0)
      -- notice when a used trinket is ready again
      local left = SecondsLeft(start, duration)
      if left > 1.5 then
        wasCooling[which] = true
      elseif wasCooling[which] then
        wasCooling[which] = nil
        if C.trinketmenu.notify == "1" and texture then
          local name = GetItemInfo(GetInventoryItemLink("player", inv)) or ""
          local msg = format(T["%s is ready"], name)
          UIErrorsFrame:AddMessage(msg, 1, .82, 0)
          if C.trinketmenu.notifychat == "1" then DEFAULT_CHAT_FRAME:AddMessage("|cff33ffccpf|rUI: " .. msg) end
        end
      end
      local key = C.trinketmenu.hotkeys == "1" and GetBindingKey("CLICK pfTrinketMenu" .. which .. ":LeftButton")
      b.hotkey:SetText(key and GetBindingText(key, "KEY_", 1) or "")
      local state = tm.state and tm.state[which]
      b.queue:SetShown(db.enabled[which] and true or false)
      b.queue:SetDesaturated(state == "waiting")
      if state == "paused" then b.queue:SetVertexColor(1, .4, .4) else b.queue:SetVertexColor(1, 1, 1) end
      local waiting = combatQueue[which]
      b.waiting:SetTexture(waiting and GetItemIcon(waiting) or nil)
      b.waiting:SetShown(waiting and true or false)
    end
  end
  tm.Refresh = Refresh

  local function QueueCheck()
    ScanBags()
    if db.merged then
      -- the slot whose trinket has the longer cooldown goes first
      local a = SecondsLeft(GetInventoryItemCooldown("player", 13))
      local b = SecondsLeft(GetInventoryItemCooldown("player", 14))
      local first = a >= b and 0 or 1
      for _, which in ipairs({ first, 1 - first }) do
        if db.enabled[which] then ProcessQueue(which) end
      end
    else
      for which = 0, 1 do if db.enabled[which] then ProcessQueue(which) end end
    end
    Refresh()
  end
  tm.QueueCheck = QueueCheck

  local events = CreateFrame("Frame")
  for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "UNIT_INVENTORY_CHANGED", "BAG_UPDATE_COOLDOWN",
    "PLAYER_REGEN_ENABLED", "UPDATE_BINDINGS", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_STOP",
    "PLAYER_UNGHOST", "PLAYER_ALIVE", "BAG_UPDATE" }) do
    events:RegisterEvent(e)
  end
  events:SetScript("OnEvent", pfScript("OnEvent", function(_, event, unit)
    if (event == "UNIT_INVENTORY_CHANGED" or event:find("^UNIT_SPELLCAST")) and unit ~= "player" then return end
    RunCombatQueue()
    if event == "BAG_UPDATE" and menu:IsShown() then menu:Open() end
    Refresh()
  end))
  -- the auto queue looks every second (as TrinketMenu did)
  local elapsedTotal = 0
  events:SetScript("OnUpdate", pfScript("OnUpdate", function(_, elapsed)
    elapsedTotal = elapsedTotal + (elapsed or 0)
    if elapsedTotal < 1 then return end
    elapsedTotal = 0
    if db.enabled[0] or db.enabled[1] then QueueCheck() else Refresh() end
  end))

  Layout()
  UpdateMovable(bar)
  Refresh()

  -- [[ the auto queue's lists ]] (a window: the list of a slot, its order, each trinket's flags) ---
  local win
  local function KnownTrinkets()
    ScanBags()
    local known, ids = {}, {}
    local function add(id) if id and not known[id] then known[id] = true; table.insert(ids, id) end end
    add(ItemID(GetInventoryItemLink("player", 13)))
    add(ItemID(GetInventoryItemLink("player", 14)))
    for _, t in ipairs(bagged) do add(t.id) end
    return ids
  end

  -- every trinket the player has is in the list (new ones below the end mark: not used until moved up)
  local function FillList(list)
    local present = {}
    for _, id in ipairs(list) do present[id] = true end
    if not present[0] then table.insert(list, 0) end
    for _, id in ipairs(KnownTrinkets()) do
      if not present[id] then table.insert(list, id) end
    end
  end
  tm.FillList = FillList

  function tm:OpenQueue(which)
    which = which or (win and win.which) or 0
    if not win then
      win = CreateFrame("Frame", "pfTrinketMenuQueue", UIParent)
      win:SetSize(320, 440)
      win:SetPoint("CENTER")
      -- (opened from pfUI's settings, which are on the DIALOG layer: one layer above them)
      win:SetFrameStrata("FULLSCREEN_DIALOG")
      win:SetToplevel(true)
      CreateBackdrop(win, nil, nil, .9)
      CreateBackdropShadow(win)
      EnableMovable(win)
      table.insert(UISpecialFrames, "pfTrinketMenuQueue")
      win.title = win:CreateFontString(nil, "OVERLAY")
      win.title:SetFont(pfUI.font_default, 13, "OUTLINE")
      win.title:SetPoint("TOP", win, "TOP", 0, -8)
      win.close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
      SkinCloseButton(win.close, win.backdrop, -6, -6)
      win.close:SetScript("OnClick", pfScript("OnClick", function() win:Hide() end))
      -- the slot tabs, the switches of the list
      win.tabs = {}
      for i, label in ipairs({ T["Top Trinket"], T["Bottom Trinket"] }) do
        local tab = CreateFrame("Button", nil, win)
        tab:SetSize(100, 20)
        tab:SetPoint("TOPLEFT", win, "TOPLEFT", 10 + (i - 1) * 104, -30)
        SkinButton(tab)
        tab:SetText(label)
        tab:SetScript("OnClick", pfScript("OnClick", function() tm:OpenQueue(i - 1) end))
        win.tabs[i - 1] = tab
      end
      local function Check(label, y, get, set, point)
        local cb = CreateFrame("CheckButton", nil, win, "UICheckButtonTemplate")
        cb:SetSize(20, 20)
        cb:SetPoint(point or "TOPLEFT", win, point or "TOPLEFT", 10, y)
        SkinCheckbox(cb, 16)
        cb.text = cb:CreateFontString(nil, "OVERLAY", "GameFontWhite")
        cb.text:SetPoint("LEFT", cb, "RIGHT", 4, 0)
        cb.text:SetText(label)
        cb.get = get
        cb:SetScript("OnClick", pfScript("OnClick", function(self) set(self:GetChecked() and true or nil); tm:OpenQueue() end))
        return cb
      end
      -- (with one list for both slots, the switch is both slots')
      win.enable = Check(T["Auto Queue For This Slot"], -56,
        function() return db.enabled[db.merged and 0 or win.which] end,
        function(v)
          if db.merged then db.enabled[0], db.enabled[1] = v, v else db.enabled[win.which] = v end
          Refresh()
        end)
      win.merged = Check(T["One List For Both Slots"], -78,
        function() return db.merged end, function(v) db.merged = v end)
      -- the rows
      win.rows = {}
      win.list = CreateFrame("Frame", nil, win)
      win.list:SetPoint("TOPLEFT", win, "TOPLEFT", 10, -104)
      win.list:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -10, 98)
      CreateBackdrop(win.list, nil, true, .5)
      win.offset = 0
      win.list:EnableMouseWheel(true)
      win.list:SetScript("OnMouseWheel", pfScript("OnMouseWheel", function(_, delta)
        win.offset = math.max(0, win.offset - delta)
        tm:OpenQueue()
      end))
      -- the selected trinket's flags, under the list; the profile line under them
      win.priority = Check(T["Priority"], 72, function() return win.selected and db.stats[win.selected] and db.stats[win.selected].priority end,
        function(v) if win.selected then db.stats[win.selected] = db.stats[win.selected] or {}; db.stats[win.selected].priority = v end end, "BOTTOMLEFT")
      win.keep = Check(T["Pause Queue"], 50, function() return win.selected and db.stats[win.selected] and db.stats[win.selected].keep end,
        function(v) if win.selected then db.stats[win.selected] = db.stats[win.selected] or {}; db.stats[win.selected].keep = v end end, "BOTTOMLEFT")
      win.delay = CreateFrame("EditBox", nil, win)
      win.delay:SetSize(40, 18)
      win.delay:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -12, 73)
      win.delay:SetAutoFocus(false)
      win.delay:SetNumeric(true)
      win.delay:SetFontObject(GameFontWhite)
      win.delay:SetJustifyH("CENTER")
      CreateBackdrop(win.delay, nil, true)
      win.delay.label = win:CreateFontString(nil, "OVERLAY", "GameFontWhite")
      win.delay.label:SetPoint("RIGHT", win.delay, "LEFT", -4, 0)
      win.delay.label:SetText(T["Delay"])
      win.delay:SetScript("OnEnterPressed", pfScript("OnEnterPressed", function(self) self:ClearFocus() end))
      win.delay:SetScript("OnEscapePressed", pfScript("OnEscapePressed", function(self) self:ClearFocus() end))
      win.delay:SetScript("OnTextChanged", pfScript("OnTextChanged", function(self)
        if not win.selected then return end
        db.stats[win.selected] = db.stats[win.selected] or {}
        local v = tonumber(self:GetText())
        db.stats[win.selected].delay = v and v > 0 and v or nil
      end))
      -- profiles: save the lists under a name, load or delete one
      win.profile = CreateFrame("EditBox", nil, win)
      win.profile:SetSize(120, 18)
      win.profile:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 12, 10)
      win.profile:SetAutoFocus(false)
      win.profile:SetFontObject(GameFontWhite)
      CreateBackdrop(win.profile, nil, true)
      win.profile:SetScript("OnEscapePressed", pfScript("OnEscapePressed", function(self) self:ClearFocus() end))
      win.profile:SetScript("OnEnterPressed", pfScript("OnEnterPressed", function(self) self:ClearFocus() end))
      local function Btn(label, x, fn)
        local b = CreateFrame("Button", nil, win)
        b:SetSize(56, 18)
        b:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", x, 10)
        SkinButton(b)
        b:SetText(label)
        b:SetScript("OnClick", pfScript("OnClick", fn))
        return b
      end
      local function ProfileName() local n = strtrim(win.profile:GetText() or ""); return n ~= "" and n or nil end
      Btn(T["Save"], 138, function()
        local n = ProfileName(); if not n then return end
        db.profiles[n] = { [0] = { unpack(db.sort[0]) }, [1] = { unpack(db.sort[1]) }, [2] = { unpack(db.sort[2]) }, merged = db.merged }
        DEFAULT_CHAT_FRAME:AddMessage("|cff33ffccpf|rUI: " .. format(T["Trinket profile %s saved"], n))
      end)
      Btn(T["Load"], 198, function()
        local n = ProfileName(); local p = n and db.profiles[n]
        if not p then DEFAULT_CHAT_FRAME:AddMessage("|cff33ffccpf|rUI: " .. T["No trinket profile of that name"]) return end
        for i = 0, 2 do db.sort[i] = { unpack(p[i] or {}) } end
        db.merged = p.merged
        tm:OpenQueue()
      end)
      Btn(DELETE, 258, function()
        local n = ProfileName(); if n then db.profiles[n] = nil end
      end)
      win.profile.label = win:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
      win.profile.label:SetPoint("BOTTOMLEFT", win.profile, "TOPLEFT", 0, 3)
      win.profile.label:SetText(T["Profile"])
    end

    win.which = which
    win.title:SetText(T["Trinket Auto Queue"])
    for i = 0, 1 do
      win.tabs[i]:SetAlpha(i == which and 1 or .6)
      win.tabs[i]:SetShown(not db.merged)
    end
    win.enable.text:SetText(db.merged and T["Auto Queue For Both Slots"] or T["Auto Queue For This Slot"])
    for _, cb in ipairs({ win.enable, win.merged, win.priority, win.keep }) do cb:SetChecked(cb.get() and true or false) end

    local list = ListFor(which)
    FillList(list)
    local rowHeight, perPage = 22, 10
    win.offset = math.min(win.offset, math.max(0, #list - perPage))
    for r = 1, perPage do
      local row = win.rows[r]
      if not row then
        row = CreateFrame("Button", nil, win.list)
        row:SetHeight(rowHeight)
        row:SetPoint("TOPLEFT", win.list, "TOPLEFT", 4, -4 - (r - 1) * (rowHeight + 2))
        row:SetPoint("RIGHT", win.list, "RIGHT", -4, 0)
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(rowHeight - 2, rowHeight - 2)
        row.icon:SetPoint("LEFT", row, "LEFT", 0, 0)
        row.icon:SetTexCoord(.08, .92, .08, .92)
        row.text = row:CreateFontString(nil, "OVERLAY", "GameFontWhite")
        row.text:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
        row.text:SetPoint("RIGHT", row, "RIGHT", -44, 0)
        row.text:SetJustifyH("LEFT")
        row.hl = row:CreateTexture(nil, "BACKGROUND")
        row.hl:SetAllPoints()
        row.hl:SetColorTexture(1, .82, 0, .15)
        row.up = CreateFrame("Button", nil, row)
        row.down = CreateFrame("Button", nil, row)
        SkinArrowButton(row.up, "up", 16)
        SkinArrowButton(row.down, "down", 16)
        row.down:SetPoint("RIGHT", row, "RIGHT", 0, 0)
        row.up:SetPoint("RIGHT", row.down, "LEFT", -2, 0)
        local function move(dir)
          local l = ListFor(win.which)
          local i = row.index
          local j = i + dir
          if i and l[j] then l[i], l[j] = l[j], l[i]; tm:OpenQueue() end
        end
        row.up:SetScript("OnClick", pfScript("OnClick", function() move(-1) end))
        row.down:SetScript("OnClick", pfScript("OnClick", function() move(1) end))
        row:SetScript("OnClick", pfScript("OnClick", function()
          local id = ListFor(win.which)[row.index]
          win.selected = id ~= 0 and id or nil
          tm:OpenQueue()
        end))
        win.rows[r] = row
      end
      local i = r + win.offset
      local id = list[i]
      row.index = i
      if id then
        if id == 0 then
          row.icon:SetTexture(nil)
          row.text:SetText("|cff999999-- " .. T["the queue stops here"] .. " --|r")
        else
          local name, _, quality, _, _, _, _, _, _, texture = GetItemInfo(id)
          row.icon:SetTexture(texture or GetItemIcon(id))
          local r1, g1, b1 = GetItemQualityColor(quality or 1)
          row.text:SetText(name or ("item:" .. id))
          row.text:SetTextColor(r1, g1, b1)
        end
        row.hl:SetShown(id ~= 0 and id == win.selected)
        row:Show()
      else
        row:Hide()
      end
    end
    local s = win.selected and db.stats[win.selected]
    win.delay:SetText(s and s.delay and tostring(s.delay) or "")
    for _, w in ipairs({ win.priority, win.keep, win.delay }) do w:SetAlpha(win.selected and 1 or .4) end
    win:Show()
    win:Raise()
  end

  _G.SLASH_PFTRINKETMENU1, _G.SLASH_PFTRINKETMENU2, _G.SLASH_PFTRINKETMENU3 = "/trinketmenu", "/tm", "/trinket"
  _G.SlashCmdList.PFTRINKETMENU = function() tm:OpenQueue() end

  -- [[ the minimap button, as on 1.12: left-click shows / hides the trinkets, right-click the options;
  -- drag it around the minimap ]] --
  local icon = CreateFrame("Button", "pfTrinketMenuMinimapButton", Minimap)
  tm.minimap = icon
  icon:SetSize(32, 32)
  icon:SetFrameStrata("MEDIUM")
  icon:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  icon:RegisterForDrag("LeftButton")
  icon.tex = icon:CreateTexture(nil, "ARTWORK")
  icon.tex:SetTexture("Interface\\AddOns\\pfUI\\img\\trinketmenu\\icon")
  icon.tex:SetAllPoints()
  local function PlaceIcon()
    local angle = math.rad(tonumber(C.trinketmenu.minimapangle) or 200)
    icon:ClearAllPoints()
    icon:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * 80, math.sin(angle) * 80)
    if C.trinketmenu.minimapbutton == "1" then icon:Show() else icon:Hide() end
  end
  icon:SetScript("OnClick", pfScript("OnClick", function(self, button)
    if button == "RightButton" then
      tm:OpenQueue()
    else
      C.trinketmenu.hide = C.trinketmenu.hide == "1" and "0" or "1"
      AfterCombat(bar, Layout)
    end
  end))
  icon:SetScript("OnDragStart", pfScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", pfScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local px, py = GetCursorPosition()
      local scale = Minimap:GetEffectiveScale()
      C.trinketmenu.minimapangle = tostring(math.floor(math.deg(math.atan2(py / scale - my, px / scale - mx))))
      PlaceIcon()
    end))
  end))
  icon:SetScript("OnDragStop", pfScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end))
  icon:SetScript("OnEnter", pfScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("TrinketMenu")
    GameTooltip:AddLine(T["Left Click: Show / Hide The Trinkets"], 1, 1, 1)
    GameTooltip:AddLine(T["Right Click: Options"], 1, 1, 1)
    GameTooltip:AddLine(T["Drag: Move The Button"], 1, 1, 1)
    GameTooltip:Show()
  end))
  icon:SetScript("OnLeave", pfScript("OnLeave", function() GameTooltip:Hide() end))

  function tm.UpdateConfig()
    AfterCombat(bar, Layout)
    PlaceIcon()
    Refresh()
  end
  tm.UpdateConfig()
end)
