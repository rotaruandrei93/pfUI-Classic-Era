-- Offline test for compat/events114.lua + apis114.lua (plain Lua 5.1, mock 1.14.2-like client)
local fails, passes = 0, 0
local function check(c, m) if c then passes = passes + 1 else fails = fails + 1; print("FAIL: " .. m) end end
local function eq(a, b, m) check(a == b, m .. " (got " .. tostring(a) .. ", want " .. tostring(b) .. ")") end

-- mock frames: only GROUP_ROSTER_UPDATE etc. are valid events
local valid = { UNIT_AURA = true, UPDATE_FACTION = true, GROUP_ROSTER_UPDATE = true, PLAYER_ENTERING_WORLD = true, ADDON_LOADED = true, PLAYER_LOGIN = true, UNIT_TARGET = true,
  PLAYER_LEVEL_UP = true, SKILL_LINES_CHANGED = true, SPELLS_CHANGED = true, PLAYER_PVP_RANK_CHANGED = true }
local idx = {}
function idx:RegisterEvent(e) if not valid[e] then error("Attempt to register unknown event \"" .. e .. "\"") end; self.ev[e] = true end
function idx:UnregisterEvent(e) self.ev[e] = nil end
function idx:SetScript(n, f) self.sc[n] = f end
function idx:HookScript(n, f) self.sc[n] = f end
local mt = { __index = idx }
function CreateFrame() return setmetatable({ ev = {}, sc = {} }, mt) end
function geterrorhandler() return function(e) print("ERR", e) end end
local frames = {}
local oc = CreateFrame
function CreateFrame(...) local f = oc(...); frames[#frames + 1] = f; return f end
local function send(f, e, ...) if f.ev[e] and f.sc.OnEvent then f.sc.OnEvent(f, e, ...) end end
function IsLoggedIn() return false end
function IsAddOnLoaded() return false end

pfUI_Compat114 = { filled = {}, probe = function(t) return CreateFrame(t) end }
dofile("pfUI/compat/events114.lua")

-- unknown event on a plain frame no longer errors
local f = CreateFrame("Frame")
pfUI_Compat114.evShim(f)
local ok = pcall(f.RegisterEvent, f, "PARTY_MEMBERS_CHANGED")
check(ok, "legacy RegisterEvent doesn't error")
check(f.ev.GROUP_ROSTER_UPDATE, "legacy name registers GROUP_ROSTER_UPDATE")
ok = pcall(f.RegisterEvent, f, "NOT_A_REAL_EVENT")
check(ok, "unknown event swallowed")
check(pfUI_Compat114.rejectedEvents.NOT_A_REAL_EVENT, "unknown event recorded")

-- EventUtil
local got = {}
EventUtil.RegisterOnceFrameEventAndCallback("PLAYER_ENTERING_WORLD", function() got[#got + 1] = "once" end)
EventUtil.ContinueOnPlayerLogin(function() got[#got + 1] = "login" end)
EventUtil.ContinueOnAddOnLoaded("Foo", function() got[#got + 1] = "foo" end)
local u = pfUI_Compat114.util
send(u.frame, "PLAYER_ENTERING_WORLD"); send(u.frame, "PLAYER_ENTERING_WORLD")
eq(#got, 1, "once fires once")
send(u.frame, "PLAYER_LOGIN"); eq(got[2], "login", "login continuation")
send(u.frame, "ADDON_LOADED", "Bar"); eq(#got, 2, "other addon ignored")
send(u.frame, "ADDON_LOADED", "Foo"); eq(got[3], "foo", "addon continuation")
send(u.frame, "ADDON_LOADED", "Foo"); eq(#got, 3, "addon continuation fires once")

-- pfUI.events
local ev = pfUI_CreateEventRegistry()
local seen = {}
ev:RegisterFrameEventAndCallback("UNIT_TARGET", function(_, unit) seen[#seen + 1] = unit end)
local h = ev:RegisterFrameEventAndCallbackWithHandle("PARTY_MEMBERS_CHANGED", function() seen[#seen + 1] = "grp" end)
send(ev.frame, "UNIT_TARGET", "player"); eq(seen[1], "player", "frame event callback gets event args (no event name)")
send(ev.frame, "GROUP_ROSTER_UPDATE"); eq(seen[2], "grp", "legacy callback fires on GROUP_ROSTER_UPDATE")
h:Unregister(); send(ev.frame, "GROUP_ROSTER_UPDATE"); eq(#seen, 2, "handle:Unregister stops it")
local c = {}
ev:RegisterCallback("x", function(owner, a, b) c[#c + 1] = tostring(owner) .. a .. b end, "own")
ev:TriggerEvent("x", 1, 2); eq(c[1], "own12", "custom callback owner + args")
ev:TriggerEvent("nothing")
ev:RegisterCallback("bad", function() error("boom") end); ev:TriggerEvent("bad")  -- must not throw

-- formatter
Enum = Enum
local R = Enum.NumericRuleFormatRounding
local F = C_StringUtil.CreateNumericRuleFormatter()
F:SetBreakpoints({
  { threshold = 0, format = "%d", components = { { step = 1, rounding = R.Down } } },
  { threshold = 1000, format = "%gk", components = { { div = 1000, step = 0.1, rounding = R.Down } } },
})
eq(F:FormatNumber(999), "999", "formatter small"); eq(F:FormatNumber(1550), "1.5k", "formatter k")
local T = C_StringUtil.CreateNumericRuleFormatter()
T:SetBreakpoints({ { threshold = 0, format = "%d:%02d", components = {
  { div = 60, step = 1, rounding = R.Down }, { div = 1, mod = 60, step = 1, rounding = R.Down } } } })
eq(T:FormatNumber(125), "2:05", "mm:ss two components")
local CD = C_StringUtil.CreateNumericRuleFormatter()
CD:SetBreakpoints({ { threshold = 0, step = 1, rounding = R.Up, format = "%d" }, { threshold = 99, format = "%dm", components = { { div = 60, step = 1, rounding = R.Up } } } })
eq(CD:FormatNumber(2.1), "3", "round up"); eq(CD:FormatNumber(120), "2m", "minutes")
eq(TableIsEmpty(nil), true, "TableIsEmpty nil"); eq(TableIsEmpty({}), true, "empty"); eq(TableIsEmpty({1}), false, "nonempty")

-- apis114
function GetAddOnInfo(n) if n == "Real" then return "Real", "t", "n", true, nil end return nil end
function GetContainerItemInfo(b, s) if s == 1 then return 134, 3, false, 2, false, false, "|cff|Hitem:1234:0|h[X]|h|r", false, false, 1234, true end end
function GetContainerItemLink(b, s) if s == 1 then return "|Hitem:1234:0|h[X]|h" end end
function PickupContainerItem(b, s) end
dofile("pfUI/compat/apis114.lua")
eq(C_AddOns.DoesAddOnExist("Real"), true, "addon exists"); eq(C_AddOns.DoesAddOnExist("Nope"), false, "addon missing")
local i = C_Container.GetContainerItemInfo(0, 1)
eq(i.stackCount, 3, "container info table"); eq(i.itemID, 1234, "item id"); eq(C_Container.GetContainerItemInfo(0, 2), nil, "empty slot nil")
eq(C_Container.GetContainerItemID(0, 1), 1234, "GetContainerItemID")

-- ==== unit-filtered legacy events (build 33) ===================================
do
  local reg = pfUI_CreateEventRegistry()
  local df = frames[#frames]
  local seen = {}
  reg:RegisterFrameEventAndCallback("PLAYER_AURAS_CHANGED", function(_, unit) seen[#seen + 1] = unit end)
  send(df, "UNIT_AURA", "target")
  eq(#seen, 0, "PLAYER_AURAS_CHANGED listener: the target's aura change does not reach it")
  send(df, "UNIT_AURA", "player")
  eq(seen[1], "player", "PLAYER_AURAS_CHANGED listener: the player's aura change does")
  local rep = {}
  reg:RegisterFrameEventAndCallback("FACTION_STANDING_CHANGED", function() rep[#rep + 1] = 1 end)
  send(df, "UPDATE_FACTION")
  eq(#rep, 1, "FACTION_STANDING_CHANGED listener fires on UPDATE_FACTION")
end

print(passes .. " passed, " .. fails .. " failed")
os.exit(fails == 0 and 0 or 1)

