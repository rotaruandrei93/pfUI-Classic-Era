-- Auto marking: save the raid marks of a pack once, and mark the whole pack again with one key or
-- by holding Shift+Ctrl (or Shift+Alt) over one of its mobs; plus marks some encounters set by
-- themselves (the biggest Core Hound, boss adds that respawn, ...).
--
-- From AutoMarker (MarcelineVQ / Weird Vibes), rebuilt for the 1.14 client:
--  * AutoMarker needed SuperWoW or Nampower to mark a mob by its GUID without targeting it. The
--    1.14 client marks units only through their unit names, so a pack is marked through what the
--    client can point at: the target, the mouse-over, every visible nameplate and the group's
--    targets. Turn nameplates on to reach a whole pack.
--  * Its built-in packs (about 1,800 mobs) name each mob by its Turtle WoW spawn GUID; other servers
--    number their spawns differently, so they are not carried over. Packs are made here with the
--    same commands (/am set, add, sweep) and kept per realm.
--  * Its encounter rules that knew mobs by Turtle WoW GUID patterns are left out; the rules that
--    know mobs by name are kept: the Core Hound with the most health gets the skull (Molten Core),
--    Flame Keepers (Blackrock Depths), Ironbark Protectors (Dire Maul), Spawn of Fankriss and the
--    Skeram clones (Ahn'Qiraj), Soldiers of the Frozen Wastes, Razuvious', Anub'Rekhan's and
--    Faerlina's adds (Naxxramas), Arlokk (Zul'Gurub), and the Jed Runewatcher notice.
--  * Marking alone needs nothing on 1.14 (AutoMarker replaced the unit menu functions for it).
pfUI:RegisterModule("automarker", function ()
  if not pfUI_Compat114 then return end
  if IsAddOnLoaded("AutoMarker") then return end

  _G.pfUI_automarker = _G.pfUI_automarker or {}
  local realm = GetRealmName() or "?"
  _G.pfUI_automarker[realm] = _G.pfUI_automarker[realm] or {}
  local db = _G.pfUI_automarker[realm]
  db.packs = db.packs or {} -- [zone][pack] = { [guid] = mark }
  db.order = db.order or {} -- [zone] = { pack, ... } in the order they were made

  pfUI.automarker = pfUI.automarker or {}
  local am = pfUI.automarker
  am.db = db

  local MARKS = { [0] = T["Unmarked"], RAID_TARGET_1, RAID_TARGET_2, RAID_TARGET_3, RAID_TARGET_4,
    RAID_TARGET_5, RAID_TARGET_6, RAID_TARGET_7, RAID_TARGET_8 }
  local function Print(msg) DEFAULT_CHAT_FRAME:AddMessage("|cff33ffccpf|rUI AutoMarker: " .. msg) end
  local function Zone() return GetRealZoneText() or "" end

  -- the key bindings (Bindings.xml)
  _G.BINDING_HEADER_PFAUTOMARKER = T["pfUI: Auto Marker"]
  _G.BINDING_NAME_PFAUTOMARK = T["Mark the pack of the mouse-over or target"]
  _G.BINDING_NAME_PFAUTOMARKNEXT = T["Mark the next pack"]
  _G.BINDING_NAME_PFAUTOMARKCLEAR = T["Clear all marks"]

  -- [[ the units the client can point at ]] ------------------------------------------------------
  local function Units()
    local list, seen = {}, {}
    local function add(unit)
      local guid = UnitExists(unit) and UnitGUID(unit)
      if guid and not seen[guid] then seen[guid] = true; list[guid] = unit end
    end
    add("target"); add("mouseover"); add("targettarget")
    for i = 1, 40 do add("nameplate" .. i) end
    if IsInRaid() then
      for i = 1, 40 do add("raid" .. i .. "target") end
    else
      for i = 1, 4 do add("party" .. i .. "target") end
    end
    return list -- [guid] = unit
  end
  am.Units = Units

  -- in a raid only its leader and assistants may mark; in a party or alone anyone
  local warned
  local function CanMark()
    if IsInRaid() and not (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")) then
      if not warned then Print(T["only the raid leader and assistants can set marks"]); warned = true end
      return false
    end
    return true
  end

  local function Mark(unit, mark)
    if not unit or not CanMark() then return end
    if (GetRaidTargetIndex(unit) or 0) ~= mark then SetRaidTarget(unit, mark) end
  end
  am.Mark = Mark

  -- a pack: every mob of it the client can point at gets its mark; returns how many
  local function MarkPack(pack)
    local n = 0
    for guid, unit in pairs(Units()) do
      local mark = pack[guid]
      if mark and not UnitIsDead(unit) then Mark(unit, mark); n = n + 1 end
    end
    return n
  end
  am.MarkPack = MarkPack

  local function PackOf(guid, zone)
    for name, pack in pairs(db.packs[zone or Zone()] or {}) do
      if pack[guid] then return name, pack end
    end
  end
  am.PackOf = PackOf

  -- the first mark (skull down, or up) no living unit wears
  local function NextFreeMark(units, up)
    local used = {}
    for _, unit in pairs(units) do
      local m = GetRaidTargetIndex(unit)
      if m and not UnitIsDead(unit) then used[m] = true end
    end
    local a, b, s = 8, 1, -1
    if up then a, b, s = 1, 8, 1 end
    for i = a, b, s do if not used[i] then return i end end
  end

  local lastPack
  function am.MarkGroup()
    local unit = UnitExists("mouseover") and "mouseover" or UnitExists("target") and "target"
    if not unit or UnitIsDead(unit) then return end
    local name, pack = PackOf(UnitGUID(unit))
    if pack then MarkPack(pack); lastPack = name end
  end

  function am.MarkNext()
    local zone = Zone()
    local order = db.order[zone] or {}
    local index = 1
    for i, name in ipairs(order) do if name == lastPack then index = i + 1 end end
    local name = order[index]
    if not name then Print(T["no next pack in this zone"]) return end
    Print(format(T["marking %s"], name))
    MarkPack(db.packs[zone][name] or {})
    lastPack = name
  end

  -- every mark goes (each one is put on the player for a moment and taken off: this reaches marks on
  -- units the client cannot point at)
  function am.ClearMarks()
    if not CanMark() then return end
    for i = 1, 8 do SetRaidTarget("player", i) end
    SetRaidTarget("player", 0)
  end

  -- every visible unit of that name gets a free mark, skull first
  function am.MarkName(name)
    name = strlower(strtrim(name or ""))
    if name == "" then return end
    local units, hit = Units(), false
    for _, unit in pairs(units) do
      if not UnitIsDead(unit) and strlower(UnitName(unit) or "") == name and not GetRaidTargetIndex(unit) then
        local mark = NextFreeMark(units)
        if mark then Mark(unit, mark); hit = true end
      end
    end
    if not hit then Print(format(T["%s was not found nearby"], name)) end
  end

  -- [[ making packs ]] ---------------------------------------------------------------------------
  local current, sweep
  local function AddToPack(unit, packName, force)
    local guid = unit and UnitGUID(unit)
    if not guid then return false, T["no mob"] end
    packName = packName or current
    if not packName then return false, T["no pack set (/am set <name>)"] end
    local zone = Zone()
    if PackOf(guid, zone) and not force then return false, T["already in a pack"] end
    db.packs[zone] = db.packs[zone] or {}
    if not db.packs[zone][packName] then
      db.packs[zone][packName] = {}
      db.order[zone] = db.order[zone] or {}
      table.insert(db.order[zone], packName)
    end
    local mark = GetRaidTargetIndex(unit) or 0
    if db.packs[zone][packName][guid] ~= mark then
      db.packs[zone][packName][guid] = mark
      Print(format(T["%s added to %s as %s"], UnitName(unit) or "?", packName, MARKS[mark] or mark))
    end
    return true
  end
  am.AddToPack = AddToPack

  -- [[ encounters ]] (AutoMarker's rules that know mobs by name) ------------------------------------
  -- (by their English names, as in AutoMarker's own lists)
  -- adds that respawn with new GUIDs get the pack's marks in GUID order once enough of them are seen
  -- (the marks of AutoMarker's packs for them, in the same order)
  local adds = {
    ["Deathknight Understudy"] = { zone = "Naxxramas", count = 4, marks = { 2, 4, 1, 3 } },
    ["Crypt Guard"] = { zone = "Naxxramas", count = 2, marks = { 7, 6 } },
    ["Naxxramas Follower"] = { zone = "Naxxramas", count = 6, marks = { 1, 5, 6, 2, 8, 7 }, group = "faerlina" },
    ["Naxxramas Worshipper"] = { zone = "Naxxramas", count = 6, marks = { 1, 5, 6, 2, 8, 7 }, group = "faerlina" },
    ["The Prophet Skeram"] = { zone = "Ahn'Qiraj", count = 3, marks = { 7, 8, 6 } },
    ["High Priestess Arlokk"] = { zone = "Zul'Gurub", count = 1, marks = { 2 } },
  }
  local seenAdds = {} -- [group] = { [guid] = true }
  -- mobs that take the next free mark when they come (zone, sub zone)
  local nextMark = {
    ["Shadowforge Flame Keeper"] = { zone = "Blackrock Depths" },
    ["Ironbark Protector"] = { zone = "Dire Maul" },
    ["Spawn of Fankriss"] = { zone = "Ahn'Qiraj" },
    ["Soldier of the Frozen Wastes"] = { zone = "Naxxramas", combat = true },
  }

  local function Seen(unit)
    if C.automarker.encounters ~= "1" or not unit or not UnitExists(unit) or UnitIsPlayer(unit) or UnitIsDead(unit) then return end
    local name, guid, zone = UnitName(unit), UnitGUID(unit), Zone()
    if name == "Jed Runewatcher" and not am.jedSeen then
      am.jedSeen = true
      Print(T["Jed Runewatcher is here"])
    end
    local rule = nextMark[name]
    if rule and rule.zone == zone and not GetRaidTargetIndex(unit) and (not rule.combat or UnitAffectingCombat(unit)) then
      local mark = NextFreeMark(Units())
      if mark then Mark(unit, mark) end
      return
    end
    local add = adds[name]
    if add and add.zone == zone then
      local group = add.group or name
      seenAdds[group] = seenAdds[group] or {}
      seenAdds[group][guid] = true
      local guids = {}
      for g in pairs(seenAdds[group]) do table.insert(guids, g) end
      if #guids >= add.count then
        table.sort(guids, function(a, b) return a > b end)
        local units = Units()
        for i, g in ipairs(guids) do
          if add.marks[i] and units[g] then Mark(units[g], add.marks[i]) end
        end
        seenAdds[group] = nil
      end
    end
  end
  am.Seen = Seen

  -- the Core Hound with the most health gets the skull (unless the skull is on a boss)
  local function UpdateCoreHounds()
    if C.automarker.encounters ~= "1" or Zone() ~= "Molten Core" then return end
    local hounds = {}
    for _, unit in pairs(Units()) do
      if UnitName(unit) == "Core Hound" and not UnitIsDead(unit) and UnitAffectingCombat(unit) then
        table.insert(hounds, unit)
        if GetRaidTargetIndex(unit) == 8 then return end
      end
    end
    table.sort(hounds, function(a, b) return UnitHealth(a) > UnitHealth(b) end)
    if hounds[1] then Mark(hounds[1], 8) end
  end

  -- [[ events ]] ---------------------------------------------------------------------------------
  local events = CreateFrame("Frame")
  for _, e in ipairs({ "UPDATE_MOUSEOVER_UNIT", "NAME_PLATE_UNIT_ADDED", "PLAYER_TARGET_CHANGED",
    "ZONE_CHANGED_NEW_AREA", "PLAYER_REGEN_ENABLED" }) do
    events:RegisterEvent(e)
  end
  events:SetScript("OnEvent", pfScript("OnEvent", function(_, event, unit)
    if event == "UPDATE_MOUSEOVER_UNIT" then
      Seen("mouseover")
      if sweep and UnitCanAttack("player", "mouseover") then AddToPack("mouseover", sweep, true) end
      if C.automarker.mouseover == "1" and IsShiftKeyDown() and (IsControlKeyDown() or IsAltKeyDown()) then
        am.MarkGroup()
      end
    elseif event == "NAME_PLATE_UNIT_ADDED" then
      Seen(unit)
    elseif event == "PLAYER_TARGET_CHANGED" then
      Seen("target")
    elseif event == "ZONE_CHANGED_NEW_AREA" or event == "PLAYER_REGEN_ENABLED" then
      wipe(seenAdds)
      am.jedSeen = nil
    end
  end))
  local tick = 0
  events:SetScript("OnUpdate", pfScript("OnUpdate", function(_, elapsed)
    tick = tick + (elapsed or 0)
    if tick < 3 then return end
    tick = 0
    UpdateCoreHounds()
  end))

  -- [[ /am ]] (AutoMarker's commands) ----------------------------------------------------------
  local help = {
    "/am set <pack> " .. T["- the pack /am add puts mobs in"],
    "/am get " .. T["- the pack set, and the target's pack"],
    "/am add [pack] " .. T["- the target, with its mark, into the pack"],
    "/am sweep [pack] " .. T["- every hostile mob under the mouse goes into the pack (again to stop)"],
    "/am remove " .. T["- the target out of its pack"],
    "/am clear " .. T["- empties the pack set"],
    "/am mark " .. T["- marks the pack of the mouse-over or target"],
    "/am next " .. T["- marks the next pack of the zone"],
    "/am markname <name> " .. T["- marks every mob of that name nearby"],
    "/am clearmarks " .. T["- takes every mark off"],
  }
  function am.Command(msg)
    local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = strlower(cmd or "")
    rest = rest ~= "" and rest or nil
    if cmd == "set" or cmd == "s" then
      current = rest
      Print(rest and format(T["pack set: %s"], rest) or T["no pack set"])
    elseif cmd == "get" or cmd == "g" then
      Print(format(T["pack set: %s"], current or "-"))
      if UnitExists("target") then
        local name = PackOf(UnitGUID("target"))
        Print(format("%s: %s (%s)", UnitName("target"), name or T["in no pack"], UnitGUID("target")))
      end
    elseif cmd == "add" or cmd == "a" then
      local ok, err = AddToPack("target", rest)
      if not ok then Print(err) end
    elseif cmd == "sweep" then
      if sweep then
        Print(format(T["sweep into %s stopped"], sweep)); sweep = nil
      else
        sweep = rest or current
        Print(sweep and format(T["sweep into %s: hover the mobs"], sweep) or T["no pack set (/am set <name>)"])
      end
    elseif cmd == "remove" or cmd == "r" then
      local guid = UnitGUID("target")
      local name, pack = PackOf(guid)
      if pack then pack[guid] = nil; Print(format(T["%s removed from %s"], UnitName("target"), name)) end
    elseif cmd == "clear" or cmd == "c" then
      local zone = Zone()
      if current and db.packs[zone] and db.packs[zone][current] then
        db.packs[zone][current] = {}
        Print(format(T["pack %s emptied"], current))
      end
    elseif cmd == "mark" then
      am.MarkGroup()
    elseif cmd == "next" then
      am.MarkNext()
    elseif cmd == "markname" then
      am.MarkName(rest)
    elseif cmd == "clearmarks" then
      am.ClearMarks()
    else
      for _, line in ipairs(help) do Print(line) end
    end
  end
  _G.SLASH_PFAUTOMARKER1, _G.SLASH_PFAUTOMARKER2 = "/am", "/automarker"
  _G.SlashCmdList.PFAUTOMARKER = am.Command
end)
