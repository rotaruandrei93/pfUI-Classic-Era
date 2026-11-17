-- pfUI 1.14 compat, part 7: the last 1.12 / ClassicAPI / Nampower globals pfUI still calls and
-- that the 1.14.2 client does not have. Found by comparing every global pfUI reads against the
-- 1.14.2 API list. Everything is only added when missing.

local compat = _G.pfUI_Compat114
if not compat or compat.final114 then return end
compat.final114 = true

local _G = _G
local type, select, tonumber, pcall, ipairs = type, select, tonumber, pcall, ipairs
local function note(label) compat.filled[#compat.filled + 1] = label end
local function def(name, fn)
  if _G[name] == nil then _G[name] = fn; note(name) end
end

-- ------------------------------------------------------------------ item ids
local function idFromLink(link)
  if type(link) ~= "string" then return nil end
  return tonumber(link:match("item:(%d+)"))
end
compat.ItemIDFromLink = idFromLink

local function byLink(getterName)
  return function(...)
    local getter = _G[getterName]
    if not getter then return nil end
    return idFromLink(getter(...))
  end
end
def("GetLootRollItemID", byLink("GetLootRollItemLink"))
def("GetLootSlotItemID", byLink("GetLootSlotLink"))
def("GetQuestLogItemID", byLink("GetQuestLogItemLink"))
def("GetQuestItemID", byLink("GetQuestItemLink"))
def("GetTradeSkillItemID", byLink("GetTradeSkillItemLink"))
def("GetTradeSkillReagentItemID", byLink("GetTradeSkillReagentItemLink"))
def("GetCraftReagentItemID", byLink("GetCraftReagentItemLink"))
def("GetCraftItemID", byLink("GetCraftItemLink"))
def("GetInboxItemID", function(index, attachment)
  return GetInboxItemLink and idFromLink(GetInboxItemLink(index, attachment or 1))
end)
def("GetMerchantItemID", byLink("GetMerchantItemLink"))
def("GetInventoryItemID", function(unit, slot) return idFromLink(GetInventoryItemLink(unit, slot)) end)

-- the item placed in the auction house's sell slot
def("GetAuctionSellItemLink", function()
  if not GetAuctionSellItemInfo then return nil end
  local name, _, _, _, _, _, _, _, _, itemID = GetAuctionSellItemInfo()
  if itemID then
    local _, link = GetItemInfo(itemID)
    return link or ("item:" .. itemID)
  end
  if name then
    local _, link = GetItemInfo(name)
    return link
  end
end)

-- Tooltip helpers: on ClassicAPI GetItem()/GetSpell() return the id as a third value, on 1.14.2
-- GetItem() returns (name, link) and GetSpell() returns (name, id).
function _G.pfUI_TooltipItemID(tooltip)
  if not tooltip or not tooltip.GetItem then return nil end
  local ok, _, link, id = pcall(tooltip.GetItem, tooltip)
  if not ok then return nil end
  return tonumber(id) or idFromLink(link)
end
function _G.pfUI_TooltipSpellID(tooltip)
  if not tooltip or not tooltip.GetSpell then return nil end
  local ok, _, a, b = pcall(tooltip.GetSpell, tooltip)
  if not ok then return nil end
  if type(b) == "number" then return b end
  if type(a) == "number" then return a end
  return nil
end

-- ------------------------------------------------------------------ repair cost of one slot
do
  local scanner
  def("GetInventoryItemRepairCost", function(slot)
    if not scanner then
      scanner = CreateFrame("GameTooltip", "pfUICompatRepairScanner", nil, "GameTooltipTemplate")
      scanner:SetOwner(UIParent or WorldFrame, "ANCHOR_NONE")
    end
    scanner:ClearLines()
    local ok, _, _, cost = pcall(scanner.SetInventoryItem, scanner, "player", slot)
    return ok and tonumber(cost) or 0
  end)
end

-- ------------------------------------------------------------------ small helpers
def("CreateSimpleTextureMarkup", function(file, width, height)
  return ("|T%s:%d:%d|t"):format(tostring(file), height or width or 0, width or height or 0)
end)

def("FindSpellBookSlotByID", function(spellID)
  if FindSpellBookSlotBySpellID then return FindSpellBookSlotBySpellID(spellID) end
end)

def("LootSlotIsCoin", function(slot)
  return GetLootSlotType and GetLootSlotType(slot) == (LOOT_SLOT_MONEY or 2)
end)
def("LootSlotIsItem", function(slot)
  if GetLootSlotType then return GetLootSlotType(slot) == (LOOT_SLOT_ITEM or 1) end
  return LootSlotHasItem and LootSlotHasItem(slot)
end)

def("SitOrStand", function() if DoEmote then DoEmote("STAND") end end)
def("ToggleBattlefieldMinimap", function() if ToggleBattlefieldMap then ToggleBattlefieldMap() end end)
def("ToggleTimeManager", function()
  if not _G.TimeManager_Toggle and LoadAddOn then pcall(LoadAddOn, "Blizzard_TimeManager") end
  if _G.TimeManager_Toggle then TimeManager_Toggle() end
end)
def("TakeScreenshot", function() if Screenshot then Screenshot() end end)
-- 1.12's UIOptionsFrame kept its settings in Lua globals; on 1.14 they are CVars
def("UIOptionsFrame_Load", function() end)
def("UIOptionsFrame_Save", function() end)

def("ICON_FILTER_ALL", ALL or "All")
def("ICON_FILTER_SPELL", SPELLS or "Spells")
def("ICON_FILTER_ITEM", ITEMS or "Items")
def("ICON_SELECTION_TITLE_CURRENT", "Current icon")

-- EquipmentManager_GetLocationData (newer clients). 1.14.2 has neither it nor
-- EquipmentManager_UnpackLocation, so the packed location of GetInventoryItemsForSlot is decoded
-- here: flag bits for player / bags / bank, the bag index shifted left by 8, the slot in the low byte.
def("EquipmentManager_GetLocationData", function(location)
  local data = { isPlayer = false, isBank = false, isBags = false }
  if type(location) ~= "number" or location < 0 then return data end
  if EquipmentManager_UnpackLocation then
    local player, bank, bags, a, b, c = EquipmentManager_UnpackLocation(location)
    data.isPlayer, data.isBank, data.isBags = player and true or false, bank and true or false, bags and true or false
    -- with void storage in the signature the slot and bag move one place to the right
    if type(a) == "boolean" then data.slot, data.bag = b, c else data.slot, data.bag = a, b end
    return data
  end
  local PLAYER = ITEM_INVENTORY_LOCATION_PLAYER or 0x00100000
  local BAGS = ITEM_INVENTORY_LOCATION_BAGS or 0x00200000
  local BANK = ITEM_INVENTORY_LOCATION_BANK or 0x00400000
  local OFFSET = ITEM_INVENTORY_BAG_BIT_OFFSET or 8
  local band = bit.band
  local player, bags, bank = band(location, PLAYER) ~= 0, band(location, BAGS) ~= 0, band(location, BANK) ~= 0
  local index = band(location, PLAYER - 1)   -- everything below the flag bits
  data.isBank = bank
  if bags then
    data.isBags = true
    data.bag = math.floor(index / 2 ^ OFFSET)
    data.slot = index - data.bag * 2 ^ OFFSET
    -- bank bags come after the four player bags
    if bank then data.bag = data.bag + (ITEM_INVENTORY_BANK_BAG_OFFSET or 4) end
  else
    data.isPlayer = player and not bank
    data.slot = index
    if bank and BANK_CONTAINER_INVENTORY_OFFSET then data.slot = index - BANK_CONTAINER_INVENTORY_OFFSET; data.bag = BANK_CONTAINER end
  end
  return data
end)

-- ------------------------------------------------------------------ unit helpers
-- UnitSelectionType: 0 hostile, 1 unfriendly, 2 neutral, 3 friendly, 4 unflagged player
def("UnitSelectionType", function(unit)
  if UnitIsPlayer(unit) then
    if UnitCanAttack("player", unit) then return 0 end
    return UnitIsPVP(unit) and 3 or 4
  end
  local reaction = UnitReaction(unit, "player")
  if not reaction then return 2 end
  if reaction <= 2 then return 0 elseif reaction == 3 then return 1 elseif reaction == 4 then return 2 end
  return 3
end)

-- CreatureType.dbc ids. Only Critter (8) and Totem (11) matter to pfUI; the type name is localized.
do
  local ids = {
    Beast = 1, Dragonkin = 2, Demon = 3, Elemental = 4, Giant = 5, Undead = 6, Humanoid = 7,
    Critter = 8, Mechanical = 9, ["Not specified"] = 10, Totem = 11,
    Kleintier = 8, Bestiole = 8, ["Alimaña"] = 8, ["Существо"] = 8, ["동물"] = 8, ["小动物"] = 8, ["小動物"] = 8,
    ["Tótem"] = 11, ["Тотем"] = 11, ["토템"] = 11, ["图腾"] = 11, ["圖騰"] = 11,
  }
  def("UnitCreatureTypeID", function(unit)
    local t = UnitCreatureType(unit)
    return t and ids[t] or (t and 10) or nil
  end)
end
def("UnitCreatedBySpell", function() return nil end)

local scanUnits
local function unitList()
  if scanUnits then return scanUnits end
  scanUnits = { "player", "target", "pet", "mouseover", "targettarget", "pettarget" }
  for i = 1, 4 do scanUnits[#scanUnits + 1] = "party" .. i; scanUnits[#scanUnits + 1] = "partypet" .. i end
  for i = 1, 40 do scanUnits[#scanUnits + 1] = "raid" .. i end
  for i = 1, 40 do scanUnits[#scanUnits + 1] = "raidpet" .. i end
  for i = 1, 40 do scanUnits[#scanUnits + 1] = "nameplate" .. i end
  return scanUnits
end

def("UnitTokenFromGUID", function(guid)
  if not guid then return nil end
  for _, unit in ipairs(unitList()) do
    if UnitGUID(unit) == guid then return unit end
  end
end)

def("UnitTokenFromName", function(name)
  if type(name) ~= "string" or name == "" then return nil end
  local lower = name:lower()
  for _, unit in ipairs(unitList()) do
    local n = UnitName(unit)
    if n and n:lower() == lower then return unit end
  end
end)

def("UnitNameFromGUID", function(guid)
  if not guid then return nil end
  if GetPlayerInfoByGUID then
    local ok, _, _, _, _, _, name = pcall(GetPlayerInfoByGUID, guid)
    if ok and name and name ~= "" then return name end
  end
  local unit = UnitTokenFromGUID(guid)
  return unit and UnitName(unit) or nil
end)

-- ClassicAPI names the target of a cast. 1.14 does not; the caster's friendly target is the
-- best guess (a heal on yourself without a target counts as a self cast).
def("UnitSpellTargetName", function(unit)
  if not unit then return nil end
  local target = unit .. "target"
  if UnitExists(target) and UnitIsFriend(unit, target) then return (UnitName(target)) end
  return (UnitName(unit))
end)

-- ------------------------------------------------------------------ protected actions
-- On 1.14 these may only be called by Blizzard code (secure buttons, macros, key bindings); from
-- an addon they do nothing but raise the "blocked from an action" popup. pfUI's module
-- environment gets replacements (pfUI.lua) that print one notice per function and return.
function compat.CanCallProtected()
  return false
end

do
  local warned = {}
  local function notice(name)
    if warned[name] then return end
    warned[name] = true
    local frame = DEFAULT_CHAT_FRAME
    if frame and frame.AddMessage then
      frame:AddMessage("|cff33ffccpf|cffffffffUI|r: " .. name .. "() is reserved for Blizzard code on this client. "
        .. "Use a macro or a key binding for this (for example /cast [@mouseover] Spell).", 1, .8, .2)
    end
  end
  compat.protectedEnv = {}
  -- always blocked for addons
  for _, name in ipairs({
    "TargetUnit", "AssistUnit", "TargetByName", "TargetLastTarget", "TargetLastEnemy", "TargetNearestEnemy",
    "TargetNearestFriend", "ClearTarget", "FocusUnit", "ClearFocus", "CastSpellByName", "CastSpell",
    "CastSpellByID", "UseAction", "CastPetAction", "CastShapeshiftForm", "TogglePetAutocast", "AttackTarget",
    "PetAttack", "SpellTargetUnit", "SpellStopTargeting", "SpellStopCasting", "UseInventoryItem",
    "UseItemByName", "RunMacro", "RunMacroText", "DropItemOnUnit", "TargetTotem", "DestroyTotem",
    "CancelShapeshiftForm", "StartAttack", "StopAttack", "PetStopAttack",
  }) do
    compat.protectedEnv[name] = function() notice(name) end
  end
  -- only blocked during combat
  for _, name in ipairs({ "PickupAction", "PlaceAction", "PickupPetAction", "ChangeActionBarPage", "SetBinding",
    "SetBindingClick", "SaveBindings" }) do
    compat.protectedEnv[name] = function(...)
      local real = _G[name]
      if not real then return end
      if InCombatLockdown and InCombatLockdown() then
        if UIErrorsFrame and ERR_NOT_IN_COMBAT then UIErrorsFrame:AddMessage(ERR_NOT_IN_COMBAT, 1, .1, .1) end
        return
      end
      return real(...)
    end
  end
end

-- ------------------------------------------------------------------ keyring size
-- 1.12 reports 0 slots for the keyring container (-2) and pfUI asks GetKeyRingSize() when the
-- keyring is toggled on. 1.14 reports the real size, which made the keyring always visible.
compat.envExtras = compat.envExtras or {}
compat.envExtras.GetContainerNumSlots = function(bag)
  if bag == -2 then return 0 end
  local fn = _G.GetContainerNumSlots or (C_Container and C_Container.GetContainerNumSlots)
  return fn and fn(bag) or 0
end
