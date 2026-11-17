-- Offline test for libs/libbagsort.lua with a fake 1.14 container API in which, like the real client,
-- a swap locks both slots until the server confirms it (BAG_UPDATE_DELAYED).
-- Run: lua5.1 test/test_bagsort.lua (from the repo root)
local fails, passes = 0, 0
local function check(c, m) if c then passes = passes + 1 else fails = fails + 1; print("FAIL: " .. m) end end

-- items: id -> { name, quality, classID, subClassID, maxStack }
local ITEMS = {
  [6948] = { "Hearthstone", 1, 15, 0, 1 },
  [2589] = { "Linen Cloth", 1, 7, 5, 20 },
  [858]  = { "Lesser Healing Potion", 1, 0, 1, 5 },
  [2070] = { "Darnassian Bleu", 1, 0, 5, 20 },
  [3300] = { "Rabbit's Foot", 0, 15, 0, 10 },
  [2488] = { "Gladius", 2, 2, 7, 1 },
}

local bags = { [0] = {}, [1] = {} }
local size = { [0] = 8, [1] = 6 }
local locked = {}
local function key(b, s) return b * 100 + s end
local function put(b, s, id, count) bags[b][s] = { id = id, count = count } end
put(0, 1, 2589, 7); put(0, 2, 3300, 2); put(0, 3, 2070, 4); put(0, 5, 2589, 9)
put(0, 6, 858, 3); put(1, 1, 6948, 1); put(1, 2, 2488, 1); put(1, 4, 2070, 12); put(1, 6, 858, 1)

local function total(id)
  local n = 0
  for b, slots in pairs(bags) do for s, it in pairs(slots) do if it.id == id then n = n + it.count end end end
  return n
end
local before = {}
for id in pairs(ITEMS) do before[id] = total(id) end

-- ---- fake client
local frames = {}
local idx = {}
function idx:RegisterEvent(e) self.ev[e] = true end
function idx:UnregisterEvent(e) self.ev[e] = nil end
function idx:SetScript(n, f) self.sc[n] = f end
local mt = { __index = idx }
local env = setmetatable({}, { __index = _G })
env.CreateFrame = function() local f = setmetatable({ ev = {}, sc = {} }, mt); frames[#frames + 1] = f; return f end
env.pfScript = function(_, fn) return function(self, ev, ...) env.event = ev; return fn(self, ev, ...) end end
env.Enum = { ItemClass = { Weapon = 2, Armor = 4, Consumable = 0, Reagent = 5, Tradegoods = 7, Questitem = 12 },
  ItemQuality = { Poor = 0, Common = 1, Uncommon = 2, Rare = 3, Epic = 4 } }
env.HEARTHSTONE_ITEM_ID = 6948
env.tinsert = table.insert
env.GetContainerNumSlots = function(b) return size[b] or 0 end
env.GetContainerItemInfo = function(b, s)
  local it = bags[b] and bags[b][s]
  if it then return 1, it.count, locked[key(b, s)] end
  return nil, nil, locked[key(b, s)]
end
env.GetInventoryItemID = function() return nil end
env.ContainerIDToInventoryID = function(b) return 19 + b end
local swaps = 0
env.C_Container = {
  GetContainerItemID = function(b, s) local it = bags[b][s]; return it and it.id end,
  SwapItems = function(sb, ss, db, ds)
    assert(not locked[key(sb, ss)] and not locked[key(db, ds)], "swap on a locked slot")
    bags[sb][ss], bags[db][ds] = bags[db][ds], bags[sb][ss]
    locked[key(sb, ss)], locked[key(db, ds)] = true, true
    swaps = swaps + 1
  end,
  MoveItem = function(sb, ss, db, ds, count)
    local src, dst = bags[sb][ss], bags[db][ds]
    assert(src and dst and src.id == dst.id, "merge of different items")
    dst.count = dst.count + count; src.count = src.count - count
    if src.count == 0 then bags[sb][ss] = nil end
    locked[key(sb, ss)], locked[key(db, ds)] = true, true
  end,
}
env.C_Item = {
  GetItemInfo = function(id) local i = ITEMS[id]; return i[1], nil, i[2], nil, nil, nil, nil, i[5], "", nil, nil, i[3], i[4] end,
  GetItemMaxStackSizeByID = function(id) return ITEMS[id][5] end,
  GetItemFamily = function() return 0 end,
}
env.pfUI = { api = {}, GetEnvironment = function() return env end }
env.setfenv = setfenv

local chunk = assert(loadfile("pfUI/libs/libbagsort.lua"))
setfenv(chunk, env)
chunk()
local lib = env.pfUI.api.libbagsort
check(lib ~= nil, "libbagsort loads")

-- the server confirms everything, then the client reports BAG_UPDATE_DELAYED
local function confirm()
  locked = {}
  for _, f in ipairs(frames) do
    if f.ev.BAG_UPDATE_DELAYED and f.sc.OnEvent then f.sc.OnEvent(f, "BAG_UPDATE_DELAYED") end
  end
end

lib:Sort({ 0, 1 })
local rounds = 0
while lib.bagList and rounds < 50 do confirm(); rounds = rounds + 1 end
check(lib.bagList == nil, "sort finishes (" .. rounds .. " server rounds)")

for id in pairs(ITEMS) do check(total(id) == before[id], "no items lost: " .. ITEMS[id][1]) end
check(bags[0][1] and bags[0][1].id == 6948, "hearthstone first")
local stacks = 0
for _, slots in pairs(bags) do for _, it in pairs(slots) do if it.id == 2589 then stacks = stacks + 1 end end end
check(stacks == 1, "linen merged into one stack")
-- the gray item sits at the end of the last bag
local last
for s = size[1], 1, -1 do if bags[1][s] then last = bags[1][s]; break end end
check(last and last.id == 3300, "gray item last")
-- the items fill the front without gaps (junk from the back)
local seenGap, gapBeforeItem = false, false
for _, b in ipairs({ 0, 1 }) do for s = 1, size[b] do
  local it = bags[b][s]
  if not it then seenGap = true elseif seenGap and it.id ~= 3300 then gapBeforeItem = true end
end end
check(not gapBeforeItem, "no gaps between sorted items")

print(passes .. " passed, " .. fails .. " failed")
os.exit(fails == 0 and 0 or 1)
