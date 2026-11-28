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
          -- (the tab's box, which reaches a border past the tab, on the window box's left edge:
          -- in line with the window and the buttons inside it)
          tab:SetPoint("TOPLEFT", frame.backdrop or frame, "BOTTOMLEFT", 0, -gap)
          local tbox = rawget(tab, "backdrop")
          local tl, bl = tab:GetLeft(), tbox and tbox:GetLeft()
          if tl and bl and tl ~= bl then
            tab:ClearAllPoints()
            tab:SetPoint("TOPLEFT", frame.backdrop or frame, "BOTTOMLEFT", tl - bl, -gap)
          end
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

  -- Available / Away / Busy: Blizzard's menu sets the Battle.net status only, which does nothing on
  -- a private server. Setting the AFK / DND flag from it instead (builds 39-50) did not work reliably
  -- in the game, so on 1.14 the menu is hidden (parked under a hidden parent; nothing on it is
  -- replaced). /afk and /dnd still work. (Build 51 kept it with a Battle.net connection: the 1.14
  -- client reports one on these servers too, and the menu stayed.)
  if pfUI_Compat114 and _G.FriendsFrameStatusDropDown then
    HideBlizzard(FriendsFrameStatusDropDown, true)
  end

  -- 1.14: the friends page has Add Friend and Send Message only (removing and inviting moved to the
  -- right-click menu); 1.12 had Remove Friend and Group Invite under them. pfUI's own two buttons in a
  -- second row act on the selected friend (the game's selection); the list gives them the room.
  if pfUI_Compat114 and _G.FriendsFrameAddFriendButton and _G.FriendsFrameSendMessageButton and _G.FriendsListFrame
    and C_FriendList and C_FriendList.RemoveFriendByIndex and C_FriendList.GetSelectedFriend then
    local function Selected()
      if FriendsFrame.selectedFriendType and FRIENDS_BUTTON_TYPE_WOW and FriendsFrame.selectedFriendType ~= FRIENDS_BUTTON_TYPE_WOW then return end
      local i = C_FriendList.GetSelectedFriend()
      local info = i and i > 0 and C_FriendList.GetFriendInfoByIndex(i)
      if info and info.name then return i, info end
    end
    local function Row2(name, label, point, x, fn)
      local b = CreateFrame("Button", name, FriendsListFrame)
      b:SetSize(FriendsFrameAddFriendButton:GetWidth(), FriendsFrameAddFriendButton:GetHeight())
      b:SetPoint(point, frame.backdrop or FriendsFrame, point, x, 4)
      SkinButton(b)
      b:SetText(label)
      b:SetScript("OnClick", pfScript("OnClick", fn))
      return b
    end
    local remove = Row2("pfFriendsRemoveButton", REMOVE_FRIEND or "Remove Friend", "BOTTOMLEFT", 0, function()
      local i = Selected()
      if i then C_FriendList.RemoveFriendByIndex(i) end
    end)
    local invite = Row2("pfFriendsInviteButton", GROUP_INVITE or PARTY_INVITE or "Group Invite", "BOTTOMRIGHT", 0, function()
      local _, info = Selected()
      if info and info.connected then InviteUnit(info.name) end
    end)
    local row = FriendsFrameAddFriendButton:GetHeight() + 4
    FriendsFrameAddFriendButton:ClearAllPoints()
    FriendsFrameAddFriendButton:SetPoint("BOTTOMLEFT", frame.backdrop or FriendsFrame, "BOTTOMLEFT", 0, 4 + row)
    FriendsFrameSendMessageButton:ClearAllPoints()
    FriendsFrameSendMessageButton:SetPoint("BOTTOMRIGHT", frame.backdrop or FriendsFrame, "BOTTOMRIGHT", 0, 4 + row)
    if _G.FriendsFrameFriendsScrollFrame then FriendsFrameFriendsScrollFrame:SetHeight(FriendsFrameFriendsScrollFrame:GetHeight() - row) end
    local function UpdateButtons()
      local i, info = Selected()
      remove:SetEnabled(i and true or false)
      invite:SetEnabled(info and info.connected and true or false)
    end
    hooksecurefunc("FriendsList_Update", UpdateButtons)
    if _G.FriendsFrame_SelectFriend then hooksecurefunc("FriendsFrame_SelectFriend", UpdateButtons) end
  end

  -- the title at the window's top (pfUI's border): 1.14's XML anchors the title named
  -- FriendsFrameTitleText to the frame's bottom (the template's title sits on top)
  if pfUI_Compat114 and _G.FriendsFrameTitleText then
    FriendsFrameTitleText:ClearAllPoints()
    FriendsFrameTitleText:SetPoint("TOP", frame.backdrop or frame, "TOP", 0, -6)
  end

  -- the who page's search box: as large as its box (the inset), not 6 px over the buttons under it
  if pfUI_Compat114 and _G.WhoFrameEditBox and _G.WhoFrameEditBoxInset then
    WhoFrameEditBox:ClearAllPoints()
    WhoFrameEditBox:SetPoint("TOPLEFT", WhoFrameEditBoxInset, "TOPLEFT", 0, 0)
    WhoFrameEditBox:SetPoint("BOTTOMRIGHT", WhoFrameEditBoxInset, "BOTTOMRIGHT", 0, 0)
    WhoFrameEditBox:SetTextInsets(6, 6, 0, 0)
  end

  -- the friend tooltip (1.14: a frame of its own, FriendsTooltip, with Blizzard's border)
  if _G.FriendsTooltip then
    local tip = FriendsTooltip
    if type(rawget(tip, "NineSlice")) == "table" then tip.NineSlice:SetAlpha(0) end
    if tip.SetBackdrop and tip.GetBackdrop and tip:GetBackdrop() then tip:SetBackdrop(nil) end
    try(StripTextures, tip, nil, "BACKGROUND")
    try(StripTextures, tip, nil, "BORDER")
    try(CreateBackdrop, tip, nil, nil, .9)
  end

  -- guild page: the three buttons under the list in one even row, from edge to edge as the friends
  -- page's row (Blizzard chains them from the right, each its own width, gaps uneven)
  local ginfo, gadd, gcontrol = _G.GuildFrameGuildInformationButton, _G.GuildFrameAddMemberButton, _G.GuildFrameControlButton
  if ginfo and gadd and gcontrol then
    local function GuildRow()
      local gap = 2
      -- (placed from the window's drawn box, its outer edges on the box's edges: in line with
      -- the tabs under the window, as the friends page's buttons)
      local box = frame.backdrop or FriendsFrame
      local width = ((box:GetWidth() or 0) - 2 * gap) / 3
      if width <= 0 then return end
      ginfo:ClearAllPoints()
      ginfo:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 0, 4)
      ginfo:SetWidth(width)
      gcontrol:ClearAllPoints()
      gcontrol:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 4)
      gcontrol:SetWidth(width)
      gadd:ClearAllPoints()
      gadd:SetPoint("LEFT", ginfo, "RIGHT", gap, 0)
      gadd:SetPoint("RIGHT", gcontrol, "LEFT", -gap, 0)
    end
    try(GuildRow)
    if _G.GuildFrame then GuildFrame:HookScript("OnShow", pfScript("OnShow", function() try(GuildRow) end)) end
  end

  -- guild page: "Show Offline Members"
  -- (by name, or the check box inside its strip: the game's file marks it a template)
  local offline = _G.GuildFrameLFGButton
  if not offline and _G.GuildFrameLFGFrame then
    for _, child in ipairs({ GuildFrameLFGFrame:GetChildren() }) do
      if child.GetObjectType and child:GetObjectType() == "CheckButton" then offline = child end
    end
  end
  if offline then try(SkinCheckbox, offline) end

  -- the guild's side windows (a member's details, guild information, guild control): pfUI's box
  -- in place of the dialog border and corner, its close button, buttons, boxes and check boxes
  local function SkinSideWindow(f, corner, close)
    if not f then return end
    if f.SetBackdrop and f.GetBackdrop and f:GetBackdrop() then f:SetBackdrop(nil) end
    if type(rawget(f, "NineSlice")) == "table" then f.NineSlice:SetAlpha(0) end
    try(StripTextures, f)
    if corner then try(KillTexture, corner) end
    try(CreateBackdrop, f, nil, nil, .75)
    try(CreateBackdropShadow, f)
    if close then try(SkinCloseButton, close, f.backdrop or f, -6, -6) end
    try(SkinControls, f)
  end
  SkinSideWindow(_G.GuildMemberDetailFrame, _G.GuildMemberDetailCorner, _G.GuildMemberDetailCloseButton)
  SkinSideWindow(_G.GuildInfoFrame, _G.GuildInfoCorner, _G.GuildInfoCloseButton)
  SkinSideWindow(_G.GuildControlPopupFrame)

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
  -- the who list's drop down (Zone / Guild / Race) sits inside its column header, which has its own
  -- box: the header's box stays, the drop down's own box and arrow box go (a box in a box)
  local whoDrop = _G.WhoFrameDropDown
  if whoDrop and whoDrop.backdrop then
    whoDrop.backdrop:SetAlpha(0)
    local arrow = whoDrop.Button or _G.WhoFrameDropDownButton
    if arrow and arrow.backdrop then arrow.backdrop:SetAlpha(0) end
  end
end)
