-- 1.14 only: Blizzard_TimeManager's windows, the alarm clock and the stopwatch (1.12 has neither;
-- pfUI's minimap hides the Blizzard clock button, its panel clock opens the alarm window)
pfUI:RegisterSkin("Time Manager", function ()
  HookAddon("Blizzard_TimeManager", function()
    local frame = _G.TimeManagerFrame
    if frame then
      SkinButtonFrame(frame)
      EnableMovable(frame)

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

      local stopwatch = _G.TimeManagerStopwatchCheck
      if stopwatch then SkinButton(stopwatch, nil, nil, nil, stopwatch:GetNormalTexture()) end
    end

    local watch = _G.StopwatchFrame
    if watch then
      StripTextures(watch)
      if _G.StopwatchTabFrame then StripTextures(_G.StopwatchTabFrame) end
      CreateBackdrop(watch, nil, nil, .75)
      CreateBackdropShadow(watch)
      if _G.StopwatchCloseButton then SkinCloseButton(_G.StopwatchCloseButton, watch.backdrop or watch, -2, -2) end
      if _G.StopwatchTicker then
        for _, key in ipairs({ "StopwatchTickerHour", "StopwatchTickerMinute", "StopwatchTickerSecond" }) do
          local fs = _G[key]
          if fs and fs.SetFont then fs:SetFont(pfUI.font_default, C.global.font_size + 4, "OUTLINE") end
        end
      end
    end
  end)
end)
