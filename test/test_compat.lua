-- Offline tests for compat/compat114.lua under plain Lua 5.1 with a mock widget API.
-- Run:  lua5.1 test/test_compat.lua   (from the addon root)

local failures, passes = 0, 0
local function check(cond, msg)
  if cond then passes = passes + 1 else failures = failures + 1; print("FAIL: " .. msg) end
end
local function eq(a, b, msg) check(a == b, msg .. " (got " .. tostring(a) .. ", want " .. tostring(b) .. ")") end

-- ---- mock widget engine -------------------------------------------------------
local function newType()
  local idx = {}
  function idx:SetScript(n, f) self.__scripts[n] = f end
  function idx:GetScript(n) return self.__scripts[n] end
  function idx:RegisterEvent() end
  function idx:HookScript(n, f)
    local old = self.__scripts[n]
    self.__scripts[n] = old and function(...) old(...); return f(...) end or f
  end
  return { __index = idx }
end
local mts = {}
function CreateFrame(t)
  mts[t] = mts[t] or newType()
  return setmetatable({ __scripts = {} }, mts[t])
end
local function fire(f, name, ...) local h = f.__scripts[name]; if h then return h(f, ...) end end

local agMt, anMt = newType(), newType()
UIParent = setmetatable({ __scripts = {} }, { __index = {
  CreateAnimationGroup = function() return setmetatable({ __scripts = {},
    CreateAnimation = function() return setmetatable({ __scripts = {} }, anMt) end }, agMt) end } })

function Mixin(o, ...) for i = 1, select("#", ...) do for k, v in pairs((select(i, ...))) do o[k] = v end end return o end
BackdropTemplateMixin = {}
local backdropCalls = {}
function BackdropTemplateMixin:SetBackdrop(info) backdropCalls[#backdropCalls + 1] = info; self.backdropInfo = info end
function BackdropTemplateMixin:OnBackdropSizeChanged() self.sized = (self.sized or 0) + 1 end
function BackdropTemplateMixin:SetBackdropColor(r) self.bgr = r end

-- minimal client globals
function IsInRaid() return _G.__raid end
function IsInGroup() return _G.__group end
function GetNumGroupMembers() return _G.__n or 1 end
function UnitIsGroupLeader() return _G.__leader end
function UnitClass() return "Mage", "MAGE" end
strsplit = string.gmatch  -- placeholder identity check only
DEFAULT_CHAT_FRAME = { AddMessage = function() end }
SlashCmdList = {}
function GetBuildInfo() return "1.14.4", "99999", "x", 11404 end

dofile("pfUI/compat/compat114.lua")
-- the shim is per frame now: frames made through CreateFrame here get it, like pfUI.env.CreateFrame does
do
  local mock = CreateFrame
  CreateFrame = function(...) local f = mock(...); pfUI_Compat114.ShimFrame(f); return f end
  pfUI_Compat114.ShimFrame(UIParent)
end

-- ==== 1. script globals ==========================================================
local f = CreateFrame("Frame")
local got = {}
f:SetScript("OnEvent", function() got = { this, event, arg1, arg2, arg3 } end)
fire(f, "OnEvent", "UNIT_HEALTH", "player", "x")
check(got[1] == f, "OnEvent: this is the frame")
eq(got[2], "UNIT_HEALTH", "OnEvent: event global")
eq(got[3], "player", "OnEvent: arg1")
eq(got[4], "x", "OnEvent: arg2")
eq(got[5], nil, "OnEvent: unused arg is cleared")

-- modern-style handler still receives its parameters
local sawSelf, sawEvent, sawA1
f:SetScript("OnEvent", function(self, ev, a1) sawSelf, sawEvent, sawA1 = self, ev, a1 end)
fire(f, "OnEvent", "PLAYER_LOGIN", "z")
check(sawSelf == f and sawEvent == "PLAYER_LOGIN" and sawA1 == "z", "modern (self, event, ...) handler untouched")

-- OnUpdate gets arg1 = elapsed
local el
f:SetScript("OnUpdate", function() el = arg1 end)
fire(f, "OnUpdate", 0.016)
eq(el, 0.016, "OnUpdate: arg1 is elapsed")

-- OnClick gets arg1 = button, arg2 extra
local btn
f:SetScript("OnClick", function() btn = arg1 end)
fire(f, "OnClick", "RightButton", false)
eq(btn, "RightButton", "OnClick: arg1 is the button")

-- globals are restored after a handler (nesting, like the 1.12 engine)
local outerThis, outerEvent, outerA1
local g = CreateFrame("Button")
g:SetScript("OnShow", function() local inner = this end)
f:SetScript("OnEvent", function()
  fire(g, "OnShow")                       -- nested handler on another frame
  outerThis, outerEvent, outerA1 = this, event, arg1
end)
fire(f, "OnEvent", "E1", "first")
check(outerThis == f, "nesting: this restored after nested handler")
eq(outerEvent, "E1", "nesting: event restored")
eq(outerA1, "first", "nesting: arg1 restored")
check(this == nil, "no leak: this is nil after the outermost handler returns")
check(arg1 == nil and event == nil, "no leak: arg1/event nil after return")

-- manual call with no self leaves caller-set globals alone (GetScript("OnEvent")())
local manual
f:SetScript("OnEvent", function() manual = { this, event, arg1 } end)
this, event, arg1 = "T", "EV", "A"
f:GetScript("OnEvent")()
check(manual[1] == "T" and manual[2] == "EV" and manual[3] == "A", "manual call without self keeps globals")
this, event, arg1 = nil, nil, nil

-- manual call WITH self (GetScript("OnEvent")(b))
f:GetScript("OnEvent")(g)
check(manual[1] == g, "manual call with self sets this")

-- idempotent: re-setting a retrieved wrapper must not double wrap
local n = 0
f:SetScript("OnShow", function() n = n + 1 end)
f:SetScript("OnShow", f:GetScript("OnShow"))
fire(f, "OnShow")
eq(n, 1, "SetScript(GetScript()) runs the handler once")

-- HookScript is wrapped too, and chains
local order = {}
f:SetScript("OnHide", function() order[#order + 1] = "base" end)
f:HookScript("OnHide", function() order[#order + 1] = "hook:" .. tostring(this == f) end)
fire(f, "OnHide")
eq(table.concat(order, ","), "base,hook:true", "HookScript handler gets this")

-- clearing a script still works
f:SetScript("OnHide", nil)
eq(f.__scripts.OnHide, nil, "SetScript(name, nil) clears")

-- handler errors do not corrupt the next call's globals
f:SetScript("OnEvent", function() if arg1 == "boom" then error("x") end; return arg1 end)
pcall(fire, f, "OnEvent", "E", "boom")
this, event, arg1 = nil, nil, nil
eq(select(2, pcall(fire, f, "OnEvent", "E", "ok")), "ok", "handler works after an erroring one")

-- other widget types and animation groups were patched
local s = CreateFrame("StatusBar"); local r
s:SetScript("OnValueChanged", function() r = arg1 end); fire(s, "OnValueChanged", 42)
eq(r, 42, "StatusBar OnValueChanged arg1")
local ag = UIParent:CreateAnimationGroup(); local fin
ag:SetScript("OnFinished", function() fin = this end); fire(ag, "OnFinished")
check(fin == ag, "AnimationGroup handler gets this")

-- ==== 2. backdrop mixin ==========================================================
local b = CreateFrame("Frame")
check(type(b.SetBackdrop) == "function", "frames gained SetBackdrop")
check(b.__pfBackdrop == nil, "mixin is lazy")
b:SetBackdrop({ bgFile = "x" })
eq(#backdropCalls, 1, "SetBackdrop reached the mixin implementation")
check(b.__pfBackdrop == true, "mixin applied on first call")
fire(b, "OnSizeChanged", 10, 10)
eq(b.sized, 1, "OnSizeChanged hooked to OnBackdropSizeChanged")
b:SetBackdrop({ bgFile = "y" })
eq(#backdropCalls, 2, "second call reuses the mixin")
fire(b, "OnSizeChanged", 10, 10)
eq(b.sized, 2, "size hook installed exactly once")
b:SetBackdropColor(0.5)
eq(b.bgr, 0.5, "SetBackdropColor routes to mixin")
local b2 = CreateFrame("Button"); b2:SetBackdrop({}); check(b2.__pfBackdrop, "works on Button too")

-- ==== 3. legacy globals ==========================================================
_G.__raid, _G.__group, _G.__n = true, true, 12
eq(GetNumRaidMembers(), 12, "GetNumRaidMembers in raid")
eq(GetNumPartyMembers(), 0, "GetNumPartyMembers in raid is 0")
_G.__raid, _G.__group, _G.__n = false, true, 4
eq(GetNumRaidMembers(), 0, "GetNumRaidMembers in party")
eq(GetNumPartyMembers(), 3, "GetNumPartyMembers excludes the player")
_G.__group, _G.__n = false, 1
eq(GetNumPartyMembers(), 0, "GetNumPartyMembers solo")
_G.__raid, _G.__leader = true, true
eq(IsRaidLeader(), true, "IsRaidLeader")
eq(UnitClassBase("player"), "MAGE", "UnitClassBase")
eq(math.mod(7, 4), 3, "math.mod")
eq(getn({ 1, 2, 3 }), 3, "getn")

-- ==== 4. aura slot emulation (client without GetAuraSlots) =========================
local auras = { HELPFUL = { { "Fortitude", "i1", 1, nil, 600, 100, "player", false, nil, 1243 } },
                HARMFUL = { { "Curse", "i2", 2, "Curse", 12, 50, "target", false, nil, 702 },
                            { "Poison", "i3", 1, "Poison", 8, 60, "target", false, nil, 3034 } } }
function UnitAura(unit, i, filter)
  local kind = string.find(filter, "HARMFUL") and "HARMFUL" or "HELPFUL"
  local a = auras[kind][i]; if a then return unpack(a) end
end
function UnitGUID() return "G" end
-- re-run compat on a fresh namespace
C_UnitAuras = nil; pfUI_Compat114 = nil
dofile("pfUI/compat/compat114.lua")
local buf = { 9, 9, 9, 9 }
local _, cnt = C_UnitAuras.GetAuraSlots("target", "HARMFUL", nil, nil, buf)
eq(cnt, 2, "emulated GetAuraSlots counts harmful auras")
eq(buf[3], nil, "emulated GetAuraSlots clears stale buffer entries")
local name, _, count, dtype, dur, exp = C_UnitAuras.UnitAuraBySlot("target", buf[2])
eq(name, "Poison", "UnitAuraBySlot reads the slot's aura")
eq(dtype, "Poison", "UnitAuraBySlot dispel type")
local _, hc = C_UnitAuras.GetAuraSlots("player", "HELPFUL", nil, nil, {})
eq(hc, 1, "helpful auras counted")
local d = C_UnitAuras.GetAuraDataBySpellName("target", "Curse", "HARMFUL")
check(d and d.spellId == 702 and d.applications == 2, "GetAuraDataBySpellName returns AuraData")

-- ==== 5. modern client: native GetAuraSlots adapted to the buffer form ===============
C_UnitAuras = {
  GetAuraSlots = function(unit, filter, max, token) return "tok", 11, 22, 33 end,
  GetAuraDataBySlot = function(unit, slot)
    return { name = "A" .. slot, icon = "ic", applications = 3, dispelName = "Magic",
             duration = 10, expirationTime = 99, spellId = slot }
  end,
}
pfUI_Compat114 = nil
dofile("pfUI/compat/compat114.lua")
local mb = { 1, 2, 3, 4, 5 }
local tok, mcnt = C_UnitAuras.GetAuraSlots("player", "HELPFUL", nil, nil, mb)
eq(tok, "tok", "buffer form still returns the continuation token")
eq(mcnt, 3, "buffer form returns the count")
check(mb[1] == 11 and mb[3] == 33 and mb[4] == nil, "buffer filled and tail cleared")
local an, ai, ac, ad, adur, aexp, _, _, _, asid = C_UnitAuras.UnitAuraBySlot("player", 22)
check(an == "A22" and ac == 3 and ad == "Magic" and adur == 10 and aexp == 99 and asid == 22, "UnitAuraBySlot positional tuple from AuraData")
local t1 = { C_UnitAuras.GetAuraSlots("player", "HELPFUL", nil, "x") }
eq(#t1, 4, "plain call (no buffer) keeps the native vararg return")

-- ==== 6. base64 round trip =========================================================
for _, str in ipairs({ "", "a", "ab", "abc", "pfUI profile data \0\1\255 end", string.rep("xyz", 50) }) do
  eq(C_EncodingUtil.DecodeBase64(C_EncodingUtil.EncodeBase64(str)), str, "base64 round trip len " .. #str)
end
eq(C_EncodingUtil.EncodeBase64("Man"), "TWFu", "base64 known vector")
eq(C_EncodingUtil.EncodeBase64("Ma"), "TWE=", "base64 known vector (padding)")

-- ==== 7. native members are never replaced ===========================================
local native = function() return "native" end
C_Spell = { GetSpellName = native }
pfUI_Compat114 = nil
dofile("pfUI/compat/compat114.lua")
check(C_Spell.GetSpellName == native, "existing C_Spell member untouched")
check(type(C_Spell.UnitCastingInfo) == "function", "missing C_Spell member filled")

-- a handler that errors must not leave this/event/arg1 corrupted
do
  local outer, inner = CreateFrame("Frame"), CreateFrame("Frame")
  inner:SetScript("OnEvent", function() error("boom") end)
  local seen
  outer:SetScript("OnEvent", function()
    pcall(function() fire(inner, "OnEvent", "INNER", "x") end)
    seen = { this, event, arg1 }
  end)
  fire(outer, "OnEvent", "OUTER", "y")
  eq(seen[1], outer, "this restored after nested handler error")
  eq(seen[2], "OUTER", "event restored after nested handler error")
  eq(seen[3], "y", "arg1 restored after nested handler error")
end

print(string.format("\n%d passed, %d failed", passes, failures))
os.exit(failures == 0 and 0 or 1)
