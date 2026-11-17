local fails, passes = 0, 0
local function check(c, m) if c then passes = passes + 1 else fails = fails + 1; print("FAIL: " .. m) end end
local function eq(a, b, m) check(a == b, m .. " (got " .. tostring(a) .. ", want " .. tostring(b) .. ")") end

-- mock client
local now = 100
function GetTime() return now end
local timers = {}
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
local function runTimers() local t = timers; timers = {}; for _, f in ipairs(t) do f() end end
local fsIdx = {}; fsIdx.__index = fsIdx
function fsIdx:SetFont() end function fsIdx:SetPoint() end function fsIdx:SetText(t) self.text = t end
function fsIdx:SetTextColor(...) self.col = { ... } end
local frIdx = {}
function frIdx:IsObjectType(t) return t == "Frame" end
function frIdx:GetObjectType() return "Frame" end
function frIdx:GetWidth() return 10 end
function frIdx:GetHeight() return 20 end
function frIdx:CreateTexture() return setmetatable({}, { __index = frIdx }) end
function frIdx:CreateFontString() return setmetatable({}, fsIdx) end
function frIdx:GetFontString() return self.fs end
function frIdx:SetFontString(f) self.fs = f end
function frIdx:RegisterEvent() end
function frIdx:Show() self.shown = true end function frIdx:Hide() self.shown = false end
function frIdx:SetScript(n, f) self.sc = self.sc or {}; self.sc[n] = f end
local cdIdx = setmetatable({}, { __index = frIdx })
function cdIdx:SetCooldown(s, d) self.s, self.d = s, d end
function cdIdx:SetHideCountdownNumbers(h) self.nativeHidden = h end
local types = { Frame = { __index = frIdx }, Button = { __index = setmetatable({}, { __index = frIdx }) },
  CheckButton = { __index = setmetatable({}, { __index = frIdx }) }, Cooldown = { __index = cdIdx } }
local made = {}
function CreateFrame(t) local f = setmetatable({}, types[t] or types.Frame); made[#made + 1] = f; return f end
function hooksecurefunc(tbl, name, fn)
  if type(tbl) == "string" then
    local gname, gfn = tbl, name
    local o = _G[gname]; _G[gname] = function(...) local r = o(...); gfn(...); return r end
    return
  end
  local o = tbl[name]; tbl[name] = function(...) local r = o(...); fn(...); return r end
end
DEFAULT_CHAT_FRAME = { AddMessage = function() end }
_G.TestHooked = function(f) end
local handler = print
function geterrorhandler() return handler end
function seterrorhandler(h) handler = h end
STANDARD_TEXT_FONT = "x"
C_Map = {
  GetBestMapForUnit = function() return 1429 end,
  GetPlayerMapPosition = function() return { GetXY = function() return .25, .5 end } end,
}
function UnitIsTapDenied(u) return u == "denied" end
function GetInventoryItemLink(unit, slot) if slot == 17 then return "item:1" end end
function GetItemInfoInstant() return 1, "Weapon", "x", "INVTYPE_WEAPONOFFHAND" end
C_Item = {}
pfUI_Compat114 = { filled = {}, probe = function(t) return CreateFrame(t) end }
SlashCmdList = SlashCmdList or {}
dofile("pfUI/compat/ui114.lua")

-- map
local x, y = GetPlayerMapPosition("player"); eq(x, .25, "map x"); eq(y, .5, "map y")
-- RunNextFrame
local ran = false; RunNextFrame(function() ran = true end); runTimers(); eq(ran, true, "RunNextFrame")
-- Dirtiable
local o = Mixin and nil or {}
for k, v in pairs(DirtiableMixin) do o[k] = v end
local n = 0; o:SetDirtyMethod(function() n = n + 1 end)
o:MarkDirty(); o:MarkDirty(); eq(n, 0, "dirty method deferred"); runTimers(); eq(n, 1, "dirty method runs once")
-- Smooth
local b = { SetValue = function(self, v) self.v = v end }
SmoothStatusBarMixin.SetSmoothedValue(b, 7); eq(b.v, 7, "smoothed value")
-- Button shim
local btn = CreateFrame("Button"); btn:SetTextColor(1, 0, 0, 1)
eq(btn.fs.col[1], 1, "Button:SetTextColor creates fontstring and colors it")
-- Cooldown numbers
local cd = CreateFrame("Cooldown")
cd.pfCooldownKind = "aura"; cd.pfCooldownConfig = { t = "text" }; cd.pfCooldownKey = "t"
local fmtCalls = {}
cd:SetCountdownFormatter({ FormatNumber = function(_, v) fmtCalls[#fmtCalls + 1] = v; return "T" .. math.floor(v) end })
cd:SetCooldown(100, 30)
eq(cd.nativeHidden, true, "native numbers hidden")
local drv; -- the shared driver frame is the last Frame created with an OnUpdate
-- find driver via cooldown text creation
check(cd.__cdText ~= nil, "text fontstring created")
-- cooldown with numbers off
local cd2 = CreateFrame("Cooldown"); cd2.pfCooldownKind = "aura"; cd2.pfCooldownConfig = { t = "off" }; cd2.pfCooldownKey = "t"
cd2:SetCooldown(100, 30); check(cd2.__cdText == nil, "no text when mode off")
-- GCD
local cd3 = CreateFrame("Cooldown"); cd3.pfCooldownKind = "spell"; cd3.pfCooldownConfig = { t = "text" }; cd3.pfCooldownKey = "t"
cd3:SetCooldown(100, 1.5); check(cd3.__cdText == nil, "no numbers on GCD")
-- foreign cooldown untouched
local cd4 = CreateFrame("Cooldown"); cd4:SetCooldown(100, 30); check(cd4.__cdText == nil and cd4.nativeHidden == nil, "foreign cooldown untouched")
-- tick the shared driver
local driver
for _, f in ipairs(made) do if f.sc and f.sc.OnUpdate then driver = f end end
check(driver ~= nil, "driver exists")
local function tick(dt) for _, f in ipairs(made) do if f.sc and f.sc.OnUpdate then f.sc.OnUpdate(f, dt) end end end
now = 110; tick(0.2)
eq(cd.__cdText.text, "T20", "countdown text after 10s of 30")
now = 131; tick(0.2)
eq(cd.__cdText.text, "", "text cleared when finished")
-- new shims
eq(CreateFrame("Frame"):IsFrameType("Frame"), true, "IsFrameType")
eq(CreateFrame("Button"):GetUnscaledHeight(), 20, "GetUnscaledHeight")
local c5 = CreateFrame("Cooldown"); c5:Clear(); eq(c5.d, 0, "Cooldown:Clear")
check(ButtonStateBehaviorMixin and DropdownSelectionTextMixin, "dropdown mixin stubs")
DEFAULT_CHAT_FRAME:AddMessage("ERROR: Interface\\AddOns\\pfUI\\y.lua:3: bad")
geterrorhandler()("Interface\\AddOns\\pfUI\\x.lua:1: boom")
eq(#pfUI_Compat114.errors >= 1, true, "error recorded")
-- hooksecurefunc sets this to the first argument
local seenThis
function SomeBlizzFunc(f) end
pfUI_Compat114.envExtras.hooksecurefunc("SomeBlizzFunc", function() seenThis = this end)
local fr = CreateFrame("Frame"); fr.GetObjectType = function() return "Frame" end
SomeBlizzFunc(fr); eq(seenThis, fr, "hooksecurefunc callback sees this")
eq(CreateFrame("Frame"):GetFrameType(), nil == nil and CreateFrame("Frame"):GetFrameType(), "GetFrameType exists")
-- tap state and item inventory type
eq(UnitIsTapped("denied"), true, "UnitIsTapped = tap denied"); eq(UnitIsTapped("other"), false, "not tapped")
eq(UnitIsTappedByPlayer("denied"), false, "never tapped by player")
eq(pfUI_Compat114.C_Item.GetItemInventoryType({ equipmentSlotIndex = 17 }), 22, "offhand weapon -> 22")
eq(pfUI_Compat114.C_Item.GetItemInventoryType({ equipmentSlotIndex = 16 }), nil, "empty slot -> nil")
print(passes .. " passed, " .. fails .. " failed"); os.exit(fails == 0 and 0 or 1)
