-- Rinse (Otari) on the 1.14 client: its own files, each run in pfUI_Rinse_env (see setfenv at their
-- top), which puts these before the global table:
--
--  * ClassicAPI's C_UnitAuras.UnitAura and C_Spell (range as true / false) from 1.14's UnitAura and
--    IsSpellInRange; 1.12's UnitBuff / GetPlayerBuff / GetPlayerBuffTexture, whose icons were paths
--    (1.14 gives file numbers: the icons Rinse looks for are given as their paths again).
--  * Casting: an addon cannot cast on 1.14. Rinse_Cleanse still checks, plays its sounds and prints
--    what it cleanses; the cast itself is the secure button over the row (pfui.lua). C_Spell.CastAtUnit
--    and SpellStopCasting do nothing here.
--  * Its version (it is not an addon of its own here), the addon channel, Lua 5.1's table library.
local function addonOn(name)
  if IsAddOnLoaded(name) then return true end
  local state = GetAddOnEnableState and GetAddOnEnableState(UnitName("player"), name)
  return type(state) == "number" and state > 0
end
pfUI_Rinse_off = not pfUI_Compat114 or addonOn("Rinse") or nil
if pfUI_Rinse_off then return end

local compat = pfUI_Compat114
local shim = {}
pfUI_Rinse_shim = shim
pfUI_Rinse_env = setmetatable({}, {
  __index = function(_, k)
    local v = shim[k]
    if v ~= nil then return v end
    return _G[k]
  end,
  -- (Rinse.lua starts with _G = _G: the same table, not written)
  __newindex = function(_, k, v) if k ~= "_G" then _G[k] = v end end,
})
shim.pfScript = compat.WrapScript
shim.CreateFrame = compat.CreateFrame

-- [[ auras ]]
-- the icons Rinse compares with a path: [file number] = path
local paths
local function Path(icon)
  if not paths then
    paths = {}
    for id, path in pairs({
      [2893] = "Interface\\Icons\\Spell_Nature_NullifyPoison_02", -- Abolish Poison
      [552] = "Interface\\Icons\\Spell_Nature_NullifyDisease", -- Abolish Disease
      [15473] = "Interface\\Icons\\Spell_Shadow_Shadowform", -- Shadowform
    }) do
      local file = GetSpellTexture(id)
      if file then paths[file] = path end
    end
  end
  return icon and paths[icon] or icon
end
shim.C_UnitAuras = {
  UnitAura = function(unit, i, filter)
    local name, icon, count, debuffType = UnitAura(unit, i, filter)
    return name, icon, count, debuffType
  end,
}
-- 1.12: UnitBuff(unit, i) gave texture, applications
shim.UnitBuff = function(unit, i)
  local _, icon, count = UnitAura(unit, i, "HELPFUL")
  return Path(icon), count
end
-- 1.12: GetPlayerBuff(slot from 0, filter) gave the buff's index or -1, GetPlayerBuffTexture its icon
shim.GetPlayerBuff = function(i, filter)
  if UnitAura("player", i + 1, filter or "HELPFUL") then return i end
  return -1
end
shim.GetPlayerBuffTexture = function(index)
  local _, icon = UnitAura("player", index + 1, "HELPFUL")
  return Path(icon)
end

-- [[ spells ]]
shim.C_Spell = setmetatable({
  IsSpellInRange = function(spell, unit)
    if type(spell) == "number" then spell = GetSpellInfo(spell) end
    local r = IsSpellInRange(spell, unit)
    if r == nil then return nil end
    return r == 1
  end,
  CastingInfo = function() return UnitCastingInfo("player") end,
  ChannelInfo = function() return UnitChannelInfo("player") end,
  CastAtUnit = function() return false end,
}, { __index = C_Spell })
shim.SpellStopCasting = function() end
-- 1.14 cannot tell line of sight (pfUI's UnitInLineOfSight answers nil): Rinse's own answer without
-- one, whether the unit is visible
shim.UnitInLineOfSight = function(unit) return UnitIsVisible(unit) end
-- UnitXP_SP3 (a 1.12 client mod) took UnitXP("nop") etc.; 1.14's UnitXP is the experience of a unit
shim.UnitXP = function(what, ...)
  if what == "nop" or what == "distanceBetween" or what == "inSight" then error("UnitXP_SP3 is a 1.12 client mod", 2) end
  return UnitXP(what, ...)
end

-- [[ the rest ]]
local META = { Version = "2.11.3", Title = "Rinse", Author = "Otari" }
shim.GetAddOnMetadata = function(addon, field)
  if addon == "Rinse" then return META[field] end
  return GetAddOnMetadata(addon, field)
end
if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix("Rinse") end
shim.SendAddonMessage = function(prefix, text, channel, target)
  if C_ChatInfo and C_ChatInfo.SendAddonMessage then return C_ChatInfo.SendAddonMessage(prefix, text, channel, target) end
  return SendAddonMessage(prefix, text, channel, target)
end
-- [[ the 1.12 calls in Rinse's XML scripts (they run in this environment too) ]]
shim.PlaySound = compat.PlaySound or PlaySound -- (a sound's name, as 1.12 took it)
shim.ScrollFrame_OnLoad = function(frame) return ScrollFrame_OnLoad(frame or this) end
shim.OptionsFrame_OnLoad = function(frame) return OptionsFrame_OnLoad(frame or this) end
shim.FauxScrollFrame_OnVerticalScroll = function(...) return pfUI.api.FauxScroll112(...) end

-- (Lua 5.1 has no table.setn: sizes come from the contents)
shim.table = setmetatable({ setn = function() end }, { __index = table })
