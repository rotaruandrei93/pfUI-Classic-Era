pfUI:RegisterSkin("Popup Dialogs", function ()
  for i = 1, STATICPOPUP_NUMDIALOGS or 4 do
    local dialog = _G["StaticPopup"..i]
    if dialog then
      local name = dialog:GetName()

      local money = _G[name.."MoneyInputFrame"] or dialog.moneyInputFrame
      if money then pcall(SkinMoneyInputFrame, money) end

      -- 1.14 draws the border with a NineSlice / backdrop child
      if dialog.Border and dialog.Border.Hide then dialog.Border:Hide() end
      if dialog.SetBackdrop then pcall(dialog.SetBackdrop, dialog, nil) end

      CreateBackdrop(dialog, nil, true, .75)
      CreateBackdropShadow(dialog)

      local close = _G[name.."CloseButton"] or dialog.CloseButton
      if close then pcall(SkinCloseButton, close, dialog, -6, -6) end

      for b = 1, 4 do
        local button = _G[name.."Button"..b] or dialog["button"..b]
        if button then pcall(SkinButton, button) end
      end
      local extra = _G[name.."ExtraButton"] or dialog.extraButton
      if extra then pcall(SkinButton, extra) end

      local editbox = _G[name.."EditBox"] or dialog.editBox
      if editbox then
        editbox:DisableDrawLayer("BACKGROUND")
        for _, key in pairs({ "Left", "Right", "Mid", "Middle" }) do
          local tex = _G[editbox:GetName() and (editbox:GetName()..key) or ""] or editbox[key]
          if tex and tex.SetTexture then tex:SetTexture(nil) end
        end
        CreateBackdrop(editbox)
        editbox:SetHeight(18)
      end

      -- 1.12 only
      local wide_editbox = _G[name.."WideEditBox"] or dialog.wideEditBox
      if wide_editbox then
        wide_editbox:DisableDrawLayer("BACKGROUND")
        CreateBackdrop(wide_editbox)
        wide_editbox:SetHeight(18)
        wide_editbox:ClearAllPoints()
        wide_editbox:SetPoint("BOTTOM", 0, 45)
      end
    end
  end
end)
