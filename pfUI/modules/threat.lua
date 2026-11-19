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
      if value then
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
    for entry in string.gmatch(msg, "[^;]+") do
      local name, tank, threat, perc, melee = string.match(entry, "^([^:]+):(%d):(%d+):(%d+):(%d)")
      if name then
        list[name] = { threat = tonumber(threat), perc = tonumber(perc), tank = tank == "1", melee = melee == "1" }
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
    f:SetWidth(width)
    f:SetHeight(C.global.font_size + 6 + (count + 1) * (height + 1) + 2)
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
    local count = num("bars", 10)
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
    if not th.Active() then
      th.list = {}
      th.warned = nil
      if cfg().hideooc == "1" then f:Hide() else th.Refresh() end
      return
    end
    f:Show()
    if not th.ReadNative() and cfg().turtle == "1" and IsInGroup() then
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
      if msg and string.find(msg, ANSWER, 1, true) then th.ReadPacket(msg) end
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
    if cfg().hideooc ~= "1" then f:Show() end
    th.Refresh()
  end
  th.Layout()
  if cfg().hideooc ~= "1" then f:Show() end
end)
