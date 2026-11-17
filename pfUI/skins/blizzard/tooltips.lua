pfUI:RegisterSkin("Tooltips", function ()
  local rawborder, border = GetBorderSize()
  local alpha = tonumber(C.tooltip.alpha)

  -- 1.14 draws its own border (NineSlice child or a backdrop): hide it, now and whenever the tooltip shows
  local function HideBlizzBorder(t)
    if t.NineSlice and t.NineSlice.SetAlpha then t.NineSlice:SetAlpha(0) end
    if t.SetBackdrop and t.GetBackdrop and t:GetBackdrop() then pcall(t.SetBackdrop, t, nil) end
  end

  for _, tooltip in pairs({GameTooltip, ItemRefTooltip, ShoppingTooltip1, ShoppingTooltip2}) do
    HideBlizzBorder(tooltip)
    CreateBackdrop(tooltip, nil, nil, alpha)
    CreateBackdropShadow(tooltip)
    tooltip:HookScript("OnShow", pfScript("OnShow", function() HideBlizzBorder(tooltip) end))
  end

  WorldMapTooltip:HookScript("OnShow", pfScript("OnShow", function()
    CreateBackdrop(WorldMapTooltip, nil, nil, alpha)
    CreateBackdropShadow(WorldMapTooltip)
  end))

  SkinCloseButton(ItemRefCloseButton, ItemRefTooltip.backdrop, -6, -6)

  for _, tooltip in pairs({ShoppingTooltip1, ShoppingTooltip2}) do
    tooltip:SetClampedToScreen(true)
    tooltip:HookScript("OnShow", pfScript("OnShow", function()
      local a, b, c, x, y = this:GetPoint()
      if not x or x == 0 then x = (border*2) + ( x or 0 ) + 1 end
      if a then this:SetPoint(a, b, c, x, y) end
    end))
  end
end)
