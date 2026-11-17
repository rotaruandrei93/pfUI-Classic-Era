pfUI:RegisterSkin("Mailbox", function ()
  local rawborder, border = GetBorderSize()
  local bpad = rawborder > 1 and border - GetPerfectPixel() or GetPerfectPixel()

  -- Compatibility
  local StationeryBackgroundLeft, StationeryBackgroundRight
  if pfUI_Compat114 then
    -- 1.14: up to 12 attachment slots to send and 16 to receive (1.12: one package slot).
    -- Blizzard sets the icon and quality on every update; pfUI fits the icon into its border
    -- and colours the border by the item's quality after that.
    local function QualityBorder(button, quality)
      if button.IconBorder then button.IconBorder:SetAlpha(0) end
      if quality and quality > 0 then
        local r, g, b = GetItemQualityColor(quality)
        button:SetBackdropBorderColor(r, g, b, 1)
      else
        button:SetBackdropBorderColor(GetStringColor(pfUI_config.appearance.border.color))
      end
    end

    for i = 1, (ATTACHMENTS_MAX_SEND or 12) do
      local button = _G["SendMailAttachment" .. i]
      if button then
        StripTextures(button)
        SkinButton(button, nil, nil, nil, nil, true)
      end
    end
    hooksecurefunc("SendMailFrame_Update", function()
      for i = 1, (ATTACHMENTS_MAX_SEND or 12) do
        local button = _G["SendMailAttachment" .. i]
        if button then
          if HasSendMailItem(i) then
            HandleIcon(button, button:GetNormalTexture())
            QualityBorder(button, select(5, GetSendMailItem(i)))
          else
            QualityBorder(button)
          end
        end
      end
    end)

    for i = 1, (ATTACHMENTS_MAX_RECEIVE or 16) do
      local button = _G["OpenMailAttachmentButton" .. i]
      if button then
        StripTextures(button)
        SkinButton(button, nil, nil, nil, _G["OpenMailAttachmentButton" .. i .. "IconTexture"])
      end
    end
    hooksecurefunc("OpenMail_Update", function()
      local id = InboxFrame.openMailID
      for i = 1, (ATTACHMENTS_MAX_RECEIVE or 16) do
        local button = _G["OpenMailAttachmentButton" .. i]
        if button then
          QualityBorder(button, id and HasInboxItem(id, i) and select(5, GetInboxItem(id, i)) or nil)
        end
      end
    end)

    StationeryBackgroundLeft, StationeryBackgroundRight = _G.StationeryBackgroundLeft, _G.StationeryBackgroundRight
  else
      do -- SendMailFrame
        local mailLoaded
        EventUtil.RegisterOnceFrameEventAndCallback("MAIL_SHOW", function()
          if not mailLoaded then
            StripTextures(SendMailPackageButton)
            SkinButton(SendMailPackageButton, nil, nil, nil, nil, true)

            hooksecurefunc("SendMailFrame_Update", function()
              HandleIcon(SendMailPackageButton, SendMailPackageButton:GetNormalTexture())

              local _, itemID = GetSendMailItemLink()
              if itemID then
                local quality = C_Item.GetItemQualityByID(itemID)
                local r,g,b = GetItemQualityColor(quality)
                SendMailPackageButton:SetBackdropBorderColor(r,g,b,1)
                else
                SendMailPackageButton:SetBackdropBorderColor(GetStringColor(pfUI_config.appearance.border.color))
              end
            end)
          end
        end)

        HookAddon("Mail", function()
          mailLoaded = true
          for i = 1, 21 do
            local button = _G["MailAttachment"..i]
            StripTextures(button)

            SkinButton(button, nil, nil, nil, nil, true)
            -- after Blizzard sets the attachment icon (a hook, not a replaced method)
            Reapply(button, "SetNormalTexture", function(self, tex)
              if button.item then
                HandleIcon(self, self:GetNormalTexture())
                local quality = C_Item.GetItemQuality(ItemLocation:CreateFromBagAndSlot(button.item[1], button.item[2]))
                local r,g,b = GetItemQualityColor(quality)
                self:SetBackdropBorderColor(r,g,b,1)
              else
                self:SetBackdropBorderColor(GetStringColor(pfUI_config.appearance.border.color))
              end
            end)
          end
          SkinButton(GetNoNameObject(InboxFrame, "Button", nil, "UI-Panel-Button-Up", OPENMAIL))
          local button = GetNoNameObject(SendMailFrame, "Button", nil, "UI-Panel-Button-Up", SEND_LABEL) -- this is SendMailMailButton
          SkinButton(button) -- hack! only it happened to do it
          button:ClearAllPoints()
          button:SetPoint("RIGHT", SendMailCancelButton, "LEFT", -2*bpad, 0)
        end)

        StationeryBackgroundLeft, StationeryBackgroundRight = _G.StationeryBackgroundLeft, _G.StationeryBackgroundRight
      end

      do -- OpenMailFrame
        SkinButton(OpenMailPackageButton, nil, nil, nil, OpenMailPackageButtonIconTexture)

        hooksecurefunc("InboxFrame_OnClick", function(index)
          OpenMailPackageButton:SetBackdropBorderColor(GetStringColor(pfUI_config.appearance.border.color))

          -- another player's item may not be cached yet
          local _, itemID = GetInboxItemLink(index)
          if not itemID then return end
          local item = Item:CreateFromItemID(itemID)
          item:ContinueOnItemLoad(function()
            local quality = item:GetItemQuality()
            if quality and InboxFrame.openMailID == index then
              local r,g,b = GetItemQualityColor(quality)
              OpenMailPackageButton:SetBackdropBorderColor(r,g,b,1)
            end
          end)
        end)
      end
  end

  StripTextures(MailFrame, true)
  CreateBackdrop(MailFrame, nil, nil, .75)
  CreateBackdropShadow(MailFrame)

  MailFrame.backdrop:SetPoint("TOPLEFT", 12, -12)
  MailFrame.backdrop:SetPoint("BOTTOMRIGHT", -30, 72)
  MailFrame:SetHitRectInsets(12,30,12,72)
  EnableMovable(MailFrame)

  SkinCloseButton(InboxCloseButton or MailFrameCloseButton, MailFrame.backdrop, -6, -6)

  SkinTab(MailFrameTab1)
  MailFrameTab1:ClearAllPoints()
  MailFrameTab1:SetPoint("TOPLEFT", MailFrame.backdrop, "BOTTOMLEFT", bpad, -(border + (border == 1 and 1 or 2)))
  SkinTab(MailFrameTab2)
  MailFrameTab2:ClearAllPoints()
  MailFrameTab2:SetPoint("LEFT", MailFrameTab1, "RIGHT", border*2 + 1, 0)

  do -- InboxFrame
    InboxTitleText:ClearAllPoints()
    InboxTitleText:SetPoint("TOP", MailFrame.backdrop, "TOP", 0, -10)

    CreateBackdrop(InboxFrame, nil, nil, .75)
    InboxFrame.backdrop:SetPoint("TOPLEFT", _G["MailItem"..1], "TOPLEFT", 0, 1)
    InboxFrame.backdrop:SetPoint("BOTTOMRIGHT", _G["MailItem"..INBOXITEMS_TO_DISPLAY], "BOTTOMRIGHT", 0, 0)
    _G["MailItem"..1]:SetPoint("TOPLEFT", 28, -70)

    for i = 1, INBOXITEMS_TO_DISPLAY do
      StripTextures(_G["MailItem"..i])
      StripTextures(_G["MailItem"..i.."Button"])
      SkinButton(_G["MailItem"..i.."Button"], nil, nil, nil, _G["MailItem"..i.."ButtonIcon"])
    end

    InboxPrevPageButton:ClearAllPoints()
    InboxPrevPageButton:SetPoint("TOPLEFT", InboxFrame.backdrop, "BOTTOMLEFT", 0, -10)

    InboxNextPageButton:ClearAllPoints()
    InboxNextPageButton:SetPoint("TOPRIGHT", InboxFrame.backdrop, "BOTTOMRIGHT", 0, -10)

    SkinArrowButton(InboxPrevPageButton, "left", 16)
    SkinArrowButton(InboxNextPageButton, "right", 16)

    InboxPrevPageButton:GetRegions():SetPoint("LEFT", InboxPrevPageButton, "RIGHT", 5, 0)
    InboxNextPageButton:GetRegions():SetPoint("RIGHT", InboxNextPageButton, "LEFT", -5, 0)
  end

  do -- SendMailFrame
    SendMailTitleText:ClearAllPoints()
    SendMailTitleText:SetPoint("TOP", MailFrame.backdrop, "TOP", 0, -10)

    StripTextures(SendMailNameEditBox, nil, "BACKGROUND")
    CreateBackdrop(SendMailNameEditBox, nil, true)
    StripTextures(SendMailSubjectEditBox, nil, "BACKGROUND")
    CreateBackdrop(SendMailSubjectEditBox, nil, true)

    SkinButton(SendMailCancelButton)
    SkinButton(SendMailMailButton)
    SendMailMailButton:ClearAllPoints()
    SendMailMailButton:SetPoint("RIGHT", SendMailCancelButton, "LEFT", -2*bpad, 0)

    StripTextures(SendMailFrame)
    StripTextures(SendMailScrollFrame)
    CreateBackdrop(SendMailScrollFrame, nil, true)
    SkinScrollbar(SendMailScrollFrameScrollBar)

    SkinMoneyInputFrame(SendMailMoney)

    if StationeryBackgroundLeft then
      StationeryBackgroundLeft:SetDrawLayer("BORDER")
      StationeryBackgroundLeft:SetAllPoints()
    end
    if StationeryBackgroundRight then StationeryBackgroundRight:Hide() end
  end

  do -- OpenMailFrame
    StripTextures(OpenMailFrame)
    CreateBackdrop(OpenMailFrame, nil, nil, .75)
    OpenMailFrame.backdrop:SetPoint("TOPLEFT", 10, -10)
    OpenMailFrame.backdrop:SetPoint("BOTTOMRIGHT", -32, 72)
    OpenMailFrame:SetHitRectInsets(10,32,10,72)

    SkinCloseButton(OpenMailCloseButton or OpenMailFrameCloseButton, OpenMailFrame.backdrop, -6, -6)

    OpenMailFrame:DisableDrawLayer("BACKGROUND")

    OpenMailTitleText:ClearAllPoints()
    OpenMailTitleText:SetPoint("TOP", OpenMailFrame.backdrop, "TOP", 0, -10)

    SkinButton(OpenMailCancelButton)
    SkinButton(OpenMailDeleteButton)
    OpenMailDeleteButton:ClearAllPoints()
    OpenMailDeleteButton:SetPoint("RIGHT", OpenMailCancelButton, "LEFT", -2*bpad, 0)
    SkinButton(OpenMailReplyButton)
    OpenMailReplyButton:ClearAllPoints()
    OpenMailReplyButton:SetPoint("RIGHT", OpenMailDeleteButton, "LEFT", -2*bpad, 0)

    SkinButton(OpenMailMoneyButton, nil, nil, nil, OpenMailMoneyButtonIconTexture)
    SkinButton(OpenMailLetterButton, nil, nil, nil, OpenMailLetterButtonIconTexture)

    StripTextures(OpenMailScrollFrame)
    CreateBackdrop(OpenMailScrollFrame, nil, true)
    SkinScrollbar(OpenMailScrollFrameScrollBar)

    OpenStationeryBackgroundLeft:SetDrawLayer("BORDER")
    OpenStationeryBackgroundLeft:SetTexCoord(.1,1,.1,.9)
    OpenStationeryBackgroundLeft:SetAllPoints()
    OpenStationeryBackgroundRight:Hide()
  end
end)
