pfUI:RegisterSkin("Help", function ()
  local rawborder, border = GetBorderSize()
  local bpad = rawborder > 1 and border - GetPerfectPixel() or GetPerfectPixel()

  -- 1.14: the help window is a web page in a window (HelpBrowser), not 1.12's pages of buttons.
  -- The window gets pfUI's box (its frame art, inset and buttons: SkinWindowArt); the browser's
  -- grey background tiles go, so the page sits on pfUI's dark background.
  if pfUI_Compat114 then
    WhenExists("HelpFrame", function()
      local f = HelpFrame
      SkinWindowArt(f)
      -- (its ButtonFrameTemplate frame: border, title bar, backgrounds, inset -- reported still
      -- Blizzard's in build 66: hidden one by one, alpha only)
      local function Off(region)
        if type(region) == "table" and region.SetAlpha then region:SetAlpha(0) end
      end
      for _, key in ipairs({ "NineSlice", "Bg", "TitleBg", "TopTileStreaks", "PortraitContainer", "TitleContainer" }) do
        Off(rawget(f, key))
      end
      local inset = rawget(f, "Inset")
      if type(inset) == "table" then
        Off(rawget(inset, "NineSlice")); Off(rawget(inset, "Bg"))
        for _, r in ipairs({ inset:GetRegions() }) do Off(r) end
      end
      for _, r in ipairs({ f:GetRegions() }) do
        if r.GetObjectType and r:GetObjectType() == "Texture" then Off(r) end
      end
      if not rawget(f, "backdrop") then
        CreateBackdrop(f, nil, nil, .75)
        CreateBackdropShadow(f)
      end
      local close = rawget(f, "CloseButton") or _G.HelpFrameCloseButton
      if close then SkinCloseButton(close, f.backdrop or f, -6, -6) end
      local browser = _G.HelpBrowser or rawget(f, "Browser")
      if browser then
        for _, region in ipairs({ browser:GetRegions() }) do
          if region.GetObjectType and region:GetObjectType() == "Texture" then region:SetAlpha(0) end
        end
        -- (a box frame behind it: a browser has no backdrop of its own)
        CreateBackdrop(browser, nil, nil, .8)
      end
      -- (again when it opens: the window art comes back with some of its pages)
      f:HookScript("OnShow", pfScript("OnShow", function() SkinWindowArt(f) end))
    end)
    return
  end

  StripTextures(HelpFrame)
  CreateBackdrop(HelpFrame, nil, nil, .75)
  CreateBackdropShadow(HelpFrame)

  HelpFrame.backdrop:SetPoint("TOPLEFT", 4, -4)
  HelpFrame.backdrop:SetPoint("BOTTOMRIGHT", -44, 12)
  HelpFrame:SetHitRectInsets(4,44,4,12)
  EnableMovable(HelpFrame)

  SkinCloseButton(HelpFrameCloseButton, HelpFrame.backdrop, -6, -6)

  local title = GetNoNameObject(HelpFrame, "FontString", "ARTWORK", HELP_FRAME_TITLE)
  title:ClearAllPoints()
  title:SetPoint("TOP", HelpFrame.backdrop, "TOP", 0, -10)

  -- HelpFrameHome
  StripTextures(HelpFrameHomeIssues)
  SkinButton(HelpFrameHomeIssues)
  HelpFrameHomeIssues:SetScript("OnMouseUp", pfScript("OnMouseUp", nop))
  HelpFrameHomeIssues:SetScript("OnMouseDown", pfScript("OnMouseDown", nop))

  SkinButton(HelpFrameHomeCancel)

  -- HelpFrameGM
  SkinButton(HelpFrameGMCancel)

  SkinButton(HelpFrameGMBack)
  HelpFrameGMBack:ClearAllPoints()
  HelpFrameGMBack:SetPoint("RIGHT", HelpFrameGMCancel, "LEFT", -2*bpad, 0)

  -- HelpFrameOpenTicket
  StripTextures(HelpFrameOpenTicketDivider)

  CreateBackdrop(HelpFrameOpenTicketScrollFrame, nil, nil, .75)
  StripTextures(HelpFrameOpenTicketScrollFrame)
  SkinScrollbar(HelpFrameOpenTicketScrollFrameScrollBar)
  HelpFrameOpenTicketText:SetMaxLetters(5000)

  SkinButton(HelpFrameOpenTicketCancel)

  SkinButton(HelpFrameOpenTicketSubmit)
  HelpFrameOpenTicketSubmit:ClearAllPoints()
  HelpFrameOpenTicketSubmit:SetPoint("RIGHT", HelpFrameOpenTicketCancel, "LEFT", -2*bpad, 0)

  -- HelpFrameGeneral
  StripTextures(HelpFrameGeneralButton)
  SkinButton(HelpFrameGeneralButton)
  HelpFrameGeneralButton:SetScript("OnMouseUp", pfScript("OnMouseUp", nop))
  HelpFrameGeneralButton:SetScript("OnMouseDown", pfScript("OnMouseDown", nop))

  StripTextures(HelpFrameGeneralButton2)
  SkinButton(HelpFrameGeneralButton2)
  HelpFrameGeneralButton2:SetScript("OnMouseUp", pfScript("OnMouseUp", nop))
  HelpFrameGeneralButton2:SetScript("OnMouseDown", pfScript("OnMouseDown", nop))

  SkinButton(HelpFrameGeneralCancel)

  SkinButton(HelpFrameGeneralBack)
  HelpFrameGeneralBack:ClearAllPoints()
  HelpFrameGeneralBack:SetPoint("RIGHT", HelpFrameGeneralCancel, "LEFT", -2*bpad, 0)

  -- HelpFrameHarassment
  StripTextures(HelpFrameHarassmentDivider)
  StripTextures(HelpFrameHarassmentDivider2)

  StripTextures(HelpFrameVerbalHarassmentButton)
  SkinButton(HelpFrameVerbalHarassmentButton)
  HelpFrameVerbalHarassmentButton:SetScript("OnMouseUp", pfScript("OnMouseUp", nop))
  HelpFrameVerbalHarassmentButton:SetScript("OnMouseDown", pfScript("OnMouseDown", nop))

  StripTextures(HelpFramePhysicalHarassmentButton)
  SkinButton(HelpFramePhysicalHarassmentButton)
  HelpFramePhysicalHarassmentButton:SetScript("OnMouseUp", pfScript("OnMouseUp", nop))
  HelpFramePhysicalHarassmentButton:SetScript("OnMouseDown", pfScript("OnMouseDown", nop))

  SkinButton(HelpFrameHarassmentCancel)

  SkinButton(HelpFrameHarassmentBack)
  HelpFrameHarassmentBack:ClearAllPoints()
  HelpFrameHarassmentBack:SetPoint("RIGHT", HelpFrameHarassmentCancel, "LEFT", -2*bpad, 0)

  -- TicketStatusFrame
  CreateBackdrop(TicketStatusFrame, nil, true, .75)
  TicketStatusFrame:ClearAllPoints()
  TicketStatusFrame:SetPoint("TOP", 0, -5)
  UpdateMovable(TicketStatusFrame)
  function TicketStatusFrame_OnEvent()
    if ( event == "PLAYER_ENTERING_WORLD" ) then
      GetGMTicket()
    else
      if ( arg1 ~= 0 ) then
        this:Show()
        refreshTime = GMTICKET_CHECK_INTERVAL
      else
        this:Hide()
      end
    end
  end
end)
