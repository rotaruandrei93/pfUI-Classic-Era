pfUI:RegisterSkin("Transmog", function ()
  -- (Turtle WoW, and servers with the same transmog window: made after pfUI loads on some)
  WhenExists("TransmogFrame", function()

  -- Strip all background/border textures from the main frame
  -- The frame has Background1/2 (ui1/ui2 textures) and a Splash texture
  StripTextures(TransmogFrame, true)

  -- Apply pfUI backdrop
  CreateBackdrop(TransmogFrame, nil, nil, .75)
  CreateBackdropShadow(TransmogFrame)
  EnableMovable(TransmogFrame)

  -- Close button
  if _G.TransmogFrameCloseButton then SkinCloseButton(TransmogFrameCloseButton, TransmogFrame.backdrop, -6, -6) end
  if _G.TransmogFramePortrait then KillTexture(TransmogFramePortrait) end
  if _G.TransmogFrameRaceBackground then KillTexture(TransmogFrameRaceBackground) end

  -- Buttons
  -- (the Items / Outfits tabs: the window sets their art again when a tab is picked, so it is
  -- flattened again then: textures the window sets go, pfUI's box stays)
  local function KeepFlat(button)
    if not button or button.pfFlat then return end
    button.pfFlat = true
    StripTextures(button)
    SkinButton(button)
    local function Flatten()
      for _, getter in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture" }) do
        local tex = button[getter] and button[getter](button)
        if tex then tex:SetAlpha(0) end
      end
      for _, region in ipairs({ button:GetRegions() }) do
        if region.GetObjectType and region:GetObjectType() == "Texture" and region ~= button:GetHighlightTexture() then
          region:SetAlpha(0)
        end
      end
    end
    for _, method in ipairs({ "SetNormalTexture", "SetPushedTexture", "SetDisabledTexture", "LockHighlight", "SetButtonState" }) do
      if button[method] then hooksecurefunc(button, method, Flatten) end
    end
    button:HookScript("OnClick", pfScript("OnClick", Flatten))
    button:HookScript("OnShow", pfScript("OnShow", Flatten))
    Flatten()
  end
  KeepFlat(_G.TransmogFrameItemsButton)
  KeepFlat(_G.TransmogFrameSetsButton)
  if TransmogFrameSaveOutfit then SkinButton(TransmogFrameSaveOutfit) end
  if TransmogFrameApplyButton then SkinButton(TransmogFrameApplyButton) end

  -- Search box
  if TransmogFrameSearch then
    StripTextures(TransmogFrameSearch)
    CreateBackdrop(TransmogFrameSearch)
  end

  -- Outfits dropdown
  if TransmogFrameOutfits then
    SkinDropDown(TransmogFrameOutfits)
  end

  -- the search box: one line above the outfits drop down and Save, from the drop down's left edge
  -- to Save's right edge (its own frame was a large box)
  if TransmogFrameSearch and TransmogFrameOutfits and TransmogFrameSaveOutfit then
    local left = rawget(TransmogFrameOutfits, "backdrop") or TransmogFrameOutfits
    local right = rawget(TransmogFrameSaveOutfit, "backdrop") or TransmogFrameSaveOutfit
    TransmogFrameSearch:ClearAllPoints()
    TransmogFrameSearch:SetPoint("BOTTOMLEFT", left, "TOPLEFT", 0, 4)
    TransmogFrameSearch:SetPoint("BOTTOMRIGHT", right, "TOPRIGHT", 0, 4)
    TransmogFrameSearch:SetHeight(20)
    if TransmogFrameSearch.SetTextInsets then TransmogFrameSearch:SetTextInsets(5, 5, 0, 0) end
    if rawget(TransmogFrameSearch, "backdrop") then
      TransmogFrameSearch.backdrop:ClearAllPoints()
      TransmogFrameSearch.backdrop:SetAllPoints(TransmogFrameSearch)
    end
  end

  -- Pagination arrows
  if TransmogFrameLeftArrow then
    StripTextures(TransmogFrameLeftArrow)
    SkinArrowButton(TransmogFrameLeftArrow, "left", 18)
  end
  if TransmogFrameRightArrow then
    StripTextures(TransmogFrameRightArrow)
    SkinArrowButton(TransmogFrameRightArrow, "right", 18)
  end

  -- Equipment slots from TransmogPlayerSlotTemplate
  -- Names come directly from XML: HeadSlot, ShoulderSlot, etc.
  -- ShirtSlot IS in the InventorySlots table in the Lua (slot 4) so we include it
  local slots = {
    "HeadSlot", "ShoulderSlot", "BackSlot", "ChestSlot",
    "ShirtSlot", "TabardSlot", "WristSlot", "HandsSlot",
    "WaistSlot", "LegsSlot", "FeetSlot",
    "MainHandSlot", "SecondaryHandSlot", "RangedSlot",
  }

  for _, name in ipairs(slots) do
    local slot = _G[name]
    if slot then
      -- Strip all the custom transmog border textures defined in TransmogPlayerSlotTemplate
      -- NoEquip is intentionally kept (shows the X when slot is empty)
      local textures = { "Border", "BorderHi", "BorderFull", "BorderSelected", "BorderHighlight" }
      for _, t in ipairs(textures) do
        local tex = _G[name .. t]
        if tex then tex:SetTexture(nil) end
      end

      -- Apply pfUI backdrop to the slot button
      CreateBackdrop(slot, nil, true)

      -- Fix the item icon to fill the slot properly
      local icon = _G[name .. "ItemIcon"]
      if icon then
        icon:SetTexCoord(.08, .92, .08, .92)
        icon:ClearAllPoints()
        icon:SetPoint("TOPLEFT", slot, "TOPLEFT", 1, -1)
        icon:SetPoint("BOTTOMRIGHT", slot, "BOTTOMRIGHT", -1, 1)
      end
    end
  end

  -- TransmogFrameLookTemplate items (browsing grid, named TransmogFrameLook1..15)
  -- Each has a Button child and a DressUpModel child
  local function SkinLookButton(frame)
    if not frame or frame._pfSkinned then return end
    frame._pfSkinned = true
    local btn = _G[frame:GetName() .. "Button"]
    if btn then
      StripTextures(btn)
      CreateBackdrop(btn, nil, true)
    end
  end

  TransmogFrame:HookScript("OnShow", pfScript("OnShow", function()
    for i = 1, 20 do
      SkinLookButton(_G["TransmogFrameLook" .. i])
    end
  end))
  -- the rest of the window's controls
  if pfUI_Compat114 then
    SkinWindowArt(TransmogFrame)
    TransmogFrame:HookScript("OnShow", pfScript("OnShow", function() SkinWindowArt(TransmogFrame) end))
  end
  end)
end)
