-- Mailbox helpers: icons for returned and Auction House mail, right-click a letter to take its gold
-- and items, the gold collected at the mailbox, and a log of the mail sent and received.
--
-- From TurtleMail (sica42), rebuilt for the 1.14 client:
--  * The 1.14 mailbox already opens all mail (Open All), sends up to 12 items in one letter and
--    completes names, so those parts of TurtleMail are not needed.
--  * TurtleMail replaced the inbox and send-mail functions; here the rows get pfUI's own overlay and a
--    mouse-up hook, and the log listens to hooksecurefunc on the mail functions.
--  * A letter is taken from only while it is still the same letter (sender, subject, days left), so a
--    letter that the game deleted by itself never makes another one get deleted.
pfUI:RegisterModule("turtlemail", function ()
  if not pfUI_Compat114 then return end
  if IsAddOnLoaded("TurtleMail") then return end

  local tm = CreateFrame("Frame", "pfTurtleMail", UIParent)
  pfUI.turtlemail = tm
  local AH = "Interface\\AddOns\\pfUI\\img\\mail\\ah"
  local RETURNED = "Interface\\AddOns\\pfUI\\img\\mail\\returned"

  -- [[ which letters come from the Auction House ]] --
  local AHSUBJECTS = {}
  for _, key in ipairs({ "AUCTION_SOLD_MAIL_SUBJECT", "AUCTION_REMOVED_MAIL_SUBJECT", "AUCTION_EXPIRED_MAIL_SUBJECT",
    "AUCTION_WON_MAIL_SUBJECT", "AUCTION_OUTBID_MAIL_SUBJECT" }) do
    local text = _G[key]
    if text then
      local pattern = string.gsub(text, "%%s", "\001")
      pattern = string.gsub(pattern, "([%%%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
      AHSUBJECTS[key] = "^" .. string.gsub(pattern, "\001", ".+") .. "$"
    end
  end
  function tm.AuctionKind(subject)
    if not subject then return end
    for key, pattern in pairs(AHSUBJECTS) do
      if string.find(subject, pattern) then
        return string.lower(string.match(key, "^AUCTION_(%u+)_"))
      end
    end
  end

  -- [[ row icons ]] --
  tm.rows = {}
  local function Row(i)
    if tm.rows[i] then return tm.rows[i] end
    local button = _G["MailItem" .. i .. "Button"]
    if not button then return end
    local row = CreateFrame("Frame", nil, button)
    row:SetAllPoints(button)
    row:SetFrameLevel(button:GetFrameLevel() + 2)
    row.status = row:CreateTexture(nil, "OVERLAY")
    row.status:SetWidth(16)
    row.status:SetHeight(16)
    row.status:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 2, -2)
    tm.rows[i] = row
    return row
  end

  function tm.UpdateRows()
    local per = INBOXITEMS_TO_DISPLAY or 7
    local page = InboxFrame and InboxFrame.pageNum or 1
    for i = 1, per do
      local row = Row(i)
      if row then
        local index = (page - 1) * per + i
        local _, _, sender, subject, _, _, _, _, _, returned = GetInboxHeaderInfo(index)
        row.index = index
        if sender and returned then
          row.status:SetTexture(RETURNED)
          row.status:Show()
        elseif sender and tm.AuctionKind(subject) then
          row.status:SetTexture(AH)
          row.status:Show()
        else
          row.status:Hide()
        end
      end
    end
  end
  hooksecurefunc("InboxFrame_Update", tm.UpdateRows)

  -- [[ right-click: take the gold, then the items, then throw the letter away ]] --
  local function Signature(index)
    local _, _, sender, subject, money, cod, daysLeft, itemCount = GetInboxHeaderInfo(index)
    if not sender then return end
    return sender .. "\001" .. (subject or "") .. "\001" .. string.format("%.3f", daysLeft or 0), money or 0, cod or 0, itemCount or 0
  end

  function tm.Take(index)
    if tm.taking then return end
    local sig, _, cod = Signature(index)
    if not sig then return end
    if cod > 0 then
      UIErrorsFrame:AddMessage(T["Pay the COD by opening the letter"], 1, .3, .3)
      return
    end
    tm.taking = { index = index, sig = sig, wait = 0 }
    tm:Show()
  end

  -- one step a time; the next one waits for the mailbox to answer
  function tm.Step()
    local job = tm.taking
    if not job then return end
    local sig, money, _, items = Signature(job.index)
    if sig ~= job.sig then
      tm.taking = nil -- gone (deleted by the game) or another letter now: stop
      return
    end
    if money > 0 then
      TakeInboxMoney(job.index)
    elseif items > 0 then
      for j = 1, (ATTACHMENTS_MAX_RECEIVE or 16) do
        if GetInboxItemLink(job.index, j) then
          TakeInboxItem(job.index, j)
          break
        end
      end
    else
      if C.turtlemail.delete == "1" and InboxItemCanDelete(job.index) then
        DeleteInboxItem(job.index)
      end
      tm.taking = nil
      return
    end
    job.wait = GetTime() + 3
  end

  tm:Hide()
  tm:SetScript("OnUpdate", pfScript("OnUpdate", function(self)
    local job = tm.taking
    if not job then self:Hide() return end
    if (self.tick or 0) > GetTime() then return end
    self.tick = GetTime() + .2
    if job.wait > GetTime() then return end
    tm.Step()
  end))

  for i = 1, (INBOXITEMS_TO_DISPLAY or 7) do
    local button = _G["MailItem" .. i .. "Button"]
    if button then
      button:HookScript("OnMouseUp", pfScript("OnMouseUp", function(self, mouse)
        if mouse == "RightButton" and tm.rows[i] and tm.rows[i].index then
          tm.Take(tm.rows[i].index)
        end
      end))
    end
  end

  -- [[ gold collected at this mailbox visit ]] --
  tm.collected = 0
  tm.money = tm:CreateFontString(nil, "OVERLAY")
  tm.money:SetFont(pfUI.font_default, C.global.font_size, "OUTLINE")
  tm.money:Hide()

  function tm.ShowCollected()
    if not InboxFrame then return end
    tm.money:SetParent(InboxFrame)
    tm.money:ClearAllPoints()
    tm.money:SetPoint("TOP", InboxFrame.backdrop or _G["MailItem" .. (INBOXITEMS_TO_DISPLAY or 7)], "BOTTOM", 0, -14)
    if tm.collected > 0 then
      tm.money:SetText(T["Collected"] .. ": " .. CreateGoldString(tm.collected))
      tm.money:Show()
    else
      tm.money:Hide()
    end
  end

  -- [[ the log ]] --
  local function Log()
    _G.pfUI_cache = _G.pfUI_cache or {}
    pfUI_cache.maillog = pfUI_cache.maillog or {}
    local key = (GetRealmName() or "?") .. ":" .. (UnitName("player") or "?")
    pfUI_cache.maillog[key] = pfUI_cache.maillog[key] or { received = {}, sent = {} }
    return pfUI_cache.maillog[key]
  end
  tm.Log = Log
  local LOGMAX = 500
  local function Add(list, entry)
    if C.turtlemail.log ~= "1" then return end
    entry.time = time()
    table.insert(list, entry)
    while table.getn(list) > LOGMAX do table.remove(list, 1) end
    if tm.log and tm.log:IsShown() then tm.log.Refresh() end
  end

  local function Received(index, money, link)
    local _, _, sender, subject, _, cod, _, _, _, returned = GetInboxHeaderInfo(index)
    if not sender then return end
    Add(Log().received, {
      who = sender, subject = subject, money = money, item = link, cod = cod and cod > 0 and cod or nil,
      returned = returned or nil, ah = tm.AuctionKind(subject),
    })
  end
  hooksecurefunc("TakeInboxMoney", function(index)
    local money = select(5, GetInboxHeaderInfo(index))
    if money and money > 0 then Received(index, money) end
  end)
  hooksecurefunc("TakeInboxItem", function(index, j)
    local link = GetInboxItemLink(index, j or 1)
    if link then Received(index, nil, link) end
  end)

  -- Shift-click on a letter takes everything at once
  if AutoLootMailItem then
    hooksecurefunc("AutoLootMailItem", function(index)
      local money = select(5, GetInboxHeaderInfo(index))
      if money and money > 0 then Received(index, money) end
      for j = 1, (ATTACHMENTS_MAX_RECEIVE or 16) do
        local link = GetInboxItemLink(index, j)
        if link then Received(index, nil, link) end
      end
    end)
  end

  hooksecurefunc("SendMail", function(to, subject)
    local items = {}
    for i = 1, (ATTACHMENTS_MAX_SEND or 12) do
      local link = GetSendMailItemLink(i)
      if link then table.insert(items, link) end
    end
    local cod = GetSendMailCOD()
    tm.sending = { who = to, subject = subject, money = GetSendMailMoney(), cod = cod and cod > 0 and cod or nil, items = items }
  end)

  -- [[ the log window ]] --
  local ROWS = 12
  function tm.CreateLog()
    if tm.log then return tm.log end
    local f = CreateFrame("Frame", "pfMailLog", UIParent)
    tm.log = f
    f:SetWidth(420)
    f:SetHeight(ROWS * 26 + 66)
    f:SetPoint("TOPLEFT", MailFrame, "TOPRIGHT", 12, 0)
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", pfScript("OnDragStart", function(self) self:StartMoving() end))
    f:SetScript("OnDragStop", pfScript("OnDragStop", function(self) self:StopMovingOrSizing() end))
    CreateBackdrop(f, nil, nil, .8)
    CreateBackdropShadow(f)
    table.insert(UISpecialFrames, "pfMailLog")
    f:Hide()

    f.title = f:CreateFontString(nil, "OVERLAY")
    f.title:SetFont(pfUI.font_default, C.global.font_size + 2, "OUTLINE")
    f.title:SetPoint("TOP", 0, -8)

    f.close = CreateFrame("Button", nil, f)
    f.close:SetPoint("TOPRIGHT", -5, -5)
    SkinCloseButton(f.close, f, -6, -6)
    f.close:SetScript("OnClick", pfScript("OnClick", function() f:Hide() end))

    f.kind = "received"
    local function Tab(label, kind, x)
      local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
      b:SetWidth(90)
      b:SetHeight(20)
      b:SetPoint("TOPLEFT", x, -30)
      b:SetText(label)
      SkinButton(b)
      b:SetScript("OnClick", pfScript("OnClick", function() f.kind = kind; f.offset = nil; f.Refresh() end))
      return b
    end
    f.tabReceived = Tab(T["Received"], "received", 8)
    f.tabSent = Tab(T["Sent"], "sent", 102)

    f.status = f:CreateFontString(nil, "OVERLAY")
    f.status:SetFont(pfUI.font_default, C.global.font_size, "OUTLINE")
    f.status:SetPoint("TOPRIGHT", -10, -34)

    f.rows = {}
    for i = 1, ROWS do
      local r = CreateFrame("Button", nil, f)
      r:SetHeight(24)
      r:SetPoint("TOPLEFT", 8, -56 - (i - 1) * 26)
      r:SetPoint("RIGHT", f, "RIGHT", -8, 0)
      r.icon = r:CreateTexture(nil, "ARTWORK")
      r.icon:SetWidth(22)
      r.icon:SetHeight(22)
      r.icon:SetPoint("LEFT", 0, 0)
      r.icon:SetTexCoord(.08, .92, .08, .92)
      r.when = r:CreateFontString(nil, "OVERLAY")
      r.when:SetFont(pfUI.font_default, C.global.font_size - 1, "OUTLINE")
      r.when:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 6, 0)
      r.when:SetTextColor(.7, .7, .7)
      r.who = r:CreateFontString(nil, "OVERLAY")
      r.who:SetFont(pfUI.font_default, C.global.font_size - 1, "OUTLINE")
      r.who:SetPoint("TOPRIGHT", r, "TOPRIGHT", 0, 0)
      r.subject = r:CreateFontString(nil, "OVERLAY")
      r.subject:SetFont(pfUI.font_default, C.global.font_size, "OUTLINE")
      r.subject:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 6, 0)
      r.subject:SetPoint("RIGHT", r, "RIGHT", -110, 0)
      r.subject:SetJustifyH("LEFT")
      r.subject:SetHeight(12)
      r.money = r:CreateFontString(nil, "OVERLAY")
      r.money:SetFont(pfUI.font_default, C.global.font_size, "OUTLINE")
      r.money:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", 0, 0)
      r:SetScript("OnEnter", pfScript("OnEnter", function(self)
        if self.item then
          GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
          GameTooltip:SetHyperlink(self.item)
          GameTooltip:Show()
        end
      end))
      r:SetScript("OnLeave", pfScript("OnLeave", function() GameTooltip:Hide() end))
      f.rows[i] = r
    end

    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", pfScript("OnMouseWheel", function(self, delta)
      f.offset = (f.offset or 0) - delta * 3
      f.Refresh()
    end))

    local KIND = { sold = T["Sold"], removed = T["Cancelled"], expired = T["Expired"], won = T["Won"], outbid = T["Outbid"] }
    function f.Refresh()
      local list = Log()[f.kind]
      local count = table.getn(list)
      local maxOffset = math.max(0, count - ROWS)
      -- newest first; the wheel moves back in time
      f.offset = math.min(maxOffset, math.max(0, f.offset or 0))
      f.title:SetText(f.kind == "sent" and T["Sent Mail"] or T["Received Mail"])
      f.status:SetText(count == 0 and T["Empty"] or string.format("%d-%d / %d", f.offset + 1, math.min(count, f.offset + ROWS), count))
      for i = 1, ROWS do
        local r = f.rows[i]
        local e = list[count - f.offset - i + 1]
        if e then
          local link = e.item or (e.items and e.items[1])
          r.item = link
          local icon = link and GetItemIcon and GetItemIcon(link)
          r.icon:SetTexture(icon or (e.ah and AH) or "Interface\\Icons\\INV_Letter_15")
          r.when:SetText(date("%d.%m.%y %H:%M", e.time))
          local who = e.ah and (KIND[e.ah] or AUCTION_HOUSE or "") or (e.who or "")
          if e.returned then who = who .. " (" .. T["Returned"] .. ")" end
          r.who:SetText(who)
          local extra = e.items and table.getn(e.items) > 1 and (" +" .. (table.getn(e.items) - 1)) or ""
          r.subject:SetText((e.subject or "") .. extra)
          local money = ""
          if e.cod then money = "COD " .. CreateGoldString(e.cod)
          elseif e.money and e.money > 0 then money = CreateGoldString(e.money) end
          r.money:SetText(money)
          r:Show()
        else
          r.item = nil
          r:Hide()
        end
      end
    end
    f:SetScript("OnShow", pfScript("OnShow", f.Refresh))
    return f
  end

  function tm.ToggleLog()
    local f = tm.CreateLog()
    if f:IsShown() then f:Hide() else f:Show() end
  end

  -- the Log button sits at the top of the inbox, left of the close button (beside Open All it
  -- covered the Next page button)
  function tm.CreateButton()
    if tm.button or not InboxFrame then return end
    local b = CreateFrame("Button", "pfMailLogButton", InboxFrame, "UIPanelButtonTemplate")
    tm.button = b
    b:SetWidth(46)
    b:SetHeight(18)
    local close = MailFrameCloseButton or (MailFrame and MailFrame.CloseButton)
    if close then
      b:SetPoint("RIGHT", close, "LEFT", -6, 0)
    else
      b:SetPoint("TOPRIGHT", MailFrame, "TOPRIGHT", -36, -6)
    end
    b:SetText(T["Log"])
    SkinButton(b)
    b:SetScript("OnClick", pfScript("OnClick", tm.ToggleLog))
    if C.turtlemail.log == "1" then b:Show() else b:Hide() end
  end

  _G.SLASH_PFMAIL1 = "/pfmail"
  SlashCmdList.PFMAIL = function(msg)
    if string.lower(msg or "") == "log" then tm.ToggleLog()
    else DEFAULT_CHAT_FRAME:AddMessage("|cff33ffccpf|rUI: /pfmail log") end
  end

  -- [[ events ]] --
  for _, ev in ipairs({ "MAIL_SHOW", "MAIL_CLOSED", "PLAYER_MONEY", "MAIL_INBOX_UPDATE", "MAIL_SEND_SUCCESS",
    "MAIL_FAILED", "UI_ERROR_MESSAGE" }) do
    tm:RegisterEvent(ev)
  end
  tm:SetScript("OnEvent", pfScript("OnEvent", function(self, event, a1, a2)
    if event == "MAIL_SHOW" then
      tm.CreateButton()
      if tm.button then
        if C.turtlemail.log == "1" then tm.button:Show() else tm.button:Hide() end
      end
      tm.collected = 0
      tm.lastMoney = GetMoney()
      tm.open = true
      tm.ShowCollected()
    elseif event == "MAIL_CLOSED" then
      if tm.open and tm.collected > 0 then
        DEFAULT_CHAT_FRAME:AddMessage("|cff33ffccpf|rUI: " .. T["Collected"] .. " " .. CreateGoldString(tm.collected))
      end
      tm.open, tm.taking, tm.sending = nil, nil, nil
      tm.collected = 0
      tm.money:Hide()
    elseif event == "PLAYER_MONEY" then
      local now = GetMoney()
      if tm.open and tm.lastMoney and now > tm.lastMoney then
        tm.collected = tm.collected + now - tm.lastMoney
        tm.ShowCollected()
      end
      tm.lastMoney = now
    elseif event == "MAIL_INBOX_UPDATE" then
      if tm.taking then tm.taking.wait = 0 end
    elseif event == "MAIL_SEND_SUCCESS" then
      if tm.sending then Add(Log().sent, tm.sending) end
      tm.sending = nil
    elseif event == "MAIL_FAILED" then
      tm.sending = nil
    elseif event == "UI_ERROR_MESSAGE" then
      local msg = a2 or a1
      if tm.taking and (msg == ERR_INV_FULL or msg == ERR_ITEM_MAX_COUNT) then tm.taking = nil end
    end
  end))
end)
