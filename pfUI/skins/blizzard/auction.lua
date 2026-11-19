pfUI:RegisterSkin("Auctionhouse", function ()
  local rawborder, border = GetBorderSize()
  local bpad = rawborder > 1 and border - GetPerfectPixel() or GetPerfectPixel()
  HookAddon("Blizzard_AuctionUI", function()
    SkinArrowButton(BidPrevPageButton, "left", 18)
    SkinArrowButton(BidNextPageButton, "right", 18)
    SkinArrowButton(AuctionsPrevPageButton, "left", 18)
    SkinArrowButton(AuctionsNextPageButton, "right", 18)

    -- (1.14) the radio buttons, check boxes, insets and money backgrounds of the three tabs
    if pfUI_Compat114 then
      AuctionFrame:HookScript("OnShow", pfScript("OnShow", function() SkinWindowArt(AuctionFrame) end))
    end

    if pfUI_Compat114 and SetUIPanelAttribute and UIPanelWindows and UIPanelWindows.AuctionFrame then
      -- 1.14: the game's window manager places the window (after its OnShow, so a point set there
      -- does not hold), 16 px left of the edge for Blizzard's shadowed art; pfUI's border starts at
      -- the frame's edge, which then touched the screen's left edge. Blizzard's own setting for it:
      AfterCombat("auction:xoffset", function() SetUIPanelAttribute(AuctionFrame, "xoffset", 8) end)
    else
      hooksecurefunc("AuctionFrame_OnShow", function()
        AuctionFrame:ClearAllPoints()
        AuctionFrame:SetPoint("TOPLEFT", 10, -104)
      end)
    end

    StripTextures(AuctionFrame, true)
    CreateBackdrop(AuctionFrame, nil, nil, .75)
    CreateBackdropShadow(AuctionFrame)
    EnableMovable(AuctionFrame)

    SkinCloseButton(AuctionFrameCloseButton, AuctionFrame.backdrop, -6, -6)

    AuctionFrame:DisableDrawLayer("BACKGROUND")

    SkinTab(AuctionFrameTab1)
    AuctionFrameTab1:ClearAllPoints()
    AuctionFrameTab1:SetPoint("TOPLEFT", AuctionFrame.backdrop, "BOTTOMLEFT", bpad, -(border + (border == 1 and 1 or 2)))
    SkinTab(AuctionFrameTab2)
    AuctionFrameTab2:ClearAllPoints()
    AuctionFrameTab2:SetPoint("LEFT", AuctionFrameTab1, "RIGHT", border*2 + 1, 0)
    SkinTab(AuctionFrameTab3)
    AuctionFrameTab3:ClearAllPoints()
    AuctionFrameTab3:SetPoint("LEFT", AuctionFrameTab2, "RIGHT", border*2 + 1, 0)

    do -- Browse Tab
      BrowseTitle:ClearAllPoints()
      BrowseTitle:SetPoint("TOP", AuctionFrame.backdrop, "TOP", 0, -10)

      StripTextures(BrowseFilterScrollFrame)
      SkinScrollbar(BrowseFilterScrollFrameScrollBar)
      for i = 1, NUM_FILTERS_TO_DISPLAY do
        SkinButton(_G["AuctionFilterButton"..i])
      end
      -- Blizzard sets each filter button's background and its alpha on every update
      -- (FilterButton_SetUp): it is hidden again right after (a hook)
      if FilterButton_SetUp then
        hooksecurefunc("FilterButton_SetUp", function(button)
          local tex = button and button.GetNormalTexture and button:GetNormalTexture()
          if tex then tex:SetAlpha(0) end
        end)
      end

      StripTextures(BrowseScrollFrame)
      SkinScrollbar(BrowseScrollFrameScrollBar)

      local sort_buttons = {BrowseQualitySort,BrowseLevelSort,BrowseDurationSort,BrowseHighBidderSort,BrowseCurrentBidSort}
      for _,v in pairs(sort_buttons) do
        StripTextures(v, nil, "BACKGROUND")
        CreateBackdrop(v, nil, true)
        v:SetHighlightTexture("")
      end

      for i = 1, NUM_BROWSE_TO_DISPLAY do
        local button = _G["BrowseButton"..i]
        if button then
          StripTextures(button, nil, "BACKGROUND")
          CreateBackdrop(button, nil, true)

          local highlight = button:GetHighlightTexture()
          if highlight then
            highlight:SetHeight(40)
          end
        end

        local item = _G["BrowseButton"..i.."Item"]
        if item then
          StripTextures(item)
          SkinButton(item, nil, nil, nil, nil, true)
          item:ClearAllPoints()
          item:SetPoint("LEFT", 2, 0)
        end
      end
      hooksecurefunc("AuctionFrameBrowse_Update", function()
        for i = 1, NUM_BROWSE_TO_DISPLAY do
          HandleIcon(_G["BrowseButton"..i.."Item"], _G["BrowseButton"..i.."ItemIconTexture"])
        end
      end)

      SkinArrowButton(BrowsePrevPageButton, "left", 18)
      SkinArrowButton(BrowseNextPageButton, "right", 18)
      -- 1.14: the page arrows sit on the last row of the list (anchored to BrowseButton8), under the
      -- rows. Build 62 put them on the bid line, where they ran over your money: they go to the title
      -- line's left end now, the result count between them ("Items 1 - 50 (692 total)")
      -- (their "Prev" / "Next" words go: the arrows say it)
      if pfUI_Compat114 then
        for _, b in ipairs({ BrowsePrevPageButton, BrowseNextPageButton }) do
          for _, r in ipairs({ b:GetRegions() }) do
            if r.GetObjectType and r:GetObjectType() == "FontString" then r:SetAlpha(0) end
          end
          b:SetFrameLevel(BrowseBidButton:GetFrameLevel() + 2)
        end
        local box = AuctionFrame.backdrop or AuctionFrame
        -- (the title line's empty left part: the filter list can grow down to the money)
        if BrowseSearchCountText then
          BrowsePrevPageButton:ClearAllPoints()
          BrowsePrevPageButton:SetPoint("TOPLEFT", box, "TOPLEFT", 10, -6)
          BrowseSearchCountText:ClearAllPoints()
          BrowseSearchCountText:SetPoint("LEFT", BrowsePrevPageButton, "RIGHT", 6, 0)
          BrowseNextPageButton:ClearAllPoints()
          BrowseNextPageButton:SetPoint("LEFT", BrowseSearchCountText, "RIGHT", 6, 0)
        end
      end
      SkinCheckbox(IsUsableCheckButton, 22)
      SkinCheckbox(ShowOnPlayerCheckButton)

      local editboxes = {BrowseName, BrowseMinLevel, BrowseMaxLevel}
      for _,v in pairs(editboxes) do
        StripTextures(v, nil, "BACKGROUND")
        CreateBackdrop(v, nil, true)
      end
      BrowseName:ClearAllPoints()
      BrowseName:SetPoint("TOPLEFT", AuctionFrame.backdrop, "TOPLEFT", 30, -54)
      BrowseNameText:ClearAllPoints()
      BrowseNameText:SetPoint("BOTTOMLEFT", BrowseName, "TOPLEFT", 4, 4)
      BrowseMinLevel:ClearAllPoints()
      BrowseMinLevel:SetPoint("LEFT", BrowseName, "RIGHT", 10, 0)
      BrowseLevelText:ClearAllPoints()
      BrowseLevelText:SetPoint("BOTTOMLEFT", BrowseMinLevel, "TOPLEFT", 4, 4)
      BrowseLevelHyphen:ClearAllPoints()
      BrowseLevelHyphen:SetPoint("LEFT", BrowseMinLevel, "RIGHT", 4, 0)

      SkinDropDown(BrowseDropDown)
      BrowseDropDown:ClearAllPoints()
      BrowseDropDown:SetPoint("LEFT", BrowseMaxLevel, "RIGHT", 20, 0)
      -- 1.14: Blizzard never gives this drop down a width, so it kept the template's 40 px: pfUI's
      -- box was a sliver with the rarity name hanging out of it. It gets one (set directly:
      -- UIDropDownMenu_SetWidth would write its flag onto the frame), the name between the box's
      -- left edge and the arrow, and the "Rarity" label above the box like the other labels.
      if pfUI_Compat114 then
        BrowseDropDown:SetWidth(130)
        FitDropDownText(BrowseDropDown, 0)
        if BrowseDropDownName then
          BrowseDropDownName:ClearAllPoints()
          BrowseDropDownName:SetPoint("BOTTOMLEFT", BrowseDropDown.backdrop, "TOPLEFT", 4, 4)
        end
      end

      SkinMoneyInputFrame(BrowseBidPrice)

      SkinButton(BrowseSearchButton)

      -- 1.14: the search row in one line and one height (reported in game: its parts were of
      -- different heights on different lines): the boxes, the rarity box, the Search button and the
      -- two check boxes 22 px high on the name box's middle line, left to right from the rarity
      -- box: "Usable Items" and its box, Search, "Display on Character" and its box
      if pfUI_Compat114 then
        local H = 22
        for _, box in ipairs({ BrowseName, BrowseMinLevel, BrowseMaxLevel }) do box:SetHeight(H) end
        -- (pfUI's box of the drop down is H high from 1 px under the frame's top, 15 in from the
        -- sides: the frame itself keeps Blizzard's height, which UIDropDownMenu_Initialize sets
        -- again on every show; placed so the box's top meets the name box's)
        BrowseDropDown.backdrop:ClearAllPoints()
        BrowseDropDown.backdrop:SetPoint("TOPLEFT", BrowseDropDown, "TOPLEFT", 15, -1)
        BrowseDropDown.backdrop:SetPoint("TOPRIGHT", BrowseDropDown, "TOPRIGHT", -15, -1)
        BrowseDropDown.backdrop:SetHeight(H)
        BrowseDropDown:ClearAllPoints()
        BrowseDropDown:SetPoint("TOPLEFT", BrowseMaxLevel, "TOPRIGHT", 20 - 15, 1)
        local function Check(check, size) if check then check:SetSize(size, size) end end
        Check(IsUsableCheckButton, H - 2)
        Check(ShowOnPlayerCheckButton, H - 2)
        BrowseSearchButton:SetHeight(H)
        if BrowseIsUsableText then
          BrowseIsUsableText:ClearAllPoints()
          BrowseIsUsableText:SetPoint("LEFT", BrowseDropDown.backdrop, "RIGHT", 24, 0)
        end
        IsUsableCheckButton:ClearAllPoints()
        IsUsableCheckButton:SetPoint("LEFT", BrowseIsUsableText or BrowseDropDown.backdrop, "RIGHT", 6, 0)
        BrowseSearchButton:ClearAllPoints()
        BrowseSearchButton:SetPoint("LEFT", IsUsableCheckButton, "RIGHT", 16, 0)
        if BrowseShowOnCharacterText then
          BrowseShowOnCharacterText:ClearAllPoints()
          BrowseShowOnCharacterText:SetPoint("LEFT", BrowseSearchButton, "RIGHT", 24, 0)
        end
        ShowOnPlayerCheckButton:ClearAllPoints()
        ShowOnPlayerCheckButton:SetPoint("LEFT", BrowseShowOnCharacterText or BrowseSearchButton, "RIGHT", 6, 0)
      end
      SkinButton(BrowseCloseButton)
      SkinButton(BrowseBuyoutButton)
      BrowseBuyoutButton:ClearAllPoints()
      BrowseBuyoutButton:SetPoint("RIGHT", BrowseCloseButton, "LEFT", -2*bpad, 0)
      SkinButton(BrowseBidButton)
      BrowseBidButton:ClearAllPoints()
      BrowseBidButton:SetPoint("RIGHT", BrowseBuyoutButton, "LEFT", -2*bpad, 0)
    end

    do -- Bid Tab
      BidTitle:ClearAllPoints()
      BidTitle:SetPoint("TOP", AuctionFrame.backdrop, "TOP", 0, -10)

      local sort_buttons = {BidQualitySort,BidLevelSort,BidDurationSort,BidBuyoutSort,BidStatusSort, BidBidSort}
      for _,v in pairs(sort_buttons) do
        StripTextures(v, nil, "BACKGROUND")
        CreateBackdrop(v, nil, true)
        v:SetHighlightTexture("")
      end

      StripTextures(BidScrollFrame)
      SkinScrollbar(BidScrollFrameScrollBar)
      for i = 1, NUM_BIDS_TO_DISPLAY do
        local button = _G["BidButton"..i]
        StripTextures(button, nil, "BACKGROUND")
        CreateBackdrop(button, nil, true)
        button:GetHighlightTexture():SetHeight(40)

        local item = _G["BidButton"..i.."Item"]
        StripTextures(item)
        SkinButton(item, nil, nil, nil, nil, true)
        item:ClearAllPoints()
        item:SetPoint("LEFT", 2, 0)
      end
      hooksecurefunc("AuctionFrameBid_Update", function()
        for i = 1, NUM_BIDS_TO_DISPLAY do
          HandleIcon(_G["BidButton"..i.."Item"], _G["BidButton"..i.."ItemIconTexture"])
        end
      end)

      SkinMoneyInputFrame(BidBidPrice)
      BidBidPrice:ClearAllPoints()
      BidBidPrice:SetPoint("BOTTOM", 25, 18)
      BidBidText:ClearAllPoints()
      BidBidText:SetPoint("BOTTOMRIGHT", AuctionFrameBid, "BOTTOM", -74, 21)

      SkinButton(BidCloseButton)
      SkinButton(BidBuyoutButton)
      BidBuyoutButton:ClearAllPoints()
      BidBuyoutButton:SetPoint("RIGHT", BidCloseButton, "LEFT", -2*bpad, 0)
      SkinButton(BidBidButton)
      BidBidButton:ClearAllPoints()
      BidBidButton:SetPoint("RIGHT", BidBuyoutButton, "LEFT", -2*bpad, 0)
    end

    do -- Auctions Tab
      AuctionsTitle:ClearAllPoints()
      AuctionsTitle:SetPoint("TOP", AuctionFrame.backdrop, "TOP", 0, -10)

      local sort_buttons = {AuctionsQualitySort,AuctionsDurationSort,AuctionsHighBidderSort,AuctionsBidSort}
      for _,v in pairs(sort_buttons) do
        StripTextures(v, nil, "BACKGROUND")
        CreateBackdrop(v, nil, true)
        v:SetHighlightTexture("")
      end

      StripTextures(AuctionsScrollFrame)
      SkinScrollbar(AuctionsScrollFrameScrollBar)
      for i = 1, NUM_AUCTIONS_TO_DISPLAY do
        local button = _G["AuctionsButton"..i]
        StripTextures(button, nil, "BACKGROUND")
        CreateBackdrop(button, nil, true)
        button:GetHighlightTexture():SetHeight(40)

        local item = _G["AuctionsButton"..i.."Item"]
        StripTextures(item)
        SkinButton(item, nil, nil, nil, nil, true)
        item:ClearAllPoints()
        item:SetPoint("LEFT", 2, 0)
      end
      hooksecurefunc("AuctionFrameAuctions_Update", function()
        for i = 1, NUM_AUCTIONS_TO_DISPLAY do
          HandleIcon(_G["AuctionsButton"..i.."Item"], _G["AuctionsButton"..i.."ItemIconTexture"])
        end
      end)

      SkinButton(AuctionsItemButton)
      hooksecurefunc("AuctionSellItemButton_OnEvent", function()
        if event ~= "NEW_AUCTION_UPDATE" then return end
        HandleIcon(AuctionsItemButton, AuctionsItemButton:GetNormalTexture())
      end)

      SkinMoneyInputFrame(StartPrice)
      SkinMoneyInputFrame(BuyoutPrice)

      SkinButton(AuctionsCreateAuctionButton)
      SkinButton(AuctionsCloseButton)
      SkinButton(AuctionsCancelAuctionButton)
      AuctionsCancelAuctionButton:ClearAllPoints()
      AuctionsCancelAuctionButton:SetPoint("RIGHT", AuctionsCloseButton, "LEFT", -2*bpad, 0)
    end

    if not AuctionDressUpFrame and SideDressUpFrame then -- 1.14: the shared side dress up frame
      local side = SideDressUpFrame
      if not side.pfSkinned then
        side.pfSkinned = true
        StripTextures(side, nil, "BACKGROUND")
        CreateBackdrop(side, nil, true, .75)
        CreateBackdropShadow(side)
        local close = _G.SideDressUpModelCloseButton
        if close then
          StripTextures(close)
          SkinCloseButton(close, side, -6, -6)
        end
        if SideDressUpModel then EnableModelControls(SideDressUpModel) end
        local reset = _G.SideDressUpModelResetButton or (SideDressUpModel and SideDressUpModel.ResetButton)
        if reset then SkinButton(reset) end
      end
    elseif AuctionDressUpFrame then -- AuctionDressUpFrame
      StripTextures(AuctionDressUpFrame, nil, "BACKGROUND")
      CreateBackdrop(AuctionDressUpFrame, nil, true, .75)
      CreateBackdropShadow(AuctionDressUpFrame)

      AuctionDressUpFrame:ClearAllPoints()
      AuctionDressUpFrame:SetPoint("LEFT", AuctionFrame.backdrop, "RIGHT", 4, 0)

      StripTextures(AuctionDressUpFrameCloseButton)
      SkinCloseButton(AuctionDressUpFrameCloseButton, AuctionDressUpFrame, -6, -6)

      EnableModelControls(AuctionDressUpModel)
      AuctionDressUpModelRotateLeftButton:Hide()
      AuctionDressUpModelRotateRightButton:Hide()

      SkinButton(AuctionDressUpFrameResetButton)
    end
  end)
end)
