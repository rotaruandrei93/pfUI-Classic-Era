-- Background pictures behind action buttons and bag slots (from pfUI-CustomMedia, by Mr_Rosh, MIT).
-- A texture is laid under the button's icon, tinted with the chosen color; "none" takes it away.
-- Only regions of pfUI's own buttons are touched: nothing protected changes, in combat or not.
pfUI:RegisterModule("slotbackground", function ()
  local path = "Interface\\AddOns\\pfUI\\img\\custommedia\\backgrounds\\"
  local textures = {
    wings = path .. "wings", lion = path .. "lion", eagle = path .. "eagle", grunge = path .. "grunge",
    textured = path .. "textured", transparent = path .. "transparent", dragon = path .. "dragon", skull = path .. "skull",
  }

  local barnames = { "Main", "Paging", "Right", "Vertical", "Left", "Top",
    "StanceBar1", "StanceBar2", "StanceBar3", "StanceBar4", "Stances", "Pet" }

  local function Apply(button, texture, r, g, b, a)
    if not button then return end
    if not texture then
      if button.pfSlotBackground then button.pfSlotBackground:Hide() end
      return
    end
    if not button.pfSlotBackground then
      button.pfSlotBackground = button:CreateTexture(nil, "BACKGROUND", nil, -8)
      button.pfSlotBackground:SetAllPoints(button)
    end
    button.pfSlotBackground:SetTexture(texture)
    button.pfSlotBackground:SetVertexColor(r, g, b, a)
    button.pfSlotBackground:Show()
  end

  local function UpdateBars()
    local texture = textures[C.bars.slotbg_texture]
    local r, g, b, a = GetStringColor(C.bars.slotbg_color)
    for _, bar in ipairs(barnames) do
      for i = 1, 12 do
        local button = _G["pfActionBar" .. bar .. "Button" .. i]
        if button then Apply(button, texture, r, g, b, a) end
      end
    end
  end

  local function UpdateBags()
    local texture = textures[C.appearance.bags.slotbg_texture]
    local r, g, b, a = GetStringColor(C.appearance.bags.slotbg_color)
    for _, bag in pairs(pfUI.bags or {}) do
      for _, slot in pairs(bag.slots or {}) do
        if slot.frame then Apply(slot.frame, texture, r, g, b, a) end
      end
    end
  end

  pfUI.slotbackground = CreateFrame("Frame")
  -- other button rows of pfUI that look like the action bars (the trinket bar): the action bars'
  -- background, now and when the setting changes
  local extra = setmetatable({}, { __mode = "k" })
  function pfUI.slotbackground.ApplyBar(button)
    if not button then return end
    extra[button] = true
    local r, g, b, a = GetStringColor(C.bars.slotbg_color)
    Apply(button, textures[C.bars.slotbg_texture], r, g, b, a)
  end
  pfUI.slotbackground.UpdateConfig = function()
    UpdateBars()
    UpdateBags()
    for button in pairs(extra) do pfUI.slotbackground.ApplyBar(button) end
  end

  -- bag and bank slots are made when a bag first opens or grows: they get the background then
  local pending
  pfUI.slotbackground:SetScript("OnUpdate", pfScript("OnUpdate", function(self)
    if not pending or GetTime() < pending then return end
    pending = nil
    self.UpdateConfig()
    self:Hide()
  end))
  pfUI.slotbackground:RegisterEvent("PLAYER_ENTERING_WORLD")
  pfUI.slotbackground:RegisterEvent("BAG_UPDATE")
  pfUI.slotbackground:RegisterEvent("BANKFRAME_OPENED")
  pfUI.slotbackground:SetScript("OnEvent", pfScript("OnEvent", function(self)
    pending = GetTime() + .5
    self:Show()
  end))
end)
