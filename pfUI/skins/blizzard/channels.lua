-- Chat Channels window (Blizzard_Channels). It only exists on 1.14, so this skin has no 1.12
-- counterpart. Blizzard's layout is kept; the frame art is replaced by pfUI's backdrop.
pfUI:RegisterSkin("Chat Channels", function ()
  -- the round buttons beside the chat (channels, voice mute / deafen)
  for _, name in ipairs({ "ChatFrameChannelButton", "ChatFrameToggleVoiceDeafenButton", "ChatFrameToggleVoiceMuteButton" }) do
    local button = _G[name]
    if button and not button.pfSkinned then
      button.pfSkinned = true
      pcall(function()
        local icon = button.Icon
        for _, region in ipairs({ button:GetRegions() }) do
          if region ~= icon and region ~= button.Flash and region.GetObjectType and region:GetObjectType() == "Texture" then
            region:SetAlpha(0)
          end
        end
        for _, getter in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }) do
          local tex = button[getter] and button[getter](button)
          if tex and tex ~= icon then tex:SetAlpha(0) end
        end
        CreateBackdrop(button, nil, nil, .75)
        if button.backdrop then SetAllPointsOffset(button.backdrop, button, 3) end
        if icon then
          icon:SetAlpha(1)
          icon:SetDrawLayer("OVERLAY")
        end
      end)
    end
  end

  HookAddon("Blizzard_Channels", function()
    local frame = _G.ChannelFrame
    if not frame then return end

    local function try(func, ...) pcall(func, ...) end
    local function Kill(f)
      if type(f) ~= "table" or not f.GetRegions then return end
      for _, region in ipairs({ f:GetRegions() }) do
        if region.GetObjectType and region:GetObjectType() == "Texture" then region:SetAlpha(0) end
      end
    end

    -- window
    Kill(frame)
    for _, key in ipairs({ "NineSlice", "Bg", "TopTileStreaks", "Icon", "portrait", "PortraitContainer" }) do
      local child = frame[key]
      if type(child) == "table" and child.SetAlpha then child:SetAlpha(0) end
    end
    try(CreateBackdrop, frame, nil, nil, .75)
    try(CreateBackdropShadow, frame)
    if frame.backdrop then
      frame.backdrop:SetPoint("TOPLEFT", 0, 0)
      frame.backdrop:SetPoint("BOTTOMRIGHT", 0, 0)
    end
    try(EnableMovable, frame)

    local close = _G.ChannelFrameCloseButton or frame.CloseButton
    if close then try(SkinCloseButton, close, frame.backdrop or frame, -6, -6) end

    -- ButtonFrameTemplate's own inset (the strip between the Add and Settings buttons)
    if _G.ChannelFrameInset then
      Kill(_G.ChannelFrameInset)
      if _G.ChannelFrameInset.NineSlice then _G.ChannelFrameInset.NineSlice:SetAlpha(0) end
    end

    -- channel rows and their headers are pooled buttons: restyle them whenever the list is rebuilt
    local function SkinRows()
      local list = frame.ChannelList
      local child = list and list.Child
      if not child then return end
      for _, row in ipairs({ child:GetChildren() }) do
        if not row.pfSkinned and row.GetNormalTexture then
          row.pfSkinned = true
          local normal = row.NormalTexture or row:GetNormalTexture()
          if normal then normal:SetAlpha(0) end
          if row.Collapsed ~= nil or row.SetCollapsed then
            -- category header
            try(CreateBackdrop, row, nil, true, .6)
          end
        end
      end
    end
    try(SkinRows)
    if frame.ChannelList and frame.ChannelList.Update then
      hooksecurefunc(frame.ChannelList, "Update", function() try(SkinRows) end)
    end
    frame:HookScript("OnShow", pfScript("OnShow", function() try(SkinRows) end))

    -- the two panes
    for _, key in ipairs({ "LeftInset", "RightInset" }) do
      local inset = frame[key]
      if inset then
        Kill(inset)
        if inset.NineSlice then inset.NineSlice:SetAlpha(0) end
        if inset.Bg then inset.Bg:SetAlpha(0) end
        try(CreateBackdrop, inset, nil, true, .5)
      end
    end

    -- buttons
    for _, key in ipairs({ "NewButton", "SettingsButton" }) do
      if frame[key] then try(SkinButton, frame[key]) end
    end

    -- scroll bars: the art goes, the thumb becomes a flat bar
    local function FlatScrollBar(bar)
      if type(bar) ~= "table" or bar.pfFlat then return end
      bar.pfFlat = true
      Kill(bar)
      for _, key in ipairs({ "ScrollUpButton", "ScrollDownButton", "UpButton", "DownButton" }) do
        local button = bar[key]
        if button then
          try(SkinArrowButton, button, (key == "ScrollUpButton" or key == "UpButton") and "up" or "down")
        end
      end
      local thumb = (bar.GetThumbTexture and bar:GetThumbTexture()) or bar.ThumbTexture or bar.thumbTexture
      if thumb and thumb.SetColorTexture then
        thumb:SetAlpha(1)
        thumb:SetColorTexture(.8, .8, .8, .8)
        thumb:SetWidth(8)
      end
    end
    if frame.ChannelList then try(FlatScrollBar, frame.ChannelList.ScrollBar) end
    if frame.ChannelRoster and frame.ChannelRoster.ScrollFrame then
      local sf = frame.ChannelRoster.ScrollFrame
      try(FlatScrollBar, sf.scrollBar or sf.ScrollBar)
    end

    -- the "create channel" popup
    local popup = _G.CreateChannelPopup
    if popup then
      Kill(popup)
      for _, key in ipairs({ "NineSlice", "Bg", "BG", "Border" }) do
        local child = popup[key]
        if type(child) == "table" and child.SetAlpha then child:SetAlpha(0) end
      end
      try(CreateBackdrop, popup, nil, nil, .85)
      for _, key in ipairs({ "OKButton", "CancelButton" }) do
        if popup[key] then try(SkinButton, popup[key]) end
      end
      if popup.CloseButton then try(SkinCloseButton, popup.CloseButton, popup.backdrop or popup, -6, -6) end
      for _, key in ipairs({ "Name", "Password" }) do
        local box = popup[key]
        if box then
          for _, part in ipairs({ "Left", "Middle", "Right" }) do
            if box[part] then box[part]:SetAlpha(0) end
          end
          try(CreateBackdrop, box, nil, true)
        end
      end
    end
  end)
end)
