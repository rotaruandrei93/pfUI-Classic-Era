-- Turtle-based servers don't always close the quest window after the reward was taken: it stayed
-- on the reward page of a quest that is gone, Complete Quest and Cancel then did nothing (the
-- server has nothing to answer), only the X closed it. Sometimes they also send the reward page
-- once more. The window is closed when the game says "<quest> completed." for the quest just turned
-- in, and when its reward page comes back within a few seconds. Not a skin: it runs with the
-- skins off too.
do
  -- (this file's top level runs outside pfUI's environment: its script wrapper comes from compat)
  local pfScript = pfUI_Compat114 and pfUI_Compat114.WrapScript or function(_, fn) return fn end
  local turnedIn, turnedInAt
  local done = ERR_QUEST_COMPLETE_S and string.gsub(ERR_QUEST_COMPLETE_S, "%%s", "(.+)")

  local function CloseTurnedIn()
    if not QuestFrame or not QuestFrame:IsShown() then return end
    if not GetTitleText or GetTitleText() ~= turnedIn then return end
    turnedIn = nil
    if pfUI.api and pfUI.api.AfterCombat then
      pfUI.api.AfterCombat("CloseTurnedInQuest", function()
        if QuestFrame:IsShown() then HideUIPanel(QuestFrame) end
      end)
    else
      HideUIPanel(QuestFrame)
    end
  end

  hooksecurefunc("GetQuestReward", function()
    turnedIn, turnedInAt = GetTitleText and GetTitleText(), GetTime()
  end)
  local watch = CreateFrame("Frame")
  watch:RegisterEvent("QUEST_COMPLETE")
  watch:RegisterEvent("CHAT_MSG_SYSTEM")
  watch:SetScript("OnEvent", pfScript("OnEvent", function()
    if not turnedIn or GetTime() - turnedInAt > 5 then return end
    if event == "CHAT_MSG_SYSTEM" then
      local _, _, title = string.find(arg1 or "", "^" .. (done or "\001") .. "$")
      if title ~= turnedIn then return end
    end
    CloseTurnedIn()
  end))
end

pfUI:RegisterSkin("Gossip and Quest", function ()
  -- 1.14 layout: every piece is looked up by name and skipped when the client does not
  -- have it, so a renamed frame costs one detail instead of the whole skin.
  local function G(name) return name and _G[name] or nil end
  -- (calls go straight through: errors are reported, not swallowed)
  local function try(func, ...)
    func(...)
    return true
  end

  local frames = {'Quest', 'Gossip'}
  local panels = {'Greeting', 'Detail', 'Progress', 'Reward'}

  for _, name in pairs({
    "QuestFrameGreetingGoodbyeButton", "GossipFrameGreetingGoodbyeButton",
    "QuestFrameDeclineButton", "QuestFrameAcceptButton",
    "QuestFrameGoodbyeButton", "QuestFrameCompleteButton",
    "QuestFrameCancelButton", "QuestFrameCompleteQuestButton",
  }) do
    local button = G(name)
    if button then try(SkinButton, button) end
  end

  do -- quest gossip
    if G("QuestGreetingScrollChildFrame") then try(StripTextures, QuestGreetingScrollChildFrame) end

    -- 1.12 titles; 1.14 builds the quest text with the QuestInfo templates instead
    if G("QuestTitleText") then QuestTitleText:SetPoint("TOPLEFT", 10, -10) end
    if G("QuestProgressTitleText") then QuestProgressTitleText:SetPoint("TOPLEFT", 10, -10) end

    -- reward choice highlight
    local parent = G("QuestRewardScrollChildFrame")
    if G("QuestRewardItemHighlight") and parent and G("QuestRewardItem_OnClick") then
      try(StripTextures, QuestRewardItemHighlight)
      local highlight = CreateFrame("Frame", nil, parent)
      local bg = highlight:CreateTexture(nil, "OVERLAY")
      bg:SetColorTexture(1,1,1,.2)
      bg:SetAllPoints()

      if G("QuestFrameItems_Update") then
        hooksecurefunc("QuestFrameItems_Update", function() highlight:Hide() end)
      end

      hooksecurefunc("QuestRewardItem_OnClick", function(self)
        local button = self or this
        if button and button.type == "choice" and button.backdrop then
          highlight:SetAllPoints(button.backdrop)
          highlight:Show()
        end
      end)
    end

    local function SkinItem(name)
      local item = G(name)
      if not item or item.pfSkinned then return end
      item.pfSkinned = true
      local icon = G(name.."IconTexture") or item.Icon
      local count = G(name.."Count") or item.Count
      local title = G(name.."Name") or item.Name

      local xsize = item:GetWidth() - 12
      local ysize = item:GetHeight() - 12

      item:SetWidth(xsize)
      StripTextures(item)
      CreateBackdrop(item, nil, nil, .75)
      SetAllPointsOffset(item.backdrop, item, 4)
      SetHighlight(item)

      if icon then
        icon:SetWidth(ysize)
        icon:SetHeight(ysize)
        icon:ClearAllPoints()
        icon:SetPoint("LEFT", 6, 0)
        icon:SetTexCoord(.08, .92, .08, .92)
        icon:SetParent(item.backdrop)
        icon:SetDrawLayer("OVERLAY")
      end

      if count then
        count:SetParent(item.backdrop)
        count:SetDrawLayer("OVERLAY")
      end

      if title then
        title:SetParent(item.backdrop)
        title:SetDrawLayer("OVERLAY")
      end
    end

    for _, name in pairs({ "QuestProgressItem", "QuestDetailItem", "QuestRewardItem" }) do
      for i = 1, 10 do try(SkinItem, name .. i) end
    end
  end

  -- dark pages (pfUI-DQB): the page behind the text dark, every text white, titles gold, right
  -- after Blizzard colors them for the parchment (hooks only). Read each time a window shows, so
  -- the option needs no reload.
  local STATIONERY = "Interface\\Stationery\\StationeryTest1"
  local pageBackgrounds, pageMaterial = {}, {}
  local function ApplyPage(bg)
    if DarkPages("dialogs") then
      bg:SetColorTexture(0, 0, 0, .25)
    else
      bg:SetTexture(pageMaterial[bg] or STATIONERY)
    end
  end
  local pages = { "QuestGreetingScrollChildFrame", "QuestDetailScrollChildFrame", "QuestProgressScrollChildFrame",
    "QuestRewardScrollChildFrame", "GossipGreetingScrollChildFrame", "QuestFrameGreetingPanel",
    "QuestFrameDetailPanel", "QuestFrameProgressPanel", "QuestFrameRewardPanel", "GossipFrameGreetingPanel" }
  local function Recolor()
    for _, bg in pairs(pageBackgrounds) do ApplyPage(bg) end
    if not DarkPages("dialogs") then return end
    for _, name in pairs(pages) do if G(name) then SetPageTexts(G(name)) end end
    if G("QuestFrameNpcNameText") then SetPageText(QuestFrameNpcNameText) end
    if G("GossipFrameNpcNameText") then SetPageText(GossipFrameNpcNameText) end
    -- quest and gossip lines: the game writes quest names in black ink (NORMAL_QUEST_DISPLAY,
    -- "|cff000000%s|r"), which a text colour cannot change and a dark page hides: the ink goes white
    for _, prefix in pairs({ "GossipTitleButton", "QuestTitleButton" }) do
      for i = 1, 32 do
        local button = G(prefix .. i)
        if not button then break end
        local text = button:IsShown() and button:GetText()
        if text and string.find(text, "|cff000000", 1, true) then
          button:SetText((string.gsub(text, "|cff000000", "|cffffffff")))
        end
      end
    end
  end
  for _, fn in pairs({ "QuestInfo_Display", "QuestFrameItems_Update", "GossipFrameUpdate",
    "QuestFrameGreetingPanel_OnShow", "QuestFrameDetailPanel_OnShow", "QuestFrameProgressPanel_OnShow",
    "QuestFrameRewardPanel_OnShow" }) do
    if G(fn) then hooksecurefunc(fn, Recolor) end
  end
  -- (each page too: the game's XML calls a panel's OnShow function directly, so a hook on its global
  -- name is not reached when only a page changes -- Cancel back to the greeting left it in the
  -- parchment's dark ink on the dark page)
  for _, name in pairs({ "QuestFrame", "GossipFrame", "QuestFrameGreetingPanel", "QuestFrameDetailPanel",
    "QuestFrameProgressPanel", "QuestFrameRewardPanel", "GossipFrameGreetingPanel" }) do
    if G(name) then G(name):HookScript("OnShow", pfScript("OnShow", Recolor)) end
  end

  -- the dot beside a quest or gossip line: the game puts it at the line's top left, sized for its own
  -- font, so beside pfUI's font it hung below the text; centred on the text's first line instead
  for _, prefix in pairs({ "QuestTitleButton", "GossipTitleButton" }) do
    for i = 1, 32 do
      local button = G(prefix .. i)
      if not button then break end
      local icon = G(prefix .. i .. "QuestIcon") or G(prefix .. i .. "GossipIcon")
      local text = button.GetFontString and button:GetFontString()
      if icon and text then
        local _, size = text:GetFont()
        icon:ClearAllPoints()
        icon:SetPoint("CENTER", text, "TOPLEFT", -10, -(size or 12) / 2)
      end
    end
  end

  for _, f in pairs(frames) do
    local frameName = f
    local frame = G(frameName.."Frame")
    if frame then
      local fname = frame:GetName()
      local NPCName = G(fname.."NpcNameText")
      CreateBackdrop(frame, nil, nil, .75)
      CreateBackdropShadow(frame)

      frame.backdrop:SetPoint("TOPLEFT", 12, -18)
      frame.backdrop:SetPoint("BOTTOMRIGHT", -28, 66)
      frame:SetHitRectInsets(12,28,18,66)
      try(EnableMovable, frame)

      local close = G(fname..'CloseButton') or frame.CloseButton
      if close then try(SkinCloseButton, close, frame.backdrop, -6, -6) end

      local portrait = G(fname..'Portrait') or frame.portrait
      if portrait then portrait:Hide() end

      if NPCName then
        NPCName:ClearAllPoints()
        NPCName:SetPoint("TOP", frame.backdrop, "TOP", 0, -10)
      end

      for _, v in pairs(panels) do
        local panel = v
        if frameName == 'Gossip' and panel ~= 'Greeting' then break end

        local pname = fname..panel.."Panel"
        if G(pname) then try(StripTextures, G(pname)) end

        local scroll = G(frameName..panel.."ScrollFrame")
        if scroll then
          scroll:SetHeight(330)
          local bar = G(scroll:GetName().."ScrollBar") or scroll.ScrollBar
          if bar then try(SkinScrollbar, bar) end
          -- (1.14: the box sits a few pixels outside the text, not on it)
          if pfUI_Compat114 then
            CreateBackdrop(scroll, nil, nil, .75)
            scroll.backdrop:ClearAllPoints()
            scroll.backdrop:SetPoint("TOPLEFT", scroll, "TOPLEFT", -6, 6)
            scroll.backdrop:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT", 3, -6)
          else
            CreateBackdrop(scroll, nil, true, .75)
          end

          local bg = scroll:CreateTexture(nil, "BACKGROUND")
          bg:SetAllPoints()
          bg:SetTexCoord(.1,1,0,1)
          pageBackgrounds[#pageBackgrounds + 1] = bg
          ApplyPage(bg)

          -- material backgrounds are redirected to the one texture behind the text (with dark
          -- pages the page stays dark whatever the material). Hooks on Blizzard's material
          -- changes (replaced methods would taint the quest code); the corners stay invisible.
          local topleft = G(pname.."MaterialTopLeft")
          if topleft and topleft.SetTexture then
            Reapply(topleft, "SetTexture", function(self, texture)
              if texture then pageMaterial[bg] = texture end
              ApplyPage(bg)
              self:SetAlpha(0)
            end)
            Reapply(topleft, "Hide", function()
              pageMaterial[bg] = nil
              ApplyPage(bg)
            end)
          end

          for _, corner in pairs({ "TopLeft", "TopRight", "BotLeft", "BotRight" }) do
            local material = G(pname.."Material"..corner)
            if material and material.SetAlpha then
              material:SetAlpha(0)
            end
          end
        end
      end
    end
  end
end)
