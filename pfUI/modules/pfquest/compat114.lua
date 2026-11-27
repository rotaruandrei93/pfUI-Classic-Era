-- pfQuest on the 1.14 client: the 1.12 functions pfQuest calls, made from the 1.14 ones, seen only by
-- pfQuest's files (each starts with setfenv(1, pfQuest114_env)); nothing is put into the global table
-- that the game or other addons use, apart from pfQuest's own globals.
--
--  * The world map: 1.12 had a "current map" set by SetMapZoom / SetMapToCurrentZone and read by
--    GetCurrentMapContinent / GetCurrentMapZone / GetMapInfo / GetPlayerMapPosition, and drew it
--    on WorldMapButton. 1.14 has uiMapIDs (C_Map) and a map canvas that zooms and pans. The current
--    map is kept here (the world map's own when it is open), zones are listed per continent by
--    name like 1.12 did, and pfQuest's pins go on the canvas.
--  * GetBuildInfo reports 1.12 to pfQuest: its vanilla code paths are the ones these functions
--    answer, and 1.14's quest log is read in 1.12's order.
--  * When the pfQuest addon itself is enabled, this copy stays off (pfQuest114_off).

local function addonOn(name)
  if IsAddOnLoaded(name) then return true end
  local state = GetAddOnEnableState and GetAddOnEnableState(UnitName("player"), name)
  return type(state) == "number" and state > 0
end
pfQuest114_off = not pfUI_Compat114 or addonOn("pfQuest") or addonOn("pfQuest-tbc") or addonOn("pfQuest-wotlk")
if pfQuest114_off then return end

local shim = {}
local lazy = {} -- names whose value is found when read (the world map may load later)
pfQuest114_shim = shim
shim.pfScript = pfUI_Compat114.WrapScript -- the 1.12-style script handler wrapper (this / event / arg1)
pfQuest114_env = setmetatable({}, {
  __index = function(_, k)
    local v = shim[k]
    if v ~= nil then return v end
    if lazy[k] then return lazy[k]() end
    return _G[k]
  end,
  __newindex = function(_, k, v) _G[k] = v end,
})

-- [[ when pfQuest's files run ]] --
-- pfQuest builds its windows with pfUI's functions as soon as its files run, and those read pfUI's
-- settings, which the game loads only after all of pfUI's files: so pfQuest's files wait in a queue
-- and run when pfUI starts its modules (module "pfquest", below). The frames they made then get the
-- ADDON_LOADED / VARIABLES_LOADED they waited for.
local queue, created = {}, {}
function pfQuest114_queue(fn) table.insert(queue, fn) end

local createFrame = pfUI_Compat114.CreateFrame or CreateFrame
function shim.CreateFrame(...)
  local frame = createFrame(...)
  table.insert(created, frame)
  return frame
end

function pfQuest114_run()
  if pfQuest114_ran then return end
  pfQuest114_ran = true
  local report = geterrorhandler()
  for _, fn in ipairs(queue) do
    xpcall(fn, report)
  end
  queue = {}
  for _, ev in ipairs({ "ADDON_LOADED", "VARIABLES_LOADED" }) do
    for _, frame in ipairs(created) do
      local handler = frame.IsEventRegistered and frame:IsEventRegistered(ev) and frame:GetScript("OnEvent")
      if handler then xpcall(function() handler(frame, ev, ev == "ADDON_LOADED" and "pfUI" or nil) end, report) end
    end
  end
end

-- [[ the client pfQuest is told about ]] --
function shim.GetBuildInfo()
  local version, build, date = GetBuildInfo()
  return "1.12.1", build, date, 11200
end

-- [[ continents and zones, as 1.12 listed them ]] --
local CONTINENTS = { 1414, 1415 } -- Kalimdor, Eastern Kingdoms
local AZEROTH = 947
local zones = {}       -- [continent] = { { name =, id = }, ... } sorted by name
local zoneOf = {}      -- [uiMapID] = continent, index

local function Zones(c)
  if zones[c] then return zones[c] end
  local list = {}
  local id = CONTINENTS[c]
  if id and C_Map and C_Map.GetMapChildrenInfo then
    for _, info in ipairs(C_Map.GetMapChildrenInfo(id, Enum.UIMapType.Zone) or {}) do
      if info.name and info.name ~= "" then
        table.insert(list, { name = info.name, id = info.mapID })
      end
    end
  end
  table.sort(list, function(a, b) return a.name < b.name end)
  for i, z in ipairs(list) do zoneOf[z.id] = { c, i } end
  -- (an empty list is not kept: asked before the client has its map data, it would leave every
  -- zone read as its continent for the whole session, and the world map showed no quest pins)
  if list[1] then zones[c] = list end
  return list
end
shim.pfQuest114Zones = Zones

-- the continent / zone index of a uiMapID (a city or a sub-zone counts as its zone)
local function Locate(map)
  Zones(1); Zones(2)
  local id = map
  for _ = 1, 6 do
    if not id then break end
    if zoneOf[id] then return zoneOf[id][1], zoneOf[id][2], id end
    for c, cid in ipairs(CONTINENTS) do
      if id == cid then return c, 0, id end
    end
    if id == AZEROTH then return 0, 0, id end
    local info = C_Map.GetMapInfo(id)
    id = info and info.parentMapID
  end
  return -1, 0, map
end

-- [[ the current map ]] --
local current -- uiMapID; nil: the world map's, else the player's
local function Current()
  if WorldMapFrame and WorldMapFrame:IsShown() and WorldMapFrame.GetMapID then
    return WorldMapFrame:GetMapID()
  end
  return current or (C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player"))
end
shim.pfQuest114Current = Current

function shim.GetMapContinents()
  local names = {}
  for i, id in ipairs(CONTINENTS) do
    local info = C_Map.GetMapInfo(id)
    names[i] = info and info.name or ""
  end
  return unpack(names)
end

function shim.GetMapZones(c)
  local names = {}
  for i, z in ipairs(Zones(c)) do names[i] = z.name end
  return unpack(names)
end

function shim.SetMapZoom(c, z)
  local map
  if c == -1 then map = 946
  elseif c == 0 then map = AZEROTH
  elseif z and z > 0 and Zones(c)[z] then map = Zones(c)[z].id
  else map = CONTINENTS[c] end
  current = map
  if map and WorldMapFrame and WorldMapFrame:IsShown() and WorldMapFrame:GetMapID() ~= map then
    WorldMapFrame:SetMapID(map)
  end
end

function shim.SetMapToCurrentZone()
  current = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player") or current
end

function shim.GetCurrentMapContinent()
  local c = Locate(Current())
  return c
end

function shim.GetCurrentMapZone()
  local _, z = Locate(Current())
  return z
end

-- 1.12 returned the map's file name; pfQuest looks its zones up by name, so the name it is
function shim.GetMapInfo()
  local info = Current() and C_Map.GetMapInfo(Current())
  return info and info.name or "", 668, 1002
end

function shim.GetPlayerMapPosition(unit)
  local map = Current()
  local pos = map and C_Map.GetPlayerMapPosition(map, unit or "player")
  if not pos then return 0, 0 end
  return pos:GetXY()
end

-- the player's position on the map they stand on, whatever map pfQuest looks at just then: the route
-- and the arrow measure from here (read through GetPlayerMapPosition, the position was taken on
-- whichever map pfQuest had last set, and the arrow jumped between directions and colours)
function shim.pfQuest114PlayerPosition()
  -- (with the world map open its map is the one meant: off it the player reads 0, 0, and the arrow
  -- hides as on 1.12)
  if WorldMapFrame and WorldMapFrame:IsShown() then return shim.GetPlayerMapPosition("player") end
  local map = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  local pos = map and C_Map.GetPlayerMapPosition(map, "player")
  if not pos then return 0, 0 end
  return pos:GetXY()
end

-- exploration overlays are not read on 1.14: pfQuest then counts every area as explored
function shim.GetNumMapOverlays() return 0 end
function shim.GetMapOverlayInfo() return nil end

-- [[ the map canvas pfQuest draws on ]] --
local function Canvas()
  return WorldMapFrame and WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child
end
lazy.WorldMapButton = function() return Canvas() or WorldMapFrame end
lazy.WorldMapDetailFrame = lazy.WorldMapButton
shim.WorldMapTooltip = GameTooltip

-- [[ drop downs ]] --
-- 1.12 took the size or justification first: UIDropDownMenu_SetWidth(120, frame); 1.14 the frame first
for _, name in ipairs({ "UIDropDownMenu_SetWidth", "UIDropDownMenu_SetButtonWidth", "UIDropDownMenu_JustifyText", "UIDropDownMenu_SetText" }) do
  shim[name] = function(a, b, ...)
    if type(a) ~= "table" and type(b) == "table" then a, b = b, a end
    return _G[name](a, b, ...)
  end
end

-- 1.12's UIDropDownMenu_SetSelectedID(frame, id, names) took a third value pfQuest passes as 0; 1.14's
-- third is useValue (match entries by value), and 0 is true in Lua: no entry matched (pfQuest's have no
-- value), so the menu said "Custom" and ticked nothing
function shim.UIDropDownMenu_SetSelectedID(frame, id)
  return UIDropDownMenu_SetSelectedID(frame, id)
end

-- [[ quest log and chat ]] --
-- 1.14: title, level, suggestedGroup, isHeader, isCollapsed, isComplete, frequency, questID
-- 1.12: title, level, tag, isHeader, isCollapsed, isComplete
function shim.GetQuestLogTitle(index)
  local title, level, group, header, collapsed, complete, _, questID = GetQuestLogTitle(index)
  -- (suggestedGroup is a number on 1.14; some quests carry a text there instead -- "Elite", ...)
  local size = tonumber(group)
  local tag = size and size > 0 and (GROUP or "Group")
    or (type(group) == "string" and not size and group ~= "" and group) or nil
  return title, level, tag, header, collapsed, complete, questID
end

function shim.SendAddonMessage(prefix, msg, kind, target)
  if C_ChatInfo and C_ChatInfo.SendAddonMessage then
    return C_ChatInfo.SendAddonMessage(prefix, msg, kind, target)
  end
end

-- the chat box to write a quest link into
shim.ChatFrameEditBox = setmetatable({}, { __index = function(_, method)
  return function(_, ...)
    local box = ChatEdit_ChooseBoxForSend and ChatEdit_ChooseBoxForSend() or ChatFrame1EditBox
    if method == "Show" then return ChatEdit_ActivateChat and ChatEdit_ActivateChat(box) end
    if method == "IsVisible" then return box and box:HasFocus() end
    return box and box[method] and box[method](box, ...)
  end
end })

-- completed quests: 1.14 answers at once
function shim.QueryQuestsCompleted() end
function shim.GetQuestsCompleted()
  local done = {}
  if C_QuestLog and C_QuestLog.GetAllCompletedQuestIDs then
    for _, id in ipairs(C_QuestLog.GetAllCompletedQuestIDs() or {}) do done[id] = true end
  end
  return done
end

-- [[ WORLD_MAP_UPDATE ]] --
-- 1.14 has no such event: the frames that want it are told when the world map shows or changes map
local watchers = {}
function shim.pfQuest114_OnWorldMap(frame) table.insert(watchers, frame) end
local function WorldMapUpdate()
  for _, frame in ipairs(watchers) do
    local handler = frame:GetScript("OnEvent")
    if handler then handler(frame, "WORLD_MAP_UPDATE") end
  end
end
shim.pfQuest114_WorldMapUpdate = WorldMapUpdate
local pfScript = pfUI_Compat114.WrapScript
local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent", pfScript("OnEvent", function()
  if WorldMapFrame and WorldMapFrame.OnMapChanged then
    hooksecurefunc(WorldMapFrame, "OnMapChanged", WorldMapUpdate)
    WorldMapFrame:HookScript("OnShow", pfScript("OnShow", WorldMapUpdate))
  end
end))
