pfUI:RegisterSkin("Readycheck", function ()
  HookAddon("Blizzard_RaidUI", function()
    StripTextures(ReadyCheckFrame, true)
    CreateBackdrop(ReadyCheckFrame, nil, nil, .75)
    CreateBackdropShadow(ReadyCheckFrame)

    SkinButton(ReadyCheckFrameYesButton)
    ReadyCheckFrameYesButton:ClearAllPoints()
    ReadyCheckFrameYesButton:SetPoint("RIGHT", ReadyCheckFrame, "BOTTOM", -8, 24)

    SkinButton(ReadyCheckFrameNoButton)
    ReadyCheckFrameNoButton:ClearAllPoints()
    ReadyCheckFrameNoButton:SetPoint("LEFT", ReadyCheckFrame, "BOTTOM", 8, 24)

    ReadyCheckFrameText:ClearAllPoints()
    ReadyCheckFrameText:SetPoint("TOP", ReadyCheckFrame, "TOP", 0, -12)

    local frame = CreateFrame("Button", nil, ReadyCheckFrame)
    frame:SetPoint("TOP", ReadyCheckFrameText, "BOTTOM", 0, -6)
    frame:SetSize(220, 10)

    frame.bar = CreateFrame("StatusBar", "ReadyCheckFrameStatusBar", ReadyCheckFrame)
    frame.bar:SetStatusBarTexture(pfUI.media["img:bar"])
    frame.bar:SetAllPoints(frame)

    frame.bar.text = frame.bar:CreateFontString("Status", "DIALOG", "GameFontNormal")
    frame.bar.text:SetFontObject(GameFontWhite)
    frame.bar.text:SetFont(pfUI.font_default, 12, "OUTLINE")
    frame.bar.text:SetPoint("CENTER")

    -- 1.14: ShowReadyCheck(initiator, timeLeft); the frame keeps no timer of its own
    local max, left
    hooksecurefunc("ShowReadyCheck", function(initiator, timeLeft)
      max = tonumber(timeLeft) or tonumber(ReadyCheckFrame.timer) or 30
      left = max
      frame.bar:SetMinMaxValues(0, max)
      frame.bar:SetValue(max)
    end)

    frame.bar:SetScript("OnUpdate", pfScript("OnUpdate", function()
      if not left or not max or max <= 0 then return end
      left = math.max(0, left - (arg1 or 0))
      frame.bar:SetStatusBarColor(GetColorGradient(left / max))
      frame.bar:SetValue(left)
      frame.bar.text:SetText(round(left, 1))
    end))
  end)
end)
