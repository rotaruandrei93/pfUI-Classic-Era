-- aux on the 1.14 client: the auction functions of 1.12 that aux calls, made from the 1.14 ones.
-- Only aux's files see them (libs/package.lua puts this table before the global one).
--
--  * Item classes: 1.12 numbered them 1..10 in the auction house's order and returned names;
--    1.14 knows them by class ID (Enum.ItemClass). The order is the same.
--  * Armor slots: 1.12's GetAuctionInvTypes gave INVTYPE_ tokens; 1.14 filters by inventory type
--    number, in the list the 1.14 auction house uses.
--  * QueryAuctionItems: 1.12 took (name, minLevel, maxLevel, slot, class, subclass, page, usable,
--    quality); 1.14 takes (name, minLevel, maxLevel, page, usable, quality, getAll, exact, filters).
local shim = pfUI_aux_shim or {}
pfUI_aux_shim = shim

local CLASSES = { 2, 4, 1, 0, 7, 6, 11, 9, 5, 15 } -- weapon, armor, container, consumable, trade goods,
                                                    -- projectile, quiver, recipe, reagent, miscellaneous
local ARMOR_SLOTS = {
  { "INVTYPE_HEAD", 1 }, { "INVTYPE_NECK", 2 }, { "INVTYPE_SHOULDER", 3 }, { "INVTYPE_BODY", 4 },
  { "INVTYPE_CHEST", 5, 20 }, { "INVTYPE_WAIST", 6 }, { "INVTYPE_LEGS", 7 }, { "INVTYPE_FEET", 8 },
  { "INVTYPE_WRIST", 9 }, { "INVTYPE_HAND", 10 }, { "INVTYPE_FINGER", 11 }, { "INVTYPE_TRINKET", 12 },
  { "INVTYPE_CLOAK", 16 }, { "INVTYPE_HOLDABLE", 23 },
}
shim.AUX_CLASS_IDS = CLASSES
shim.AUX_ARMOR_SLOTS = ARMOR_SLOTS

-- the class ID's subclass IDs, in the 1.14 auction house's order
local function SubClassIDs(classID)
  if classID == nil then return {} end
  return { GetAuctionItemSubClasses(classID) }
end

function shim.GetAuctionItemClasses()
  local names = {}
  for i, id in ipairs(CLASSES) do names[i] = GetItemClassInfo(id) end
  return unpack(names)
end

function shim.GetAuctionItemSubClasses(class)
  local classID = CLASSES[class or 0]
  if not classID then return end
  local names = {}
  for i, sub in ipairs(SubClassIDs(classID)) do names[i] = GetItemSubClassInfo(classID, sub) end
  return unpack(names)
end

function shim.GetAuctionInvTypes(class, subclass)
  if CLASSES[class or 0] ~= 4 then return end
  local tokens = {}
  for i, slot in ipairs(ARMOR_SLOTS) do tokens[i] = slot[1] end
  return unpack(tokens)
end

-- 1.12's arguments -> the 1.14 filter list
function shim.AuxFilters(slot, class, subclass)
  local classID = CLASSES[class or 0]
  if not classID then return nil end
  local subID = subclass and SubClassIDs(classID)[subclass]
  local armor = ARMOR_SLOTS[slot or 0]
  if classID == 4 and armor then
    local filters = {}
    for i = 2, table.getn(armor) do
      table.insert(filters, { classID = classID, subClassID = subID, inventoryType = armor[i] })
    end
    return filters
  end
  return { { classID = classID, subClassID = subID } }
end

function shim.QueryAuctionItems(name, minLevel, maxLevel, slot, class, subclass, page, usable, quality)
  return QueryAuctionItems(name or "", minLevel, maxLevel, page or 0, usable and true or false,
    quality or -1, false, false, shim.AuxFilters(slot, class, subclass))
end

-- 1.12's FauxScrollFrame_OnVerticalScroll(itemHeight, update) read the frame and the offset from this and
-- arg1; 1.14's takes (frame, offset, itemHeight, update). The 1.12 call errored when the auction list scrolled.
function shim.FauxScrollFrame_OnVerticalScroll(a, b, ...)
  if type(a) == "number" then return FauxScrollFrame_OnVerticalScroll(this, arg1, a, b) end
  return FauxScrollFrame_OnVerticalScroll(a, b, ...)
end

-- 1.14 added the level column's header and the full names of bidder and owner; aux reads 1.12's order:
-- name, texture, count, quality, usable, level, start price, min increment, buyout, high bid,
-- high bidder, owner, sale status
function shim.GetAuctionItemInfo(list, index)
  local name, texture, count, quality, usable, level, _, minBid, minIncrement, buyout, bid, highBidder,
    _, owner, _, saleStatus = GetAuctionItemInfo(list, index)
  return name, texture, count, quality, usable, level, minBid, minIncrement, buyout, bid, highBidder,
    owner, saleStatus
end

-- 1.14 put the item level before the required level and gives the full link (1.12: the item
-- string): name, item string, quality, required level, class, subclass, stack, slot, texture, ...
function shim.GetItemInfo(item)
  local name, link, quality, _, minLevel, class, subclass, stack, slot, texture, sellPrice = GetItemInfo(item)
  if not name then return end
  local itemstring = link and string.match(link, "|H(item:[^|]+)|h") or link
  return name, itemstring, quality, minLevel, class, subclass, stack, slot, texture, sellPrice
end
