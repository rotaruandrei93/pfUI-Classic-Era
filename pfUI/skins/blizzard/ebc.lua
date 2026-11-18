pfUI:RegisterSkin("Everlook Broadcasting", function ()
  -- (Turtle WoW, and servers with the same radio: made after pfUI loads on some)
  WhenExists("EBC_Minimap", function()

  -- Minimap button border
  for _, region in ipairs({ EBC_Minimap:GetRegions() }) do
    if region.GetTexture and region:GetTexture() == "Interface\\Minimap\\MiniMap-TrackingBorder" then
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
