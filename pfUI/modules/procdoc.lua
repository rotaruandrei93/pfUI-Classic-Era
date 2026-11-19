-- Proc alerts: big pulsing pictures around the character while a proc is up (Clearcasting, Shadow
-- Trance, Overpower, ...), with the seconds left and a sound.
--
-- From ProcDoc (by Clempton, Clumpton, Fruiter, Poot, Zeph and rexarlet), rebuilt for the 1.14
-- client: its proc lists, pictures, alert styles and settings are kept (procdoc_data.lua and
-- img/procdoc, made by tools/procdoc_data.py). What changed:
--  * buffs: 1.12 had no buff names, so ProcDoc read each buff's tooltip several times a second;
--    1.14's UnitBuff gives the name, stacks and the time it ends, read on UNIT_AURA only.
--  * spells that become usable (Overpower, Riposte, Execute, ...): ProcDoc looked for the spell's
--    icon on the action bars (an icon path; 1.14 reports file numbers) and asked the bar slot;
--    here IsUsableSpell asks about the spell itself, which also works when it is on no bar.
--  * the pulse follows the time, not the frame rate.
--  * the sound plays on the effects channel; ProcDoc changed the game's volume setting around it.
pfUI:RegisterModule("procdoc", function ()
  if not pfUI_Compat114 then return end
  local data = pfUI.procdoc_data
  if not data then return end
  if IsAddOnLoaded("ProcDoc") then return end

  local _, class = UnitClass("player")
  local buffProcs = data.PROC_DATA[class] or {}
  local actionProcs = data.ACTION_PROCS[class] or {}
  local HOT_STREAK = "Hot Streak"
  local HOT_STREAK_SIDE = "Interface\\AddOns\\pfUI\\img\\procdoc\\WarriorRevenge.tga"
  local HOT_STREAK_TOP = "Interface\\AddOns\\pfUI\\img\\procdoc\\MageHotStreak.tga"
  local SOUND = "Interface\\AddOns\\pfUI\\img\\procdoc\\SpellAlert.ogg"

  pfUI.procdoc = pfUI.procdoc or {}
  local procdoc = pfUI.procdoc
  procdoc.buffProcs, procdoc.actionProcs = buffProcs, actionProcs

  local function Num(key, default) return tonumber(C.procdoc[key]) or default end
  -- a proc switched off in the settings (Combat > Proc Alerts)
  local function Enabled(name)
    return not (C.procdoc.procs and C.procdoc.procs[name] == "0")
  end
  procdoc.Enabled = Enabled

  local root = CreateFrame("Frame", "pfProcDoc", UIParent)
  root:SetFrameStrata("LOW")
  root:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  root:SetSize(1, 1)
  procdoc.root = root

  -- [[ alerts ]] ---------------------------------------------------------------------------------
  -- each style: the pictures it draws { x, y, mirrored }, from the top and side offsets
  local function Layout(style)
    local top, side = Num("topoffset", 70), Num("sideoffset", 60)
    if style == "TOP" or style == "TOP_ROTATED" then return 256, 128, { { 0, top } } end
    if style == "TOP2" then return 256, 128, { { 0, top + 50 } } end
    if style == "SIDES" then return 128, 256, { { -side, top - 150 }, { side, top - 150, true } } end
    if style == "SIDES2" then return 128, 256, { { -(side + 50), top - 150 }, { side + 50, top - 150, true } } end
    if style == "LEFT" then return 128, 256, { { -(side + 50), top - 150 } } end
    if style == "RIGHT" then return 128, 256, { { side + 50, top - 150, true } } end
    return 128, 256, { { -side, top - 150 }, { side, top - 150, true } }
  end

  local alerts = {}   -- [key] = alert (a buff name, a spell name, or a Hot Streak part)
  procdoc.alerts = alerts

  local function Alert(key, style)
    local a = alerts[key]
    if a and a.style == style then return a end
    a = a or { textures = {}, timers = {} }
    a.style = style
    a.width, a.height, a.spots = Layout(style)
    for i, spot in ipairs(a.spots) do
      local tex = a.textures[i] or root:CreateTexture(nil, "OVERLAY")
      tex:ClearAllPoints()
      tex:SetPoint("CENTER", root, "CENTER", spot[1], spot[2])
      if style == "TOP_ROTATED" then
        tex:SetTexCoord(0, 1, 1, 1, 0, 0, 1, 0)
      elseif spot[3] then
        tex:SetTexCoord(1, 0, 0, 1)
      else
        tex:SetTexCoord(0, 1, 0, 1)
      end
      tex:Hide()
      a.textures[i] = tex
      local fs = a.timers[i] or root:CreateFontString(nil, "OVERLAY")
      fs:SetFont(pfUI.font_default, 20, "OUTLINE")
      fs:SetTextColor(1, 1, 0)
      fs:ClearAllPoints()
      fs:SetPoint("CENTER", tex, "CENTER", 0, 0)
      fs:Hide()
      a.timers[i] = fs
    end
    for i = #a.spots + 1, #a.textures do a.textures[i]:Hide(); a.timers[i]:Hide() end
    if not a.stack then
      a.stack = root:CreateFontString(nil, "OVERLAY")
      a.stack:SetFont(pfUI.font_default, 16, "OUTLINE")
    end
    a.stack:ClearAllPoints()
    a.stack:SetPoint("BOTTOM", a.timers[1], "TOP", 0, 2)
    a.stack:Hide()
    alerts[key] = a
    return a
  end

  local active = {} -- the alerts showing: [alert] = true
  local Pulse, pulseScript

  local function Show(key, style, picture, ends, stacks)
    local a = Alert(key, style)
    local fresh = not a.shown
    a.shown, a.ends, a.stacks = true, ends, stacks
    for i = 1, #a.spots do
      a.textures[i]:SetTexture(picture)
      a.textures[i]:Show()
    end
    if fresh then
      a.phase = 0
      if C.procdoc.sound == "1" then PlaySoundFile(SOUND, "SFX") end
    end
    active[a] = true
    -- (wrapped once, as pfUI's handlers are)
    pulseScript = pulseScript or pfScript("OnUpdate", function(...) return Pulse(...) end)
    root:SetScript("OnUpdate", pulseScript)
    return a
  end

  local function Hide(key)
    local a = alerts[key]
    if not a or not a.shown then return end
    a.shown = nil
    for i = 1, #a.textures do a.textures[i]:Hide(); a.timers[i]:Hide() end
    a.stack:Hide()
    active[a] = nil
  end
  procdoc.Show, procdoc.Hide = Show, Hide

  -- the pulse: transparency and size swing between their minimum and maximum (ProcDoc's step of
  -- 0.01 x speed per frame, at 60 frames a second)
  Pulse = function(self, elapsed)
    local minA, maxA = Num("minalpha", .8), Num("maxalpha", 1)
    local minS, maxS = Num("minscale", .9), Num("maxscale", 1)
    if maxA <= minA then maxA = minA + .01 end
    local rate = .01 * Num("pulsespeed", .4) * 60 / (maxA - minA)
    local now, any = GetTime(), false
    for a in pairs(active) do
      any = true
      a.phase = (a.phase + (elapsed or 0) * rate) % 2
      local frac = a.phase <= 1 and a.phase or 2 - a.phase
      local alpha, scale = minA + frac * (maxA - minA), minS + frac * (maxS - minS)
      local left = a.ends and a.ends - now
      for i = 1, #a.spots do
        local tex = a.textures[i]
        tex:SetAlpha(alpha)
        tex:SetSize(a.width * scale, a.height * scale)
        local fs = a.timers[i]
        if left and C.procdoc.timers == "1" then
          fs:SetText(math.max(0, math.floor(left + .0001)))
          fs:Show()
        else
          fs:Hide()
        end
      end
      if a.stacks and a.stacks > 1 then a.stack:SetText(a.stacks); a.stack:Show() else a.stack:Hide() end
      -- an action proc's alert ends with its time (a buff's ends with the buff)
      if a.timed and left and left < -1 then
        for key, b in pairs(alerts) do if b == a then Hide(key) end end
      end
    end
    if not any then self:SetScript("OnUpdate", nil) end
  end

  -- [[ buffs ]] ----------------------------------------------------------------------------------
  local function ScanBuffs()
    local seen, hotStreak = {}, 0
    local now = GetTime()
    for i = 1, 40 do
      local name, _, count, _, duration, expires = UnitBuff("player", i)
      if not name then break end
      for _, proc in ipairs(buffProcs) do
        if proc.buffName == name and proc.buffName ~= HOT_STREAK and Enabled(proc.buffName) then
          local ends = duration and duration > 0 and expires and expires > now and expires or nil
          Show(proc.buffName, proc.alertStyle or "SIDES", proc.alertTexturePath, ends, count)
          seen[proc.buffName] = true
        end
      end
      if name == HOT_STREAK then hotStreak = math.max(hotStreak, count or 1) end
    end
    for _, proc in ipairs(buffProcs) do
      if not seen[proc.buffName] then Hide(proc.buffName) end
    end
    -- Hot Streak (Turtle WoW's stacking mage proc): 3 stacks left, 4 both sides, 5 also the top
    local on = class == "MAGE" and Enabled(HOT_STREAK)
    if on and hotStreak >= 3 then Show("hs:left", "LEFT", HOT_STREAK_SIDE) else Hide("hs:left") end
    if on and hotStreak >= 4 then Show("hs:right", "RIGHT", HOT_STREAK_SIDE) else Hide("hs:right") end
    if on and hotStreak >= 5 then Show("hs:top", "TOP2", HOT_STREAK_TOP) else Hide("hs:top") end
  end
  procdoc.ScanBuffs = ScanBuffs

  -- [[ spells that become usable ]] -----------------------------------------------------------
  local function SpellReady(proc)
    local name = proc.spellName
    if not name or not GetSpellInfo(name) then return false end
    local start, duration = GetSpellCooldown(name)
    local cooling = start and start > 0 and duration and duration > 1.5
    if proc.useSpellbook then
      -- (Judgement, Hammer of Justice: in combat, whenever the cooldown is over)
      return UnitAffectingCombat("player") and not cooling
    end
    local usable = IsUsableSpell(name)
    if usable and proc.useSpellbookForCooldown and cooling then usable = false end
    return usable and true or false
  end

  local function ScanSpells()
    local now = GetTime()
    for _, proc in ipairs(actionProcs) do
      local key = "spell:" .. (proc.spellName or proc.buffName)
      if Enabled(proc.buffName) and SpellReady(proc) then
        local a = alerts[key]
        if not (a and a.shown) then
          local duration = data.ACTION_PROC_DEFAULT_DURATIONS[proc.spellName]
          if C.procdoc.durations and tonumber(C.procdoc.durations[proc.spellName]) then
            duration = tonumber(C.procdoc.durations[proc.spellName])
          end
          a = Show(key, proc.alertStyle or "SIDES", proc.alertTexturePath, duration and now + duration or nil)
          a.timed = duration and true or nil
        end
      else
        Hide(key)
      end
    end
  end
  procdoc.ScanSpells = ScanSpells

  -- [[ events ]] -----------------------------------------------------------------------------
  local events = CreateFrame("Frame")
  events:RegisterEvent("PLAYER_ENTERING_WORLD")
  events:RegisterUnitEvent("UNIT_AURA", "player")
  if #actionProcs > 0 then
    for _, e in ipairs({ "SPELL_UPDATE_USABLE", "SPELL_UPDATE_COOLDOWN", "ACTIONBAR_UPDATE_USABLE",
      "PLAYER_TARGET_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
      events:RegisterEvent(e)
    end
  end
  events:SetScript("OnEvent", pfScript("OnEvent", function(_, event)
    if event == "UNIT_AURA" then ScanBuffs() return end
    if event == "PLAYER_ENTERING_WORLD" then ScanBuffs() end
    if #actionProcs > 0 then ScanSpells() end
  end))

  -- settings changed (Combat > Proc Alerts): the alerts are laid out again with the new offsets
  function procdoc.UpdateConfig()
    for key, a in pairs(alerts) do
      local style, shown = a.style, a.shown
      a.style = nil
      Alert(key, style)
      if shown then for i = 1, #a.spots do a.textures[i]:Show() end end
    end
    ScanBuffs()
    if #actionProcs > 0 then ScanSpells() end
  end

  -- [ test ]: each of the class's procs for three seconds (Combat > Proc Alerts)
  function procdoc:Test()
    local now = GetTime()
    local list = {}
    for _, p in ipairs(buffProcs) do table.insert(list, p) end
    for _, p in ipairs(actionProcs) do table.insert(list, p) end
    for i, proc in ipairs(list) do
      C_Timer.After((i - 1) * 3, function()
        local a = Show("test", proc.alertStyle or "SIDES", proc.alertTexturePath, GetTime() + 3)
        a.timed = true
      end)
    end
    if #list == 0 then DEFAULT_CHAT_FRAME:AddMessage("|cff33ffccpf|rUI: " .. T["Your class has no proc alerts"]) end
  end
end)
