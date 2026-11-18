pfUI:RegisterSkin("Quest Log", function ()
  local rawborder, border = GetBorderSize()
  local bpad = rawborder > 1 and border - GetPerfectPixel() or GetPerfectPixel()

  -- 1.12: a taller log with 22 rows and 20 watched quests. On 1.14 both are Blizzard globals
  -- read by QuestLog_Update / the watch code; changing them would taint the quest log, so the
  -- log keeps Blizzard's 6 rows there (pfUI-styled).
  if not pfUI_Compat114 then
    _G.QUESTS_DISPLAYED = 22
    _G.MAX_WATCHABLE_QUESTS = 20 -- TODO
  end
  -- rows pfUI shows; on 1.14 rows 7-22 are filled by pfUI after Blizzard's QuestLog_Update
  local ROWS = 22
  local BLIZZROWS = pfUI_Compat114 and QUESTS_DISPLAYED or ROWS

  -- 1.14: rows past Blizzard's QUESTS_DISPLAYED, the same way QuestLog_Update fills its own
  local function FillExtraRows()
    local numEntries = GetNumQuestLogEntries()
    FauxScrollFrame_Update(QuestLogListScrollFrame, numEntries, ROWS, QUESTLOG_QUEST_HEIGHT, nil, nil, nil, QuestLogHighlightFrame, 293, 316)
    local offset = FauxScrollFrame_GetOffset(QuestLogListScrollFrame)
    local selected = QuestLogFrame.selectedButtonID and GetQuestLogSelection()
    for i = BLIZZROWS + 1, ROWS do
      local index = i + offset
      local title = _G["QuestLogTitle"..i]
      local tag = _G["QuestLogTitle"..i.."Tag"]
      local mates = _G["QuestLogTitle"..i.."GroupMates"]
      local check = _G["QuestLogTitle"..i.."Check"]
      local highlight = _G["QuestLogTitle"..i.."Highlight"]
      if title and index <= numEntries then
        local text, level, questTag, isHeader, isCollapsed, isComplete = GetQuestLogTitle(index)
        if isHeader then
          title:SetText(text or "")
          title:SetNormalTexture(isCollapsed and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
          if highlight then highlight:SetTexture("Interface\\Buttons\\UI-PlusButton-Hilight") end
          if mates then mates:SetText("") end
          if check then check:Hide() end
        else
          title:SetText("  " .. (text or ""))
          title:SetNormalTexture("")
          if highlight then highlight:SetTexture("") end
          local onQuest = 0
          for j = 1, GetNumSubgroupMembers() do
            if IsUnitOnQuest(index, "party"..j) then onQuest = onQuest + 1 end
          end
          if mates then mates:SetText(onQuest > 0 and ("[" .. onQuest .. "]") or "") end
          if check then check:SetShown(IsQuestWatched(index) and true or false) end
        end
        title.isHeader = isHeader
        if isComplete and isComplete < 0 then questTag = FAILED elseif isComplete and isComplete > 0 then questTag = COMPLETE end
        if tag then tag:SetText(questTag and ("(" .. questTag .. ")") or "") end
        local color = isHeader and QuestDifficultyColors["header"] or GetQuestDifficultyColor(level)
        title:SetNormalFontObject(color.font)
        if tag then tag:SetTextColor(color.r, color.g, color.b) end
        if mates then mates:SetTextColor(color.r, color.g, color.b) end
        title.r, title.g, title.b = color.r, color.g, color.b
        title:Show()
        if selected and selected == index then
          QuestLogSkillHighlight:SetVertexColor(color.r, color.g, color.b)
          QuestLogHighlightFrame:SetPoint("TOPLEFT", title, "TOPLEFT", 0, 0)
          QuestLogHighlightFrame:Show()
          title:LockHighlight()
        else
          title:UnlockHighlight()
        end
      elseif title then
        title:Hide()
      end
    end
  end

  do -- quest log frame
    QuestLogQuestCount:ClearAllPoints()
    QuestLogQuestCount:SetPoint("TOPRIGHT", -10, -30)

    -- let the panel manager anchor this doublewide panel at 10, -114
    -- (1.14: through the frame's own layout attributes, Blizzard's SetUIPanelAttribute;
    -- writing into UIPanelWindows would put addon values into Blizzard's panel table)
    if pfUI_Compat114 and SetUIPanelAttribute then
      SetUIPanelAttribute(QuestLogFrame, "xoffset", 10)
      SetUIPanelAttribute(QuestLogFrame, "yoffset", -10)
    else
      UIPanelWindows["QuestLogFrame"].xoffset = 10
      UIPanelWindows["QuestLogFrame"].yoffset = -10
    end

    -- match the 430px height and top edge of the other skinned panels
    QuestLogFrame:SetSize(676, 430)
    QuestLogFrame:DisableDrawLayer("BACKGROUND")

    StripTextures(QuestLogFrame, true)
    CreateBackdrop(QuestLogFrame, nil, nil, .75)
    CreateBackdropShadow(QuestLogFrame)

    EnableMovable(QuestLogFrame)

    QuestLogTitleText:ClearAllPoints()
    QuestLogTitleText:SetPoint("TOP", 0, -10)
    SkinCloseButton(QuestLogFrameCloseButton, QuestLogFrame, -6, -6)

    QuestLogNoQuestsText:ClearAllPoints()
    QuestLogNoQuestsText:SetPoint("TOP", QuestLogFrame, 0, -100)

    local QuestLogFrameLevelsCheckButton = CreateFrame("CheckButton", "QuestLogFrameLevelsCheckButton", QuestLogFrame, "UICheckButtonTemplate")
    QuestLogFrameLevelsCheckButton:SetChecked(C.questlog.showQuestLevels == "1" and true or nil)
    QuestLogFrameLevelsCheckButton:SetPoint("LEFT", QuestLogCollapseAllButton, "RIGHT", 0, 1)
    QuestLogFrameLevelsCheckButton:SetScript("OnClick", pfScript("OnClick", function()
      C.questlog.showQuestLevels = C.questlog.showQuestLevels == "1" and "0" or "1"

      -- also update pfQuest's config
      if pfQuest_config and pfQuestConfig and pfQuestConfig.UpdateConfigEntries then
        pfQuest_config["questloglevel"] = C.questlog.showQuestLevels
        pfQuestConfig:UpdateConfigEntries()
      end

      QuestLog_Update()
    end))
    SkinCheckbox(QuestLogFrameLevelsCheckButton, 23)
    QuestLogFrameLevelsCheckButtonText:SetText(T["Quest Levels"])

    CreateBackdrop(QuestLogTrack)
    QuestLogTrack:SetSize(8, 8)
    QuestLogTrack:ClearAllPoints()
    QuestLogTrack:SetPoint("RIGHT", QuestLogQuestCount, "LEFT", -5, 0)

    StripTextures(QuestLogTrack)
    QuestLogTrackTracking:SetColorTexture(.8,.8,.8,1)
    QuestLogTrackTitle:Hide()

    SkinButton(QuestLogFrameAbandonButton)
    QuestLogFrameAbandonButton:ClearAllPoints()
    QuestLogFrameAbandonButton:SetPoint("BOTTOMLEFT", QuestLogFrame, "BOTTOMLEFT", 5, 5)
    QuestLogFrameAbandonButton:SetWidth(98)

    SkinButton(QuestFramePushQuestButton)
    QuestFramePushQuestButton:ClearAllPoints()
    QuestFramePushQuestButton:SetPoint("LEFT", QuestLogFrameAbandonButton, "RIGHT", 5, 0)
    QuestFramePushQuestButton:SetWidth(98)

    SkinButton(QuestFrameExitButton)
    QuestFrameExitButton:ClearAllPoints()
    QuestFrameExitButton:SetPoint("LEFT", QuestFramePushQuestButton, "RIGHT", 5, 0)
    QuestFrameExitButton:SetWidth(99)

    local QuestLogFrameExpandButton = CreateFrame("Button", "QuestLogFrameExpandButton", QuestLogFrame, "UIPanelButtonTemplate")
    SkinArrowButton(QuestLogFrameExpandButton, "LEFT", 21)
    SetAllPointsOffset(QuestLogFrameExpandButton.icon, QuestLogFrameExpandButton, 6)
    QuestLogFrameExpandButton:SetPoint("LEFT", QuestFrameExitButton, "RIGHT", 5, 0)
    QuestLogFrameExpandButton:SetScript("OnClick", pfScript("OnClick", function()
      if QuestLogDetailScrollFrame:IsShown() then
        QuestLogDetailScrollFrame:Hide()
        QuestLogDetailScrollFrame.hidden = true
      else
        QuestLogDetailScrollFrame:Show()
        QuestLogDetailScrollFrame.hidden = nil
      end
    end))

    QuestLogDetailScrollFrame:HookScript("OnHide", pfScript("OnHide", function()
      SkinArrowButton(QuestLogFrameExpandButton, "RIGHT", 21)
      QuestLogDetailScrollFrame:Hide()
      QuestLogFrame:SetWidth(340)
    end))

    QuestLogDetailScrollFrame:HookScript("OnShow", pfScript("OnShow", function()
      SkinArrowButton(QuestLogFrameExpandButton, "LEFT", 21)
      QuestLogDetailScrollFrame:Show()
      QuestLogFrame:SetWidth(676)
      QuestLog_UpdateQuestDetails()
    end))

    StripTextures(EmptyQuestLogFrame)
    EmptyQuestLogFrame:SetScript("OnShow", pfScript("OnShow", function()
      -- trigger hide events
      if QuestLogDetailScrollFrame:IsShown() then
        QuestLogDetailScrollFrame:Hide()
      else
        QuestLogDetailScrollFrame:GetScript("OnHide")()
      end
      QuestLogFrameExpandButton:Disable()
    end))

    EmptyQuestLogFrame:SetScript("OnHide", pfScript("OnHide", function()
      QuestLogFrameExpandButton:Enable()
    end))
  end

  do -- left pane
    StripTextures(QuestLogListScrollFrame)
    SkinScrollbar(QuestLogListScrollFrameScrollBar)
    StripTextures(QuestLogExpandButtonFrame) -- ?
    StripTextures(QuestLogCollapseAllButton)
    SkinCollapseButton(QuestLogCollapseAllButton, true)

    -- collapse buttons
    QuestLogCollapseAllButton:ClearAllPoints()
    QuestLogCollapseAllButton:SetPoint("BOTTOMLEFT", QuestLogTitle1, "TOPLEFT", -6, 4)
    for i = 1, BLIZZROWS do SkinCollapseButton(_G["QuestLogTitle"..i]) end

    -- quest list backdrop
    local backdrop = CreateFrame("Frame", nil, QuestLogFrame)
    CreateBackdrop(backdrop, nil, nil, .75)
    backdrop.backdrop:SetPoint("TOPLEFT", QuestLogListScrollFrame, "TOPLEFT", -5, 5)
    backdrop.backdrop:SetPoint("BOTTOMRIGHT", QuestLogListScrollFrame, "BOTTOMRIGHT", 26, -5)

    QuestLogTitle1:ClearAllPoints()
    QuestLogTitle1:SetPoint("TOPLEFT", QuestLogListScrollFrame, "TOPLEFT", 0, 0)

    -- add additional scroll entries
    for i = 7, ROWS do
      local b = _G["QuestLogTitle"..i] or CreateFrame("Button", "QuestLogTitle"..i, QuestLogFrame, "QuestLogTitleButtonTemplate")
      b:SetID(i)
      b:SetPoint("TOPLEFT", _G["QuestLogTitle"..(i-1)], "BOTTOMLEFT", 0, 1)
      SkinCollapseButton(_G["QuestLogTitle"..i])
    end

    QuestLogListScrollFrame:SetPoint("TOPLEFT", 10, -54)
    QuestLogListScrollFrame:SetHeight(340)

    hooksecurefunc("QuestLog_Update", function()
      if pfUI_Compat114 then FillExtraRows() end
      local numEntries = GetNumQuestLogEntries()
      local questIndex, text, level, questTag, isHeader

      if QuestLogDetailScrollFrame.hidden then
        QuestLogDetailScrollFrame:Hide()
      end

      for i=1, ROWS do
        -- update tracked quest marks
        _G["QuestLogTitle"..i.."Check"]:ClearAllPoints()
        _G["QuestLogTitle"..i.."Check"]:SetPoint("RIGHT", _G["QuestLogTitle"..i], "LEFT", 24, 0)

        -- update quest level
        if C.questlog.showQuestLevels == "1" then
          questIndex = i + FauxScrollFrame_GetOffset(QuestLogListScrollFrame)
          if questIndex <= numEntries then
            text, level, questTag, isHeader = GetQuestLogTitle(questIndex)
            if not isHeader then
              _G["QuestLogTitle"..i]:SetText(" ".."["..(questTag and level.."+" or level).."] "..text)
            end
          end
        end
      end
    end)
  end

  do -- right pane
    StripTextures(QuestLogDetailScrollFrame)
    SkinScrollbar(QuestLogDetailScrollFrameScrollBar)



    QuestLogDetailScrollFrame:ClearAllPoints()
    QuestLogDetailScrollFrame:SetPoint("TOPLEFT", QuestLogListScrollFrame, "TOPRIGHT", 35, 0)
    QuestLogDetailScrollFrame:SetHeight(366)
    QuestLogDetailScrollChildFrame:SetHeight(366)

    local bg = QuestLogDetailScrollFrame:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetTexCoord(.1,1,0,1)
    bg:SetTexture("Interface\\Stationery\\StationeryTest1")
    -- dark pages (pfUI-DQB): a dark detail page, its texts white and titles gold after every
    -- update Blizzard makes (a hook)
    -- (read on every update: the option needs no reload)
    local function Recolor()
      if DarkPages("dialogs") then
        bg:SetColorTexture(0, 0, 0, .5)
        SetPageTexts(QuestLogDetailScrollChildFrame)
      else
        bg:SetTexture("Interface\\Stationery\\StationeryTest1")
      end
    end
    hooksecurefunc("QuestLog_UpdateQuestDetails", Recolor)
    Recolor()

    -- quest log backdrop
    CreateBackdrop(QuestLogDetailScrollFrame, nil, nil, .75)
    QuestLogDetailScrollFrame.backdrop:SetPoint("TOPLEFT", -5, 5)
    QuestLogDetailScrollFrame.backdrop:SetPoint("BOTTOMRIGHT", 26, -5)

    -- skin item buttons
    for i = 1, MAX_NUM_ITEMS do
      local name = "QuestLogItem" .. i
      local item = _G[name]
      local icon = _G[name.."IconTexture"]
      local count = _G[name.."Count"]
      local title = _G[name.."Name"]

      local xsize = item:GetWidth() -12
      local ysize = item:GetHeight() -12

      item:SetWidth(xsize)
      StripTextures(item)
      CreateBackdrop(item, nil, nil, .75)
      SetAllPointsOffset(item.backdrop, item, 4)
      SetHighlight(item)

      icon:SetSize(ysize, ysize)
      icon:ClearAllPoints()
      icon:SetPoint("LEFT", 6, 0)
      icon:SetTexCoord(.08, .92, .08, .92)
      icon:SetParent(item.backdrop)
      icon:SetDrawLayer("OVERLAY")

      count:SetParent(item.backdrop)
      count:SetDrawLayer("OVERLAY")

      title:SetParent(item.backdrop)
      title:SetDrawLayer("OVERLAY")
    end
  end
end)
