pfUI:RegisterSkin("Macro", function ()
  local rawborder, border = GetBorderSize()
  local bpad = rawborder > 1 and border - GetPerfectPixel() or GetPerfectPixel()

  HookAddon("Blizzard_MacroUI", function()
    -- 1.14 macro window: a scrolling button grid inside a ButtonFrameTemplate, with Save / Cancel.
    -- Blizzard's layout is kept; only the look changes.
    if MacroButtonContainer then
      -- (calls go straight through: errors are reported, not swallowed)
      local function try(func, ...) return func(...) end
      local function Kill(f)
        if not f or not f.GetRegions then return end
        for _, region in ipairs({ f:GetRegions() }) do
          if region.GetObjectType and region:GetObjectType() == "Texture" then region:SetAlpha(0) end
        end
      end

      -- the window (ButtonFrameTemplate: art, inset, close button)
      SkinButtonFrame(MacroFrame)
      EnableMovable(MacroFrame)

      for i = 1, 2 do
        local tab = _G["MacroFrameTab" .. i]
        if tab then try(SkinTab, tab) end
      end
      if MacroFrameTab1 and MacroFrameTab2 then
        MacroFrameTab2:ClearAllPoints()
        MacroFrameTab2:SetPoint("LEFT", MacroFrameTab1, "RIGHT", border*2 + 1, 0)
      end

      local count = math.max(MAX_ACCOUNT_MACROS or 120, MAX_CHARACTER_MACROS or 18)
      for i = 1, count do
        local button = _G["MacroButton" .. i]
        if button then
          try(StripTextures, button)
          try(SkinButton, button, nil, nil, nil, _G["MacroButton" .. i .. "Icon"])
        end
      end
      if MacroFrameSelectedMacroButton then
        try(StripTextures, MacroFrameSelectedMacroButton)
        try(SkinButton, MacroFrameSelectedMacroButton, nil, nil, nil, MacroFrameSelectedMacroButtonIcon, true)
      end
      if MacroFrameSelectedMacroBackground then MacroFrameSelectedMacroBackground:SetAlpha(0) end
      if MacroHorizontalBarLeft then MacroHorizontalBarLeft:SetAlpha(0) end

      for _, name in ipairs({ "MacroEditButton", "MacroDeleteButton", "MacroExitButton", "MacroNewButton",
        "MacroSaveButton", "MacroCancelButton" }) do
        if _G[name] then try(SkinButton, _G[name]) end
      end

      if MacroFrameTextBackground then
        Kill(MacroFrameTextBackground)
        if MacroFrameTextBackground.NineSlice then MacroFrameTextBackground.NineSlice:SetAlpha(0) end
        if MacroFrameTextBackground.SetBackdrop then try(MacroFrameTextBackground.SetBackdrop, MacroFrameTextBackground, nil) end
        try(CreateBackdrop, MacroFrameTextBackground, nil, nil, .5)
      end
      for _, name in ipairs({ "MacroFrameScrollFrame", "MacroButtonScrollFrame" }) do
        local scroll = _G[name]
        if scroll then
          try(StripTextures, scroll)
          Kill(scroll)
          if _G[name .. "ScrollBar"] then try(SkinScrollbar, _G[name .. "ScrollBar"]) end
        end
      end

      -- layout (Blizzard's art spaced these parts; without it they overlap):
      -- the slot grid shows whole rows only (rows of 36 px with 10 px between them: three rows);
      -- the macro text box moves down a little so "Enter Macro Commands:" sits above it, and the
      -- character count sits below it, clear of the box and of the buttons at the bottom
      -- (plus Blizzard's 6 px margin above the first row and as much below the last: the 18
      -- character macros then fit without a scroll range, where 2 px short of them made one)
      if MacroButtonScrollFrame then MacroButtonScrollFrame:SetHeight(6 + 3 * 36 + 2 * 10 + 6) end

      if MacroFrameTextBackground then
        MacroFrameTextBackground:ClearAllPoints()
        MacroFrameTextBackground:SetPoint("TOPLEFT", MacroFrame, "TOPLEFT", 6, -301)
        MacroFrameTextBackground:SetSize(322, 78)
        if MacroFrameEnterMacroText then
          MacroFrameEnterMacroText:ClearAllPoints()
          MacroFrameEnterMacroText:SetPoint("BOTTOMLEFT", MacroFrameTextBackground, "TOPLEFT", 4, 3)
        end
        if MacroFrameCharLimitText then
          MacroFrameCharLimitText:ClearAllPoints()
          MacroFrameCharLimitText:SetPoint("TOP", MacroFrameTextBackground, "BOTTOM", 0, -4)
        end
        if MacroFrameScrollFrame then
          MacroFrameScrollFrame:ClearAllPoints()
          MacroFrameScrollFrame:SetPoint("TOPLEFT", MacroFrameTextBackground, "TOPLEFT", 8, -6)
          MacroFrameScrollFrame:SetSize(286, 66)
        end
      end

      -- the icon popup
      if MacroPopupFrame then
        Kill(MacroPopupFrame)
        if MacroPopupFrame.BG then Kill(MacroPopupFrame.BG); MacroPopupFrame.BG:SetAlpha(0) end
        if MacroPopupFrame.BorderBox then
          Kill(MacroPopupFrame.BorderBox)
          for _, key in ipairs({ "OkayButton", "CancelButton" }) do
            if MacroPopupFrame.BorderBox[key] then try(SkinButton, MacroPopupFrame.BorderBox[key]) end
          end
        end
        try(CreateBackdrop, MacroPopupFrame, nil, nil, .85)
        if MacroPopupScrollFrame then
          try(StripTextures, MacroPopupScrollFrame)
          if MacroPopupScrollFrameScrollBar then try(SkinScrollbar, MacroPopupScrollFrameScrollBar) end
        end
        if MacroPopupEditBox then
          for _, part in ipairs({ "MacroPopupNameLeft", "MacroPopupNameMiddle", "MacroPopupNameRight" }) do
            if _G[part] then _G[part]:SetAlpha(0) end
          end
          try(CreateBackdrop, MacroPopupEditBox, nil, true)
        end

        -- the icon grid (BuildIconArray makes MacroPopupButton1..n; checked again on every show)
        local skinnedIcons = {}
        local function SkinIcons()
          local i = 1
          while _G["MacroPopupButton" .. i] do
            local button = _G["MacroPopupButton" .. i]
            if not skinnedIcons[button] then
              skinnedIcons[button] = true
              StripTextures(button)
              SkinButton(button, nil, nil, nil, _G["MacroPopupButton" .. i .. "Icon"], true)
            end
            i = i + 1
          end
        end
        SkinIcons()
        MacroPopupFrame:HookScript("OnShow", pfScript("OnShow", SkinIcons))
      end
      return
    end

    StripTextures(MacroFrame)
    CreateBackdrop(MacroFrame, nil, nil, .75)
    CreateBackdropShadow(MacroFrame)

    MacroFrame.backdrop:SetPoint("TOPLEFT", 10, -10)
    MacroFrame.backdrop:SetPoint("BOTTOMRIGHT", -32, 52)
    MacroFrame:SetHitRectInsets(10,32,10,72)
    EnableMovable(MacroFrame)

    SkinCloseButton(MacroFrameCloseButton, MacroFrame.backdrop, -6, -6)

    local MacroFrameHeaderText = GetNoNameObject(MacroFrame, "FontString", "BORDER", CREATE_MACROS)
    MacroFrameHeaderText:ClearAllPoints()
    MacroFrameHeaderText:SetPoint("TOP", MacroFrame.backdrop, "TOP", 0, -10)

    SkinTab(MacroFrameTab1)
    SkinTab(MacroFrameTab2)
    MacroFrameTab2:ClearAllPoints()
    MacroFrameTab2:SetPoint("LEFT", MacroFrameTab1, "RIGHT", border*2 + 1, 0)

    for i=1, MAX_MACROS do
      local button = _G["MacroButton"..i]
      local icon = _G["MacroButton"..i..'Icon']
      StripTextures(button)
      SkinButton(button, nil, nil, nil, icon)
    end
    StripTextures(MacroFrameSelectedMacroButton)
    SkinButton(MacroFrameSelectedMacroButton, nil, nil, nil, MacroFrameSelectedMacroButtonIcon, true)
    MacroFrameSelectedMacroName:ClearAllPoints()
    MacroFrameSelectedMacroName:SetPoint("TOPLEFT", MacroFrameSelectedMacroButton, "TOPRIGHT", 6, 3)

    SkinButton(MacroEditButton)
    SkinButton(MacroDeleteButton)
    SkinButton(MacroExitButton)
    SkinButton(MacroNewButton)
    MacroDeleteButton:ClearAllPoints()
    MacroDeleteButton:SetPoint("BOTTOMLEFT", MacroFrame, "BOTTOMLEFT", 17, 57)
    MacroExitButton:ClearAllPoints()
    MacroExitButton:SetPoint("BOTTOMRIGHT", MacroFrame, "BOTTOMRIGHT", -32, 57)
    MacroNewButton:ClearAllPoints()
    MacroNewButton:SetPoint("RIGHT", MacroExitButton, "LEFT", -2*bpad, 0)

    MacroEditButton:SetSize(150, 22)
    MacroEditButton:ClearAllPoints()
    MacroEditButton:SetPoint("BOTTOMLEFT", MacroFrameSelectedMacroButton, "BOTTOMRIGHT", 6, -2)

    MacroFrameEnterMacroText:ClearAllPoints()
    MacroFrameEnterMacroText:SetPoint("BOTTOMLEFT", MacroFrameTextBackground, "TOPLEFT", 8, 2)

    CreateBackdrop(MacroFrameTextBackground, nil, true)
    MacroFrameTextBackground:ClearAllPoints()
    MacroFrameTextBackground:SetPoint("TOPLEFT", MacroFrame, "TOPLEFT", 18, -300)
    StripTextures(MacroFrameScrollFrame)
    SkinScrollbar(MacroFrameScrollFrameScrollBar)
    MacroFrameScrollFrame:ClearAllPoints()
    MacroFrameScrollFrame:SetPoint("TOPLEFT", MacroFrameSelectedMacroBackground, "BOTTOMLEFT", 11, -13)

    -- The macroicons module replaces MacroPopupFrame with its own picker.
    -- Only skin the stock popup when that module is disabled.
    if pfUI_config["disabled"] and pfUI_config["disabled"]["macroicons"] == "1" then
      StripTextures(MacroPopupFrame)
      CreateBackdrop(MacroPopupFrame, nil, nil, .75)
      MacroPopupFrame:SetFrameStrata("DIALOG")
      MacroPopupFrame:ClearAllPoints()
      MacroPopupFrame:SetPoint("TOPLEFT", MacroFrame.backdrop, "TOPRIGHT", 2*border, 0)

      StripTextures(MacroPopupScrollFrame)
      SkinScrollbar(MacroPopupScrollFrameScrollBar)

      MacroPopupEditBox:DisableDrawLayer("BACKGROUND")
      CreateBackdrop(MacroPopupEditBox, nil, true)
      -- (1.14: Blizzard's own handler, MacroPopupFrame_CancelEdit, already closes the picker on
      -- Escape; replacing a Blizzard handler would taint it)
      if not pfUI_Compat114 then
        MacroPopupEditBox:SetScript("OnEscapePressed", pfScript("OnEscapePressed", function()
          MacroPopupFrame:Hide()
          MacroFrame_Update()
        end))
      end

      for i=1, NUM_MACRO_ICONS_SHOWN do
        local button = _G["MacroPopupButton"..i]
        local icon = _G["MacroPopupButton"..i..'Icon']
        StripTextures(button)
        SkinButton(button, nil, nil, nil, icon)
      end
      -- 1.12: named buttons; 1.14: the OK / Cancel keys of the popup's SelectionFrameTemplate box
      local box = MacroPopupFrame.BorderBox
      local cancel = _G.MacroPopupCancelButton or (box and box.CancelButton)
      local okay = _G.MacroPopupOkayButton or (box and box.OkayButton)
      if box then StripTextures(box) end
      if cancel and okay then
        SkinButton(cancel)
        SkinButton(okay)
        okay:ClearAllPoints()
        okay:SetPoint("RIGHT", cancel, "LEFT", -2*bpad, 0)
      end
    end
  end)
end)
