pfUI:RegisterModule("marktracking", function ()
  local rawborder, border = GetBorderSize()

  local markerOrder = { 8, 7, 6, 5, 4, 3, 2, 1 } -- skull, cross, square, moon, triangle, diamond, circle, star
  local markerTokens = {}  -- [i] = "markN"
  local markerIndex = {}   -- ["markN"] = i, for the event handler's arg1

  local markerConfigKeys = {
    "raidmarkercolor_star",
    "raidmarkercolor_circle",
    "raidmarkercolor_diamond",
    "raidmarkercolor_triangle",
    "raidmarkercolor_moon",
    "raidmarkercolor_square",
    "raidmarkercolor_cross",
    "raidmarkercolor_skull",
  }

  local markerColors = {}
  for i, markKey in ipairs(markerConfigKeys) do
    markerTokens[i] = "mark" .. i
    markerIndex[markerTokens[i]] = i
    local r, g, b, a = GetStringColor(C.unitframes[markKey])
    markerColors[i] = { tonumber(r), tonumber(g), tonumber(b), tonumber(a) }
  end

  local FALLBACK_INTERVAL = 1.0  -- safety net for units that come into range after marker was set
  local isUnlocked = false
  local ROW_HEIGHT = tonumber(C.unitframes.raidmarkerheight) or 14
  local BAR_WIDTH = tonumber(C.unitframes.raidmarkerwidth) or 80
  local GROW = C.unitframes.raidmarkergrow or "down"
  local rm_texture = C.unitframes.raidmarkertexture or "Interface\\AddOns\\pfUI\\img\\bar"
  local rm_fontsize = tonumber(C.unitframes.raidmarkerfontsize) or 12
  local rm_showpct = C.unitframes.raidmarkershowpct ~= "0"
  local rm_showname = C.unitframes.raidmarkershowname ~= "0"
  local rm_showportrait = C.unitframes.raidmarkershowportrait ~= "0"
  local PORTRAIT_SIZE = ROW_HEIGHT

  -- Cache for shortened names: markerIndex -> { name, short }
  local nameCache = {}

  local function ShortenName(name, row)
    if not name or name == "" then return "" end
    local barWidth = row.health:GetUnscaledWidth()
    if barWidth < 1 then barWidth = BAR_WIDTH end
    local available = barWidth - 4
    if rm_showpct then available = available - 32 end
    if available < 10 then return nil end
    row.nametext:SetText(name)
    if row.nametext:GetStringWidth() <= available then return name end
    for len = strlen(name) - 1, 1, -1 do
      local short = strsub(name, 1, len) .. "."
      row.nametext:SetText(short)
      if row.nametext:GetStringWidth() <= available then return short end
    end
    return strsub(name, 1, 1) .. "."
  end

  local TOTAL_ROW_WIDTH = BAR_WIDTH + 20 + (rm_showportrait and (PORTRAIT_SIZE + 2) or 0)

  -- Container frame
    -- Migrate position from old frame name (RaidMarkers -> MarkTracking)
  if C.position and C.position["pfMarkerTracker"] and not C.position["pfMarkTracking"] then
    C.position["pfMarkTracking"] = C.position["pfMarkerTracker"]
  end

pfUI.marktracking = CreateFrame("Frame", "pfMarkTracking", UIParent)
  pfUI.marktracking:SetFrameStrata("MEDIUM")
  if GROW == "up" then
    pfUI.marktracking:SetPoint("BOTTOM", UIParent, "CENTER", 0, 0)
  else
    pfUI.marktracking:SetPoint("TOP", UIParent, "CENTER", 0, 0)
  end
  pfUI.marktracking:SetSize(TOTAL_ROW_WIDTH, 8 * (ROW_HEIGHT + 1) + border * 2 - 1)
  pfUI.marktracking:Hide()

  CreateBackdrop(pfUI.marktracking)
  CreateBackdropShadow(pfUI.marktracking)
  UpdateMovable(pfUI.marktracking)

  pfUI.marktracking:SetScript("OnMouseUp", pfScript("OnMouseUp", function()
    if pfUI.unlock and pfUI.unlock:IsShown() then
      this:StopMovingOrSizing()
      local _, _, _, x, y = this:GetPoint()
      this:ClearAllPoints()
      this:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", math.floor(x + 0.5), math.floor(y + 0.5))
      C.position["pfMarkTracking"] = C.position["pfMarkTracking"] or {}
      C.position["pfMarkTracking"]["anchor"] = "BOTTOMRIGHT"
      C.position["pfMarkTracking"]["xpos"] = math.floor(x + 0.5)
      C.position["pfMarkTracking"]["ypos"] = math.floor(y + 0.5)
    end
  end))

  -- Create 8 marker rows
  pfUI.marktracking.rows = {}
  for idx = 1, 8 do
    local i = markerOrder[idx]

    local row = CreateFrame("Button", nil, pfUI.marktracking)
    row:SetSize(TOTAL_ROW_WIDTH, ROW_HEIGHT)
    row:Hide()


    -- raid icon
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(ROW_HEIGHT, ROW_HEIGHT)
    row.icon:SetPoint("LEFT", row, "LEFT", 1, 0)
    local markTex = C.unitframes.blizzard_raidicons == "1" and "Interface\\TargetingFrame\\UI-RaidTargetingIcons" or pfUI.media["img:raidicons"]
    row.icon:SetTexture(markTex)
    SetRaidTargetIconTexture(row.icon, i)

    -- portrait (right side)
    row.portrait = row:CreateTexture(nil, "ARTWORK")
    row.portrait:SetSize(PORTRAIT_SIZE, PORTRAIT_SIZE)
    row.portrait:SetPoint("RIGHT", row, "RIGHT", -1, 0)
    row.portrait:SetTexCoord(.1, .9, .1, .9)
    if not rm_showportrait then row.portrait:Hide() end

    -- health bar
    row.health = CreateFrame("StatusBar", nil, row)
    row.health:SetPoint("LEFT", row.icon, "RIGHT", 2, 0)
    if rm_showportrait then
      row.health:SetPoint("RIGHT", row.portrait, "LEFT", -2, 0)
    else
      row.health:SetPoint("RIGHT", row, "RIGHT", -1, 0)
    end
    row.health:SetHeight(ROW_HEIGHT)
    row.health:SetMinMaxValues(0, 1)
    row.health:SetValue(1)
    row.health:SetStatusBarTexture(rm_texture)
    local c = markerColors[i]
    row.health:SetStatusBarColor(c[1] * 0.5, c[2] * 0.5, c[3] * 0.5, c[4] or 0.9)

    -- name text (left)
    row.nametext = row.health:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.nametext:SetPoint("LEFT", row.health, "LEFT", 2, 0)
    row.nametext:SetFont(pfUI.font_default, rm_fontsize, "OUTLINE")
    row.nametext:SetTextColor(1, 1, 1, 1)
    row.nametext:SetJustifyH("LEFT")
    row.nametext:SetText("")
    if not rm_showname then row.nametext:Hide() end

    -- hp text (right)
    row.hptext = row.health:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.hptext:SetPoint("RIGHT", row.health, "RIGHT", -2, 0)
    row.hptext:SetFont(pfUI.font_default, rm_fontsize, "OUTLINE")
    row.hptext:SetTextColor(1, 1, 1, 1)
    row.hptext:SetJustifyH("RIGHT")
    row.hptext:SetText("")
    if not rm_showpct then row.hptext:Hide() end

    CreateBackdrop(row.health)

    -- the click: a secure button over the row targets the marked mob. The row itself is not secure
    -- (it moves, shows and hides in combat, which secure frames cannot); the button follows it by
    -- its anchors, and its target (by name) changes out of combat only (pfUI.api.AfterCombat).
    -- A row without a mob goes off the screen, and its button with it (MoveAway).
    row:RegisterForClicks()
    row.click = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
    row.click:SetAllPoints(row)
    row.click:SetFrameStrata(pfUI.marktracking:GetFrameStrata())
    row.click:SetFrameLevel(row:GetFrameLevel() + 10)
    row.click:RegisterForClicks("LeftButtonUp")
    row.click:SetAttribute("type1", "macro")
    row.click:SetAttribute("macrotext1", "")

    row.markerIndex = i
    row.label = "mark"  -- enables /pfcast mouseover support via GetMouseFocus()
    row.id = i
    pfUI.marktracking.rows[i] = row
  end

  -- 1.14 has no markN units (ClassicAPI's): the mark is looked up on the units that can point at
  -- it, nameplates included, and that unit's token stands in for markN until the next update.
  -- Rows cannot target on click there: they come and go in combat, which secure buttons cannot.
  local RESOLVE = pfUI_Compat114 and true or nil
  local function Candidates()
    local list = { "target", "focus", "mouseover", "targettarget", "pettarget" }
    if IsInRaid() then
      for n = 1, GetNumGroupMembers() do table.insert(list, "raid" .. n .. "target") end
    else
      for n = 1, GetNumSubgroupMembers() do table.insert(list, "party" .. n .. "target") end
    end
    if C_NamePlate and C_NamePlate.GetNamePlates then
      for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
        if plate.namePlateUnitToken then table.insert(list, plate.namePlateUnitToken) end
      end
    end
    return list
  end
  -- A mark is remembered (by the mob's GUID, with its name and last health) after no unit shows it
  -- any more, until the mob dies (combat log), is seen without that mark, the mark is seen on another
  -- mob, or the zone changes: so it stays listed when it is not targeted.
  local known = {} -- [mark] = { guid =, name =, pct = }
  pfUI.marktracking.known = known
  local function ResolveMarks()
    for i = 1, 8 do markerTokens[i] = "none" end
    for _, unit in ipairs(Candidates()) do
      if UnitExists(unit) then
        local mark = GetRaidTargetIndex(unit)
        local guid = UnitGUID(unit)
        if mark and markerTokens[mark] == "none" then
          markerTokens[mark] = unit
          local hp, maxhp = UnitHealth(unit), UnitHealthMax(unit)
          known[mark] = { guid = guid, name = UnitName(unit), pct = maxhp and maxhp > 0 and hp / maxhp or 1 }
          if UnitIsDead(unit) then known[mark] = nil end
        end
        -- this mob is seen without the mark it was remembered with: unmarked (or marked anew)
        for i = 1, 8 do
          if known[i] and known[i].guid == guid and mark ~= i then known[i] = nil end
        end
      end
    end
  end

  -- the name a row's click targets (out of combat: a secure attribute)
  local clickName = {}
  local function SetClickName(row, name)
    if clickName[row] == (name or "") then return end
    clickName[row] = name or ""
    pfUI.api.AfterCombat("marktracking" .. row.id, function()
      row.click:SetAttribute("macrotext1", clickName[row] ~= "" and ("/targetexact " .. clickName[row]) or "")
    end)
  end
  -- a row without a mob: off the screen, so its (secure, always shown) click is nowhere
  local function MoveAway(row)
    SetClickName(row, nil)
    -- (once: moving an empty row away again on every poll made the game lay it out again)
    if row.away then return end
    row.away = true
    row:Hide()
    row:ClearAllPoints()
    row:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", -100, -100)
  end

  -- (hidden while Cursive is on: it lists the same marked mobs; pfUI.marktracking:SetSuppressed)
  local suppressed = pfUI_Cursive_On and pfUI_Cursive_On() or false

  local function UpdateDisplay()
    if isUnlocked then return end
    if suppressed then pfUI.marktracking:Hide() return end
    if RESOLVE then ResolveMarks() end
    local anyActive = false
    local visibleCount = 0
    local prevRow

    for idx = 1, 8 do
      local i = markerOrder[idx]
      local row = pfUI.marktracking.rows[i]
      local token = markerTokens[i]

      if UnitExists(token) and not UnitIsDead(token) then
        local hp, maxhp = UnitHealth(token), UnitHealthMax(token)
        SetClickName(row, UnitName(token))

        if hp and maxhp and maxhp > 0 and hp > 0 then
          local pct = hp / maxhp
          row.health:SetValue(pct)

          if rm_showname then
            local name = UnitName(token)
            local cached = nameCache[i]
            if not cached or cached.name ~= name then
              local short = ShortenName(name, row)
              if short then
                nameCache[i] = { name = name, short = short }
              end
            end
            row.nametext:SetText(nameCache[i] and nameCache[i].short or "")
          end

          if rm_showpct then
            row.hptext:SetText(math.ceil(pct * 100) .. "%")
          end

          if rm_showportrait then
            SetPortraitTexture(row.portrait, token)
          end

          row.away = nil
          row:ClearAllPoints()
          if GROW == "up" then
            if prevRow then
              row:SetPoint("BOTTOM", prevRow, "TOP", 0, 1)
            else
              row:SetPoint("BOTTOM", pfUI.marktracking, "BOTTOM", 0, border)
            end
          else
            if prevRow then
              row:SetPoint("TOP", prevRow, "BOTTOM", 0, -1)
            else
              row:SetPoint("TOP", pfUI.marktracking, "TOP", 0, -border)
            end
          end
          row:SetAlpha(1)
          row:Show()
          SetRaidTargetIconTexture(row.icon, i)
          prevRow = row
          anyActive = true
          visibleCount = visibleCount + 1
        else
          MoveAway(row)
        end
      elseif RESOLVE and known[i] then
        -- not on any unit now: the remembered mob, its last health, dimmed
        local k = known[i]
        SetClickName(row, k.name)
        row.health:SetValue(k.pct or 1)
        if rm_showname then
          local cached = nameCache[i]
          if not cached or cached.name ~= k.name then
            local short = ShortenName(k.name, row)
            if short then nameCache[i] = { name = k.name, short = short } end
          end
          row.nametext:SetText(nameCache[i] and nameCache[i].short or "")
        end
        if rm_showpct then row.hptext:SetText(math.ceil((k.pct or 1) * 100) .. "%") end
        row.away = nil
        row:ClearAllPoints()
        if GROW == "up" then
          if prevRow then row:SetPoint("BOTTOM", prevRow, "TOP", 0, 1) else row:SetPoint("BOTTOM", pfUI.marktracking, "BOTTOM", 0, border) end
        else
          if prevRow then row:SetPoint("TOP", prevRow, "BOTTOM", 0, -1) else row:SetPoint("TOP", pfUI.marktracking, "TOP", 0, -border) end
        end
        row:SetAlpha(.6)
        row:Show()
        SetRaidTargetIconTexture(row.icon, i)
        prevRow = row
        anyActive = true
        visibleCount = visibleCount + 1
      else
        nameCache[i] = nil
        MoveAway(row)
      end
    end

    if anyActive then
      pfUI.marktracking:SetHeight(visibleCount * (ROW_HEIGHT + 1) + border * 2 - 1)
      pfUI.marktracking:Show()
    elseif not (pfUI.unlock and pfUI.unlock:IsShown()) then
      pfUI.marktracking:Hide()
    end
  end

  -- Fast per-row refresh for a single mark's UNIT_HEALTH/UNIT_MAXHEALTH: moves
  -- just the bar + hp text. If the mark's visibility flips (comes into range,
  -- dies, hp crosses 0) the visible rows re-pack, so hand off to UpdateDisplay.
  local function UpdateRow(i)
    if isUnlocked or suppressed then return end
    local row = pfUI.marktracking.rows[i]
    if not row then return end
    local token = markerTokens[i]
    local hp, maxhp = UnitHealth(token), UnitHealthMax(token)
    local shouldShow = UnitExists(token) and not UnitIsDead(token)
                       and hp and maxhp and maxhp > 0 and hp > 0 and true or false
    if shouldShow ~= (row:IsShown() and true or false) then
      UpdateDisplay()
      return
    end
    if not shouldShow then return end
    local pct = hp / maxhp
    row.health:SetValue(pct)
    if rm_showpct then row.hptext:SetText(math.ceil(pct * 100) .. "%") end
  end

  -- Unlock mode: show fixed 1-row placeholder so positioning works correctly
  if pfUI.unlock then
    pfUI.unlock:HookScript("OnShow", pfScript("OnShow", function()
      isUnlocked = true
      -- hide all rows, show container at 1-row height as drag handle
      for i = 1, 8 do
        MoveAway(pfUI.marktracking.rows[i])
      end
      pfUI.marktracking:SetHeight(ROW_HEIGHT + border * 2)
      pfUI.marktracking:Show()
    end))

    pfUI.unlock:HookScript("OnHide", pfScript("OnHide", function()
      isUnlocked = false
      UpdateDisplay()
    end))
  end

  -- Event-driven scanner frame
  local scanner = CreateFrame("Frame")

  -- Fallback poll: catches units that come into range AFTER a marker was set
  -- (no event fires for that case, so we need this safety net). UpdateDisplay
  -- is a full eight-row rebuild, so it exists only while grouped -- raid markers
  -- are a group feature and there is nothing to discover alone. The group events
  -- below start and cancel it, so outside a group there is no timer queued at
  -- all rather than one waking every second to return early.
  --
  -- Deliberately NOT keyed on a mark being visible: a marker set on a unit that
  -- is out of range shows no row, and that is exactly what this poll catches.
  local poll
  local function UpdatePoll()
    -- (1.14: the marks are polled, solo too: the units that carry them change all the time)
    local grouped = (IsInGroup() or RESOLVE) and not suppressed
    if grouped and not poll then
      poll = C_Timer.NewTicker(RESOLVE and .25 or FALLBACK_INTERVAL, UpdateDisplay)
    elseif not grouped and poll then
      poll:Cancel()
      poll = nil
    end
  end

  -- RAID_TARGET_UPDATE: a raid marker was set/cleared -> full refresh
  -- PLAYER_ENTERING_WORLD: login/reload/zone -> full refresh
  -- PARTY_MEMBERS_CHANGED/RAID_ROSTER_UPDATE: joined or left a group -> the rows
  --   can change, and the fallback poll starts or stops with it
  -- UNIT_HEALTH/UNIT_MAXHEALTH: filtered to the eight mark tokens, so arg1 is
  --   always "markN" and we refresh just that row (UpdateRow) instead of
  --   rescanning all eight.
  scanner:RegisterEvent("RAID_TARGET_UPDATE")
  scanner:RegisterEvent("PLAYER_ENTERING_WORLD")
  scanner:RegisterEvent("PARTY_MEMBERS_CHANGED")
  scanner:RegisterEvent("RAID_ROSTER_UPDATE")
  if not RESOLVE then
    scanner:RegisterUnitEvent("UNIT_HEALTH", "mark1", "mark2", "mark3", "mark4", "mark5", "mark6", "mark7", "mark8")
    scanner:RegisterUnitEvent("UNIT_MAXHEALTH", "mark1", "mark2", "mark3", "mark4", "mark5", "mark6", "mark7", "mark8")
  end

  if RESOLVE then
    scanner:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
  end

  scanner:SetScript("OnEvent", pfScript("OnEvent", function()
    if event == "COMBAT_LOG_EVENT_UNFILTERED" then
      local _, sub, _, _, _, _, _, destGUID = CombatLogGetCurrentEventInfo()
      if sub == "UNIT_DIED" or sub == "UNIT_DESTROYED" then
        for i = 1, 8 do
          if known[i] and known[i].guid == destGUID then known[i] = nil; UpdateDisplay() end
        end
      end
      return
    end
    if event == "PLAYER_ENTERING_WORLD" then
      for i = 1, 8 do known[i] = nil end
    end
    if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
      -- arg1 is one of the eight tokens we registered for, so this is a lookup
      -- rather than a parse -- string.match would allocate a capture and
      -- tonumber would parse it, on every health tick of every marked unit.
      local i = arg1 and markerIndex[arg1]
      if i then UpdateRow(i) end
      return
    end
    if event ~= "RAID_TARGET_UPDATE" then UpdatePoll() end
    UpdateDisplay()
  end))

  function pfUI.marktracking:SetSuppressed(on)
    suppressed = on and true or false
    UpdatePoll()
    UpdateDisplay()
  end
end)
