pfUI:RegisterModule("mirrortimers", function ()
  local font = pfUI.font_default
  local fontsize = tonumber(C.global.font_size)
  local height = fontsize * 1.3

  -- The value of a mirror timer moves by `scale` per second: breath drains at
  -- -1, and refills faster than that. A running bar fills from a duration
  -- object that spans the whole bar at that rate, and its text binding shows
  -- the value as m:ss. A paused bar holds its value.
  local function Sync(frame)
    -- the colour Blizzard gives the timer (breath, fatigue, feign death) onto pfUI's bar
    if frame.blizzbar ~= frame.statusbar then frame.statusbar:SetStatusBarColor(frame.blizzbar:GetStatusBarColor()) end
    -- 1.14: pfUI's bar follows Blizzard's own (see the hooks below), which Blizzard moves every
    -- frame in either direction; nothing to time here
    if pfUI_Compat114 then
      frame.binding:Disable()
      local lo, hi = frame.blizzbar:GetMinMaxValues()
      frame.statusbar:SetMinMaxValues(lo or 0, hi or 1)
      frame.statusbar:SetValue(frame.blizzbar:GetValue() or 0)
      return
    end
    local value = GetMirrorTimerProgress(frame.timer) / 1000
    local max, scale = frame.maxvalue, frame.scale
    local label = frame.label:GetText() or ""

    if frame.paused or scale == 0 then
      frame.statusbar:SetMinMaxValues(0, max)
      frame.statusbar:SetValue(value)
      frame.binding:Disable()
      frame.text:SetFormattedText("%s (%d:%02d)", label, value / 60, value % 60)
      return
    end

    -- the shown value is the seconds of the duration times the rate
    local rate = math.abs(scale)
    local property
    if scale < 0 then
      frame.duration:SetTimeFromEnd(GetTime() + value / rate, max / rate)
      frame.statusbar:SetTimerDuration(frame.duration, Enum.StatusBarInterpolation.Immediate, Enum.StatusBarTimerDirection.RemainingTime)
      property = Enum.DurationTextBindingProperty.RemainingDuration
    else
      frame.duration:SetTimeFromEnd(GetTime() + (max - value) / rate, max / rate)
      frame.statusbar:SetTimerDuration(frame.duration, Enum.StatusBarInterpolation.Immediate, Enum.StatusBarTimerDirection.ElapsedTime)
      property = Enum.DurationTextBindingProperty.ElapsedDuration
    end

    local Down = Enum.NumericRuleFormatRounding.Down
    frame.clock:SetBreakpoints({
      { threshold = 0, format = "%d:%02d", components = {
        { div = 60 / rate, step = 1, rounding = Down },
        { div = 1 / rate, mod = 60, step = 1, rounding = Down },
      } },
    })
    frame.binding:SetTextFormat(label .. " ({})", { { property = property, formatter = frame.clock } })
    frame.binding:Enable()
  end

  -- 1.14: the timers hang from a pfUI frame that unlock mode moves. Blizzard's timer frames run
  -- their own update while shown, and shown without a timer (as unlock mode shows every movable
  -- frame) it errors on every frame; they stay hidden until the game starts a timer.
  local anchor
  if pfUI_Compat114 then
    anchor = CreateFrame("Frame", "pfMirrorTimers", UIParent)
    anchor:SetSize(200, MIRRORTIMER_NUMTIMERS * (height + 10) - 10)
    anchor:SetPoint("TOP", UIParent, "TOP", 0, -120)
    UpdateMovable(anchor)
  end

  for i = 1, MIRRORTIMER_NUMTIMERS do
    local frame = _G["MirrorTimer"..i]
    frame:GetRegions():Hide()
    frame:SetWidth(200)
    frame:SetHeight(height)
    -- (Blizzard's OnUpdate stays: it keeps feeding its own bar, which is invisible now; pfUI's bar
    -- below runs from a duration. Clearing a Blizzard handler would taint the frame.)
    if not pfUI_Compat114 then frame:SetScript("OnUpdate", nil) end

    frame:ClearAllPoints()
    if anchor then
      frame:SetPoint("TOP", anchor, "TOP", 0, -(i-1)*(height + 10))
    else
      frame:SetPoint("TOP", UIParent, "TOP", 0, -120-(i-1)*(height + 10))
    end

    CreateBackdrop(frame)
    CreateBackdropShadow(frame)
    if not anchor then UpdateMovable(frame) end

    frame.border = _G["MirrorTimer"..i.."Border"]
    frame.border:Hide()

    frame.label = _G["MirrorTimer"..i.."Text"]
    frame.label:Hide()

    frame.blizzbar = _G["MirrorTimer"..i.."StatusBar"]
    if pfUI_Compat114 then
      frame.blizzbar:SetAlpha(0)
      frame.statusbar = CreateFrame("StatusBar", nil, frame)
    else
      frame.statusbar = frame.blizzbar
    end
    frame.statusbar:SetStatusBarTexture(pfUI.media["img:bar"])
    frame.statusbar:SetAllPoints(frame)
    if pfUI_Compat114 then
      -- the value of Blizzard's bar (seconds left, or filled back) on pfUI's bar and in its text;
      -- hooks on Blizzard's bar, its own updates stay as they are
      local bar, text = frame.statusbar, nil
      hooksecurefunc(frame.blizzbar, "SetMinMaxValues", function(_, lo, hi) bar:SetMinMaxValues(lo, hi) end)
      hooksecurefunc(frame.blizzbar, "SetValue", function(_, value)
        bar:SetValue(value)
        if frame.text then
          value = math.max(value or 0, 0)
          frame.text:SetFormattedText("%s (%d:%02d)", frame.label:GetText() or "", value / 60, value % 60)
        end
      end)
    end

    -- (on the bar: a child frame draws over its parent's texts, so a text on the timer frame
    -- would sit under pfUI's own bar on 1.14)
    frame.text = frame.statusbar:CreateFontString(nil, "OVERLAY")
    frame.text:SetFont(font, fontsize, "OUTLINE")
    frame.text:SetPoint("CENTER", frame.statusbar, "CENTER", 0, 0)

    frame.duration = C_DurationUtil.CreateDuration()
    frame.clock = C_StringUtil.CreateNumericRuleFormatter()
    frame.binding = C_DurationUtil.CreateDurationTextBinding()
    frame.binding:SetFontString(frame.text)
    frame.binding:SetDuration(frame.duration)

    -- the stock handler has already set the pause state
    frame:HookScript("OnEvent", pfScript("OnEvent", function()
      if event == "MIRROR_TIMER_PAUSE" and this:IsShown() and arg1 == this.timer then
        Sync(this)
      end
    end))

    frame:HookScript("OnHide", pfScript("OnHide", function()
      this.binding:Disable()
    end))
  end

  -- the stock function picks the bar and sets its timer, scale and pause state
  hooksecurefunc("MirrorTimer_Show", function(timer, _, maxvalue)
    for i = 1, MIRRORTIMER_NUMTIMERS do
      local frame = _G["MirrorTimer"..i]
      if frame:IsShown() and frame.timer == timer then
        frame.maxvalue = maxvalue / 1000
        Sync(frame)
        return
      end
    end
  end)
end)
