-- (with Rinse's own addon on, pfUI's copy of its frames stays hidden; Rinse makes its own)
if pfUI_Rinse_off then
  for _, name in ipairs({ "RinseFrame", "RinseDebuffsFrame" }) do if _G[name] then _G[name]:Hide() end end
  return
end
setfenv(1, pfUI_Rinse_env)
-- Rinse on the 1.14 client, the parts that are not Rinse's own (see compat114.lua for the rest):
--
--  * Clicking a row: an addon cannot cast on 1.14, so a secure button for each unit and cure lies over
--    the row that shows that unit's debuff (for that cure): a click stops a cast and casts the cure at
--    the unit, as Rinse_Cleanse did; Rinse_Cleanse itself still runs first (its checks, sounds and
--    message). The button is fixed to its unit and cure; an insecure frame it is anchored to moves
--    onto the row, also in combat. Off the rows, it waits off the screen.
--  * Rinse's key (Key Bindings » Rinse » Run Rinse) and /click RinseCleanseButton: a secure button
--    that clicks the first row Rinse can cast at now (in range and in sight), the way Rinse() tried
--    the rows from the top. Which one that is, is read inside the game's secure code from where the
--    row buttons are: a row Rinse shows dimmed (out of reach) has its button one pixel lower.
--  * pfUI's look for Rinse's windows, and its page in pfUI's settings (Combat » Rinse).

local UNITS = { "target", "player", "pet" }
for i = 1, 4 do table.insert(UNITS, "party" .. i) table.insert(UNITS, "partypet" .. i) end
for i = 1, 40 do table.insert(UNITS, "raid" .. i) table.insert(UNITS, "raidpet" .. i) end

local clickers = {} -- [unit .. "|" .. spell] = { proxy, button, row }
local list = {}     -- the buttons, in order
local key           -- RinseCleanseButton

local function Away(c)
  if c.row == false then return end
  c.row = false
  c.proxy:ClearAllPoints()
  c.proxy:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", -100, -100)
end

local function Forward(c, script)
  local row = c.row
  local f = row and row:GetScript(script)
  if f then f(row) end
end

local function MakeKey()
  if key then return end
  key = CreateFrame("Button", "RinseCleanseButton", UIParent, "SecureActionButtonTemplate, SecureHandlerBaseTemplate")
  key:SetSize(1, 1)
  key:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", -100, -100)
  key:RegisterForClicks("AnyUp", "AnyDown")
  key:SetAttribute("type", "macro")
  key:SetAttribute("macrotext", "")
  -- the first row button on the screen (top first; bottom first when Rinse grows upwards) whose height
  -- is the rows' full height (a dimmed row's is a pixel less)
  key.pfSnippet = [[
    local n = self:GetAttribute("count") or 0
    local full = self:GetAttribute("rowheight") or 0
    local flip = self:GetAttribute("flip")
    local best, bestTop
    for i = 1, n do
      local c = self:GetFrameRef("c" .. i)
      local l, b, w, h = c:GetRect()
      if l and l > 0 and h > full - 0.5 then
        local top = b + h
        if not best or (flip and top < bestTop) or (not flip and top > bestTop) then
          best, bestTop = c, top
        end
      end
    end
    self:SetAttribute("macrotext", best and ("/click " .. best:GetName()) or "")
  ]]
  SecureHandlerWrapScript(key, "OnClick", key, key.pfSnippet)
  -- (Rinse's own part: its checks, sounds and messages)
  -- (the key's own click of a row button is not a click on the row: busy while it lasts)
  key:HookScript("PreClick", pfScript("PreClick", function(_, _, down)
    key.busy = true
    if not down then Rinse() end
  end))
  key:HookScript("PostClick", pfScript("PostClick", function() key.busy = nil end))
end

local function MakeClickers()
  MakeKey()
  local spells = {}
  for _, spell in pairs(Rinse.UsableSpells) do spells[spell] = true end
  for spell in pairs(spells) do
    for _, unit in ipairs(UNITS) do
      local id = unit .. "|" .. spell
      if not clickers[id] then
        local proxy = CreateFrame("Frame", nil, UIParent)
        proxy:SetSize(1, 1)
        local n = table.getn(list) + 1
        local button = CreateFrame("Button", "RinseClick" .. n, UIParent, "SecureActionButtonTemplate")
        button:SetAllPoints(proxy)
        button:SetFrameStrata("MEDIUM")
        button:SetFrameLevel(30)
        button:RegisterForClicks("LeftButtonDown")
        button:SetAttribute("unit", unit)
        button:SetAttribute("type1", "macro")
        button:SetAttribute("macrotext1", "/stopcasting\n/cast [@" .. unit .. "] " .. spell)
        local c = { proxy = proxy, button = button }
        button:HookScript("OnEnter", pfScript("OnEnter", function() Forward(c, "OnEnter") end))
        button:HookScript("OnLeave", pfScript("OnLeave", function() Forward(c, "OnLeave") end))
        -- a click on the row (not one the key passes on: Rinse() ran for that already)
        button:HookScript("PreClick", pfScript("PreClick", function()
          if c.row and not key.busy then Rinse_Cleanse(c.row) end
        end))
        clickers[id] = c
        list[n] = c
        key:SetFrameRef("c" .. n, button)
        Away(c)
      end
    end
  end
  key:SetAttribute("count", table.getn(list))
end

local placed = {}
local function Place()
  for k in pairs(placed) do placed[k] = nil end
  local spells = Rinse.UsableSpells
  local fullHeight
  for i = 1, 40 do
    local row = _G["RinseFrameDebuff" .. i]
    if not row then break end
    if row:IsVisible() and row.unit and row.unit ~= "" and row.type then
      local spell = spells[row.type]
      local id = spell and row.unit .. "|" .. spell
      local c = id and clickers[id]
      if c and not placed[id] then
        placed[id] = true
        -- (a dimmed row, out of reach: its button a pixel lower, for the key)
        local low = row:GetAlpha() < 1 and 1 or 0
        if c.row ~= row or c.low ~= low then
          c.row, c.low = row, low
          c.proxy:ClearAllPoints()
          c.proxy:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
          c.proxy:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, low)
        end
        if not fullHeight then
          fullHeight = row:GetHeight() * row:GetEffectiveScale() / UIParent:GetEffectiveScale()
        end
      end
    end
  end
  for id, c in pairs(clickers) do
    if not placed[id] then Away(c) end
  end
  -- (the rows' height and direction for the key: out of combat, when they change)
  if key and fullHeight and not InCombatLockdown() then
    if math.abs((key:GetAttribute("rowheight") or 0) - fullHeight) > .01 then key:SetAttribute("rowheight", fullHeight) end
    local flip = RINSE_CONFIG and RINSE_CONFIG.FLIP and true or nil
    if key:GetAttribute("flip") ~= flip then key:SetAttribute("flip", flip) end
  end
end

RinseFrame:HookScript("OnUpdate", pfScript("OnUpdate", function() Place() end))

-- [[ Rinse's key ]]
-- Its binding runs Rinse(), which cannot cast here: the keys bound to it click RinseCleanseButton instead
local binder = CreateFrame("Frame")
local function Bind()
  MakeKey()
  ClearOverrideBindings(binder)
  for _, k in ipairs({ GetBindingKey("RINSE") }) do
    SetOverrideBindingClick(binder, true, k, "RinseCleanseButton")
  end
end
binder:RegisterEvent("PLAYER_LOGIN")
binder:RegisterEvent("UPDATE_BINDINGS")
binder:RegisterEvent("SPELLS_CHANGED")
binder:SetScript("OnEvent", pfScript("OnEvent", function()
  if event == "SPELLS_CHANGED" then
    pfUI.api.AfterCombat("rinse_clickers", MakeClickers)
  else
    pfUI.api.AfterCombat("rinse_bind", Bind)
  end
end))

-- /rinse by itself ran Rinse(): from chat or a macro it cannot cast here
local slash = SlashCmdList["RINSE"]
local told
SlashCmdList["RINSE"] = function(cmd)
  if cmd == "" or cmd == nil then
    if not told then
      told = true
      DEFAULT_CHAT_FRAME:AddMessage("|cff3399FF[Rinse]|r " .. "On this client a cure is cast by a click on its line, by Rinse's key"
        .. " (Key Bindings » Rinse) or by /click RinseCleanseButton in a macro.")
    end
    return
  end
  return slash(cmd)
end

-- [[ pfUI's look and settings ]]
pfUI:RegisterModule("rinse", function()
  local function Box(frame)
    if not frame or frame.pfRinseSkin then return end
    frame.pfRinseSkin = true
    if frame.SetBackdrop then frame:SetBackdrop(nil) end
    CreateBackdrop(frame, nil, nil, .85)
    CreateBackdropShadow(frame)
    pfUI.api.SkinControls(frame)
  end
  for _, name in ipairs({ "RinseOptionsFrame", "RinsePrioListFrame", "RinseSkipListFrame" }) do
    local frame = _G[name]
    if frame then frame:HookScript("OnShow", pfScript("OnShow", function() Box(this) end)) end
  end

  if pfUI.gui and pfUI.gui.AddPage then
    local T = pfUI:GetEnvironment().T
    pfUI.gui:AddPage("combat.rinse", T["Combat"], "Rinse", function(p)
      p:Buttons({ "Options", function() RinseFrameOptions_OnClick() end },
        { "Priority List", function() RinseFramePrioList_OnClick() end },
        { "Skip List", function() RinseFrameSkipList_OnClick() end })
    end)
  end
end)
