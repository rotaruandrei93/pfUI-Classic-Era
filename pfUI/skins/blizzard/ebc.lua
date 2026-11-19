pfUI:RegisterSkin("Everlook Broadcasting", function ()
  -- (Turtle WoW, and servers with the same radio: made after pfUI loads on some)
  WhenExists("EBC_Minimap", function()

  -- Minimap button border
  -- (1.14 reports a texture set from a file as its file ID, not its path: the ring is found by
  -- its shape too, the OVERLAY texture far larger than the button, as minimap button rings are)
  local function IsBorder(region)
    local tex = region:GetTexture()
    if type(tex) == "string" and strlower(gsub(tex, "/", "\\")) == "interface\\minimap\\minimap-trackingborder" then
      return true
    end
    return region.GetDrawLayer and region:GetDrawLayer() == "OVERLAY"
      and (region:GetWidth() or 0) >= 50 and (region:GetWidth() or 0) > (EBC_Minimap:GetWidth() or 0) * 1.4
  end
  for _, region in ipairs({ EBC_Minimap:GetRegions() }) do
    if region.GetTexture and IsBorder(region) then
      region:SetTexture(nil)
    end
  end

  -- Dropdown panel
  if EBCMinimapDropdown then
    StripTextures(EBCMinimapDropdown)
    CreateBackdrop(EBCMinimapDropdown, nil, nil, .75)
    CreateBackdropShadow(EBCMinimapDropdown)

    -- Checkbuttons
    for i = 1, 2 do
      local cb = _G["EBCMinimapDropdownCheckButton" .. i]
      if cb then
        SkinCheckbox(cb)
      end
    end

    -- Volume slider
    if EBCMinimapDropdownSlider then
      SkinSlider(EBCMinimapDropdownSlider)
    end
  end
  -- the rest of the panel's controls, and its "Join the Radio Discord!" button
  if _G.EBCMinimapDropdown then SkinControls(EBCMinimapDropdown) end
  end)
end)
