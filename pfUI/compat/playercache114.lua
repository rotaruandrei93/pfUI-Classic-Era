-- pfUI 1.14 compat: C_PlayerCache.GetPlayerInfoByName, ClassicAPI's name -> class/race/sex cache that
-- pfUI's chat (class coloured names, race / faction icons) and the who list colours read.
-- 1.14 has no such cache, only GetPlayerInfoByGUID, and a chat line carries no GUID. The cache is
-- filled the supported way:
--   * a chat message filter (ChatFrame_AddMessageEventFilter) sees each sender's GUID before the
--     line is printed, so the line that introduces a name is already coloured
--   * the group roster, the guild roster and the who list name the class of their members
-- Entries are kept for the session (names only; a realm suffix is dropped for same-realm names).
local compat = _G.pfUI_Compat114
if not compat or compat.playercache114 then return end
compat.playercache114 = true
local function note(label) compat.filled[#compat.filled + 1] = label end

local cache = {}       -- name -> { localizedClass, classFile, localizedRace, raceFile, sex }
compat.playerCache = cache

local function Short(name)
  if type(name) ~= "string" or name == "" then return nil end
  local realm = GetNormalizedRealmName and GetNormalizedRealmName()
  local base, nameRealm = strsplit("-", name)
  if nameRealm and realm and nameRealm ~= realm then return name end
  return base
end

local function StoreGUID(guid, name)
  if type(guid) ~= "string" or guid == "" or not GetPlayerInfoByGUID then return end
  local lclass, class, lrace, race, sex, gname = GetPlayerInfoByGUID(guid)
  local key = Short(name or gname)
  if key and class then cache[key] = { lclass, class, lrace, race, sex } end
end

local function StoreClass(name, classFile, localizedClass)
  local key = Short(name)
  if not key or not classFile then return end
  local entry = cache[key]
  if entry then
    entry[1], entry[2] = localizedClass or entry[1], classFile
  else
    cache[key] = { localizedClass, classFile }
  end
end

-- localized class name -> class file (the guild roster and who list give the localized one)
local classFiles = {}
local function ClassFile(localized)
  if not next(classFiles) then
    for file, name in pairs(LOCALIZED_CLASS_NAMES_MALE or {}) do classFiles[name] = file end
    for file, name in pairs(LOCALIZED_CLASS_NAMES_FEMALE or {}) do classFiles[name] = file end
  end
  return classFiles[localized]
end

-- ---- chat senders
if ChatFrame_AddMessageEventFilter then
  local function filter(_, _, _, author, ...)
    local guid = select(10, ...) -- arg12
    if author and guid then StoreGUID(guid, author) end
    return false
  end
  for _, ev in ipairs({ "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_EMOTE", "CHAT_MSG_TEXT_EMOTE", "CHAT_MSG_GUILD",
    "CHAT_MSG_OFFICER", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER",
    "CHAT_MSG_RAID_WARNING", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER", "CHAT_MSG_WHISPER",
    "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_CHANNEL", "CHAT_MSG_BATTLEGROUND", "CHAT_MSG_BATTLEGROUND_LEADER" }) do
    ChatFrame_AddMessageEventFilter(ev, filter)
  end
end

-- ---- rosters
local scan = CreateFrame("Frame")
local function ScanGroup()
  local prefix = IsInRaid and IsInRaid() and "raid" or "party"
  local count = GetNumGroupMembers and GetNumGroupMembers() or 0
  for i = 1, count do
    local unit = prefix .. i
    if UnitExists(unit) then StoreGUID(UnitGUID(unit), GetUnitName and GetUnitName(unit, true) or UnitName(unit)) end
  end
  StoreGUID(UnitGUID("player"), UnitName("player"))
end
local function ScanGuild()
  if not GetNumGuildMembers or not GetGuildRosterInfo then return end
  for i = 1, (GetNumGuildMembers()) do
    local name, _, _, _, lclass, _, _, _, _, _, classFile = GetGuildRosterInfo(i)
    StoreClass(name, classFile or ClassFile(lclass), lclass)
  end
end
local function ScanWho()
  if not C_FriendList or not C_FriendList.GetNumWhoResults then return end
  for i = 1, (C_FriendList.GetNumWhoResults()) do
    local info = C_FriendList.GetWhoInfo(i)
    if info then StoreClass(info.fullName, info.filename or ClassFile(info.classStr), info.classStr) end
  end
end
local function ScanTarget(unit)
  if UnitIsPlayer(unit) then StoreGUID(UnitGUID(unit), GetUnitName and GetUnitName(unit, true) or UnitName(unit)) end
end
for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE", "GUILD_ROSTER_UPDATE", "WHO_LIST_UPDATE",
  "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT" }) do
  pcall(scan.RegisterEvent, scan, ev)
end
scan:SetScript("OnEvent", function(_, ev)
  if ev == "GUILD_ROSTER_UPDATE" then ScanGuild()
  elseif ev == "WHO_LIST_UPDATE" then ScanWho()
  elseif ev == "PLAYER_TARGET_CHANGED" then ScanTarget("target")
  elseif ev == "UPDATE_MOUSEOVER_UNIT" then ScanTarget("mouseover")
  else ScanGroup() end
end)

-- ---- the lookup
if _G.C_PlayerCache == nil then _G.C_PlayerCache = {} end
if not C_PlayerCache.GetPlayerInfoByName then
  C_PlayerCache.GetPlayerInfoByName = function(name)
    local entry = cache[Short(name) or ""]
    if not entry then return nil end
    return entry[1], entry[2], entry[3], entry[4], entry[5]
  end
  note("C_PlayerCache.GetPlayerInfoByName (chat filter + rosters)")
end
