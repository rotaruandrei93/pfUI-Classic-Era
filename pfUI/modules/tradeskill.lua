pfUI:RegisterModule("tradeskill", function ()
  -- RavenCraft hands some professions (First Aid) a first entry with no name and no type where the
  -- game expects its header. The game's TradeSkillFrame_Update takes it for a recipe without a
  -- name and stops filling the list there: the recipes never showed, and Create All, which reads
  -- the count that update sets further on, raised "SetNumber(number)". Nothing of the game's is
  -- replaced: after its update, the rows it left are filled here the way it fills them (the
  -- nameless entry as a header named after the profession), and Create All is turned off while the
  -- game has no count for it (the count box and Create still work).
  if not _G.GetTradeSkillInfo then return end

  local function Fill()
    local list = _G.TradeSkillListScrollFrame
    local rows = _G.TRADE_SKILLS_DISPLAYED or 8
    if not list or not TradeSkillFrame or not TradeSkillFrame:IsShown() then return end
    local num = GetNumTradeSkills()
    local offset = FauxScrollFrame_GetOffset(list)

    -- (a row the nameless header used before is clickable again once it shows something else)
    for i = 1, rows do
      local button = _G["TradeSkillSkill" .. i]
      if button and not button:IsEnabled() then button:Enable() end
    end

    -- only where the game gave up: a visible entry with neither name nor type
    local broken
    for i = 1, rows do
      local index = i + offset
      if index > num then break end
      local name, kind = GetTradeSkillInfo(index)
      if not name and kind ~= "header" then broken = i break end
    end

    if broken then
      local selected = GetTradeSkillSelectionIndex()
      for i = broken, rows do
        local index = i + offset
        local button = _G["TradeSkillSkill" .. i]
        local highlight = _G["TradeSkillSkill" .. i .. "Highlight"]
        if button and index <= num then
          local name, kind, available = GetTradeSkillInfo(index)
          button:SetWidth(list:IsVisible() and 293 or 323)
          button:SetID(index)
          button:Show()
          button:SetNormalTexture("")
          if highlight then highlight:SetTexture("") end
          if not name then
            -- the nameless header: the profession's name, not clickable (it can't be collapsed)
            local color = TradeSkillTypeColor and TradeSkillTypeColor.header
            if color then button:SetNormalFontObject(color.font) end
            button:SetText(GetTradeSkillLine() or "")
            button:Disable()
            button:UnlockHighlight()
          else
            local color = TradeSkillTypeColor and TradeSkillTypeColor[kind]
            if color then button:SetNormalFontObject(color.font) end
            if available and available > 0 then
              button:SetText(" " .. name .. " [" .. available .. "]")
            else
              button:SetText(" " .. name)
            end
            if index == selected and TradeSkillHighlightFrame then
              TradeSkillHighlightFrame:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
              TradeSkillHighlightFrame:Show()
              button:LockHighlight()
            else
              button:UnlockHighlight()
            end
          end
        elseif button then
          button:Hide()
        end
      end
    end

    -- the group drop down offers nothing when the game's only group has no name (the same data):
    -- hidden then, back for professions with named groups
    local drop = _G.TradeSkillSubClassDropDown
    if drop and GetTradeSkillSubClasses then
      local named
      for _, group in ipairs({ GetTradeSkillSubClasses() }) do
        if type(group) == "string" and group ~= "" then named = true break end
      end
      if named then drop:Show() else drop:Hide() end
    end

    -- Create All only with the game's count for it
    if TradeSkillCreateAllButton and TradeSkillFrame.numAvailable == nil then
      TradeSkillCreateAllButton:Disable()
    end
  end

  HookAddon("Blizzard_TradeSkillUI", function()
    if _G.TradeSkillFrame_Update then hooksecurefunc("TradeSkillFrame_Update", Fill) end
    if _G.TradeSkillFrame_SetSelection then hooksecurefunc("TradeSkillFrame_SetSelection", Fill) end
  end)
end)
