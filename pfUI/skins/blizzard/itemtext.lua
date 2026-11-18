pfUI:RegisterSkin("Books", function ()
  StripTextures(ItemTextFrame)
  CreateBackdrop(ItemTextFrame, nil, nil, .75)
  CreateBackdropShadow(ItemTextFrame)

  ItemTextFrame.backdrop:SetPoint("TOPLEFT", 12, -12)
  ItemTextFrame.backdrop:SetPoint("BOTTOMRIGHT", -30, 72)
  ItemTextFrame:SetHitRectInsets(12,30,12,72)
  EnableMovable(ItemTextFrame)

  SkinCloseButton(ItemTextCloseButton, ItemTextFrame.backdrop, -6, -6)

  ItemTextScrollFrame:SetWidth(292)
  ItemTextPageText:SetWidth(282)
  ItemTextPageText:ClearAllPoints()
  ItemTextPageText:SetPoint("TOPLEFT", 4, -15)

  ItemTextTitleText:ClearAllPoints()
  ItemTextTitleText:SetPoint("TOP", ItemTextFrame.backdrop, "TOP", 0, -10)

  StripTextures(ItemTextScrollFrame)
  CreateBackdrop(ItemTextScrollFrame, nil, true, .75)
  SkinScrollbar(ItemTextScrollFrameScrollBar)
  ItemTextScrollFrame:ClearAllPoints()
  ItemTextScrollFrame:SetPoint("TOPRIGHT", -66, -46)

  -- add new background
  local bg = ItemTextScrollFrame:CreateTexture(nil, "BORDER")
  bg:SetAllPoints()
  bg:SetTexCoord(.1,1,0,1)
  bg:SetTexture("Interface\\Stationery\\StationeryTest1")

  -- a dark page with white text instead of the parchment when the option is on (pfUI-DQB), read
  -- each time a page shows (no reload needed). Blizzard colors the text for its material on each
  -- page, so it is recolored right after; its material goes to bg through hooks (replaced
  -- SetTexture/Show/Hide would taint the item text code).
  local STATIONERY = "Interface\\Stationery\\StationeryTest1"
  local material
  local function ApplyPage()
    if DarkPages("books") then
      bg:SetColorTexture(0, 0, 0, .5)
      -- body text white, headings gold
      ItemTextPageText:SetTextColor("P", 1, 1, 1)
      for _, tag in pairs({ "H1", "H2", "H3" }) do ItemTextPageText:SetTextColor(tag, 1, .82, 0) end
      SetPageText(ItemTextTitleText, true)
      SetPageText(ItemTextCurrentPage)
    else
      bg:SetTexture(material or STATIONERY)
    end
  end
  Reapply(ItemTextMaterialTopLeft, "SetTexture", function(self, texture)
    if texture then material = texture end
    ApplyPage()
  end)
  Reapply(ItemTextMaterialTopLeft, "Hide", function()
    material = nil
    ApplyPage()
  end)
  ItemTextFrame:HookScript("OnEvent", pfScript("OnEvent", ApplyPage))
  ItemTextFrame:HookScript("OnShow", pfScript("OnShow", ApplyPage))

  -- disable meterial backgrounds: they stay see-through whatever Blizzard shows
  for _, corner in pairs({ ItemTextMaterialTopLeft, ItemTextMaterialTopRight, ItemTextMaterialBotLeft, ItemTextMaterialBotRight }) do
    corner:SetAlpha(0)
  end

  ItemTextCurrentPage:ClearAllPoints()
  ItemTextCurrentPage:SetPoint("TOP", ItemTextScrollFrame, "BOTTOM", 0, -10)
  -- "Page 2" instead of "2": rewritten right after Blizzard sets the number
  Reapply(ItemTextCurrentPage, "SetText", function(self, text)
    if tonumber(text) then self:SetText(format(PAGE_NUMBER, text)) end
  end)

  ItemTextCurrentPage:SetFontObject("GameFontWhite")
  SkinArrowButton(ItemTextPrevPageButton, "left", 18)
  ItemTextPrevPageButton:ClearAllPoints()
  ItemTextPrevPageButton:SetPoint("TOPLEFT", ItemTextScrollFrame, "BOTTOMLEFT", 0, -6)
  SkinArrowButton(ItemTextNextPageButton, "right", 18)
  ItemTextNextPageButton:ClearAllPoints()
  ItemTextNextPageButton:SetPoint("TOPRIGHT", ItemTextScrollFrame, "BOTTOMRIGHT", 0, -6)

  -- page and scroll buttons stay visible and are only greyed out when Blizzard would hide them.
  -- Hooks (Reapply), not replaced Show/Hide methods: those would taint the item text code.
  local function KeepShown(btn, onShow, onHide)
    Reapply(btn, "Show", function(self) if onShow then onShow(self) end end)
    Reapply(btn, "Hide", function(self) self:Show(); if onHide then onHide(self) end end)
  end
  local function enable(self) self:Enable() end
  local function disable(self) self:Disable() end
  KeepShown(ItemTextNextPageButton, enable, disable)
  KeepShown(ItemTextPrevPageButton, enable, disable)

  do -- do not hide the scrollbar
    ItemTextScrollFrame:Show()
    ItemTextScrollFrameScrollBar:Show()
    ItemTextScrollFrameScrollBarScrollUpButton:Show()
    ItemTextScrollFrameScrollBarScrollDownButton:Show()

    KeepShown(ItemTextScrollFrame)
    KeepShown(ItemTextScrollFrameScrollBar,
      function(self) if self.thumb then self.thumb:Show() end end,
      function(self) if self.thumb then self.thumb:Hide() end end)
    KeepShown(ItemTextScrollFrameScrollBarScrollUpButton,
      function(self) if self:GetParent():GetValue() ~= 0 then self:Enable() end end, disable)
    KeepShown(ItemTextScrollFrameScrollBarScrollDownButton, enable, disable)

    local first
    ItemTextFrame:HookScript("OnShow", pfScript("OnShow", function()
      if not first then -- it is necessary to update the scrollbar when you first open the frame
        ItemTextScrollFrameScrollBar:Show()
        ItemTextScrollFrameScrollBar:Hide()
        ItemTextScrollFrameScrollBarScrollUpButton:Show()
        ItemTextScrollFrameScrollBarScrollUpButton:Hide()
        ItemTextScrollFrameScrollBarScrollDownButton:Show()
        ItemTextScrollFrameScrollBarScrollDownButton:Hide()
        first = true
      end
    end))
  end

  CreateBackdrop(ItemTextStatusBar, nil, true)
  ItemTextStatusBar:DisableDrawLayer("OVERLAY")
  ItemTextStatusBar:SetStatusBarTexture(pfUI.media["img:bar"])
  ItemTextStatusBar:SetHeight(12)
  ItemTextStatusBar:ClearAllPoints()
  ItemTextStatusBar:SetPoint("BOTTOM", ItemTextScrollFrame, "BOTTOM", 0, 50)
end)
