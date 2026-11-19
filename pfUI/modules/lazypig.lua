-- Automation: the everyday chores _LazyPig took care of (gossip, quests with Alt, group invites,
-- summons, battlegrounds, loot rolls, chat filters, ...).
--
-- From _LazyPig (Ogrisch, jrc13245), rebuilt for the 1.14 client:
--  * _LazyPig replaced Blizzard functions (SelectGossipOption, UseContainerItem, ChatFrame_OnEvent,
--    StaticPopup_OnShow, the quest selectors). Here everything runs from events, hooksecurefunc and
--    chat filters (ChatFrame_AddMessageEventFilter), so Blizzard's code is never touched.
--  * Left out, because the 1.14 client only lets Blizzard's own buttons do them: changing stance,
--    joining or queueing a battleground by itself, trading, following and the Ctrl+Alt key combos
--    that clicked buttons. Buffs (Salvation, mana buffs) are removed out of combat only, the client
--    does not allow it in combat.
--  * Left out because pfUI already does them: selling grey items and repairing (Vendor), loot window
--    at the cursor (Loot), right-click items into trade and mail, splitting stacks.
--  * The world-chat mute hides the channel's messages instead of leaving the channel.
pfUI:RegisterModule("lazypig", function ()
  if not pfUI_Compat114 then return end
  if IsAddOnLoaded("_LazyPig") then return end

  local lp = CreateFrame("Frame", "pfLazyPig", UIParent)
  pfUI.lazypig = lp

  local function on(key) return C.lazypig[key] == "1" end
  local function say(msg) UIErrorsFrame:AddMessage(msg, 1, 1, 0) end

  -- [[ where am I ]] --
  local function InstanceType()
    local inside, kind = IsInInstance()
    return inside and kind or "none"
  end
  function lp.InBG() return InstanceType() == "pvp" end
  function lp.InRaid() return InstanceType() == "raid" end
  function lp.InDungeon() return InstanceType() == "party" end
  function lp.InQueue()
    for i = 1, (MAX_BATTLEFIELD_QUEUES or 3) do
      local status = GetBattlefieldStatus(i)
      if status == "queued" or status == "confirm" then return true end
    end
  end

  -- [[ friends and guild ]] --
  local function Short(name)
    return name and strlower((string.gsub(name, "%-.*$", ""))) or ""
  end
  function lp.IsFriend(name)
    name = Short(name)
    local count = C_FriendList and C_FriendList.GetNumFriends and C_FriendList.GetNumFriends() or 0
    for i = 1, count do
      local info = C_FriendList.GetFriendInfoByIndex(i)
      if info and Short(info.name) == name then return true end
    end
  end
  function lp.IsGuildMate(name)
    if not IsInGuild() then return end
    name = Short(name)
    for i = 1, GetNumGuildMembers() do
      if Short((GetGuildRosterInfo(i))) == name then return true end
    end
  end

  -- [[ gossip: skip the talk when there is only one thing to do ]] --
  local AUTO = { vendor = true, trainer = true, taxi = true, banker = true, battlemaster = true, gossip = true }
  local function Pack(stride, ...)
    local list = {}
    for i = 1, select("#", ...), stride do
      list[table.getn(list) + 1] = { title = select(i, ...), complete = stride == 6 and select(i + 3, ...) }
    end
    return list
  end

  -- the quest chosen with Alt held is remembered and chosen again (repeatable quests)
  local record = {}
  lp.record = record
  local shown = { active = {}, available = {} }

  local function Remember(list, index)
    if IsAltKeyDown() then
      record.title = list[index] and list[index].title or record.title
    else
      record.title, record.choice = nil, nil
    end
  end
  hooksecurefunc("SelectGossipActiveQuest", function(i) Remember(shown.active, i) end)
  hooksecurefunc("SelectGossipAvailableQuest", function(i) Remember(shown.available, i) end)
  hooksecurefunc("SelectActiveQuest", function(i) Remember(shown.active, i) end)
  hooksecurefunc("SelectAvailableQuest", function(i) Remember(shown.available, i) end)
  hooksecurefunc("GetQuestReward", function(choice)
    if IsAltKeyDown() and record.title then record.choice = choice end
  end)

  -- with Alt held: the remembered quest, else a finished one, else the first new one
  local function PickQuest(selectActive, selectAvailable)
    if not on("questalt") or not IsAltKeyDown() then return end
    for i, q in ipairs(shown.active) do
      if record.title and q.title == record.title then selectActive(i) return true end
    end
    for i, q in ipairs(shown.available) do
      if record.title and q.title == record.title then selectAvailable(i) return true end
    end
    for i, q in ipairs(shown.active) do
      if q.complete then selectActive(i) return true end
    end
    if shown.available[1] then selectAvailable(1) return true end
    if shown.active[1] then selectActive(1) return true end
  end

  function lp.Gossip()
    shown.active = Pack(6, GetGossipActiveQuests())
    shown.available = Pack(7, GetGossipAvailableQuests())
    if PickQuest(SelectGossipActiveQuest, SelectGossipAvailableQuest) then return end
    if not on("gossip") or IsShiftKeyDown() then return end
    if shown.active[1] or shown.available[1] then return end

    local options = {}
    local opts = { GetGossipOptions() }
    for i = 1, table.getn(opts), 2 do
      local text, kind = opts[i], opts[i + 1]
      local bind = GetBindLocation()
      local home = kind == "binder" and (bind == GetSubZoneText() or bind == GetZoneText() or bind == GetMinimapZoneText())
      if not home then
        options[table.getn(options) + 1] = { index = (i + 1) / 2, kind = kind, text = text }
      end
    end
    -- exactly one choice left that never needs a decision
    if table.getn(options) ~= 1 then return end
    local o = options[1]
    if not AUTO[o.kind] then return end
    if o.kind == "trainer" and o.text == "Reset my talents." then return end
    SelectGossipOption(o.index)
  end

  function lp.Greeting()
    shown.active, shown.available = {}, {}
    for i = 1, GetNumActiveQuests() do shown.active[i] = { title = GetActiveTitle(i) } end
    for i = 1, GetNumAvailableQuests() do shown.available[i] = { title = GetAvailableTitle(i) } end
    PickQuest(SelectActiveQuest, SelectAvailableQuest)
  end

  function lp.Quest(event)
    if not on("questalt") or not IsAltKeyDown() then return end
    if event == "QUEST_DETAIL" then
      AcceptQuest()
    elseif event == "QUEST_PROGRESS" then
      if IsQuestCompletable() then CompleteQuest() end
    elseif event == "QUEST_COMPLETE" then
      local choices = GetNumQuestChoices()
      if choices <= 1 then
        GetQuestReward(choices)
      elseif record.choice and record.choice > 0 and record.choice <= choices then
        GetQuestReward(record.choice)
      end
    end
  end

  -- [[ group invites, summons, resurrection, duels ]] --
  function lp.Invite(name)
    if on("dinv") and (lp.InBG() or lp.InQueue()) then return end
    local guild, friend = lp.IsGuildMate(name), lp.IsFriend(name)
    if (on("ginv") and guild) or (on("finv") and friend) or (on("sinv") and not guild and not friend) then
      AcceptGroup()
      lp.acceptedInvite = true
      say(T["Group Auto Accept"])
    end
  end

  function lp.Summon()
    if not on("summon") then return end
    if UnitAffectingCombat("player") or not PlayerCanTeleport() then return end
    if (C_SummonInfo.GetSummonConfirmTimeLeft() or 0) <= 0 then return end
    C_SummonInfo.ConfirmSummon()
    StaticPopup_Hide("CONFIRM_SUMMON")
    say(T["Summon Accepted"])
  end

  local function UnitByName(name)
    local short = Short(name)
    local prefix, count = "party", GetNumGroupMembers and GetNumGroupMembers() or 0
    if IsInRaid and IsInRaid() then prefix = "raid" end
    for i = 1, count do
      local unit = prefix .. i
      if UnitExists(unit) and Short(UnitName(unit)) == short then return unit end
    end
  end

  function lp.Resurrect(name)
    if not on("rez") then return end
    if not (lp.InRaid() or lp.InDungeon() or lp.InBG()) then return end
    if (GetCorpseRecoveryDelay() or 0) > 0 then return end
    local unit = UnitByName(name)
    if not unit or UnitAffectingCombat(unit) then return end
    AcceptResurrect()
    StaticPopup_Hide("RESURRECT")
    StaticPopup_Hide("RESURRECT_NO_SICKNESS")
    StaticPopup_Hide("RESURRECT_NO_TIMER")
    say(name .. " - " .. T["Resurrection"])
  end

  function lp.Duel(name)
    if not on("duel") or IsShiftKeyDown() then return end
    CancelDuel()
    StaticPopup_Hide("DUEL_REQUESTED")
    say((name or "") .. " - " .. T["Duel Cancelled"])
  end

  -- [[ battlegrounds ]] --
  function lp.Dead()
    -- not with a soulstone or another way to come back on the spot
    local selfres = C_DeathInfo and C_DeathInfo.GetSelfResurrectOptions and C_DeathInfo.GetSelfResurrectOptions()
    if on("bgrelease") and lp.InBG() and not (selfres and selfres[1]) then
      RepopMe()
    end
  end

  function lp.BattlefieldStatus()
    if not on("bgleave") or not lp.InBG() then return end
    local winner = GetBattlefieldWinner()
    if winner then
      say((winner == 0 and FACTION_HORDE or FACTION_ALLIANCE) .. " " .. T["Wins"])
      LeaveBattlefield()
    end
  end

  function lp.QuestShared()
    if on("bgquest") and lp.InBG() then
      StaticPopup_Hide("QUEST_ACCEPT")
      say(T["Quest Blocked"])
    end
  end

  function lp.System(msg)
    if on("bgannounce") and msg and strfind(msg, "Queued") and UnitIsGroupLeader("player") then
      if IsInRaid() then SendChatMessage(msg, "RAID")
      elseif GetNumGroupMembers() > 1 then SendChatMessage(msg, "PARTY") end
    end
  end

  -- [[ loot rolls ]] --
  local LOOT = {
    zg = { 19698, 19699, 19700, 19701, 19702, 19703, 19704, 19705, 19706, 19707, 19708, 19709,
           19710, 19711, 19712, 19713, 19714, 19715 },
    mc = { 11382, 17010, 17011 },
    aq = { 20858, 20859, 20860, 20861, 20862, 20863, 20864, 20865, 20866, 20867, 20868, 20869,
           20870, 20871, 20872, 20873, 20874, 20875, 20876, 20877, 20878, 20879, 20881, 20882 },
    sand = { 50203 },
    shards = { 20381, 61197, 61198 },
    naxx = { 22373, 22374, 22375, 22376 },
  }
  local rule = {}
  for key, ids in pairs(LOOT) do
    for _, id in ipairs(ids) do rule[id] = key end
  end
  lp.rule = rule
  local ROLLNAME = { [0] = PASS, [1] = NEED, [2] = GREED }

  function lp.RollFor(rollID)
    local _, _, _, quality = GetLootRollItemInfo(rollID)
    local link = GetLootRollItemLink(rollID)
    local id = tonumber(link and string.match(link, "item:(%d+)") or "")
    if not id then return end
    local roll
    local key = rule[id]
    if key and tonumber(C.lazypig["roll_" .. key]) and tonumber(C.lazypig["roll_" .. key]) >= 0 then
      roll = tonumber(C.lazypig["roll_" .. key])
    elseif id == 22484 then -- Necrotic Rune
      roll = 1
    elseif on("bgneed") and lp.InBG() then
      roll = 1
    elseif quality == 2 and tonumber(C.lazypig.roll_green) and tonumber(C.lazypig.roll_green) >= 0 then
      roll = tonumber(C.lazypig.roll_green)
    end
    return roll
  end

  function lp.Roll(rollID)
    local roll = lp.RollFor(rollID)
    if not roll then return end
    lp.pending = lp.pending or {}
    lp.pending[rollID] = roll
    RollOnLoot(rollID, roll)
    if on("rollmsg") then
      DEFAULT_CHAT_FRAME:AddMessage("|cff33ffccpf|rUI: " .. strupper(ROLLNAME[roll] or "") .. " " .. (GetLootRollItemLink(rollID) or ""))
    end
  end

  -- a roll on a bind-on-pickup item asks first; the rolls made here are confirmed
  function lp.ConfirmRoll(rollID, roll)
    if lp.pending and lp.pending[rollID] == roll then
      lp.pending[rollID] = nil
      ConfirmLootRoll(rollID, roll)
      StaticPopup_Hide("CONFIRM_LOOT_ROLL", rollID)
    end
  end

  -- [[ buffs: Salvation and mana buffs, out of combat ]] --
  -- known by spell ID (1.14 gives buff icons as file numbers)
  local SALVATION = { [1038] = true, [25895] = true }
  local MANABUFF = {
    [19742] = true, [19850] = true, [19852] = true, [19853] = true, [19854] = true, [25290] = true, -- Wisdom
    [25894] = true, [25918] = true, -- Greater Wisdom
    [1459] = true, [1460] = true, [1461] = true, [10156] = true, [10157] = true, [23028] = true, -- Intellect
    [14752] = true, [14818] = true, [14819] = true, [27841] = true, [27681] = true, -- Spirit
  }
  local RIGHTEOUS_FURY = 25780
  local function HasBuff(id)
    for i = 1, 40 do
      local name, _, _, _, _, _, _, _, _, spell = UnitBuff("player", i)
      if not name then return end
      if spell == id then return true end
    end
  end
  local function IsTank()
    local _, class = UnitClass("player")
    if class == "WARRIOR" then
      return GetShapeshiftForm() == 2 -- Defensive Stance
    elseif class == "DRUID" then
      return GetShapeshiftForm() == 1 -- Bear Form
    elseif class == "PALADIN" then
      return HasBuff(RIGHTEOUS_FURY)
    end
  end
  local function UsesMana()
    local _, class = UnitClass("player")
    return class ~= "WARRIOR" and class ~= "ROGUE"
  end

  function lp.CheckBuffs()
    if InCombatLockdown() or UnitIsDeadOrGhost("player") then return end
    local salv = C.lazypig.salvation == "always" or (C.lazypig.salvation == "tank" and IsTank())
    local mana = on("manabuffs") and not UsesMana()
    if not salv and not mana then return end
    for i = 40, 1, -1 do
      local name, _, _, _, _, _, _, _, _, spell = UnitBuff("player", i)
      if name and ((salv and SALVATION[spell]) or (mana and MANABUFF[spell])) then
        CancelUnitBuff("player", i)
      end
    end
  end

  -- [[ errors: stand up, get off the mount ]] --
  local STAND = {}
  for _, key in ipairs({ "ERR_TAXINOTSTANDING", "ERR_LOOT_NOTSTANDING", "ERR_CANTATTACK_NOTSTANDING", "SPELL_FAILED_NOT_STANDING" }) do
    if _G[key] then STAND[_G[key]] = true end
  end
  local MOUNTED = {}
  for _, key in ipairs({ "SPELL_FAILED_NOT_MOUNTED", "ERR_ATTACK_MOUNTED", "ERR_TAXIPLAYERALREADYMOUNTED", "ERR_NOT_WHILE_MOUNTED" }) do
    if _G[key] then MOUNTED[_G[key]] = true end
  end
  function lp.Error(msg)
    if on("stand") and STAND[msg] then
      DoEmote("STAND")
    elseif on("dismount") and MOUNTED[msg] and IsMounted() and not InCombatLockdown() then
      Dismount()
    end
  end

  -- [[ camera ]] --
  function lp.Camera(changed)
    local cvar = "cameraDistanceMaxZoomFactor"
    if on("camera") then
      SetCVar(cvar, "2.6")
    elseif changed and GetCVarDefault then
      SetCVar(cvar, GetCVarDefault(cvar))
    end
  end

  -- [[ chat filters ]] --
  local spam = {}
  local function Muted()
    if on("worldall") then return true end
    local kind = InstanceType()
    return (on("worlddungeon") and kind == "party") or (on("worldraid") and kind == "raid") or (on("worldbg") and kind == "pvp")
  end
  function lp.ChannelFilter(_, _, msg, author, _, _, _, _, _, _, channel)
    if channel and strlower(channel) == "world" and Muted() then return true end
  end
  -- the same text from the same player within 70 seconds is shown once; every chat window gets the
  -- same answer for one message (they are asked one after another with the same line ID)
  function lp.SpamFilter(_, event, msg, author, ...)
    if not on("spam") or not msg or not author then return end
    if Short(author) == Short(UnitName("player")) then return end
    if strfind(msg, "^#showtooltip") then return true end
    if event == "CHAT_MSG_EMOTE" and (lp.IsFriend(author) or lp.IsGuildMate(author)) then return end
    local line = select(9, ...)
    local key = Short(author) .. "\001" .. msg
    local seen, now = spam[key], GetTime()
    if seen and seen.line ~= line and now - seen.time < 70 then return true end
    if not seen or seen.line ~= line then spam[key] = { time = now, line = line } end
  end
  function lp.LootFilter(_, _, msg)
    if not msg then return end
    if strfind(msg, "receive") or strfind(msg, "won") then return end
    if (on("spamgreen") and strfind(msg, "1eff00")) or (on("spamblue") and strfind(msg, "0070dd")) then
      return true
    end
  end
  -- old entries go away so the list stays small
  local function CleanSpam()
    local now = GetTime()
    for key, seen in pairs(spam) do
      if now - seen.time > 70 then spam[key] = nil end
    end
  end

  ChatFrame_AddMessageEventFilter("CHAT_MSG_CHANNEL", lp.ChannelFilter)
  for _, ev in ipairs({ "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_CHANNEL", "CHAT_MSG_EMOTE" }) do
    ChatFrame_AddMessageEventFilter(ev, lp.SpamFilter)
  end
  ChatFrame_AddMessageEventFilter("CHAT_MSG_LOOT", lp.LootFilter)

  -- [[ events ]] --
  for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL",
    "QUEST_PROGRESS", "QUEST_COMPLETE", "PARTY_INVITE_REQUEST", "GROUP_ROSTER_UPDATE", "CONFIRM_SUMMON",
    "RESURRECT_REQUEST", "DUEL_REQUESTED", "PLAYER_DEAD", "UPDATE_BATTLEFIELD_STATUS", "QUEST_ACCEPT_CONFIRM",
    "CHAT_MSG_SYSTEM", "START_LOOT_ROLL", "CONFIRM_LOOT_ROLL", "UNIT_AURA", "PLAYER_REGEN_ENABLED",
    "UPDATE_SHAPESHIFT_FORM", "UI_ERROR_MESSAGE" }) do
    lp:RegisterEvent(ev)
  end

  lp:SetScript("OnEvent", pfScript("OnEvent", function(self, event, a1, a2)
    if event == "PLAYER_ENTERING_WORLD" then
      lp.Camera()
      lp.CheckBuffs()
      CleanSpam()
    elseif event == "GOSSIP_SHOW" then
      lp.Gossip()
    elseif event == "QUEST_GREETING" then
      lp.Greeting()
    elseif event == "QUEST_DETAIL" or event == "QUEST_PROGRESS" or event == "QUEST_COMPLETE" then
      lp.Quest(event)
    elseif event == "PARTY_INVITE_REQUEST" then
      lp.Invite(a1)
    elseif event == "GROUP_ROSTER_UPDATE" then
      -- the invite window goes away once the group is joined (hiding it before would decline)
      if lp.acceptedInvite and IsInGroup() then
        lp.acceptedInvite = nil
        StaticPopup_Hide("PARTY_INVITE")
      end
    elseif event == "CONFIRM_SUMMON" then
      lp.Summon()
    elseif event == "RESURRECT_REQUEST" then
      lp.Resurrect(a1)
    elseif event == "DUEL_REQUESTED" then
      lp.Duel(a1)
    elseif event == "PLAYER_DEAD" then
      lp.Dead()
    elseif event == "UPDATE_BATTLEFIELD_STATUS" then
      lp.BattlefieldStatus()
    elseif event == "QUEST_ACCEPT_CONFIRM" then
      lp.QuestShared()
    elseif event == "CHAT_MSG_SYSTEM" then
      lp.System(a1)
      CleanSpam()
    elseif event == "START_LOOT_ROLL" then
      lp.Roll(a1)
    elseif event == "CONFIRM_LOOT_ROLL" then
      lp.ConfirmRoll(a1, a2)
    elseif event == "UNIT_AURA" then
      if a1 == "player" then lp.CheckBuffs() end
    elseif event == "PLAYER_REGEN_ENABLED" or event == "UPDATE_SHAPESHIFT_FORM" then
      lp.CheckBuffs()
    elseif event == "UI_ERROR_MESSAGE" then
      -- 1.14 sends the message type first, then the text
      lp.Error(a2 or a1)
    end
  end))
end)
