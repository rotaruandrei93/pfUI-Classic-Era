-- Threat meter: the group's threat on the target as bars, with the line where aggro is pulled
-- (110% in melee range, 130% at range) and a warning sound when the player gets close to it.
--
-- From TWThreat (MarcelineVQ, Xerron), rebuilt for the 1.14 client:
--  * Threat comes from where the server gives it: the 1.14 client's own threat
--    (UnitDetailedThreatSituation for every group member), or Turtle WoW's threat messages
--    (TWThreat's TWT_UDTSv4 question, answered by the server with TWTv4= lines). The one that
--    answers is used.
--  * The window is a pfUI window, moved with pfUI's unlock mode; TWThreat's tank mode, relays and
--    its own fonts and textures are left out.
pfUI:RegisterModule("threat", function ()
  if not pfUI_Compat114 then return end
  if IsAddOnLoaded("TWThreat") then return end

  local th = CreateFrame("Frame", "pfThreat", UIParent)
  pfUI.threat = th
  local SOUND = "Interface\\AddOns\\pfUI\\img\\threat\\warn.ogg"
  local QUESTION, ANSWER = "TWT_UDTSv4", "TWTv4="
  local AGGRO = "-" .. T["Pull Aggro"] .. "-"

  local function cfg() return C.threat end
  local function num(key, default) return tonumber(cfg()[key]) or default end

  if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
    C_ChatInfo.RegisterAddonMessagePrefix("TWT")
    C_ChatInfo.RegisterAddonMessagePrefix(QUESTION)
    C_ChatInfo.RegisterAddonMessagePrefix(QUESTION .. "_TM")
  end

  -- [[ the list: name -> { threat, perc, tank, melee, class } ]] --
  th.list = {}
  th.source = nil

  local function GroupUnits()
    local units = { "player" }
    if IsInRaid() then
      units = {}
      for i = 1, GetNumGroupMembers() do units[i] = "raid" .. i end
    else
      for i = 1, GetNumSubgroupMembers() do units[i + 1] = "party" .. i end
    end
    local pets = {}
    for _, u in ipairs(units) do
      local pet = (u == "player" and "pet") or string.gsub(u, "(%a+)(%d+)", "%1pet%2")
      if UnitExists(pet) then table.insert(pets, pet) end
    end
    for _, p in ipairs(pets) do table.insert(units, p) end
    return units
  end

  -- the client's own threat; false when it has nothing for anyone
  function th.ReadNative()
    if not UnitDetailedThreatSituation or not UnitExists("target") then return false end
    local found = false
    local list = {}
    for _, unit in ipairs(GroupUnits()) do
      local tanking, _, scaled, raw, value = UnitDetailedThreatSituation(unit, "target")
      -- (a server that keeps no threat for the client answers 0 or nothing: that is no answer)
      if value and (value > 0 or tanking) then
        found = true
        local name = UnitName(unit)
        local _, class = UnitClass(unit)
        list[name] = { threat = value / 100, perc = scaled or 0, tank = tanking and true or false,
          melee = CheckInteractDistance and CheckInteractDistance("target", 3) or false, class = class,
          pet = not UnitIsPlayer(unit) }
      end
    end
    if found then
      th.list = list
      th.source = "client"
      th.updated = GetTime()
    end
    return found
  end

  -- Turtle WoW's answer: TWTv4=name:tank:threat:perc:melee;...
  function th.ReadPacket(msg)
    local start = msg and string.find(msg, ANSWER, 1, true)
    if not start then return end
    msg = string.sub(msg, start + string.len(ANSWER))
    msg = string.gsub(msg, "#.*$", "") -- the tank-mode part
    local list = {}
    -- (name:tank:threat:percent:melee[:more]; threat and percent can have decimals, as CawDPSMeter
    -- reads them: RavenCraft's server sends them so, and whole numbers only left the meter empty)
    for entry in string.gmatch(msg, "[^;]+") do
      local name, tank, threat, perc, melee = string.match(entry, "^([^:]+):([01]):([^:]+):([^:]+):([01])")
      threat, perc = tonumber(threat), tonumber(perc)
      if name and threat and perc and threat >= 0 and perc >= 0 then
        list[name] = { threat = threat, perc = perc, tank = tank == "1", melee = melee == "1" }
      end
    end
    -- class colours from the group
    for _, unit in ipairs(GroupUnits()) do
      local d = list[UnitName(unit) or ""]
      if d then
        local _, class = UnitClass(unit)
        d.class = UnitIsPlayer(unit) and class or nil
      end
    end
    th.list = list
    th.source = "server"
    th.updated = GetTime()
    th.Refresh()
    return true
  end

  function th.Ask()
    local channel = IsInRaid() and "RAID" or "PARTY"
    local send = C_ChatInfo and C_ChatInfo.SendAddonMessage or SendAddonMessage
    send(QUESTION, "limit=" .. num("bars", 10), channel)
    th.asked = (th.asked or 0) + 1
  end

  -- [[ window ]] --
  local f = CreateFrame("Frame", "pfThreatFrame", UIParent)
  th.frame = f
  f:SetFrameStrata("MEDIUM")
  f:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -220, 220)
  CreateBackdrop(f, nil, nil, .8)
  CreateBackdropShadow(f)
  f:Hide()
  f.title = f:CreateFontString(nil, "OVERLAY")
  f.title:SetFont(pfUI.font_default, C.global.font_size, "OUTLINE")
  f.title:SetPoint("TOPLEFT", 4, -3)
  f.title:SetPoint("TOPRIGHT", -4, -3)
  f.title:SetJustifyH("LEFT")
  f.title:SetHeight(C.global.font_size + 2)
  f.bars = {}
  -- what the meter is waiting for, when it has nothing to show
  f.status = f:CreateFontString(nil, "OVERLAY")
  f.status:SetFont(pfUI.font_default, C.global.font_size, "OUTLINE")
  f.status:SetPoint("CENTER", f, "CENTER", 0, -6)
  f.status:SetTextColor(.6, .6, .6)
  f.status:SetWidth(180)
  UpdateMovable(f)

  local function Bar(i)
    if f.bars[i] then return f.bars[i] end
    local b = CreateFrame("StatusBar", nil, f)
    b:SetStatusBarTexture("Interface\\AddOns\\pfUI\\img\\bar")
    b:SetMinMaxValues(0, 100)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.bg:SetColorTexture(0, 0, 0, .4)
    b.name = b:CreateFontString(nil, "OVERLAY")
    b.name:SetFont(pfUI.font_default, C.global.font_size, "OUTLINE")
    b.name:SetPoint("LEFT", 3, 0)
    b.name:SetJustifyH("LEFT")
    b.value = b:CreateFontString(nil, "OVERLAY")
    b.value:SetFont(pfUI.font_default, C.global.font_size, "OUTLINE")
    b.value:SetPoint("RIGHT", -3, 0)
    b.name:SetPoint("RIGHT", b.value, "LEFT", -4, 0)
    f.bars[i] = b
    return b
  end

  local function Short(n)
    if n >= 1000000 then return string.format("%.1fm", n / 1000000)
    elseif n >= 10000 then return string.format("%.1fk", n / 1000) end
    return tostring(math.floor(n + .5))
  end

  function th.Layout()
    local width, height, count = num("width", 200), num("height", 14), num("bars", 10)
    if th.docked then
      -- docked: the panel gives the size, as many bars as fit
      width = f:GetWidth()
      count = math.max(1, math.floor((f:GetHeight() - C.global.font_size - 8) / (height + 1)) - 1)
      th.dockedBars = count
    else
      f:SetWidth(width)
      f:SetHeight(C.global.font_size + 6 + (count + 1) * (height + 1) + 2)
    end
    for i = 1, count + 1 do
      local b = Bar(i)
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -(C.global.font_size + 6) - (i - 1) * (height + 1))
      b:SetWidth(width - 4)
      b:SetHeight(height)
    end
    for i = count + 2, table.getn(f.bars) do f.bars[i]:Hide() end
  end

  -- sorted: the aggro line among the players
  function th.Sorted()
    local rows = {}
    local tankThreat, me = 0, th.list[UnitName("player")]
    for name, d in pairs(th.list) do
      table.insert(rows, { name = name, d = d })
      if d.tank then tankThreat = d.threat end
    end
    if tankThreat > 0 then
      local melee = me and me.melee
      table.insert(rows, { name = AGGRO, d = { threat = tankThreat * (melee and 1.1 or 1.3), perc = melee and 110 or 130, aggro = true } })
    end
    table.sort(rows, function(a, b) return a.d.threat > b.d.threat end)
    return rows
  end

  function th.Refresh()
    if not f:IsShown() then return end
    local count = th.docked and th.dockedBars or num("bars", 10)
    local rows = th.Sorted()
    local top = rows[1] and rows[1].d.threat or 0
    f.title:SetText((UnitName("target") or "") .. (th.source == "server" and " |cff888888(Turtle)|r" or ""))
    for i = 1, count + 1 do
      local b = Bar(i)
      local row = rows[i]
      if row then
        local d = row.d
        b:SetValue(top > 0 and d.threat / top * 100 or 0)
        b.name:SetText(row.name)
        b.value:SetText(Short(d.threat) .. "  " .. math.floor(d.perc + .5) .. "%")
        if d.aggro then
          b:SetStatusBarColor(1, .1, .1, .8)
        else
          local color = d.class and RAID_CLASS_COLORS[d.class]
          if color then b:SetStatusBarColor(color.r, color.g, color.b, .8)
          elseif d.tank then b:SetStatusBarColor(.9, .5, .1, .8)
          else b:SetStatusBarColor(.5, .5, .5, .8) end
        end
        b:Show()
      else
        b:Hide()
      end
    end
    if rows[1] then
      f.status:SetText("")
    elseif not th.Active() then
      f.status:SetText(T["Threat shows in a fight, in a group"])
    elseif cfg().turtle == "1" then
      f.status:SetText(T["No threat from the game or the server yet"])
    else
      f.status:SetText(T["No threat from the game yet"])
    end
    th.Warn()
  end

  -- [[ warning: sound once when the player crosses the line ]] --
  function th.Warn()
    local me = th.list[UnitName("player")]
    local limit = num("warn", 85)
    if not me or me.tank or limit <= 0 then th.warned = nil return end
    if me.perc >= limit then
      if not th.warned then
        th.warned = true
        if cfg().sound == "1" then PlaySoundFile(SOUND, "SFX") end
        UIErrorsFrame:AddMessage(string.format(T["Threat %d%%"], math.floor(me.perc)), 1, .2, .2)
      end
    elseif me.perc < limit - 10 then
      th.warned = nil
    end
  end

  -- [[ when to show and ask ]] --
  function th.Active()
    return (IsInGroup() or cfg().solo == "1") and UnitExists("target") and UnitCanAttack("player", "target")
      and (UnitAffectingCombat("target") or UnitAffectingCombat("player"))
  end

  function th.Update()
    if th.test and th.test > GetTime() then th.Refresh() return end
    th.test = nil
    if not th.Active() then
      th.list = {}
      th.warned = nil
      if cfg().hideooc == "1" and not th.docked then f:Hide() else th.Refresh() end
      return
    end
    if not th.docked then f:Show() end
    -- (the server's answer, while it keeps coming, is the one shown)
    local serverRecent = th.source == "server" and th.updated and GetTime() - th.updated < 1.5
    if (serverRecent or not th.ReadNative()) and cfg().turtle == "1" and IsInGroup() then
      th.Ask() -- the answer comes as CHAT_MSG_ADDON
    end
    -- a server that stopped answering leaves stale numbers: drop them
    if th.updated and GetTime() - th.updated > 3 then th.list = {} end
    th.Refresh()
  end

  th:SetScript("OnUpdate", pfScript("OnUpdate", function(self)
    if (self.tick or 0) > GetTime() then return end
    self.tick = GetTime() + num("speed", .5)
    th.Update()
  end))

  for _, ev in ipairs({ "CHAT_MSG_ADDON", "PLAYER_TARGET_CHANGED", "PLAYER_REGEN_ENABLED" }) do th:RegisterEvent(ev) end
  th:SetScript("OnEvent", pfScript("OnEvent", function(self, event, prefix, msg)
    if event == "CHAT_MSG_ADDON" then
      th.prefixes = th.prefixes or {}
      if prefix then th.prefixes[prefix] = (th.prefixes[prefix] or 0) + 1 end
      if msg and string.find(msg, ANSWER, 1, true) then
        th.answers = (th.answers or 0) + 1
        th.lastAnswer = string.sub(msg, 1, 160)
        th.ReadPacket(msg)
      end
    elseif event == "PLAYER_TARGET_CHANGED" then
      th.list, th.updated, th.warned = {}, nil, nil
      self.tick = 0
    elseif event == "PLAYER_REGEN_ENABLED" then
      th.list, th.updated, th.warned = {}, nil, nil
      self.tick = 0
    end
  end))

  function th.UpdateConfig()
    th.Layout()
    if cfg().hideooc ~= "1" and not th.docked then f:Show() end
    th.Refresh()
  end
  th.Layout()
  if cfg().hideooc ~= "1" then f:Show() end

  -- a test: made-up threat for 15 seconds, to see the meter work and where it is
  function th.Test()
    local me = UnitName("player")
    local _, class = UnitClass("player")
    th.list = {
      [T["Tank"]] = { threat = 12000, perc = 100, tank = true, melee = true, class = "WARRIOR" },
      [me] = { threat = 9800, perc = 82, melee = true, class = class },
      [T["Healer"]] = { threat = 6100, perc = 51, class = "PRIEST" },
      [T["Mage"]] = { threat = 4300, perc = 36, class = "MAGE" },
    }
    th.source = "test"
    th.test = GetTime() + 15
    if not th.docked then f:Show() end
    th.Refresh()
  end
  -- /pfthreat info: what the game and the server gave so far, to tell why the meter stays empty
  function th.Info()
    local say = function(msg) DEFAULT_CHAT_FRAME:AddMessage("|cff33ffccpf|rUI threat: " .. msg) end
    say("group: " .. tostring(IsInGroup()) .. ", target: " .. tostring(UnitName("target")) ..
      ", can attack: " .. tostring(UnitExists("target") and UnitCanAttack("player", "target")) ..
      ", target in combat: " .. tostring(UnitAffectingCombat("target")))
    local tanking, status, scaled, raw, value
    if UnitDetailedThreatSituation and UnitExists("target") then
      tanking, status, scaled, raw, value = UnitDetailedThreatSituation("player", "target")
    end
    say("game's own threat on the target: " .. (value and (tostring(scaled) .. "% (" .. tostring(value) .. ")") or "none"))
    say("questions to the server (Turtle way): " .. (th.asked or 0) .. ", answers: " .. (th.answers or 0))
    if th.lastAnswer then say("last answer: " .. th.lastAnswer) end
    local seen = {}
    for prefix, n in pairs(th.prefixes or {}) do table.insert(seen, prefix .. " x" .. n) end
    say("addon messages seen: " .. (seen[1] and table.concat(seen, ", ") or "none"))
    say("source in use: " .. tostring(th.source or "none"))
  end

  _G.SLASH_PFTHREAT1 = "/pfthreat"
  SlashCmdList.PFTHREAT = function(msg)
    if string.lower(msg or "") == "info" then th.Info() else th.Test() end
  end

  -- docked in the right chat panel, like other meters (pfUI's meter dock: toggled with the panel's button)
  if cfg().dock == "1" then
    local dock = CreateFrame("Frame")
    dock:RegisterEvent("PLAYER_LOGIN")
    dock:SetScript("OnEvent", pfScript("OnEvent", function()
      if not (pfUI.thirdparty and pfUI.thirdparty.meters and pfUI.chat and pfUI.chat.right) then return end
      th.docked = true
      -- the panel places it: off unlock mode's list, which put every frame on it back on its own
      -- spot when unlock mode closed, and so took the meter out of the dock
      pfUI.api.RemoveMovable(f)
      -- on the chat panel's own background, like the chat and the meter beside it (its own dark box
      -- made one half black and reached past the middle)
      if f.backdrop then f.backdrop:SetAlpha(0) end
      if f.backdrop_shadow then f.backdrop_shadow:SetAlpha(0) end
      local meters = pfUI.thirdparty.meters
      C.thirdparty.pfthreat = C.thirdparty.pfthreat or {}
      C.thirdparty.pfthreat.dock = "1"
      meters:RegisterMeter("threat", { "pfthreat", "pfUI", f,
        function() meters:Place(f); th.Layout(); th.Refresh() end,          -- alone in the panel
        function() meters:Place(f, "LEFT"); th.Layout(); th.Refresh() end,  -- beside a damage meter
        function() f:Show(); th.Layout(); th.Refresh() end,
        function() f:Hide() end,
      })
    end))
  end
end)
