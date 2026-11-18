-- Friends / Who / Guild / Raid window, written defensively for the 1.14 frame layout:
-- every piece is looked up by name and skipped when this client does not have it
pfUI:RegisterSkin("Friends", function ()
  -- (calls go straight through: errors are reported, not swallowed)
  local function try(f, ...) return f(...) end
  local function exists(name) return _G[name] end

  local frame = _G.FriendsFrame
  if not frame then return end

  -- Blizzard shows its frame art again whenever the page changes (ButtonFrameTemplate), so
  -- the art is made transparent instead of hidden
  local function Kill(f)
    if not f or not f.GetRegions then return end
    for _, region in ipairs({ f:GetRegions() }) do
      if region.GetObjectType and region:GetObjectType() == "Texture" then
        region:SetAlpha(0)
      end
    end
  end

  -- the main window
  try(StripTextures, frame, true)
  try(Kill, frame)
  for _, name in ipairs({ "FriendsFrameInset", "WhoFrameListInset", "WhoFrameEditBoxInset" }) do
    try(Kill, _G[name])
  end
  if _G.WhoFrameListInset then try(CreateBackdrop, _G.WhoFrameListInset, nil, true, .5) end
  if _G.FriendsFrameBattlenetFrame then try(Kill, _G.FriendsFrameBattlenetFrame) end

  -- column headers of the who and guild lists
  for _, prefix in ipairs({ "WhoFrameColumnHeader", "GuildFrameColumnHeader", "GuildFrameGuildStatusColumnHeader" }) do
    for i = 1, 4 do
      local header = _G[prefix .. i]
      if header then
        for _, part in ipairs({ "Left", "Middle", "Right" }) do
          local tex = _G[prefix .. i .. part]
          if tex then tex:SetAlpha(0) end
        end
        try(CreateBackdrop, header, nil, true, .5)
      end
    end
  end
  if _G.WhoFrameEditBoxInset then try(CreateBackdrop, _G.WhoFrameEditBoxInset, nil, true, .5) end
  -- the result count sits on the list's bottom edge on 1.14: lift it above the list frame
  if _G.WhoFrameTotals and _G.WhoFrameListInset then
    try(function()
      local parent = WhoFrameTotals:GetParent()
      if WhoFrameTotals.SetDrawLayer then WhoFrameTotals:SetDrawLayer("OVERLAY") end
    end)
  end
  for _, key in ipairs({ "NineSlice", "Bg", "TopTileStreaks", "PortraitContainer", "Inset", "TitleContainer" }) do
    local child = frame[key]
    if type(child) == "table" and child.SetAlpha then try(child.SetAlpha, child, 0) end
  end
  if _G.FriendsFramePortrait then try(_G.FriendsFramePortrait.SetAlpha, _G.FriendsFramePortrait, 0) end
  try(CreateBackdrop, frame, nil, nil, .75)
  try(CreateBackdropShadow, frame)
  if frame.backdrop then
    frame.backdrop:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    frame.backdrop:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
  end
  try(EnableMovable, "FriendsFrame")

  -- close button
  if exists("FriendsFrameCloseButton") then try(SkinCloseButton, _G.FriendsFrameCloseButton, frame.backdrop or frame, -6, -6) end

  -- the pages and their scroll frames lose their Blizzard art
  for _, name in ipairs({ "FriendsListFrame", "IgnoreListFrame", "WhoFrame", "GuildFrame", "RaidFrame",
    "FriendsFrameFriendsScrollFrame", "FriendsFrameIgnoreScrollFrame", "WhoListScrollFrame", "GuildListScrollFrame",
    "WhoFrameEditBoxFrame", "FriendsTabHeader", "GuildPlayerStatusFrame", "GuildStatusFrame" }) do
    local f = exists(name)
    if f then
      try(StripTextures, f, true)
      for _, key in ipairs({ "NineSlice", "Bg", "Inset", "Background" }) do
        local child = f[key]
        if type(child) == "table" and child.SetAlpha then try(child.SetAlpha, child, 0) end
      end
    end
  end

  -- tabs at the bottom and the Friends / Ignore tabs at the top
  for i = 1, 6 do
    if exists("FriendsFrameTab" .. i) then try(SkinTab, _G["FriendsFrameTab" .. i], true) end
  end
  for i = 1, 3 do
    if exists("FriendsTabHeaderTab" .. i) then try(SkinTab, _G["FriendsTabHeaderTab" .. i], true) end
  end

  -- Lay the tabs out by hand: Blizzard overlaps its tabs and sizes them itself, and a disabled
  -- tab (Guild without a guild) reports a clipped text width.
  local rawborder, border = GetBorderSize()
  local gap = border * 2 + 1
  local function TabWidth(tab)
    local fs = tab.GetFontString and tab:GetFontString()
    local width = tab.GetTextWidth and tab:GetTextWidth() or 0
    if fs then
      fs:SetWidth(0)
      width = math.max(width, fs:GetStringWidth() or 0)
    end
    return math.max(50, width + 20)
  end
  local function LayoutTabs()
    -- the bottom row: all tabs as wide as the widest, so they line up as one row
    local width = 0
    for i = 1, 6 do
      local tab = _G["FriendsFrameTab" .. i]
      if tab and tab:IsShown() then width = math.max(width, TabWidth(tab)) end
    end
    local last
    for i = 1, 6 do
      local tab = _G["FriendsFrameTab" .. i]
      if tab and tab:IsShown() then
        tab:SetWidth(width)
        tab:ClearAllPoints()
        if last then
          tab:SetPoint("LEFT", last, "RIGHT", gap, 0)
        else
          tab:SetPoint("TOPLEFT", frame.backdrop or frame, "BOTTOMLEFT", 0, -gap)
        end
        last = tab
      end
    end
    last = nil
    for i = 1, 3 do
      local tab = _G["FriendsTabHeaderTab" .. i]
      if tab and tab:IsShown() then
        tab:SetWidth(TabWidth(tab))
        if last then
          tab:ClearAllPoints()
          tab:SetPoint("LEFT", last, "RIGHT", gap, 0)
        end
        last = tab
      end
    end
    -- the status drop down sits left-aligned right above the Friends / Ignore tabs
    local status, first = _G.FriendsFrameStatusDropDown, _G.FriendsTabHeaderTab1
    if status and first then
      status:ClearAllPoints()
      status:SetPoint("BOTTOMLEFT", first, "TOPLEFT", -16, 0)
    end
  end
  try(LayoutTabs)
  frame:HookScript("OnShow", pfScript("OnShow", function() try(LayoutTabs) end))
  if _G.FriendsFrame_Update then hooksecurefunc("FriendsFrame_Update", function() try(LayoutTabs) end) end
  if _G.PanelTemplates_TabResize then
    hooksecurefunc("PanelTemplates_TabResize", function(tab)
      local name = tab and tab.GetName and tab:GetName()
      if name and (name:find("^FriendsFrameTab%d") or name:find("^FriendsTabHeaderTab%d")) then
        LayoutTabs()
      end
    end)
  end

  -- Available / Away / Busy: Blizzard's menu sets the Battle.net status only, which does nothing
  -- without a Battle.net connection (private servers). There the choice sets the in-game AFK / DND
  -- flag instead, as /afk and /dnd do, and the menu's icon shows that flag. (Hooks: Blizzard's
  -- functions stay as they are.)
  if pfUI_Compat114 and _G.FriendsFrame_SetOnlineStatus and _G.FriendsFrameStatusDropDown_Update then
    local function NoBattleNet() return not (BNConnected and BNConnected()) end
    -- /afk and /dnd toggle, so the choice is applied once per click (a click can reach this more
    -- than once in the same frame) and only when it differs from the current flag. It is applied
    -- right away: the client takes /afk and /dnd from addon code only inside the player's click
    -- (applied on the next frame, as build 40 did, nothing happened)
    local lastApply
    hooksecurefunc("FriendsFrame_SetOnlineStatus", function(button)
      if not NoBattleNet() or not button or not button.value then return end
      local now = GetTime()
      if lastApply == now then return end
      lastApply = now
      local want, afk, dnd = button.value, UnitIsAFK("player"), UnitIsDND("player")
      if want == FRIENDS_TEXTURE_ONLINE then
        if afk then SendChatMessage("", "AFK") end
        if dnd then SendChatMessage("", "DND") end
      elseif want == FRIENDS_TEXTURE_AFK then
        if not afk then SendChatMessage("", "AFK") end
      elseif want == FRIENDS_TEXTURE_DND then
        if not dnd then SendChatMessage("", "DND") end
      end
    end)
    local function ShowFlag()
      if not NoBattleNet() or not _G.FriendsFrameStatusDropDownStatus then return end
      local tex = UnitIsAFK("player") and FRIENDS_TEXTURE_AFK or UnitIsDND("player") and FRIENDS_TEXTURE_DND or FRIENDS_TEXTURE_ONLINE
      FriendsFrameStatusDropDownStatus:SetTexture(tex)
    end
    hooksecurefunc("FriendsFrameStatusDropDown_Update", ShowFlag)
    local watch = CreateFrame("Frame")
    watch:RegisterEvent("PLAYER_FLAGS_CHANGED")
    watch:SetScript("OnEvent", pfScript("OnEvent", function() if arg1 == "player" then ShowFlag() end end))
  end

  -- raid page: the "all assist" check box
  if _G.RaidFrameAllAssistCheckButton then try(SkinCheckbox, _G.RaidFrameAllAssistCheckButton) end

  -- buttons
  for _, name in ipairs({ "FriendsFrameAddFriendButton", "FriendsFrameSendMessageButton", "FriendsFrameRemoveFriendButton",
    "FriendsFrameIgnorePlayerButton", "FriendsFrameUnsquelchButton", "FriendsFrameWhoButton",
    "WhoFrameWhoButton", "WhoFrameAddFriendButton", "WhoFrameGroupInviteButton",
    "GuildFrameControlButton", "GuildFrameAddMemberButton", "GuildFrameGuildInformationButton",
    "RaidFrameRaidInfoButton", "RaidFrameReadyCheckButton", "RaidFrameConvertToRaidButton",
    "FriendsFrameBattlenetFrame", "FriendsFrameStatusDropDownButton" }) do
    local b = exists(name)
    if b and b.SetNormalTexture then try(SkinButton, b) end
  end

  -- scroll bars
  for _, name in ipairs({ "FriendsFrameFriendsScrollFrameScrollBar", "FriendsFrameIgnoreScrollFrameScrollBar",
    "WhoListScrollFrameScrollBar", "GuildListScrollFrameScrollBar" }) do
    local bar = exists(name)
    if bar and bar.GetThumbTexture then try(SkinScrollbar, bar) end
  end

  -- dropdowns (status, who filter, guild sort)
  for _, name in ipairs({ "FriendsFrameStatusDropDown", "WhoFrameDropDown", "GuildFrameSortDropDown" }) do
    local d = exists(name)
    if d then try(SkinDropDown, d) end
  end
end)
