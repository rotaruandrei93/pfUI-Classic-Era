-- A play session in the mock client, after login: config window, every Blizzard window,
-- a fight under combat lockdown, chat lines. Problems land in the boot report; checks
-- that need a value are listed under "== scenario checks".
local mock = ...
local G, state = mock.G, mock.state
local checks = { pass = 0, fail = {} }
mock.checks = checks
local function check(cond, msg)
  if cond then checks.pass = checks.pass + 1 else table.insert(checks.fail, msg) end
end

local function step(name, fn)
  mock.safecall("scenario: " .. name, fn)
  mock.Tick(3)
end

-- ---------------------------------------------------------------- config window
step("open /pfui", function() G.SlashCmdList.PFUI("") end)
local pages = G.pfUI.gui.GetPages and G.pfUI.gui:GetPages() or {}
local npages = 0
for id in pairs(pages) do
  npages = npages + 1
  step("config page " .. tostring(id), function() G.pfUI.gui:OpenPage(id) end)
end
check(npages > 20, "config: pages registered (" .. npages .. ")")
step("config search", function()
  if G.pfUI.gui.search then G.pfUI.gui.search:SetText("font") end
end)
-- (short searches list many pages: their link rows are buttons)
for _, q in ipairs({ "c", "ch", "e" }) do
  step("config search " .. q, function() if G.pfUI.gui.search then G.pfUI.gui.search:SetText(q) end end)
end
-- a page is found by its name too (Proc Alerts holds a Test button and settings without "proc" in them)
step("config search proc alerts", function() G.pfUI.gui.search:SetText("proc alerts") end)
do
  local hit
  for _, r in ipairs(G.pfUI.gui.results or {}) do if r.page and r.page.id == "combat.procdoc" then hit = r end end
  check(hit, "config: the search finds a page by its name (Proc Alerts)")
  if hit then step("config search: open the page", function() hit.onClick(hit) end) end
end
-- the pages of the modules built for 1.14 are there (Auto Marker and Proc Alerts sat in the
-- Nampower-only block, builds 53 to 61)
for _, id in ipairs({ "combat.automarker", "combat.procdoc", "character.outfitter", "character.charpanel" }) do
  check(pages[id], "config: the page " .. id .. " is in the settings")
end
-- a colour setting: written once, with Okay; the picker's colour set later by someone else while
-- it is hidden writes nothing (reported: the action bars' background colour turned black)
do
  local ok, row = pcall(G.CreateFrame, "Frame", nil, G.UIParent, "pfUIConfigColorRowTemplate")
  local cp = G.ColorPickerFrame
  if ok and row and row.Init and cp and G.OpacitySliderFrame then
    local t = { c = "1,1,1,.5" }
    step("config: a colour row", function() row:Init({ type = "color", table = t, key = "c", label = "Test" }) end)
    step("config: open the picker, pick, Okay", function()
      row:OpenColorPicker()
      cp:Show()
      cp:SetColorRGB(1, 0, 0)
      cp:Hide()
      cp.func()
    end)
    local picked = t.c
    step("config: later, the picker's colour set while hidden", function()
      mock.Tick(2)
      cp:SetColorRGB(0, 0, 0)
      if cp.func then cp.func() end
    end)
    check(picked and picked:find("^1,0,0") and t.c == picked,
      ("config: a colour is written with Okay only, not by a later hidden change (%s, then %s)"):format(tostring(picked), tostring(t.c)))
    row:Hide()
  end
end
step("close /pfui", function() G.pfUI.gui:Hide() end)

-- ---------------------------------------------------------------- Blizzard windows
for _, a in ipairs(mock.addonList) do
  if a.blizzard and a.lod and not a.loaded then
    step("LoadAddOn " .. a.name, function() G.LoadAddOn(a.name) end)
  end
end
local windows = { "CharacterFrame", "SpellBookFrame", "FriendsFrame", "QuestLogFrame", "WorldMapFrame", "GameMenuFrame",
  "LootFrame", "MerchantFrame", "MailFrame", "TradeFrame", "DressUpFrame", "ItemTextFrame", "TaxiFrame", "GossipFrame",
  "QuestFrame", "BankFrame", "TabardFrame", "GuildRegistrarFrame", "PetitionFrame", "PetStableFrame", "ClassTrainerFrame",
  "TalentFrame", "MacroFrame", "InspectFrame", "AuctionFrame", "TradeSkillFrame", "CraftFrame", "ChannelFrame",
  "CommunitiesFrame", "TimeManagerFrame", "BattlefieldFrame", "WorldStateScoreFrame", "RaidFrame", "ReadyCheckFrame",
  "ChatConfigFrame", "InterfaceOptionsFrame", "VideoOptionsFrame", "KeyBindingFrame", "HelpFrame", "StaticPopup1",
  "LFGParentFrame", "PVPFrame", "HonorFrame", "SkillFrame", "ReputationFrame", "PetPaperDollFrame", "AddonList",
  "ContainerFrame1", "StackSplitFrame", "ColorPickerFrame", "OpenMailFrame", "SendMailFrame", "CombatLogQuickButtonFrame_Custom" }
-- each window is checked for layout while it is open (test/client/layout.lua)
local layout = dofile("test/client/layout.lua")(mock)
mock.layout = layout
for _, name in ipairs(windows) do
  local f = G[name]
  if type(f) == "table" and f.Show then
    -- (windows the game's window manager places open its way, as in the game; the others plainly)
    local managed = G.UIPanelWindows and G.UIPanelWindows[name]
    step("show " .. name, function() if managed then G.ShowUIPanel(f) else f:Show() end end)
    mock.safecall("layout " .. name, layout.CheckWindow, f, name)
    step("hide " .. name, function() if managed then G.HideUIPanel(f) else f:Hide() end end)
  end
end
-- the Communities list rows get pfUI's look (rows exist once the list was shown)
do
  local list = G.CommunitiesFrame and G.CommunitiesFrame.CommunitiesList
  local rows = list and list.ListScrollFrame and list.ListScrollFrame.buttons
  local row = rows and rows[1]
  check(row and row.Background and row.Background:GetAlpha() == 0,
    "communities: list rows lose Blizzard's art (" .. tostring(rows and #rows) .. " rows)")
end
-- the talent window is PlayerTalentFrame on 1.14; the Communities drop downs have no global name
check(G.PlayerTalentFrame and rawget(G.PlayerTalentFrame, "backdrop"), "talents: the 1.14 talent window is skinned")
check(G.CommunitiesFrame and G.CommunitiesFrame.StreamDropDownMenu and rawget(G.CommunitiesFrame.StreamDropDownMenu, "backdrop"),
  "communities: unnamed drop downs are skinned")
-- 1.14 mail: twelve attachment slots to send, sixteen to receive, and the 1.14 close buttons
local function bordered(f) return f and f.GetBackdrop and f:GetBackdrop() ~= nil end
check(bordered(G.SendMailAttachment12) and bordered(G.OpenMailAttachmentButton16), "mail: the attachment slots are skinned")
check(G.MailFrameCloseButton and G.MailFrameCloseButton.texture, "mail: the mail window's close button is skinned")
-- the map opens through Blizzard's panel code (M key): no error there, and Blizzard's own panel
-- entry for the map (with its maximizePoint) is left as Blizzard made it
do
  -- (errors of the panel code, UIParent.lua; the mock's thin map data makes the map's own data
  -- providers fail, which is not what this checks)
  local function panelErrors()
    local n = 0
    for _, e in ipairs(mock.blzErrorList) do if e:find("UIParent.lua", 1, true) and e:find("SetPoint", 1, true) then n = n + 1 end end
    return n
  end
  local before = panelErrors()
  step("toggle world map", function() G.ToggleWorldMap() end)
  local entry = G.UIPanelWindows and G.UIPanelWindows.WorldMapFrame
  check(entry and entry.maximizePoint == "CENTER", "map: Blizzard's panel entry for the map kept (maximizePoint " ..
    tostring(entry and entry.maximizePoint) .. ")")
  check(panelErrors() == before, ("map: opening it raises no panel error (%d new)"):format(panelErrors() - before))
  step("toggle world map again", function() G.ToggleWorldMap() end)
end
-- 1.14's game menu has its own AddOns button: no second one from pfUI
check(G.GameMenuButtonAddons and not G.GameMenuButtonPFUIAddOns, "game menu: one AddOns button")
-- master loot: Blizzard's confirmation keeps its own OnAccept; pfUI's has (self, data)
do
  local given
  local old = G.GiveMasterLoot
  G.GiveMasterLoot = function(slot, candidate) given = candidate end
  local dlg = G.StaticPopupDialogs.PFUI_CONFIRM_LOOT_DISTRIBUTION
  if dlg then dlg.OnAccept({}, 3) end
  G.GiveMasterLoot = old
  check(dlg and given == 3, "loot: pfUI's master loot confirmation gives to the chosen candidate (" .. tostring(given) .. ")")
end
-- tabs: the text stays centred when Blizzard selects or deselects a tab (1.14 moves it 3 px down
-- or 2 px up), and the selected one is shown by its border
do
  local tab = G.CharacterFrameTab2
  if tab and G.PanelTemplates_SelectTab then
    step("select a tab", function() G.PanelTemplates_SelectTab(tab) end)
    local fs = tab.Text or G.CharacterFrameTab2Text
    local _, _, _, x, y = fs:GetPoint(1)
    check(x == 0 and y == 0, ("tabs: selected tab text centred (%s, %s)"):format(tostring(x), tostring(y)))
    step("deselect a tab", function() G.PanelTemplates_DeselectTab(tab) end)
    _, _, _, x, y = fs:GetPoint(1)
    check(x == 0 and y == 0, ("tabs: deselected tab text centred (%s, %s)"):format(tostring(x), tostring(y)))
  end
end
-- friends status without Battle.net: Blizzard's Available / Away / Busy menu (Battle.net only) is
-- hidden, as it cannot do anything there
do
  local dd = G.FriendsFrameStatusDropDown
  if dd then
    step("friends: open", function() G.FriendsFrame:Show() end)
    check(not dd:IsVisible(), "friends: the Battle.net status menu is hidden without Battle.net")
    step("friends: close", function() G.FriendsFrame:Hide() end)
  end
end
-- tooltips: 1.14's GetItem gives (name, link), GetSpell (name, spellID); pfUI reads the IDs from those
do
  local tip = G.GameTooltip
  local oldItem, oldSpell = tip.GetItem, tip.GetSpell
  tip.GetItem = function() return "Linen Cloth", "|cffffffff|Hitem:2589::::::::1:::::::|h[Linen Cloth]|h|r" end
  check(G.pfUI.api.GetTooltipItemID(tip) == 2589, "tooltip: item ID from a 1.14 link (" .. tostring(G.pfUI.api.GetTooltipItemID(tip)) .. ")")
  local C = G.pfUI_config
  local oldOpt = C.tooltip.itemid
  C.tooltip.itemid = "1"
  local before = mock.errorCount or 0
  step("tooltip with an item, item ID option on", function() tip:SetOwner(G.UIParent, "ANCHOR_NONE"); tip:Show(); tip:Hide() end)
  check((mock.errorCount or 0) == before, "tooltip: item ID line without errors")
  C.tooltip.itemid = oldOpt
  tip.GetItem, tip.GetSpell = oldItem, oldSpell
end
-- the config's page list: a tree whose collapsed entries do not count for the scroll range
do
  local make = G.pfUI_Compat114.envExtras.CreateTreeDataProvider or G.CreateTreeDataProvider
  local tree = make()
  local cat = tree:Insert({ title = "Category" })
  for i = 1, 5 do cat:Insert({ title = "Page " .. i }) end
  tree:Insert({ title = "Other" })
  cat:SetCollapsed(true)
  check(tree:GetSize() == 2, "config: a collapsed category's pages do not count for the scroll range (" .. tree:GetSize() .. ")")
  cat:SetCollapsed(false)
  check(tree:GetSize() == 7, "config: open category's pages count (" .. tree:GetSize() .. ")")
end
-- Share: opening it exports the config without a Blizzard-only call (CopyToClipboard)
step("open share and export", function()
  if G.pfShare then G.pfShare:Show(); G.pfShareExport:Click(); G.pfShare:Hide() end
end)
do
  local blocked
  for _, t in pairs(mock.taint) do if t.kind == "protected call" and t.name == "CopyToClipboard()" then blocked = t.where end end
  check(G.pfShare and not blocked, "share: export without CopyToClipboard (" .. tostring(blocked) .. ")")
end
-- breath bar: pfUI's bar follows Blizzard's (which Blizzard moves every frame), counting down too
do
  local frame = G.MirrorTimer1
  local blz = frame and rawget(frame, "blizzbar")
  local bar = frame and rawget(frame, "statusbar")
  if blz and bar and blz ~= bar then
    blz:SetMinMaxValues(0, 60)
    blz:SetValue(45)
    local v1 = bar:GetValue()
    blz:SetValue(30)
    local v2 = bar:GetValue()
    check(v1 == 45 and v2 == 30, ("mirror timer: pfUI's bar follows Blizzard's while it counts down (%s, %s)"):format(tostring(v1), tostring(v2)))
    check(tostring(rawget(frame, "text"):GetText()):find("0:30", 1, true), "mirror timer: the text shows the time left (" .. tostring(rawget(frame, "text"):GetText()) .. ")")
    -- the text must be drawn above the bar: a text on a frame below the bar's frame is covered by it
    check(rawget(frame, "text"):GetParent() == bar, "mirror timer: the text sits on the bar, not under it")
  else
    check(false, "mirror timer: pfUI's own bar on 1.14")
  end
end
-- the tabs of the tabbed windows, each page checked for layout while it is open
for _, entry in ipairs({ { "CharacterFrame", "CharacterFrameTab" }, { "FriendsFrame", "FriendsFrameTab" },
  { "SpellBookFrame", "SpellBookFrameTabButton" }, { "PlayerTalentFrame", "PlayerTalentFrameTab" },
  { "LFGParentFrame", "LFGParentFrameTab" }, { "MailFrame", "MailFrameTab" }, { "MerchantFrame", "MerchantFrameTab" },
  { "MacroFrame", "MacroFrameTab" } }) do
  local window, prefix = G[entry[1]], entry[2]
  if type(window) == "table" and window.Show then
    step("show " .. entry[1] .. " for its tabs", function() window:Show() end)
    for i = 1, 6 do
      local tab = G[prefix .. i]
      if tab and tab.Click and tab:IsShown() then
        step("click " .. prefix .. i, function() tab:Click() end)
        mock.safecall("layout " .. prefix .. i, layout.CheckWindow, window, entry[1] .. " (tab " .. i .. ")")
      end
    end
    step("hide " .. entry[1], function() window:Hide() end)
  end
end
-- pfUI's own windows (bags, the add-on list, Share; the config window has its own pages)
for _, name in ipairs({ "pfBag", "pfAddons", "pfShare", "pfConfigGUI" }) do
  local f = G[name]
  if type(f) == "table" and f.Show then
    step("show " .. name, function() f:Show() end)
    mock.safecall("layout " .. name, layout.CheckWindow, f, name)
    step("hide " .. name, function() f:Hide() end)
  end
end

-- ---------------------------------------------------------------- totem bar (shaman)
state.spellbook = { 3599, 8071, 2484, 5394, 8512, 8075 }
step("learn totems", function() mock.FireEvent("SPELLS_CHANGED") end)
local bar1 = G.pfTotemsBar1
check(bar1 and bar1:GetAttribute("type1") == "spell", "totems: fire button casts a spell (" .. tostring(bar1 and bar1:GetAttribute("type1")) .. ")")
check(bar1 and bar1:GetAttribute("spell1") == "Spell3599", "totems: fire button casts Searing Totem (" .. tostring(bar1 and bar1:GetAttribute("spell1")) .. ")")
local set = G.pfTotemsSet
check(set and tostring(set:GetAttribute("macrotext1")):find("/castsequence", 1, true), "totems: drop set is a /castsequence (" .. tostring(set and set:GetAttribute("macrotext1")) .. ")")

-- ---------------------------------------------------------------- a fight
state.target = true
step("target", function() mock.FireEvent("PLAYER_TARGET_CHANGED") end)
state.combat = true
step("enter combat", function() mock.FireEvent("PLAYER_REGEN_DISABLED") end)
for _, ev in ipairs({ { "GROUP_ROSTER_UPDATE" }, { "UNIT_PET", "player" }, { "UPDATE_SHAPESHIFT_FORM" },
  { "UPDATE_SHAPESHIFT_FORMS" }, { "ACTIONBAR_PAGE_CHANGED" }, { "UPDATE_BONUS_ACTIONBAR" }, { "PLAYER_FOCUS_CHANGED" },
  { "UNIT_HEALTH", "target" }, { "UNIT_AURA", "player" }, { "UNIT_SPELLCAST_START", "target" },
  { "NAME_PLATE_UNIT_ADDED", "nameplate1" }, { "RAID_TARGET_UPDATE" }, { "SPELL_UPDATE_COOLDOWN" },
  { "ACTIONBAR_UPDATE_USABLE" }, { "PLAYER_TARGET_CHANGED" }, { "UPDATE_BINDINGS" } }) do
  if mock.events[ev[1]] then step("combat event " .. ev[1], function() mock.FireEvent(ev[1], ev[2]) end) end
end
step("totem dropped in combat", function() mock.FireEvent("PLAYER_TOTEM_UPDATE", 1) end)
step("learn a spell in combat", function() mock.FireEvent("SPELLS_CHANGED") end)
step("config in combat", function() G.SlashCmdList.PFUI("") end)
step("close config in combat", function() G.pfUI.gui:Hide() end)
mock.Tick(20)
state.combat = false
step("leave combat", function() mock.FireEvent("PLAYER_REGEN_ENABLED") end)
mock.Tick(10)

-- ---------------------------------------------------------------- chat lines
local cf = G.ChatFrame1
if cf and cf.AddMessage then
  -- 1.14's chat frame keeps its lines in Lua (ScrollingMessageFrameMixin): read the newest one
  local function line(text)
    mock.safecall("chat line", cf.AddMessage, cf, text, 1, 1, 1)
    local n = cf.GetNumMessages and cf:GetNumMessages() or 0
    return n > 0 and cf.GetMessageInfo and (cf:GetMessageInfo(n)) or ""
  end
  local out = line("|Hchannel:GUILD|h[Guild]|h |Hplayer:Bob:12:GUILD:|h[Bob]|h: hello")
  local guildtag = G.pfUI_config.chat.text.channelnames == "long" and "[" .. G.GUILD .. "]|r " or "[G]|r "
  check(out:find(guildtag, 1, true) and not out:find("|h[Guild]|h", 1, true), "chat: guild tag shortened (" .. out .. ")")
  check(out:find("hello", 1, true), "chat: guild line keeps its text (" .. out .. ")")
  out = line("|Hplayer:Bob:13:SAY:|h[Bob]|h says: hi")
  check(not out:find(" says: ", 1, true), "chat: say line shortened (" .. out .. ")")
  -- class colour from the 1.14 player cache: the chat filters see Bob's GUID before the line prints
  G.GetPlayerInfoByGUID = function(guid) if guid == "Player-1-0000B0B" then return "Mage", "MAGE", "Human", "Human", 2, "Bob" end end
  for _, f in ipairs(G.ChatFrame_GetMessageEventFilters and G.ChatFrame_GetMessageEventFilters("CHAT_MSG_GUILD") or {}) do
    f(cf, "CHAT_MSG_GUILD", "hello", "Bob", "", "", "", "", 0, 0, "", 0, 14, "Player-1-0000B0B")
  end
  local _, mageClass = G.C_PlayerCache.GetPlayerInfoByName("Bob")
  check(mageClass == "MAGE", "player cache: Bob is a mage (" .. tostring(mageClass) .. ")")
  out = line("|Hchannel:GUILD|h[Guild]|h |Hplayer:Bob:14:GUILD:|h[Bob]|h: hello again")
  local magecolor = G.PFUI_CLASS_COLORS and G.PFUI_CLASS_COLORS.MAGE and G.PFUI_CLASS_COLORS.MAGE.colorStr
  check(magecolor and out:find(magecolor, 1, true), "chat: Bob in the mage colour (" .. out .. ")")
  out = line("You have been afk")
  check(out:find("You have been afk", 1, true), "chat: system line unchanged (" .. out .. ")")
end

-- ---------------------------------------------------------------- legacy event names on pfUI frames
do
  local f = G.pfUI_Compat114.CreateFrame("Frame")
  local seen = {}
  f:SetScript("OnEvent", function() table.insert(seen, G.event .. ":" .. tostring(G.arg1)) end)
  f:RegisterEvent("PLAYER_AURAS_CHANGED")
  mock.FireEvent("UNIT_AURA", "target")
  mock.FireEvent("UNIT_AURA", "player")
  check(table.concat(seen, ",") == "PLAYER_AURAS_CHANGED:player", "events: PLAYER_AURAS_CHANGED only for the player (" .. table.concat(seen, ",") .. ")")
end

-- ---------------------------------------------------------------- right click on a unit frame
do
  local frame = G.pfPlayer
  check(frame and frame:GetAttribute("type2") == "togglemenu", "unit frames: right click is the secure togglemenu (" .. tostring(frame and frame:GetAttribute("type2")) .. ")")
  if frame then mock.safecall("right click player frame", frame.Click, frame, "RightButton") end
  check(G.SecureTemplatesDropdown ~= nil, "unit frames: right click opens Blizzard's secure unit menu")
end

-- ---------------------------------------------------------------- 1.14 option windows styled
do
  local okay = G.InterfaceOptionsFrameOkay
  check(okay and (okay.backdrop or okay.backdropInfo) ~= nil, "options: the Interface options buttons have pfUI's backdrop")
  local styled = 0
  local function walk(f, d)
    if d > 6 then return end
    for _, c in ipairs({ f:GetChildren() }) do
      if c:GetObjectType() == "CheckButton" and c.backdrop then styled = styled + 1 end
      walk(c, d + 1)
    end
  end
  if G.InterfaceOptionsFramePanelContainer then walk(G.InterfaceOptionsFramePanelContainer, 0) end
  if G.InterfaceOptionsFrame then walk(G.InterfaceOptionsFrame, 0) end
  check(styled > 5, "options: check boxes in the option panels styled (" .. styled .. ")")
end

-- ---------------------------------------------------------------- Blizzard's unit menus stay untouched
do
  local found = {}
  for which, list in pairs(G.UnitPopupMenus or {}) do
    for _, entry in ipairs(list) do
      if type(entry) == "string" and (entry:find("^PF_") or entry:find("^GM_") or entry == "RESET_INSTANCES_FIX"
        or entry == "IGNORE_PLAYER" or entry == "PFUI_FRIEND_NOTE") then
        table.insert(found, which .. ":" .. entry)
      end
    end
  end
  check(#found == 0, "unit menus: no pfUI entries in Blizzard's UnitPopupMenus (" .. table.concat(found, ",") .. ")")
end

-- ---------------------------------------------------------------- an edit box per chat window
do
  local box = G.ChatFrame2EditBox
  local rel
  if box then rel = select(2, box:GetPoint(1)) end
  check(rel == G.pfChatInputBox, "chat: ChatFrame2's edit box sits in pfUI's input frame")
end

-- the combat log on 1.14 carries no arguments; pfUI's listeners get its fields all the same
-- (as callback arguments, and as arg1..arg12+ in 1.12-style frame handlers)
do
  local old = G.CombatLogGetCurrentEventInfo
  local ev = { 2000, "SPELL_CAST_SUCCESS", false, mock.state.player.guid, "Tester", 0, 0, "Player-2", "Ally", 0, 0,
    29166, "Innervate", 8 }
  G.CombatLogGetCurrentEventInfo = function() return unpack(ev, 1, 14) end
  local gotCallback, gotArg12
  G.pfUI.events:RegisterFrameEventAndCallback("COMBAT_LOG_EVENT_UNFILTERED", function(_, _, sub, _, _, _, _, _, _, _, _, _, id)
    if sub == "SPELL_CAST_SUCCESS" then gotCallback = id end
  end)
  local f = G.pfUI_Compat114.CreateFrame("Frame")
  f:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED")
  f:SetScript("OnEvent", function() gotArg12 = G.arg12 end)
  mock.safecall("combat log fields", mock.FireEvent, "COMBAT_LOG_EVENT_UNFILTERED")
  f:UnregisterAllEvents()
  G.CombatLogGetCurrentEventInfo = old
  check(gotCallback == 29166, "combat log: callbacks get the fields as arguments (" .. tostring(gotCallback) .. ")")
  check(gotArg12 == 29166, "combat log: 1.12 handlers get arg12 (" .. tostring(gotArg12) .. ")")
end

-- ---------------------------------------------------------------- swing timer from the combat log
do
  local api = G.pfUI.swingtimer and G.pfUI.swingtimer.api
  if api then
    local ev = { 1000, "SWING_DAMAGE", false, mock.state.player.guid, "Tester", 0, 0, "Creature-1", "Wolf", 0, 0,
      50, 0, 1, 0, 0, 0, nil, nil, nil, false }
    G.CombatLogGetCurrentEventInfo = function() return unpack(ev, 1, 21) end
    G.UnitAttackSpeed = function() return 2.6, 0 end
    mock.safecall("swing", mock.FireEvent, "COMBAT_LOG_EVENT_UNFILTERED")
    check(api.IsMHActive(), "swing timer: a white hit starts the main hand bar")
    local before = api.GetMHTimer()
    ev = { 1001, "SWING_MISSED", false, "Creature-1", "Wolf", 0, 0, mock.state.player.guid, "Tester", 0, 0, "PARRY", false }
    G.CombatLogGetCurrentEventInfo = function() return unpack(ev, 1, 21) end
    mock.safecall("parry", mock.FireEvent, "COMBAT_LOG_EVENT_UNFILTERED")
    local after = api.GetMHTimer()
    check(after < before - 1, ("swing timer: a parry brings the next swing closer (%.2f -> %.2f)"):format(before, after))
    -- Slam restarts the main hand swing
    state.time = state.time + 1
    local slam = G.GetSpellInfo(1464)
    ev = { 1002, "SPELL_CAST_SUCCEEDED", false, mock.state.player.guid, "Tester", 0, 0, "Creature-1", "Wolf", 0, 0,
      1464, slam, 1 }
    G.CombatLogGetCurrentEventInfo = function() return unpack(ev, 1, 21) end
    mock.safecall("slam", mock.FireEvent, "COMBAT_LOG_EVENT_UNFILTERED")
    check(math.abs(api.GetMHTimer() - 2.6) < .05, ("swing timer: Slam restarts the swing (%.2f left)"):format(api.GetMHTimer()))
  else
    check(false, "swing timer: module loaded")
  end
end

-- Looking For Group: the close button has no name on 1.14; pfUI finds and skins it
do
  local close = G.LFGParentFrame and G.pfUI.api.GetCloseButton(G.LFGParentFrame)
  check(close and rawget(close, "texture"), "lfg: the unnamed close button is found and skinned")
end
-- (after the session: the windows have laid themselves out by then)
-- the alarm clock's small drop downs: the number sits left of the arrow
do
  local dd = G.TimeManagerAlarmHourDropDown
  local text = dd and G.TimeManagerAlarmHourDropDownText
  local p, rel
  if text then p, rel = text:GetPoint(2) end
  check(p == "RIGHT" and rel and rel == ((G.TimeManagerAlarmHourDropDownButton or {}).backdrop or G.TimeManagerAlarmHourDropDownButton),
    "time manager: hour text ends at the arrow (" .. tostring(p) .. ")")
end
-- macro window: the character count below the text box, the label above it
do
  local count, label = G.MacroFrameCharLimitText, G.MacroFrameEnterMacroText
  local p1, r1, p2, r2
  if count then p1, r1 = count:GetPoint(1) end
  if label then p2, r2 = label:GetPoint(1) end
  check(p1 == "TOP" and r1 == G.MacroFrameTextBackground and p2 == "BOTTOMLEFT" and r2 == G.MacroFrameTextBackground,
    "macro: label above and count below the text box")
end
-- macro window: the grid area holds the 18 character slots (3 rows plus Blizzard's 6 px margins)
-- and the mouse wheel glides it (SmoothScroll) like the config window, instead of jumping
do
  local sf, bar = G.MacroButtonScrollFrame, G.MacroButtonScrollFrameScrollBar
  if sf and bar then
    check(math.abs(sf:GetHeight() - (6 + 3 * 36 + 2 * 10 + 6)) < .5,
      "macro: the slot grid fits three rows with their margins (" .. tostring(sf:GetHeight()) .. ")")
    G.MacroFrame:Show()
    bar:SetMinMaxValues(0, 776)
    bar:SetValue(0)
    mock.Tick(1)

    -- the wheel as the engine runs it: Blizzard's step, then pfUI's hook, in one frame
    mock.safecall("macro wheel", mock.RunScript, sf, "OnMouseWheel", -1)
    local at = bar:GetValue()
    mock.Tick(1, .016)
    local early = bar:GetValue()
    mock.Tick(30, .016)
    local landed = bar:GetValue()
    check(at == 0 and early > 0 and early < landed and landed > 40,
      ("macro: the wheel glides the grid (%s, %s, %s)"):format(tostring(at), tostring(early), tostring(landed)))
    -- two quick turns add up instead of the second starting from the middle of the first
    mock.safecall("macro wheel x2", function()
      mock.RunScript(sf, "OnMouseWheel", -1)
      mock.Tick(1, .016)
      mock.RunScript(sf, "OnMouseWheel", -1)
    end)
    mock.Tick(40, .016)
    check(math.abs(bar:GetValue() - 3 * landed) < 1,
      ("macro: two quick turns go two steps further (%s)"):format(tostring(bar:GetValue())))
    bar:SetValue(0)
    G.MacroFrame:Hide()
  end
end
-- auction house: the rarity drop down has a real width (Blizzard leaves it at the template's 40 px)
-- with its "Rarity" label above pfUI's box
do
  local dd, label = G.BrowseDropDown, G.BrowseDropDownName
  if dd and dd.backdrop then
    local p, rel
    if label then p, rel = label:GetPoint(1) end
    check(dd:GetWidth() >= 120 and p == "BOTTOMLEFT" and rel == dd.backdrop,
      ("auction: rarity box %s px wide, label above it (%s)"):format(tostring(dd:GetWidth()), tostring(p)))
  end
end
-- spellbook: the selected tab's overlay covers the icon, not the whole button around it
do
  local tab = G.SpellBookSkillLineTab1
  local checked = tab and tab:GetCheckedTexture()
  if checked then
    local _, rel = checked:GetPoint(1)
    check(rel == tab:GetNormalTexture(), "spellbook: selected tab overlay sits on the icon")
  end
end
-- slim scroll bars: the thumb as wide as set (General > Appearance > Scroll Bar Width)
do
  local bar = G.MacroButtonScrollFrameScrollBar
  if bar and bar.thumb then
    local want = tonumber(G.pfUI_config.appearance.scrollbar.width) or 12
    check(math.abs(bar.thumb:GetWidth() - want) < .5, "scrollbar: the thumb has the set width (" .. tostring(bar.thumb:GetWidth()) .. ")")
  end
end
-- chat: "[Guild] Name: text" becomes pfUI's tag, short ([G]) or in full ([Guild]) as set in
-- Chat > Text > Channel Names
do
  local shorten = G.pfUI.chat and G.pfUI.chat.ShortenChannelTag
  if shorten and type(G.CHAT_GUILD_GET) == "string" then
    local link = "|Hplayer:Yuki:1:GUILD|h[Yuki]|h"
    local line = G.CHAT_GUILD_GET:gsub("%%s", function() return link end) .. "hello"
    local out = shorten(line, "GUILD")
    local want = G.pfUI_config.chat.text.channelnames == "long" and G.GUILD or "G"
    check(out:find("[" .. want .. "]", 1, true) and out:find("hello", 1, true),
      ("chat: guild tag is [%s] (%s)"):format(want, out:gsub("|", "||")))
  end
end
-- macro window: New opens pfUI's icon picker in place of Blizzard's popup, with icons in its grid
do
  local mf, popup, picker = G.MacroFrame, G.MacroPopupFrame, G.pfMacroIconPicker
  if mf and popup and picker then
    step("open the macro icon picker", function()
      mf:Show()
      -- (in the game Blizzard's panel manager places the window; the picker sits beside it)
      if mf:GetNumPoints() == 0 then mf:SetPoint("TOPLEFT", G.UIParent, "TOPLEFT", 16, -116) end
      popup.mode = "new"
      popup:Show()
    end)
    check(picker:IsShown() and not popup:IsShown(), "macro: New shows pfUI's icon picker, not Blizzard's popup")
    local provider = G.CreateAndInitFromMixin(G.IconDataProviderMixin, G.IconDataProviderExtraType.Spellbook)
    local icons = provider:GetNumIcons()
    check(icons > 0, "macro: the icon picker has icons to show (" .. tostring(icons) .. ")")
    mock.safecall("layout pfMacroIconPicker", layout.CheckWindow, picker, "pfMacroIconPicker")
    step("close the macro window", function() mf:Hide() end)
    check(not picker:IsShown(), "macro: closing the macro window closes the picker")
  else
    check(false, "macro: icon picker exists (" .. tostring(picker) .. ")")
  end
end
-- Looking For Group: no Blizzard art left on either tab (pfUI's own textures and the activity
-- pictures, which are content, aside)
do
  local D, f = mock.D, G.LFGParentFrame
  if f then
    local function blizzardArt(o, depth, out)
      local d = D(o); if not d or depth > 10 then return end
      for _, r in ipairs(d.regions or {}) do
        local rd = D(r)
        local tex = rd and rd.type == "Texture" and (rd.texture or rd.atlas)
        if tex and type(tex) == "string" and tex ~= "" and (rd.alpha or 1) > 0 and mock.isShownChain(r)
          and not tex:find("pfUI") and not tex:upper():find("WHITE8X8") then
          out[#out + 1] = (rd.name or ("<" .. tostring(d.name) .. ">")) .. " " .. tex
        end
      end
      for _, c in ipairs(d.children or {}) do
        local cd = D(c)
        if cd and cd.shown ~= false and (cd.alpha or 1) > 0 then blizzardArt(c, depth + 1, out) end
      end
    end
    for tab = 1, 2 do
      step("LFG tab " .. tab, function() f:Show(); local t = G["LFGParentFrameTab" .. tab]; if t then t:Click() end end)
      local out = {}
      blizzardArt(f, 0, out)
      check(#out == 0, "LFG tab " .. tab .. ": no Blizzard art shown (" .. table.concat(out, ", ") .. ")")
    end
    -- an activity picture gets its pfUI frame; an empty slot does not show one
    local icon = G.LFGSearchIcon1
    if icon and G.LFGFrame then
      step("LFG: pick an activity", function() G.LFGParentFrameTab1:Click(); icon:SetTexture(136222) end)
      local framed = false
      for _, c in ipairs(D(G.LFGFrame).children or {}) do
        if D(c).shown and not D(c).name and D(c).points[1] and D(c).points[1][2] == icon then framed = true end
      end
      check(framed, "LFG: the activity picture has a pfUI frame")
      step("LFG: clear the activity", function() icon:SetTexture("") end)
      local still = false
      for _, c in ipairs(D(G.LFGFrame).children or {}) do
        if D(c).shown and not D(c).name and D(c).points[1] and D(c).points[1][2] == icon then still = true end
      end
      check(not still, "LFG: an empty activity slot shows no frame")
    end
    step("hide LFG", function() f:Hide() end)
  end
end
-- added media (fonts, bar textures, gryphons: from the uploads and pfUI-CustomMedia): every
-- entry of the menus points at a file that is in the addon
do
  local function onDisk(path, exts)
    -- a game file (Fonts\..., Interface\TargetingFrame\...) is not in the addon
    if not path:find("^Interface\\AddOns\\pfUI\\") then return true end
    local rel = path:gsub("^Interface\\AddOns\\pfUI\\", "pfUI/"):gsub("\\", "/")
    for _, ext in ipairs(exts) do
      local f = io.open(rel .. ext, "rb")
      if f then f:close(); return true end
    end
    return false
  end
  local D = G.pfUI.gui and G.pfUI.gui.dropdowns or {}
  for _, entry in ipairs({ { "fonts", { "" } }, { "uf_bartexture", { "", ".tga" } } }) do
    local list, missing = D[entry[1]] or {}, {}
    for _, e in ipairs(list) do
      local value = e:match("^(.-):[^\\]*$") or e
      if not onDisk(value, entry[2]) then missing[#missing + 1] = value end
    end
    check(#missing == 0, ("media: every %s entry has its file (%d entries, missing: %s)"):format(entry[1], #list, table.concat(missing, ", ")))
  end
  check(#(D.fonts or {}) >= 95, "media: the added fonts are listed (" .. #(D.fonts or {}) .. ")")
  check(#(D.uf_bartexture or {}) >= 400, "media: the CustomMedia bar textures are listed (" .. #(D.uf_bartexture or {}) .. ")")
  local gry, gmissing = G.pfUI.gryphons and G.pfUI.gryphons.textures or {}, {}
  local n = 0
  for name, path in pairs(gry) do n = n + 1; if not onDisk(path, { ".tga", "" }) then gmissing[#gmissing + 1] = name end end
  check(n >= 32 and #gmissing == 0, ("media: gryphon pictures (%d, missing: %s)"):format(n, table.concat(gmissing, ", ")))
  -- a CustomMedia gryphon on "No Anchor": placed on the screen, movable in unlock mode
  local C = G.pfUI_config
  step("gryphons: Murloc, no anchor", function()
    C.bars.gryphons.texture = "Murloc"; C.bars.gryphons.anchor_left = "__NONONIL__"
    G.pfUI.gryphons.UpdateConfig()
  end)
  local left = G.pfGryphonLeft
  check(left and left:IsShown() and left.texture and tostring(left.texture:GetTexture()):find("murloc", 1, true)
    and G.pfUI.movables.pfGryphonLeft == left, "gryphons: a CustomMedia picture shows with no anchor, and can be moved")
  step("gryphons: back to default", function()
    C.bars.gryphons.texture = "Gryphon"; C.bars.gryphons.anchor_left = "pfActionBarLeft"
    G.pfUI.gryphons.UpdateConfig()
  end)
  -- button and bag slot backgrounds
  check(G.pfUI.slotbackground, "slot backgrounds: module loaded")
  if G.pfUI.slotbackground then
    step("slot backgrounds: lion on buttons", function()
      C.bars.slotbg_texture = "lion"; G.pfUI.slotbackground.UpdateConfig()
    end)
    local b = G.pfActionBarMainButton1
    local bg = b and rawget(b, "pfSlotBackground")
    check(bg and bg:IsShown() and tostring(bg:GetTexture()):find("lion", 1, true), "slot backgrounds: an action button shows the picture")
    step("slot backgrounds: none", function() C.bars.slotbg_texture = "none"; G.pfUI.slotbackground.UpdateConfig() end)
    check(bg and not bg:IsShown(), "slot backgrounds: none takes it away")
  end
  -- a long menu opens at its selected entry
  local compat = G.pfUI_Compat114
  if compat and compat.MenuOffsetForSelection then
    local list = {}
    for i = 1, 100 do list[i] = { kind = "radio", data = i, isSelected = function(v) return v == 60 end } end
    local off = compat.MenuOffsetForSelection(list)
    check(off > 40 and off < 60, "menu: a long list opens around its selected entry (offset " .. tostring(off) .. ")")
  end
end
-- dark pages (pfUI-DQB), on in the every-option session: quest log titles gold, its text white,
-- the book's text white and its title gold
do
  local C = G.pfUI_config
  if C.dqb and C.dqb.dialogs == "1" and G.QuestLogFrame and G.QuestLog_UpdateQuestDetails then
    -- one quest in the log, only for this check (the client's own functions, as the game gives them)
    local quest = {
      GetQuestLogSelection = function() return 1 end,
      GetQuestLogTitle = function() return "A Test Quest", 10, nil, nil, false, false, false, 101 end,
      GetQuestLogQuestText = function() return "What to do.", "Kill five." end,
      GetQuestLogTimeLeft = function() return nil end,
      GetNumQuestLeaderBoards = function() return 1 end,
      GetQuestLogLeaderBoard = function() return "Wolf slain: 0/5", "monster", false end,
      GetQuestLogRequiredMoney = function() return 0 end,
      GetQuestLogRewardMoney = function() return 0 end,
      GetNumQuestLogChoices = function() return 0 end,
      GetNumQuestLogRewards = function() return 0 end,
      GetNumQuestLogRewardSpells = function() return 0 end,
    }
    local saved = {}
    for k, fn in pairs(quest) do saved[k] = rawget(G, k); G[k] = fn end
    step("dark pages: quest log", function()
      G.QuestLogQuestTitle:SetTextColor(0, 0, 0)
      G.QuestLogQuestDescription:SetTextColor(0, 0, 0)
      G.QuestLog_UpdateQuestDetails()
    end)
    for k in pairs(quest) do G[k] = saved[k] end
    local r, g, b = G.QuestLogQuestTitle:GetTextColor()
    local r2 = G.QuestLogQuestDescription:GetTextColor()
    check(r == 1 and math.abs(g - .82) < .01 and b == 0 and r2 == 1,
      ("dark pages: quest log title gold, text white (%s %s %s / %s)"):format(tostring(r), tostring(g), tostring(b), tostring(r2)))
  end
  if C.dqb and C.dqb.books == "1" and G.ItemTextFrame then
    step("dark pages: a book", function()
      G.ItemTextTitleText:SetTextColor(0, 0, 0)
      G.ItemTextFrame:Show()
      mock.FireEvent("ITEM_TEXT_READY")
    end)
    local r, g = G.ItemTextTitleText:GetTextColor()
    check(r == 1 and math.abs(g - .82) < .01, "dark pages: the book's title is gold (" .. tostring(r) .. ", " .. tostring(g) .. ")")
    step("hide book", function() G.ItemTextFrame:Hide() end)
  end
  -- the text recolor keeps finished objectives apart: dark grey turns light grey, black white
  local fs = G.UIParent:CreateFontString()
  fs:SetTextColor(.2, .2, .2); G.pfUI.api.SetPageText(fs)
  local gr = fs:GetTextColor()
  fs:SetTextColor(0, 0, 0); G.pfUI.api.SetPageText(fs)
  local wh = fs:GetTextColor()
  G.pfUI.api.SetPageText(fs)
  check(math.abs(gr - .6) < .01 and wh == 1 and fs:GetTextColor() == 1, "dark pages: done lines light grey, text white, again stays white")
end
-- chat jump-to-bottom button (pfUI-chatscrollbutton): shows while a window is scrolled up, glows
-- for a new line, a click returns to the newest line
do
  local chat, btn = G.ChatFrame1, G.pfChatScrollDownBtn1
  if chat and btn then
    step("chat: at the bottom", function() chat:ScrollToBottom() end)
    local hiddenAtBottom = not btn:IsShown()
    step("chat: scroll up", function() chat:ScrollUp() end)
    local shownUp = btn:IsShown()
    step("chat: a line comes in", function() chat:AddMessage("hello") end)
    local unread = rawget(btn, "unread")
    step("chat: click the button", function() btn:Click() end)
    check(hiddenAtBottom and shownUp and unread and chat:AtBottom() and not btn:IsShown(),
      ("chat scroll button: hidden at bottom %s, shown up %s, unread %s, back at bottom %s"):format(
        tostring(hiddenAtBottom), tostring(shownUp), tostring(unread), tostring(chat:AtBottom())))
  elseif G.pfUI_config.chat.global.scrollbutton == "1" then
    check(false, "chat scroll button: made for ChatFrame1")
  end
end
-- elite dragons (pfUI-eliteoverlay) on the target frame of an elite, none for a normal unit
do
  local target = G.pfUI.uf and G.pfUI.uf.target
  if target and G.pfUI.eliteoverlay then
    local class, exists = G.UnitClassification, G.UnitExists
    G.UnitClassification = function() return "elite" end
    G.UnitExists = function() return true end
    step("elite overlay: an elite target", function() G.pfUI.uf:RefreshUnit(target, "all") end)
    local d = rawget(target, "dragon")
    local shown = d and d:IsShown() and tostring(d.top:GetTexture()):find("TOP_GOLD_RIGHT", 1, true)
    G.UnitClassification = function() return "normal" end
    step("elite overlay: a normal target", function() G.pfUI.uf:RefreshUnit(target, "all") end)
    check(shown and not d:IsShown(), "elite overlay: gold dragon for an elite, none for a normal unit")
    G.UnitClassification, G.UnitExists = class, exists
  end
end
-- addon skins (pfUI-addonskinner): a skin runs when its addon loads, once; a failing skin is
-- reported in chat and stops nothing
do
  local sk = G.pfUI.addonskinner
  check(sk and #sk.list >= 60, "addon skins: registered (" .. tostring(sk and #sk.list) .. ")")
  if sk then
    local ran = 0
    sk:RegisterSkin("pfTestAddonGood", function() ran = ran + 1 end)
    sk:RegisterSkin("pfTestAddonBad", function() error("frame missing") end)
    local said = ""
    G.hooksecurefunc(G.DEFAULT_CHAT_FRAME, "AddMessage", function(_, text) said = said .. tostring(text) .. "\n" end)
    step("addon skins: the addons load", function()
      mock.FireEvent("ADDON_LOADED", "pfTestAddonGood")
      mock.FireEvent("ADDON_LOADED", "pfTestAddonGood")
      mock.FireEvent("ADDON_LOADED", "pfTestAddonBad")
    end)
    check(ran == 1, "addon skins: a skin runs once when its addon loads (" .. ran .. ")")
    check(said:find("pfTestAddonBad", 1, true) and said:find("frame missing", 1, true),
      "addon skins: a failing skin is reported in chat (" .. said .. ")")
    -- (the test skins leave pfUI's load log: the report lists real skins only)
    local log = G.pfUI.loadlog
    if log then
      for i = #log.order, 1, -1 do
        if tostring(log.order[i]):find("pfTestAddon", 1, true) then log.status[log.order[i]] = nil; table.remove(log.order, i) end
      end
    end
  end
end
-- a font menu writes each shown choice in its font (the large Chinese-capable fonts in the menu font),
-- texture choices get a preview strip
do
  local dd = G.pfUI_Compat114.BuildDropdown(nil, G.UIParent)
  local cm = "Interface\\AddOns\\pfUI\\fonts\\custommedia\\Lato-Bold.ttf"
  local cn = "Interface\\AddOns\\pfUI\\fonts\\extra\\ContinuumCN.ttf"
  local bar = "Interface\\AddOns\\pfUI\\img\\custommedia\\statusbars\\Glass.tga"
  dd:SetupMenu(function(_, root)
    for _, v in ipairs({ cm, cn, bar }) do root:CreateRadio(v, function() return false end, function() end, v) end
  end)
  step("font menu: open", function() dd:OpenMenu() end)
  local popup = G.pfCompatMenu
  local found = {}
  for _, row in ipairs(popup and rawget(popup, "rows") or {}) do
    if row:IsShown() and row.entry then
      found[row.entry.data] = { font = (row.text:GetFont()), swatch = row.swatch:IsShown() and row.swatch:GetTexture() }
    end
  end
  check(found[cm] and found[cm].font == cm, "font menu: a font choice is written in its font (" .. tostring(found[cm] and found[cm].font) .. ")")
  check(found[cn] and found[cn].font ~= cn, "font menu: a large Chinese-capable font is not loaded for the menu")
  check(found[bar] and found[bar].swatch == bar, "texture menu: a bar texture choice shows its preview strip")
  step("font menu: close", function() dd:CloseMenu() end)
  -- a long font list keeps one width while it scrolls (rows drawn in other fonts do not resize it)
  local dd2 = G.pfUI_Compat114.BuildDropdown(nil, G.UIParent)
  dd2:SetupMenu(function(_, root)
    for i = 1, 60 do root:CreateRadio((i == 50) and ("A Much Longer Font Name That Is Wider Than The Menu " .. i) or ("Font " .. i), function() return false end, function() end, cm) end
  end)
  step("long font menu: open", function() dd2:OpenMenu() end)
  local w1 = popup:GetWidth()
  step("long font menu: scroll", function() popup:GetScript("OnMouseWheel")(popup, -1); popup:GetScript("OnMouseWheel")(popup, -1) end)
  local w2 = popup:GetWidth()
  step("long font menu: scroll more", function() for _ = 1, 30 do popup:GetScript("OnMouseWheel")(popup, -1) end end)
  local w3 = popup:GetWidth()
  check(type(w1) == "number" and w1 > 0 and w1 == w2 and w2 == w3, ("font menu: one width while scrolling (%s, %s, %s)"):format(tostring(w1), tostring(w2), tostring(w3)))
  step("long font menu: close", function() dd2:CloseMenu() end)
end
-- Looking For Group layout: one border per tab, the bottom buttons 8 px from the window's edges,
-- the "Looking for Group" drop downs as wide as the comment box
do
  local f = G.LFGParentFrame
  if f and rawget(f, "backdrop") then
    step("LFG layout: open", function() f:Show(); G.LFGParentFrameTab1:Click() end)
    local tab = G.LFGParentFrameTab1
    check(rawget(tab, "backdrop") and not (tab.GetBackdrop and tab:GetBackdrop()), "LFG: a tab has one pfUI border, not two")
    local win = rawget(f, "backdrop")
    local clear, post = G.LFGFrameClearAllButton, G.LFGFramePostButton
    local dl = clear:GetLeft() - win:GetLeft()
    local dr = win:GetRight() - post:GetRight()
    check(math.abs(dl - 8) < 1 and math.abs(dr - 8) < 1, ("LFG: bottom buttons 8 px from the edges (%.1f, %.1f)"):format(dl, dr))
    local dd, comment = G.LFGFrameTypeDropDown1, G.LFGComment
    local ddr = rawget(dd, "backdrop") and rawget(dd, "backdrop"):GetRight()
    local cr = (rawget(comment, "backdrop") or comment):GetRight()
    local ring = G.LFGSearchBg1 and G.LFGSearchBg1:GetLeft()
    local want = ring and math.min(cr, ring + 4) or cr
    check(ddr and math.abs(ddr - want) < 1, ("LFG: the drop downs end with the comment box or before the pictures (%s, want %s)"):format(tostring(ddr), tostring(want)))
    local cbd = rawget(comment, "backdrop")
    check(cbd and comment:GetLeft() - cbd:GetLeft() >= 4, "LFG: the comment text starts inside its box, not on its edge")
    step("LFG layout: close", function() f:Hide() end)
  end
end
-- unlock mode shows every movable frame: nothing it shows may error (Blizzard's mirror timers ran
-- their update without a timer and errored every frame)
do
  local before = mock.blzErrors
  local errs = 0; for _ in pairs(mock.errors) do errs = errs + 1 end
  step("unlock mode: on", function() G.pfUI.unlock:Show() end)
  mock.Tick(10)
  step("unlock mode: off", function() G.pfUI.unlock:Hide() end)
  local after = 0; for _ in pairs(mock.errors) do after = after + 1 end
  local new = {}
  for i = 1, #mock.blzErrorList do if i > before then new[#new + 1] = mock.blzErrorList[i] end end
  check(mock.blzErrors == before and after == errs, "unlock mode: no errors while it is on (" .. table.concat(new, " | "):sub(1, 300) .. ")")
  check(not G.pfUI.movables.MirrorTimer1 and G.pfUI.movables.pfMirrorTimers, "unlock mode: the breath timers move by pfUI's anchor, not Blizzard's timer frames")
end
-- keybind mode: the mode's own frame takes the keys; Escape away from a button leaves the mode,
-- a modifier alone (1.14: LSHIFT) binds nothing
do
  local hb = G.pfUI.hoverbind
  if hb then
    step("keybind mode: on", function() hb:Show() end)
    check(hb:IsShown() and hb:IsKeyboardEnabled() and hb:GetScript("OnKeyDown"), "keybind mode: its frame takes the keyboard")
    local bound
    local set = G.SetBinding
    G.SetBinding = function(...) bound = { ... }; return set(...) end
    step("keybind mode: shift alone", function() hb:GetScript("OnKeyDown")(hb, "LSHIFT") end)
    G.SetBinding = set
    check(hb:IsShown() and not bound, "keybind mode: a modifier alone binds nothing")
    -- hover the first action button's cover frame and press Q: Q is bound to that button
    local cover = hb.frames and hb.frames[1]
    check(cover ~= nil, "keybind mode: action buttons have cover frames (" .. tostring(hb.frames and #hb.frames) .. ")")
    if cover then
      local got
      G.SetBinding = function(key, cmd) got = { key, cmd }; return true end
      step("keybind mode: hover a button, press Q", function()
        cover:GetScript("OnEnter")(cover)
        hb:GetScript("OnKeyDown")(hb, "Q")
      end)
      G.SetBinding = set
      check(got and got[1] == "Q" and got[2] == cover.button.bindcommand,
        ("keybind mode: the key binds to the hovered button (%s -> %s)"):format(tostring(got and got[1]), tostring(got and got[2])))
      step("keybind mode: leave the button", function() cover:GetScript("OnLeave")(cover) end)
      -- the cover never had the mouse (in the game something can keep OnEnter from it): the
      -- button under the cursor is found by position
      -- (a visible one: with every option on, empty buttons can be hidden, and a hidden button
      -- cannot be under the cursor)
      for _, f in ipairs(hb.frames) do if f:IsVisible() then cover = f break end end
      local over = cover.IsMouseOver
      cover.IsMouseOver = function() return true end
      got = nil
      G.SetBinding = function(key, cmd) got = { key, cmd }; return true end
      step("keybind mode: no enter event, press E", function() hb:GetScript("OnKeyDown")(hb, "E") end)
      G.SetBinding = set
      cover.IsMouseOver = over
      check(got and got[1] == "E" and got[2] == cover.button.bindcommand,
        "keybind mode: binds to the button under the cursor without its enter event")
      check(cover:GetFrameLevel() > cover.button:GetFrameLevel(), "keybind mode: covers sit above their buttons")
    end
    step("keybind mode: escape", function() hb:GetScript("OnKeyDown")(hb, "ESCAPE") end)
    check(not hb:IsShown(), "keybind mode: Escape away from a button leaves it")
    if G.pfUI.gui then G.pfUI.gui:Hide() end
  end
end
-- bag search: pfUI's search box goes through C_Container.SetItemSearch, which on 1.14.2 must reach
-- the client's own SetItemSearch (it was an empty stand-in: the search did nothing)
do
  local got
  local real = G.SetItemSearch
  G.SetItemSearch = function(text) got = text end
  step("bag search: type", function() G.C_Container.SetItemSearch("linen") end)
  G.SetItemSearch = real
  check(got == "linen", "bag search: the text reaches the client's item search (" .. tostring(got) .. ")")
end
-- world map: "Switch to current zone" works without SetMapToCurrentZone (1.14 has none), and pfUI
-- leaves that Blizzard name alone
do
  local btn = G.pfUI_map_autozoneswitch
  if btn and G.WorldMapFrame then
    local errs = 0; for _ in pairs(mock.errors) do errs = errs + 1 end
    step("map: open", function() G.WorldMapFrame:Show() end)
    step("map: switch to current zone", function() btn:SetChecked(false); btn:Click() end)
    local after = 0; for _ in pairs(mock.errors) do after = after + 1 end
    check(after == errs, "map: ticking Switch to current zone raises no error")
    step("map: close", function() G.WorldMapFrame:Hide() end)
  end
end
-- a server's shop window (Turtle WoW, Ravencraft: ShopFrame) made after login gets pfUI's look
do
  if not G.ShopFrame then
    step("shop: the server makes its window", function()
      local f = G.CreateFrame("Frame", "ShopFrame", G.UIParent)
      f:SetSize(600, 400)
      local close = G.CreateFrame("Button", "ShopFrameCloseButton", f, "UIPanelCloseButton")
      local title = f:CreateFontString("ShopFrameTitleText", "OVERLAY", "GameFontNormal")
    end)
    mock.Tick(40)
    check(rawget(G.ShopFrame, "backdrop") ~= nil, "shop: a ShopFrame made after login is skinned")
  end
end
-- ---------------------------------------------------------------- character panel (enchants and stats)
-- (Better Character Panel / Better Character Stats, built into pfUI for 1.14)
do
  local cp = G.pfUI.charpanel
  check(cp and cp.EnchantTexts and G.pfUI.charpanel_data and G.pfUI.charpanel_data.PermanentEnchants[15],
    "charpanel: module and enchant database loaded")
  if cp and cp.EnchantTexts then
    local data = G.pfUI.charpanel_data
    -- a plate chest, epic, item level 60; enchant 15 (Light Armor Kit) or none
    local link, info = G.GetInventoryItemLink, G.GetItemInfo
    local weapon = G.GetWeaponEnchantInfo
    local chest = "|cffa335ee|Hitem:16905:15:0:0|h[Chest]|h|r"
    G.GetInventoryItemLink = function(unit, slot)
      if slot == 5 then return chest end
      if slot == 16 then return "|cffa335ee|Hitem:19019:0:0:0|h[Sword]|h|r" end
    end
    G.GetItemInfo = function(l)
      if type(l) ~= "string" then return nil end
      if l:find("item:16905") then return "Chest", l, 4, 66, 60, "Armor", "Plate", 1, "INVTYPE_CHEST", 0, 0, 4, 4 end
      if l:find("item:19019") then return "Sword", l, 5, 80, 60, "Weapon", "One-Handed Swords", 1, "INVTYPE_WEAPONMAINHAND", 0, 0, 2, 7 end
    end
    G.GetWeaponEnchantInfo = function() return true, 600000, 0, 1, false, 0, 0, nil end
    local perm = cp.EnchantTexts("player", 5)
    check(perm:find(data.PermanentEnchants[15][2], 1, true), "charpanel: the chest's enchant is named (" .. perm .. ")")
    chest = "|cffa335ee|Hitem:16905:0:0:0|h[Chest]|h|r"
    local _, _, missing = cp.EnchantTexts("player", 5)
    check(missing, "charpanel: an epic chest without enchant is marked")
    G.pfUI_config.charpanel.missing_quality = "5"
    _, _, missing = cp.EnchantTexts("player", 5)
    G.pfUI_config.charpanel.missing_quality = "3"
    check(not missing, "charpanel: below the minimum quality it is not marked")
    local _, temp = cp.EnchantTexts("player", 16)
    check(temp:find(data.TemporaryEnchants[1][2], 1, true), "charpanel: the weapon's temporary enchant is named (" .. temp .. ")")

    -- the character window: the texts beside the slot, the stats panel beside the window
    local errs = 0; for _ in pairs(mock.errors) do errs = errs + 1 end
    chest = "|cffa335ee|Hitem:16905:15:0:0|h[Chest]|h|r"
    step("charpanel: open the character window", function()
      G.CharacterFrame:Hide(); G.CharacterFrame:Show(); G.PaperDollFrame:Show()
    end)
    local o = cp.overlays[G.CharacterChestSlot]
    check(o and o.perm:GetText() and o.perm:GetText():find(data.PermanentEnchants[15][2], 1, true),
      "charpanel: the chest slot shows its enchant")
    local panel = cp.panel
    check(panel and panel:IsVisible(), "charpanel: the stats panel shows with the character window")
    if panel then
      step("charpanel: update the stats", function() cp.Update() end)
      local rows = 0
      for _, card in ipairs({ panel:GetChildren() }) do rows = rows + 1 end
      check(rows > 0, "charpanel: the panel has its parts")
    end
    local after = 0; for _ in pairs(mock.errors) do after = after + 1 end
    check(after == errs, "charpanel: no error while showing enchants and stats")
    if G.CharacterAttributesFrame then
      check(not G.CharacterAttributesFrame:IsVisible(), "charpanel: the game's stat boxes are hidden (the panel has them)")
    end
    step("charpanel: close the character window", function() G.CharacterFrame:Hide() end)
    G.GetInventoryItemLink, G.GetItemInfo, G.GetWeaponEnchantInfo = link, info, weapon
  end
end

-- ---------------------------------------------------------------- proc alerts (ProcDoc)
do
  local pd = G.pfUI.procdoc
  local data = G.pfUI.procdoc_data
  check(pd and pd.ScanBuffs and data and data.PROC_DATA.WARLOCK, "procdoc: module and proc lists loaded")
  if pd and pd.ScanBuffs then
    -- a buff proc (Shadow Trance's entry) and a spell proc (Overpower's) added to this class's lists
    local buffProc = data.PROC_DATA.WARLOCK[1]
    local spellProc
    for _, p in ipairs(data.ACTION_PROCS.WARRIOR) do if p.spellName == "Overpower" then spellProc = p end end
    table.insert(pd.buffProcs, buffProc)
    table.insert(pd.actionProcs, spellProc)
    local unitBuff, usable, spellInfo, sound = G.UnitBuff, G.IsUsableSpell, G.GetSpellInfo, G.PlaySoundFile
    local sounds = 0
    G.PlaySoundFile = function(...) sounds = sounds + 1; return sound(...) end
    local now = G.GetTime()
    G.UnitBuff = function(unit, i)
      if i == 1 then return buffProc.buffName, 136200, 1, nil, 10, now + 10 end
    end
    step("procdoc: the buff comes", function() pd.ScanBuffs() end)
    local a = pd.alerts[buffProc.buffName]
    check(a and a.shown and a.textures[1]:IsShown(), "procdoc: the buff's alert shows")
    check(a and a.textures[1]:GetTexture() == buffProc.alertTexturePath, "procdoc: with ProcDoc's picture")
    check(sounds == 1, "procdoc: one sound when it comes (" .. sounds .. ")")
    local alpha1 = a and a.textures[1]:GetAlpha()
    mock.Tick(5, .05)
    check(a and a.textures[1]:GetAlpha() ~= alpha1, "procdoc: the alert pulses")
    check(a and a.timers[1]:IsShown() and tonumber(a.timers[1]:GetText()), "procdoc: the seconds left show (" .. tostring(a and a.timers[1]:GetText()) .. ")")
    step("procdoc: the buff stays", function() pd.ScanBuffs() end)
    check(sounds == 1, "procdoc: no second sound while it stays")
    G.UnitBuff = function() return nil end
    step("procdoc: the buff goes", function() pd.ScanBuffs() end)
    check(a and not a.shown and not a.textures[1]:IsShown(), "procdoc: the alert hides with the buff")

    -- Overpower: usable -> alert; not usable -> gone
    G.GetSpellInfo = function(name) if name == "Overpower" then return "Overpower", nil, 132223, 0, 0, 0, 7384 end return spellInfo(name) end
    G.IsUsableSpell = function(name) return name == "Overpower" end
    step("procdoc: Overpower usable", function() pd.ScanSpells() end)
    local o = pd.alerts["spell:Overpower"]
    check(o and o.shown, "procdoc: Overpower's alert shows when the spell is usable")
    G.IsUsableSpell = function() return false end
    step("procdoc: Overpower used", function() pd.ScanSpells() end)
    check(o and not o.shown, "procdoc: and hides when it is not")

    -- a proc switched off in the settings
    G.pfUI_config.procdoc.procs = G.pfUI_config.procdoc.procs or {}
    G.pfUI_config.procdoc.procs[buffProc.buffName] = "0"
    G.UnitBuff = function(unit, i) if i == 1 then return buffProc.buffName, 136200, 1, nil, 10, now + 10 end end
    step("procdoc: switched off", function() pd.ScanBuffs() end)
    check(not (a and a.shown), "procdoc: a proc switched off shows nothing")
    G.pfUI_config.procdoc.procs[buffProc.buffName] = nil

    G.UnitBuff, G.IsUsableSpell, G.GetSpellInfo, G.PlaySoundFile = unitBuff, usable, spellInfo, sound
    table.remove(pd.buffProcs); table.remove(pd.actionProcs)
    step("procdoc: back to normal", function() pd.ScanBuffs(); pd.ScanSpells() end)
  end
end

-- ---------------------------------------------------------------- automation (_LazyPig)
do
  local lp = G.pfUI.lazypig
  check(lp and lp.Gossip and lp.SpamFilter, "lazypig: module loaded")
  if lp and lp.Gossip then
    local cfg = G.pfUI_config.lazypig
    local saved = {}
    local names = { "GetGossipOptions", "GetGossipActiveQuests", "GetGossipAvailableQuests", "SelectGossipOption",
      "SelectGossipAvailableQuest", "SelectGossipActiveQuest", "GetBindLocation", "GetZoneText", "IsShiftKeyDown",
      "IsAltKeyDown", "GetNumQuestChoices", "GetQuestReward", "AcceptGroup", "StaticPopup_Hide", "IsInGroup",
      "GetLootRollItemLink", "GetLootRollItemInfo", "RollOnLoot", "ConfirmLootRoll", "IsInInstance" }
    for _, n in ipairs(names) do saved[n] = G[n] end
    local calls = {}
    local function spy(n) G[n] = function(...) calls[n] = { ... }; calls[n].n = (calls[n] and calls[n].n or 0) + 1 end end
    for _, n in ipairs({ "SelectGossipOption", "SelectGossipAvailableQuest", "SelectGossipActiveQuest", "GetQuestReward",
      "AcceptGroup", "StaticPopup_Hide", "RollOnLoot", "ConfirmLootRoll" }) do spy(n) end
    G.GetZoneText = function() return "Goldshire" end
    G.GetBindLocation = function() return "Goldshire" end
    G.GetGossipActiveQuests = function() end
    G.GetGossipAvailableQuests = function() end
    G.IsShiftKeyDown = function() return false end
    G.IsAltKeyDown = function() return false end
    G.IsInInstance = function() return false, "none" end

    -- an innkeeper of the inn that is already home: straight to the goods
    G.GetGossipOptions = function() return "Make this inn your home.", "binder", "Let me browse your goods.", "vendor" end
    step("lazypig: innkeeper", function() lp.Gossip() end)
    check(calls.SelectGossipOption and calls.SelectGossipOption[1] == 2, "lazypig: the vendor option is chosen when the inn is home already")
    calls.SelectGossipOption = nil
    G.IsShiftKeyDown = function() return true end
    step("lazypig: innkeeper with Shift", function() lp.Gossip() end)
    check(not calls.SelectGossipOption, "lazypig: Shift held keeps the talk")
    G.IsShiftKeyDown = function() return false end
    G.GetBindLocation = function() return "Elsewhere" end
    step("lazypig: innkeeper of another inn", function() lp.Gossip() end)
    check(not calls.SelectGossipOption, "lazypig: two real choices are left to the player")

    -- Alt held: the remembered quest is chosen again, then accepted and handed in
    G.GetGossipOptions = function() end
    G.GetGossipAvailableQuests = function() return "First", 10, false, 0, false, false, false, "Second", 10, false, 0, true, false, false end
    G.IsAltKeyDown = function() return true end
    lp.record.title = "Second"
    step("lazypig: Alt at a quest giver", function() lp.Gossip() end)
    check(calls.SelectGossipAvailableQuest and calls.SelectGossipAvailableQuest[1] == 2, "lazypig: Alt picks the remembered quest")
    lp.record.title = nil
    G.GetGossipActiveQuests = function() return "Done", 10, false, true, false, false end
    calls.SelectGossipAvailableQuest = nil
    step("lazypig: Alt with a finished quest", function() lp.Gossip() end)
    check(calls.SelectGossipActiveQuest and calls.SelectGossipActiveQuest[1] == 1 and not calls.SelectGossipAvailableQuest, "lazypig: Alt hands in a finished quest first")
    G.GetNumQuestChoices = function() return 0 end
    step("lazypig: Alt at the reward", function() lp.Quest("QUEST_COMPLETE") end)
    check(calls.GetQuestReward, "lazypig: Alt takes the reward when there is no choice")
    calls.GetQuestReward = nil
    G.GetNumQuestChoices = function() return 3 end
    step("lazypig: Alt at a reward choice", function() lp.Quest("QUEST_COMPLETE") end)
    check(not calls.GetQuestReward, "lazypig: a reward choice is left to the player")
    G.IsAltKeyDown = function() return false end

    -- invites: friends yes, strangers no; the window closes once in the group
    local isFriend = lp.IsFriend
    local sinv, finv, dinv = cfg.sinv, cfg.finv, cfg.dinv
    cfg.sinv, cfg.finv, cfg.dinv = "0", "1", "0"
    lp.IsFriend = function(n) return n == "Buddy" end
    step("lazypig: invite from a stranger", function() lp.Invite("Nobody") end)
    check(not calls.AcceptGroup, "lazypig: a stranger's invite waits")
    step("lazypig: invite from a friend", function() lp.Invite("Buddy") end)
    check(calls.AcceptGroup, "lazypig: a friend's invite is accepted")
    G.IsInGroup = function() return true end
    step("lazypig: joined", function() lp:GetScript("OnEvent")(lp, "GROUP_ROSTER_UPDATE") end)
    check(calls.StaticPopup_Hide and calls.StaticPopup_Hide[1] == "PARTY_INVITE", "lazypig: the invite window closes after joining")
    lp.IsFriend = isFriend
    cfg.sinv, cfg.finv, cfg.dinv = sinv, finv, dinv

    -- loot: a Zul'Gurub coin is needed, a green item is left alone (off by default)
    G.GetLootRollItemInfo = function() return nil, "x", 1, 2 end
    G.GetLootRollItemLink = function() return "|cff1eff00|Hitem:19698::::::::60:::::|h[Zulian Coin]|h|r" end
    step("lazypig: coin roll", function() lp.Roll(7) end)
    check(calls.RollOnLoot and calls.RollOnLoot[1] == 7 and calls.RollOnLoot[2] == 1, "lazypig: Need on a Zul'Gurub coin")
    step("lazypig: confirm the roll", function() lp.ConfirmRoll(7, 1) end)
    check(calls.ConfirmLootRoll and calls.ConfirmLootRoll[1] == 7, "lazypig: its bind question is answered")
    calls.RollOnLoot = nil
    G.GetLootRollItemLink = function() return "|cff1eff00|Hitem:2000::::::::60:::::|h[Green]|h|r" end
    step("lazypig: green roll", function() lp.Roll(8) end)
    check(not calls.RollOnLoot, "lazypig: green items are left alone by default")

    -- chat: repeats hidden, every window gets the same answer for one line; world chat muted
    cfg.spam = "1"
    local first = lp.SpamFilter(nil, "CHAT_MSG_SAY", "WTS stuff", "Spammer", "", "", "", "", 0, 0, "", 0, 101)
    local again = lp.SpamFilter(nil, "CHAT_MSG_SAY", "WTS stuff", "Spammer", "", "", "", "", 0, 0, "", 0, 101)
    local repeated = lp.SpamFilter(nil, "CHAT_MSG_SAY", "WTS stuff", "Spammer", "", "", "", "", 0, 0, "", 0, 102)
    check(not first and not again and repeated, "lazypig: a repeated message is hidden, the first shows in every window")
    cfg.spam = "0"
    cfg.worldall = "1"
    check(lp.ChannelFilter(nil, "CHAT_MSG_CHANNEL", "hi", "Someone", "", "1. World", "", "", 0, 1, "World") and
      not lp.ChannelFilter(nil, "CHAT_MSG_CHANNEL", "hi", "Someone", "", "2. Trade", "", "", 0, 2, "Trade"), "lazypig: world chat muted, other channels not")
    cfg.worldall = "0"

    for _, n in ipairs(names) do G[n] = saved[n] end
  end
end

-- ---------------------------------------------------------------- mailbox (TurtleMail)
do
  local tm = G.pfUI.turtlemail
  check(tm and tm.Take and tm.Step, "turtlemail: module loaded")
  if tm and tm.Take then
    check(tm.AuctionKind(string.format(G.AUCTION_SOLD_MAIL_SUBJECT, "Linen Cloth")) == "sold", "turtlemail: an Auction House letter is known by its subject")
    check(not tm.AuctionKind("Hello there"), "turtlemail: a player's letter is not")
    local saved = {}
    local names = { "GetInboxHeaderInfo", "GetInboxItemLink", "DeleteInboxItem", "InboxItemCanDelete" }
    for _, n in ipairs(names) do saved[n] = G[n] end
    local mail = { sender = "Bob", subject = "Hi", money = 500, cod = 0, days = 20, link = "|cffffffff|Hitem:2589::::::::60:::::|h[Linen Cloth]|h|r" }
    G.GetInboxHeaderInfo = function(i)
      if i == 1 and mail.sender then
        return nil, nil, mail.sender, mail.subject, mail.money, mail.cod, mail.days, mail.link and 1 or 0, true, false
      end
    end
    G.GetInboxItemLink = function(i, j) if i == 1 and j == 1 then return mail.link end end
    G.InboxItemCanDelete = function() return true end
    local deleted
    G.DeleteInboxItem = function(i) deleted = i end
    local log = tm.Log().received
    local before = table.getn(log)
    step("turtlemail: right-click a letter", function() tm.Take(1); tm.Step() end)
    check(table.getn(log) == before + 1 and log[table.getn(log)].money == 500, "turtlemail: its gold is taken and logged")
    mail.money = 0
    step("turtlemail: next step", function() tm.Step() end)
    check(log[table.getn(log)].item == mail.link, "turtlemail: then its item, logged")
    mail.link = nil
    step("turtlemail: last step", function() tm.Step() end)
    check(deleted == 1 and not tm.taking, "turtlemail: then the empty letter is deleted")

    -- the game deleted the letter by itself and another one moved up: nothing more happens to it
    mail.money, mail.link, deleted = 300, nil, nil
    step("turtlemail: another letter", function() tm.Take(1) end)
    mail.subject = "Another"
    step("turtlemail: letter changed", function() tm.Step() end)
    check(not tm.taking and not deleted, "turtlemail: a different letter at that place is left alone")
    mail.cod = 100
    mail.subject = "COD"
    step("turtlemail: a COD letter", function() tm.Take(1) end)
    check(not tm.taking, "turtlemail: a COD letter is not taken")

    step("turtlemail: the log window", function() tm.ToggleLog() end)
    check(G.pfMailLog and G.pfMailLog:IsShown() and G.pfMailLog.rows[1]:IsShown(), "turtlemail: the log shows the letters")
    step("turtlemail: close the log", function() tm.ToggleLog() end)
    for _, n in ipairs(names) do G[n] = saved[n] end
  end
end

-- ---------------------------------------------------------------- action sets (SimpleActionSets)
do
  local as = G.pfUI.actionsets
  check(as and as.Save and as.Apply, "actionsets: module loaded")
  if as and as.Save then
    local saved = {}
    local names = { "GetActionInfo", "PickupSpell", "PickupAction", "PlaceAction", "ClearCursor", "IsSpellKnown",
      "CursorHasSpell", "CursorHasMacro", "CursorHasItem", "GetSpellInfo", "InCombatLockdown" }
    for _, n in ipairs(names) do saved[n] = G[n] end
    local bars = { [1] = { "spell", 133 }, [2] = { "spell", 116 } } -- slot -> action
    local cursor
    G.GetActionInfo = function(slot) local a = bars[slot] if a then return a[1], a[2] end end
    G.GetSpellInfo = function(id) return "Spell" .. tostring(id) end
    G.IsSpellKnown = function(id) return id ~= 999 end
    G.PickupSpell = function(id) cursor = { "spell", id } end
    G.PickupAction = function(slot) cursor = bars[slot]; bars[slot] = nil end
    G.PlaceAction = function(slot) bars[slot] = cursor; cursor = nil end
    G.ClearCursor = function() cursor = nil end
    G.CursorHasSpell = function() return cursor and cursor[1] == "spell" end
    G.CursorHasMacro = function() return false end
    G.CursorHasItem = function() return false end
    G.InCombatLockdown = function() return false end

    local skipempty = G.pfUI_config.actionsets.skipempty
    G.pfUI_config.actionsets.skipempty = "0"
    step("actionsets: save", function() as.Save("pvp", { [1] = true }) end)
    check(as.DB().pvp and as.DB().pvp.slots[1].id == 133 and as.DB().pvp.slots[3] == false, "actionsets: the first bar is saved, empty buttons too")
    bars[1] = { "spell", 5 }; bars[3] = { "spell", 6 }; bars[13] = { "spell", 7 }
    step("actionsets: apply", function() as.Apply("pvp") end)
    check(bars[1] and bars[1][2] == 133 and bars[2][2] == 116 and not bars[3], "actionsets: the saved buttons are put back, an empty one is emptied")
    check(bars[13] and bars[13][2] == 7, "actionsets: bars not in the set are left alone")
    as.DB().pvp.slots[4] = { kind = "spell", id = 999 }
    step("actionsets: unknown spell", function() as.Apply("pvp") end)
    check(not bars[4], "actionsets: a spell not known is skipped")
    G.InCombatLockdown = function() return true end
    bars[1] = { "spell", 5 }
    step("actionsets: in combat", function() as.Apply("pvp") end)
    check(bars[1][2] == 5, "actionsets: nothing changes in combat")
    G.InCombatLockdown = function() return false end
    step("actionsets: combat ends", function() mock.FireEvent("PLAYER_REGEN_ENABLED") end)
    check(bars[1][2] == 133, "actionsets: the set is put on after the fight")
    step("actionsets: window", function() as.Toggle() end)
    check(G.pfActionSetsFrame and G.pfActionSetsFrame:IsShown() and G.pfActionSetsFrame.rows[1]:IsShown(), "actionsets: the window lists the sets")
    step("actionsets: close", function() as.Toggle() end)
    step("actionsets: delete", function() as.Delete("pvp") end)
    check(not as.DB().pvp, "actionsets: a set can be deleted")
    G.pfUI_config.actionsets.skipempty = skipempty
    for _, n in ipairs(names) do G[n] = saved[n] end
  end
end

-- ---------------------------------------------------------------- threat meter (TWThreat)
do
  local th = G.pfUI.threat
  check(th and th.ReadPacket and th.Sorted, "threat: module loaded")
  if th and th.ReadPacket then
    local me = G.UnitName("player")
    -- (no step: a step lets time pass, and out of combat the meter clears itself)
    mock.safecall("threat: a Turtle WoW answer", function() th.ReadPacket("TWTv4=Tanky:1:10000:100:1;" .. me .. ":0:9000:90:1;Mage:0:2000:20:0") end)
    check(th.source == "server" and th.list.Tanky and th.list.Tanky.tank and th.list[me].perc == 90, "threat: the server's threat lines are read")
    local rows = th.Sorted()
    local aggro
    for _, r in ipairs(rows) do if r.d.aggro then aggro = r end end
    check(aggro and aggro.d.threat == 11000 and rows[1] == aggro, "threat: the aggro line is 110% of the tank in melee range, on top")
    th.frame:Show()
    mock.safecall("threat: bars", function() th.Refresh() end)
    check(th.frame.bars[1]:IsShown() and th.frame.bars[4]:IsShown() and not th.frame.bars[5]:IsShown(), "threat: one bar per player and the aggro line")
    check(th.warned, "threat: a warning at 90% (over 85%)")
    -- an answer with decimals and an extra field (RavenCraft's, as CawDPSMeter reads it) and the tank-mode part
    mock.safecall("threat: decimals", function()
      th.ReadPacket("TWTv4=Tanky:1:10000.5:100:1:x;" .. me .. ":0:8550.25:85.5:0#TMv1=whatever")
    end)
    check(th.list.Tanky and th.list[me] and th.list[me].perc == 85.5 and th.list[me].threat == 8550.25,
      "threat: answers with decimals are read (the meter stayed empty on them)")
    th.list, th.warned = {}, nil
    th.frame:Hide()
  end
end

-- ---------------------------------------------------------------- auction house (aux)
do
  check(G.pfUI_aux_start and G.aux_frame and G.pfUI_aux and G.pfUI_aux.account, "aux: started by pfUI, saved as pfUI_aux")
  local shim = G.pfUI_aux_shim
  if shim and G.aux_frame then
    -- the 1.12 functions aux calls, made from 1.14's
    local f = shim.AuxFilters(5, 2, nil) -- chest slot of armor: chest and robe
    check(f and f[1].classID == 4 and f[1].inventoryType == 5 and f[2].inventoryType == 20, "aux: an armor slot becomes 1.14's filters (chest and robe)")
    local saved = G.GetAuctionItemInfo
    G.GetAuctionItemInfo = function() return "Linen Cloth", 1, 20, 1, true, 5, "", 100, 5, 400, 0, false, nil, "Seller", "Seller-Realm", 0, 2589 end
    local name, _, count, _, _, _, start, _, buyout, _, _, owner = shim.GetAuctionItemInfo("list", 1)
    check(name == "Linen Cloth" and count == 20 and start == 100 and buyout == 400 and owner == "Seller", "aux: auction info in 1.12's order")
    G.GetAuctionItemInfo = saved
    local info = G.pfUI_aux_require("aux.util.info")
    local id, suffix = info.parse_link("|cff1eff00|Hitem:15210:0:0:0:0:0:1017:0:60:0:0|h[Raider's Shortsword of the Bear]|h|r")
    check(id == 15210 and suffix == 1017, "aux: a 1.14 item link gives the item and its random suffix (" .. tostring(id) .. ", " .. tostring(suffix) .. ")")

    -- the auction house: aux over Blizzard's invisible window, both ways
    local aux = G.pfUI_aux_require("aux")
    step("aux: load the auction UI", function() G.UIParentLoadAddOn("Blizzard_AuctionUI") end)
    step("aux: auction house opens", function() mock.FireEvent("AUCTION_HOUSE_SHOW") end)
    check(G.aux_frame:IsShown() and G.AuctionFrame:GetAlpha() == 0, "aux: aux opens over Blizzard's auction window, which is invisible")
    for i = 1, 4 do step("aux: tab " .. i, function() aux.set_tab(i) end) end
    local query
    local can, qai = G.CanSendAuctionQuery, G.QueryAuctionItems
    G.CanSendAuctionQuery = function() return true, true end
    G.QueryAuctionItems = function(...) query = { ... } end
    step("aux: search", function()
      aux.set_tab(1)
      local search = G.pfUI_aux_require("aux.tabs.search")
      search.set_filter("linen cloth")
      search.execute(nil, false)
    end)
    check(query and query[1] == "linen cloth" and query[4] == 0 and query[6] == -1, "aux: the search asks the 1.14 way (name, page 0, every quality)")
    G.CanSendAuctionQuery, G.QueryAuctionItems = can, qai
    step("aux: Blizzard UI", function() aux.show_blizzard(true) end)
    check(not G.aux_frame:IsShown() and G.AuctionFrame:IsShown() and G.AuctionFrame:GetAlpha() == 1, "aux: Blizzard UI shows Blizzard's window and keeps the auction house open")
    step("aux: back to aux", function() G.pfAuxSwitchButton:Click() end)
    check(G.aux_frame:IsShown() and G.AuctionFrame:GetAlpha() == 0, "aux: the aux button on Blizzard's window goes back")
    local closed
    local close = G.CloseAuctionHouse
    G.CloseAuctionHouse = function() closed = true end
    step("aux: close aux", function() G.aux_frame:Hide() end)
    check(closed, "aux: closing aux closes the auction house")
    G.CloseAuctionHouse = close
    step("aux: auction house closed", function() mock.FireEvent("AUCTION_HOUSE_CLOSED") end)
    check(G.AuctionFrame:GetAlpha() == 1, "aux: Blizzard's window is visible again for next time")
  end
end

-- ---------------------------------------------------------------- mark tracking keeps a mark
do
  local mt = G.pfUI.marktracking
  if mt and mt.known then
    local saved = {}
    local names = { "UnitExists", "GetRaidTargetIndex", "UnitGUID", "UnitName", "UnitHealth", "UnitHealthMax", "UnitIsDead", "CombatLogGetCurrentEventInfo" }
    for _, n in ipairs(names) do saved[n] = G[n] end
    local targeted = true
    G.UnitExists = function(u) if u == "target" then return targeted end return saved.UnitExists(u) end
    G.GetRaidTargetIndex = function(u) if u == "target" and targeted then return 8 end end
    G.UnitGUID = function(u) if u == "target" then return "Creature-0-1-2-3-4-5" end return saved.UnitGUID(u) end
    G.UnitName = function(u) if u == "target" then return "Boar" end return saved.UnitName(u) end
    G.UnitHealth = function(u) if u == "target" then return 50 end return saved.UnitHealth(u) end
    G.UnitHealthMax = function(u) if u == "target" then return 100 end return saved.UnitHealthMax(u) end
    G.UnitIsDead = function(u) if u == "target" then return false end return saved.UnitIsDead(u) end
    step("marktracking: a marked target", function() mock.FireEvent("RAID_TARGET_UPDATE") end)
    check(mt.rows[8]:IsShown(), "marktracking: the skull shows on the target")
    local row = mt.rows[8]
    check(row.click and row.click:GetAttribute("macrotext1") == "/targetexact Boar"
      and math.abs(row.click:GetLeft() - row:GetLeft()) < 1 and math.abs(row.click:GetTop() - row:GetTop()) < 1,
      "marktracking: a click on the row targets the mob (its secure button over the row)")
    targeted = false
    step("marktracking: target cleared", function() mock.FireEvent("RAID_TARGET_UPDATE") end)
    check(mt.rows[8]:IsShown() and mt.rows[8]:GetAlpha() < 1, "marktracking: the skull stays (dimmed) when the mob is not targeted")
    G.CombatLogGetCurrentEventInfo = function() return 0, "UNIT_DIED", false, nil, nil, 0, 0, "Creature-0-1-2-3-4-5" end
    step("marktracking: the mob dies", function() mock.FireEvent("COMBAT_LOG_EVENT_UNFILTERED") end)
    check(not mt.rows[8]:IsShown() and not mt.known[8], "marktracking: and goes when it dies")
    check(row.click:GetAttribute("macrotext1") == "" and (row.click:GetRight() or 0) < 0,
      "marktracking: and its click goes with it (off the screen, no target)")
    for _, n in ipairs(names) do G[n] = saved[n] end
    step("marktracking: back", function() mock.FireEvent("RAID_TARGET_UPDATE") end)
  end
end

-- ---------------------------------------------------------------- trinket bar (TrinketMenu)
do
  local tm = G.pfUI.trinketmenu
  check(tm and tm.buttons and tm.buttons[0], "trinketmenu: module loaded")
  if tm and tm.buttons and tm.buttons[0] then
    local b0 = tm.buttons[0]
    check(b0:GetAttribute("type") == "item" and b0:GetAttribute("item") == "13" and tm.buttons[1]:GetAttribute("item") == "14",
      "trinketmenu: the worn trinkets are secure item buttons (slots 13 and 14)")
    -- bags: two trinkets (A worn in the top slot, B and C in the bags)
    local saved = {}
    for _, k in ipairs({ "GetContainerItemLink", "GetItemInfo", "GetInventoryItemLink", "GetInventoryItemCooldown",
      "GetContainerItemCooldown", "EquipItemByName", "InCombatLockdown", "IsInventoryItemLocked" }) do saved[k] = G[k] end
    local link = function(id) return "|cffa335ee|Hitem:" .. id .. ":0:0:0|h[T" .. id .. "]|h|r" end
    local worn = { [13] = 1001, [14] = 1002 }
    local wornCD = { [13] = 0, [14] = 0 }
    G.GetContainerItemLink = function(bag, slot)
      if bag == 0 and slot == 1 then return link(2001) end
      if bag == 0 and slot == 2 then return link(2002) end
    end
    G.GetItemInfo = function(l)
      local id = type(l) == "number" and l or tonumber(tostring(l):match("item:(%d+)"))
      if id then return "T" .. id, link(id), 4, 60, 60, "Armor", "Miscellaneous", 1, "INVTYPE_TRINKET", 134400 end
    end
    G.GetInventoryItemLink = function(unit, slot) return worn[slot] and link(worn[slot]) end
    G.GetInventoryItemCooldown = function(unit, slot) if wornCD[slot] > 0 then return G.GetTime() - 1, wornCD[slot], 1 end return 0, 0, 1 end
    G.GetContainerItemCooldown = function() return 0, 0, 1 end
    G.IsInventoryItemLocked = function() return false end
    local equipped = {}
    G.EquipItemByName = function(id, slot) table.insert(equipped, { id, slot }) end

    -- out of combat a menu click equips at once; in combat it waits for the end of combat
    step("trinketmenu: equip out of combat", function() tm.Equip(2001, 0) end)
    check(equipped[1] and equipped[1][1] == 2001 and equipped[1][2] == 13, "trinketmenu: equipped at once out of combat")
    equipped = {}
    G.InCombatLockdown = function() return true end
    step("trinketmenu: equip in combat", function() tm.Equip(2002, 1) end)
    check(#equipped == 0 and tm.combatQueue[1] == 2002, "trinketmenu: in combat the swap waits")
    G.InCombatLockdown = function() return false end
    step("trinketmenu: combat ends", function() mock.FireEvent("PLAYER_REGEN_ENABLED") end)
    check(equipped[1] and equipped[1][1] == 2002 and equipped[1][2] == 14 and not tm.combatQueue[1],
      "trinketmenu: the waiting swap happens when combat ends")

    -- the menu lists the bags' trinkets
    -- (with "only with Shift held" on, as in the every-option run, it opens with Shift)
    local onShift = G.pfUI_config.trinketmenu.menuonshift
    G.pfUI_config.trinketmenu.menuonshift = "0"
    step("trinketmenu: open the menu", function() tm.menu:Open() end)
    G.pfUI_config.trinketmenu.menuonshift = onShift
    local shown = 0
    for _, item in ipairs(tm.menu.items) do if item:IsShown() then shown = shown + 1 end end
    check(tm.menu:IsShown() and shown == 2, "trinketmenu: the menu shows the 2 trinkets in the bags (" .. shown .. ")")

    -- the auto queue: A worn and on a 2 minute cooldown, list A, B -> B goes in
    local db = tm.db
    db.sort[0] = { 1001, 2001, 0 }
    db.enabled[0] = true
    equipped = {}
    wornCD[13] = 120
    step("trinketmenu: queue, worn on cooldown", function() tm.ScanBags(); tm.ProcessQueue(0) end)
    check(equipped[1] and equipped[1][1] == 2001 and equipped[1][2] == 13, "trinketmenu: auto queue swaps in the next ready trinket")
    -- worn ready: no swap, unless the next one has Priority
    equipped = {}
    wornCD[13] = 0
    step("trinketmenu: queue, worn ready", function() tm.ProcessQueue(0) end)
    check(#equipped == 0, "trinketmenu: a ready worn trinket stays")
    db.sort[0] = { 2001, 1001, 0 }
    db.stats[2001] = { priority = true }
    step("trinketmenu: queue, priority", function() tm.ProcessQueue(0) end)
    check(equipped[1] and equipped[1][1] == 2001, "trinketmenu: a Priority trinket swaps in over a ready one")
    -- Pause Queue on the worn trinket stops the slot's queue while it is ready (TrinketMenu's rule:
    -- once it is on cooldown the queue goes on), even over a Priority trinket
    equipped = {}
    db.sort[0] = { 2001, 1001, 0 }
    db.stats[2001] = { priority = true }
    db.stats[1001] = { keep = true }
    wornCD[13] = 0
    step("trinketmenu: queue, paused", function() tm.ProcessQueue(0) end)
    check(#equipped == 0 and tm.state[0] == "paused", "trinketmenu: Pause Queue keeps the worn trinket")

    -- the queue window
    local errs = 0; for _ in pairs(mock.errors) do errs = errs + 1 end
    step("trinketmenu: queue window", function() tm:OpenQueue(0) end)
    local after = 0; for _ in pairs(mock.errors) do after = after + 1 end
    check(G.pfTrinketMenuQueue and G.pfTrinketMenuQueue:IsShown() and after == errs, "trinketmenu: the queue window opens")
    do
      local w = G.pfTrinketMenuQueue
      local strata = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
      check(strata[w:GetFrameStrata()] > strata[G.pfUI.gui:GetFrameStrata()], "trinketmenu: the queue window opens above pfUI's settings")
      -- the lines under the list: list, Priority, Pause Queue, Profile label, profile box, top to bottom without overlap
      local order = { w.list, w.priority, w.keep, w.profile.label, w.profile }
      local ok = true
      for i = 1, #order - 1 do
        local lo, hi = order[i]:GetBottom(), order[i + 1]:GetTop()
        if not lo or not hi or hi > lo + .5 then ok = false end
      end
      check(ok, "trinketmenu: the queue window's lines under the list do not overlap")
    end
    G.pfTrinketMenuQueue:Hide()

    db.sort[0], db.enabled[0], db.stats[1001], db.stats[2001] = {}, nil, nil, nil
    for k, v in pairs(saved) do G[k] = v end
    tm.combatQueue[0], tm.combatQueue[1] = nil, nil
    tm.menu:Hide()
  end
end

-- ---------------------------------------------------------------- auto marker (AutoMarker)
do
  local am = G.pfUI.automarker
  check(am and am.Command and am.MarkPack, "automarker: module loaded")
  if am and am.Command then
    -- a few mobs the client can point at: the target and two nameplates
    local mobs = {
      target = { guid = "Creature-0-1-0-1-100-0000000003", name = "Ogre", mark = 8 },
      nameplate1 = { guid = "Creature-0-1-0-1-100-0000000002", name = "Ogre", mark = 7 },
      nameplate2 = { guid = "Creature-0-1-0-1-101-0000000001", name = "Ogre Mage" },
    }
    local saved = {}
    for _, k in ipairs({ "UnitExists", "UnitGUID", "UnitName", "UnitIsDead", "GetRaidTargetIndex", "SetRaidTarget",
      "GetRealZoneText", "IsInRaid", "UnitIsPlayer", "UnitCanAttack", "UnitAffectingCombat", "IsShiftKeyDown",
      "IsControlKeyDown", "UnitIsGroupLeader", "UnitIsGroupAssistant" }) do saved[k] = G[k] end
    local zone = "Test Zone"
    local set = {}
    G.UnitExists = function(u) return mobs[u] ~= nil end
    G.UnitGUID = function(u) return mobs[u] and mobs[u].guid end
    G.UnitName = function(u) return mobs[u] and mobs[u].name end
    G.UnitIsDead = function() return false end
    G.GetRaidTargetIndex = function(u) return mobs[u] and mobs[u].mark end
    G.SetRaidTarget = function(u, m) table.insert(set, { u, m }); if mobs[u] then mobs[u].mark = m ~= 0 and m or nil end end
    G.GetRealZoneText = function() return zone end
    G.IsInRaid = function() return false end
    G.UnitIsPlayer = function() return false end
    G.UnitCanAttack = function() return true end
    G.UnitAffectingCombat = function() return true end

    -- a pack from two marked mobs
    step("automarker: /am set and add", function()
      am.Command("set ogres")
      am.Command("add")
      local t = mobs.target; mobs.target = mobs.nameplate1; am.Command("add"); mobs.target = t
    end)
    local pack = am.db.packs[zone] and am.db.packs[zone].ogres
    -- (mobs kept by creature ID and spawn number: the instance part of a 1.14 GUID changes every run)
    check(pack and pack["100:3"] == 8 and pack["100:2"] == 7, "automarker: the pack keeps each mob's mark, by creature and spawn")
    -- marks gone: marking the pack puts them back through the target and the nameplate
    mobs.target.mark, mobs.nameplate1.mark = nil, nil
    set = {}
    step("automarker: mark the pack", function() am.Command("mark") end)
    check(mobs.target.mark == 8 and mobs.nameplate1.mark == 7 and not mobs.nameplate2.mark,
      "automarker: the pack is marked again (only its mobs)")
    -- Shift+Ctrl over one of its mobs
    mobs.target.mark, mobs.nameplate1.mark = nil, nil
    mobs.mouseover = mobs.nameplate1
    G.IsShiftKeyDown, G.IsControlKeyDown = function() return true end, function() return true end
    step("automarker: Shift+Ctrl over a mob", function() mock.FireEvent("UPDATE_MOUSEOVER_UNIT") end)
    G.IsShiftKeyDown, G.IsControlKeyDown = saved.IsShiftKeyDown, saved.IsControlKeyDown
    mobs.mouseover = nil
    check(mobs.target.mark == 8 and mobs.nameplate1.mark == 7, "automarker: Shift+Ctrl over a mob marks its pack")
    -- clear marks: every mark onto the player and off
    set = {}
    step("automarker: clear marks", function() am.Command("clearmarks") end)
    check(#set == 9 and set[1][1] == "player" and set[9][2] == 0, "automarker: clear marks takes all eight off")
    -- mark by name: skull first, then the next free mark
    mobs.target.mark, mobs.nameplate1.mark = nil, nil
    step("automarker: markname", function() am.Command("markname ogre") end)
    local marks = { mobs.target.mark, mobs.nameplate1.mark }
    table.sort(marks)
    check(marks[1] == 7 and marks[2] == 8 and not mobs.nameplate2.mark, "automarker: markname marks every Ogre, skull first")
    -- in a raid without lead or assist nothing is marked
    G.IsInRaid = function() return true end
    G.UnitIsGroupLeader, G.UnitIsGroupAssistant = function() return false end, function() return false end
    mobs.target.mark = nil
    set = {}
    step("automarker: raid member", function() am.Command("mark") end)
    check(#set == 0, "automarker: a raid member without lead or assist sets no marks")
    G.IsInRaid = function() return false end
    -- AutoMarker's own Turtle WoW packs: the Orgrimmar dummies (0xF13000C55326FDD0 = creature 50515,
    -- spawn 0x26FDD0) in the 1.14 GUID form
    zone = "Orgrimmar"
    mobs = {
      target = { guid = "Creature-0-5000-1-100-50515-000026FDD0", name = "Dummy" },
      nameplate1 = { guid = "Creature-0-5000-1-100-50514-000026FDCE", name = "Dummy" },
    }
    step("automarker: AutoMarker's pack", function() am.Command("mark") end)
    check(mobs.target.mark == 8 and mobs.nameplate1.mark == 6, "automarker: AutoMarker's Turtle WoW packs mark by creature and spawn")
    -- Razuvious' four understudies get AutoMarker's marks in GUID order once all four are seen
    zone = "Naxxramas"
    mobs = {}
    for i = 1, 4 do
      mobs["nameplate" .. i] = { guid = "Creature-0-1-0-1-16803-000000000" .. i, name = "Deathknight Understudy" }
    end
    step("automarker: understudies come", function()
      for i = 1, 4 do mock.FireEvent("NAME_PLATE_UNIT_ADDED", "nameplate" .. i) end
    end)
    -- (GUIDs from high to low take 2, 4, 1, 3)
    check(mobs.nameplate4.mark == 2 and mobs.nameplate3.mark == 4 and mobs.nameplate2.mark == 1 and mobs.nameplate1.mark == 3,
      ("automarker: Razuvious' understudies marked 2, 4, 1, 3 (%s %s %s %s)"):format(tostring(mobs.nameplate4.mark),
        tostring(mobs.nameplate3.mark), tostring(mobs.nameplate2.mark), tostring(mobs.nameplate1.mark)))

    am.db.packs["Test Zone"], am.db.order["Test Zone"] = nil, nil
    for k, v in pairs(saved) do G[k] = v end
  end
end

-- ---------------------------------------------------------------- outfits (Outfitter)
do
  local of = G.pfUI.outfitter
  check(of and of.Wear and of.Special and of.Special("Riding") and of.Special("Boss"), "outfitter: module and special outfits loaded")
  if of and of.Wear then
    local link = function(id) return "|cffa335ee|Hitem:" .. id .. ":0:0:0|h[I" .. id .. "]|h|r" end
    local worn = { [10] = link(10), [16] = link(16), [1] = link(1) }
    local bags = { ["0:1"] = link(110), ["0:2"] = link(116), ["0:3"] = link(210) }
    local saved = {}
    for _, k in ipairs({ "GetInventoryItemLink", "GetContainerItemLink", "PickupContainerItem", "PickupInventoryItem",
      "EquipCursorItem", "ClearCursor", "CursorHasItem", "InCombatLockdown", "UnitAffectingCombat", "IsMounted",
      "UnitLevel", "UnitExists", "UnitIsDead", "UnitIsPlayer", "UnitCreatureType", "UnitName", "GetContainerNumSlots",
      "EquipItemByName", "IsInventoryItemLocked", "GetContainerItemInfo" }) do saved[k] = G[k] end
    local cursor
    -- (the game's EquipItemByName: from the bags or another slot; the item stays locked, greyed,
    -- until the game has moved it: here until the test lets ITEM_LOCK_CHANGED come)
    local locked, equips = false, 0
    G.IsInventoryItemLocked = function() return locked end
    G.GetContainerItemInfo = function() return nil, nil, locked end
    G.EquipItemByName = function(l, slot)
      if locked then error("EquipItemByName while an item is still locked") end
      equips = equips + 1
      local id = tonumber(tostring(l):match("item:(%d+)"))
      for k, v in pairs(bags) do
        if tonumber(v:match("item:(%d+)")) == id then
          bags[k] = worn[slot]; worn[slot] = v; locked = true; return
        end
      end
      for other, v in pairs(worn) do
        if other ~= slot and tonumber(v:match("item:(%d+)")) == id then
          worn[slot], worn[other] = v, worn[slot]; locked = true; return
        end
      end
    end
    -- the game finishing each move in turn
    local function settle()
      for _ = 1, 25 do
        if locked then locked = false; mock.FireEvent("ITEM_LOCK_CHANGED") else mock.Tick(1, .5) end
      end
    end
    G.GetInventoryItemLink = function(unit, slot) return worn[slot] end
    G.GetContainerNumSlots = function(bag) return bag == 0 and 16 or 0 end
    G.GetContainerItemLink = function(bag, slot) return bags[bag .. ":" .. slot] end
    G.PickupContainerItem = function(bag, slot)
      local k = bag .. ":" .. slot
      if cursor then bags[k], cursor = cursor, bags[k] else cursor, bags[k] = bags[k], nil end
    end
    G.EquipCursorItem = function(slot)
      local old = worn[slot]; worn[slot] = cursor; cursor = nil
      if old then for k = 1, 16 do if not bags["0:" .. k] then bags["0:" .. k] = old break end end end
    end
    G.PickupInventoryItem = function(slot)
      if cursor then local old = worn[slot]; worn[slot] = cursor; cursor = old else cursor, worn[slot] = worn[slot], nil end
    end
    G.ClearCursor = function() cursor = nil end
    G.CursorHasItem = function() return cursor ~= nil end
    G.InCombatLockdown = function() return false end
    G.UnitAffectingCombat = function() return false end
    G.IsMounted = function() return false end

    -- two outfits: "Old" (what is worn) and "New" (gloves 110, weapon 116)
    step("outfitter: new outfits", function()
      of.New("Old")
      local o = of.New("New")
      o.items = { [10] = link(110), [16] = link(116) }
    end)
    local old = of.Find("Old")
    check(old and old.items[10] == link(10) and old.items[1] == link(1), "outfitter: a new outfit starts from what is worn")
    step("outfitter: wear New", function() of.Wear("New"); settle() end)
    check(worn[10] == link(110) and worn[16] == link(116), "outfitter: wearing an outfit takes its items from the bags")
    check(equips == 2, "outfitter: one move at a time, each after the game finished the one before (" .. equips .. " moves)")

    -- in combat the weapon changes, the gloves wait for the end of combat
    G.InCombatLockdown = function() return true end
    G.UnitAffectingCombat = function() return true end
    step("outfitter: wear Old in combat", function() of.Wear("Old"); settle() end)
    check(worn[16] == link(16) and worn[10] == link(110), "outfitter: in combat only the weapon changes")
    G.InCombatLockdown = function() return false end
    G.UnitAffectingCombat = function() return false end
    step("outfitter: combat ends", function() mock.FireEvent("PLAYER_REGEN_ENABLED"); settle() end)
    check(worn[10] == link(10), "outfitter: the gloves follow when combat ends")

    -- the riding outfit: gloves 210 while mounted, the old ones back afterwards
    local riding = of.Special("Riding")
    riding.items = { [10] = link(210) }
    G.pfUI_config.outfitter.auto = "1"
    G.IsMounted = function() return true end
    step("outfitter: mount", function() of.Apply(); settle() end)
    check(worn[10] == link(210), "outfitter: mounted, the riding gloves go on")
    G.IsMounted = function() return false end
    step("outfitter: dismount", function() of.Apply(); settle() end)
    check(worn[10] == link(10), "outfitter: off the mount the gloves worn before come back")
    riding.items = {}

    -- the target: a boss (level ??) applies the boss outfit
    G.UnitExists = function(u) return u == "target" or saved.UnitExists(u) end
    G.UnitIsDead = function() return false end
    G.UnitIsPlayer = function(u) if u == "target" then return false end return saved.UnitIsPlayer(u) end
    G.UnitLevel = function(u) if u == "target" then return -1 end return saved.UnitLevel(u) end
    G.UnitName = function(u) if u == "target" then return "Ragnaros" end return saved.UnitName(u) end
    step("outfitter: target a boss", function() mock.FireEvent("PLAYER_TARGET_CHANGED") end)
    check(of.ActiveSpecials().Boss and of.ActiveSpecials().Lvl63 and not of.ActiveSpecials().Trash,
      "outfitter: a boss target applies the Boss and Level 63 outfits")

    -- Outfitter's window right of the character window (the stats panel stays), the 1.12 flow
    local errs = 0; for _ in pairs(mock.errors) do errs = errs + 1 end
    step("outfitter: open the window", function()
      G.CharacterFrame:Hide(); G.CharacterFrame:Show(); G.PaperDollFrame:Show(); of.toggle:Click()
    end)
    check(of.panel:IsVisible() and of.toggle:IsVisible(), "outfitter: Outfitter's button opens its window")
    if G.pfUI.charpanel and G.pfUI.charpanel.panel and G.pfUI_config.charpanel.stats == "1" then
      local stats = G.pfUI.charpanel.panel
      check(stats:IsShown() and of.panel:GetLeft() >= stats:GetRight() - .5, "outfitter: the window docks right of the stats panel, which stays")
    end
    local tc, sc = of.toggle:GetCenter(), G.CharacterHandsSlot:GetCenter()
    local pb, cb = rawget(of.panel, "backdrop"), rawget(G.CharacterFrame, "backdrop")
    if pb and cb then
      check(math.abs(pb:GetTop() - cb:GetTop()) < .5 and math.abs(pb:GetBottom() - cb:GetBottom()) < .5,
        ("outfitter: its border meets the character window's border top and bottom (%s/%s, %s/%s)"):format(
          tostring(pb:GetTop()), tostring(cb:GetTop()), tostring(pb:GetBottom()), tostring(cb:GetBottom())))
    end
    check(of.toggle:GetBottom() >= G.CharacterHandsSlot:GetTop() - .5 and tc and sc and math.abs(tc - sc) < .5,
      "outfitter: its button sits centred over the right slot column")
    -- New Outfit -> name -> Create Empty Outfit -> Okay: selected, its slot ticks on the character
    step("outfitter: New Outfit dialog", function()
      of.newButton:Click()
      of.nameBox:SetText("Dialog Set")
      of.using:Click()
      of.menu.items[2]:Click()
      of.dialog.okay:Click()
    end)
    local made = of.Find("Dialog Set")
    check(made and made.kind == "partial" and not next(made.items) and not of.dialog:IsShown(),
      "outfitter: the New Outfit dialog makes an outfit (Create Empty Outfit: mix-n-match) and closes")
    check(of.ticks[10] and of.ticks[10]:IsShown() and not of.ticks[10]:GetChecked() and of.enableAll:IsShown(),
      "outfitter: the new outfit is selected: slot ticks and Enable all / none on the character")
    step("outfitter: tick the gloves", function() of.ticks[10]:Click() end)
    check(made.items[10] == worn[10] and of.ticks[10]:GetChecked(), "outfitter: a slot tick takes the item worn there")
    step("outfitter: Enable all", function() of.enableAll:Click() end)
    check(made.kind == "complete", "outfitter: with every slot ticked it is a complete wardrobe")
    step("outfitter: Enable none", function() of.enableNone:Click() end)
    check(not next(made.items) and made.kind == "partial", "outfitter: Enable none clears the slots")
    made.items = { [10] = link(110) }
    step("outfitter: list refreshed", function() of.Refresh() end)
    local rowFound
    for _, r in ipairs(of.rows or {}) do if r.outfit == made and r:IsShown() then rowFound = r end end
    check(rowFound and rowFound.lit:IsShown(), "outfitter: the outfit has a row in Mix-n-match, lit while selected")
    if rowFound then
      -- a click on the outfit's name: as its tick, worn and selected; again: taken off, unselected
      step("outfitter: click the outfit's name", function() rowFound:Click(); settle() end)
      check(worn[10] == link(110) and G.pfUI_outfitter.worn["Dialog Set"] and of.ticks[10]:IsShown() and rowFound.lit:IsShown(),
        "outfitter: a click on the outfit's name wears it and selects it (slot ticks shown)")
      step("outfitter: click the name again", function() rowFound:Click(); settle() end)
      check(not G.pfUI_outfitter.worn["Dialog Set"] and not of.ticks[10]:IsShown(), "outfitter: a second click takes it off and unselects it")
      step("outfitter: wear by its tick", function() rowFound.check:Click(); settle() end)
      check(worn[10] == link(110) and G.pfUI_outfitter.worn["Dialog Set"], "outfitter: the row's tick wears the outfit")
      -- gear changed by hand while the outfit is selected and worn goes into it (as Outfitter)
      step("outfitter: select the worn outfit", function() rowFound:GetScript("OnClick")(rowFound) ; settle() end)
      if not of.ticks[10]:IsShown() then step("outfitter: select again", function() rowFound:Click(); settle() end) end
      step("outfitter: change the gloves by hand", function() bags["0:14"] = worn[10]; worn[10] = link(10); mock.FireEvent("UNIT_INVENTORY_CHANGED", "player") end)
      check(made.items[10] == link(10), "outfitter: a hand change goes into the selected worn outfit")
      made.items[10] = link(110)
      -- undressed by hand with the window closed: the outfit is no longer ticked, and one click
      -- puts it on again (reported: the first click only took the stale tick off)
      step("outfitter: wear it, close the window", function() G.pfUI_outfitter.worn["Dialog Set"] = nil; of.Wear("Dialog Set"); settle(); of.panel:Hide() end)
      step("outfitter: take the gloves off by hand", function() bags["0:15"] = worn[10]; worn[10] = nil; mock.FireEvent("UNIT_INVENTORY_CHANGED", "player") end)
      check(not G.pfUI_outfitter.worn["Dialog Set"], "outfitter: an outfit taken off by hand is no longer ticked")
      step("outfitter: open, one click on it", function()
        of.panel:Show(); of.Refresh()
        for _, r in ipairs(of.rows) do if r:IsShown() and r.outfit == made then rowFound = r end end
        rowFound:Click(); settle()
      end)
      check(G.pfUI_outfitter.worn["Dialog Set"] and worn[10] == link(110), "outfitter: one click puts it on again")
      step("outfitter: the row's menu", function() rowFound.arrow:Click() end)
      check(of.menu:IsShown() and of.menu.items[1]:IsShown(), "outfitter: the arrow opens the outfit's menu")
      -- Key Binding > Outfit 3, then the binding wears it
      local keyEntry
      for _, b in ipairs(of.menu.items) do if b:IsShown() and b.text:GetText() == "Key Binding" then keyEntry = b end end
      check(keyEntry and keyEntry.entry and keyEntry.entry.sub, "outfitter: the menu has Key Binding with Outfit 1 to 10")
      if keyEntry then
        step("outfitter: Key Binding > Outfit 3", function()
          keyEntry:GetScript("OnEnter")(keyEntry)
          of.submenu.items[3]:Click()
        end)
        check(made.binding == 3 and of.submenu.items[3]:IsVisible() == false, "outfitter: an outfit takes a key binding from its menu")
        G.pfUI_outfitter.worn["Dialog Set"] = nil
        step("outfitter: the Outfit 3 key", function() of.WearIndex(3); settle() end)
        check(G.pfUI_outfitter.worn["Dialog Set"], "outfitter: the key wears the outfit given it")
        step("outfitter: the menu again", function() rowFound.arrow:Click() end)
      end
      local bankEntry
      for _, b in ipairs(of.menu.items) do if b:IsShown() and b.text:GetText() == "Deposit all items to bank" then bankEntry = b end end
      check(bankEntry and bankEntry.entry.disabled, "outfitter: the bank entries are there, greyed with the bank closed")
      step("outfitter: Accessories from the menu", function()
        for _, b in ipairs(of.menu.items) do if b:IsShown() and b.text:GetText() == "Accessories" then b:Click() end end
      end)
      check(made.accessory and not of.menu:IsShown(), "outfitter: the menu moves it to Accessories")
      step("outfitter: fold Accessories", function() of.headers[3]:Click() end)
      local shown = false
      for _, r in ipairs(of.rows) do if r:IsShown() and r.outfit == made then shown = true end end
      check(not shown, "outfitter: a group's header folds it away")
      step("outfitter: unfold", function() of.headers[3]:Click() end)
    end
    -- the outfit button on screen: a click lists the outfits, picking one wears it
    if of.display and of.display.Click then
      G.pfUI_outfitter.worn["Dialog Set"] = nil
      step("outfitter: the button on screen", function() of.display:Update(); of.display:Click() end)
      local entry
      for _, b in ipairs(of.menu.items) do if b:IsShown() and b.text:GetText() == "Dialog Set" then entry = b end end
      check(of.display:IsShown() and of.menu:IsShown() and entry, "outfitter: the button on screen lists the outfits")
      check(G.pfUI.movables and G.pfUI.movables["pfOutfitterDisplay"] == of.display, "outfitter: the button on screen moves in unlock mode")
      if entry then
        step("outfitter: wear from the button", function() entry:Click(); settle() end)
        check(G.pfUI_outfitter.worn["Dialog Set"] and of.display.text:GetText():find("Dialog Set", 1, true),
          "outfitter: an outfit picked from the button is worn and shown on it")
      end
    end
    of.Delete(made)
    -- Optimize for: the stats read from tooltip lines
    local agi = of.STATS[1][2][1]
    local heal
    for _, st in ipairs(of.STATS[3][2]) do if st.key == "HEAL" then heal = st end end
    check(of.StatValue({ "+12 agility", "+5 stamina" }, agi) == 12
      and of.StatValue({ "equip: increases damage and healing done by magical spells and effects by up to 20.",
        "equip: increases healing done by spells and effects by up to 44." }, heal) == 64,
      "outfitter: Optimize for reads the stat from the item's lines")
    local after = 0; for _ in pairs(mock.errors) do after = after + 1 end
    check(after == errs, "outfitter: no error with the window open")
    -- the name stays over the character with the side panels open
    local nameX = G.CharacterNameText:GetCenter()
    local modelX = G.CharacterModelFrame and G.CharacterModelFrame:GetCenter()
    check(nameX and modelX and math.abs(nameX - modelX) < 12, "character: the name is centred over the character with the side panel open")
    step("outfitter: close", function() of.panel.close:Click(); G.CharacterFrame:Hide() end)
    check(not of.ticks[10]:IsShown(), "outfitter: closing the window hides the slot ticks")
    check(not G.pfUI.equipmentmanager, "outfitter: the equipment manager stands down")

    for k, v in pairs(saved) do G[k] = v end
    of.Delete(of.Find("Old")); of.Delete(of.Find("New"))
    G.pfUI_outfitter.worn = {}
    G.pfUI_outfitter.restore = {}
  end
end

-- ---------------------------------------------------------------- Turtle WoW content (RavenCraft, CapyCraft, Turtle WoW)
do
  local api = G.pfUI.api
  local setting = G.pfUI_config.global.turtle
  G.pfUI_config.global.turtle = "1"
  check(api.IsTurtleServer() == true, "turtle: 'always' says Turtle WoW content")
  G.pfUI_config.global.turtle = "0"
  check(api.IsTurtleServer() == false, "turtle: 'never' says none")
  local realm = G.GetRealmName
  G.GetRealmName = function() return "RavenCraft" end
  G.pfUI_config.global.turtle = "auto"
  check(api.IsTurtleServer() == true, "turtle: automatic knows RavenCraft by its name")
  G.GetRealmName = realm
  -- the character panel's boss miss: Turtle WoW's formula (5% - 0.2% per skill point - hit) on Turtle
  local cp = G.pfUI.charpanel
  if cp and cp.MissChance then
    local hit = G.GetHitModifier
    G.GetHitModifier = function() return 0 end
    -- (skill 310: Turtle WoW 5 + 5 x 0.2 = 6%, the 1.12 game 5 + 5 x 0.1 = 5.5%)
    G.pfUI_config.global.turtle = "1"
    local turtle = cp.MissChance(310)
    G.pfUI_config.global.turtle = "0"
    local classic = cp.MissChance(310)
    G.GetHitModifier = hit
    check(math.abs(turtle - 6) < .01 and math.abs(classic - 5.5) < .01,
      ("turtle: boss miss by the server's formula (%.2f / %.2f)"):format(turtle, classic))
    -- a Turtle WoW-only head enchant counts as possible on a Turtle WoW server only
    local data = G.pfUI.charpanel_data
    local turtleOnly
    for _, rule in pairs(data.HeadPermanentEnchants) do if rule[4] then turtleOnly = true end end
    if turtleOnly then
      local item = { itemId = 999001, permanentEnchantId = 0, quality = 4, level = 1, class = 4, subclass = 4, complete = true }
      -- (only the Turtle WoW-only rules are kept for this check)
      local saved = data.HeadPermanentEnchants
      local keep, only = {}, {}
      for k, rule in pairs(saved) do keep[k] = rule; if rule[4] then only[k] = rule end end
      for k in pairs(keep) do if not only[k] then saved[k] = nil end end
      G.pfUI_config.global.turtle = "1"
      local onTurtle = cp.IsMissingEnchant(1, item)
      item.itemId = 999002
      G.pfUI_config.global.turtle = "0"
      local elsewhere = cp.IsMissingEnchant(1, item)
      for k, rule in pairs(keep) do saved[k] = rule end
      check(onTurtle and not elsewhere, "turtle: Turtle WoW's own enchants count on a Turtle WoW server")
    end
  end
  G.pfUI_config.global.turtle = setting
end

-- ---------------------------------------------------------------- inspect: the game's whole way to the window
-- (InspectUnit -> InspectFrame_Show -> NotifyInspect -> INSPECT_READY with the unit's GUID -> ShowUIPanel)
do
  local saved = {}
  for _, k in ipairs({ "CanInspect", "UnitGUID", "UnitExists", "UnitIsPlayer", "UnitRace", "UnitSex", "UnitName" }) do saved[k] = G[k] end
  G.CanInspect = function() return true end
  G.UnitExists = function(u) return u == "target" or saved.UnitExists(u) end
  G.UnitGUID = function(u) if u == "target" then return "Player-1-0000ABCD" end return saved.UnitGUID(u) end
  G.UnitIsPlayer = function(u) return u == "target" or saved.UnitIsPlayer(u) end
  G.UnitRace = function(u) if u == "target" then return "Night Elf", "NightElf", 4 end return saved.UnitRace(u) end
  G.UnitSex = function(u) if u == "target" then return 3 end return saved.UnitSex(u) end
  G.UnitName = function(u) if u == "target" then return "Elfie" end return saved.UnitName(u) end
  local errs = {}; for k in pairs(mock.errors) do errs[k] = true end
  step("inspect: InspectUnit(target)", function() G.InspectUnit("target") end)
  step("inspect: the server answers", function() mock.FireEvent("INSPECT_READY", "Player-1-0000ABCD") end)
  local new = {}
  for k, e in pairs(mock.errors) do if not errs[k] then table.insert(new, tostring(k):sub(1, 200)) end end
  check(G.InspectFrame and G.InspectFrame:IsShown(), "inspect: the window opens for a night elf target (" .. table.concat(new, " | ") .. ")")
  check(#new == 0, "inspect: no error on the way (" .. table.concat(new, " | ") .. ")")
  if G.InspectFrame then G.HideUIPanel(G.InspectFrame) end
  -- the trace (/pfcompat inspect) kept each step
  local trace = G.pfUI_Compat114 and G.pfUI_Compat114.inspectTrace or {}
  local text = table.concat(trace, "\n")
  check(text:find("InspectUnit target", 1, true) and text:find("INSPECT_READY Player-1-0000ABCD", 1, true) and text:find("window shown", 1, true),
    "inspect: the trace records the steps")
  -- the server answers for someone else: after three seconds one chat line points to the trace
  local said
  local add = G.DEFAULT_CHAT_FRAME.AddMessage
  G.DEFAULT_CHAT_FRAME.AddMessage = function(self, msg, ...) if tostring(msg):find("/pfcompat inspect", 1, true) then said = true end return add(self, msg, ...) end
  step("inspect: an answer for another player", function()
    G.InspectUnit("target")
    mock.FireEvent("INSPECT_READY", "Player-1-0000FFFF")
  end)
  mock.Tick(35, .1)
  G.DEFAULT_CHAT_FRAME.AddMessage = add
  check(said and not G.InspectFrame:IsShown(), "inspect: a window that did not open is reported in chat")
  for k, v in pairs(saved) do G[k] = v end
end

-- ---------------------------------------------------------------- two windows side by side (the game's window manager)
-- the game places a second window (spellbook, talents, ...) right of the character window by the width
-- the window manager knows for it: with pfUI's stats panel beside the window that width covers the
-- panel, and it is the game's own again on the other tabs (the mock cannot place windows itself: its
-- screen has no size, so the width the window manager uses is checked)
do
  local cp = G.pfUI.charpanel
  if cp and cp.panel and G.GetUIPanelWidth then
    G.HideUIPanel(G.CharacterFrame)
    step("windows: open the character window", function() G.ShowUIPanel(G.CharacterFrame); G.PaperDollFrame:Show() end)
    local width = G.GetUIPanelWidth(G.CharacterFrame)
    local need = cp.panel:GetRight() - G.CharacterFrame:GetLeft()
    -- the panel is part of the window: inside its border, which reaches the panel's right edge, at the
    -- window's height
    local bd = G.CharacterFrame.backdrop
    check(math.abs(bd:GetRight() - cp.panel:GetRight()) < 1 and math.abs(bd:GetTop() - cp.panel:GetTop()) < 1
      and math.abs(bd:GetBottom() - cp.panel:GetBottom()) < 1,
      ("windows: the stats panel is inside the character window's border (%.0f / %.0f)"):format(bd:GetRight(), cp.panel:GetRight()))
    check(cp.panel:IsVisible() and width >= need - 1,
      ("windows: the window manager leaves room for the stats panel (%s for %s)"):format(tostring(width), tostring(need)))
    step("windows: another tab", function() G.PaperDollFrame:Hide() end)
    check(G.GetUIPanelWidth(G.CharacterFrame) == G.UIPanelWindows.CharacterFrame.width,
      "windows: without the panel the window has the game's own width again (" .. tostring(G.GetUIPanelWidth(G.CharacterFrame)) .. ")")
    check(math.abs(bd:GetRight() - (G.CharacterFrame:GetRight() - 30)) < 1, "windows: and its border its own size")
    G.HideUIPanel(G.CharacterFrame)
  end
end

-- ---------------------------------------------------------------- build 60 reports
do
  -- the Friends list's Available / Away / Busy menu is hidden (it does nothing on these servers)
  if G.FriendsFrameStatusDropDown then
    step("friends: open", function() G.FriendsFrame:Show() end)
    check(not G.FriendsFrameStatusDropDown:IsVisible(), "friends: the status menu is hidden")
    step("friends: close", function() G.FriendsFrame:Hide() end)
  end
  -- the who list's drop down: no box of its own inside the column header's box
  local who = G.WhoFrameDropDown
  if who and rawget(who, "backdrop") then
    check(who.backdrop:GetAlpha() == 0, "who: the drop down has no box of its own in the header")
  end
  -- the clock: the time centred under the title
  local ticker = G.TimeManagerFrameTicker
  if ticker then
    local p, rel = ticker:GetPoint(1)
    check(p == "TOP" and rel == G.TimeManagerFrame, "clock: the time is centred under the title")
  end
  -- the clock window first opens above the bottom right panel; Show Stopwatch on the alarm line
  local tm = G.TimeManagerFrame
  if tm and G.pfPanelRight and G.TimeManagerStopwatchCheck and G.TimeManagerAlarmEnabledButton then
    step("clock: open", function() tm:Hide(); tm:Show() end)
    local p, rel = tm:GetPoint(1)
    check(p == "BOTTOM" and rel == G.pfPanelRight, "clock: the window first opens centred above the bottom right panel")
    local sw, al = G.TimeManagerStopwatchCheck, G.TimeManagerAlarmEnabledButton
    local _, rel2 = sw:GetPoint(1)
    local gap = al:GetBottom() and sw:GetTop() and (al:GetBottom() - sw:GetTop())
    check(rel2 == al and gap and gap >= -2 and gap < 8,
      ("clock: Show Stopwatch right under Alarm Enabled (%s px apart)"):format(tostring(gap)))
    local tab = G.StopwatchTabFrame
    if tab then
      tab:SetAlpha(0)
      check(tab:GetAlpha() == 1, "clock: the stopwatch's title and close button do not fade")
    end
    step("clock: close", function() tm:Hide() end)
  end
  -- keybind mode: the hovered button lights up
  local hb = G.pfUI.hoverbind
  if hb then
    step("keybind: on", function() hb:Show() end)
    -- (a cover on a shown bar: with every option on the first bar's can be hidden)
    local cover
    for _, f in ipairs(hb.frames or {}) do if f:IsVisible() and f.hl then cover = f break end end
    if cover and cover.hl then
      -- (by the cursor's position, without OnEnter: in the game the covers did not get it)
      local over = true
      cover.IsMouseOver = function() return over end
      step("keybind: cursor over a button", function() mock.Tick(3, .05) end)
      local lit = cover.hl:IsShown()
      over = false
      step("keybind: cursor away", function() mock.Tick(3, .05) end)
      check(lit and not cover.hl:IsShown(), "keybind: the button under the cursor lights up (by position), and goes dark after")
      cover.IsMouseOver = nil
    end
    step("keybind: off", function() hb:Hide() end)
    if G.pfUI.gui then G.pfUI.gui:Hide() end
  end
end

-- the stats panel's scroll bar is above its cards, the cards leave it room
do
  local cp = G.pfUI.charpanel
  local sc = cp and cp.scroll
  if sc and sc.ScrollBar then
    local bar = cp.bar
    check(bar and bar:GetFrameLevel() > sc.Content:GetFrameLevel(), "stats panel: its scroll bar is drawn over the cards")
    if bar then
      sc.Content:SetHeight(1000); cp.UpdateBar()
      check(bar.thumb:IsShown() and bar.thumb:GetHeight() < bar:GetHeight(), "stats panel: the bar shows a thumb when the list is longer than the panel")
      G.CharacterFrame:Show(); G.PaperDollFrame:Show(); cp.panel:Show(); sc.Content:SetHeight(1000)
      sc:SetVerticalScroll(0)
      mock.safecall("stats wheel", mock.RunScript, sc, "OnMouseWheel", -1)
      local at = sc:GetVerticalScroll()
      mock.Tick(1, .016)
      local early = sc:GetVerticalScroll()
      mock.Tick(30, .016)
      local landed = sc:GetVerticalScroll()
      check(at == 0 and early > 0 and early < landed and math.abs(landed - 40) < 1,
        ("stats panel: the wheel glides (%s, %s, %s)"):format(tostring(at), tostring(early), tostring(landed)))
      sc:SetVerticalScroll(0); G.CharacterFrame:Hide()
      if cp.Update then cp.Update() end
    end
    local row, close = cp.resRow, G.CharacterFrameCloseButton
    local last = row and row.icons and row.icons[#row.icons]
    if last and close and close:IsVisible() and last:GetRight() and close:GetLeft() then
      check(last:GetRight() <= close:GetLeft() + .5, ("stats panel: the resistance icons stay left of the close button (%s, %s)"):format(last:GetRight(), close:GetLeft()))
      local first = row.icons[1]
      local card = sc.Content and select(1, sc.Content:GetChildren())
      if card and card:GetLeft() then
        local mid = (first:GetLeft() + last:GetRight()) / 2
        local cmid = (card:GetLeft() + card:GetRight()) / 2
        check(math.abs(mid - cmid) < 1.5, ("stats panel: the resistance icons centred over the cards (%s, %s)"):format(mid, cmid))
      end
    end
  end
end

-- the server's shop (RavenCraft): every card the same pfUI box; the card's own art (its frame, a
-- card-sized background) hidden; a preview the shop draws larger than the card (the Skins page)
-- kept as the shop draws it, also when the shop swaps it in silently
do
  -- (the mock has a ShopFrame of the game's own: the cards go into it, skinned on its OnShow)
  if G.ShopFrame and not G.ShopFrameEntryFrame1 then
    local shop = G.ShopFrame
    shop:Hide()
    local cards = {}
    for i = 1, 8 do
      local e = G.CreateFrame("Frame", "ShopFrameEntryFrame" .. i, shop)
      e:SetSize(140, 200); e:SetPoint("TOPLEFT", shop, "TOPLEFT", 10 + (i - 1) % 4 * 145, -10 - math.floor((i - 1) / 4) * 205)
      local frameArt = e:CreateTexture(nil, "BORDER"); frameArt:SetAllPoints(); frameArt:SetTexture("Interface\\Buttons\\WHITE8X8")
      local bg = e:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetTexture(91103963)
      cards[i] = { e = e, art = frameArt, bg = bg }
    end
    local preview = cards[2].bg
    step("shop: the window opens", function() shop:Show() end)
    mock.Tick(3)
    local e1 = cards[1].e
    local boxed
    for _, k in ipairs({ e1:GetChildren() }) do if k.GetBackdrop and k:GetBackdrop() then boxed = true end end
    check(boxed and not rawget(e1, "backdropInfo"), "shop: the cards are skinned, the box a frame of pfUI's (nothing mixed into the card)")
    check(cards[1].art:GetAlpha() == 0 and cards[1].bg:GetAlpha() == 0 and preview:GetAlpha() == 0,
      "shop: every card loses its own art (frame, card-sized background)")
    step("shop: the Skins page (a preview larger than the card, swapped in)", function()
      preview:ClearAllPoints(); preview:SetSize(199, 199); preview:SetPoint("CENTER")
      getmetatable(preview).__index.SetTexture(preview, 91103933)
    end)
    mock.Tick(3)
    local p1, rel1 = preview:GetPoint(1)
    check(preview:GetAlpha() == 1 and p1 == "CENTER" and math.abs(preview:GetWidth() - 199) < .5,
      "shop: the preview shows as the shop draws it (not moved or cropped)")
    shop:Hide()
  end
end

-- the world map's Kalimdor outline: moved onto Kalimdor's area (stand-in map data); nothing asked of
-- the game that it refuses (build 65: C_Map.GetMapInfoAtPosition raised a usage error)
do
  local fix = G.pfUI.map and G.pfUI.map.FixOutline
  if fix and G.C_Map then
    local CM, saved = G.C_Map, {}
    for _, k in ipairs({ "GetMapInfo", "GetMapRectOnMap", "GetMapInfoAtPosition", "GetMapChildrenInfo" }) do saved[k] = CM[k] end
    -- (the game's map types, as 1.14 has them)
    G.Enum = G.Enum or {}
    G.Enum.UIMapType = G.Enum.UIMapType or { Cosmic = 0, World = 1, Continent = 2, Zone = 3, Dungeon = 4, Micro = 5, Orphan = 6 }
    local world = G.Enum.UIMapType.World
    CM.GetMapInfo = function(id)
      if id == 947 then return { mapID = 947, mapType = world } end
      if id == 1414 then return { mapID = 1414, parentMapID = 947, mapType = 2 } end
    end
    -- (as on RavenCraft: the game's rect for Kalimdor is wrong, its zones' are right; Kalimdor's
    -- true rect here is .1 .. .4 by .1 .. .9)
    CM.GetMapRectOnMap = function(id, top)
      if id == 1414 and top == 947 then return -.186, .634, .068, .888 end
      if id == 1 and top == 1414 then return .2, .6, .1, .5 end
      if id == 1 and top == 947 then return .16, .28, .18, .5 end
    end
    CM.GetMapChildrenInfo = function(id) if id == 1414 then return { { mapID = 1 } } end end
    CM.GetMapInfoAtPosition = function() error("Usage: local info = C_Map.GetMapInfoAtPosition(uiMapID, x, y)") end
    local pin = G.CreateFrame("Frame", nil, G.UIParent)
    pin:SetSize(1000, 500); pin:SetPoint("CENTER")
    rawset(pin, "HighlightTexture", pin:CreateTexture())
    pin.HighlightTexture:SetPoint("TOPLEFT", pin, "TOPLEFT", 0, 0); pin.HighlightTexture:SetSize(300, 400)
    local cursor = { .2, .5 }
    rawset(pin, "GetMap", function() return { GetMapID = function() return 947 end, GetNormalizedCursorPosition = function() return cursor[1], cursor[2] end } end)
    local errs = 0; for _ in pairs(mock.errors) do errs = errs + 1 end
    step("map outline: Kalimdor under the cursor", function() pin.HighlightTexture:Show(); fix(pin) end)
    local _, _, _, x, y = pin.HighlightTexture:GetPoint(1)
    local w = pin.HighlightTexture:GetWidth()
    check(math.abs(x - 100) < .5 and math.abs(y + 50) < .5 and math.abs(w - 300) < .5,
      ("map outline: Kalimdor's outline moved onto Kalimdor's true area, worked out from its zones (%s, %s, %s)"):format(tostring(x), tostring(y), tostring(w)))
    cursor = { .7, .5 }
    pin.HighlightTexture:ClearAllPoints(); pin.HighlightTexture:SetPoint("TOPLEFT", pin, "TOPLEFT", 600, -20)
    step("map outline: Eastern Kingdoms under the cursor", function() fix(pin) end)
    local _, _, _, x2 = pin.HighlightTexture:GetPoint(1)
    local after = 0; for _ in pairs(mock.errors) do after = after + 1 end
    check(x2 == 600 and after == errs, "map outline: another continent's outline stays as the game drew it, and no error")
    for k, v in pairs(saved) do CM[k] = v end
    pin:Hide()
  end
end

-- unlock mode: the four nudge buttons show their arrows; the help window is skinned (its skin
-- file was never loaded on 1.14); the friend tooltip has pfUI's box
do
  local dock = G.pfUI.unlock and G.pfUI.unlock.dock
  if dock and dock.left and dock.left.texture then
    local ok = true
    for _, d in ipairs({ "left", "right", "up", "down" }) do
      local t = dock[d] and dock[d].texture
      if not t or t:GetAlpha() < 1 then ok = false end
    end
    check(ok, "unlock: the nudge buttons show their arrows")
  end
  if G.HelpFrame then
    local f = G.HelpFrame
    local art = true
    for _, k in ipairs({ "NineSlice", "Bg", "TitleBg", "TopTileStreaks" }) do
      local r = rawget(f, k); if r and r.GetAlpha and r:GetAlpha() > 0 then art = false end
    end
    check(rawget(f, "backdrop") and art, "help: the help window has pfUI's box and none of Blizzard's frame")
  end
  if G.FriendsTooltip then check(rawget(G.FriendsTooltip, "backdrop"), "friends: the friend tooltip has pfUI's box") end
end

-- unlock mode: opened by its key binding / /unlock; a move undone and redone
do
  local u = G.pfUI.unlock
  local f = G.pfOutfitterDisplay or (G.pfUI.movables and next(G.pfUI.movables) and G[next(G.pfUI.movables)])
  if u and u.Toggle and u.Undo and f and f:GetName() then
    local name = f:GetName()
    step("unlock: /unlock", function() G.SlashCmdList.PFUNLOCK("") end)
    check(u:IsShown(), "unlock: /unlock (and its key binding) opens unlock mode")
    local before = G.pfUI_config.position[name] and G.pfUI_config.position[name].xpos
    step("unlock: move a frame", function()
      f:ClearAllPoints(); f:SetPoint("TOPLEFT", G.UIParent, "TOPLEFT", 321, -123)
      G.pfUI.api.SaveMovable(f); mock.Tick(3, .3)
    end)
    local moved = G.pfUI_config.position[name].xpos
    step("unlock: Ctrl+Z", function() u:Undo() end)
    local undone = G.pfUI_config.position[name] and G.pfUI_config.position[name].xpos
    step("unlock: Ctrl+Y", function() u:Redo() end)
    local redone = G.pfUI_config.position[name] and G.pfUI_config.position[name].xpos
    check(moved == 321 and undone == before and redone == 321,
      ("unlock: a move is undone and redone (%s, %s, %s, %s)"):format(tostring(before), tostring(moved), tostring(undone), tostring(redone)))
    -- (closed with Escape: the game hides it)
    step("unlock: undo back, close", function() u:Undo(); u:Hide() end)
    check(not u:IsShown(), "unlock: the key binding closes it again")
    check(not G.pfUI.gui:IsShown(), "unlock: closed again, it does not open pfUI's settings when it was opened by its key")
  end
end

-- the heal preview at full health: shown past the bar by "Display Overheal", gone at 0%, right away
do
  local f = G.pfUI.uf and G.pfUI.uf.player
  local lp = G.pfUI.api.libpredict
  if f and f.incHeal and lp and lp.UnitGetIncomingHeals and G.pfUI.uf.RefreshIncomingHeal then
    local real, perc = lp.UnitGetIncomingHeals, f.config.overhealperc
    lp.UnitGetIncomingHeals = function() return 40 end
    f.config.overhealperc = "20"
    step("overheal: 20%", function() G.pfUI.uf:RefreshIncomingHeal(f) end)
    local shown = f.incHeal:IsShown()
    f.config.overhealperc = "0"
    step("overheal: 0%", function() G.pfUI.uf:RefreshIncomingHeal(f) end)
    check(shown and not f.incHeal:IsShown(), "unit frames: Display Overheal 0% takes the preview past a full bar away at once")
    lp.UnitGetIncomingHeals, f.config.overhealperc = real, perc
    G.pfUI.uf:RefreshIncomingHeal(f)
  end
end

-- chat history: a line sent from one chat box is in every chat box's history and kept for later
do
  local b1, b2 = G.ChatFrame1EditBox, G.ChatFrame2EditBox
  if b1 and b2 and G.ChatEdit_AddHistory and G.pfUI_cache and G.pfUI_cache.chathistory then
    step("chat history: send a line", function()
      b1:SetAttribute("chatType", "SAY"); b1:SetText("hello there")
      G.ChatEdit_AddHistory(b1)
    end)
    local h2 = mock.History(b2)
    local kept = G.pfUI_cache.chathistory
    check(h2[#h2] == "/s hello there" and kept[#kept] == "/s hello there",
      ("chat history: a line sent in one box is in the others and kept (%s, %s)"):format(tostring(h2[#h2]), tostring(kept[#kept])))
    -- a slash command: the game adds it to the box itself, by another route
    step("chat history: a slash command", function() b1:AddHistoryLine("/pfcompat inspect") end)
    local h3 = mock.History(b2)
    check(h3[#h3] == "/pfcompat inspect" and kept[#kept] == "/pfcompat inspect", "chat history: slash commands are kept and shared too")
    b1:SetText("")
  end
end

-- the sell price on a mail attachment's tooltip: 1.14's GetSendMailItemLink needs the slot
do
  local saved1, saved2 = G.GetSendMailItemLink, G.GetSendMailItem
  G.GetSendMailItemLink = function(i)
    if type(i) ~= "number" then error("Usage: GetSendMailItemLink(sendMailIndex)") end
    return "|cffffffff|Hitem:2593:0:0:0|h[Water]|h|r"
  end
  G.GetSendMailItem = function(i) return "Water", 2593, 132794, 2, 1, true end
  local errs = 0; for _ in pairs(mock.errors) do errs = errs + 1 end
  step("mail: attachment tooltip", function()
    G.GameTooltip:SetOwner(G.UIParent, "ANCHOR_NONE"); G.GameTooltip:SetSendMailItem(1); G.GameTooltip:Hide()
  end)
  local after = 0; for _ in pairs(mock.errors) do after = after + 1 end
  check(after == errs, "mail: an attachment's tooltip raises no error (sell price)")
  G.GetSendMailItemLink, G.GetSendMailItem = saved1, saved2
end

-- the gold / bag space fields of the panel: a click opens the bags, another closes them
do
  local toggle = G.pfUI.panel and G.pfUI.panel.ToggleBags
  local right = G.pfUI.bag and G.pfUI.bag.right
  if toggle and right then
    step("panel: bags closed", function() G.CloseAllBags() end)
    step("panel: gold click", function() toggle() end)
    local open = right:IsShown()
    step("panel: gold click again", function() toggle() end)
    check(open and not right:IsShown(), "panel: clicking the gold opens the bags, again closes them")
  end
end

-- the who list (a row list) glides with the wheel too
do
  local sf, bar = G.WhoListScrollFrame, G.WhoListScrollFrameScrollBar
  if sf and bar then
    step("who: open", function() G.FriendsFrame:Show(); if G.WhoFrame then G.WhoFrame:Show() end end)
    -- (fifty results, so the list has rows to scroll: the list update sets the range from them)
    local count, info = G.C_FriendList.GetNumWhoResults, G.C_FriendList.GetWhoInfo
    G.C_FriendList.GetNumWhoResults = function() return 50, 50 end
    G.C_FriendList.GetWhoInfo = function(i) return { fullName = "Who" .. i, level = 60, area = "Zone", classStr = "Mage", raceStr = "Human", filename = "MAGE" } end
    if G.WhoList_Update then mock.safecall("who list", G.WhoList_Update) end
    bar:SetValue(0)
    mock.Tick(1)
    mock.safecall("who wheel", mock.RunScript, sf, "OnMouseWheel", -1)
    local at = bar:GetValue()
    mock.Tick(1, .016)
    local early = bar:GetValue()
    mock.Tick(30, .016)
    local landed = bar:GetValue()
    check(sf:IsVisible() and at == 0 and early > 0 and early < landed,
      ("who: the list glides with the wheel (%s, %s, %s)"):format(tostring(at), tostring(early), tostring(landed)))
    -- to the very start and end (a row list's bar snaps to whole rows: the glide stalled short)
    for _ = 1, 30 do mock.safecall("who wheel down", mock.RunScript, sf, "OnMouseWheel", -1); mock.Tick(3, .016) end
    mock.Tick(40, .016)
    local _, high = bar:GetMinMaxValues()
    local atEnd = bar:GetValue()
    for _ = 1, 30 do mock.safecall("who wheel up", mock.RunScript, sf, "OnMouseWheel", 1); mock.Tick(3, .016) end
    mock.Tick(40, .016)
    check(high and high > 0 and math.abs(atEnd - high) < .5 and bar:GetValue() == 0,
      ("who: the wheel reaches the list's end and its start (%s of %s, then %s)"):format(tostring(atEnd), tostring(high), tostring(bar:GetValue())))
    bar:SetValue(0)
    G.C_FriendList.GetNumWhoResults, G.C_FriendList.GetWhoInfo = count, info
    step("who: close", function() G.FriendsFrame:Hide() end)
  end
end

-- the friends list with friends (1.14's pooled rows): one online, one offline; 1.12's text and the
-- Remove Friend / Group Invite buttons
do
  local CF = G.C_FriendList
  if CF and G.FriendsList_Update and G.FriendsListFrame then
    local saved = { CF.GetNumFriends, CF.GetNumOnlineFriends, CF.GetFriendInfoByIndex, CF.GetSelectedFriend, CF.RemoveFriendByIndex, G.InviteUnit }
    local friends = {
      { name = "Zenc", connected = true, level = 60, className = "Warlock", classFilename = "WARLOCK", area = "Stormwind City" },
      { name = "Azoran", connected = false, level = 0, className = "", area = "" },
    }
    local removed, invited
    CF.GetNumFriends = function() return #friends end
    CF.GetNumOnlineFriends = function() return 1 end
    CF.GetFriendInfoByIndex = function(i) return friends[i] end
    CF.GetSelectedFriend = function() return 1 end
    CF.RemoveFriendByIndex = function(i) removed = i end
    G.InviteUnit = function(n) invited = n end
    local errs = 0; for _ in pairs(mock.errors) do errs = errs + 1 end
    step("friends: open with friends", function()
      G.FriendsFrame:Show(); G.FriendsListFrame:Show(); G.FriendsList_Update(true)
    end)
    local after = 0; for _ in pairs(mock.errors) do after = after + 1 end
    check(after == errs, "friends: the list with an online and an offline friend raises no error")
    local online, offline
    for _, b in ipairs(G.FriendsFrameFriendsScrollFrame.buttons or {}) do
      local t = b.name and b.name:GetText() or ""
      if t:find("Zenc", 1, true) and t:find(" %- ") then online = t end
      if t:find("Azoran", 1, true) and t:find(" %- ") then offline = t end
    end
    if not (online and offline) then
      local bs = G.FriendsFrameFriendsScrollFrame.buttons or {}
      io.stderr:write("DBGF buttons ", #bs, "\n")
      for i, b in ipairs(bs) do io.stderr:write("DBGF ", i, " ", tostring(b.buttonType), " ", tostring(b.id), " ", tostring(b.name and b.name:GetText()), " shown=", tostring(b:IsShown()), "\n") end
    end
    check(online and offline, "friends: rows read \"Name - Zone\" and \"Name - Offline\" as on 1.12")
    local rm, inv = G.pfFriendsRemoveButton, G.pfFriendsInviteButton
    check(rm and inv and rm:IsVisible() and inv:IsVisible() and rm:GetTop() <= G.FriendsFrameAddFriendButton:GetBottom()
      and G.FriendsFrameFriendsScrollFrame:GetBottom() >= G.FriendsFrameAddFriendButton:GetTop() - .5,
      "friends: Remove Friend and Group Invite under Add Friend / Send Message, the list above them")
    if rm and inv then
      step("friends: remove / invite", function() rm:Click(); inv:Click() end)
      check(removed == 1 and invited == "Zenc", "friends: Remove Friend and Group Invite act on the selected friend")
    end
    CF.GetNumFriends, CF.GetNumOnlineFriends, CF.GetFriendInfoByIndex, CF.GetSelectedFriend, CF.RemoveFriendByIndex, G.InviteUnit = unpack(saved)
    step("friends: close", function() G.FriendsList_Update(true); G.FriendsFrame:Hide() end)
  end
end

-- a slim scroll bar takes the place of the hidden arrows: its track (and so the thumb's travel)
-- spans the whole list, not 16 px short at each end
do
  local sf, bar = G.FriendsFrameIgnoreScrollFrame or G.WhoListScrollFrame, nil
  sf = G.QuestLogListScrollFrame or sf
  bar = sf and G[sf:GetName() .. "ScrollBar"]
  if bar and rawget(bar, "pfSlim") and sf:GetTop() and bar:GetTop() then
    check(math.abs(bar:GetTop() - sf:GetTop()) <= 1 and math.abs(bar:GetBottom() - sf:GetBottom()) <= 1,
      ("scroll bars: the bar spans its list (bar %s..%s, list %s..%s)"):format(bar:GetTop(), bar:GetBottom(), sf:GetTop(), sf:GetBottom()))
  end
end

-- the quest window's scroll track art (QuestScrollFrameTemplate: $parentTop / Middle / Bottom) is gone
do
  local top = G.QuestDetailScrollFrameTop
  if top and G.QuestDetailScrollFrameScrollBar and rawget(G.QuestDetailScrollFrameScrollBar, "pfSlim") then
    check(top:GetAlpha() == 0 and G.QuestDetailScrollFrameBottom:GetAlpha() == 0, "quest: the scroll track's Blizzard art is hidden")
  end
end

-- the character model zooms with the wheel (1.14.2's has no wheel handler of its own)
do
  local model = G.CharacterModelFrame
  if model and model:GetScript("OnMouseWheel") then
    local zoom
    local set = model.SetPortraitZoom
    model.SetPortraitZoom = function(self, z) zoom = z; return set(self, z) end
    step("model: wheel", function() mock.RunScript(model, "OnMouseWheel", 1) end)
    model.SetPortraitZoom = set
    check(zoom and zoom > 0, "model: the character model zooms with the wheel (" .. tostring(zoom) .. ")")
  else
    check(false, "model: the character model has a wheel handler")
  end
end
-- the auction house search row: one height
do
  if G.BrowseName and G.BrowseSearchButton and G.BrowseDropDown and rawget(G.BrowseDropDown, "backdrop") then
    local h = G.BrowseName:GetHeight()
    local box = G.BrowseDropDown.backdrop:GetHeight()
    check(h == G.BrowseSearchButton:GetHeight() and math.abs(box - h) < .5,
      ("auction: the search row has one height (%s, %s, %s)"):format(tostring(h), tostring(G.BrowseSearchButton:GetHeight()), tostring(box)))
  end
end

-- the auction house: room from the screen's left edge (the window manager's offset), the page
-- arrows on the bid line left of "Bid", not under the list's rows
do
  local f = G.AuctionFrame
  if f and G.BrowseNextPageButton and G.BrowseBidText then
    check(f:GetAttribute("UIPanelLayout-xoffset") == 8, "auction: the window manager leaves room from the screen's left edge")
    local _, rel = G.BrowseNextPageButton:GetPoint(1)
    local _, rel2 = G.BrowsePrevPageButton:GetPoint(1)
    local _, rel3 = G.BrowseSearchCountText:GetPoint(1)
    check(rel == G.BrowseButton8 and rel2 == G.BrowseButton8 and rel3 == G.BrowseButton8,
      "auction: Prev, the count and Next on the page line under the list")
  end
end

-- the trinket bar looks like the action bars: their slot background and white glow on mouse-over
do
  local tm = G.pfUI.trinketmenu
  local b = tm and tm.buttons and tm.buttons[0]
  if b and b.glow then
    local bg = G.pfUI_config.bars.slotbg_texture
    G.pfUI_config.bars.slotbg_texture = "eagle"
    step("trinket: background setting", function() G.pfUI.slotbackground.UpdateConfig() end)
    check(rawget(b, "pfSlotBackground") and b.pfSlotBackground:IsShown() and tostring(b.pfSlotBackground:GetTexture()):find("eagle"),
      "trinket: the action bars' slot background")
    -- (not under a box of the button's own: the box is a frame below it, as on the action bars)
    local own = b.GetBackdrop and b:GetBackdrop()
    local box = rawget(b, "backdrop")
    check(not own and box and box:GetFrameLevel() < b:GetFrameLevel(), "trinket: the slot background is not covered by the button's box")
    G.pfUI_config.bars.slotbg_texture = bg
    G.pfUI.slotbackground.UpdateConfig()
    step("trinket: hover", function() b:GetScript("OnEnter")(b) end)
    local lit = b.glow:IsShown()
    step("trinket: leave", function() b:GetScript("OnLeave")(b) end)
    check(lit and not b.glow:IsShown(), "trinket: the action bars' glow on mouse-over")
  end
end

-- ---------------------------------------------------------------- 1.14 item links
-- 1.14 links have more fields than 1.12's four numbers, some empty: the 1.12 pattern found nothing and
-- pfQuest's item list called GetItemInfo(nil) after every bag update
do
  local link = "|cff1eff00|Hitem:19019:0::::::::60:::::|h[Sword]|h|r"
  check(G.pfUI.api.GetItemString(link) == "item:19019:0::::::::60:::::", "item links: the item string of a 1.14 link")
  check(G.pfUI.api.GetItemString("|cff1eff00|Hitem:19019:0:0:0|h[Sword]|h|r") == "item:19019:0:0:0", "item links: and of a 1.12 link")
  local list = G.pfDatabase and G.pfDatabase.itemlist
  if list then
    local inv, info = G.GetInventoryItemLink, G.GetItemInfo
    local asked
    G.GetInventoryItemLink = function(unit, slot) if unit == "player" and slot == 16 then return link end end
    G.GetItemInfo = function(item)
      if item and tostring(item):find("19019") then asked = item; return "Sword" end
      return info(item)
    end
    step("item links: a bag update", function() mock.FireEvent("BAG_UPDATE", 0) end)
    mock.Tick(10)
    G.GetInventoryItemLink, G.GetItemInfo = inv, info
    check(asked and list.db and list.db.Sword, "item links: pfQuest lists the equipped item of a 1.14 link (" .. tostring(asked) .. ")")
  end
end

-- ---------------------------------------------------------------- settings: a row of buttons
-- (each as wide as its text, side by side: "Why Is It Empty? (/pfthreat info)" ran over "Test")
do
  step("settings: the threat meter page", function() G.pfUI.gui:Show(); G.pfUI.gui:OpenPage("combat.threat") end)
  local row
  local function find(o, depth)
    if row or depth > 10 then return end
    for _, c in ipairs({ o:GetChildren() }) do
      if c.buttons and c.buttons[2] and c:IsVisible() then row = c return end
      find(c, depth + 1)
    end
  end
  find(G.pfConfigGUI, 0)
  if row then
    local a, b = row.buttons[1], row.buttons[2]
    local fits = true
    for _, btn in ipairs({ a, b }) do
      local fs = btn:GetFontString()
      if fs and fs:GetStringWidth() > btn:GetWidth() - 8 then fits = false end
    end
    check(fits and b:GetRight() <= a:GetLeft(), "settings: buttons side by side, each as wide as its text")
  else
    check(false, "settings: the threat meter page's button row")
  end
  G.pfUI.gui:Hide()
end

-- ---------------------------------------------------------------- 1.12 colour textures
-- SetTexture(r, g, b, a) painted a colour on 1.12; 1.14 reads the number as a texture file (missing:
-- bright green). pfQuest's tracker rows, menus and browser use it
do
  local f = G.pfUI_Compat114.CreateFrame("Frame", nil, G.UIParent)
  local tex = f:CreateTexture(nil, "BACKGROUND")
  tex:SetTexture(0, 0, 0, .5)
  check(tex:GetTexture() == "color", "textures: SetTexture(r, g, b, a) paints a colour, as on 1.12 (" .. tostring(tex:GetTexture()) .. ")")
  tex:SetTexture(136235)
  check(tex:GetTexture() == 136235, "textures: and one number is still a texture file")
  local tracker = G.pfQuest114_env and G.pfQuest114_env.pfQuest and G.pfQuest114_env.pfQuest.tracker or G.pfQuest and G.pfQuest.tracker
  local bg = tracker and tracker.backdrop and tracker.backdrop.bg
  if bg then check(bg:GetTexture() == "color", "textures: pfQuest's tracker background is a colour, not a missing texture") end
end

-- ---------------------------------------------------------------- SetBackdrop on every frame, but not on 3D models
-- (the shop's 3D model cards got a backdrop's border textures from code that found SetBackdrop on
-- them, and the game crashed when the shop opened)
do
  local plain = G.CreateFrame("Frame")
  check(plain.SetBackdrop ~= nil, "backdrops: a plain frame has SetBackdrop, as on 1.12")
  for _, t in ipairs({ "Model", "PlayerModel", "DressUpModel" }) do
    local ok, m = pcall(G.CreateFrame, t)
    if ok and m then check(m.SetBackdrop == nil, "backdrops: a " .. t .. " has none (" .. tostring(m.SetBackdrop) .. ")") end
  end
end

-- ---------------------------------------------------------------- Rinse and Cursive
-- Rinse, its own code (modules/rinse): a party member with a Magic debuff and a cure the player knows:
-- Rinse's row for it, the secure button for that member and cure on the row, Rinse's key picking it,
-- a dimmed row's button a pixel lower, and the row and its button going when the debuff is gone
do
  -- (Rinse is off in 1.0.6: it froze the loading screen on a real client; these run again once it is back)
  if G.Rinse and G.RinseFrame and G.Rinse.UsableSpells then
    check(G.RinseCleanseButton ~= nil, "rinse: loaded (its own files)")
    local saved = {}
    local names = { "UnitExists", "UnitIsVisible", "UnitName", "UnitClass", "UnitCanAssist", "UnitIsCharmed", "UnitAura",
      "UnitIsFriend", "UnitCanAttack", "IsSpellInRange", "UnitIsUnit", "UnitDebuff" }
    for _, n in ipairs(names) do saved[n] = G[n] end
    local spells = G.Rinse.UsableSpells
    local MAGIC = G.Rinse.L and G.Rinse.L["Magic"] or "Magic"
    local had, hidden = spells[MAGIC], G.RINSE_CHAR_CONFIG.FILTER[MAGIC]
    -- (the mock's character has no cure for Magic: Rinse hides the type; shown, through its own option)
    G.RINSE_CHAR_CONFIG.FILTER[MAGIC] = true
    G.Rinse_ToggleFilter(MAGIC)
    spells[MAGIC] = "Dispel Magic"
    step("rinse: clickers", function() mock.FireEvent("SPELLS_CHANGED") end)
    local inRange = 1
    G.UnitExists = function(u) return u == "party1" or saved.UnitExists(u) end
    G.UnitIsVisible = function(u) return u == "party1" or saved.UnitIsVisible(u) end
    G.UnitName = function(u) if u == "party1" then return "Healbot" end return saved.UnitName(u) end
    G.UnitClass = function(u) if u == "party1" then return "Priest", "PRIEST" end return saved.UnitClass(u) end
    G.UnitCanAssist = function(_, u) return u == "party1" or u == "player" end
    G.UnitIsCharmed = function() return false end
    G.UnitIsFriend = function() return true end
    G.UnitCanAttack = function() return false end
    G.IsSpellInRange = function(_, u) if u == "party1" then return inRange end return 0 end
    G.UnitIsUnit = function(a, b) return a == b end
    G.UnitAura = function(u, i, f)
      if u == "party1" and i == 1 and f == "HARMFUL" then return "Shadow Word: Pain", 136207, 1, "Magic", 18, 0 end
    end
    G.RinseFrame:Show()
    G.RinseDebuffsFrame:Show()
    step("rinse: a debuff", function() mock.FireEvent("UNIT_AURA", "party1") end)
    local row = G.RinseFrameDebuff1
    check(row:IsShown() and row.unit == "party1" and row.DebuffName:GetText() == "Shadow Word: Pain"
      and row.PlayerName:GetText():find("Healbot"), "rinse: its row for the member and the debuff")
    local clicker
    for n = 1, 400 do
      local b = G["RinseClick" .. n]
      if not b then break end
      if b:GetAttribute("unit") == "party1" and (b:GetAttribute("macrotext1") or ""):find("Dispel Magic") then clicker = b end
    end
    local scale = row:GetEffectiveScale() / G.UIParent:GetEffectiveScale()
    check(clicker and math.abs(clicker:GetLeft() - row:GetLeft() * scale) < 1 and math.abs(clicker:GetTop() - row:GetTop() * scale) < 1
      and math.abs(clicker:GetHeight() - row:GetHeight() * scale) < .5,
      "rinse: a click on the row casts the cure at the member (its secure button on the row)")
    local key = G.RinseCleanseButton
    check(key and key:GetAttribute("type") == "macro" and (key:GetAttribute("count") or 0) > 0
      and key:GetAttribute("rowheight") and math.abs(key:GetAttribute("rowheight") - clicker:GetHeight()) < .5,
      "rinse: Rinse's key clicks the first row in reach (its secure button knows the rows)")
    -- the key's choice, made by the game's secure code (the snippet run here with stand-ins for its handles)
    local function Pick(rows, full, flip)
      local attr = { count = #rows, rowheight = full, flip = flip }
      local refs = {}
      for i, r in ipairs(rows) do
        refs["c" .. i] = { GetRect = function() return r[1], r[2], 100, r[3] end, GetName = function() return "Row" .. i end }
      end
      local self = { GetAttribute = function(_, k) return attr[k] end, SetAttribute = function(_, k, v) attr[k] = v end,
        GetFrameRef = function(_, k) return refs[k] end }
      local f = loadstring("local self = ...\n" .. key.pfSnippet)
      f(self)
      return attr.macrotext
    end
    check(key.pfSnippet and Pick({ { -100, -100, 35 }, { 10, 500, 35 }, { 10, 460, 35 } }, 35) == "/click Row2"
      and Pick({ { 10, 500, 34 }, { 10, 460, 35 } }, 35) == "/click Row2"
      and Pick({ { 10, 500, 35 }, { 10, 460, 35 } }, 35, true) == "/click Row2"
      and Pick({ { 10, 500, 34 } }, 35) == "",
      "rinse: the key picks the top row in reach (not one off the screen or dimmed; the bottom one growing upwards)")
    inRange = 0
    step("rinse: out of reach", function() mock.FireEvent("UNIT_AURA", "party1") end)
    mock.Tick(3)
    check(row:GetAlpha() < 1 and clicker:GetHeight() < key:GetAttribute("rowheight") - .5,
      "rinse: a row out of reach is dimmed, its button a pixel lower (the key passes it by)")
    G.UnitAura = function() end
    step("rinse: cured", function() mock.FireEvent("UNIT_AURA", "party1") end)
    mock.Tick(2)
    check(not row:IsShown() and (clicker:GetRight() or 0) < 0, "rinse: the row and its button go when the debuff is gone")
    step("rinse: options", function() G.SlashCmdList.RINSE("options") end)
    check(G.RinseOptionsFrame:IsShown() and G.RinseOptionsFrame.pfRinseSkin, "rinse: its options window, in pfUI's look")
    G.RinseOptionsFrame:Hide()
    for _, n in ipairs(names) do G[n] = saved[n] end
    spells[MAGIC] = had
    G.RINSE_CHAR_CONFIG.FILTER[MAGIC] = not hidden
    G.Rinse_ToggleFilter(MAGIC)
  end
end

-- Cursive, its own code (modules/cursive): a hostile target, the player's Corruption cast at it
-- (1.14's cast events made into Nampower's), its bar with the debuff's time, the target's secure
-- button on the bar, the multicurse pick, Dark Harvest, a resist, the settings pages, and the mob
-- kept with its timers once no unit shows it
do
  local C = G.Cursive
  check(C and C.nampower and C.ui and C.curses, "cursive: loaded (its own files)")
  if C and C.nampower and C.ui and C.curses then
    local curses = C.curses
    -- off until switched on; while on, pfUI's mark tracking is hidden (both list the marked mobs)
    check(not C.db.profile.enabled, "cursive: off by default")
    mock.safecall("cursive: switch on", function() C.db.profile.enabled = true C.core.enable() end)
    local mt = G.pfUI.marktracking
    if mt then
      mock.safecall("marktracking: a pass", function() mt:SetSuppressed(G.pfUI_Cursive_On()) end)
      check(not mt:IsShown() and not G.pfUI.unlock:IsShown(), "cursive on: pfUI's mark tracking stays hidden")
    end
    local saved = {}
    local names = { "UnitExists", "UnitGUID", "UnitName", "UnitHealth", "UnitHealthMax", "UnitCanAttack", "UnitIsEnemy",
      "UnitAffectingCombat", "UnitIsDead", "UnitIsVisible", "UnitReaction", "UnitAura", "UnitClassification", "UnitIsPlayer",
      "CheckInteractDistance", "UnitChannelInfo", "CombatLogGetCurrentEventInfo" }
    for _, n in ipairs(names) do saved[n] = G[n] end
    local tracked = curses.trackedCurseIds
    local GUID = "Creature-0-1-2-3-99-1"
    local now = G.GetTime()
    G.UnitExists = function(u) return u == "target" or saved.UnitExists(u) end
    G.UnitGUID = function(u) if u == "target" then return GUID end return saved.UnitGUID(u) end
    G.UnitName = function(u) if u == "target" then return "Kobold" end return saved.UnitName(u) end
    G.UnitHealth = function(u) if u == "target" then return 60 end return saved.UnitHealth(u) end
    G.UnitHealthMax = function(u) if u == "target" then return 100 end return saved.UnitHealthMax(u) end
    G.UnitCanAttack = function(_, u) return u == "target" end
    G.UnitIsEnemy = function(_, u) return u == "target" end
    G.UnitReaction = function(a, b) if a == "target" or b == "target" then return 2 end return 5 end
    G.UnitAffectingCombat = function(u) return u == "target" end
    G.UnitIsDead = function() return false end
    G.UnitIsPlayer = function(u) if u == "target" then return false end return saved.UnitIsPlayer(u) end
    G.UnitClassification = function() return "normal" end
    G.UnitIsVisible = function(u) return u == "target" or saved.UnitIsVisible(u) end
    G.CheckInteractDistance = function(u) return u == "target" end
    G.UnitAura = function(u, i, f)
      if u == "target" and i == 1 and f == "HARMFUL" then return "Corruption", 136118, 0, "Magic", 18, now + 18, "player", nil, nil, 11672 end
    end
    curses.trackedCurseIds = C.spells.getWarlockSpells()

    step("cursive: a target", function() mock.FireEvent("PLAYER_TARGET_CHANGED") end)
    check(C.core.guids[GUID], "cursive: the target is one of its mobs")
    step("cursive: Corruption", function()
      mock.FireEvent("UNIT_SPELLCAST_SENT", "player", "Kobold", "cast-1", 11672)
      mock.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 11672)
    end)
    local rec = curses.guids[GUID] and curses.guids[GUID]["corruption"]
    check(rec and rec.spellID == 11672 and curses:TimeLeft(rec) > 15,
      "cursive: the cast is tracked with its time (" .. tostring(rec and curses:TimeLeft(rec)) .. ")")
    mock.Tick(3)
    local bar = C.ui.unitFrames[1] and C.ui.unitFrames[1][1]
    check(bar and bar:IsShown() and bar.guid == GUID and bar.nameText:GetText() == "Kobold" and bar.curse1:IsShown()
      and tonumber(bar.curse1.timer:GetText()), "cursive: the mob's bar with Corruption and its time")

    local clicker
    for _, f in ipairs({ G.UIParent:GetChildren() }) do
      if f.GetAttribute and f:GetAttribute("unit") == "target" and f:GetAttribute("macrotext2") then clicker = f end
    end
    check(clicker and bar and math.abs(clicker:GetLeft() - bar.secondSection:GetLeft()) < 1
      and math.abs(clicker:GetTop() - bar.secondSection:GetTop()) < 1 and clicker:GetAttribute("type1") == "target",
      "cursive: a click on the bar targets the mob (the target's secure button on the bar)")

    step("cursive: multicurse", function() G.SlashCmdList.CURSIVE("multicurse curse of agony|HIGHEST_HP") end)
    check(bar and bar.pfPick and bar.pfPick:IsShown(), "cursive: multicurse lights up the mob it picks")
    check(G.pfUI_Cursive_InGUIDList({ ["0xF1300030A9014A44"] = true }, "Creature-0-1-2-3-12457-77")
      and not G.pfUI_Cursive_InGUIDList({ ["0xF1300030A9014A44"] = true }, GUID),
      "cursive: its 1.12 lists of special mobs match 1.14 GUIDs by npc id")

    local dh = next(curses.darkHarvestSpellIds)
    G.UnitChannelInfo = function(u) if u == "player" then return "Dark Harvest", nil, nil, 1000, 9000 end end
    step("cursive: Dark Harvest", function()
      mock.FireEvent("UNIT_SPELLCAST_SENT", "player", "Kobold", "cast-dh", dh)
      mock.FireEvent("UNIT_SPELLCAST_CHANNEL_START", "player", "cast-dh", dh)
    end)
    check(curses.isChanneling and curses.darkHarvestData.targetGuid == GUID and curses.darkHarvestData.castDuration == 8,
      "cursive: Dark Harvest's channel at the mob is known (its timers run faster)")
    step("cursive: Dark Harvest ends", function() mock.FireEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player", "cast-dh", dh) end)
    check(not curses.isChanneling, "cursive: and its end")

    G.CombatLogGetCurrentEventInfo = function()
      return 0, "SPELL_MISSED", false, G.UnitGUID("player"), "Me", 0x511, 0, GUID, "Kobold", 0x10a48, 0, 0,
        G.GetSpellInfo(11713), 32, "RESIST"
    end
    step("cursive: resisted", function()
      mock.FireEvent("UNIT_SPELLCAST_SENT", "player", "Kobold", "cast-3", 11713)
      mock.FireEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-3", 11713)
      mock.FireEvent("COMBAT_LOG_EVENT_UNFILTERED")
    end)
    check(not curses.guids[GUID]["curse of agony"], "cursive: a resisted curse is not tracked")
    G.CombatLogGetCurrentEventInfo = saved.CombatLogGetCurrentEventInfo

    -- its minimap button: the tooltip names Cursive, the right-click menu opens (in pfUI's look)
    check(G.CursiveOptions and G.CursiveOptions:GetTitle() == "Cursive", "cursive: its minimap button is Cursive's ("
      .. tostring(G.CursiveOptions and G.CursiveOptions:GetTitle()) .. ")")
    local menuOk = mock.safecall("cursive: quick menu", function() G.CursiveOptions:OpenMenu(G.UIParent) end)
    check(G.Dewdrop20Level1 and G.Dewdrop20Level1:IsShown(), "cursive: its quick menu opens")
    mock.safecall("cursive: quick menu closed", function() G.AceLibrary("Dewdrop-2.0"):Close() end)
    step("cursive: settings", function() G.SlashCmdList.CURSIVE("") end)
    local pages = G.pfUI.gui:GetPages()
    check(G.pfUI.gui:IsShown() and pages["cursive.cursive"] and pages["cursive.bars"] and pages["cursive.mobfilters"]
      and pages["cursive.shareddebuffs"], "cursive: /cursive opens its pages in pfUI's settings")
    for id in pairs(pages) do
      if id:find("^cursive") then step("cursive: page " .. id, function() G.pfUI.gui:OpenPage(id) end) end
    end
    G.pfUI.gui:Hide()

    for _, n in ipairs({ "UnitExists", "UnitGUID", "UnitIsVisible" }) do G[n] = saved[n] end
    mock.Tick(5)
    check(G.pfUI_Cursive_env.UnitExists(GUID) and G.pfUI_Cursive_env.UnitName(GUID) == "Kobold" and curses.guids[GUID]
      and bar:IsShown(), "cursive: a mob no unit shows any more keeps its bar and timers")
    check(C.ui.rootBarFrame.caption:IsShown(), "cursive: its title shows with its bars")

    for _, n in ipairs(names) do G[n] = saved[n] end
    curses.guids[GUID] = nil
    C.core.guids[GUID] = nil
    curses.trackedCurseIds = tracked
    G.pfUI_Cursive_Forget(GUID)
    mock.Tick(3)
    mock.Tick(3)
    check(not C.ui.rootBarFrame.caption:IsShown(), "cursive: and not on its own, with no bars")
    mock.safecall("cursive: switch off", function() C.db.profile.enabled = false C.core.disable() end)
    check(not G.pfUI_Cursive_On(), "cursive: off again")
    -- (1.0.8 report: "Usage: CursiveHealthBar:SetMinMaxValues(min, max)" for a mob the client forgot)
    check(G.pfUI_Cursive_env.UnitHealthMax("Creature-0-1-2-3-4242-9") == 0 and G.pfUI_Cursive_env.UnitHealth("Creature-0-1-2-3-4242-9") == 0,
      "cursive: a mob the client no longer knows has 0 health, as SuperWoW answered")
  end
end

-- ---------------------------------------------------------------- batch after 1.0.3
do
  -- aux's tables keep the values after a nil (Lua 5.0 table sizes: its auction records lost
  -- aux_quantity / availability, the history its next_push)
  local T = G.pfUI_aux_require and G.pfUI_aux_require("T")
  if T then
    local m = T.map("value", nil, "next_push", 5, "availability", {})
    check(m.next_push == 5 and m.availability, "aux: a map keeps the values after a nil one")
  end
  -- DPSMate's report window has pfUI's look
  if G.DPSMate_Report then
    step("dpsmate: report window", function() G.DPSMate_Report:Show() end)
    check(rawget(G.DPSMate_Report, "backdrop") and not G.DPSMate_Report:GetBackdrop(), "dpsmate: the report window has pfUI's look")
    G.DPSMate_Report:Hide()
  end
  -- pfQuest's map filter: a choice is ticked and named (1.12's third value of SetSelectedID was 0)
  local pq = G.pfQuest114_env and G.pfQuest114_env.pfQuest or G.pfQuest
  local menu = pq and pq.mapButton
  if menu then
    mock.safecall("pfquest: map filter", function()
      G.pfQuest114_env.UIDropDownMenu_SetSelectedID(menu, 2, 0)
    end)
    check(G.UIDropDownMenu_GetSelectedID(menu) == 2 and G.UIDropDownMenu_GetText(menu) ~= G.VIDEO_QUALITY_LABEL6,
      "pfquest: the map filter's choice is selected, not \"Custom\" (" .. tostring(G.UIDropDownMenu_GetText(menu)) .. ")")
  end
  -- aux's check box highlight: SetTexture(r, g, b, a) on a template texture is a colour
  local f = G.pfUI_Compat114.CreateFrame("CheckButton", nil, G.UIParent, "UICheckButtonTemplate")
  local hl = f:GetHighlightTexture()
  if hl then
    hl:SetTexture(1, 1, 1, .2)
    check(hl:GetTexture() == "color", "textures: a button's own highlight takes SetTexture(r, g, b, a) as a colour")
  end
end

-- ---------------------------------------------------------------- pfQuest keeps its saved variables
do
  check(G.pfQuest_config and G.pfQuest_config.pfUI_saved and G.pfQuest_config.welcome == "1"
    and G.pfQuest_history and G.pfQuest_history.pfUI_saved and G.pfQuest_colors and G.pfQuest_colors.pfUI_saved
    and G.pfBrowser_fav and G.pfBrowser_fav.pfUI_saved,
    "pfquest: its settings, quest history, colours and favourites are kept from the last session")
  check(not (G.pfQuestInit and G.pfQuestInit:IsShown()), "pfquest: the welcome screen stays closed once it was saved")
end

-- ---------------------------------------------------------------- saved script handlers (pfQuest's map level button)
-- pfQuest saves the drop down button's handlers (Blizzard's, which start with self:...) and called them
-- with nothing: "attempt to index local 'self' (a nil value)" on every hover and click
do
  local pfQuest = G.pfQuest114_env and G.pfQuest114_env.pfQuest or G.pfQuest
  step("pfquest: open the world map", function() G.ShowUIPanel(G.WorldMapFrame) end)
  local level = pfQuest and pfQuest.mapLevelButton
  local toggle = level and (level.Button or G.pfQuestMapLevelDropdownButton)
  check(toggle and toggle.pfQuestLevelMenuHook, "pfquest: the map level button is there, with its hover and click handlers")
  if toggle then
    for _, script in ipairs({ "OnEnter", "OnLeave", "OnClick" }) do
      local fn = toggle:GetScript(script)
      mock.safecall("pfquest: map level button " .. script, fn, toggle, script == "OnClick" and "LeftButton" or false, false)
    end
    local errs = 0
    for _, e in pairs(mock.errors or {}) do if tostring(e.context):find("map level button", 1, true) then errs = errs + 1 end end
    check(errs == 0, "pfquest: hovering and clicking the map level button runs without errors")
    G.CloseDropDownMenus()
  end
  step("pfquest: close the world map", function() G.HideUIPanel(G.WorldMapFrame) end)
end

-- ---------------------------------------------------------------- DPSMate reads the 1.14 combat log
do
  local P = G.DPSMate and G.DPSMate.Parser
  check(P and P.CLEU, "dpsmate: loaded, with the 1.14 combat log reader")
  if P and P.CLEU then
    local me, guid = "Tester", mock.state.player.guid
    local function fire(ev, n)
      local old = G.CombatLogGetCurrentEventInfo
      G.CombatLogGetCurrentEventInfo = function() return unpack(ev, 1, n) end
      mock.safecall("dpsmate: " .. ev[2], mock.FireEvent, "COMBAT_LOG_EVENT_UNFILTERED")
      G.CombatLogGetCurrentEventInfo = old
    end
    -- (in combat: DPSMate leaves out heals outside of combat)
    mock.safecall("dpsmate: combat starts", mock.FireEvent, "PLAYER_REGEN_DISABLED")
    -- a white hit of 50 and a 120 Fireball crit on a wolf, a 300 heal with 100 overhealing on myself
    fire({ 1000, "SWING_DAMAGE", false, guid, me, 0x511, 0, "Creature-1", "Wolf", 0xa48, 0,
      50, 0, 1, 0, 0, 0, nil, nil, nil, false }, 21)
    fire({ 1001, "SPELL_DAMAGE", false, guid, me, 0x511, 0, "Creature-1", "Wolf", 0xa48, 0,
      133, "Fireball", 4, 120, 0, 4, 0, 0, 0, 1, nil, nil, false }, 24)
    fire({ 1002, "SPELL_HEAL", false, guid, me, 0x511, 0, guid, me, 0x511, 0,
      2054, "Heal", 2, 300, 100, 0, nil }, 18)
    -- a wolf's hit on a stranger: not the group's fight
    fire({ 1003, "SWING_DAMAGE", false, "Creature-1", "Wolf", 0xa48, 0, "Player-9", "Stranger", 0x548, 0,
      70, 0, 1, 0, 0, 0, nil, nil, nil, false }, 21)
    mock.safecall("dpsmate: combat ends", mock.FireEvent, "PLAYER_REGEN_ENABLED")
    local U, A = G.DPSMateUser or {}, G.DPSMateAbility or {}
    local uid = U[me] and U[me][1]
    local function ab(name) return A[name] and A[name][1] end
    local dmg = uid and G.DPSMateDamageDone and G.DPSMateDamageDone[1] and G.DPSMateDamageDone[1][uid]
    local swing, fb = dmg and dmg[ab("AutoAttack")], dmg and dmg[ab("Fireball")]
    check(swing and swing[13] == 50 and swing[1] == 1, "dpsmate: a white hit is recorded as damage done")
    check(fb and fb[13] == 120 and fb[5] == 1, "dpsmate: a spell crit is recorded as a crit")
    local eh = uid and G.DPSMateEHealing and G.DPSMateEHealing[1] and G.DPSMateEHealing[1][uid]
    local heal = eh and eh[ab("Heal")]
    check(heal and heal[1] == 200, "dpsmate: effective healing leaves out overhealing")
    check(not U["Stranger"], "dpsmate: fights outside the group are left out")
    -- its page in pfUI's settings: docking and the pfUI look, and a button to DPSMate's own settings
    -- its settings are pages of pfUI's settings window; DPSMate's own window opens them instead
    local all = G.pfUI.gui:GetPages()
    for _, id in ipairs({ "dpsmate.general", "dpsmate.windows", "dpsmate.bars", "dpsmate.titlebar", "dpsmate.content",
      "dpsmate.dataresets", "dpsmate.columns", "dpsmate.tooltips", "dpsmate.modes", "dpsmate.broadcasting" }) do
      check(all[id], "dpsmate: settings page " .. id)
    end
    G.pfUI.gui:Hide()
    step("dpsmate: /dps config", function() G.SlashCmdList.DPSMate("config") end)
    check(G.pfUI.gui:IsShown() and not G.DPSMate_ConfigMenu:IsShown(), "dpsmate: /dps config opens pfUI's settings, not its own window")
    -- a change applies to the window: bar height 20, hide the title bar, a switch with side effects
    local wname = G.DPSMateSettings.windows[1].name
    local function set(page, variant, label, value)
      local row
      step("dpsmate: page " .. page, function() G.pfUI.gui:OpenPage(page, variant) end)
      local pg = G.pfUI.gui:GetPages()[page]
      for _, setting in ipairs(pg and pg.settings and pg.settings[variant or ""] or {}) do
        if setting.key == label then row = setting end
      end
      if row then mock.safecall("dpsmate: set " .. label, function() row.table[row.key] = value; if row.update then row.update() end end) end
      return row
    end
    local r1 = set("dpsmate.bars", "1", "barheight", "20")
    check(r1 and G.DPSMateSettings.windows[1].barheight == 20
      and math.abs(G["DPSMate_" .. wname .. "_ScrollFrame_Child_StatusBar1"]:GetHeight() - 20) < .1, "dpsmate: bar height 20 is stored as a number and drawn")
    local r2 = set("dpsmate.titlebar", "1", "titlebar", "0")
    check(r2 and G.DPSMateSettings.windows[1].titlebar == false and not G["DPSMate_" .. wname .. "_Head"]:IsShown(), "dpsmate: the title bar switch hides it")
    set("dpsmate.titlebar", "1", "titlebar", "1")
    check(G.DPSMateSettings.windows[1].titlebar == true and G["DPSMate_" .. wname .. "_Head"]:IsShown(), "dpsmate: and shows it again")
    local before = G.DPSMateSettings.showminimapbutton
    set("dpsmate.general", nil, "showminimapbutton", before and "0" or "1")
    check(G.DPSMateSettings.showminimapbutton == not before and G.DPSMate_MiniMap:IsShown() == not before, "dpsmate: the minimap button switch shows / hides it")
    set("dpsmate.general", nil, "showminimapbutton", before and "1" or "0")
    G.pfUI.gui:Hide()
  end
end

-- ---------------------------------------------------------------- upstream merge be738b67 -> 75916aa5
do
  -- the mouseover highlight on a unit frame: shown while the cursor is on it, gone after
  local pf = G.pfPlayer
  check(pf and pf.hover, "upstream: unit frames have the mouseover highlight")
  if pf and pf.hover then
    mock.safecall("hover in", function() mock.RunScript(pf, "OnEnter") end)
    local light = pf.hover.light
    local shown = pf.hover:IsShown() or pf.hover.hp:IsShown() or (light and light:IsShown())
    mock.safecall("hover out", function() mock.RunScript(pf, "OnLeave") end)
    check(shown and not pf.hover:IsShown() and not pf.hover.hp:IsShown() and (not light or not light:IsShown() or light.fadingOut),
      "upstream: the highlight shows while the cursor is on the frame")
  end
  -- the animated health colour themes: a bar takes the theme and drops it again
  local bar = pf and pf.hp and pf.hp.bar
  local seen = {}
  local orig = bar and bar.SetStatusBarColor
  if bar then bar.SetStatusBarColor = function(self, r, g, b, ...) table.insert(seen, r + g * 10 + b * 100) return orig(self, r, g, b, ...) end end
  local ok = bar and G.pfUI.uf.SetColorTheme and G.pfUI.uf:SetColorTheme(bar, "rainbow")
  mock.Tick(20)
  if bar then bar.SetStatusBarColor = orig end
  check(ok and #seen > 2 and math.abs(seen[1] - seen[#seen]) > .01,
    "upstream: a health bar takes the Rainbow colour theme, and its colour moves")
  if ok then
    check(G.pfUI.uf:SetColorTheme(bar, nil) == false, "upstream: and drops it again")
    G.pfUI.uf:RefreshUnit(pf, "all")
  end
  -- boss frames: five, hidden without a boss
  local boss = G.pfUI.uf.boss
  check(boss and boss[5] and (boss[1].label or ""):lower() == "boss" and tostring(boss[5].id) == "5", "upstream: five boss frames (boss1-boss5)")
  -- totem bar: its order is read from the settings (Shift-drag swaps two)
  local totems = G.pfUI.totems
  check(totems and totems.order and #totems.order == 4, "upstream: the totem bar keeps its elements' order")
  -- the radar reads positions through C_PlayerInfo.UnitPosition (1.14's UnitPosition)
  check(G.C_PlayerInfo and G.C_PlayerInfo.UnitPosition, "upstream: C_PlayerInfo.UnitPosition for the radar")
end

-- the mouseover highlight's default: Brighten (the bars light up, fading in and out); a saved border
-- setting from before became Brighten once
do
  local f = G.pfUI.uf and G.pfUI.uf.player
  local light = f and f.hover and f.hover.light
  check(G.pfUI_config.global.hoverbrighten == "1" and G.pfUI_config.unitframes.player.hoverhighlight == "brighten",
    "mouseover highlight: Brighten by default (" .. tostring(G.pfUI_config.unitframes.player.hoverhighlight) .. ")")
  if light then
    -- (the test client plays no animations: the fade's end is run by hand)
    local function finish(group) local fn = group:GetScript("OnFinished") if fn then fn(group) end end
    step("mouseover: the player frame", function() G.pfUI.uf.SetHover(f, true) finish(light["in"]) end)
    local lit = light:IsShown() and not f.hover:IsShown() and not f.hover.hp:IsShown()
    step("mouseover: off the player frame", function() G.pfUI.uf.SetHover(f, false) end)
    local fading = light.fadingOut and light:IsShown()
    mock.safecall("mouseover: the fade ends", function() finish(light.out) end)
    check(lit and fading and not light:IsShown(),
      "mouseover highlight: Brighten lights the bars without a border and fades out (lit " .. tostring(lit) .. ", fading " .. tostring(fading) .. ")")
  else
    check(false, "mouseover highlight: the player frame has its light")
  end
end

-- pfQuest's pins on the world map (1.0.14 report: none on Elwynn Forest): a zone's list must not stay
-- empty when it was first asked for before the map data was there
do
  local E, pfMap, pfDatabase = G.pfQuest114_env, G.pfMap, G.pfDatabase
  if E and pfMap and pfDatabase and E.pfQuest114Zones then
    local CM, saved = G.C_Map, {}
    for _, k in ipairs({ "GetMapInfo", "GetMapChildrenInfo", "GetBestMapForUnit", "GetPlayerMapPosition" }) do saved[k] = CM[k] end
    local gc = G.GetCVar
    local maps = { [1415] = { mapID = 1415, name = "Eastern Kingdoms", parentMapID = 947 },
      [1429] = { mapID = 1429, name = "Elwynn Forest", parentMapID = 1415 },
      [1453] = { mapID = 1453, name = "Stormwind City", parentMapID = 1415 },
      [1414] = { mapID = 1414, name = "Kalimdor", parentMapID = 947 } }
    CM.GetMapInfo = function(id) return maps[id] end
    CM.GetMapChildrenInfo = function(id) local r = {} for _, m in pairs(maps) do if m.parentMapID == id then r[#r + 1] = m end end return r end
    CM.GetBestMapForUnit = function() return 1429 end
    CM.GetPlayerMapPosition = function() return { GetXY = function() return .5, .4 end } end
    G.GetCVar = function(k) if k == "minimapZoom" or k == "minimapInsideZoom" then return "0" end return gc(k) end
    mock.safecall("pfquest: Kobold Vermin on the map", function() pfDatabase:SearchMob("Kobold Vermin", { addon = "PFDB" }) end)
    step("pfquest: the world map on Elwynn Forest", function() G.ShowUIPanel(G.WorldMapFrame) G.WorldMapFrame:SetMapID(1429) end)
    mock.Tick(30, 1 / 30)
    local shown = 0
    for _, pin in pairs(pfMap.pins or {}) do if pin:IsShown() then shown = shown + 1 end end
    check(shown > 0, "pfquest: quest pins show on the world map's zone (" .. shown .. " shown)")
    step("pfquest: close the world map again", function() G.HideUIPanel(G.WorldMapFrame) end)
    mock.safecall("pfquest: clear the test pins", function() pfMap:DeleteNode("PFDB") pfMap:UpdateNodes() end)
    for k, v in pairs(saved) do CM[k] = v end
    G.GetCVar = gc
  end
end

-- the server's appearance-collection line wraps a whole item link in a broken one: the real link stays
do
  local raw = "|cff1eff00|H|cff1eff00|Hitem:6084::::::::11:::::::::|h[Stormwind Guard Leggings]|h|r|h[Stormwind Guard Leggings]|h|r has been added to your appearance collection."
  mock.safecall("chat: appearance line", function() G.ChatFrame1:AddMessage(raw, 1, 1, 0) end)
  local shown = G.ChatFrame1:GetMessageInfo(G.ChatFrame1:GetNumMessages()) or ""
  check(not shown:find("|H|c", 1, true) and shown:find("|Hitem:6084:", 1, true) and select(2, shown:gsub("%[Stormwind Guard Leggings%]", "")) == 1,
    "chat: the server's wrapped appearance link becomes the item's own link (" .. shown:gsub("|", "!") .. ")")
end

-- aux's lists scroll (1.0.9 report: its 1.12 FauxScrollFrame_OnVerticalScroll call errored on 1.14)
do
  local scrolled, errs = 0, mock.errorCount or 0
  for n = 1, 400 do
    local f = G["aux.frame" .. n]
    if f and f.GetObjectType and f:GetObjectType() == "ScrollFrame" and f:GetScript("OnVerticalScroll") then
      mock.safecall("aux: scroll a list", function() mock.RunScript(f, "OnVerticalScroll", 16) end)
      scrolled = scrolled + 1
    end
  end
  check(scrolled > 0 and (mock.errorCount or 0) == errs,
    "aux: its lists scroll without errors (" .. scrolled .. " lists, " .. ((mock.errorCount or 0) - errs) .. " errors)")
end

-- aux on 1.14: its item list asks the server for no item; an item the client loads joins the list
do
  local info = G.pfUI_aux_require and G.pfUI_aux_require('aux.util.info')
  check(info and info.add_item, "aux: items join its list as the client loads them")
  if info and info.add_item then
    local saved = G.GetItemInfo
    local asked = 0
    G.GetItemInfo = function(...) asked = asked + 1 return saved(...) end
    local cached = G.C_Item.IsItemDataCachedByID
    G.C_Item.IsItemDataCachedByID = function() return false end
    -- (the scan, as at login, over ids the client has not cached)
    local env = getfenv(info.add_item)
    if env and env.scan_wdb then mock.safecall("aux: scan", function() env.scan_wdb(1) end) end
    check(asked == 0, "aux: its item scan asks the server for no uncached item (it asked " .. asked .. " times)")
    G.GetItemInfo, G.C_Item.IsItemDataCachedByID = saved, cached
    -- (1.0.8 report: an item that arrived after the auction house was opened hit a nil export)
    local looked = false
    G.GetItemInfo = function(item, ...) if tostring(item):find("^item:987654") then looked = true end return saved(item, ...) end
    local errs = mock.errorCount or 0
    step("aux: the auction house opens, then an item arrives", function()
      mock.FireEvent("AUCTION_HOUSE_SHOW")
      mock.FireEvent("GET_ITEM_INFO_RECEIVED", 987654, true)
    end)
    mock.safecall("aux: close", function() mock.FireEvent("AUCTION_HOUSE_CLOSED") end)
    G.GetItemInfo = saved
    check(looked, "aux: an item the client loads after the auction house opened is added to its list")
    check((mock.errorCount or 0) == errs, "aux: no error when an item arrives")
  end
end

-- ---------------------------------------------------------------- report
io.write(("== scenario checks: %d passed, %d failed\n"):format(checks.pass, #checks.fail))
for _, f in ipairs(checks.fail) do io.write("  FAIL " .. f .. "\n") end
