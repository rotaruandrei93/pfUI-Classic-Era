-- pfUI 1.14 compat, part 5: the Duration API that pfUI's cast bars, roll frames, mirror timers,
-- buff watch, energy tick, swing timer and info boxes are written against (a recent retail
-- API). 1.14.2 has none of it, so it is rebuilt here on plain OnUpdate:
--   C_DurationUtil.CreateDuration()            duration object (start + total)
--   C_DurationUtil.CreateDurationTextBinding() keeps a FontString showing a duration
--   StatusBar:SetTimerDuration(duration, interpolation, direction)
--   UnitCastingDuration(unit) / UnitChannelDuration(unit)
--   Enum.StatusBarInterpolation / StatusBarTimerDirection / DurationTextBindingProperty / PlayerSwingType
-- Everything is feature-detected and only added when missing.

local compat = _G.pfUI_Compat114
if not compat or compat.duration114 then return end
compat.duration114 = true

local _G = _G
local pairs, type, pcall, tostring, tonumber = pairs, type, pcall, tostring, tonumber
local GetTime = GetTime
local function note(label) compat.filled[#compat.filled + 1] = label end

-- ---------------------------------------------------------------------- Enums
if _G.Enum == nil then _G.Enum = {} end  -- never re-assign a Blizzard global: that taints it
local function enum(name, values)
  if Enum[name] == nil then Enum[name] = values; note("Enum." .. name) end
end
enum("StatusBarInterpolation", { Immediate = 0, ExponentialEaseOut = 1 })
enum("StatusBarTimerDirection", { ElapsedTime = 0, RemainingTime = 1 })
enum("DurationTextBindingProperty", { ElapsedDuration = 0, RemainingDuration = 1, TotalDuration = 2 })
enum("PlayerSwingType", { MainHand = 1, OffHand = 2, Ranged = 3 })

local Elapsed, Remaining = Enum.StatusBarTimerDirection.ElapsedTime, Enum.StatusBarTimerDirection.RemainingTime
local P = Enum.DurationTextBindingProperty

-- ------------------------------------------------------ update driver / active sets
local activeBars, activeBinds = {}, {}
local driver = CreateFrame("Frame")
driver:Hide()
local acc = 0

local function activate(set, obj)
  set[obj] = true
  driver:Show()
end

-- ------------------------------------------------------------------ Duration
local Duration = {}
Duration.__index = Duration

local function clamp(v, lo, hi) if v < lo then return lo elseif v > hi then return hi end return v end

local function notify(d)
  for obj in pairs(d.listeners) do
    if obj.__isBinding then activate(activeBinds, obj) else activate(activeBars, obj) end
  end
end

function Duration:SetTimeFromStart(start, total)
  self.start, self.total = tonumber(start) or 0, tonumber(total) or 0
  notify(self)
end
function Duration:SetTimeFromEnd(finish, total)
  total = tonumber(total) or 0
  self.start, self.total = (tonumber(finish) or 0) - total, total
  notify(self)
end
function Duration:Reset() self.start, self.total = 0, 0; notify(self) end
function Duration:GetStartTime() return self.start end
function Duration:GetEndTime() return self.start + self.total end
function Duration:GetTotalDuration() return self.total end
function Duration:GetElapsedDuration() return clamp(GetTime() - self.start, 0, self.total) end
function Duration:GetRemainingDuration() return clamp(self.start + self.total - GetTime(), 0, self.total) end
function Duration:IsZero() return self.total <= 0 end
function Duration:SetTimeSpan(start, finish)
  start, finish = tonumber(start) or 0, tonumber(finish) or 0
  self.start, self.total = start, math.max(0, finish - start)
  notify(self)
end
function Duration:HasExpired() return self.total <= 0 or GetTime() >= self.start + self.total end
-- running: has a length and has not ended yet (the five second rule bar asks this)
function Duration:IsActive() return self.total > 0 and GetTime() < self.start + self.total end
function Duration:GetElapsedPercent()
  if self.total <= 0 then return 0 end
  return clamp((GetTime() - self.start) / self.total, 0, 1)
end
function Duration:GetRemainingPercent() return 1 - self:GetElapsedPercent() end
function Duration:Assign(other)
  if type(other) == "table" then
    self.start, self.total = tonumber(other.start) or 0, tonumber(other.total) or 0
  else
    self.start, self.total = 0, 0
  end
  notify(self)
end

if _G.C_DurationUtil == nil then _G.C_DurationUtil = {} end  -- never re-assign a Blizzard global: that taints it
local function newDuration()
  return setmetatable({ start = 0, total = 0, listeners = setmetatable({}, { __mode = "k" }) }, Duration)
end
if not C_DurationUtil.CreateDuration then
  C_DurationUtil.CreateDuration = newDuration
  note("C_DurationUtil.CreateDuration")
end

-- ------------------------------------------------------------ StatusBar timers
local function updateBar(bar)
  local t = bar.__pfTimer
  if not t then return true end
  local d = t.d
  local total = d:GetTotalDuration()
  bar:SetMinMaxValues(0, total > 0 and total or 1)
  bar:SetValue(t.dir == Remaining and d:GetRemainingDuration() or d:GetElapsedDuration())
  return d:GetRemainingDuration() <= 0
end

do
  local ok, sb = pcall(compat.probe, "StatusBar")
  local idx = ok and sb and getmetatable(sb) and getmetatable(sb).__index
  if type(idx) == "table" and not idx.SetTimerDuration then
    idx.SetTimerDuration = function(self, d, _, direction)
      if not d then return end
      self.__pfTimer = { d = d, dir = direction or Elapsed }
      d.listeners[self] = true
      activate(activeBars, self)
      updateBar(self)
    end
    note("StatusBar.SetTimerDuration")
  end
end

-- --------------------------------------------------------------- text bindings
local function value(d, property)
  if property == P.ElapsedDuration then return d:GetElapsedDuration()
  elseif property == P.TotalDuration then return d:GetTotalDuration() end
  return d:GetRemainingDuration()
end

local function fmt(f, v)
  if f and f.FormatNumber then return f:FormatNumber(v) end
  return string.format("%.1f", v)
end

local Binding = {}
Binding.__index = Binding
Binding.__isBinding = true

function Binding:SetFontString(fs) self.fs = fs; activate(activeBinds, self) end
function Binding:SetDuration(d)
  self.d = d
  if d then d.listeners[self] = true end
  activate(activeBinds, self)
end
function Binding:SetFormatter(f) self.formatter = f; self.textFormat = nil end
function Binding:SetTextFormat(text, binds) self.textFormat, self.binds = text, binds or {}; activate(activeBinds, self) end
function Binding:SetExpiredText(t) self.expiredText = t end
function Binding:SetZeroDurationText(t) self.zeroText = t end
function Binding:Enable() self.enabled = true; activate(activeBinds, self) end
function Binding:Disable() self.enabled = false; activeBinds[self] = nil end
function Binding:IsEnabled() return self.enabled end

local function render(b)
  local d, fs = b.d, b.fs
  if not d or not fs then return true end
  local total = d:GetTotalDuration()
  if total <= 0 then
    if b.zeroText then fs:SetText(b.zeroText) end
    return true
  end
  local remaining = d:GetRemainingDuration()
  local text
  if b.textFormat then
    local i = 0
    text = (b.textFormat:gsub("{}", function()
      i = i + 1
      local bd = b.binds[i]
      if not bd then return "" end
      return fmt(bd.formatter, value(d, bd.property))
    end))
  else
    text = fmt(b.formatter, remaining)
  end
  if remaining <= 0 and b.expiredText ~= nil then text = b.expiredText end
  fs:SetText(text)
  return remaining <= 0
end

if not C_DurationUtil.CreateDurationTextBinding then
  C_DurationUtil.CreateDurationTextBinding = function()
    return setmetatable({ enabled = true }, Binding)
  end
  note("C_DurationUtil.CreateDurationTextBinding")
end

-- --------------------------------------------------------------------- driver
driver:SetScript("OnUpdate", function(_, elapsed)
  for bar in pairs(activeBars) do
    local ok, finished = pcall(updateBar, bar)
    if not ok or finished then activeBars[bar] = nil end
  end
  acc = acc + (elapsed or 0)
  if acc >= 0.05 then
    acc = 0
    for b in pairs(activeBinds) do
      if b.enabled then
        local ok, finished = pcall(render, b)
        if not ok or finished then activeBinds[b] = nil end
      end
    end
  end
  if next(activeBars) == nil and next(activeBinds) == nil then driver:Hide() end
end)

-- ----------------------------------------------------- UnitCastingDuration & co
local function fromInfo(infoFunc)
  return function(unit)
    if not infoFunc then return nil end
    local name, _, _, startMs, endMs = infoFunc(unit)
    if not name or not startMs or not endMs then return nil end
    local d = newDuration()
    d:SetTimeFromEnd(endMs / 1000, (endMs - startMs) / 1000)
    return d
  end
end
if not _G.UnitCastingDuration then
  _G.UnitCastingDuration = fromInfo(_G.UnitCastingInfo)
  note("UnitCastingDuration")
end
if not _G.UnitChannelDuration then
  _G.UnitChannelDuration = fromInfo(_G.UnitChannelInfo)
  note("UnitChannelDuration")
end

-- exposed for tests
compat.durationDriver = driver
compat.NewDuration = newDuration
