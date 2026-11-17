local fails, passes = 0, 0
local function check(c, m) if c then passes = passes + 1 else fails = fails + 1; print("FAIL: " .. m) end end
local function eq(a, b, m) check(a == b, m .. " (got " .. tostring(a) .. ", want " .. tostring(b) .. ")") end

local now = 1000
function GetTime() return now end
local made = {}
local frIdx = {}
function frIdx:Hide() self.hidden = true end function frIdx:Show() self.hidden = false end
function frIdx:SetScript(n, f) self.sc = self.sc or {}; self.sc[n] = f end
local sbIdx = setmetatable({}, { __index = frIdx })
function sbIdx:SetMinMaxValues(a, b) self.min, self.max = a, b end
function sbIdx:SetValue(v) self.val = v end
local function mk(idx) return setmetatable({}, { __index = idx }) end
local types = { Frame = frIdx, StatusBar = sbIdx }
function CreateFrame(t) local f = mk(types[t] or frIdx); made[#made + 1] = f; return f end
local fs = { SetText = function(self, t) self.text = t end }
fs.__index = fs
local function newFS() return setmetatable({}, fs) end

pfUI_Compat114 = { filled = {}, probe = function(t) return CreateFrame(t) end }
UnitCastingInfo = function(u) if u == "player" then return "Fireball", "", "", 100000, 102500 end end
dofile("pfUI/compat/events114.lua") -- for the number formatter
dofile("pfUI/compat/duration114.lua")
local function tick(dt) for _, f in ipairs(made) do if f.sc and f.sc.OnUpdate then f.sc.OnUpdate(f, dt) end end end

-- Duration
local d = C_DurationUtil.CreateDuration()
d:SetTimeFromStart(1000, 10)
eq(d:GetTotalDuration(), 10, "total"); eq(d:GetRemainingDuration(), 10, "remaining at start")
now = 1004; eq(d:GetElapsedDuration(), 4, "elapsed"); eq(d:GetRemainingDuration(), 6, "remaining")
d:SetTimeFromEnd(1010, 5); eq(d:GetStartTime(), 1005, "SetTimeFromEnd start"); eq(d:GetEndTime(), 1010, "end")
now = 1020; eq(d:GetRemainingDuration(), 0, "remaining clamped"); eq(d:GetElapsedDuration(), 5, "elapsed clamped")
check(not d:IsZero(), "not zero"); d:Reset(); check(d:IsZero(), "reset is zero")

-- StatusBar timer
local bar = CreateFrame("StatusBar")
local dur = C_DurationUtil.CreateDuration()
now = 2000; dur:SetTimeFromStart(2000, 10)
bar:SetTimerDuration(dur, Enum.StatusBarInterpolation.Immediate, Enum.StatusBarTimerDirection.ElapsedTime)
eq(bar.max, 10, "bar max = total"); eq(bar.val, 0, "elapsed bar starts empty")
now = 2003; tick(0.016); eq(bar.val, 3, "elapsed bar value")
local bar2 = CreateFrame("StatusBar")
bar2:SetTimerDuration(dur, Enum.StatusBarInterpolation.Immediate, Enum.StatusBarTimerDirection.RemainingTime)
now = 2004; tick(0.016); eq(bar2.val, 6, "remaining bar value")
-- restarting a finished duration revives the bar
now = 2020; tick(0.016); tick(0.016)
dur:SetTimeFromStart(2020, 4); now = 2021; tick(0.016)
eq(bar.val, 1, "bar follows a restarted duration")

-- text binding, single formatter
local f1 = C_StringUtil.CreateNumericRuleFormatter()
f1:SetBreakpoints({ { threshold = 0, format = "%.1f", step = .1, rounding = Enum.NumericRuleFormatRounding.Down } })
local text = newFS()
local b = C_DurationUtil.CreateDurationTextBinding()
local d2 = C_DurationUtil.CreateDuration()
b:SetFontString(text); b:SetFormatter(f1); b:SetDuration(d2)
now = 3000; d2:SetTimeFromStart(3000, 5); now = 3002; tick(0.2)
eq(text.text, "3.0", "binding shows remaining")
b:SetExpiredText("done"); now = 3006; tick(0.2); eq(text.text, "done", "expired text")
-- zero duration text
local z = C_DurationUtil.CreateDurationTextBinding(); local zt = newFS(); local zd = C_DurationUtil.CreateDuration()
z:SetFontString(zt); z:SetDuration(zd); z:SetZeroDurationText("-"); tick(0.2); eq(zt.text, "-", "zero duration text")
-- text format with {} placeholders: "cur / max"
local cb = C_DurationUtil.CreateDurationTextBinding(); local ct = newFS(); local cd = C_DurationUtil.CreateDuration()
cb:SetFontString(ct); cb:SetDuration(cd)
cb:SetTextFormat("{} / {}", { { property = Enum.DurationTextBindingProperty.ElapsedDuration, formatter = f1 },
                              { property = Enum.DurationTextBindingProperty.TotalDuration, formatter = f1 } })
now = 4000; cd:SetTimeFromStart(4000, 2.5); now = 4001; tick(0.2)
eq(ct.text, "1.0 / 2.5", "cur / max text")
-- Disable stops updates
cb:Disable(); now = 4002; ct.text = "x"; tick(0.2); eq(ct.text, "x", "disabled binding not updated")

-- UnitCastingDuration
now = 101
local ud = UnitCastingDuration("player")
check(ud ~= nil, "UnitCastingDuration returns a duration"); eq(ud:GetTotalDuration(), 2.5, "cast total")
eq(UnitCastingDuration("target"), nil, "no cast -> nil")
eq(Enum.PlayerSwingType.MainHand, 1, "swing enum")

-- a broken listener must not stop the others
local badFS = { SetText = function() error("boom") end }
local bb = C_DurationUtil.CreateDurationTextBinding(); local bd = C_DurationUtil.CreateDuration()
bb:SetFontString(badFS); bb:SetDuration(bd); bd:SetTimeFromStart(now, 5)
local okFS = newFS(); local ob = C_DurationUtil.CreateDurationTextBinding(); ob:SetFontString(okFS); ob:SetFormatter(f1); ob:SetDuration(bd)
check(pcall(tick, 0.2), "tick survives a failing FontString"); eq(okFS.text, "5.0", "other binding still updated")

-- IsActive: running while it has a length and has not ended
local act = C_DurationUtil.CreateDuration()
eq(act:IsActive(), false, "empty duration not active")
act:SetTimeFromStart(now, 5)
eq(act:IsActive(), true, "started duration active")
now = now + 6
eq(act:IsActive(), false, "ended duration not active")

print(passes .. " passed, " .. fails .. " failed"); os.exit(fails == 0 and 0 or 1)
