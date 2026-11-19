-- Auto marking: the raid marks of a pack are kept once, and the whole pack is marked again with one
-- key or by holding Shift+Ctrl (or Shift+Alt) over one of its mobs; plus the marks some encounters
-- set by themselves (the biggest Core Hound, boss adds that respawn, ...).
--
-- From AutoMarker (MarcelineVQ / Weird Vibes), rebuilt for the 1.14 client:
--  * AutoMarker needed SuperWoW or Nampower to mark a mob by its GUID without targeting it. The
--    1.14 client marks units only through their unit names, so a pack is marked through what the
--    client can point at: the target, the mouse-over, every visible nameplate and the group's
--    targets. Turn nameplates on to reach a whole pack.
--  * A mob is known by its creature ID and spawn number ("<creature>:<spawn>"): AutoMarker's Turtle
--    WoW GUIDs (0xF130 + creature + spawn) and the 1.14 GUIDs (Creature-0-...-<creature>-<spawn>)
--    both carry them, while the rest of a 1.14 GUID (the instance) changes with every instance.
--    AutoMarker's own packs (about 1,800 mobs of Turtle WoW's raids and dungeons, automarker_data.lua,
--    made by tools/automarker_data.lua) are used on servers with Turtle WoW's spawns; packs made with
--    /am set, add and sweep are kept per realm.
--  * Its encounter rules are kept, those that knew mobs by GUID pattern now by creature ID; left out
--    are the two that needed SuperWoW's cast events (Echo of Medivh, the Queen in Karazhan).
--  * Marking alone needs nothing on 1.14 (AutoMarker replaced the unit menu functions for it).
pfUI:RegisterModule("automarker", function ()
  if not pfUI_Compat114 then return end
  if IsAddOnLoaded("AutoMarker") then return end

  _G.pfUI_automarker = _G.pfUI_automarker or {}
  local realm = GetRealmName() or "?"
  _G.pfUI_automarker[realm] = _G.pfUI_automarker[realm] or {}
  local db = _G.pfUI_automarker[realm]
  db.packs = db.packs or {} -- [zone][pack] = { [mob key] = mark }
  db.order = db.order or {} -- [zone] = { pack, ... } in the order they were made
  local builtin = pfUI.automarker_data or { packs = {}, order = {} }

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

  -- [[ mobs ]] -----------------------------------------------------------------------------------
  -- "<creature ID>:<spawn number>" of a 1.14 GUID (the spawn number's low 24 bits, as in the 1.12
  -- GUIDs AutoMarker's packs came from); other GUIDs (players) as they are
  local function Key(guid)
    if not guid then return nil end
    local npc, spawn = guid:match("^%a+%-0%-%d+%-%d+%-%d+%-(%d+)%-(%x+)$")
    if not npc then return guid end
    return npc .. ":" .. (tonumber(spawn, 16) % 16777216)
  end
  local function NpcID(guid)
    local npc = guid and guid:match("^%a+%-0%-%d+%-%d+%-%d+%-(%d+)%-%x+$")
    return tonumber(npc)
  end
  -- (for ordering mobs as AutoMarker did by their GUID: creature, then spawn)
  local function Order(key)
    local npc, spawn = tostring(key):match("^(%d+):(%d+)$")
    return npc and (tonumber(npc) * 16777216 + tonumber(spawn)) or 0
  end
  am.Key, am.NpcID = Key, NpcID

  -- the units the client can point at, by mob key
  local function Units()
    local list = {}
    local function add(unit)
      local guid = UnitExists(unit) and UnitGUID(unit)
      local key = guid and Key(guid)
      if key and not list[key] then list[key] = unit end
    end
    add("target"); add("mouseover"); add("targettarget")
    for i = 1, 40 do add("nameplate" .. i) end
    if IsInRaid() then
      for i = 1, 40 do add("raid" .. i .. "target") end
    else
      for i = 1, 4 do add("party" .. i .. "target") end
    end
    return list -- [key] = unit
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
    for key, unit in pairs(Units()) do
      local mark = pack[key]
      if mark and not UnitIsDead(unit) then Mark(unit, mark); n = n + 1 end
    end
    return n
  end
  am.MarkPack = MarkPack

  -- the pack of a mob: the player's own packs first, then AutoMarker's
  local function PackOf(key, zone)
    zone = zone or Zone()
    for name, pack in pairs(db.packs[zone] or {}) do
      if pack[key] then return name, pack end
    end
    for name, pack in pairs(builtin.packs[zone] or {}) do
      if pack[key] then return name, pack end
    end
  end
  am.PackOf = PackOf
  local function Pack(zone, name)
    return (db.packs[zone] and db.packs[zone][name]) or (builtin.packs[zone] and builtin.packs[zone][name])
  end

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
  local function MarkNextFree(unit, up)
    if GetRaidTargetIndex(unit) then return end
    local mark = NextFreeMark(Units(), up)
    if mark then Mark(unit, mark) end
  end

  local lastPack
  function am.MarkGroup()
    local unit = UnitExists("mouseover") and "mouseover" or UnitExists("target") and "target"
    if not unit or UnitIsDead(unit) then return end
    local name, pack = PackOf(Key(UnitGUID(unit)))
    if pack then MarkPack(pack); lastPack = name end
  end

  -- the next pack of the zone: AutoMarker's order, then the player's packs in the order made
  local function ZoneOrder(zone)
    local list = {}
    for _, p in ipairs(builtin.order) do if p[1] == zone then table.insert(list, p[2]) end end
    for _, name in ipairs(db.order[zone] or {}) do table.insert(list, name) end
    return list
  end
  function am.MarkNext()
    local zone = Zone()
    local order = ZoneOrder(zone)
    local index = 1
    for i, name in ipairs(order) do if name == lastPack then index = i + 1 end end
    local name = order[index]
    if not name then Print(T["no next pack in this zone"]) return end
    Print(format(T["marking %s"], name))
    MarkPack(Pack(zone, name) or {})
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
    local key = unit and Key(UnitGUID(unit))
    if not key then return false, T["no mob"] end
    packName = packName or current
    if not packName then return false, T["no pack set (/am set <name>)"] end
    local zone = Zone()
    local inPack = PackOf(key, zone)
    if inPack and inPack ~= packName and not force then return false, format(T["already in pack %s"], inPack) end
    db.packs[zone] = db.packs[zone] or {}
    if not db.packs[zone][packName] then
      db.packs[zone][packName] = {}
      db.order[zone] = db.order[zone] or {}
      table.insert(db.order[zone], packName)
    end
    local mark = GetRaidTargetIndex(unit) or 0
    if db.packs[zone][packName][key] ~= mark then
      db.packs[zone][packName][key] = mark
      Print(format(T["%s added to %s as %s"], UnitName(unit) or "?", packName, MARKS[mark] or mark))
    end
    return true
  end
  am.AddToPack = AddToPack

  -- [[ encounters ]] (AutoMarker's rules; mobs by their English names or creature IDs) ------------
  -- creature IDs of AutoMarker's GUID patterns
  local NPC = {
    flamewakerHealer = 0x2D8F, flamewakerElite = 0x2D90, owlBlue = 0xEA5E, owlRed = 0xEA5D,
    seekers = 0xEA55, riftstalker = 0xEA48, netherwalker = 0xEA4A, fragment = 0xEA35, exile = 0xEA38,
    dirtMound = 0xEA34, doomguard = 0x16C98, hatcher = 0xC3E0, illuminator = 0xF5DE, shadowkeeper = 0xF5DF,
    gargoyle = 0x3F28, buruEgg = 0x3C9A, corrupter = 0x7328, kodiak = 0xF5D9,
  }
  local affinities = { [0xEA4E] = true, [0xEA4F] = true, [0xEA50] = true, [0xEA51] = true, [0xEA52] = true, [0xEA53] = true }
  local byNpc = {
    [NPC.flamewakerHealer] = "Domo Add", [NPC.flamewakerElite] = "Domo Add",
    [NPC.owlBlue] = "Gnarlmoon Owl", [NPC.owlRed] = "Gnarlmoon Owl", [NPC.seekers] = "Manascale Ley-Seeker",
    [NPC.fragment] = "Fragment of Rupturan", [NPC.exile] = "Crumbling Exile", [NPC.doomguard] = "Hellfire Doomguard",
    [NPC.hatcher] = "Onyxian Hatcher", [NPC.illuminator] = "Withermaw Illuminator",
    [NPC.shadowkeeper] = "Withermaw Shadowkeeper", [NPC.corrupter] = "Withermaw Corrupter", [NPC.kodiak] = "Kodiak",
  }
  -- adds that come with new GUIDs: once enough are seen they take the marks of AutoMarker's pack for
  -- them, in GUID order (AutoMarker's temporary mobs)
  local adds = {
    ["Deathknight Understudy"] = { zone = "Naxxramas", count = 4, pack = "military_razuvious" },
    ["Kodiak"] = { zone = "Timbermaw Hold", count = 1, pack = "rotgrowl" },
    ["Crypt Guard"] = { zone = "Naxxramas", count = 2, pack = "spider_anubrekhan" },
    ["Faerlina Add"] = { zone = "Naxxramas", count = 6, pack = "spider_faerlina" },
    ["Domo Add"] = { zone = "Molten Core", count = 8, pack = "domo", reverse = true },
    ["The Prophet Skeram"] = { zone = "Ahn'Qiraj", count = 3, pack = "skeram" },
    ["High Priestess Arlokk"] = { zone = "Zul'Gurub", count = 1, pack = "arlokk" },
    ["Gnarlmoon Owl"] = { zone = "Tower of Karazhan", count = 4, pack = "gnarlmoon_owls", reverse = true },
    ["Manascale Ley-Seeker"] = { zone = "Tower of Karazhan", count = 4, pack = "incantagos_seekers", reverse = true },
    ["Fragment of Rupturan"] = { zone = "The Rock of Desolation", count = 3, pack = "rupturan_fragments" },
    ["Crumbling Exile"] = { zone = "The Rock of Desolation", count = 4, pack = "rupturan_exile", reverse = true },
    ["Hellfire Doomguard"] = { zone = "The Rock of Desolation", count = 2, pack = "mephistroth" },
    ["Onyxian Hatcher"] = { zone = "Onyxia's Lair", count = 2, pack = "onyxia_hatchers" },
    ["Withermaw Illuminator"] = { zone = "Timbermaw Hold", count = 2, pack = "chieftain_illuminators" },
    ["Withermaw Shadowkeeper"] = { zone = "Timbermaw Hold", count = 2, pack = "chieftain_shadowkeepers" },
    ["Withermaw Corrupter"] = { zone = "Timbermaw Hold", count = 2, pack = "ursol_corrupters", reverse = true },
  }
  -- the marks of a pack in GUID order (AutoMarker sorted from the highest unless "reverse")
  local function PackMarks(zone, name, reverse)
    local pack = builtin.packs[zone] and builtin.packs[zone][name]
    if not pack then return nil end
    local keys = {}
    for k in pairs(pack) do table.insert(keys, k) end
    table.sort(keys, function(a, b) if reverse then return Order(a) < Order(b) end return Order(a) > Order(b) end)
    local marks = {}
    for _, k in ipairs(keys) do table.insert(marks, pack[k]) end
    return marks
  end
  -- the fallback marks of the adds of a server without AutoMarker's packs (from those packs)
  local fallback = {
    military_razuvious = { 2, 4, 1, 3 }, spider_anubrekhan = { 7, 6 }, spider_faerlina = { 1, 5, 6, 2, 8, 7 },
    skeram = { 7, 8, 6 }, arlokk = { 2 },
  }
  local seenAdds = {} -- [add name] = { [key] = unit }
  -- mobs that take the next free mark when they come (zone, combat only)
  local nextMark = {
    ["Shadowforge Flame Keeper"] = { zone = "Blackrock Depths" },
    ["Ironbark Protector"] = { zone = "Dire Maul" },
    ["Spawn of Fankriss"] = { zone = "Ahn'Qiraj" },
    ["Soldier of the Frozen Wastes"] = { zone = "Naxxramas", combat = true },
  }
  local solnius = { "Sanctum Supressor", "Sanctum Dragonkin", "Sanctum Wyrmkin", "Sanctum Scalebane" }
  local solniusSeen, solniusOn = {}, false
  local buruQueue = {}     -- marks of Buru's eggs that died, for the eggs that come back
  local gargoylesAggro = {} -- Plague Gargoyles whose pack was marked

  local function Seen(unit)
    if C.automarker.encounters ~= "1" or not unit or not UnitExists(unit) or UnitIsPlayer(unit) or UnitIsDead(unit) then return end
    local name, guid, zone = UnitName(unit), UnitGUID(unit), Zone()
    local key, npc = Key(guid), NpcID(guid)
    if not npc then return end
    if name == "Jed Runewatcher" and not am.jedSeen then
      am.jedSeen = true
      UIErrorsFrame:AddMessage(T["Jed Runewatcher is in the instance!"], 0, 1, 0)
      Print(T["Jed Runewatcher is in the instance!"])
    end
    -- single rules
    if zone == "The Rock of Desolation" and npc == NPC.dirtMound then Mark(unit, 4) return end
    if zone == "Tower of Karazhan" and affinities[npc] then if not GetRaidTargetIndex(unit) then Mark(unit, 8) end return end
    if zone == "Tower of Karazhan" and npc == NPC.riftstalker then MarkNextFree(unit) return end
    if zone == "Tower of Karazhan" and npc == NPC.netherwalker then MarkNextFree(unit, true) return end
    if zone == "Blackwing Lair" and name == "Lord Victor Nefarius" then Mark(unit, 2) return end
    if zone == "Naxxramas" and npc == NPC.gargoyle and UnitAffectingCombat(unit) and not gargoylesAggro[key] then
      gargoylesAggro[key] = true
      local _, pack = PackOf(key, zone)
      if pack then MarkPack(pack) end
      return
    end
    if zone == "Ruins of Ahn'Qiraj" and npc == NPC.buruEgg then
      local mark = table.remove(buruQueue, 1)
      if mark then Mark(unit, mark) end
      return
    end
    local rule = nextMark[name]
    if rule and rule.zone == zone then
      if not rule.combat or UnitAffectingCombat(unit) then MarkNextFree(unit) end
      return
    end
    -- Solnius (Emerald Sanctum): his adds by priority, skull down, once three are up
    if zone == "Emerald Sanctum" then
      if name == "Solnius" and UnitAffectingCombat(unit) then solniusOn = true end
      for prio, add in ipairs(solnius) do
        if solniusOn and name == add then
          solniusSeen[key] = prio
          local list = {}
          for k, p in pairs(solniusSeen) do table.insert(list, { k = k, p = p }) end
          if #list >= 3 then
            table.sort(list, function(a, b) return a.p < b.p end)
            local units = Units()
            for i, e in ipairs(list) do if units[e.k] then Mark(units[e.k], 9 - i) end end
            wipe(solniusSeen)
          end
          return
        end
      end
    end
    -- adds marked from AutoMarker's packs
    local addName = byNpc[npc] or ((name == "Naxxramas Follower" or name == "Naxxramas Worshipper") and "Faerlina Add") or name
    local add = adds[addName]
    if add and add.zone == zone then
      seenAdds[addName] = seenAdds[addName] or {}
      seenAdds[addName][key] = true
      local keys = {}
      for k in pairs(seenAdds[addName]) do table.insert(keys, k) end
      if #keys >= add.count then
        table.sort(keys, function(a, b) if add.reverse then return Order(a) < Order(b) end return Order(a) > Order(b) end)
        local marks = PackMarks(zone, add.pack, add.reverse) or fallback[add.pack] or {}
        local units = Units()
        for i, k in ipairs(keys) do
          if marks[i] and marks[i] > 0 and units[k] then Mark(units[k], marks[i]) end
        end
        seenAdds[addName] = nil
      end
    end
  end
  am.Seen = Seen

  -- the Core Hound with the most health gets the skull (unless the skull is on something else alive)
  local function UpdateCoreHounds()
    if C.automarker.encounters ~= "1" or Zone() ~= "Molten Core" then return end
    local hounds = {}
    for _, unit in pairs(Units()) do
      if UnitName(unit) == "Core Hound" and not UnitIsDead(unit) and UnitAffectingCombat(unit) then
        table.insert(hounds, unit)
        if GetRaidTargetIndex(unit) == 8 then return end
      end
    end
    table.sort(hounds, function(a, b)
      if UnitHealth(a) == UnitHealth(b) then return Key(UnitGUID(a)) < Key(UnitGUID(b)) end
      return UnitHealth(a) > UnitHealth(b)
    end)
    if hounds[1] then Mark(hounds[1], 8) end
  end

  -- [[ events ]] ---------------------------------------------------------------------------------
  local events = CreateFrame("Frame")
  for _, e in ipairs({ "UPDATE_MOUSEOVER_UNIT", "NAME_PLATE_UNIT_ADDED", "PLAYER_TARGET_CHANGED",
    "ZONE_CHANGED_NEW_AREA", "PLAYER_REGEN_ENABLED", "COMBAT_LOG_EVENT_UNFILTERED" }) do
    events:RegisterEvent(e)
  end
  local RAID_FLAGS = { [1] = 1, [2] = 2, [4] = 3, [8] = 4, [16] = 5, [32] = 6, [64] = 7, [128] = 8 }
  events:SetScript("OnEvent", pfScript("OnEvent", function(_, event, unit)
    if event == "COMBAT_LOG_EVENT_UNFILTERED" then
      -- Buru's eggs (Ruins of Ahn'Qiraj): the mark of an egg that dies waits for the egg that comes back
      local _, sub, _, _, _, _, _, destGUID, _, _, destRaidFlags = CombatLogGetCurrentEventInfo()
      if sub == "UNIT_DIED" and NpcID(destGUID) == NPC.buruEgg and Zone() == "Ruins of Ahn'Qiraj" then
        local mark = RAID_FLAGS[bit.band(destRaidFlags or 0, 0xFF)]
        if mark then table.insert(buruQueue, mark) end
      end
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
      Seen("mouseover")
      if sweep and UnitCanAttack("player", "mouseover") then AddToPack("mouseover", sweep, true) end
      if C.automarker.mouseover == "1" and IsShiftKeyDown() and (IsControlKeyDown() or IsAltKeyDown()) then
        am.MarkGroup()
      end
    elseif event == "NAME_PLATE_UNIT_ADDED" then
      Seen(unit)
    elseif event == "PLAYER_TARGET_CHANGED" then
      Seen("target")
    elseif event == "PLAYER_REGEN_ENABLED" then
      wipe(seenAdds); wipe(solniusSeen); solniusOn = false
    elseif event == "ZONE_CHANGED_NEW_AREA" then
      wipe(seenAdds); wipe(solniusSeen); wipe(buruQueue); wipe(gargoylesAggro)
      solniusOn, am.jedSeen = false, nil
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
    "/am get " .. T["- the pack set, and the target's pack and mob key"],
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
        local guid = UnitGUID("target")
        local name = PackOf(Key(guid))
        Print(format("%s: %s (%s, %s)", UnitName("target"), name or T["in no pack"], Key(guid), guid))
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
      local key = Key(UnitGUID("target"))
      local zone = Zone()
      for name, pack in pairs(db.packs[zone] or {}) do
        if pack[key] then pack[key] = nil; Print(format(T["%s removed from %s"], UnitName("target"), name)) end
      end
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
