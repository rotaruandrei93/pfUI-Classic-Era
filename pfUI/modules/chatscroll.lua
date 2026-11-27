-- Jump-to-bottom button for scrolled-up chat windows (from pfUI-chatscrollbutton, by Vakos, MIT).
-- While a chat window is scrolled up, a small button sits in its bottom right corner; a click
-- returns the window to its newest line. The button glows when a line came in since, and pulses
-- once for each new line (not for the combat log).
-- New lines are seen through a hook that runs after AddMessage (hooksecurefunc): the frame's
-- AddMessage is not replaced for this.
pfUI:RegisterModule("chatscroll", function ()
  if C.chat.global.scrollbutton ~= "1" then return end

  local accent = { .2, 1, .8 }
  local PULSE = .45
  local buttons = {}
  -- (the watcher below looks ten times a second; a scroll, a new line or the mouse wakes it at once)
  local wait, pulsing, woken = 0, false, true
  local function Wake() woken = true end

  local function SetBorder(btn, r, g, b, a)
    local frame = btn.backdrop or btn
    if frame.SetBackdropBorderColor then frame:SetBackdropBorderColor(r, g, b, a) end
  end

  local function CreateScrollButton(chatFrame, id)
    local btn = CreateFrame("Button", "pfChatScrollDownBtn" .. id, chatFrame)
    btn:SetSize(20, 20)
    btn:SetPoint("BOTTOMRIGHT", chatFrame, "BOTTOMRIGHT", -2, 2)
    btn:SetFrameLevel(chatFrame:GetFrameLevel() + 5)
    CreateBackdrop(btn, nil, true, .9)

    btn.icon = btn:CreateTexture(nil, "ARTWORK")
    btn.icon:SetTexture(pfUI.media["img:down"])
    btn.icon:SetPoint("CENTER", 0, 0)
    btn.icon:SetSize(12, 12)
    btn.icon:SetVertexColor(1, 1, 1, .9)

    btn.glow = btn:CreateTexture(nil, "OVERLAY")
    btn.glow:SetTexture("Interface\\Buttons\\WHITE8X8")
    btn.glow:SetAllPoints(btn)
    btn.glow:Hide()

    btn.pulse, btn.unread, btn.state = 0, false, nil
    btn:SetScript("OnEnter", pfScript("OnEnter", function(self) self.over = true; Wake(); self.icon:SetVertexColor(1, 1, 1, 1) end))
    btn:SetScript("OnLeave", pfScript("OnLeave", function(self) self.over = nil; Wake(); self.icon:SetVertexColor(1, 1, 1, .9) end))
    btn:SetScript("OnClick", pfScript("OnClick", function(self)
      chatFrame:ScrollToBottom()
      self.unread = false
      self:Hide()
    end))
    btn:Hide()
    btn.chat = chatFrame
    buttons[#buttons + 1] = btn
    return btn
  end

  for i = 1, NUM_CHAT_WINDOWS do
    local chatFrame = _G["ChatFrame" .. i]
    if chatFrame then
      local btn = CreateScrollButton(chatFrame, i)
      for _, method in ipairs({ "ScrollUp", "ScrollDown", "ScrollToTop", "ScrollToBottom", "PageUp", "PageDown", "SetScrollOffset", "AddMessage" }) do
        if chatFrame[method] then hooksecurefunc(chatFrame, method, Wake) end
      end
      if chatFrame ~= ChatFrame2 then
        -- a line that arrives while the window is scrolled up leaves it scrolled up
        hooksecurefunc(chatFrame, "AddMessage", function(self)
          if self:IsVisible() and not self:AtBottom() then
            btn.unread = true
            if btn.pulse <= 0 then btn.pulse = PULSE end
            btn:Show()
          end
        end)
      end
    end
  end

  local watcher = CreateFrame("Frame")
  watcher:SetScript("OnUpdate", pfScript("OnUpdate", function(_, elapsed)
    wait = wait + (elapsed or 0)
    if not pulsing and not woken and wait < .1 then return end
    elapsed, wait, pulsing, woken = wait, 0, false, false
    for _, btn in ipairs(buttons) do
      local chatFrame = btn.chat
      local show = chatFrame:IsVisible() and not chatFrame:AtBottom()
      if show ~= btn:IsShown() then btn:SetShown(show) end
      if not show then btn.unread, btn.pulse = false, 0 end

      local state = btn.unread and "unread" or btn.over and "hover" or "idle"
      if state ~= btn.state then
        btn.state = state
        if state == "unread" then
          SetBorder(btn, accent[1], accent[2], accent[3], 1)
        elseif state == "hover" then
          SetBorder(btn, .7, .7, .7, .9)
        else
          SetBorder(btn, GetStringColor(pfUI_config.appearance.border.color))
        end
      end

      local glow = 0
      if btn.unread then
        if btn.over then glow = .25 end
        if btn.pulse > 0 then
          btn.pulse = math.max(0, btn.pulse - (elapsed or 0))
          local a = .15 + math.sin((1 - btn.pulse / PULSE) * math.pi) * .55
          if a > glow then glow = a end
          if btn.pulse > 0 then pulsing = true end
        end
      end
      -- (only when it changes: hiding the glow of every chat's button every frame made the game
      -- redo their layout every frame)
      if glow > 0 then
        btn.glow:SetVertexColor(accent[1], accent[2], accent[3], glow)
        if not btn.glow:IsShown() then btn.glow:Show() end
      elseif btn.glow:IsShown() then
        btn.glow:Hide()
      end
    end
  end))
end)
