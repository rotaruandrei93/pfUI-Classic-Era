-- 1.14 only: Blizzard_TimeManager's windows, the alarm clock and the stopwatch (1.12 has neither;
-- pfUI's minimap hides the Blizzard clock button, its panel clock opens the alarm window)
pfUI:RegisterSkin("Time Manager", function ()
  HookAddon("Blizzard_TimeManager", function()
    local frame = _G.TimeManagerFrame
    if frame then
      SkinButtonFrame(frame)
      EnableMovable(frame)
      -- the title has no name and sits 15 px right of the middle (beside the globe pfUI hides)
      for _, region in ipairs({ frame:GetRegions() }) do
        if region.GetObjectType and region:GetObjectType() == "FontString" and region:GetText() == TIMEMANAGER_TITLE then
          region:ClearAllPoints()
          region:SetPoint("TOP", frame, "TOP", 0, -6)
        end
      end

      -- the time: centred under the title (Blizzard centres it on the globe at the top left, which
      -- pfUI hides); the "Show Stopwatch" row a little lower, clear of it
      if _G.TimeManagerFrameTicker then
        TimeManagerFrameTicker:ClearAllPoints()
        TimeManagerFrameTicker:SetPoint("TOP", frame, "TOP", 0, -24)
      end
      if _G.TimeManagerStopwatchFrame then
        TimeManagerStopwatchFrame:ClearAllPoints()
        TimeManagerStopwatchFrame:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 10, -22)
      end

      for _, name in ipairs({ "TimeManagerAlarmHourDropDown", "TimeManagerAlarmMinuteDropDown", "TimeManagerAlarmAMPMDropDown" }) do
        if _G[name] then
          SkinDropDown(_G[name], nil, nil, nil, true)
          -- (30 px wide: the number would sit under the arrow)
          FitDropDownText(_G[name], 10)
        end
      end
      for _, name in ipairs({ "TimeManagerAlarmEnabledButton", "TimeManagerMilitaryTimeCheck", "TimeManagerLocalTimeCheck" }) do
        local check = _G[name]
        if check and check:IsObjectType("CheckButton") then SkinCheckbox(check) end
      end

      local edit = _G.TimeManagerAlarmMessageEditBox
      if edit then
        for _, key in ipairs({ "Left", "Middle", "Right" }) do
          local tex = edit[key] or _G[edit:GetName() .. key]
          if tex then KillTexture(tex) end
        end
        CreateBackdrop(edit, nil, true)
      end

      -- "Show Stopwatch" is a check button: it looks like the other check boxes, at their size
      local stopwatch = _G.TimeManagerStopwatchCheck
      local sample = _G.TimeManagerMilitaryTimeCheck
      if stopwatch then SkinCheckbox(stopwatch, sample and sample:GetWidth() or 20) end

      -- "Show Stopwatch" on the "Alarm Enabled" line, its box in the column of the boxes below
      -- (24 Hour Mode, Use Local Time), as asked; and the window's first place above the panel at
      -- the bottom right (until it is moved)
      frame:HookScript("OnShow", pfScript("OnShow", function(self)
        local alarm = _G.TimeManagerAlarmEnabledButton
        if stopwatch and alarm and sample then
          -- (one anchor: the box column's right edge, moved up to the alarm line's height)
          local at, st = alarm:GetTop(), sample:GetTop()
          local ah, sh = alarm:GetHeight() or 0, stopwatch:GetHeight() or 0
          if at and st then
            stopwatch:ClearAllPoints()
            stopwatch:SetPoint("TOPRIGHT", sample, "TOPRIGHT", 0, (at - st) - (ah - sh) / 2)
          end
          local label = _G.TimeManagerStopwatchCheckText or rawget(stopwatch, "text")
          if _G.TimeManagerStopwatchFrame then
            for _, region in ipairs({ TimeManagerStopwatchFrame:GetRegions() }) do
              if region.GetObjectType and region:GetObjectType() == "FontString" then
                region:ClearAllPoints()
                region:SetPoint("RIGHT", stopwatch, "LEFT", -4, 0)
              end
            end
          end
          if label and label.ClearAllPoints then
            label:ClearAllPoints()
            label:SetPoint("RIGHT", stopwatch, "LEFT", -4, 0)
          end
        end
        if not self:IsUserPlaced() and _G.pfPanelRight then
          self:ClearAllPoints()
          self:SetPoint("BOTTOMRIGHT", pfPanelRight, "TOPRIGHT", 0, 6)
        end
      end))
    end

    local watch = _G.StopwatchFrame
    if watch then
      StripTextures(watch)
      if _G.StopwatchTabFrame then StripTextures(_G.StopwatchTabFrame) end
      CreateBackdrop(watch, nil, nil, .75)
      CreateBackdropShadow(watch)
      if _G.StopwatchCloseButton then SkinCloseButton(_G.StopwatchCloseButton, watch.backdrop or watch, -2, -2) end
      -- (first opened above the clock window, or above the bottom right panel; until it is moved)
      watch:HookScript("OnShow", pfScript("OnShow", function(self)
        if self:IsUserPlaced() then return end
        local below = _G.TimeManagerFrame and TimeManagerFrame:IsShown() and TimeManagerFrame or _G.pfPanelRight
        if below then
          self:ClearAllPoints()
          self:SetPoint("BOTTOMRIGHT", below, "TOPRIGHT", 0, 6)
        end
      end))
      if _G.StopwatchTicker then
        for _, key in ipairs({ "StopwatchTickerHour", "StopwatchTickerMinute", "StopwatchTickerSecond" }) do
          local fs = _G[key]
          if fs and fs.SetFont then fs:SetFont(pfUI.font_default, C.global.font_size + 4, "OUTLINE") end
        end
      end
    end
  end)
end)
