-- 1.14 only: the Communities window (Blizzard_Communities, opened from the chat channel list).
-- The window, its insets, buttons, drop downs, scroll bars and chat box get pfUI's look; the
-- pooled rows of the community and member lists keep Blizzard's art.
pfUI:RegisterSkin("Communities", function ()
  HookAddon("Blizzard_Communities", function()
    local frame = _G.CommunitiesFrame
    if not frame then return end
    SkinButtonFrame(frame)

    for _, key in ipairs({ "MemberList", "Chat", "CommunitiesList" }) do
      local part = frame[key]
      if part then
        if part.InsetFrame then StripTextures(part.InsetFrame) end
        StripTextures(part, nil, "BACKGROUND")
        CreateBackdrop(part, nil, true, .5)
      end
    end

    for _, key in ipairs({ "InviteButton", "AddToChatButton", "CommunitiesSettingsButton" }) do
      if frame[key] and frame[key].GetFontString then SkinButton(frame[key]) end
    end
    if frame.CommunitiesControlFrame and frame.CommunitiesControlFrame.CommunitiesSettingsButton then
      SkinButton(frame.CommunitiesControlFrame.CommunitiesSettingsButton)
    end

    for _, key in ipairs({ "StreamDropDownMenu", "CommunitiesListDropDownMenu" }) do
      if frame[key] then SkinDropDown(frame[key]) end
    end

    local edit = frame.ChatEditBox
    if edit then
      for _, region in ipairs({ edit:GetRegions() }) do
        if region.GetObjectType and region:GetObjectType() == "Texture" then KillTexture(region) end
      end
      CreateBackdrop(edit, nil, true)
    end

    -- scroll bars, buttons and drop downs inside the lists, also the ones made later
    SkinControls(frame)
    frame:HookScript("OnShow", pfScript("OnShow", function() SkinControls(frame) end))

    EnableMovable(frame)
  end)
end)
