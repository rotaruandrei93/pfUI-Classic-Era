pfUI:RegisterSkin("KeyBindings", function ()
  local rawborder, border = GetBorderSize()
  local bpad = rawborder > 1 and border - GetPerfectPixel() or GetPerfectPixel()

  HookAddon("Blizzard_BindingUI", function()
    -- 1.14: the rows are KeyBindingFrame.keyBindingRows (key1Button / key2Button, silver stretch
    -- buttons), the buttons are parent keys; the list and its box are tooltip-border frames
    -- (SkinControls). Blizzard's mouse handlers on the key buttons stay: replacing them taints.
    if pfUI_Compat114 and KeyBindingFrame.keyBindingRows then
      local f = KeyBindingFrame
      SkinWindow(f, 2, 10, 42, 10)
      if f.header then StripTextures(f.header); if f.header.text then f.header.text:ClearAllPoints(); f.header.text:SetPoint("TOP", f.backdrop or f, "TOP", 0, -8) end end
      if f.scrollFrame and f.scrollFrame.ScrollBar then SkinScrollbar(f.scrollFrame.ScrollBar) end
      if _G.KeyBindingFrameScrollFrameScrollBar then SkinScrollbar(KeyBindingFrameScrollFrameScrollBar) end
      if f.scrollFrame then
        for _, key in pairs({ "scrollBorderTop", "scrollBorderBottom", "scrollBorderMiddle" }) do
          if f.scrollFrame[key] then KillTexture(f.scrollFrame[key]) end
        end
      end
      if f.characterSpecificButton then SkinCheckbox(f.characterSpecificButton) end
      for _, key in pairs({ "unbindButton", "okayButton", "cancelButton", "defaultsButton" }) do
        if f[key] then SkinButton(f[key]) end
      end
      for _, row in ipairs(f.keyBindingRows) do
        if row.key1Button then SkinButton(row.key1Button) end
        if row.key2Button then SkinButton(row.key2Button) end
      end
      SkinControls(f)
      f:HookScript("OnShow", pfScript("OnShow", function() SkinControls(f) end))
      return
    end
    StripTextures(KeyBindingFrame)
    CreateBackdrop(KeyBindingFrame, nil, nil, .75)
    CreateBackdropShadow(KeyBindingFrame)

    KeyBindingFrame.backdrop:SetPoint("TOPLEFT", 2, 10)
    KeyBindingFrame.backdrop:SetPoint("BOTTOMRIGHT", -42, 10)
    KeyBindingFrame:SetHitRectInsets(2,42,10,10)
    EnableMovable(KeyBindingFrame)

    SkinScrollbar(KeyBindingFrameScrollFrameScrollBar)

    SkinCheckbox(KeyBindingFrameCharacterButton)

    SkinButton(KeyBindingFrameDefaultButton)
    SkinButton(KeyBindingFrameCancelButton)

    SkinButton(KeyBindingFrameOkayButton)
    SkinButton(KeyBindingFrameOkayButton)
    KeyBindingFrameOkayButton:ClearAllPoints()
    KeyBindingFrameOkayButton:SetPoint("RIGHT", KeyBindingFrameCancelButton, "LEFT", -2*bpad, 0)

    SkinButton(KeyBindingFrameUnbindButton)
    SkinButton(KeyBindingFrameUnbindButton)
    KeyBindingFrameUnbindButton:ClearAllPoints()
    KeyBindingFrameUnbindButton:SetPoint("RIGHT", KeyBindingFrameOkayButton, "LEFT", -2*bpad, 0)

    for key = 1, KEY_BINDINGS_DISPLAYED do
      for btn = 1, 2 do
        local button = _G["KeyBindingFrameBinding"..key.."Key"..btn.."Button"]
        StripTextures(button)
        SkinButton(button)
        button:SetScript("OnMouseDown", pfScript("OnMouseDown", nop))
        button:SetScript("OnMouseUp", pfScript("OnMouseUp", nop))
      end
    end
  end)
end)
