if pfUI_DPSMate_off then return end local pfScript, CreateFrame = pfUI_Compat114.WrapScript, pfUI_Compat114.CreateFrame or CreateFrame -- pfUI: see module.lua
-- pfUI (1.14): DPSMate's combat log reader for the 1.14 client.
--
-- On 1.12 DPSMate read the combat log as chat text (CHAT_MSG_COMBAT_* / CHAT_MSG_SPELL_*, about 50
-- events, each parsed from English sentences) and guessed casters by replacing UseAction / CastSpell.
-- 1.14 has none of those events: it gives one COMBAT_LOG_EVENT_UNFILTERED with every value already
-- separated (source, target, spell, amount, critical, glancing, absorbed, ...). This file turns each of
-- those into the same DPSMate.DB calls the text parser made (DPSMate_ParserENUS.lua), so every
-- DPSMate window works on the same data. Its "await, then confirm" steps (written to recover the
-- caster, which the 1.12 log often left out) are done together, with the caster the log gives.
local DB = DPSMate.DB
local Parser = DPSMate.Parser
local band = bit.band
local GetTime = GetTime
local AAttack = "AutoAttack"

-- mine, party or raid (pets and totems of the group included)
local GROUP = 0x00000007
local function friendly(flags) return flags and band(flags, GROUP) ~= 0 end

local ENVIRONMENT = {
  DROWNING = "Drowning", FALLING = "Falling", FATIGUE = "Fatigue", FIRE = "Fire", LAVA = "Lava", SLIME = "Slime",
}
local SCHOOL = { [1] = "physical", [2] = "holy", [4] = "fire", [8] = "nature", [16] = "frost", [32] = "shadow", [64] = "arcane" }

-- one hit, crit, miss, ...: the same calls as the text parser's
local function Damage(src, srcFlags, dst, dstFlags, ability, amount, crit, glancing, crushing, blocked, absorbed, miss, school)
  local hit, critv, missv, parry, dodge, resist, glance, block, crush = 0, 0, 0, 0, 0, 0, 0, 0, 0
  amount = amount or 0
  if miss then
    if miss == "DODGE" then dodge = 1
    elseif miss == "PARRY" then parry = 1
    elseif miss == "BLOCK" or miss == "DEFLECT" then block = 1
    elseif miss == "RESIST" then resist = 1
    elseif miss == "ABSORB" then
      DB:Absorb(ability, dst, src)
      return
    elseif miss == "MISS" then missv = 1
    else return end -- immune, evade, reflect
  elseif glancing then glance = 1
  elseif crushing then crush = 1
  elseif blocked and blocked > 0 then block = 1
  elseif crit then critv = 1
  else hit = 1 end
  if school and SCHOOL[school] then DB:AddSpellSchool(ability, SCHOOL[school]) end

  local fs, fd = friendly(srcFlags), friendly(dstFlags)
  if fs then
    if absorbed and absorbed > 0 then DB:SetUnregisterVariables(absorbed, ability, src) end
    DB:EnemyDamage(true, nil, src, ability, hit, critv, missv, parry, dodge, resist, amount, dst, block, crush)
    if fd then
      -- friendly fire
      DB:BuildFail(1, dst, src, ability, amount)
      DB:DeathHistory(dst, src, ability, amount, hit, critv, 0, 0)
    else
      DB:DamageDone(src, ability, hit, critv, missv, parry, dodge, resist, amount, glance, block)
    end
  elseif fd then
    if absorbed and absorbed > 0 then DB:SetUnregisterVariables(absorbed, ability, src) end
    DB:EnemyDamage(false, nil, dst, ability, hit, critv, missv, parry, dodge, resist, amount, src, block, crush)
    DB:DamageTaken(dst, ability, hit, critv, missv, parry, dodge, resist, amount, src, crush, blocked or 0)
    DB:DeathHistory(dst, src, ability, amount, hit, critv, 0, crush)
  end
end

local function Heal(src, dst, ability, amount, overheal, crit)
  local hit, critv = crit and 0 or 1, crit and 1 or 0
  overheal = overheal or 0
  DB:HealingTaken(0, nil, dst, ability, hit, critv, amount, src)
  DB:HealingTaken(1, nil, dst, ability, hit, critv, amount - overheal, src)
  DB:Healing(0, nil, src, ability, hit, critv, amount - overheal, dst)
  if overheal > 0 then
    DB:Healing(2, nil, src, ability, hit, critv, overheal, dst)
    DB:HealingTaken(2, nil, dst, ability, hit, critv, overheal, src)
  end
  DB:Healing(1, nil, src, ability, hit, critv, amount, dst)
  DB:DeathHistory(dst, src, ability, amount, hit, critv, 1, 0)
end

local function AuraApplied(src, dst, ability, auraType)
  local t = GetTime()
  src = src or "Unknown"
  if auraType == "DEBUFF" then
    DB:AwaitAfflicted(src, ability, dst, t)
    DB:ConfirmAfflicted(dst, ability, t)
    if Parser.CC[ability] then DB:BuildActiveCC(dst, ability) end
  else
    if Parser.BuffExceptions[ability] then return end
    DB:AwaitingBuff(src, ability, dst, t)
    DB:ConfirmBuff(dst, ability, t)
    if DB.ShieldFlags[ability] then
      DB:AwaitingAbsorbConfirmation(src, ability, dst, t)
      DB:ConfirmAbsorbApplication(ability, dst, t)
    end
    if Parser.Dispels[ability] then DB:RegisterHotDispel(dst, ability) end
    if Parser.FailDB[ability] then DB:BuildFail(3, "Environment", dst, ability, 0) end
  end
end

local function AuraRemoved(dst, ability)
  if Parser.BuffExceptions[ability] then return end
  if DB.ShieldFlags[ability] then DB:UnregisterAbsorb(ability, dst) end
  DB:DestroyBuffs(dst, ability)
  DB:UnregisterHotDispel(dst, ability)
  DB:RemoveActiveCC(dst, ability)
end

-- the payload of COMBAT_LOG_EVENT_UNFILTERED (CombatLogGetCurrentEventInfo)
function Parser:CLEU(_, sub, _, _, src, srcFlags, _, _, dst, dstFlags, _, a12, a13, a14, a15, a16, a17, a18, a19, a20, a21, a22, a23)
  if not sub then return end
  -- only fights the group takes part in
  if not friendly(srcFlags) and not friendly(dstFlags) then return end

  if sub == "SWING_DAMAGE" then
    -- amount, overkill, school, resisted, blocked, absorbed, critical, glancing, crushing
    Damage(src, srcFlags, dst, dstFlags, AAttack, a12, a18, a19, a20, a16, a17, nil, a14)
  elseif sub == "SWING_MISSED" then
    Damage(src, srcFlags, dst, dstFlags, AAttack, a14, nil, nil, nil, nil, nil, a12)
  elseif sub == "SPELL_DAMAGE" or sub == "RANGE_DAMAGE" or sub == "DAMAGE_SHIELD" or sub == "DAMAGE_SPLIT" then
    -- spellId, spellName, spellSchool, amount, overkill, school, resisted, blocked, absorbed, critical, glancing, crushing
    local ability = (sub == "RANGE_DAMAGE" and a13 == "Auto Shot") and "AutoShot" or a13
    if sub == "SPELL_DAMAGE" and Parser.Kicks[a13] then DB:AssignPotentialKick(src, a13, dst, GetTime()) end
    Damage(src, srcFlags, dst, dstFlags, ability, a15, a21, a22, a23, a19, a20, nil, a14)
  elseif sub == "SPELL_PERIODIC_DAMAGE" then
    Damage(src, srcFlags, dst, dstFlags, a13 .. "(Periodic)", a15, a21, a22, a23, a19, a20, nil, a14)
  elseif sub == "SPELL_MISSED" or sub == "RANGE_MISSED" or sub == "DAMAGE_SHIELD_MISSED" then
    Damage(src, srcFlags, dst, dstFlags, a13, a17, nil, nil, nil, nil, nil, a15)
  elseif sub == "SPELL_PERIODIC_MISSED" then
    Damage(src, srcFlags, dst, dstFlags, a13 .. "(Periodic)", a17, nil, nil, nil, nil, nil, a15)
  elseif sub == "ENVIRONMENTAL_DAMAGE" then
    if friendly(dstFlags) then
      local name = ENVIRONMENT[a12] or a12 or "Environment"
      DB:DamageTaken(dst, name, 1, 0, 0, 0, 0, 0, a13 or 0, "Environment", 0, 0)
      DB:DeathHistory(dst, "Environment", name, a13 or 0, 1, 0, 0, 0)
    end
  elseif sub == "SPELL_HEAL" then
    -- spellId, spellName, spellSchool, amount, overhealing, absorbed, critical
    if friendly(dstFlags) then Heal(src or "Unknown", dst, a13, a15 or 0, a16, a18) end
  elseif sub == "SPELL_PERIODIC_HEAL" then
    if friendly(dstFlags) then Heal(src or "Unknown", dst, a13 .. "(Periodic)", a15 or 0, a16, a18) end
  elseif sub == "SPELL_AURA_APPLIED" or sub == "SPELL_AURA_REFRESH" then
    AuraApplied(src, dst, a13, a15)
  elseif sub == "SPELL_AURA_REMOVED" then
    AuraRemoved(dst, a13)
  elseif sub == "SPELL_DISPEL" or sub == "SPELL_STOLEN" then
    -- spellId, spellName, spellSchool, extraSpellId, extraSpellName, extraSchool, auraType
    DB:Dispels(src or "Unknown", a13, dst, a16)
  elseif sub == "SPELL_INTERRUPT" then
    DB:Kick(src or "Unknown", dst, a13, a16)
  elseif sub == "SPELL_CAST_SUCCESS" then
    if Parser.Kicks[a13] then DB:RegisterPotentialKick(src, a13, GetTime()) end
  elseif sub == "UNIT_DIED" or sub == "UNIT_DESTROYED" then
    DB:UnregisterDeath(dst)
  end
end

Parser.COMBAT_LOG_EVENT_UNFILTERED = function()
  Parser:CLEU(CombatLogGetCurrentEventInfo())
end

-- what DPSMate's replaced Logout did, when the game logs out (see DPSMate.Options:OnLogout)
Parser.PLAYER_LOGOUT = function()
  if DPSMate.Options and DPSMate.Options.OnLogout then DPSMate.Options:OnLogout() end
end
