pfUI:RegisterModule("chat", function ()
  local panelfont = C.panel.use_unitfonts == "1" and pfUI.font_unit or pfUI.font_default
  local panelfont_size = C.panel.use_unitfonts == "1" and C.global.font_unit_size or C.global.font_size
  local rawborder, default_border = GetBorderSize("chat")

  -- The 'GetChatWindowInfo' function returns shown as 'false' while the UIParent is hidden (Alt+Z).
  -- Based on that return value, the 'FloatingChatFrame_Update' would remove every chat frame,
  -- that isn't tabbed while the interface is hidden. With this hook we prevent the original
  -- 'FloatingChatFrame_Update' function from being called during that time.

  -- 1.14: FloatingChatFrame_Update / CHAT_FONT_HEIGHTS belong to Blizzard's chat code (FCF);
  -- replacing them taints chat, so they stay untouched there. Not verified in game: whether
  -- 1.14's GetChatWindowInfo still reports undocked windows as hidden during Alt+Z.
  if not pfUI_Compat114 then
    local HookFloatingChatFrame_Update = _G.FloatingChatFrame_Update
    _G.FloatingChatFrame_Update = function(id, onUpdateEvent)
      if not UIParent:IsShown() then return end
      HookFloatingChatFrame_Update(id, onUpdateEvent)
    end

    _G.CHAT_FONT_HEIGHTS = { 8, 10, 12, 14, 16, 18, 20 }
  end

  -- add dropdown menu button to ignore player
  -- (1.14: native, the FRIEND menu has IGNORE; editing UnitPopupMenus would taint the unit menus)
  if not pfUI_Compat114 then
    UnitPopupButtons["IGNORE_PLAYER"] = { text = IGNORE_PLAYER, dist = 0 }
    for index,value in ipairs(UnitPopupMenus["FRIEND"]) do
      if value == "GUILD_LEAVE" then
        table.insert(UnitPopupMenus["FRIEND"], index+1, "IGNORE_PLAYER")
      end
    end

    hooksecurefunc("UnitPopup_OnClick", function(self)
      if this.value == "IGNORE_PLAYER" then
        local menu = GetDropDownInitMenu()
        if menu and menu.name then AddIgnore(menu.name) end
      end
    end)
  end

  -- [ Chat Panel Colors ]
  -- The panels normally inherit pfUI's global appearance theme; custom colors let chat
  -- deviate from it. CreateBackdrop is re-run first to restore the theme, so toggling
  -- custom colors back off doesn't leave the previous override behind.
  local function ApplyPanelColors(panel)
    if not panel then return end

    CreateBackdrop(panel, default_border, nil, .8)
    if C.chat.global.custombg ~= "1" then return end

    local r, g, b, a = GetStringColor(C.chat.global.background)
    panel.backdrop:SetBackdropColor(tonumber(r), tonumber(g), tonumber(b), tonumber(a))

    local r, g, b, a = GetStringColor(C.chat.global.border)
    panel.backdrop:SetBackdropBorderColor(tonumber(r), tonumber(g), tonumber(b), tonumber(a))
  end

  pfUI.chat = CreateFrame("Frame",nil,UIParent)

  pfUI.chat.left = CreateFrame("Frame", "pfChatLeft", UIParent)
  pfUI.chat.left.OnMove = function()
    pfUI.chat:RefreshChat()
  end

  pfUI.chat.left:SetFrameStrata("BACKGROUND")
  pfUI.chat.left:SetWidth(C.chat.left.width)
  pfUI.chat.left:SetHeight(C.chat.left.height)
  pfUI.chat.left:SetPoint("BOTTOMLEFT", 2*default_border,2*default_border)
  pfUI.chat.left:SetScript("OnShow", pfScript("OnShow", function() pfUI.chat:RefreshChat() end))
  UpdateMovable(pfUI.chat.left)
  ApplyPanelColors(pfUI.chat.left)
  if C.chat.global.frameshadow == "1" then
    CreateBackdropShadow(pfUI.chat.left)
  end

  pfUI.chat.left.panelTop = CreateFrame("Frame", "leftChatPanelTop", pfUI.chat.left)
  pfUI.chat.left.panelTop:ClearAllPoints()
  pfUI.chat.left.panelTop:SetHeight(C.global.font_size+default_border*2)
  pfUI.chat.left.panelTop:SetPoint("TOPLEFT", pfUI.chat.left, "TOPLEFT", default_border, -default_border)
  pfUI.chat.left.panelTop:SetPoint("TOPRIGHT", pfUI.chat.left, "TOPRIGHT", -default_border, -default_border)
  if C.chat.global.tabdock == "1" then
    CreateBackdrop(pfUI.chat.left.panelTop, default_border, nil, .8)
  end

  pfUI.chat.URLPattern = {
    WWW = {
      ["rx"]=" (www%d-)%.([_A-Za-z0-9-]+)%.(%S+)%s?",
      ["fm"]="%s.%s.%s"},
    PROTOCOL = {
      ["rx"]=" (%a+)://(%S+)%s?",
      ["fm"]="%s://%s"},
    EMAIL = {
      ["rx"]=" ([_A-Za-z0-9-%.:]+)@([_A-Za-z0-9-]+)(%.)([_A-Za-z0-9-]+%.?[_A-Za-z0-9-]*)%s?",
      ["fm"]="%s@%s%s%s"},
    PORTIP = {
      ["rx"]=" (%d%d?%d?)%.(%d%d?%d?)%.(%d%d?%d?)%.(%d%d?%d?):(%d%d?%d?%d?%d?)%s?",
      ["fm"]="%s.%s.%s.%s:%s"},
    IP = {
      ["rx"]=" (%d%d?%d?)%.(%d%d?%d?)%.(%d%d?%d?)%.(%d%d?%d?)%s?",
      ["fm"]="%s.%s.%s.%s"},
    SHORTURL = {
      ["rx"]=" (%a+)%.(%a+)/(%S+)%s?",
      ["fm"]="%s.%s/%s"},
    URLIP = {
      ["rx"]=" ([_A-Za-z0-9-]+)%.([_A-Za-z0-9-]+)%.(%S+)%:([_0-9-]+)%s?",
      ["fm"]="%s.%s.%s:%s"},
    URL = {
      ["rx"]=" ([_A-Za-z0-9-]+)%.([_A-Za-z0-9-]+)%.(%S+)%s?",
      ["fm"]="%s.%s.%s"},
  }

  pfUI.chat.URLFuncs = {
    ["WWW"] = function(a1,a2,a3) return pfUI.chat:FormatLink(pfUI.chat.URLPattern.WWW.fm,a1,a2,a3) end,
    ["PROTOCOL"] = function(a1,a2) return pfUI.chat:FormatLink(pfUI.chat.URLPattern.PROTOCOL.fm,a1,a2) end,
    ["EMAIL"] = function(a1,a2,a3,a4) return pfUI.chat:FormatLink(pfUI.chat.URLPattern.EMAIL.fm,a1,a2,a3,a4) end,
    ["PORTIP"] = function(a1,a2,a3,a4,a5) return pfUI.chat:FormatLink(pfUI.chat.URLPattern.PORTIP.fm,a1,a2,a3,a4,a5) end,
    ["IP"] = function(a1,a2,a3,a4) return pfUI.chat:FormatLink(pfUI.chat.URLPattern.IP.fm,a1,a2,a3,a4) end,
    ["SHORTURL"] = function(a1,a2,a3) return pfUI.chat:FormatLink(pfUI.chat.URLPattern.SHORTURL.fm,a1,a2,a3) end,
    ["URLIP"] = function(a1,a2,a3,a4) return pfUI.chat:FormatLink(pfUI.chat.URLPattern.URLIP.fm,a1,a2,a3,a4) end,
    ["URL"] = function(a1,a2,a3) return pfUI.chat:FormatLink(pfUI.chat.URLPattern.URL.fm,a1,a2,a3) end,
  }

  -- url links
  function pfUI.chat:FormatLink(formatter,a1,a2,a3,a4,a5,a6,a7,a8,a9,a10)
    if not (formatter and a1) then return end
    local newtext = string.format(formatter,a1,a2,a3,a4,a5,a6,a7,a8,a9,a10)

    -- check the last capture index for consecutive trailing dots (invalid top level domain)
    local invalidtld
    for _, arg in pairs({a10,a9,a8,a7,a6,a5,a4,a3,a2,a1}) do
      if arg then
        invalidtld = string.find(arg, "(%.%.)$")
        break
      end
    end

    if (invalidtld) then return newtext end
    if formatter == self.URLPattern.EMAIL.fm then -- email parser
      local colon = string.find(a1,":")
      if (colon) and string.len(a1) > colon then
        if not (string.sub(a1,1,6) == "mailto") then
          local prefix,address = string.sub(newtext,1,colon),string.sub(newtext,colon+1)
          return string.format(" %s|cffccccff|Hurl:%s|h[%s]|h|r ",prefix,address,address)
        end
      end
    end
    return " |cffccccff|Hurl:" .. newtext .. "|h[" .. newtext .. "]|h|r "
  end

  function pfUI.chat:HandleLink(text)
    local URLPattern = pfUI.chat.URLPattern
    text = string.gsub (text, URLPattern.WWW.rx, pfUI.chat.URLFuncs.WWW)
    text = string.gsub (text, URLPattern.PROTOCOL.rx, pfUI.chat.URLFuncs.PROTOCOL)
    text = string.gsub (text, URLPattern.EMAIL.rx, pfUI.chat.URLFuncs.EMAIL)
    text = string.gsub (text, URLPattern.PORTIP.rx, pfUI.chat.URLFuncs.PORTIP)
    text = string.gsub (text, URLPattern.IP.rx, pfUI.chat.URLFuncs.IP)
    text = string.gsub (text, URLPattern.SHORTURL.rx, pfUI.chat.URLFuncs.SHORTURL)
    text = string.gsub (text, URLPattern.URLIP.rx, pfUI.chat.URLFuncs.URLIP)
    text = string.gsub (text, URLPattern.URL.rx, pfUI.chat.URLFuncs.URL)
    return text
  end

  -- clicking a url link copies it
  LinkUtil.RegisterLinkHandler("url", function(link, text, linkData)
    CopyText(linkData.options)
  end)

  pfUI.chat.right = CreateFrame("Frame", "pfChatRight", UIParent)
  pfUI.chat.right:SetFrameStrata("BACKGROUND")
  pfUI.chat.right:SetWidth(C.chat.right.width)
  pfUI.chat.right:SetHeight(C.chat.right.height)
  pfUI.chat.right:SetPoint("BOTTOMRIGHT", -2*default_border,2*default_border)
  pfUI.chat.right:SetScript("OnShow", pfScript("OnShow", function() pfUI.chat:RefreshChat() end))
  UpdateMovable(pfUI.chat.right)
  ApplyPanelColors(pfUI.chat.right)
  if C.chat.global.frameshadow == "1" then
    CreateBackdropShadow(pfUI.chat.right)
  end

  pfUI.chat.right.panelTop = CreateFrame("Frame", "rightChatPanelTop", pfUI.chat.right)
  pfUI.chat.right.panelTop:ClearAllPoints()
  pfUI.chat.right.panelTop:SetHeight(C.global.font_size+default_border*2)
  pfUI.chat.right.panelTop:SetPoint("TOPLEFT", pfUI.chat.right, "TOPLEFT", default_border, -default_border)
  pfUI.chat.right.panelTop:SetPoint("TOPRIGHT", pfUI.chat.right, "TOPRIGHT", -default_border, -default_border)
  if C.chat.global.tabdock == "1" then
    CreateBackdrop(pfUI.chat.right.panelTop, default_border, nil, .8)
  end

  pfUI.chat:RegisterEvent("PLAYER_ENTERING_WORLD")
  pfUI.chat:RegisterEvent("UI_SCALE_CHANGED")

  local function ChatOnMouseWheel()
    if not IsShiftKeyDown() then
      this:ScrollByAmount(arg1 * C.chat.global.scrollspeed)
    elseif arg1 > 0 then
      -- stops with the oldest line on top, as the wheel does; ScrollToTop
      -- would leave it alone on the bottom line
      this:ScrollByAmount(this:GetMaxScrollRange())
    else
      this:ScrollToBottom()
    end
  end

  -- [ Chat Background Alpha ]
  -- Blizzard's per-window transparency slider drives FCF_SetWindowAlpha, which only
  -- touches the ChatFrame*Background textures that pfUI hides on docked frames. Mirror
  -- the window's stored alpha onto the visible pfUI backdrop so the native slider
  -- controls it directly.
  local function ApplyChatBackgroundAlpha(panel, frame)
    if not (panel and panel.backdrop and frame) then return end
    local _, _, _, _, _, alpha = GetChatWindowInfo(frame:GetID())
    alpha = tonumber(alpha)
    if not alpha then return end
    local r, g, b = panel.backdrop:GetBackdropColor()
    panel.backdrop:SetBackdropColor(r, g, b, alpha)
  end

  function pfUI.chat:RefreshBackgroundAlpha()
    -- Custom colors own the alpha. C.chat.global.background carries its own alpha, is
    -- set by profiles and is shared with the meter skins, so the native slider must not
    -- overwrite it -- doing so reverted the configured opacity on every refresh. The
    -- slider only drives the panel when the user hasn't opted into pfUI's chat colors.
    if C.chat.global.custombg == "1" then return end

    -- left panel follows the currently selected docked tab
    local selected = SELECTED_CHAT_FRAME
    if not (selected and selected:GetParent() == pfUI.chat.left) then
      selected = ChatFrame1
    end
    ApplyChatBackgroundAlpha(pfUI.chat.left, selected)

    if C.chat.right.enable == "1" then
      ApplyChatBackgroundAlpha(pfUI.chat.right, ChatFrame3)
    end
  end

  -- live config apply, resolved by the gui as U["chat"]. Lets the color pickers
  -- take effect on the spot instead of waiting for a /reload.
  function pfUI.chat:UpdateConfig()
    ApplyPanelColors(pfUI.chat.left)
    ApplyPanelColors(pfUI.chat.right)
    pfUI.chat:RefreshBackgroundAlpha()
  end

  function pfUI.chat:MigrateBackgroundAlpha()
    -- Runs once per character. The previous SetupPositions default stored a hard 0 window
    -- alpha, which now renders the pfUI backdrop fully transparent. Restore the historical
    -- 0.8 look for any pfUI-managed window still sitting at 0. Only existing installs that
    -- already ran chat setup carry that legacy 0; fresh installs get 0.8 from SetupPositions.
    if pfUI_init.chatbgalpha then return end
    if not pfUI_init["chat_position"] then return end
    pfUI_init.chatbgalpha = true

    local frames = { ChatFrame1, ChatFrame2 }
    if C.chat.right.enable == "1" then table.insert(frames, ChatFrame3) end

    for _, frame in ipairs(frames) do
      local _, _, _, _, _, alpha = GetChatWindowInfo(frame:GetID())
      alpha = tonumber(alpha)
      if alpha and alpha <= 0 then
        FCF_SetWindowAlpha(frame, 0.8)
      end
    end
  end

  -- A chat's tab bar is hidden while a damage meter is docked over the chat,
  -- which leaves the chat at alpha 0. With tabmouse it shows only while the
  -- cursor is over the chat or within 10 px of it, as its hover frame tells.
  -- Nothing changes while a chat frame is dragged: its tab, on that bar,
  -- goes with the cursor.
  function pfUI.chat:UpdateTabs(chat)
    if pfUI.chat.hideLock then return end

    if chat:GetAlpha() == 0 or chat.pfMeterShown or chat.hover and not chat.hover:IsMouseMotionFocus() then
      chat.panelTop:Hide()
    elseif not chat.panelTop:IsShown() then
      -- the dock lays the tabs out again only when their bar comes back
      chat.panelTop:Show()
      FCF_DockUpdate()
    end
  end

  local function TabsHover()
    pfUI.chat:UpdateTabs(this.parent)
  end

  -- RefreshChat moves chat frames and tabs onto a chat, so it runs this after
  -- each pass for them to pass their mouse motion on to the hover frame.
  -- A datatext panel docked at the bottom of the chat counts as part of it.
  local function EnableTabsHover(chat, panel)
    local docked = pfUI.panel and pfUI.panel[panel]
    if docked and (not docked:IsShown() or pfUI_config.position[docked:GetName()]) then
      docked = nil
    end

    local hover = EnableHover(chat, docked)
    hover:SetScript("OnEnter", pfScript("OnEnter", TabsHover))
    hover:SetScript("OnLeave", pfScript("OnLeave", TabsHover))
    pfUI.chat:UpdateTabs(chat)
  end

  function pfUI.chat:RefreshChat()
    local panelheight = C.global.font_size*1.5 + default_border*2 + 2

    if C.chat.global.sticky == "1" then
      ChatTypeInfo.WHISPER.sticky = 1
      ChatTypeInfo.OFFICER.sticky = 1
      ChatTypeInfo.RAID_WARNING.sticky = 1
      ChatTypeInfo.CHANNEL.sticky = 1
    end

    ChatFrameMenuButton:Hide()
    ChatMenu:SetClampedToScreen(true)
    CreateBackdrop(ChatMenu)
    CreateBackdrop(EmoteMenu)
    CreateBackdrop(LanguageMenu)
    CreateBackdrop(VoiceMacroMenu)

    -- the combatlog module's quick button bar sits above the docked log
    -- (1.14: the native Blizzard_CombatLog bar, CombatLogQuickButtonFrame_Custom)
    local quickbar = ChatFrame2.CombatLogQuickButtonFrame or _G.CombatLogQuickButtonFrame_Custom
    local combatlogpanel = (quickbar and quickbar:GetHeight() or 0)

    for i=1, NUM_CHAT_WINDOWS do
      local frame = _G["ChatFrame"..i]
      local tab = _G["ChatFrame"..i.."Tab"]

      local combat = 0
      for _, msg in pairs(_G["ChatFrame"..i].messageTypeList) do
        if strfind(msg, "SPELL", 1) or strfind(msg, "COMBAT", 1) then
          combat = combat + 1
        end
      end

      if frame.CombatLogQuickButtonFrame or combat > 5 then
        frame.pfCombatLog = true
      else
        frame.pfCombatLog = nil
      end


      -- hooks, not replaced methods: FCF moves these frames from Blizzard code
      Reapply(frame, "StartMoving", function()
        pfUI.chat.hideLock = true
      end)

      Reapply(frame, "StopMovingOrSizing", function()
        -- unlocked first, so the refresh sets the tab bars for the cursor
        pfUI.chat.hideLock = false
        pfUI.chat.RefreshChat()
      end)

      if C.chat.global.fadeout == "1" then
        frame:SetFading(true)
        frame:SetTimeVisible(tonumber(C.chat.global.fadetime))
      else
        frame:SetFading(false)
      end

      if i == 3 and C.chat.right.enable == "1" then
        -- Loot & Spam
        local bottompadding = pfUI.panel and pfUI.panel.right:IsShown() and not pfUI_config.position["pfPanelRight"] and panelheight or default_border
        tab:SetParent(pfUI.chat.right.panelTop)
        frame:SetParent(pfUI.chat.right)
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", pfUI.chat.right ,"TOPLEFT", default_border, -panelheight)
        frame:SetPoint("BOTTOMRIGHT", pfUI.chat.right ,"BOTTOMRIGHT", -default_border, bottompadding)
        frame:Show()
      elseif frame.isDocked then
        -- Left Chat
        local bottompadding = pfUI.panel and pfUI.panel.left:IsShown() and not pfUI_config.position["pfPanelLeft"] and panelheight or default_border
        FCF_DockFrame(frame)
        tab:SetParent(pfUI.chat.left.panelTop)
        frame:SetParent(pfUI.chat.left)
        frame:ClearAllPoints()
        if i == 2 then
          frame:SetPoint("TOPLEFT", pfUI.chat.left ,"TOPLEFT", default_border, -panelheight - combatlogpanel)
        else
          frame:SetPoint("TOPLEFT", pfUI.chat.left ,"TOPLEFT", default_border, -panelheight)
        end
        frame:SetPoint("BOTTOMRIGHT", pfUI.chat.left ,"BOTTOMRIGHT", -default_border, bottompadding)
      else
        FCF_UnDockFrame(frame)
        frame:SetParent(UIParent)
        tab:SetParent(UIParent)
      end

      -- Combat Log
      if C.chat.global.combathide == "1" and frame.pfCombatLog then
        FCF_UnDockFrame(frame)
        FCF_Close(frame)
      end

      -- hide textures
      for j,v in ipairs({tab:GetRegions()}) do
        if v.SetTexture then v:SetTexture(nil); v:SetAlpha(0) end
        v:SetHeight(C.global.font_size+default_border*2)
      end

      -- remove background on docked frames
      for _, tex in pairs(CHAT_FRAME_TEXTURES) do
        local texture = _G["ChatFrame"..i..tex]
        if tex == "Background" then
          texture.oldTexture = texture.oldTexture or texture:GetTexture()
          if frame:GetParent() == pfUI.chat.left or frame:GetParent() == pfUI.chat.right then
            texture:SetTexture()
            texture:Hide()
          else
            texture:SetTexture(texture.oldTexture)
            texture:Show()
          end
        else
          texture:SetTexture()
          texture:Hide()
        end
      end

      if _G["ChatFrame" .. i .. "ResizeBottom"] then _G["ChatFrame" .. i .. "ResizeBottom"]:Hide() end
      -- 1.14: one resize handle in the corner, which Blizzard shows again by itself (FCF_UpdateResizeButton),
      -- so it is made invisible and unclickable instead of hidden
      local resize = _G["ChatFrame" .. i .. "ResizeButton"] or (_G["ChatFrame" .. i] and _G["ChatFrame" .. i].ResizeButton)
      if resize then
        resize:SetAlpha(0)
        resize:EnableMouse(false)
      end
      -- 1.14: Blizzard keeps every chat frame 35px away from the screen edges (room for its button
      -- column) and re-applies that whenever the scroll bar changes. Inside pfUI's panels this
      -- pushed the text sideways out of the panel, so the clamp is switched off and kept off.
      local cf = _G["ChatFrame" .. i]
      if cf and cf.SetClampRectInsets and not cf.pfUnclamped then
        cf.pfUnclamped = true
        local busy
        local function Unclamp(self)
          if busy then return end
          busy = true
          self:SetClampRectInsets(0, 0, 0, 0)
          self:SetClampedToScreen(false)
          busy = nil
        end
        Unclamp(cf)
        hooksecurefunc(cf, "SetClampRectInsets", Unclamp)
      end
      -- 1.14: the minimise button above the chat's button column (it collapses the window into a bar)
      local minimize = _G["ChatFrame" .. i .. "ButtonFrameMinimizeButton"]
      if minimize then
        minimize:SetAlpha(0)
        minimize:EnableMouse(false)
        minimize:Hide()
      end
      _G["ChatFrame" .. i .. "TabText"]:SetJustifyV("CENTER")
      _G["ChatFrame" .. i .. "TabText"]:SetHeight(C.global.font_size+default_border*2)
      _G["ChatFrame" .. i .. "TabText"]:SetPoint("BOTTOM", 0, default_border)
      _G["ChatFrame" .. i .. "TabLeft"]:SetAlpha(0)
      _G["ChatFrame" .. i .. "TabMiddle"]:SetAlpha(0)
      _G["ChatFrame" .. i .. "TabRight"]:SetAlpha(0)

      if C.chat.global.chatflash == "1" then
        _G["ChatFrame" .. i .. "TabFlash"]:SetAllPoints(_G["ChatFrame" .. i .. "TabText"])
      else
        HideBlizzard(_G["ChatFrame" .. i .. "TabFlash"])
      end

      local class = UnitClassBase("player")
      local classColor = PFUI_CLASS_COLORS[class]
      _G["ChatFrame" .. i .. "TabText"]:SetTextColor((classColor.r + .3) * .5, (classColor.g + .3) * .5, (classColor.b + .3) * .5, 1)
      _G["ChatFrame" .. i .. "TabText"]:SetFont(panelfont,panelfont_size, "OUTLINE")

      if _G["ChatFrame" .. i].isDocked or _G["ChatFrame" .. i]:IsVisible() then
        _G["ChatFrame" .. i .. "Tab"]:Show()
      end

      frame:EnableMouseWheel(true)
      frame:SetScript("OnMouseWheel", pfScript("OnMouseWheel", ChatOnMouseWheel))
    end


    -- update dock frame for all windows
    for index, value in pairs(DOCKED_CHAT_FRAMES) do
      FCF_UpdateButtonSide(value)
    end

    pfUI.chat:RefreshBackgroundAlpha()

    if C.chat.global.tabmouse == "1" then
      EnableTabsHover(pfUI.chat.left, "left")
      EnableTabsHover(pfUI.chat.right, "right")
    end
  end

  hooksecurefunc("FCF_SaveDock", pfUI.chat.RefreshChat)
  hooksecurefunc("FCF_SetWindowAlpha", function() pfUI.chat:RefreshBackgroundAlpha() end)
  hooksecurefunc("FCF_SelectDockFrame", function() pfUI.chat:RefreshBackgroundAlpha() end)

  function pfUI.chat.SetupRightChat(state)
    if state then
      C.chat.right.enable = "1"
      pfUI.chat.right:Show()
    else
      C.chat.right.enable = "0"
      pfUI.chat.right:Hide()
    end
  end

  function pfUI.chat.SetupPositions()
    -- close all chat windows
    for i=1, NUM_CHAT_WINDOWS do
      FCF_Close(_G["ChatFrame"..i])
      FCF_DockUpdate()
    end

    -- Main Window
    ChatFrame1:ClearAllPoints()
    ChatFrame1:SetPoint("TOPLEFT", pfUI.chat.left ,"TOPLEFT", 5, -25)
    ChatFrame1:SetPoint("BOTTOMRIGHT", pfUI.chat.left ,"BOTTOMRIGHT", -5, 25)

    FCF_SetLocked(ChatFrame1, 1)
    FCF_SetWindowName(ChatFrame1, GENERAL)
    FCF_SetWindowColor(ChatFrame1, 0, 0, 0)
    FCF_SetWindowAlpha(ChatFrame1, 0.8)
    FCF_SetChatWindowFontSize(nil, ChatFrame1, 12)
    ChatFrame1:SetUserPlaced(1)

    -- Combat Log
    FCF_SetLocked(ChatFrame2, 1)
    FCF_SetWindowName(ChatFrame2, COMBAT_LOG)
    FCF_SetWindowColor(ChatFrame2, 0, 0, 0)
    FCF_SetWindowAlpha(ChatFrame2, 0.8)
    FCF_SetChatWindowFontSize(nil, ChatFrame2, 12)
    ChatFrame2:SetUserPlaced(1)

    -- Loot & Spam
    if C.chat.right.enable == "1" then
      -- set position of Loot & Spam
      FCF_SetLocked(ChatFrame3, 1)
      FCF_SetWindowName(ChatFrame3, T["Loot & Spam"])
      FCF_SetWindowColor(ChatFrame3, 0, 0, 0)
      FCF_SetWindowAlpha(ChatFrame3, 0.8)
      FCF_SetChatWindowFontSize(nil, ChatFrame3, 12)
      FCF_UnDockFrame(ChatFrame3)
      FCF_SetTabPosition(ChatFrame3, 0)
      ChatFrame3:ClearAllPoints()
      ChatFrame3:SetPoint("TOPLEFT", pfUI.chat.right ,"TOPLEFT", 5, -25)
      ChatFrame3:SetPoint("BOTTOMRIGHT", pfUI.chat.right ,"BOTTOMRIGHT", -5, 25)
      ChatFrame3:SetUserPlaced(1)
    end

    pfUI.chat:RefreshChat()
    FCF_DockUpdate()
  end

  function pfUI.chat.SetupChannels()
    ChatFrame_RemoveAllMessageGroups(ChatFrame1)
    ChatFrame_RemoveAllMessageGroups(ChatFrame2)
    ChatFrame_RemoveAllMessageGroups(ChatFrame3)

    ChatFrame_RemoveAllChannels(ChatFrame1)
    ChatFrame_RemoveAllChannels(ChatFrame2)
    ChatFrame_RemoveAllChannels(ChatFrame3)

    local normalg = { "SYSTEM", "SAY", "YELL", "WHISPER", "PARTY", "GUILD", "GUILD_OFFICER", "CREATURE", "CHANNEL", "EMOTE", "RAID", "RAID_LEADER", "RAID_WARNING", "BATTLEGROUND", "BATTLEGROUND_LEADER", "MONSTER_SAY", "MONSTER_EMOTE", "MONSTER_YELL", "MONSTER_WHISPER", "MONSTER_BOSS_EMOTE", "MONSTER_BOSS_WHISPER" }
    for _,group in pairs(normalg) do
      ChatFrame_AddMessageGroup(ChatFrame1, group)
    end

    ChatFrame_ActivateCombatMessages(ChatFrame2)

    if C.chat.right.enable == "1" then
      local spamg = { "COMBAT_XP_GAIN", "COMBAT_HONOR_GAIN", "COMBAT_FACTION_CHANGE", "SKILL", "LOOT" }
      for _,group in pairs(spamg) do
        ChatFrame_AddMessageGroup(ChatFrame3, group)
      end

      for _, chan in pairs({EnumerateServerChannels()}) do
        ChatFrame_AddChannel(ChatFrame3, chan)
        ChatFrame_RemoveChannel(ChatFrame1, chan)
      end

      JoinChannelByName("World")
      ChatFrame_AddChannel(ChatFrame3, "World")
    end
    pfUI.chat:RefreshChat()
  end

  -- The game keeps each chat window's background alpha in its own chat settings, so pfUI's darker
  -- background stayed when pfUI was switched off. At logout and reload the game's default goes back
  -- and pfUI's is kept (per character); at the next login with pfUI it comes back.
  local keepAlpha = CreateFrame("Frame")
  keepAlpha:RegisterEvent("PLAYER_LOGOUT")
  keepAlpha:SetScript("OnEvent", pfScript("OnEvent", function()
    pfUI_init.chatalpha = {}
    for i = 1, NUM_CHAT_WINDOWS do
      local frame = _G["ChatFrame" .. i]
      local _, _, _, _, _, alpha = GetChatWindowInfo(i)
      if frame and tonumber(alpha) then
        pfUI_init.chatalpha[i] = tonumber(alpha)
        FCF_SetWindowAlpha(frame, DEFAULT_CHATFRAME_ALPHA or .25)
      end
    end
  end))
  local function RestoreAlpha()
    if type(pfUI_init.chatalpha) ~= "table" then return end
    for i, alpha in pairs(pfUI_init.chatalpha) do
      local frame = _G["ChatFrame" .. i]
      if frame then FCF_SetWindowAlpha(frame, alpha) end
    end
    pfUI_init.chatalpha = nil
  end

  pfUI.chat:SetScript("OnEvent", pfScript("OnEvent", function()
    -- pfUI's chat background alphas, kept at the last logout
    RestoreAlpha()
    -- restore legacy chat windows stuck at 0 alpha before anything reads it
    pfUI.chat:MigrateBackgroundAlpha()

    -- set the default chat
    FCF_SelectDockFrame(SELECTED_CHAT_FRAME)

    -- update all chat settings
    pfUI.chat:RefreshChat()
    FCF_DockUpdate()
    if C.chat.right.enable == "0" then
      pfUI.chat.right:Hide()
    end
  end))

  -- FCF fades the tabs: their alpha is put back right after (a hook, not a replaced SetAlpha)
  local function SkipFading(self, alpha)
    UIFrameFadeRemoveFrame(self)
    if SELECTED_CHAT_FRAME:GetID() == self:GetID() then
      self:SetAlpha(1)
    else
      self:SetAlpha(0.5)
    end
  end

  for i=1, NUM_CHAT_WINDOWS do
    -- ChatFrame_OnUpdate only blinks the flash of the bottom button hidden
    -- below; the lines fade in the engine's own update
    -- (1.14: left alone, Blizzard's handler stays; the button it blinks is parked below)
    if not pfUI_Compat114 then _G["ChatFrame" .. i]:SetScript("OnUpdate", nil) end
    -- 1.14 moved the scroll buttons into ChatFrameNButtonFrame
    for _, bname in ipairs({ "UpButton", "DownButton", "BottomButton" }) do
      local b = _G["ChatFrame" .. i .. bname] or _G["ChatFrame" .. i .. "ButtonFrame" .. bname]
      if b then HideBlizzard(b) end
    end
    Reapply(_G["ChatFrame" .. i .. "Tab"], "SetAlpha", SkipFading)
  end

  pfUI.chat.editbox = CreateFrame("Frame", "pfChatInputBox", UIParent)
  pfUI.chat.editbox:SetFrameStrata("DIALOG")
  local inputheight = C.chat.text.input_height == "0" and 22 or tonumber(C.chat.text.input_height)
  pfUI.chat.editbox:SetHeight(inputheight)

  -- to make sure the bars are set up properly, we need to wait.
  local pfChatArrangeFrame = CreateFrame("Frame", "pfChatArrange", UIParent)
  pfChatArrangeFrame:RegisterEvent("CVAR_UPDATE")
  pfChatArrangeFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
  pfChatArrangeFrame:SetScript("OnEvent", pfScript("OnEvent", function()
    pfUI.chat.editbox:ClearAllPoints()

    local anchor = pfUI.chat.left
    -- (a profile can leave bar 6 or 1 out, as Nostalgia does)
    if pfUI.bars and pfUI.bars[6] and pfUI.bars[6]:IsShown() then
      anchor = pfUI.bars[6]
    elseif pfUI.bars and pfUI.bars[1] and pfUI.bars[1]:IsShown() then
      anchor = pfUI.bars[1]
    end

    if C.chat.text.input_width ~= "0" then
      pfUI.chat.editbox:SetPoint("BOTTOM", anchor, "TOP", 0, default_border*3)
      pfUI.chat.editbox:SetWidth(C.chat.text.input_width)
    else
      pfUI.chat.editbox:SetWidth(anchor:GetWidth())
      pfUI.chat.editbox:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, default_border*3)
      pfUI.chat.editbox:SetPoint("BOTTOMRIGHT", anchor, "TOPRIGHT", 0, default_border*3)
    end

    UpdateMovable(pfUI.chat.editbox)
  end))


  -- [ edit boxes ]
  -- 1.12 has one chat edit box; 1.14 has one per chat window (ChatFrameNEditBox, also for the
  -- whisper windows FCF_OpenTemporaryWindow opens later). Each one sits in pfUI's input frame.
  -- 1.14's chat code finds its chat frame through the edit box's parent, so a box keeps its
  -- parent (reparenting it is what made typed text never send) and is only anchored to pfUI's frame.
  local skinnedboxes = {}
  local function SkinEditBox(box)
    if not box or skinnedboxes[box] then return end
    skinnedboxes[box] = true

    box:SetFrameStrata("DIALOG")
    box:ClearAllPoints()
    box:SetAllPoints(pfUI.chat.editbox)

    -- Blizzard's art first, pfUI's backdrop second: on 1.14 the backdrop's textures are regions
    -- of the box too, and clearing the regions afterwards would clear them as well
    -- (1.14: the box's border pieces by name only -- left / mid / right and their focus versions.
    -- Clearing every texture of the box also took the typing cursor, which is one of them there)
    local name = box:GetName()
    if pfUI_Compat114 then
      for _, piece in ipairs({ "Left", "Mid", "Right", "FocusLeft", "FocusMid", "FocusRight" }) do
        KillTexture(name and _G[name .. piece])
      end
      for _, key in ipairs({ "focusLeft", "focusMid", "focusRight" }) do KillTexture(rawget(box, key)) end
    end
    for _, v in ipairs({ box:GetRegions() }) do
      -- 1.12: every texture piece of the Blizzard box (left/mid/right and their focus versions)
      if v.SetTexture and not pfUI_Compat114 then KillTexture(v) end
      if v.SetFont then
        v:SetFont(pfUI.font_default, C.global.font_size + 1, "OUTLINE")
      end
    end
    CreateBackdrop(box, default_border)
    box:SetAltArrowKeyMode(false)

    local language = box.languageButton or (box:GetName() and _G[box:GetName() .. "Language"])
    if language then
      SkinButton(language)
      language:SetWidth(inputheight)
      language:SetHeight(inputheight)
    end
  end
  pfUI.chat.SkinEditBox = SkinEditBox

  -- one chat history for every chat box (1.14 gives each chat tab's box its own, and none survives
  -- a reload): what is sent from any box goes into all of them and is kept for the next session;
  -- the up / down arrows go through it (as on 1.12)
  if pfUI_Compat114 and _G.ChatEdit_AddHistory then
    pfUI_cache = pfUI_cache or {}
    pfUI_cache.chathistory = pfUI_cache.chathistory or {}
    local history = pfUI_cache.chathistory
    local boxes = {}
    local function Boxes()
      wipe(boxes)
      for i = 1, NUM_CHAT_WINDOWS do
        local frame = _G["ChatFrame" .. i]
        local box = frame and (frame.editBox or _G["ChatFrame" .. i .. "EditBox"])
        if box and box.AddHistoryLine then table.insert(boxes, box) end
      end
      if _G.ChatFrameEditBox and ChatFrameEditBox.AddHistoryLine then table.insert(boxes, ChatFrameEditBox) end
      return boxes
    end
    local spreading
    local function Fill(box)
      if box.pfHistoryFilled then return end
      box.pfHistoryFilled = true
      local was = spreading
      spreading = true
      for _, line in ipairs(history) do box:AddHistoryLine(line) end
      spreading = was
    end
    -- (every line the game adds to a box's history -- chat lines, slash commands, emotes, each by
    -- its own route -- is kept and given to the other boxes)
    local function Watch(box)
      if box.pfHistoryHooked then return end
      box.pfHistoryHooked = true
      Fill(box)
      hooksecurefunc(box, "AddHistoryLine", function(self, line)
        if spreading or type(line) ~= "string" then return end
        line = strtrim(line)
        if line == "" then return end
        if history[#history] ~= line then
          table.insert(history, line)
          while #history > 32 do table.remove(history, 1) end
        end
        spreading = true
        for _, other in ipairs(Boxes()) do
          Fill(other)
          if other ~= self then other:AddHistoryLine(line) end
        end
        spreading = nil
      end)
    end
    for _, box in ipairs(Boxes()) do Watch(box) end
    pfUI.chat.WatchHistory = Watch
  end

  SkinEditBox(ChatFrameEditBox)
  for i = 1, NUM_CHAT_WINDOWS do
    local frame = _G["ChatFrame" .. i]
    SkinEditBox(frame and (frame.editBox or _G["ChatFrame" .. i .. "EditBox"]))
  end
  if FCF_OpenTemporaryWindow then
    hooksecurefunc("FCF_OpenTemporaryWindow", function()
      for _, name in ipairs(CHAT_FRAMES or {}) do
        local frame = _G[name]
        SkinEditBox(frame and frame.editBox)
      end
    end)
  end

  if C.chat.text.mouseover == "1" then
    for i=1, NUM_CHAT_WINDOWS do
      local frame = _G["ChatFrame" .. i]
      frame:SetScript("OnHyperlinkEnter", pfScript("OnHyperlinkEnter", function()
        local _, _, linktype = string.find(arg1, "^(.-):(.+)$")
        if linktype == "item" then
          GameTooltip:SetOwner(this, "ANCHOR_CURSOR")
          GameTooltip:SetHyperlink(arg1)
          GameTooltip:Show()
        end
      end))

      frame:SetScript("OnHyperlinkLeave", pfScript("OnHyperlinkLeave", function()
        GameTooltip:Hide()
      end))
    end
  end

  -- read and parse whisper color settings
  local cr, cg, cb, ca = GetStringColor(C.chat.global.whisper)
  cr, cg, cb = tonumber(cr), tonumber(cg), tonumber(cb)
  local wcol = rgbhex(cr, cg, cb)

  -- read and parse chat bracket settings
  local left = "|r" .. string.sub(C.chat.text.bracket, 1, 1)
  local right = string.sub(C.chat.text.bracket, 2, 2) .. "|r"

  -- read and parse chat time bracket settings
  local tleft = string.sub(C.chat.text.timebracket, 1, 1)
  local tright = string.sub(C.chat.text.timebracket, 2, 2)

  -- shorten chat channel indicators
  local default = " " .. "%s" .. "|r:" .. "\32"

  -- the channel's name in each line: short ([S], [G], [W]) or in full ([Say], [Guild], [Whisper]),
  -- Chat > Text > Channel Names. The full names are the game's own (translated) words.
  local fullnames = {
    S = _G.CHAT_MSG_SAY or "Say", Y = _G.CHAT_MSG_YELL or "Yell", G = _G.GUILD or "Guild",
    O = _G.CHAT_MSG_OFFICER or "Officer", P = _G.PARTY or "Party", PL = _G.CHAT_MSG_PARTY_LEADER or "Party Leader",
    R = _G.RAID or "Raid", RL = _G.RAID_LEADER or "Raid Leader", RW = _G.RAID_WARNING or "Raid Warning",
    BG = _G.BATTLEGROUND or "Battleground", BL = _G.CHAT_MSG_BATTLEGROUND_LEADER or "Battleground Leader",
    W = _G.WHISPER or "Whisper",
  }
  local longnames = C.chat.text.channelnames == "long"
  local function Name(short)
    return longnames and fullnames[short] or short
  end

  -- 1.14: the CHAT_*_GET strings belong to Blizzard's chat code and stay untouched (writing
  -- them taints it). The same short tags are put into each line by AddMessage below instead.
  -- [chat group of the sender link] = { { Blizzard string, pfUI tag }, ... }, most specific first
  local shorttags = {
    SAY = { { "CHAT_SAY_GET", left .. Name("S") .. right .. " " } },
    YELL = { { "CHAT_YELL_GET", left .. Name("Y") .. right .. " " } },
    GUILD = { { "CHAT_GUILD_GET", left .. Name("G") .. right .. " " } },
    OFFICER = { { "CHAT_OFFICER_GET", left .. Name("O") .. right .. " " } },
    PARTY = { { "CHAT_PARTY_LEADER_GET", left .. (longnames and Name("PL") or "P") .. right .. " " }, { "CHAT_PARTY_GET", left .. Name("P") .. right .. " " } },
    RAID = { { "CHAT_RAID_LEADER_GET", left .. Name("RL") .. right .. " " }, { "CHAT_RAID_GET", left .. Name("R") .. right .. " " } },
    RAID_WARNING = { { "CHAT_RAID_WARNING_GET", left .. Name("RW") .. right .. " " } },
    INSTANCE_CHAT = { { "CHAT_INSTANCE_CHAT_LEADER_GET", left .. Name("BL") .. right .. " " }, { "CHAT_INSTANCE_CHAT_GET", left .. Name("BG") .. right .. " " } },
    BATTLEGROUND = { { "CHAT_BATTLEGROUND_LEADER_GET", left .. Name("BL") .. right .. " " }, { "CHAT_BATTLEGROUND_GET", left .. Name("BG") .. right .. " " } },
  }
  if C.chat.global.whispermod == "1" then
    shorttags.WHISPER = { { "CHAT_WHISPER_INFORM_GET", "[" .. Name("W") .. "] " }, { "CHAT_WHISPER_GET", wcol .. "[" .. Name("W") .. "] " } }
  end
  for _, list in pairs(shorttags) do
    for _, entry in ipairs(list) do
      local fmt = _G[entry[1]]
      if type(fmt) == "string" then
        entry.prefix, entry.suffix = fmt:match("^(.-)%%s(.*)$")
      end
    end
  end

  -- [ ShortenChannelTag ]
  -- 1.14: rewrites "[Guild] Name: " (Blizzard's string around the sender link) into pfUI's
  -- short tag. The sender link carries the chat group: |Hplayer:name:lineID:group:target|h
  local function ShortenChannelTag(text, group)
    local list = group and shorttags[group]
    if not list then return text end
    local _, linkEnd = text:find("|Hplayer:[^|]*|h.-|h")
    if not linkEnd then return text end
    for _, entry in ipairs(list) do
      local prefix, suffix = entry.prefix, entry.suffix
      if prefix and text:sub(1, #prefix) == prefix and text:sub(linkEnd + 1, linkEnd + #suffix) == suffix then
        return entry[2] .. text:sub(#prefix + 1, linkEnd) .. "|r: " .. text:sub(linkEnd + #suffix + 1)
      end
    end
    return text
  end
  pfUI.chat.ShortenChannelTag = ShortenChannelTag

  if not pfUI_Compat114 then
  _G.CHAT_CHANNEL_GET = "%s" .. "|r:" .. "\32"
  _G.CHAT_GUILD_GET = left .. Name("G") .. right .. default
  _G.CHAT_OFFICER_GET = left .. Name("O") .. right .. default
  _G.CHAT_PARTY_GET = left .. Name("P") .. right .. default
  _G.CHAT_RAID_GET = left .. Name("R") .. right .. default
  _G.CHAT_RAID_LEADER_GET = left .. Name("RL") .. right .. default
  _G.CHAT_RAID_WARNING_GET = left .. Name("RW") .. right .. default
  _G.CHAT_BATTLEGROUND_GET = left .. Name("BG") .. right .. default
  _G.CHAT_BATTLEGROUND_LEADER_GET = left .. Name("BL") .. right .. default
  _G.CHAT_SAY_GET = left .. Name("S") .. right .. default
  _G.CHAT_YELL_GET = left .. Name("Y") .. right ..default

  if C.chat.global.whispermod == "1" then
    _G.CHAT_WHISPER_GET = wcol .. "[" .. Name("W") .. "]" .. default
    _G.CHAT_WHISPER_INFORM_GET = "[" .. Name("W") .. "]" .. default
  end
  end

  local r,g,b,a = GetStringColor(C.chat.text.timecolor)
  local timecolorhex = rgbhex(r,g,b,a)

  -- AddMessage puts the time between these at the start of each line
  local timestampStart = timecolorhex .. tleft
  local timestampEnd = tright .. "|r "

  -- [ StripTimestamp ]
  -- Returns a chat line without the timestamp AddMessage put before it.
  function pfUI.chat.StripTimestamp(text)
    if C.chat.text.time ~= "1" or text:sub(1, #timestampStart) ~= timestampStart then
      return text
    end
    local _, last = text:find(timestampEnd, #timestampStart + 1, true)
    return last and text:sub(last + 1) or text
  end

  local r,g,b = GetStringColor(C.chat.text.unknowncolor)
  local unknowncolorhex = rgbhex(r,g,b)

  -- the sender of the line AddMessage is reading, from its chat event
  local lineSender, lineSenderClass, lineSenderRace, lineSenderSex

  -- [ FormatPlayerLink ]
  -- The gsub callback for a player link: the name in its class colour, with
  -- the level and icons the settings ask for. Returns the link unchanged when
  -- there is nothing to add, as a Lua 5.0 callback that returns nil deletes
  -- the match. A name the chat frame already wrapped in a colour (the
  -- SetChatColorNameByClass option) is unwrapped first, so this colour
  -- replaces it and the level and icons still apply.
  local function FormatPlayerLink(link, name, shown)
    local real = strsplit(":", name)
    shown = shown:gsub("^|c%x%x%x%x%x%x%x%x(.-)|r$", "%1")
    if shown ~= real then return link end

    local color, icon = "", ""
    if C.chat.text.classcolor == "1" then
      local _, class, raceKey, sex
      if lineSenderClass and real == lineSender then
        class, raceKey, sex = lineSenderClass, lineSenderRace, lineSenderSex
      else
        _, class, _, raceKey, sex = C_PlayerCache.GetPlayerInfoByName(real)
      end
      if class then
        color = "|c" .. PFUI_CLASS_COLORS[class].colorStr
        if C.chat.text.factionicons == "1" then
          icon = GetFactionIcon(raceKey)
        end
        if C.chat.text.raceicons == "1" then
          icon = icon .. GetRaceIcon(raceKey, sex)
        end
      elseif C.chat.text.tintunknown == "1" then
        color = unknowncolorhex
      end
    end

    local suffix = ""
    local level = C.chat.text.playerlevel == "1" and GetPlayerLevel(real)
    if level then
      suffix = " " .. rgbhex(GetDifficultyColor(level)) .. level .. "|r"
    end

    if color == "" and suffix == "" then return link end
    -- (the colour is opened twice, before the link and inside it; 1.14 keeps colours on a stack, so
    -- it is closed twice too, or the closing bracket took the class colour and the opening one not)
    return left .. icon .. color .. "|Hplayer:" .. name .. "|h" .. color .. real .. "|h|r" .. (color ~= "" and "|r" or "") .. suffix .. right
  end

  -- the timestamp of the current second
  local stampTime, stamp

  -- the last chat line read and what it became. A line shown in several
  -- frames is read once: nothing in the result depends on the frame.
  local lastLineID, lastText, lastResult

  -- Passes every argument after the text on: GetMessageInfo returns them all,
  -- and a hook that drops some loses them for every frame after it.
  -- 1.14 has no GetCurrentChatEvent: without it lines simply carry no sender info
  local function NoChatEvent() end
  local GetChatEvent = _G.GetCurrentChatEvent or NoChatEvent

  local function ProcessMessage(frame, text, ...)
    if not text then return end

    -- skip chat parsing on combat log
    if frame.pfCombatLog then
      return frame:HookAddMessage(text, ...)
    end

    -- payload of the CHAT_MSG event printing this line; nil for lines
    -- that don't come from one (system text, addon output, history)
    local event, _, sender, _, _, _, _, _, _, _, _, lineID, guid = GetChatEvent()

    -- 1.14 has no GetCurrentChatEvent: the sender link names the sender, line and chat group
    local group
    if not event then
      local data = text:match("|Hplayer:([^|]*)|h")
      if data then
        local name, id, chatGroup = strsplit(":", data)
        sender, lineID, group = name, tonumber(id), chatGroup ~= "0" and chatGroup or nil
        event = group and ("CHAT_MSG_" .. group) or nil
      end
    end

    -- text emotes all have line 0
    if lineID and lineID ~= 0 and lineID == lastLineID and text == lastText then
      return frame:HookAddMessage(lastResult, ...)
    end
    local input = text

    -- Remove prat and chatter CLINKs
    if text:find("{CLINK:", 1, true) then
      text = gsub(text, "{CLINK:(%x+):([%d-]-:[%d-]-:[%d-]-:[%d-]-:[%d-]-:[%d-]-:[%d-]-:[%d-]-):([^}]-)}", "|c%1|Hitem:%2|h[%3]|h|r") -- tbc
      text = gsub(text, "{CLINK:(%x+):([%d-]-:[%d-]-:[%d-]-:[%d-]-):([^}]-)}", "|c%1|Hitem:%2|h[%3]|h|r") -- vanilla
      text = gsub(text, "{CLINK:item:(%x+):([%d-]-:[%d-]-:[%d-]-:[%d-]-:[%d-]-:[%d-]-:[%d-]-:[%d-]-):([^}]-)}", "|c%1|Hitem:%2|h[%3]|h|r")
      text = gsub(text, "{CLINK:enchant:(%x+):([%d-]-):([^}]-)}", "|c%1|Henchant:%2|h[%3]|h|r")
      text = gsub(text, "{CLINK:spell:(%x+):([%d-]-):([^}]-)}", "|c%1|Hspell:%2|h[%3]|h|r")
      text = gsub(text, "{CLINK:quest:(%x+):([%d-]-):([%d-]-):([^}]-)}", "|c%1|Hquest:%2:%3|h[%4]|h|r")
    end

    -- the server's appearance-collection line wraps a whole item link in a second, broken one:
    -- "|cff..|H" + "|cff..|Hitem:6084:..|h[Name]|h|r" + "|h[Name]|h|r". The client could not read the
    -- outer one and printed its code ("|H[Name][Name]"): the inner, real link is kept.
    if text:find("|H|c", 1, true) then
      text = gsub(text, "|c%x%x%x%x%x%x%x%x|H(|c%x%x%x%x%x%x%x%x|H[^|]+|h%b[]|h|r)|h%b[]|h|r", "%1")
    end
    -- (and a bare |H before the name twice: the item's link, or its name)
    if text:find("|H[", 1, true) then
      local function Repair(_, shown)
        local name = string.sub(shown, 2, -2)
        local _, link = GetItemInfo(name)
        return link or shown
      end
      text = gsub(text, "|H(%b[])|h(%b[])|h", Repair)
      text = gsub(text, "|H(%b[])(%b[])", Repair)
    end

    -- short channel tags (1.14, see ShortenChannelTag)
    if pfUI_Compat114 and group then
      text = ShortenChannelTag(text, group)
    end

    -- detect urls; every pattern needs a dot between name characters or a "://"
    if C.chat.text.detecturl == "1" and (text:find("[%w_-]%.[%w_-]") or text:find("://", 1, true)) then
      text = pfUI.chat:HandleLink(text)
    end

    -- display class colors and player levels if already indexed
    local classcolor = C.chat.text.classcolor == "1"
    if classcolor or C.chat.text.playerlevel == "1" then
      -- the engine name-queries a chat sender before the event fires,
      -- so the sender's GUID always resolves; other names in the text
      -- fall back to the name-keyed lookups
      lineSender, lineSenderClass, lineSenderRace, lineSenderSex = sender, nil, nil, nil
      if classcolor and guid and guid ~= "" then
        _, lineSenderClass, _, lineSenderRace, lineSenderSex = GetPlayerInfoByGUID(guid)
      end
      text = text:gsub("(|Hplayer:([^|]*)|h%[([^%]]*)%]|h)", FormatPlayerLink)
    end

    -- reduce channel name to number
    if C.chat.text.channelnumonly == "1" and event == "CHAT_MSG_CHANNEL" then
      text = string.gsub(text, "%[(%d+)%..-%] ", left .. "%1" .. right .. " ", 1)
    end

    -- detect the whisper prefix BEFORE prepending a timestamp; the timestamp
    -- pushes the whisper colour code off position 1 and the find below fails
    if C.chat.global.whispermod == "1" and string.find(text, wcol, 1) == 1 then
      -- patch incoming whisper string to match the colors, before the
      -- timestamp so it keeps the form StripTimestamp looks for
      text = string.gsub(text, "|r", "|r" .. wcol)
    end

    -- show timestamp in chat
    if C.chat.text.time == "1" then
      local now = time()
      if now ~= stampTime then
        stampTime, stamp = now, timestampStart .. date(C.chat.text.timeformat) .. timestampEnd
      end
      text = stamp .. text
    end

    lastLineID, lastText, lastResult = lineID, input, text
    frame:HookAddMessage(text, ...)
  end

  -- whatever goes wrong while a line is processed, the line is still shown (and the error reported once)
  local reported
  local function AddMessage(frame, text, ...)
    if not text then return end
    local ok, err = pcall(ProcessMessage, frame, text, ...)
    if not ok then
      if not reported then
        reported = true
        frame:HookAddMessage("|cffff9900pfUI chat hook error:|r " .. tostring(err))
      end
      return frame:HookAddMessage(text, ...)
    end
  end

  -- [ Chat History ]
  -- The newest lines of each chat frame, kept per character and written back
  -- at login, newest first and dimmed. They are read from the frames when
  -- leaving the world, which logout and reload both do before the saved
  -- variables are written.
  local HISTORY_LINES = 30

  local function GetChatHistory()
    local realm, player = GetRealmName(), UnitName("player")
    pfUI_cache["chathistory"] = pfUI_cache["chathistory"] or {}
    pfUI_cache["chathistory"][realm] = pfUI_cache["chathistory"][realm] or {}
    pfUI_cache["chathistory"][realm][player] = pfUI_cache["chathistory"][realm][player] or {}
    return pfUI_cache["chathistory"][realm][player]
  end

  -- a line dimmed in its colour, which also comes back after every |r in it
  -- (a line added without a colour is white)
  local function DimHistoryLine(text, r, g, b)
    r, g, b = r or 1, g or 1, b or 1
    local color = rgbhex(r*.5+.2, g*.5+.2, b*.5+.2)
    return color .. text:gsub("|r", "|r" .. color)
  end

  local function SaveChatHistory()
    local history = GetChatHistory()
    for i=1, NUM_CHAT_WINDOWS do
      local frame = _G["ChatFrame"..i]
      if not frame.pfCombatLog then
        local lines = {}
        local num = frame:GetNumMessages()
        for index = num, math.max(1, num - HISTORY_LINES + 1), -1 do
          local text, r, g, b, _, restored = frame:GetMessageInfo(index)
          -- lines written back from the history are dimmed already
          if not restored then
            -- an incoming whisper is in the whisper colour, not its own
            if C.chat.global.whispermod == "1" and pfUI.chat.StripTimestamp(text):sub(1, #wcol) == wcol then
              text, r, g, b = text:gsub(wcol, ""), cr, cg, cb
            end
            text = DimHistoryLine(text, r, g, b)
          end
          table.insert(lines, text)
        end
        history[i] = lines
      end
    end
  end

  if C.chat.text.history == "1" then
    pfUI.events:RegisterFrameEventAndCallback("PLAYER_LEAVING_WORLD", SaveChatHistory)
  end

  for i=1,NUM_CHAT_WINDOWS do
    if C.chat.global.maxlines ~= "128" then
      _G["ChatFrame"..i]:SetMaxLines(tonumber(C.chat.global.maxlines) or 128)
    end

    if not _G["ChatFrame"..i].HookAddMessage then
      if C.chat.text.history == "1" and _G["ChatFrame"..i].BackFillMessage then
        -- write history to chat, newest first, above the lines already there;
        -- after the colour come the id slot and the mark SaveChatHistory reads
        for _, msg in ipairs(GetChatHistory()[i] or {}) do
          _G["ChatFrame"..i]:BackFillMessage(msg, .7,.7,.7, nil, true)
        end
      end

      -- add chat parse hooks
      _G["ChatFrame"..i].HookAddMessage = _G["ChatFrame"..i].AddMessage
      _G["ChatFrame"..i].AddMessage = AddMessage
    end
  end

  -- create playerlinks on shift-click
  -- (1.14: SetItemRef is Blizzard's; replacing it taints every chat link. The game inserts the plain
  -- name into the edit box; a hook run after it turns that name into "[Name]" in the colour the
  -- clicked line showed it in, a player link like 1.12's.)
  if C.chat.text.playerlinks == "1" and pfUI_Compat114 then
    local function ShiftClickName(_, link, text)
      if type(link) ~= "string" or strsub(link, 1, 7) ~= "player:" or not IsModifiedClick("CHATLINK") then return end
      local box = ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
      if not box then return end
      local name = strsplit(":", strsub(link, 8))
      if not name or name == "" then return end
      local typed, at = box:GetText() or "", box:GetCursorPosition()
      -- (the game's insert: the name, or the name without its realm, right before the cursor)
      local short = strsplit("-", name)
      local plain
      for _, n in ipairs({ name, short }) do
        if strsub(typed, at - strlen(n) + 1, at) == n then plain = n break end
      end
      if not plain then return end
      local color = type(text) == "string" and string.match(text, "|c(%x%x%x%x%x%x%x%x)") or "ffffffff"
      local linked = "|c" .. color .. "|Hplayer:" .. name .. "|h[" .. plain .. "]|h|r"
      box:SetText(strsub(typed, 1, at - strlen(plain)) .. linked .. strsub(typed, at + 1))
      box:SetCursorPosition(at - strlen(plain) + strlen(linked))
    end
    -- (after each chat window's own link click: the game's SetItemRef has run and inserted the name)
    for i = 1, NUM_CHAT_WINDOWS do
      local frame = _G["ChatFrame" .. i]
      if frame then frame:HookScript("OnHyperlinkClick", pfScript("OnHyperlinkClick", ShiftClickName)) end
    end
  end
  if C.chat.text.playerlinks == "1" and not pfUI_Compat114 then
    local pfHookSetItemRef = SetItemRef
    _G.SetItemRef = function(link, text, button)
      if ( strsub(link, 1, 6) == "player" ) then
        local name = strsub(link, 8)
        if ( name and (strlen(name) > 0) ) then
          local name, _ = strsplit(":", name)
          name = gsub(name, "([^%s]*)%s+([^%s]*)%s+([^%s]*)", "%3")
          name = gsub(name, "([^%s]*)%s+([^%s]*)", "%2")
          if IsShiftKeyDown() and ChatFrameEditBox:IsVisible() then
            ChatFrameEditBox:Insert("|cffffffff|Hplayer:"..name.."|h["..name.."]|h|r")
            return
          end
        end
      end
      pfHookSetItemRef(link, text, button)
    end
  end
end)
