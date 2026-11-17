pfUI:RegisterSkin("Battlefield Minimap", function ()
  local rawborder, border = GetBorderSize()

  -- 1.14: the battlefield map is a map canvas (Blizzard_BattlefieldMap): BattlefieldMapFrame with its
  -- border in BorderFrame, and BattlefieldMapTab as the drag handle with the options menu
  HookAddon("Blizzard_BattlefieldMap", function()
    local map, tab = _G.BattlefieldMapFrame, _G.BattlefieldMapTab
    if not map then return end
    if map.BorderFrame then StripTextures(map.BorderFrame) end
    CreateBackdrop(map, nil, nil, 0)
    CreateBackdropShadow(map)

    local close = map.BorderFrame and map.BorderFrame.CloseButton
    if close then SkinCloseButton(close, map, 0, 0) end

    if tab then
      SkinTab(tab)
      if tab.Text then
        tab.Text:ClearAllPoints()
        tab.Text:SetPoint("CENTER", 0, 0)
      end
      map:HookScript("OnShow", pfScript("OnShow", function() tab:Hide() end))
      if tab.ShowOpacity then
        hooksecurefunc(tab, "ShowOpacity", function()
          OpacityFrame:ClearAllPoints()
          OpacityFrame:SetPoint("TOPRIGHT", map, "TOPLEFT", -2*border, 0)
        end)
      end
    end
  end)

  HookAddon("Blizzard_BattlefieldMinimap", function()
    StripTextures(BattlefieldMinimap)
    CreateBackdrop(BattlefieldMinimap, nil, nil, 0)
    CreateBackdropShadow(BattlefieldMinimap)

    BattlefieldMinimap:SetSize(220, 146)

    SkinCloseButton(BattlefieldMinimapCloseButton, BattlefieldMinimap, 0, 0)

    SkinTab(BattlefieldMinimapTab)
    BattlefieldMinimapTabText:ClearAllPoints()
    BattlefieldMinimapTabText:SetPoint("CENTER", 0, 0)

    BattlefieldMinimap:HookScript("OnShow", pfScript("OnShow", function()
      BattlefieldMinimapTab:Hide()
    end))

    hooksecurefunc("BattlefieldMinimap_ShowOpacity", function()
      OpacityFrame:ClearAllPoints()
      OpacityFrame:SetPoint("TOPRIGHT", "BattlefieldMinimap", "TOPLEFT", -2*border, 0)
    end)
  end)
end)
