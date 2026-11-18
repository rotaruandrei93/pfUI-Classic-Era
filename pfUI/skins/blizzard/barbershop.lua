pfUI:RegisterSkin("Barbershop", function ()
  -- 1.14 (and Wrath-style servers): Blizzard_BarbershopUI, loaded on demand, names its frames
  -- "BarberShop..." (capital S); the 1.12 (Turtle WoW) one is "Barbershop...". Its calls to
  -- PlayerFrame:Show() / TargetFrame:Show() do nothing visible on 1.14: pfUI parks those frames
  -- under a hidden parent (player.lua, target.lua), nothing on them is replaced.
  if pfUI_Compat114 then
    local function Skin()
      local frame = _G.BarberShopFrame
      if not frame or rawget(frame, "backdrop") then return end
      StripTextures(frame)
      CreateBackdrop(frame, nil, nil, .75)
      CreateBackdropShadow(frame)
      EnableMovable(frame)
      if _G.BarberShopBannerFrame then StripTextures(BarberShopBannerFrame) end
      if _G.BarberShopBannerFrameBGTexture then KillTexture(BarberShopBannerFrameBGTexture) end
      for i = 1, 6 do
        local selector = _G["BarberShopFrameSelector" .. i]
        if selector then
          StripTextures(selector)
          local prev, next = _G["BarberShopFrameSelector" .. i .. "Prev"], _G["BarberShopFrameSelector" .. i .. "Next"]
          if prev then StripTextures(prev); SkinArrowButton(prev, "left", 18) end
          if next then StripTextures(next); SkinArrowButton(next, "right", 18) end
        end
      end
      if _G.BarberShopFrameMoneyFrame then StripTextures(BarberShopFrameMoneyFrame) end
      for _, name in pairs({ "BarberShopFrameOkayButton", "BarberShopFrameCancelButton", "BarberShopFrameResetButton" }) do
        if _G[name] then SkinButton(_G[name]) end
      end
      SkinControls(frame)
    end
    HookAddon("Blizzard_BarbershopUI", Skin)
    Skin()
    return
  end

  if not BarbershopFrame then return end

  local rawborder, border = GetBorderSize()
  local bpad = rawborder > 1 and border - GetPerfectPixel() or GetPerfectPixel()

  -- Main frame
  StripTextures(BarbershopFrame)
  CreateBackdrop(BarbershopFrame, nil, nil, .75)
  CreateBackdropShadow(BarbershopFrame)

  BarbershopFrame.backdrop:SetPoint("TOPLEFT", 0, 0)
  BarbershopFrame.backdrop:SetPoint("BOTTOMRIGHT", 0, 0)
  EnableMovable(BarbershopFrame)

  -- Banner frame (title decoration)
  StripTextures(BarbershopBannerFrame)

  -- Selectors (hair style, color, facial hair)
  for i = 1, 3 do
    local selector = _G["BarbershopFrameSelector" .. i]
    if selector then
      StripTextures(selector)
      CreateBackdrop(selector, nil, true)

      local prev = _G["BarbershopFrameSelector" .. i .. "Prev"]
      local next = _G["BarbershopFrameSelector" .. i .. "Next"]
      if prev then
        StripTextures(prev)
        SkinArrowButton(prev, "left", 18)
      end
      if next then
        StripTextures(next)
        SkinArrowButton(next, "right", 18)
      end
    end
  end

  -- Money frame border
  if BarbershopFrameMoneyFrame then
    StripTextures(BarbershopFrameMoneyFrame)
  end

  -- Buttons
  SkinButton(BarbershopFrameOkayButton)
  SkinButton(BarbershopFrameCancelButton)
  SkinButton(BarbershopFrameResetButton)

  -- Turtle WoW's Barbershop calls PlayerFrame:Show() and TargetFrame:Show()
  -- on open/close. pfUI manages its own frames so we noop those calls.
  if C.unitframes.disable ~= "1" then
    if PlayerFrame then
      PlayerFrame:Hide()
      PlayerFrame.Show = function() return end
    end
    if TargetFrame then
      TargetFrame.Show = function() return end
    end
  end

  -- Fix: disable TargetFrameDebuff OnEnter scripts while barbershop is open
  -- to prevent SetUnitDebuff crash (TargetFrame is hidden but scripts remain active)
  local savedOnEnter = {}

  BarbershopFrame:HookScript("OnShow", pfScript("OnShow", function()
    for i = 1, 16 do
      local debuff = _G["TargetFrameDebuff" .. i]
      if debuff then
        savedOnEnter[i] = debuff:GetScript("OnEnter")
        debuff:SetScript("OnEnter", nil)
      end
    end
  end), LE_SCRIPT_BINDING_TYPE_INTRINSIC_PRECALL)

  BarbershopFrame:HookScript("OnHide", pfScript("OnHide", function()
    for i = 1, 16 do
      local debuff = _G["TargetFrameDebuff" .. i]
      if debuff and savedOnEnter[i] then
        debuff:SetScript("OnEnter", pfScript("OnEnter", savedOnEnter[i]))
      end
    end
  end), LE_SCRIPT_BINDING_TYPE_INTRINSIC_PRECALL)
end)
