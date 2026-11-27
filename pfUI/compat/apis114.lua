-- pfUI 1.14 compat, part 3: C_* namespaces built from the legacy globals that
-- 1.14.2 really has. Every member is only added when the client lacks it.

local compat = _G.pfUI_Compat114
if not compat or compat.apis114 then return end
compat.apis114 = true

local _G = _G
local type, select, pcall, tonumber = type, select, pcall, tonumber
local function note(label) compat.filled[#compat.filled + 1] = label end

local function ns(name)
  if type(_G[name]) ~= "table" then _G[name] = {}; note(name .. " (namespace)") end
  return _G[name]
end
local function fill(t, tname, key, fn)
  if t[key] == nil and fn ~= nil then t[key] = fn; note(tname .. "." .. key) end
end

-- ---------------------------------------------------------------- C_AddOns
do
  local A = ns("C_AddOns")
  local GetInfo = _G.GetAddOnInfo
  fill(A, "C_AddOns", "DoesAddOnExist", function(addon)
    if not GetInfo then return false end
    local name, _, _, _, reason = GetInfo(addon)
    -- an addon that is not installed reports reason "MISSING"
    return name ~= nil and reason ~= "MISSING"
  end)
  fill(A, "C_AddOns", "GetAddOnName", function(i)
    if not GetInfo then return nil end
    return (GetInfo(i))
  end)
  fill(A, "C_AddOns", "GetAddOnOptionalDependencies", function(addon)
    if not _G.GetAddOnOptionalDependencies then return end
    return _G.GetAddOnOptionalDependencies(addon)
  end)
  fill(A, "C_AddOns", "GetNumAddOns", _G.GetNumAddOns)
  fill(A, "C_AddOns", "GetAddOnInfo", GetInfo)
  fill(A, "C_AddOns", "IsAddOnLoaded", _G.IsAddOnLoaded)
  fill(A, "C_AddOns", "EnableAddOn", _G.EnableAddOn)
  fill(A, "C_AddOns", "DisableAddOn", _G.DisableAddOn)
  fill(A, "C_AddOns", "LoadAddOn", _G.LoadAddOn)
  fill(A, "C_AddOns", "GetAddOnMetadata", _G.GetAddOnMetadata)
end

-- ---------------------------------------------------------------- C_Item
do
  local I = ns("C_Item")
  -- the legacy globals raise a usage error on nil; the C_Item versions return nothing
  fill(I, "C_Item", "GetItemInfo", function(x) if x == nil then return end return _G.GetItemInfo(x) end)
  fill(I, "C_Item", "GetItemInfoInstant", function(x) if x == nil then return end return _G.GetItemInfoInstant(x) end)
  fill(I, "C_Item", "GetItemCount", _G.GetItemCount)
  fill(I, "C_Item", "IsEquippedItem", _G.IsEquippedItem)
  fill(I, "C_Item", "GetItemIconByID", function(id)
    local _, _, _, _, icon = _G.GetItemInfoInstant(id)
    return icon
  end)
  fill(I, "C_Item", "GetItemNameByID", function(id) return (_G.GetItemInfo(id)) end)
  fill(I, "C_Item", "GetItemName", function(link) return (_G.GetItemInfo(link)) end)
  fill(I, "C_Item", "GetItemQuality", function(link) return select(3, _G.GetItemInfo(link)) end)
  fill(I, "C_Item", "GetItemMaxStackSizeByID", function(id) return select(8, _G.GetItemInfo(id)) end)
  fill(I, "C_Item", "GetCurrentItemLevel", function(loc)
    return nil
  end)
  fill(I, "C_Item", "GetItemFamily", function(link)
    if _G.GetItemFamily then return _G.GetItemFamily(link) end
    return 0
  end)
  fill(I, "C_Item", "GetItemUniquenessByID", function() return nil end)
  fill(I, "C_Item", "GetItemSetInfo", function() return nil end)
  fill(I, "C_Item", "GetItemInventoryTypeByID", function(id)
    return select(4, _G.GetItemInfoInstant(id))
  end)
end

-- ------------------------------------------------------------- C_Container
do
  local C = ns("C_Container")
  fill(C, "C_Container", "GetContainerNumSlots", _G.GetContainerNumSlots)
  fill(C, "C_Container", "GetContainerNumFreeSlots", _G.GetContainerNumFreeSlots)
  fill(C, "C_Container", "GetContainerItemLink", _G.GetContainerItemLink)
  fill(C, "C_Container", "GetContainerItemCooldown", _G.GetContainerItemCooldown)
  fill(C, "C_Container", "PickupContainerItem", _G.PickupContainerItem)
  fill(C, "C_Container", "UseContainerItem", _G.UseContainerItem)
  fill(C, "C_Container", "SplitContainerItem", _G.SplitContainerItem)
  fill(C, "C_Container", "GetContainerItemID", function(bag, slot)
    local link = _G.GetContainerItemLink(bag, slot)
    return link and tonumber(link:match("item:(%d+)")) or nil
  end)
  fill(C, "C_Container", "GetContainerItemInfo", function(bag, slot)
    if not _G.GetContainerItemInfo then return nil end
    local icon, count, locked, quality, readable, lootable, link, filtered, novalue, id, bound =
      _G.GetContainerItemInfo(bag, slot)
    if not icon then return nil end
    return {
      iconFileID = icon, stackCount = count, isLocked = locked, quality = quality,
      isReadable = readable, hasLoot = lootable, hyperlink = link, isFiltered = filtered,
      hasNoValue = novalue,
      itemID = id or (link and tonumber(link:match("item:(%d+)"))), isBound = bound,
    }
  end)
  fill(C, "C_Container", "GetContainerItemCharges", function() return 0 end)
  fill(C, "C_Container", "GetContainerItemEquipmentSetInfo", function() return false end)
  fill(C, "C_Container", "IsContainerItemOpenable", function() return false end)
  -- 1.14.2 has the search as a global: it filters the items (GetContainerItemInfo's isFiltered)
  -- and fires INVENTORY_SEARCH_UPDATE
  fill(C, "C_Container", "SetItemSearch", function(text)
    if _G.SetItemSearch then _G.SetItemSearch(text or "") end
  end)
  -- swap two container slots through the cursor
  fill(C, "C_Container", "SwapItems", function(bagA, slotA, bagB, slotB)
    _G.PickupContainerItem(bagA, slotA)
    _G.PickupContainerItem(bagB, slotB)
  end)
  fill(C, "C_Container", "MoveItem", function(bagA, slotA, bagB, slotB)
    _G.PickupContainerItem(bagA, slotA)
    _G.PickupContainerItem(bagB, slotB)
  end)
end

-- ------------------------------------------------------------------- misc
do
  local U = ns("C_ColorUtil")
  -- returns "aarrggbb" WITHOUT the leading "|c" (pfUI adds it itself)
  fill(U, "C_ColorUtil", "GenerateTextColorCode", function(color)
    local function c(v)
      v = tonumber(v) or 1
      if v < 0 then v = 0 elseif v > 1 then v = 1 end
      return math.floor(v * 255 + 0.5)
    end
    if type(color) ~= "table" then return "ffffffff" end
    return string.format("%02x%02x%02x%02x", c(color.a or 1), c(color.r), c(color.g), c(color.b))
  end)

  local AB = ns("C_ActionBar")
  fill(AB, "C_ActionBar", "EnableActionRangeCheck", function() end)

  local CI = ns("C_CreatureInfo")
  fill(CI, "C_CreatureInfo", "GetCreatureID", function(guid)
    if type(guid) ~= "string" then return nil end
    local kind, _, _, _, _, id = strsplit("-", guid)
    if kind == "Creature" or kind == "Vehicle" then return tonumber(id) end
  end)

  local R = ns("C_Reputation")
  fill(R, "C_Reputation", "GetWatchedFactionData", function()
    local name, standing, min, max, value, factionID = _G.GetWatchedFactionInfo()
    if not name then return nil end
    return {
      name = name, reaction = standing, currentReactionThreshold = min,
      nextReactionThreshold = max, currentStanding = value, factionID = factionID,
    }
  end)

  local P = ns("C_PlayerInfo")
  -- a unit's position as 1.14.2's UnitPosition gives it (y before x, as ClassicAPI up to v1.23.9:
  -- the radar swaps them back while UnitCombatReach is missing)
  if _G.UnitPosition then
    fill(P, "C_PlayerInfo", "UnitPosition", function(unit) return UnitPosition(unit) end)
  end
  -- "can the player use or wear this item": what the newer API answers. 1.14.2's IsUsableItem is
  -- another question (does it have a Use: effect), and said no for cloth, meat, reagents. The answer
  -- is in the item's tooltip: a requirement the player does not meet (level, class, race, skill,
  -- proficiency, reputation) is written in red. A broken item's red durability line is not a
  -- requirement. An item the client has not loaded yet reads as usable.
  local scan
  local durability = _G.DURABILITY_TEMPLATE and DURABILITY_TEMPLATE:gsub("%%d", "%%d+")
  local function red(fs)
    if not fs or not fs:IsShown() then return false end
    local text = fs:GetText()
    if not text or text == "" then return false end
    local r, g, b = fs:GetTextColor()
    if not (r and r > .9 and g < .2 and b < .2) then return false end
    if durability and text:find(durability) then return false end
    return true
  end
  -- The answer per item is kept: building a tooltip is slow, and the bags asked it for every slot
  -- on every opening and bag change. Becoming able to use more (a level, a skill point, a spell)
  -- only turns "no" into "yes", so those drop the "no" answers; a reputation change drops all.
  local answers = {}
  local watch = CreateFrame("Frame")
  for _, ev in ipairs({ "PLAYER_LEVEL_UP", "SKILL_LINES_CHANGED", "SPELLS_CHANGED", "UPDATE_FACTION",
    "PLAYER_PVP_RANK_CHANGED" }) do
    watch:RegisterEvent(ev)
  end
  watch:SetScript("OnEvent", function(_, event)
    for k, v in pairs(answers) do
      if event == "UPDATE_FACTION" or v == false then answers[k] = nil end
    end
  end)
  P.pfCanUseItemAnswers = answers
  fill(P, "C_PlayerInfo", "CanUseItem", function(id)
    if not id then return true end
    local known = answers[id]
    if known ~= nil then return known end
    -- (an item the client has not loaded: asking its tooltip would ask the server; usable for now)
    local itemID = type(id) == "number" and id or tonumber(string.match(tostring(id), "item:(%d+)"))
    if itemID and C_Item and C_Item.IsItemDataCachedByID and not C_Item.IsItemDataCachedByID(itemID) then
      return true
    end
    if not scan then
      scan = CreateFrame("GameTooltip", "pfCompatCanUseScan", nil, "GameTooltipTemplate")
    end
    scan:SetOwner(WorldFrame, "ANCHOR_NONE")
    scan:ClearLines()
    scan:SetHyperlink(type(id) == "number" and ("item:" .. id) or id)
    local lines = scan:NumLines()
    local usable = true
    for i = 2, lines do
      if red(_G["pfCompatCanUseScanTextLeft" .. i]) or red(_G["pfCompatCanUseScanTextRight" .. i]) then
        usable = false
        break
      end
    end
    scan:Hide()
    -- (a tooltip with no lines is an item not loaded yet: not kept)
    if lines > 0 then answers[id] = usable end
    return usable
  end)

  local UA = ns("C_UnitAuras")
  -- returns a colour object (:GetRGBA()) for a dispel type; "" / unknown = the border default
  fill(UA, "C_UnitAuras", "GetAuraDispelTypeColor", function(dispelType)
    local t = _G.DebuffTypeColor
    local c = t and (t[dispelType or ""] or t["none"]) or nil
    local r, g, b = c and c.r or .8, c and c.g or 0, c and c.b or 0
    if _G.CreateColor then return CreateColor(r, g, b, 1) end
    return { GetRGBA = function() return r, g, b, 1 end, GetRGB = function() return r, g, b end }
  end)
  fill(UA, "C_UnitAuras", "UnitAura", function(unit, index, filter)
    local data = UA.GetAuraDataByIndex and UA.GetAuraDataByIndex(unit, index, filter)
    if not data then return nil end
    return data.name, data.icon, data.applications, data.dispelName,
      data.duration, data.expirationTime, data.sourceUnit, data.isStealable,
      data.nameplateShowPersonal, data.spellId
  end)
end

-- ------------------------------------------------- friends / guild (legacy globals)
do
  local F = _G.C_FriendList
  if F then
    fill(_G, "_G", "GetNumFriends", F.GetNumFriends)
    fill(_G, "_G", "GetNumOnlineFriends", F.GetNumOnlineFriends)
    fill(_G, "_G", "ShowFriends", F.ShowFriends)
  end
  fill(_G, "_G", "GuildRoster", (_G.C_GuildInfo and C_GuildInfo.GuildRoster))
  fill(_G, "_G", "GetNumFriends", function() return 0 end)
  fill(_G, "_G", "GetNumGuildMembers", function() return 0 end)
  fill(_G, "_G", "GuildRoster", function() end)
end

-- ------------------------------------------------------------- addon messages
-- 1.14: SendAddonMessage moved to C_ChatInfo, and a client only receives prefixes it registered.
-- pfUI's prefixes: update notice, heal prediction (HealComm 1.x protocol), CTRA resurrection.
if not _G.SendAddonMessage and type(_G.C_ChatInfo) == "table" and C_ChatInfo.SendAddonMessage then
  compat.envExtras = compat.envExtras or {}
  local registered = {}
  local function register(prefix)
    if registered[prefix] or not C_ChatInfo.RegisterAddonMessagePrefix then return end
    registered[prefix] = true
    C_ChatInfo.RegisterAddonMessagePrefix(prefix)
  end
  for _, prefix in ipairs({ "pfUI-brues", "HealComm", "CTRA" }) do register(prefix) end
  compat.envExtras.SendAddonMessage = function(prefix, msg, chan, target)
    register(prefix)
    return C_ChatInfo.SendAddonMessage(prefix, msg, chan, target)
  end
  note("SendAddonMessage (C_ChatInfo, prefixes registered)")
end
