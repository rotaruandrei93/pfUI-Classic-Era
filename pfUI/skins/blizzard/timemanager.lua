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
      if stopwatch then
        SkinCheckbox(stopwatch, sample and sample:GetWidth() or 20)
        -- (its "checked" art is a glow over the pocket watch picture: a tick like the other boxes)
        stopwatch:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
      end

      -- "Show Stopwatch" under "Alarm Enabled", its box under that box and its words on the right,
      -- as asked; the window's first place centred above the panel at the bottom right (until it is
      -- moved)
      frame:HookScript("OnShow", pfScript("OnShow", function(self)
        local alarm = _G.TimeManagerAlarmEnabledButton
        if stopwatch and alarm then
          stopwatch:ClearAllPoints()
          -- (right under it, one row: the alarm check box is taller than its picture, which left a gap)
          stopwatch:SetPoint("CENTER", alarm, "CENTER", 0, -22)
          -- 24 Hour Mode and Use Local Time a row lower, under Show Stopwatch (they nearly touched it),
          -- the window that much taller
          local military, localTime = _G.TimeManagerMilitaryTimeCheck, _G.TimeManagerLocalTimeCheck
          if military and not self.pfRowsMoved then
            self.pfRowsMoved = true
            local p, rel, rp, x, y = military:GetPoint(1)
            if p then
              military:ClearAllPoints()
              military:SetPoint(p, rel, rp, x, (y or 0) - 16)
              self:SetHeight(self:GetHeight() + 16)
            end
          end
          local texts = {}
          if _G.TimeManagerStopwatchFrame then
            for _, region in ipairs({ TimeManagerStopwatchFrame:GetRegions() }) do
              if region.GetObjectType and region:GetObjectType() == "FontString" then table.insert(texts, region) end
            end
          end
          local label = _G.TimeManagerStopwatchCheckText or rawget(stopwatch, "text")
          if label and label.ClearAllPoints then table.insert(texts, label) end
          -- (the words 4 px from the box pfUI draws, which is smaller than the button: from the
          -- button's edge they stood apart)
          local box = rawget(stopwatch, "backdrop") or stopwatch
          for _, fs in ipairs(texts) do
            fs:ClearAllPoints()
            fs:SetPoint("LEFT", box, "RIGHT", 4, 0)
            fs:SetJustifyH("LEFT")
          end
        end
        local alarmText = alarm and (_G.TimeManagerAlarmEnabledButtonText or rawget(alarm, "text"))
        if alarmText and alarmText.ClearAllPoints then
          alarmText:ClearAllPoints()
          alarmText:SetPoint("LEFT", rawget(alarm, "backdrop") or alarm, "RIGHT", 4, 0)
        end
        if not self:IsUserPlaced() and _G.pfPanelRight then
          self:ClearAllPoints()
          self:SetPoint("BOTTOM", pfPanelRight, "TOP", 0, 6)
        end
      end))
    end

    local watch = _G.StopwatchFrame
    if watch then
      StripTextures(watch)
      if _G.StopwatchTabFrame then
        local tab = _G.StopwatchTabFrame
        StripTextures(tab)
        -- its title and close button always shown (Blizzard fades them in and out with the mouse):
        -- each time the game lowers the tab's alpha, it goes back to 1
        hooksecurefunc(tab, "SetAlpha", function(self, a)
          if a and a < 1 and not self.pfAlpha then
            self.pfAlpha = true
            self:SetAlpha(1)
            self.pfAlpha = nil
          end
        end)
        tab:SetAlpha(1)
      end
      CreateBackdrop(watch, nil, nil, .75)
      CreateBackdropShadow(watch)
      if _G.StopwatchCloseButton then SkinCloseButton(_G.StopwatchCloseButton, watch.backdrop or watch, -2, -2) end
      watch:HookScript("OnDragStop", pfScript("OnDragStop", function(self) self.pfMoved = true end))
      -- (first opened above the clock window, or above the bottom right panel; until it is moved)
      watch:HookScript("OnShow", pfScript("OnShow", function(self)
        -- (Blizzard marks it placed by the user as soon as it is shown once: pfUI's own flag, set when
        -- it is dragged, decides)
        if self.pfMoved then return end
        local below = _G.TimeManagerFrame and TimeManagerFrame:IsShown() and TimeManagerFrame or _G.pfPanelRight
        if below then
          self:ClearAllPoints()
          self:SetPoint("BOTTOM", below, "TOP", 0, 6)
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
