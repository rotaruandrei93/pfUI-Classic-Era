-- 1.14 only: the Communities window (Blizzard_Communities, opened from the chat channel list).
-- The window, its insets, buttons, drop downs, scroll bars, chat box and the rows of the
-- community and member lists get pfUI's look.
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

    -- list rows: Blizzard makes them when a list is first shown (and more on resize) and sets
    -- their textures again on every update, so the art is hidden by alpha (which Blizzard never
    -- touches) and pfUI's own textures are laid on top; the selection follows Blizzard's one.
    local styled = setmetatable({}, { __mode = "k" })
    local r, g, b = GetStringColor(pfUI_config.appearance.border.color)
    local function SkinRow(row, isClub)
      if styled[row] then return end
      styled[row] = true
      local bg = row:CreateTexture(nil, "BACKGROUND")
      bg:SetPoint("TOPLEFT", 2, -2)
      bg:SetPoint("BOTTOMRIGHT", -2, 2)
      bg:SetColorTexture(0, 0, 0, isClub and .5 or 0)
      local hl = row.GetHighlightTexture and row:GetHighlightTexture()
      if hl then
        hl:SetColorTexture(1, 1, 1, .1)
        hl:ClearAllPoints()
        hl:SetPoint("TOPLEFT", bg, "TOPLEFT")
        hl:SetPoint("BOTTOMRIGHT", bg, "BOTTOMRIGHT")
      end
      if row.Background then row.Background:SetAlpha(0) end
      if row.Selection then
        row.Selection:SetAlpha(0)
        local sel = row:CreateTexture(nil, "BORDER")
        sel:SetAllPoints(bg)
        sel:SetColorTexture(r, g, b, .3)
        sel:SetShown(row.Selection:IsShown())
        hooksecurefunc(row.Selection, "Show", function() sel:Show() end)
        hooksecurefunc(row.Selection, "Hide", function() sel:Hide() end)
        hooksecurefunc(row.Selection, "SetShown", function(_, shown) sel:SetShown(shown) end)
      end
    end
    local function SkinRows(list, isClub)
      local scroll = list and list.ListScrollFrame
      if not scroll or not scroll.buttons then return end
      for _, row in ipairs(scroll.buttons) do SkinRow(row, isClub) end
    end
    if frame.CommunitiesList and frame.CommunitiesList.Update then
      hooksecurefunc(frame.CommunitiesList, "Update", function(list) SkinRows(list, true) end)
      SkinRows(frame.CommunitiesList, true)
    end
    if frame.MemberList and frame.MemberList.Update then
      hooksecurefunc(frame.MemberList, "Update", function(list) SkinRows(list) end)
      SkinRows(frame.MemberList)
    end

    EnableMovable(frame)
  end)
end)
