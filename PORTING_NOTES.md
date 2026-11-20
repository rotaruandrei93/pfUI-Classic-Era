# pfUI -> Classic Era (1.14) port

Reference: upstream github.com/brues-code/pfUI at **be738b67** (18 Nov 2026; build 45 merged 5978aa08..be738b67). Built in since build 47: pfUI-addonskinner, pfUI-chatscrollbutton, pfUI-CustomMedia, pfUI-DQB, pfUI-eliteoverlay. Target: the unmodified 1.14.2 client
(build 42597; checked against the 1.14.2 build 42214 UI source and API dumps, which is the same patch).

## Versions and releases (from 1.0.0)

Build 74 became **1.0.0**; versions now count 1.0.1, 1.0.2, ... (user-facing changes go in CHANGELOG.md).

- `dev` holds everything (pfUI, tests, tools, these notes); `main` holds only what players install: `pfUI/`,
  README.md, CHANGELOG.md, LICENSE and the release workflow.
- A release: run the suite on `dev`; set `## Version:` in pfUI/pfUI.toc and a `## x.y.z` section in CHANGELOG.md;
  copy `pfUI/`, README.md and CHANGELOG.md to `main` (`git checkout dev -- pfUI README.md CHANGELOG.md` on main) and
  commit and push main. The GitHub Action (.github/workflows/release.yml) sees the new version and publishes the
  tag vx.y.z with pfUI-x.y.z.zip and release.json (what addon managers read when given the repository's URL).
  README's version badge is static (the repository is private: shields.io cannot read its releases): set it too.
- The update notice speaks on its own addon channel "pfUI-ce" (1.12 pfUI's higher numbers no longer count).

## 1.0.5

- Frame rate: the character window's enchant texts waited on "any item data arrived" (GET_ITEM_INFO_RECEIVED) and
  redrew every slot, asking again for the missing item: an item the client cannot load did that every frame. It
  now waits for the IDs it misses and gives up on one the game cannot load. Per-frame calls counted in the mock
  (layout and drawing setters by caller): chat scroll buttons hid their glow every frame, the mark tracker moved
  empty rows away on every poll, Cursive hid its bars every refresh; now only on a change.
- Cursive: multicurse's choice (its priorities) marks the next mob's bar; casting stays a click (1.14 lets no
  addon cast on its own). The secure buttons have a unit, so hovering a bar makes the mob the mouseover.
  Resist and expiring sounds.

- aux tooltip: the game sets an equipped item's tooltip again every frame while it is hovered (the character
  window keeps it current); aux's extend_tooltip scanned a hidden tooltip (auctionable) and read the history each
  time. Auctionable is kept per item string for the session, the prices for two seconds.
- aux list scans: no AUCTION_ITEM_LIST_UPDATE after asking twice ends the page as no auctions (RavenCraft did
  not answer searches that found nothing, as the debug log showed; aux asked again forever).

## 1.0.4

- Rinse (modules/rinse.lua) and Cursive (modules/cursive.lua, cursive_data.lua: Cursive's spell durations) are
  pfUI modules, not the addons' files: both cast or target, which 1.14 lets only a click on a secure button do.
  Each has a secure button per unit name that never changes (Rinse: player, pet, party, raid and their pets,
  target, one per cure spell; Cursive: target, nameplate1-40, left target / right the chosen spell), made out of
  combat, anchored to a frame of its own that the list puts on the line showing that unit (off the screen else).
  Left out: Rinse's key binding and Cursive's curse / multicurse commands (they cast on their own); Cursive's
  mobs come from the units the game names (nameplates, targets), not a GUID scan.
- Shop crash: compat114 gave SetBackdrop to every widget type; the shop's 3D model cards got a backdrop from code
  that found it on them and the client crashed. The model types are left out (pfUI never puts a backdrop on one).
- README: the repository is private, so the release / download badges (shields.io) could not read it.
- OpenMap (openmap-world) was looked at and not ported: its zones, art and routes are generated from official
  WoW Forever / retail builds, not read from the client (no Turtle / RavenCraft zones).

- Settings groups: pfUI.gui:AddPage / AddVariantPage take opts.group, a group entry inside the category (Combat »
  DPSMate » Bars); a group opens its first page and shows its pages while one is open. Button rows size their
  buttons to the text.
- Mark tracker (1.14): rows are not secure (they move and hide in combat); each has a secure click button over it
  (SecureActionButtonTemplate, macro "/targetexact <name>", set out of combat through pfUI.api.AfterCombat). A row
  without a mob moves off the screen, and its click with it.
- compat.ColorTextures: the 1.12 SetTexture(r, g, b, a) form for textures of frames pfUI made, now also for the
  textures they hand back (Get*Texture: template highlights, check marks, status bars, thumbs). aux's frames go
  through pfUI's CreateFrame (libs/package.lua's shim).
- aux: Lua 5.0 table sizes in its environment (setn / getn / tinsert / tremove / unpack, libs/package.lua);
  T.map(... nil ...) lost every value after a nil (aux_quantity, availability, next_push errors).
- pfQuest: UIDropDownMenu_SetSelectedID's 1.12 third value (0) is dropped (1.14: useValue, so nothing matched and
  the map filter said "Custom"); its menu's journal / welcome / settings entries have game icons (no files).
- Missing pictures: the mock records every picture path of pfUI's folder that pfUI sets and that has no file
  (case-insensitive, as the game); tools/texcheck.py checks literal paths; the suite fails on either. Found:
  img:neutral (only neutral1 / neutral2 exist).
- DPSMate skin: its top-level windows have no parent (were skipped).

## 1.0.3

- DPSMate's settings are pfUI pages (modules/dpsmate/settings.lua, category "DPSMate", added at login: on a first
  login DPSMate makes its settings on VARIABLES_LOADED). Rows read and write DPSMateSettings through stores
  (true/false as "1"/"0", numbers as text, {r,g,b} as "r,g,b,1"). A change is applied by DPSMate's own code: a
  switch with side effects runs its old button's click (DPSMate_ConfigMenu_Menu.Key set to the window), a slider
  sets DPSMate's hidden slider (its OnValueChanged runs its func), lists and colours redraw the windows
  (InitializeFrames + SetStatusBarValue). DPSMate_ConfigMenu's OnShow (hooked; DPSMate's frame) opens the pages.
  Its old content background drop down replaced SetScript on DropDownList1's buttons (Blizzard's): never used now.
- DPSMate's look: libs/Dewdrop-2.0 boxes and highlight through module.lua's pfUI_DPSMate_Box / _Highlight; its
  other windows (DPSMate_* under UIParent but the meters, minimap button, old options) get pfUI's backdrop,
  SkinControls and close buttons the first time they open (modules/dpsmate/skin.lua).
- compat114: textures made by pfUI's frames (pfUI, pfQuest, aux, DPSMate) take 1.12's SetTexture(r, g, b, a) as
  SetColorTexture; 1.14 read the number as a texture file and drew the missing-texture green.
- pfQuest: saved handlers are called with their frame (pfUI.api.CallScript; tools/savedscripts.py checks the rest);
  its saved variables are kept when its files run (they run after the game loaded them); the arrow turns every
  frame (its target and texts keep 20 Hz).
- Meter dock: pfUI.thirdparty.meters:Place keeps the halves 2 px from the middle and ends above the panel's own bar
  when it sits in the chat panel; docked, the threat meter and DPSMate hide their own boxes (the chat panel's
  background is theirs).

## 1.0.2

- 1.14 item links have more fields than 1.12's four numbers, some of them empty ("item:19019:0::::::::60:::::"):
  "(item:%d+:%d+:%d+:%d+)" found nothing and pfQuest's item list called GetItemInfo(nil) after every bag update.
  pfUI.api.GetItemString(link) reads the item string of both (pfQuest, roll, professions, SuperInspect skin).
  The mock's GetItemInfo gives the client's usage error for anything but an ID, name or link; the scenario sends
  pfQuest a 1.14 link of an equipped item.
- DPSMate's XML: DPSMateTableAmountTemplate was defined in 14 files (kept in Damage\DPSMate_Details_Damage.xml, the
  first loaded); the edit boxes' bytes moved from their FontString to the EditBox (tools/xml112.py does it); the
  Include of its old Bindings.xml is gone.
- tools/mkclient.py reports the client's load warnings for pfUI's own files (a file it cannot open, a template
  defined again, bytes on an EditBox's FontString); test/run_all.sh fails on any.

## 1.0.1

- DPSMate built in (pfUI/modules/dpsmate; jrc13245's TWoW fork, English). DPSMate's files are its own, changed as
  module.lua lists at its top: DPSMate_ParserCLEU.lua reads COMBAT_LOG_EVENT_UNFILTERED and makes the same
  DPSMate.DB calls its 1.12 text parser made (casters come from the log, so UseAction / CastSpell are no longer
  replaced); no raid sync (ChatThrottleLib replaced SendChatMessage; its addon message names are too long for 1.14);
  its replacements of Blizzard functions (Logout, GameTooltip.SetUnit, UnitPopup_ShowMenu, UIDropDownMenu_Initialize,
  Dewdrop's dropdown functions, the GlobalStrings rewrite) are hooks now or left out. tools/xml112.py turns the XML's
  script bodies and <Backdrop>s into 1.14 ones; the 1.12 argument orders of UIDropDownMenu_SetWidth and
  FauxScrollFrame_OnVerticalScroll go through pfUI_DPSMate_SetWidth / pfUI_DPSMate_FauxScroll (its lists are filled
  only while their window is open: 1.14 scrolls a new list to the top while it loads). Vanish / Feign Death are
  found by buff name (1.14's UnitBuff gives the name and an icon number). It stays off when the DPSMate addon itself
  is enabled. Its three key bindings are in pfUI/Bindings.xml.
- Combat -> DPSMate in pfUI's settings: dock it into the right chat panel (pfUI's meter dock, the panel's button
  switches chat and meters; the dock code in thirdparty.lua finds the built-in DPSMate by its globals), the pfUI
  look, and a button to DPSMate's own settings. The same switches as Thirdparty -> Integrations.
- Taint check: a drop down entry's click action, stored by Blizzard's UIDropDownMenu_AddButton on the shared
  DropDownList buttons (DropDownListNButtonM.func), is a documented exception: it is how addons fill drop downs
  (DPSMate's settings are the first the scenario opens), and the next menu sets its own.
- Mock client: a frame anchored on both edges of an axis (TOP and BOTTOM, LEFT and RIGHT) now measures the anchored
  span (offsets included) as the client does; GetHeight gave the anchor frame's full size, so the settings window's
  page list bar (anchored 5 px inside) got a thumb 11 px past the window's bottom (seen once a page was added).
  The anchor resolver keeps its results until a frame moves, resizes, rescales or changes parent or text
  (mock.geometry counts those). The "script ran too long" budget counts only the client's Lua (addons and
  Blizzard's UI code), not the mock's own files, which stand for the client's C code (the every-option-on load
  went past it once sizes resolved anchors); a runaway loop in addon code still stops.
- API check: a CreateFrame's arguments end at its closing bracket (a comment after it named a template).
- Events: PLAYER_PET_CHANGED is translated to UNIT_PET for the player (compat/events114.lua), like the other 1.12 events.
- Test: the scenario sends DPSMate a white hit, a spell crit, a heal with overhealing and a fight outside the group,
  and reads its data.

## Build 74 = 1.0.0

- pfQuest built in (with the Turtle WoW / Raven database, English): quest markers on the world map and minimap, the
  tracker, the database browser (/db), routes and the arrow, the Turtle pack's extras. On 1.14 the 1.12 map functions
  pfQuest calls are made from 1.14's maps (zones found by name, so the server's own zones work if the game knows
  them); its windows open after pfUI's settings load; nothing of Blizzard's is replaced (the quest log, the world map
  and quest links are hooked). Left out: pfQuest's own quest links from the quest log (the game inserts the name),
  "hide unexplored areas" (counts every area as explored), the update notice. It switches off when the pfQuest addon
  itself is enabled. First version: the map markers' size and place on the zoomable 1.14 map are to be seen in game.
- aux: the errors on opening (string.gfind, sounds by name) are fixed, the row highlight uses the game's own picture
  (it showed solid green), the window is above the unit frames; /aux debug prints every auction query and the
  server's answer (the search stayed on "Scanning auctions..." for you: please send what it prints).
- Threat meter: can be docked in the right chat panel (Combat -> Threat Meter; the panel's button switches chat and
  meters, as for other meters); says what it waits for when empty; /pfthreat test shows made-up bars for 15 seconds;
  /pfthreat info tells what the game and the server gave (please send it from a group fight: it shows whether your
  server sends threat at all).
- Mark tracking: a marked mob stays listed (dimmed, its last health) when no one targets it, until it dies, loses or
  changes its mark, or you change zone.
- TrinketMenu as on 1.12: Shift+click links a worn trinket, Alt+click switches its auto queue, a minimap button
  (left-click: show / hide the trinkets, right-click: options, drag to move), /trinket too.
- Shop: the pictures fill their cards again (the crop now stays inside the part of the picture the shop shows).
- The glancing line of the stats panel at low level (-89.5% at weapon skill 8) is right: against a level 63 boss a
  glancing blow loses that much damage at that skill; it shrinks as the skill rises.

### Checks in build 74 (offline)
Full suite, exit 0: all six built-in profiles and the all-options-on run: 293 scenario checks passed, 0 failed; 0 pfUI errors; 0 of 143 modules / skins failed to load; 0 layout findings in 66 windows; no Windows device names; no Lua 5.0 loops.

### In-game checklist for build 74
1. pfQuest: quest markers on the world map (and their size when zooming), the minimap, the tracker, /db.
2. aux: open the auction house without errors; /aux debug, then a search: what does the chat say?
3. /pfthreat test; /pfthreat info in a group fight.
4. Mark a mob, target something else: the mark stays.
5. TrinketMenu minimap button.

## Build 73

- aux did not load on Windows ("aux.xml: no element found"): Windows cannot open a file or folder named "aux" (an old
  device name, like con or nul), so the game read it as empty. Its folder is modules/auxah now, and the test suite
  fails on such names from now on. aux's highlight and arrow pictures point to pfUI's folder too.
- Settings opened from the Escape menu stayed behind the menu: the menu now closes before the settings open.
- Mailbox: the Log button covered the inbox's Next button; it sits at the top, beside the close button.
- Two old Lua 5.0 loops that would stop with an error if they ran (the Blizzard options window's skin, a 1.12 addon's
  skin) are fixed; the suite checks every file for them.

### Checks in build 73 (offline)
Full suite, exit 0: all six built-in profiles and the all-options-on run: 290 scenario checks passed, 0 failed; 0 pfUI errors; 0 of 142 modules / skins failed to load; 0 layout findings in 66 windows; no file names Windows cannot read; no Lua 5.0 loops.

### In-game checklist for build 73
1. No Lua warning at login; the auction house opens in aux.
2. Escape -> pfUI Config: the menu closes, the settings show.
3. Mailbox: Log button at the top.

## Build 72

- aux (the auction house replacement, from your aux-addon-ClassicAPI-HearthDB) built in as a pfUI module. It opens
  instead of Blizzard's auction window: search, post, auctions and bids tabs, price history, tooltips with auction
  values, the crafting cost on the trade skill windows; /aux for its settings (theme pfui by default). On 1.14:
  - Blizzard's window stays open underneath (closing it would end the auction house visit) and is invisible; the
    "Blizzard UI" button shows it, an "aux" button on it goes back. Closing aux closes the auction house.
  - Posting: the game now posts several stacks in one go and needs a click for it, so the Post button posts all the
    stacks at once (the game splits them).
  - Bids and buyouts are one click each (the game requires it); the automatic buy / bid while scanning cannot work.
  - Price sharing in the LFT channel is left out (addons may not write in a channel by themselves on 1.14); prices
    shared there by others are still read.
  - Its settings are saved apart from a separately installed aux, and it switches off when that aux is loaded.
  - Right-click on an item link searches it in aux; in the bags, right-click does what the game does (choose items to
    post in the post tab's list).
  - The window size follows the auction window (/aux scale does nothing).
- Next: pfQuest, then DPSMate.

### Checks in build 72 (offline)
Full suite, exit 0: all six built-in profiles and the all-options-on run: 290 scenario checks passed, 0 failed; 0 pfUI errors; 0 of 142 modules / skins failed to load; 0 layout findings in 66 windows; 0 protected changes in combat; 0 taint findings not allowed.

### In-game checklist for build 72
1. Open the auction house: aux shows. Search "linen", buy one with buyout, post a stack (and two stacks).
2. Blizzard UI button, then the aux button on Blizzard's window.
3. Tooltips: aux's value lines on items.

## Build 71

Four of the addons asked for, rebuilt as pfUI modules for 1.14 (each switches off by itself when the original addon
is loaded). Their settings: pfUI settings -> General -> Automation and Mailbox, Combat -> Threat Meter, Actionbar ->
Action Sets.

- Automation (from _LazyPig): talk skipped when an NPC has one thing to do (an innkeeper of your home inn goes
  straight to the goods; hold Shift to talk); hold Alt to accept, hand in and repeat quests (the quest chosen with Alt
  is chosen again next time, the reward too); invites accepted from guild / friends / everyone (not in or queued for a
  battleground); summons; resurrection in instances when the healer is out of combat; duels declined (Shift allows);
  battlegrounds: release spirit, leave when it ends, block shared quests, tell the group when queued, Need on
  everything; loot rolls by rule (Zul'Gurub coins and bijous, Molten Core materials, Ahn'Qiraj scarabs and idols,
  Corrupted Sand, Dream Shards, Naxxramas scraps, green items); world chat hidden in dungeons / raids /
  battlegrounds / everywhere; repeated messages hidden for 70 seconds; green / blue roll messages hidden; Blessing
  of Salvation and mana buffs removed out of combat; stand up and get off the mount when the game asks; farther
  camera. Left out because 1.14 lets only Blizzard's buttons do them: stance changes, joining or queueing a
  battleground by itself, trading and following by key, the Ctrl+Alt key combos. Left out because pfUI has them:
  grey selling and repair, loot window at the cursor, right-click into mail / trade, stack splitting.
- Mailbox (from TurtleMail): Auction House and returned letters marked in the inbox; right-click a letter to take its
  gold and items and delete it when empty (never a COD letter, never another letter that moved into its place);
  the gold collected at the mailbox shown under the inbox and in chat when leaving; a log of the mail sent and
  received (Log button next to Open All, or /pfmail log). Opening all mail, 12 attachments and name completion are
  the 1.14 mailbox's own.
- Action sets (from SimpleActionSets): save the action bars (all or some of the 10 pages) as named sets and put them
  back from the window (/sas) or a macro (/sas swap name). A set chosen in combat is put on when the fight ends.
- Threat meter (from TWThreat): the group's threat on your target as bars with the "pull aggro" line (110% in melee
  range, 130% at range) and a warning sound at 85% (settable). It reads the game's own threat, or asks the server
  the way TWThreat did on Turtle WoW; whichever your server answers. Moved with unlock mode.
- Swing timer (from SP_SwingTimer): pfUI's swing timer already had the off-hand and ranged toggles and the range
  colour; it now also shows Flurry charges on the main-hand bar. SP_SwingTimer's Slam macro cannot work on 1.14
  (spells cast by a /run script are blocked).
- TurtleCalendar dropped as you asked. Next: aux, pfQuest, DPSMate.

### Checks in build 71 (offline)
Full suite: all six built-in profiles and the all-options-on run: 280 scenario checks passed, 0 failed; 0 pfUI errors; 0 of 141 modules / skins failed to load; 0 layout findings in 66 windows; 0 protected changes in combat; 0 taint findings not allowed.

### In-game checklist for build 71
1. Gossip: an innkeeper of your home inn opens the shop; Shift keeps the talk. Alt at a quest giver.
2. Mailbox: icons on AH / returned letters, right-click a letter, the Log button.
3. /sas: save a set, change a bar, apply the set.
4. Threat meter in a group fight: does it fill (and is it marked "(Turtle)")?

## Build 70

- Chat: the typing cursor shows again (pfUI cleared every texture of the chat box to remove Blizzard's border, and
  on 1.14 the cursor is one of them: only the border pieces are cleared now).
- Chat history: slash commands (/pfcompat inspect ...) and emotes are kept and shared too (the game adds them to a
  box's history by another route than chat lines). Tested.
- Unlock mode opened with Ctrl+Shift+U (or /unlock) no longer opens pfUI's settings when it closes (Escape too); from
  the settings' Unlock button it goes back to them as before. Tested.
- Inspect: for some players (your video: Sarvok) the game sends the request and the server's answer (INSPECT_READY)
  never comes; the 1.14 window opens only on that answer. Others (Resipepy) open. The trace's last line now says
  whether the answer came.
- Mail: hovering an attachment of a mail being written raised an error (the sell price on the tooltip asked
  GetSendMailItemLink without the slot, which 1.14 needs). Tested.
- Auction house paging stuck on page 2: the same with Blizzard's own UI (your test), so the server's answer; not
  pfUI.

### Checks in build 70 (offline)
Full suite, exit 0: all six built-in profiles and the all-options-on run: 241 scenario checks passed, 0 failed; 0 pfUI errors; 0 of 137 modules / skins failed to load; 0 layout findings in 66 windows; 0 protected changes in combat; 0 taint findings not allowed.

### In-game checklist for build 70
1. Chat box: the cursor blinks; up arrow brings back /pfcompat inspect and other commands, also after /reload.

## Build 69

- Unit frames: "Display Overheal" applies at once. The heal preview kept its last drawing until the heal amount
  changed, so 0% seemed to do nothing (the green block past a full health bar, on the portrait). Tested.
- Chat: one history for every chat box, kept across reloads and logins (1.14 gives each chat tab's box its own, lost
  on reload); the up / down arrows in the chat box go through the lines you sent. Tested.
- Inspect: your trace stops right after InspectUnit, so the game's InspectFrame_Show stopped part-way (it never asked
  the server). The trace now says whether InspectFrame_Show ran to its end and what CanInspect answered there, plus
  the game's error if one came: please send /pfcompat inspect again when it happens.
- Auction house page line as in your example: "Prev" at its left end, the count in the middle, "Next" at its right
  end by the scroll bar (build 66 to 68 kept Next away from the right end, so it stood in the middle). As on
  Blizzard's own window, the line is the list's last row: it shows over that row's prices when the list is scrolled
  to a full last row.

### Checks in build 69 (offline)
Full suite, exit 0: all six built-in profiles and the all-options-on run: 238 scenario checks passed, 0 failed; 0 pfUI errors; 0 of 137 modules / skins failed to load; 0 layout findings in 66 windows; 0 protected changes in combat; 0 taint findings not allowed.

### In-game checklist for build 69
1. Display Overheal 0%: no green block past a full bar while healing.
2. Chat: send a few lines, /reload, open the chat box, press the up arrow.
3. Inspect: when it does not open, /pfcompat inspect.

## Build 68

- World map: your /pfmap showed the game's own rect for Kalimdor on the world map is wrong (-0.186 .. 0.634: where the
  outline is drawn), so build 67 moved the outline onto that same wrong place. Kalimdor's true rect is now worked
  out from its zones (their rects on Kalimdor's map and on the world map, which are right, as the player arrow is)
  and the outline placed there. /pfmap shows both rects. Tested with stand-in data shaped like yours.
- Stats panel: the mouse wheel glides (as in pfUI's settings window). Tested.
- Clock: the stopwatch's title and close button no longer fade out; "Show Stopwatch" right under "Alarm Enabled".

### Checks in build 68 (offline)
Full suite, exit 0: all six built-in profiles and the all-options-on run: 236 scenario checks passed, 0 failed; 0 pfUI errors; 0 of 137 modules / skins failed to load; 0 layout findings in 66 windows; 0 protected changes in combat; 0 taint findings not allowed.

### In-game checklist for build 68
1. World map: hover Kalimdor: its outline on Kalimdor (if not: /pfmap and send the lines).
2. Stats panel wheel; stopwatch title; clock options.

## Build 67

- Outfitter: an outfit's tick follows whether its items are on: taken off by hand with the window closed, the tick
  goes, and one click puts the outfit on again (it took two). Tested.
- Equipment Manager: removed on 1.14 (its settings page too); Outfitter takes its place.
- Stats panel: a slim scroll bar of its own (in the game the client's own scroll bar code kept the template's bar
  hidden); a click or drag on it scrolls. The resistance icons sit close together, centred over the cards.
- Clock: the stopwatch opens above the clock window (Blizzard marks it as moved by you as soon as it shows once, so
  build 66 left it where it was); "Show Stopwatch" has a tick like the other boxes; 24 Hour Mode and Use Local Time a
  row lower, the window taller.
- Help window: Blizzard's frame parts (border, title bar, backgrounds) hidden one by one; tested.
- Inspect: a slot's border takes the item's quality from the server (the colour of its link, as the tooltip shows
  it): a rare dagger had an epic border. Targeting another player opens the inspect window on them (the game closes
  it), out of combat.
- Inspect talents: the 1.14.2 client has no way to read another player's talents (no talent tab in its inspect
  window, no game function for it).
- World map outline: still beside Kalimdor in your screenshot. /pfmap (after hovering Kalimdor on the world map)
  prints what the correction saw, to find out why it does not apply.

### Checks in build 67 (offline)
Full suite, exit 0: all six built-in profiles and the all-options-on run: 234 scenario checks passed, 0 failed; 0 pfUI errors; 0 of 137 modules / skins failed to load; 0 layout findings in 66 windows; 0 protected changes in combat; 0 taint findings not allowed.

### In-game checklist for build 67
1. Outfitter: wear an outfit, close the window, take items off by hand, open: not ticked; one click wears it.
2. Stats panel scroll bar; clock and stopwatch; help window; inspect borders and switching targets.
3. World map: hover Kalimdor, type /pfmap, send the lines.

## Build 66

- World map: build 65's Kalimdor fix raised an error on every mouse move ("Usage: C_Map.GetMapInfoAtPosition"): the
  cursor's position was read as one value instead of two. Fixed, and the check no longer asks the game which map is
  under the cursor: the outline moves onto Kalimdor when the cursor is inside Kalimdor's area. An offline test now
  runs it with stand-in map data (Kalimdor moved onto its area, Eastern Kingdoms left alone, no error).
- Outfitter: gear changed by hand while an outfit is selected and worn now goes into that outfit, as in Outfitter
  (your video: the change was not kept). Tested.
- Auction house: Prev, the result count and Next on the page line under the list, as in your picture (Blizzard's own
  "Prev" / "Next" words back). The game lets a new page be asked for only every few seconds: the arrows are greyed
  until then (the "blocking" after the first click is likely that wait).
- Stats panel: the resistance icons stop left of the close button; the scroll bar shows (the measure of the list's
  height came out 0 while the cards were being laid out).
- Keybind mode: the highlight is exactly the button (no glow outside it).
- Clock: first opens centred above the bottom right panel; "Show Stopwatch" under "Alarm Enabled"; the stopwatch
  above the clock.
- Help window: pfUI's skin for it was never loaded on 1.14 (left out of the skin list): it is loaded now.
- Friends: the friend tooltip (name, level, zone) has pfUI's box.
- Unlock mode: the four nudge arrows show again (pfUI's button skin hid their arrow pictures).
- The outfit name at the top middle of the screen ("test2") is now Outfitter's button, as on 1.12: a small box with
  the outfit worn ("No outfit" when none); a click lists your outfits, picking one wears it. It moves in unlock mode
  (Unlock, drag "pfOutfitterDisplay"); Character > Outfits > "Outfit Button On Screen" hides it. Tested.

- Unlock mode without the settings window: Ctrl+Shift+U opens and closes it (set once when that key is free; Key
  Bindings > "pfUI: Unlock Mode" changes it), also /unlock. Not in combat (it moves locked frames): it says so.
- Unlock mode undo / redo: Ctrl+Z puts back what the last change moved (a drag, a scale, a reset, the arrows), Ctrl+Y
  (or Ctrl+Shift+Z) does it again; up to 50 steps while unlock mode is open; also as key bindings. Tested.

### Checks in build 66 (offline)
Full suite, exit 0: all six built-in profiles and the all-options-on run: 232 scenario checks passed, 0 failed; 0 pfUI errors; 0 of 137 modules / skins failed to load; 0 layout findings in 66 windows; 0 protected changes in combat; 0 taint findings not allowed.

### In-game checklist for build 66
1. World map: no error; Kalimdor's outline on Kalimdor.
2. Outfitter: select a worn outfit, change an item by hand, switch away and back: the change is kept.
3. Auction house page line; stats panel scroll bar and resistance icons; keybind highlight; clock; help window;
   friend tooltip; unlock mode arrows.
4. Ctrl+Shift+U: unlock mode; drag a frame, Ctrl+Z puts it back, Ctrl+Y moves it again.

## Build 65

- World map: Kalimdor's outline is placed onto Kalimdor instead of hidden. The game draws it beside Kalimdor (also
  without pfUI); after each time the game places it, pfUI moves it onto the area the game gives for Kalimdor on the
  world map (C_Map.GetMapRectOnMap: the data its zones and the player arrow are placed by). Eastern Kingdoms' outline
  is right and stays as the game draws it; the zone outlines too. Not testable offline (the mock has no map data):
  to be checked in the game. If the area data is missing, the outline is hidden as in build 64.

### Checks in build 65 (offline)
Full suite, exit 0: all six built-in profiles and the all-options-on run: 220 scenario checks passed, 0 failed; 0 pfUI errors; 0 of 136 modules / skins failed to load; 0 layout findings in 66 windows; 0 protected changes in combat; 0 taint findings not allowed.

### In-game checklist for build 65
1. World map: hover Kalimdor: its outline on Kalimdor, the size of Kalimdor; hover Eastern Kingdoms: as before.
2. Build 64's checklist below.

## Build 64

- Outfitter: a click on an outfit's name does what its tick does (puts the outfit on, or takes it off) and selects it,
  so its slot ticks show on the character; taken off, it is unselected. (Your "clicking on an option text also
  selects it" was meant for Outfitter.)
- pfUI's settings: build 63's "a click on a setting's text ticks it" is taken back; the settings window is as before.
- Outfitter's window: its border now meets the character window's border at the same top and bottom (build 63 lined
  up the windows, but pfUI draws a window's border a few pixels outside it, so Outfitter's stood out above and below).
  Tested: the two borders' tops and bottoms match.
- Colour settings: the game's colour picker calls pfUI's "save" whenever its colour is set, also later while closed, by
  anyone (another addon, the game). pfUI's save was left behind and wrote that colour into the colour setting last
  opened: your action bars' background colour turned black (the eagle was there, tinted black). A colour is saved
  only now when Okay is pressed, once. Opening the picker also saved the colour with the slider's old opacity
  (your 0.5 became 1): no longer. Tested both. Your bar background colour stays black until set again (right-click
  the Color line: Reset to Default).
- Auction house: the page arrows (and the result count between them) on the title line's left end; under the
  filters they ran into the filter list, on the bid line into your money.
- Stats panel: its scroll bar always shows (the bar's template hid it when it found nothing to scroll; in the game it
  stayed hidden with the cards past the bottom).
- Keybind mode: a lighter highlight (fill, 1 px border, soft glow).
- World map: 0.65 by default (the smallest the top row fits; 0.7 was too big; a map still at 0.7 goes down once).
  Kalimdor's outline on the world map is the game's own (your screenshot without pfUI): on the world map the outline
  is hidden now, the zone outlines on a continent's map (right, as your video shows) stay.
- Radio: its "Press Ctrl+C to copy the URL" window gets pfUI's box when it opens.

### Checks in build 64 (offline)
Full suite: four built-in profiles 220 of 220; Nostalgia and the all-options-on run failed one check each, the new Outfitter border check (0.6 and 1 px off: those profiles draw borders thicker than the width it was placed by). Fixed (the width is read from the border itself) and both runs again: 220 passed, 0 failed. In all runs: 0 pfUI errors; 0 of 136 modules / skins failed to load; 0 layout findings in 66 windows; 0 protected changes in combat; 0 taint findings not allowed.

### In-game checklist for build 64
1. Outfitter: click an outfit's name: it goes on and its slots are ticked on the character; click again: it comes off.
   Its window's border level with the character window's, top and bottom.
2. Reset the bar background colour (right-click Color: Reset to Default), then edit a colour and press Okay / Cancel.
3. Auction house page arrows; stats panel scroll bar; keybind highlight; map size and outline; radio's copy window.
4. Build 63's checklist below.

## Build 63

Your build 62 reports.

### Outfitter
- Switching outfits greyed the items until a relog and did not switch them: every move was sent at once, before the
  game had finished the one before. Outfits now go on one item at a time with the game's own EquipItemByName (from the
  bags or another slot), each move after the game has unlocked the item before it (ITEM_LOCK_CHANGED). The test runs
  it the same way and fails if a move is sent while an item is still locked.
- The window is level with the character window, top and bottom.
- As asked: no title, no About / Options / Outfitter tabs and no Options page (the options are in pfUI's settings,
  Character > Outfits), no minimap button or its option; Outfitter's button a little bigger and centred over the slot
  under it; the menu's lines start at one left edge.

### Settings window
- (A click on a checkbox setting's text ticked it: taken back in build 64, it was meant for Outfitter.)
- Its scroll bars are pfUI's cyan; the other windows keep theirs.
- Share window: the N/A button raised an error when clicked; it does nothing (and starts disabled) until there is
  something to decode or encode.

### Scroll bars, keybind mode, trinket bar
- Lists that move by whole rows (auction house, who list, quest log, ...) could not be scrolled to their start or end:
  the smooth scroll moved their bar a little at a time, and the game puts such a bar back on a whole row, so it stalled
  short. It now moves those a row at a time. (The offline mock now snaps such bars as the game does; the test scrolls
  the who list to both ends.)
- Keybind mode: the hovered button is covered: a fill in the highlight colour, a 2 px border and a glow round it.
- Actionbar > Trinkets > Button Spacing: the room between the two trinket buttons (and the menu's buttons).

### Windows
- Clock: first opens above the bottom right panel (until you move it); the stopwatch above the clock; "Show
  Stopwatch" on the "Alarm Enabled" line, its box in the column of the boxes below.
- Shop (RavenCraft): every card the same pfUI box. An item with a picture had the picture's own grey rounded frame
  drawn in: the picture now sits inside the box with that frame cropped away (again each time the shop sets a picture).
- Help window: 1.14's help is a web page in a window (not 1.12's pages of buttons, which pfUI's skin was written for):
  the window gets pfUI's box and the page's grey background tiles go.

### Friends window
- The title is anchored at the window's top (1.14's own anchor for that name is the window's bottom), and the Who
  page's search box fills its box instead of reaching 6 px over the buttons under it. (Build 62's offline check listed
  both; the check also took the Raid page's description, which wraps onto lines of its own in the game, for cut text:
  fixed in the check.)

### World map
- Its size stays between what the top row needs and what the screen holds (your video: the row spilled out of a small
  map, and the map grew past the screen).
- The yellow area outline: in your video it sits a tenth of the map to the left at every size, with the right height:
  the game's own outline for that map, not pfUI's resize (which would scale it, not shift it). Map > "Outline The Area
  Under The Cursor" turns it off. Whether it is right on the zone maps (a continent's zones) is to be checked.

### Open (need the game)
- Inspect: the text of /pfcompat inspect after a failed inspect.
- Whether RavenCraft / CapyCraft keep Turtle WoW's spawn numbers (AutoMarker's built-in packs): /am get on a raid
  trash mob.
- Spell hit in the stats panel against the gear's spell hit.
- The map outline on a continent's zones; the drop-down boxes of the map's top row (faint in your video).

### Checks in build 63 (offline)
Full suite, exit 0: all six built-in profiles and the all-options-on run: 218 scenario checks passed, 0 failed; 0 pfUI errors; 0 of 136 modules / skins failed to load; 0 layout findings in 66 windows; 0 protected changes in combat; 0 taint findings not allowed.

### In-game checklist for build 63
1. Outfitter: switch between two outfits with different items; the items move, none stays grey.
2. Outfitter's window level with the character window, its button over the slot; the menu.
3. Auction house and other lists scroll to their first and last row.
4. Settings: click a setting's text; cyan bars; Share window's N/A button.
5. Keybind mode highlight; trinket button spacing.
6. Clock and stopwatch placement; the shop's cards; the help window; the map's size limits and outline setting.

## Build 62

Your reports after build 61.

### Settings
- Combat > Auto Marker and Combat > Proc Alerts were never in the settings on 1.14: they sat in the block that only
  shows with the Nampower DLL (since builds 53 and 55). They are there now. The settings search also finds a page by
  its name ("proc", "trinkets", ...), as some pages hold buttons only.

### Outfitter as on 1.12
- Its own window right of the character window (and of the stats panel, which stays), opened with Outfitter's button
  (its pfUI look) above the right slot column or /outfitter, tabs Outfitter / Options / About under it.
- Groups as Outfitter's: Complete wardrobes (every slot ticked; worn alone), Mix-n-match and Accessories (worn over
  it; the outfit's menu moves one between the two), Special occasions. Each outfit has a tick (wear / take off) and an
  arrow (its menu). A click on an outfit selects it: ticks on the character's slots choose its slots, with Enable all
  / Enable none at the top of the character window; another click unselects.
- The outfit's menu: its name, Rename (Disable for a special one), Key Binding > Outfit 1 to 10, Delete, Update to
  current, Mix-n-match / Accessories, and Bank: Deposit all items, Deposit unique items (no other outfit uses them),
  Withdraw items (with the bank open; greyed otherwise).
- New Outfit: Name and "Optimize for": Use Current Outfit, Create Empty Outfit, or a stat (Stats, Melee, Healing and
  Spells, Regeneration, Resistances, Trade Skills): the bags' and worn items with the most of it, read from the items'
  tooltips as Outfitter did (so "Equip:" bonuses and the server's own items count; items with red lines are left
  out; the best two-hander against the best main hand and off hand together).
- Options: Show Minimap Button (Outfitter's; a click lists the outfits, dragging moves it), Remember cloak and helm
  settings, Show key binding outfit changes, Display current outfit in small window, Hide disabled outfits from list,
  and pfUI's two (special outfits by themselves, outfits for the target). Also in Character > Outfits.
- Outfits of earlier builds: their accessory outfits are in Accessories; the keys Outfit 1-10 wear the n-th outfit
  until one is given a key in its menu.
- An item no longer in the bags is named in the chat, as is a change that waits for the end of combat.
- The character's name stays centred over the character with the side panels open; no line between window and panel.

### Friends, keybind mode, panel, auction house, scroll bars
- Friends list: an online friend raised an error (pfUI coloured 1.12's numbered rows; 1.14's list fills pooled rows).
  The rows read as on 1.12, "Name - Zone" / "Name - Offline" with the level and class or last seen under it, and
  Remove Friend / Group Invite are back under Add Friend / Send Message (for the selected friend).
- Keybind mode: the button under the cursor lights up by the cursor's position (as the keys already worked): the
  mouse-over event never reached the covers in the game, so build 61's highlight never showed.
- Clicking the gold (or bag space) opens the bags and closes them again (1.14's "open all bags" only opens).
- Auction house: room from the screen's left edge (Blizzard's own window placement setting); the page arrows are on
  the bid line, left of Bid, with the result count between them.
- Scroll bars reach both ends: the bar takes the hidden arrows' place, and its thumb is as tall as the game's.
- Stats panel: its scroll bar is drawn over the cards, which leave it room. Glancing below 300 weapon skill uses the
  game's formula (Turtle WoW's showed "-100%" at level 1).
- Trinket queue window in front of pfUI's settings, its lines apart; the trinket bar shows the action bars' slot
  background (the button's own dark box covered it).

### World map
- Laid out as your 1.12 map: Switch to current zone, Continent, Zone and Zoom Out in one row at the top; Cursor and
  Player coordinates under the map; the Battle Map menu (1.14 only) in the middle under it.
- The yellow area outline in the wrong place on the smaller map: not found offline (in the game's code the outline is
  drawn in the map's own units, which a smaller window does not change). If it is still off, the setting
  Map > Scale at 1.0 is the game's own size.

### Radio and inspect
- Everlook Broadcasting's drop down (and its Discord button): skinned when it appears (it is made on the first open,
  after the minimap button, so it stayed Blizzard-looking).
- Inspect: the enchant texts are drawn again when the game says the inspected player's items are ready. On your
  screenshot the game's own tooltip of the weapon had no enchant line either: the server had not sent it then.

### Open (need the game)
- Inspect: the text of /pfcompat inspect after a failed inspect.
- Whether RavenCraft / CapyCraft keep Turtle WoW's spawn numbers (AutoMarker's built-in packs): /am get on a raid
  trash mob.
- Spell hit in the stats panel against the gear's spell hit.
- The world map outline; the shop and transmog windows (your screenshots: say what should change).

### Checks in build 62 (offline)
All six built-in profiles and the all-options-on run: 211 scenario checks passed, 0 failed; 0 pfUI errors; 0 of 136 modules / skins failed to load; 0 protected changes in combat; 0 taint findings not allowed; layout: the 9 Friends window findings described below. (The all-options run first failed one check, the keybind highlight test picking a cover on a hidden bar; the test now takes a shown one.)
The offline layout check lists the Friends window's title and the Who box: the mock now opens the Friends window
fully (missing Battle.net stand-ins made it stop before), and it measures a second, bottom-anchored title the game
does not show. The Who box against the buttons under it is to be checked in the game.

### In-game checklist for build 62
1. Settings: Combat > Proc Alerts and Auto Marker; the search finds "proc".
2. Outfitter: the button above the right slots, the window beside the stats; New Outfit with Optimize for; click an
   outfit and tick slots; its menu (Key Binding, Bank at the bank); Options and the minimap button.
3. Friends with an online friend (no error), Remove Friend / Group Invite.
4. Keybind mode highlight; gold click twice; auction house spacing and page arrows; scroll bars to both ends; stats
   panel scroll bar.
5. World map row and coordinates; the area outline.
6. Trinket queue window in front of the settings; trinket bar background; the radio's drop down.

## Build 61

Your build 60 report, three batches.

### Keybind mode, character window, Friends, clock
- Keybind mode (hoverbind) lights the button under the mouse (a frame in the highlight colour) and no longer prints
  false "overridden by CLICK pf..." lines.
- The stats panel and the outfits panel are inside the character window's border now: the border grows round them
  (one helper, `pfUI.api.ExtendWindow`), so they are no longer a separate, taller box. The cards' titles are centred.
  Glancing blows stay between 0 and 100 %.
- Friends window: the status drop down is hidden on 1.14 (it does nothing there); the Who list's drop down has one
  box, in pfUI's colours.
- Who list (and the other row lists: quest log, skills, reputation, ...) glide with the mouse wheel, as the
  other windows.
- Clock window: the time is centred, the stopwatch button sits in the corner.

### Auction house, scroll bars, trinket bar, map, outfits, model zoom
- Auction house: the search row (name, level range, rarity, usable, search) is one line of the same height.
- Scroll bars are wider: General > Appearance > Scroll Bar Width (12 px by default). The game's own scroll bar art
  behind them (quest window and others) is hidden.
- Trinket bar and its menu: the action bars' slot background (the eagle in your case) and the glow on mouse-over.
- World map: smaller again; it can be resized as on 1.12 (the scale setting is back, 0.7 by default). The map is
  drawn smaller by resizing, not scaling (the 1.14 map needs its own scale), so check in game that the zone outline
  under the mouse stays on the right spot.
- Outfits laid out as Outfitter on 1.12: three groups that fold away (complete outfits, accessories, special
  occasions), each outfit with a tick (worn) and an arrow opening its menu (wear / take off, rename, update from what
  you wear, choose slots, disable, delete), and New Outfit under the list opening a small dialog (name, complete or
  accessories, start from what you wear or empty). A click on an outfit's name wears it. While its slots are chosen,
  the ticks show on the character window's slots and the button reads Done. An item no longer in the bags is named in
  the chat, as is a change waiting for the end of combat.
- Character and inspect windows: the mouse wheel zooms the model again.

### Open (need the game)
- Inspect: the text of /pfcompat inspect after a failed inspect.
- Whether RavenCraft / CapyCraft keep Turtle WoW's spawn numbers (AutoMarker's built-in packs): /am get on a raid
  trash mob.
- Spell hit in the stats panel against the gear's spell hit.

### Checks in build 61 (offline)
All six built-in profiles and the all-options-on run: 180 scenario checks passed, 0 failed; 0 pfUI errors; 0 of 136 modules / skins failed to load; 0 layout findings in 66 windows; 0 protected changes in combat; 0 taint findings not allowed.

### In-game checklist for build 61
1. Keybind mode (/hoverbind): the hovered button lights up.
2. Character window: stats and outfits inside its border, card titles centred; mouse wheel zooms the model (also
   inspect).
3. Outfits: New Outfit, name, Okay; click the name to wear; the arrow's menu; fold a group.
4. Auction house search row in one line; quest window scroll bar without Blizzard's art; scroll bars wider.
5. Trinket bar: slot background and glow; world map size and the zone outline under the mouse.
6. Friends: no status button, Who drop down with one box, Who list glides; clock centred.

## Build 60

### Outfits button clear of the close button; the offline layout check sees pfUI's own buttons again
- The layout check leaves out what the same windows show with pfUI's skins off (Blizzard's own layout). That run
  has pfUI's modules on, so a finding with a frame a module adds (the Outfits button, build 56) was in both and left
  out: the Outfits button sat over the character window's close button (15 x 5 px) without a finding. Findings with
  one of pfUI's own frames (pf...) are never left out now.
- The Outfits button moved to the top left of the character window (where the portrait was): clear of the close
  button and of the centred name and level line (a long race and class reached it at the top right).
- The windows of the layout check open the game's way where the game's window manager places them (ShowUIPanel),
  as in the game: 66 windows, nothing new.
- The game's own errors in the mock were compared with pfUI's skins on and off: none comes from the skins.

### Open (need the game)
- Inspect: the text of /pfcompat inspect after a failed inspect.
- Whether RavenCraft / CapyCraft keep Turtle WoW's spawn numbers (AutoMarker's built-in packs): /am get on a raid
  trash mob.
- Spell hit in the stats panel against the gear's spell hit.

### Checks in build 60 (offline)
Same suite as build 61 (build 60 was released with the run from build 59 plus the new checks, all passing).

### In-game checklist for build 60
1. The Outfits button at the top left of the character window, the close button free.

## Build 59

### A second window no longer opens under the stats or outfits panel
The game's window manager places a second window (spellbook, talents, quest log, ...) right of the character window
by the width it knows for it (353). pfUI's stats panel (build 52) and outfits panel (build 56) sit there, so the
second window opened under them. While one of them shows, the character window is given that much more width with
Blizzard's own SetUIPanelAttribute(CharacterFrame, "width", ...) and the open windows are placed again
(UpdateUIPanelPositions); on the other tabs it has the game's width again. One helper,
`pfUI.api.ReserveWindowSpace(window, key, width)` (each panel reserves its own, the widest counts; out of combat).
Found with the mock's window manager working since build 58 (it cannot place windows itself, its screen has no size:
the width it uses is tested).

### Open (need the game)
- Inspect: the text of /pfcompat inspect after a failed inspect.
- Whether RavenCraft / CapyCraft keep Turtle WoW's spawn numbers (AutoMarker's built-in packs): /am get on a raid
  trash mob.
- Spell hit in the stats panel against the gear's spell hit (GetSpellHitModifier has no documentation and no use in
  Blizzard's own code for 1.14 to compare with).

### Checks in build 59 (offline)
0 syntax errors; unit tests 237/237; mock session 161/161 checks (new: the window manager's width for the
character window covers the stats panel while it shows, the game's own width on the other tabs); 0 pfUI errors, 14
documented exceptions and 0 not-allowed taint, 0 layout findings in the default session, all six profiles and with
every option on.

### In-game checklist for build 59
1. Open the character window, then the spellbook (or talents): the spellbook opens right of the stats panel.
2. Character window > Outfits, then the spellbook: right of the outfits panel.

## Build 58

### Inspect: the steps are recorded
Reported since build 50: for some players (a night elf woman) the inspect window does not open with pfUI loaded,
works without it, and /pfcompat log showed no error. Followed offline:
- The window opens in steps: InspectUnit -> InspectFrame_Show (CanInspect, NotifyInspect, the window's unit) -> the
  server's INSPECT_READY with that unit's GUID -> ShowUIPanel. pfUI never inspects on its own (no NotifyInspect or
  ClearInspectPlayer of its own), and its unit frames open the game's own menu through the secure "togglemenu".
- The whole way now runs in the mock client for a night elf target with pfUI and its Inspect skin loaded, and the
  window opens without an error. (The mock could not open any panel before: ShowUIPanel asks the shop window, which
  the mock did not have; it has a closed stand-in now, so windows opened the game's way are tested.)
- So the cause is in the game, where something else answers or clears the inspection; pfUI now records each step
  (hooks only): InspectUnit with the unit's name, race, sex, GUID, CanInspect and range, NotifyInspect,
  ClearInspectPlayer and where it was called from, INSPECT_READY with the GUID it came for against the window's
  unit, the window shown or hidden, and blocked actions. When the window has not opened three seconds after
  InspectUnit, one chat line says so; /pfcompat inspect shows the steps.
- /pfcompat log keeps the game's own errors too now (marked "(game)"): an error in Blizzard's inspect code caused by
  something else was not listed before ("no pfUI errors recorded").
- With windows opening the game's way in the mock, the Reputation tab was checked for the first time: pfUI's "All"
  collapse button had a 14 px box in a 13 px row (a pixel over); its row is 18 px now.

### Open
- Inspect: the text of /pfcompat inspect after a failed inspect.
- Whether RavenCraft / CapyCraft keep Turtle WoW's spawn numbers (AutoMarker's built-in packs): /am get on a raid
  trash mob.
- Spell hit in the stats panel against the gear's spell hit.

### Checks in build 58 (offline)
0 syntax errors; unit tests 237/237; mock session 159/159 checks (new: inspect of a night elf target opens
the game's way without an error, the trace records the steps, a window that did not open is reported in chat);
0 pfUI errors, 14 documented exceptions and 0 not-allowed taint, 0 layout findings (65 windows now: two more open
the game's way) in the default session, all six profiles and with every option on.

### In-game checklist for build 58
1. Inspect the player whose window did not open: if the chat says it did not open, send the text of
   /pfcompat inspect (it opens in a box to copy).

## Build 57

### Turtle WoW content on RavenCraft and CapyCraft
Builds 52 to 55 took Turtle WoW's content for something the 1.14 servers do not have; RavenCraft and CapyCraft
(Capybara Paradise) are Turtle WoW servers for the 1.14 client, so it is all used now:
- **`pfUI.api.IsTurtleServer()`**: one check for Turtle WoW's content. General > Interface > Server > Turtle WoW
  Content: automatic (the realm's name: Turtle WoW's realms, RavenCraft, CapyCraft / Capybara, Mysteries of Azeroth;
  or Turtle WoW's own windows: its shop, transmog, radio), always, never.
- **Auto marker**: AutoMarker's own packs (1,808 mobs of Turtle WoW's raids and dungeons, 365 packs in order) are
  built in (`automarker_data.lua`, made by `tools/automarker_data.lua`). A Turtle WoW GUID is 0xF130 + creature ID +
  spawn number; a 1.14 GUID is Creature-0-server-instance-zone-creature-spawn: mobs are known by creature ID and
  spawn number (its low 24 bits), which both carry, and packs made with /am are kept that way too (the instance
  part changes with every instance). The encounter rules that knew mobs by GUID pattern now know them by creature
  ID: Domo's adds, Gnarlmoon's owls, Incantagos' seekers and affinities, Sanv Tas'dal's rift stalkers and
  netherwalkers, Rupturan's fragments, exiles and dirt mounds, Mephistroth's doomguards, Onyxia's hatchers, the
  Timbermaw Hold adds and Rotgrowl's kodiak, the Plague Gargoyles' packs on aggro, Buru's eggs (the mark of an egg
  that dies, from the combat log's raid flags, goes to the egg that comes back), Solnius' adds by priority, Lord
  Victor Nefarius. Left out: Echo of Medivh and the Queen in Karazhan (they needed SuperWoW's cast events).
  /am get shows the target's creature:spawn key and GUID, to compare with AutoMarker's packs.
- **Character panel**: Turtle WoW's own enchants count for missing enchant marks on a Turtle WoW server; its
  phases are taken as all open on Turtle WoW servers other than Turtle WoW's realms; the boss miss and glancing
  rows use Better Character Stats' Turtle WoW formulas there.
- **Proc alerts**: nothing to change: the Turtle WoW procs (Hot Streak, Arcane Rupture, Astral Boon, ...) were
  already in; they simply come on these servers.
- **Experience bar**: Turtle WoW's rested XP cap (1.13 levels instead of 1.5) on a Turtle WoW server.

### Open
- Inspect does not open for some players with pfUI (reported in build 50; waiting for a test with the Inspect skin
  off).
- Whether these servers keep Turtle WoW's spawn numbers (AutoMarker's packs depend on it): /am get on a mob of a
  pack, compared with automarker_data.lua.

### Checks in build 57 (offline)
0 syntax errors; unit tests 237/237; mock session 155/155 checks (new: Turtle WoW content always / never / by
RavenCraft's name; boss miss by Turtle WoW's or the 1.12 game's formula; a Turtle WoW-only enchant counted only on a
Turtle WoW server; AutoMarker's Orgrimmar pack marked from 1.14 GUIDs by creature and spawn; packs made with /am kept
by creature and spawn); 0 pfUI errors, 14 documented exceptions and 0 not-allowed taint, 0 layout findings in the
default session, all six profiles and with every option on.

### In-game checklist for build 57
1. In Molten Core (or any raid of AutoMarker's lists) target a trash mob, /am get: it names a pack; Shift+Ctrl over
   it marks the pack. If it says "in no pack", send the line /am get prints.
2. Character panel: a Turtle WoW-only enchant slot (Karazhan head, ...) marked when missing.

## Build 56

### New: Outfits (Outfitter built in, in place of the equipment manager)
pfUI's equipment manager is built on the game's equipment sets (C_EquipmentSet), which the 1.14 Classic Era client
has switched off, so it never showed. Outfitter (Baylord / John Stephen; pepopo978's version with Pepo's target
outfits) is rebuilt as the pfUI module `outfitter` (1.14 only) and takes its place (the equipment manager stands
down while Outfitter is on):
- **The panel**: the Outfits button on the character window opens a pfUI panel beside it (the stats panel steps
  aside meanwhile): Outfits (one worn at a time), Accessories (worn over it, several at once) and Special
  Occasions, each with its tick; New / New Acc. (named in the box above), Rename, Slots, Update, Delete. Slots ticks
  each slot of the selected outfit on the character window itself, as Outfitter did: a ticked slot keeps what is
  worn there now (or "empty"). The tooltip lists an outfit's items.
- **Special occasions**, worn over the others while they apply, in Outfitter's order: Argent Dawn zones, city,
  battleground, Alterac Valley, Arathi Basin, Warsong Gulch, Pepo's target outfits (trash, beast / undead / demon
  trash, critter, level 63, boss; Pepo's boss trash list), the class's stances, forms, aspects, Shadowform, Stealth,
  Ghost Wolf, Evocation, then dining, swimming, riding and dead. When one ends its slots go back to the outfits worn,
  or to what was worn before it. Each can be switched off with its tick; Character > Outfits switches them all and the
  target outfits.
- **Wearing**: an outfit keeps each item's link (its enchant too) and finds it in the bags or another slot (rings,
  trinkets, weapons swap). Armour cannot change in combat, dead or while casting: those changes wait and happen as
  soon as possible; weapons change in combat. An outfit can empty a slot (into a free bag slot).
- The outfits worn are shown on screen (moved in pfUI's unlock mode; Character > Outfits), key bindings for the
  first ten outfits (Key Bindings > pfUI: Outfits), /outfitter [name].
- Left out: Outfitter's Ace2 libraries, minimap button, stat-based outfit builder and item-by-stat sorting. Saved per
  character in `pfUI_outfitter`.

### Open
- Inspect does not open for some players with pfUI (reported in build 50; waiting for a test with the Inspect skin
  off).

### Checks in build 56 (offline)
0 syntax errors; unit tests 237/237; mock session 149/149 checks (new: special outfits made, a new outfit from what
is worn, wearing from the bags, only the weapon in combat and the rest after, the riding outfit and the gloves worn
before coming back, Boss / Level 63 by target, the panel with the stats panel aside, the equipment manager standing
down); 0 pfUI errors, 14 documented exceptions and 0 not-allowed taint, 0 layout findings in the default session,
all six profiles and with every option on (the Outfits button first sat 4 px past the window's right edge: moved in).

### In-game checklist for build 56
1. Character window > Outfits: New with a name (from what you wear); change some gear, New again; tick each to swap.
2. Select Riding, Slots, tick the gloves / trinket while wearing your riding ones; mount and dismount.
3. In combat change outfits: the weapon now, the armour when combat ends.

## Build 55

### New: Combat > Auto Marker (AutoMarker built in, /am)
AutoMarker (MarcelineVQ / Weird Vibes) rebuilt as the pfUI module `automarker` (1.14 only):
- AutoMarker needed SuperWoW or Nampower to mark a mob by its GUID without pointing at it. The 1.14 client marks
  only through unit names, so a pack is marked through what the client can point at: the target, the mouse-over,
  the target's target, every visible nameplate and the group members' targets (nameplates on reach a whole pack).
- Its built-in packs (about 1,800 mobs) name each mob by its Turtle WoW spawn GUID, which other servers number
  differently: not carried over. Packs are made with its commands (/am set, add, sweep, remove, clear) and kept per
  realm (`pfUI_automarker`, account wide); /am mark, next, markname, clearmarks; Shift+Ctrl or Shift+Alt over a mob
  marks its pack; Key Bindings > pfUI: Auto Marker.
- Clear marks puts each mark on the player and takes it off: that reaches marks on units the client cannot point
  at.
- Encounter rules that know mobs by name are kept (by their English names): the Core Hound with the most health
  gets the skull (Molten Core); Flame Keepers, Ironbark Protectors, Spawn of Fankriss and Soldiers of the Frozen
  Wastes take the next free mark; Razuvious' understudies, Anub'Rekhan's crypt guards, Faerlina's adds, the Skeram
  clones and Arlokk get the marks of AutoMarker's packs for them, in GUID order; Jed Runewatcher is announced. The
  rules that knew mobs by Turtle WoW GUID patterns (Karazhan, Rock of Desolation, Timbermaw Hold, Buru's eggs,
  Domo's adds, Onyxia's whelps) are left out.
- Marking alone needs nothing on 1.14 (AutoMarker replaced the unit menu functions for it). In a raid only its leader
  and assistants can mark (said once in chat).

### Open
- Inspect does not open for some players with pfUI (reported in build 50; waiting for a test with the Inspect skin
  off).
- Next: Outfitter (replacing the equipment manager).

### Checks in build 55 (offline)
0 syntax errors; unit tests 237/237; mock session 137/137 checks (new: a pack keeps each mob's mark, marking it
again through the target and a nameplate, Shift+Ctrl over a mob, clear marks, markname skull first, no marks from a
raid member without lead or assist, Razuvious' understudies in GUID order); 0 pfUI errors, 14 documented exceptions
and 0 not-allowed taint, 0 layout findings in the default session, all six profiles and with every option on.

### In-game checklist for build 55
1. Nameplates on, mark a pack by hand, target each mob and /am set mypack, /am add (or /am sweep and hover them).
2. Clear marks, then Shift+Ctrl over one of them: the whole pack gets its marks back.
3. /am markname <name>, /am clearmarks; the key bindings under pfUI: Auto Marker.

## Build 54

### New: Actionbar > Trinkets (TrinketMenu built in)
TrinketMenu (Gello, Torio; jrc13245's 3.5) rebuilt as the pfUI module `trinketmenu` (1.14 only):
- **The bar**: the two worn trinkets as secure item buttons (`type = item`, `item = 13 / 14`): on 1.14 an item is
  used only by a click or key binding on such a button; TrinketMenu called UseInventoryItem. Key Bindings > pfUI:
  Trinkets (CLICK bindings of Bindings.xml). Alt+click switches the slot's auto queue (an empty `alt-type` uses
  nothing). Cooldowns with pfUI's numbers, the key binding, a gear for the auto queue (grey: waiting for a Delay,
  red: paused), the trinket waiting to go in. Moved in pfUI's unlock mode; its size and order change out of combat
  only (secure buttons; queued with AfterCombat).
- **The menu**: the bags' trinkets around the bar on mouse-over (side, columns, only with Shift, keep open). Left
  click: top slot, right click: bottom slot. Swaps happen at once out of combat (EquipItemByName); in combat, dead or
  casting they wait and happen as soon as possible.
- **The auto queue** with TrinketMenu's rules (ready = within 30 seconds; Priority; Delay; Pause Queue while the worn
  one is ready; merged list for both slots; the end mark), checked every second; a window (/trinketmenu, /tm, or
  the settings page) for each slot's list, its order and each trinket's flags, and profiles (save / load / delete).
- Not taken over: TrinketMenu replaced UseInventoryItem and UseAction to notice a use (cooldown events tell here),
  its minimap button, its own docking and rotating (pfUI's unlock mode), its Nampower / SuperWoW paths.
- Saved per character in `pfUI_trinketmenu`.

### Open
- Inspect does not open for some players with pfUI (reported in build 50; waiting for a test with the Inspect skin
  off).
- Next: AutoMarker, Outfitter (replacing the equipment manager), one per build.

### Checks in build 54 (offline)
0 syntax errors; unit tests 237/237; mock session 129/129 checks (new: secure item buttons for slots 13 / 14, a
swap at once out of combat and after combat in combat, the menu with the bags' trinkets, the auto queue: next ready
trinket on cooldown, a ready one stays, Priority, Pause Queue; the queue window); 0 pfUI errors, 14 documented
exceptions and 0 not-allowed taint, 0 protected frame changes in combat, 0 layout findings in the default session,
all six profiles and with every option on (the menu test sets "only with Shift" itself).

### In-game checklist for build 54
1. The trinket bar shows your two trinkets; clicking one uses it (also in combat); bind keys in Key Bindings.
2. Mouse over the bar: the bags' trinkets; left / right click swaps into the top / bottom slot; in combat the swap
   happens when combat ends.
3. /tm: put trinkets in order for a slot, tick Auto Queue; use the worn one: the next ready one goes in.

## Build 53

### New: Combat > Proc Alerts (ProcDoc built in)
ProcDoc shows big pulsing pictures around the character while a proc is up, with the seconds left and a sound.
Rebuilt as the pfUI module `procdoc` (1.14 only):
- Its proc lists (33 buff procs and 12 spell procs over the classes), alert styles (top, sides, single side,
  rotated), pictures and sound are kept: `procdoc_data.lua` and `img/procdoc/`, made by `tools/procdoc_data.py`
  from the addon (the README's .png screenshots are left out: the game cannot load .png).
- Buffs: ProcDoc read each buff's tooltip several times a second (1.12 has no buff names); 1.14's UnitBuff gives
  the name, stacks and end time, read on UNIT_AURA only. Hot Streak's stacks (3 / 4 / 5) keep their own pictures.
- Spells that become usable (Overpower, Riposte, Execute, Revenge, Counterattack, ...): ProcDoc looked for the
  spell's icon path on the action bars, which 1.14 reports as a file number; IsUsableSpell asks about the spell
  itself, on a bar or not. Judgement and Hammer of Justice: in combat, whenever their cooldown is over.
- The pulse follows the time, not the frame rate; the sound plays on the effects channel (ProcDoc changed the
  game's volume setting around it).
- Settings: sound, seconds left, opacity and size range, pulse speed, height and side distance (live), a switch for
  each of the class's procs, a Test button.
- Some procs are Turtle WoW's own (Arcane Rupture, Flash Freeze, Hot Streak, Astral Boon, ...): they never come on
  other servers and do nothing there.

### Open
- Inspect does not open for some players with pfUI (reported in build 50; waiting for a test with the Inspect skin
  off).
- Next: TrinketMenu, AutoMarker, Outfitter (replacing the equipment manager), one per build.

### Checks in build 53 (offline)
0 syntax errors; unit tests 237/237; mock session 118/118 checks (new: proc lists loaded, a buff proc's alert
with ProcDoc's picture, one sound, the pulse, the seconds left, hidden when the buff goes; a spell proc shown while
usable and hidden after; a proc switched off shows nothing); 0 pfUI errors, 14 documented exceptions and 0
not-allowed taint, 0 layout findings in the default session, all six profiles and with every option on.

### In-game checklist for build 53
1. Combat > Proc Alerts > Test: each of your class's alerts for three seconds.
2. A real proc (Clearcasting, Overpower after a dodge, ...): the picture, the seconds left, one sound.
3. Change Height / Distance To The Sides: the alerts move.

## Build 52

### New: Character > Enchants & Stats (Better Character Panel and Better Character Stats built in)
The two 1.12 addons replaced the game's character window functions (CharacterFrame_OnShow, PaperDollFrame_OnShow,
PaperDollFrame_OnEvent, ...), needed the Nampower DLL to read items, and read most stats out of item, talent and
buff tooltips. Rebuilt as the pfUI module `charpanel` (1.14 only), hooks only:
- **Enchants beside the slots** (character and inspect windows): the enchant ID comes from the item link, its name
  and effect from Better Character Panel's database and translations (`charpanel_data.lua`, made by
  `tools/charpanel_data.py`: one private table instead of about 650 globals per language). The weapons' temporary
  enchants come from GetWeaponEnchantInfo (four values per weapon on 1.14; the player's only: the client gets no
  other player's). Texts left of the right column, right of the left column, around the weapons.
- **Missing enchants**: a red bar beside items that could carry an enchant and have none, by the addon's slot rules
  (item type, item level, phase; Turtle WoW-only enchants and later phases left out off Turtle's realms), with its
  minimum quality and level 60 options. Item data the client has not loaded yet is read again on
  GET_ITEM_INFO_RECEIVED.
- **Stats panel** right of the character window, with its Character tab: resistances across the top, then cards
  (Base Stats, Melee, Melee vs. Boss, Ranged, Spell, Spell Schools, Defense, Defense vs. Boss) in pfUI's own scroll
  frame. The numbers come from the client (UnitStat, UnitArmor, UnitAttackBothHands, UnitDamage, GetHitModifier,
  GetCritChance, GetSpellBonusDamage / GetSpellCritChance per school, GetSpellBonusHealing, GetManaRegen,
  GetSpellHitModifier, UnitDefense, GetDodge/Parry/BlockChance, GetShieldBlock), which also count talents and buffs;
  the boss rows use Better Character Stats' 1.12 formulas (miss, boss dodge, glancing loss, crit cap, crit -3%,
  avoidance -0.6% per kind). Updated at most once a frame on stat, item, aura and talent events.
- The game's stat boxes and resistance icons are hidden (they are in the panel; option) and the model grows into
  their space.
- With the 1.12 addons themselves loaded (as out of date AddOns) the module stays off.
- Mock client: UnitAttackBothHands / UnitRangedAttack stubs (Blizzard's paperdoll OnShow compared their nil, which
  stopped every hook after it in the mock).

### Open
- Inspect does not open for some players with pfUI (reported in build 50; waiting for a test with the Inspect skin
  off).
- Spell hit: shown as GetSpellHitModifier returns it; to be compared in game with the gear's spell hit.
- Next: ProcDoc, TrinketMenu, AutoMarker, Outfitter (replacing the equipment manager), one per build.

### Checks in build 52 (offline)
0 syntax errors; unit tests 237/237; mock session 107/107 checks (new: enchant database, enchant and temporary
enchant names, missing enchant mark and its quality filter, enchant text beside the chest slot, stats panel shown and
filled, the game's stat boxes hidden); 0 pfUI errors, 14 documented exceptions and 0 not-allowed taint, 0 layout
findings in the default session, all six profiles and with every option on.

### In-game checklist for build 52
1. Character window: enchants beside the slots; a red bar on an enchantable epic without enchant.
2. Apply a weapon oil / poison: its name under the weapon's enchant.
3. The stats panel beside the window: values match the tooltips of your gear (hit, crit, spell power).
4. Inspect a player: their enchants beside their slots.
5. Character > Enchants & Stats: switch categories off, reload.

## Build 51

### Reported in game and fixed
- **World map error on opening** (`map.lua:107 pfOrigSetMapToCurrentZone nil`, a build 50 regression) and the
  **area outline still in the wrong place**: on 1.14 pfUI no longer resizes or rescales the world map (it is
  still skinned and placed); the outline is right at the map's own size. The Map Scale option applies on 1.12
  only. "Switch to current zone" goes through one helper (C_Map on 1.14).
- **Search in the settings: "Unknown script element OnClick"**: 1.14.2 cannot tell a template's frame type; the
  scroll list made the result rows as Frames from a Button template. pfUI's row templates name their type now
  (scroll114 TEMPLATE_TYPES), and the mock client raises the same error the game does.
- **Keybind mode binds nothing**: the button under the cursor is now also found by position (IsMouseOver on
  each cover), not only by the cover's enter event, and the covers sit 10 levels above their buttons.
- **Mail**: the inbox list centred in the window; the send-mail parchment (SendStationery) removed.
- **Drop down highlight cut off on the right** (Modern theme and others): pfUI's config drop downs sit 2 px in
  from the row's edge.
- **Friends list Available / Away / Busy**: hidden when there is no Battle.net (it can do nothing then).
- **Clicking the FPS text**: opens the game's AddOns window (skinned), the same one as the game menu.
- **Scroll bars**: thumbs in the gold of button text (no cyan); the slim bars' thumb 7 px wide like the config
  window's; and every skinned free-scrolling window (macro grid, gossip, quest text, books, mail...) glides to
  where the wheel sends it, like the config window (SmoothScroll: Blizzard's own step, then a hook animates to
  it; wheel turns add up; dragging stops the glide). Row lists (Who, Friends, quest log) can only show whole
  rows and keep Blizzard's steps.
- **Macro window**: the character tab (18 slots) no longer scrolls (the grid area now includes Blizzard's 6 px
  margins); the general tab glides.
- **Auction house Rarity box**: Blizzard leaves it at the template's 40 px; it is 130 px wide with the rarity
  name inside and the "Rarity" label above it.
- **Spellbook tab highlight bigger than the icon**: the selected overlay covers the icon only.
- **GM-Mode**: one switch, "Enable GM-Mode" (off by default).
- **Server windows** (Ravencraft / Turtle WoW: shop, transmog, Everlook Broadcasting, barbershop): the skins are
  loaded now and wait for their frames (WhenExists). The Everlook minimap ring is found by its shape too (1.14
  reports textures as file numbers, not paths).

### New option
- **Chat > Text > Channel Names**: Short ([S], [G], [W], default) or Full ([Say], [Guild], [Whisper], [Party
  Leader]...), in the game's own words. Needs a reload.

### Open
- Inspect does not open for some players (night elf female reported) with pfUI; works without it, no error.
  Needs a test in game with the Inspect skin switched off (Thirdparty/Skins).

### Checks in build 51 (offline)
0 syntax errors; unit tests 237/237 (the menu test's stand-in widget no longer trips the measuring text); mock
session 97/97 checks (new: smooth scrolling, macro grid, rarity box, spellbook overlay, slim thumb width, chat channel
names, keybind mode by position); 0 pfUI errors, 14 documented exceptions and 0 not-allowed taint, 0 layout findings in
the default session, all six profiles and with every option on.

### In-game checklist for build 51
1. World map: opens without error; hover a zone: the outline sits on it.
2. Keybind mode: hover a button, press a key: bound.
3. Macro window: the character tab does not scroll; the general tab glides with the wheel.
4. Settings search: type a word, click a result: no error.
5. Auction house: the Rarity box shows "All" / the rarity inside it.
6. Chat > Text > Channel Names > Full, reload: [Say], [Guild], [Whisper].

## Build 50

### Reported in game and fixed
- **World map area highlight too small and to the top left** (confirmed in game: right with pfUI's map module
  off). pfUI resizes the map and asked Blizzard's canvas to refit at once, when the canvas could still read its
  old size; it refits again on the next frame now. Also: pfUI no longer replaces the global SetMapToCurrentZone on
  1.14 (a Blizzard name; 1.14 has none, so "Switch to current zone" errored): the box shows the player's zone by
  C_Map.GetBestMapForUnit.
- **Group boxes with silver borders** (System options, Key Bindings): 1.14.2 draws them with the tooltip's
  NineSlice border (TooltipBackdropTemplate), not a backdrop; SkinControls replaces that too. The Key Bindings
  skin has a 1.14 path (keyBindingRows' key1Button / key2Button, parent-key buttons); it no longer replaces the
  key buttons' mouse handlers.
- **Looking For Group drop downs** stop before the activity pictures; Blizzard's open list keeps its own width on
  1.14 (stretching the shared DropDownList1 left empty space and a highlight past the entries, and taints).
- **Gossip windows**: slim scroll bar (all 1.14 scroll bars now look like the config window's: thin track, accent
  thumb, no arrow buttons; wheel and drag scroll), the page box a few pixels outside the text.
- **Clock title** centred (an unnamed text, found by its text).
- **Keybind mode**: the key now binds to the button the cursor last entered (not GetMouseFocus), and the mode
  keeps its keys (pfUI's compat lets keys through frames with key scripts; not this one).
- **Bank items tinted red**: on 1.14.2 the compat stand-in for C_PlayerInfo.CanUseItem was IsUsableItem, which
  says no for items without a Use: effect (meat, cloth). It reads the item's tooltip now: a requirement in red
  (level, class, skill, proficiency) means unusable.
- **Bag search in the bank**: pfUI matches item names itself, in bags and bank.
- **Trade window frames inside frames**: inset frames lose their art without getting a box (the item rows have
  their own).
- **Fonts**: the uploaded fonts are full fonts that also hold Chinese characters (renamed "... (+ Chinese
  characters)") and are the defaults now: Myriad Pro for text, names and combat text, BigNoodleTitling for unit
  frames (saved choices are kept).
- **Highlight borders** (hover, selected tab, drop down arrow, check boxes) in the gold of button text by default;
  General > Appearance > Highlight Color offers the class colour.

### Answers
- GM-Mode: off by default; its page shows the module's switch ("Disable GM-Mode", on) and greys its settings.
- BoWEPGP's "unknown event CHAT_MSG_COMBAT_HOSTILE_DEATH": that addon registers a 1.12 event; not pfUI.
- Everlook Broadcasting and the Ravencraft Shop are the server's own windows: not skinned yet.

### Open
- Inspect does not open for some players with pfUI (works without it; no error). Being narrowed down in game.
- Macro window scrolling, auction house rarity box, spellbook tab highlight, the server's windows.

### Checks in build 50 (offline)
0 syntax errors; unit tests 237/237; mock session 85/85 checks (new: Switch to current zone); 0 pfUI errors, 14
documented exceptions and 0 not-allowed taint, 0 layout findings in the default session, all six profiles and
with every option on.

### In-game checklist for build 50
1. World map: hover a continent: the outline sits on it.
2. System options and Key Bindings: no silver borders.
3. Keybind mode: hover a button, press a key: bound.
4. Bank: no red tint on items you can use; bag search dims bank items too.
5. Fonts: after deleting the font settings (or on a new character) the new defaults; Chinese text shows.

## Build 49

### Errors reported in game and fixed
- **Bars / Unit Frames > Frames / search: `gui_pages.lua:23 ipairs nil`.** `Opts(...)` read `arg`, Lua 5.0's
  implicit vararg table. WoW's Lua has no such table; desktop Lua 5.1 (the mock) still has it, so no test saw it.
  `{ ... }` now, and `tools/argcheck.py` (in run_all.sh) finds any function that reads it (the FlightTracker addon
  skin had one more).
- **`bubbles.lua:15 text nil`**: a 1.14 chat bubble keeps its text (.String) and art in a frame inside it. Both are
  searched; Blizzard's rounded bubble and tail are hidden (the bubble showed both styles); pfUI's box follows the
  inner frame.
- **`ui-widgets.lua:274 settings boolean`**: pfUI's model rotate/pan kept `panning`, `rotation`, `zoom` on the model
  frame, where Blizzard's 1.14 model code keeps fields of the same names. The state is pfUI's own table now, and a
  model with Blizzard's own controls (character, dress-up, inspect) keeps them alone.
- **Unlock mode: `MirrorTimer.lua:113` every frame**: unlock mode shows every movable frame, and Blizzard's
  breath/fatigue timers run their update while shown. The timers hang from a pfUI anchor (pfMirrorTimers) that
  unlock mode moves; Blizzard's frames stay hidden until the game starts a timer.

### Reported in game and fixed
- Breath bar without text: the text was on the timer frame, under pfUI's own bar (a child frame draws above its
  parent's texts): it is on the bar now.
- Font menus changing width while scrolling: one width per list, measured over every entry in the menu font; a
  preview wider than the menu is cut at its edge. Texture previews also for the default bars (paths without
  extension).
- Nampower and UnitXP settings (DLLs of the 1.12 client) show only when the DLL is there.
- Looking For Group: tabs had two borders (SkinControls styled the skinned tabs again: controls with a pfUI box
  are left alone now, in every window); bottom buttons 8 px from the edges; the drop downs as wide as the comment
  box (the frames are resized, Blizzard's UIDropDownMenu_SetWidth is not called from pfUI); the comment text 5 px
  inside its box (edit boxes in SkinControls).
- Scroll bar thumb wider than its track (1.14's thumb texture): the width is the track's now.
- Dark pages (pfUI-DQB): on by default (settings saved by builds 47-48 get them on once), applied each time a
  window opens (no reload), moved to General > Appearance > Text Windows. They cover the gossip windows (spirit
  healer, vendors, trainers), quests, the quest log, books and letters.
- Barbershop brought Blizzard's player and target frames back: it calls PlayerFrame:Show() / TargetFrame:Show().
  On 1.14 those frames are parked under a hidden parent (nothing replaced); the barbershop window (BarberShopFrame,
  capital S on 1.14) gets pfUI's look.
- Inspect: the portrait is hidden (HidePortrait, shared with SkinButtonFrame).
- 3D portraits sometimes full body: the camera is set again once the model has loaded, and the "?" model's scale
  and position are reset before a unit is shown.
- Trade, mail, merchant, auction house: Blizzard's inset frames, money backgrounds, radio buttons, panel button
  dividers (auction house), filter button art (set again by FilterButton_SetUp: hidden after it), money input
  boxes (1.14 keeps the coin icon at .texture; found by file name it was the wrong texture) and the inbox
  parchment. A shared helper finds these by structure (SkinWindowArt); 1.14 reports XML art as file numbers.
  Letters get the dark page with "Books And Letters".
- Option windows (System > Graphics, ...): Blizzard's rounded group boxes become pfUI boxes (SkinControls).
- Clock window: title centred (SkinButtonFrame centres the title of every such window), "Show Stopwatch" sized
  and styled as the other check boxes.
- Keybind mode did not bind keys and Escape did not leave it: every button's cover frame took the keyboard, and
  the game gives a key to one frame only. The mode's own frame takes the keys now (when pressed: on release
  Escape has already opened the game menu); a modifier alone (1.14: LSHIFT ...) binds nothing.
- Bag search did nothing: the compat stand-in for C_Container.SetItemSearch was empty; it calls 1.14.2's
  SetItemSearch now, and the slots refresh at once.

### Answers
- The green marks in /pfui: settings not at their default (right click: reset).
- Raid marks without a group, and a click on the ground keeping the target: the game's own behaviour (the second
  is Interface > Controls > Sticky Targeting), not pfUI.

### Not fixed in this build
- The world map's area highlight drawn too small and to the top left: Blizzard's map canvas places it; the mock
  has no map canvas to try it on. Needs the game.
- Drop down highlight border cut off, scroll bar border clipped: a close-up screenshot is needed.

### Checks in build 49 (offline)
0 syntax errors; implicit-arg scan clean; unit tests 237/237; mock session 84/84 checks (new: breath text on the
bar; one menu width while scrolling; LFG tabs, margins, drop downs, comment box; unlock mode; keybind mode; bag
search; the mock now resolves frame edges from anchors); 0 pfUI errors, 14 documented exceptions and 0
not-allowed taint (the taint scan now looks through hooksecurefunc wrappers), 0 layout findings in the default
session, all six profiles and with every option on.

### In-game checklist for build 49
1. /pfui > Actionbar > Bars, Unit Frames > Frames, and the search: no errors.
2. Dive: the breath bar shows its text. Unlock mode: no errors, the breath timer box can be moved.
3. A gossip window (vendor, trainer, spirit healer), a quest, a book, a letter: dark page, white text.
4. Trade, mail (inbox, send, open a letter), merchant, auction house (3 tabs): no Blizzard art left.
5. Barbershop: in and out, no Blizzard player/target frames afterwards.
6. Keybind mode (Hoverbind): hover a button, press a key: bound; Escape away from a button leaves the mode.
7. Bags: type in the search: other items dim.
8. Chat bubbles: one pfUI box, no Blizzard bubble around it.

## Build 48

Nothing new upstream (be738b67) or in the five built-in extra addons; no new reports from the game.

### Fixed before it could show
- **Font previews in menus could never have shown on 1.14**: build 47 drew each font choice in its font and fell
  back to the menu font when SetFont reported failure. Whether SetFont returns anything on 1.14.2 is not
  documented; if it returns nothing, every row fell back. The row now asks the text for its font after SetFont, and
  falls back only when no font loaded.

### Checks in build 48 (offline)
0 syntax errors; unit tests 237/237; mock session 70/70 checks (new: a font menu writes a CustomMedia font in its
font, does not load a large Chinese-capable one, and a texture choice shows its preview strip); 0 pfUI errors, 14
documented exceptions and 0 not-allowed taint, 0 layout findings in the default session, all six profiles and with
every option on.

### In-game checklist for build 48
1. /pfui, any font menu: the CustomMedia fonts are written in their own style (the Chinese-capable ones in the
   menu font).
2. Build 47's checklist, if not done yet.

## Build 47

### Five pfUI extra addons built in, and fonts
Asked for: pfUI-addonskinner, pfUI-chatscrollbutton, pfUI-CustomMedia, pfUI-DQB and pfUI-eliteoverlay inside
pfUI, and the uploaded fonts. Each is rebuilt on the port's rules (no Blizzard function, handler or field replaced; hooks
only), not copied as it was: the originals replace Blizzard methods in several places.
- **Fonts**: the ten uploaded fonts in `fonts/extra` (all Chinese-capable versions; listed under their real names:
  "ARIALN" is Microsoft YaHei, "FRIZQT__" is ZhunYuan, SKURRI and MORPHEUS are two FZ BeiWei KaiShu files) and
  CustomMedia's 80 in `fonts/custommedia`, in every font menu. pfUI's own small fonts stay the defaults: the
  Chinese-capable ones are 4-18 MB each and load only when picked.
- **CustomMedia** (Mr_Rosh, MIT): its 404 bar textures in every bar texture menu; its 30 gryphon pictures; its
  "No Anchor" fix (a gryphon without an anchor sits on the screen instead of failing) and movable gryphons
  (pfGryphonLeft / pfGryphonRight in unlock mode); its button and bag slot backgrounds (Action Bar > General and
  Bags & Bank, "none" by default). Its menu changes are built into the port's own menu (compat/menu114.lua): a long
  list opens at the selected entry, a marker shows the scroll position, texture choices show a preview strip and
  font choices are written in their font (only the rows on screen load theirs; the Chinese-capable fonts are not
  previewed, see above). Not taken: "static bars" (it changes pfUI's old custom bar, which this pfUI no longer
  has; the game's status bars already crop their texture as they fill) and its replaced dropdown methods.
- **chatscrollbutton** (Vakos, MIT): a jump-to-bottom button in a scrolled-up chat window, glowing and pulsing for
  new lines (not for the combat log). New lines are seen through hooksecurefunc on AddMessage, not a replaced
  AddMessage. Chat > Tabs, on by default.
- **eliteoverlay** (Shagu; artwork by GaMu-ChAn): dragon art on the unit frames of elite (gold), rare elite (white),
  world boss (red) and rare (silver) units. Unit Frames > General, right side by default.
- **DQB** (jKalfis, public domain): "dark pages" for the quest, gossip and quest log windows, and for books and
  letters: a dark page instead of parchment, white text, gold titles, finished objectives light grey. Components >
  Skins, both off by default (as in DQB). Built into pfUI's own skins with hooks after Blizzard colors the text;
  DQB replaced methods of Blizzard's textures, which taints the quest code. Its quest log layout parts are already
  what pfUI's quest log skin does.
- **addonskinner** (dein0s, RoadBlock, jrc13245; Roby_Brok's OctoWoW fork): 64 skins for other addons in
  `addonskins/`, each run when its addon loads, each with a switch in Thirdparty > Addon Skins. Left out: its
  TimeManager skin (a 1.12 backport of Blizzard's clock; pfUI skins the real one on 1.14) and its two templates.
  **Why each skin runs in a protected call**: the skins were written for the 1.12 versions of those addons; an
  addon of the same name on 1.14 can be built differently, and one failing skin must not stop the others. The error
  is printed in chat with the skin's name and where to switch it off, and kept in the load log (/pfcompat log). No
  skin replaces anything on a Blizzard frame (checked by a scan of the skin files). Which of them work on the 1.14
  versions of those addons can only be seen in the game.

### Delivery
The addon is now about 150 MB (fonts 118 MB, bar textures 20 MB); the zip about 75 MB. The repository keeps only the
newest zip in `releases/` (older ones removed, as agreed); every build is still sent in the conversation.

### Also fixed
- The offline taint scan looks through hooksecurefunc's wrappers: a hook on a function pfUI had put in place hid
  pfUI's function from the scan (seen with the chat button's hook on pfUI's AddMessage).

### Checks in build 47 (offline)
0 syntax errors; unit tests 237/237; mock session 67/67 checks (new: every font and bar texture in the menus has its
file; gryphons with no anchor and movable; button backgrounds on and off; a long menu opens at its selection; the
chat button shows when scrolled up, marks a new line and returns to the bottom; elite dragons for an elite and none
for a normal unit; dark pages in the quest log and books, done lines kept apart; an addon skin runs once when its
addon loads and a failing one is reported in chat); 0 pfUI errors, 14 documented exceptions and 0 not-allowed
taint, 0 layout findings in the default session, all six profiles and with every option on (69/69 there).

### In-game checklist for build 47
1. /pfui > Fonts menus: the new fonts are listed, each written in its font; pick "Continuum CN (Chinese)" or another
   Chinese one for chat: Chinese text shows.
2. A unit frame bar texture menu: about 400 textures, each with a preview strip; the menu opens at the current one.
3. Action Bar > Gryphons: pick a CustomMedia picture (e.g. Murloc); the Unlock button in /pfui: the gryphons can be moved.
4. Action Bar > General > Button Background, Bags & Bank > Slot Background: pick "Lion": it shows behind the icons.
5. Scroll a chat window up: a small button appears in its corner; a new line makes it glow; a click jumps down.
6. Target an elite (a dungeon mob): gold dragons on the target frame.
7. Components > Skins > Dark Pages on, /reload: quest, gossip and quest log text white on dark; books too.
8. If you use any of the addons in Thirdparty > Addon Skins: its windows get pfUI's look; a chat line names any skin
   that fails (switch it off there).

## Build 46

### Reported in game and fixed
- **Looking For Group window still showed Blizzard art.** Listed in the mock: every texture shown on both tabs that
  is not pfUI's. Found and fixed:
  - the **Comment box** kept Blizzard's input-box edges (Common-Input-Border). Cause: the shared SkinControls had
    no case for edit boxes. It has one now (InputBoxTemplate's Left / Middle / Right slices hidden, a pfUI box), so
    every panel skinned with SkinControls gets it too.
  - the **activity pictures** beside the drop downs are Blizzard discs made for ring backgrounds (stripped since
    build 41). They are square now, cut from the picture's middle, in a pfUI frame that shows only while there is a
    picture (a hook on each picture's SetTexture, which every change Blizzard makes goes through).
  - the **column headers** of the "Looking for More" list get pfUI boxes, as the Who list's do (they were bare).
  Left as Blizzard draws them: the eye shown while you are listed (a state, like the minimap's), the group leader
  crown and the row highlight (as in the Who list).

### Checks in build 46 (offline)
0 syntax errors; unit tests 237/237; mock session 51/51 checks (new: no Blizzard art on either LFG tab; the
activity picture gets its frame, an empty slot none); 0 pfUI errors, 0 not-allowed taint, 0 layout findings in the
default session, all six profiles and with every option on.

### In-game checklist for build 46
1. Looking For Group, both tabs: no Blizzard frame art. The Comment box is a pfUI box; picking a type and activity
   shows its picture as a square in a pfUI frame; the list headers are pfUI boxes. A screenshot if anything still
   looks Blizzard-made.
2. Macro window, New: pfUI's icon picker opens, with icons.

## Build 45

### Upstream merged (5978aa08 -> be738b67, 2 commits)
Three-way merge, all three files clean (api/unitframes.lua, modules/eqcompare.lua, modules/raid.lua):
- **Compare tooltips pick the right side for a tooltip that follows the cursor.** Such a tooltip has no position
  until the next frame, so the side is worked out from the cursor. The calls it uses (GetAnchorType, GetNumPoints,
  GetCursorPosition, GetEffectiveScale) all exist on 1.14.2 (checked against the method list of the 1.14.2 source).
- **The resurrection icon shows on raid frames, under the name.** Raid frames no longer force frame level 5, and
  everything on a unit frame counts its level from the frame's own. INCOMING_RESURRECT_CHANGED exists on 1.14.2.
No port change was needed; no new issues reported in game since build 44.

After the release (test and notes only, the addon is unchanged): the last row marked open in the checklist, the
macro icon picker, is checked in the mock session now. New opens pfUI's picker instead of Blizzard's popup, the
picker has icons, closing the macro window closes it, and its layout is checked (0 findings). The mock's icon
functions now fill the list they are given, as the client does.

### Checks in build 45 (offline)
0 syntax errors; unit tests 237/237; mock session 47/47 checks (44 at release); 0 pfUI errors, 0 not-allowed taint and 0 layout
findings in the default session, all six profiles and with every option on.

### In-game checklist for build 45
1. Hover an item in your bags with the tooltip set to follow the cursor (and shift for compare): the compare
   tooltips open on the side with room, not off screen.
2. In a raid, a dead member being resurrected shows the rez icon on their raid frame, with the name readable on top.
3. From build 44, still to confirm: the breath bar counts down while diving; Away / Busy in the Friends list.

## Build 44

### Reported in game and fixed
- **Breath bar empty while diving** (it only filled when surfacing): since build 39 pfUI's bar was its own, run
  from a duration it set up when the timer appeared. On 1.14 it now follows Blizzard's own (invisible) bar through
  hooks on its SetMinMaxValues / SetValue: Blizzard moves that bar every frame, draining, refilling or paused, and the
  text (label and m:ss) comes from the same value.
- **Away / Busy still did nothing**: build 40 applied /afk and /dnd on the next frame to stop a double toggle. The
  client takes them from addon code only inside the player's click, so that did nothing. They are applied at once
  again, once per click (a second call in the same frame is ignored), and only when the flag differs.

### Checks in build 44 (offline)
0 syntax errors; unit tests 237/237; mock session 44/44 checks (new: the breath bar follows Blizzard's while it counts
down, its text shows the time left; Away sends /afk once, right away); 0 pfUI errors and 0 layout findings in the
default session, all six profiles and with every option on.

### In-game checklist for build 44
1. Dive: the breath bar drains and counts down (m:ss); surfacing refills it.
2. Friends list: Away turns your flag to AFK (yellow icon, one "You are now AFK" line); Busy to DND; Available
   clears it.

## Build 43

### Upstream merged (05194ea8 -> 5978aa08, 22 commits)
Three-way merge (upstream's old base, upstream now, the port). New from upstream: the config window's redesign
(sections, one page per set of variants with a picker, sliders, gated rows, module switches, resizing from its
corner, live previews of unit frames, party and raid grids and a sample nameplate, preview parts that lead to their
settings), cast bars on party and raid frames, aggro tracking through a unit's target GUID, nameplate debuffs that
follow the cast bar, buff clicks through to the world, weapon enchants on an event, totems through totem1-4 unit
tokens, dress up scene controls, OS notifications without a reload, fixes from the pfUI-Octo fork.
The port's 1.14 changes were kept: nameplates and the config pages were taken from upstream and the port's changes
re-applied (engine plates, own raid icon, Blizzard's plate hidden, native clicks; options 1.14 cannot use hidden).

### 1.14 work for the new upstream code
- SetResizeBounds (the resizable config window) is newer than 1.14.2: compat provides it on SetMinResize /
  SetMaxResize.
- SetPassThroughButtons (clicks through buff and aura icons) is not on 1.14.2: there the icons keep their clicks
  (as before); listed as not possible.
- Weapon enchants: 1.14 has no WEAPON_ENCHANT_CHANGED; the timed refresh stays there.
- Totems: 1.14 has no totem1-4 unit tokens. The new health bars stay hidden there; a totem's identity comes from the
  combat log (SPELL_SUMMON) as before, so "your totem was killed by ..." works.
- Totem buffs: 1.14 registers at most two units per event; UNIT_AURA is taken for all and filtered to the group.
- The config's unit frame previews are plain frames, not secure buttons (no clicks, no combat restrictions).
- Dress Up: the ModelScene controls are ClassicAPI's; skipped on 1.14.

### Found while merging: the combat log reached four modules empty
On 1.14 COMBAT_LOG_EVENT_UNFILTERED carries no arguments (CombatLogGetCurrentEventInfo gives them). pfUI's callbacks
and 1.12-style handlers read them as arguments / arg1..arg18, as ClassicAPI passed them, so on 1.14 they got nothing:
combo points (extra attacks), the totem kill message, the Innervate call and heal prediction's HoT tracking never saw
an entry. Compat now hands the fields to both (callback arguments, and arg1..arg24 in wrapped handlers). The totem
and Innervate code also match spells by name (Classic's combat log gives spell IDs as 0).

### Checks in build 43 (offline)
0 syntax errors; unit tests 237/237; mock session 42/42 checks (new: combat log fields for callbacks and for 1.12
handlers); 0 pfUI errors and 0 layout findings in the default session, all six profiles and with every option on;
only the two documented exceptions in the taint scan; 0 protected changes in combat.

### In-game checklist for build 43
1. /pfui: the new config window (sections, previews of unit frames, raid grid and a nameplate); drag its corner to
   resize; clicking a part of a preview opens its settings.
2. In a group: party and raid frames show cast bars.
3. Shaman: a totem killed by a mob gives the "killed by" message. Druid in a group: casting Innervate is announced.
4. Healer: heal prediction shows HoTs (Rejuvenation, Renew) on unit frames.
5. Weapon enchant (poison, sharpening stone): its timer counts down on the buff.

## Build 42

### Layout check, wider
- Every page behind a tab is checked while it is open (Character: Reputation, Skills, Honor; Friends: Who, Guild,
  Raid; Spellbook; Talents; Looking For Group; Mailbox; Merchant; Macros), and pfUI's own windows (bags, add-on list,
  Share, config): 62 windows and pages, 1127 items placed.
- Frames that clip their children (Blizzard's ScrollBox lists, clipChildren in XML or SetClipsChildren) hide what
  lies outside them; their contents are not checked (as for scroll frames).
- New kind "text cut": text in a box of fixed width (an explicit width, or anchored on both sides) clearly longer than
  the box. With the mock's mostly empty data it finds nothing yet; it stays for when it can.
- The check runs in every profile session and in the session with every option on too, and the full test fails on
  any finding there.

### Fixed in build 42 (found by the check)
- **Quest log, collapse boxes** (the +/- in front of a quest header): with thick borders (Nostalgia: 3 px) the box
  sat 2 px up and reached into the row above. It is now centred in its row, a border's width in from the left.

### Not problems (checked)
- `BaseScrollBoxEvents` and `ScrollBoxConstants` exist in 1.14.2 (Blizzard builds them with CopyValuesAsKeys, which
  the API check cannot read); the config window's scroll callbacks are fine.

### Checks in build 42 (offline)
0 syntax errors; unit tests 237/237; mock session 40/40 checks; 0 pfUI errors and 0 layout findings in the default
session, in all six profiles and with every option on; only the two documented exceptions in the taint scan; 0
protected changes in combat.

### In-game checklist for build 42
1. Load Nostalgia (or set a 3 px border): quest log headers' +/- boxes sit inside their rows.

## Build 41

### New check: layout
Most reports since build 38 were about looks (text outside boxes, overlapping buttons). The mock now places every frame
from its anchors as the client does (tools/mkclient.py keeps the XML anchors and setAllPoints; a relative frame named
or given by relativeKey is looked up when needed), and test/client/layout.lua checks each skinned window while it is
open: controls and text outside the window's pfUI backdrop, buttons that overlap. Scroll frames clip their contents,
so what is in them is not checked; a skinned drop down counts as its pfUI box. The same session with every pfUI skin
off gives Blizzard's own layout as the baseline: only what pfUI changes is reported (tab overlaps always, when pfUI
skinned the tabs: Blizzard's slanted tab art hides the overlap its boxes show). test/run_all.sh fails on any finding.

### Fixed in build 41
- **Looking For Group not pfUI styled** (reported): Blizzard sets the window's background art again whenever a tab
  opens and draws the portrait into its icon; both are blanked for good (shared KillTexture). Its close button has no
  name on 1.14: new shared helper GetCloseButton finds a window's close button by Blizzard's close art (read from a
  hidden button made from Blizzard's template). The two tabs no longer overlap (new shared helper LayoutTabRow).
- Found by the layout check:
  - **Mailbox, open mail, merchant, trade**: on 1.14 these are ButtonFrameTemplate windows without the transparent
    margins of 1.12's art; pfUI still cut 58-72 px off their bottom, so the page buttons, "Open All", the money and
    the expiry times sat outside the background. New shared helper SkinWindow: the 1.14 window skin for those
    windows, the 1.12 margins for the others.
  - **Trade**: the Trade / Cancel buttons keep Blizzard's places on 1.14 (pfUI's 1.12 places sat on the third item).
  - **Battleground score**: the background reaches the honor columns (1.14 has more columns).
- Mock: SetPoint(point, frame, x, y) (offsets right after the frame), UI scale settings, map art layers.

### Checks in build 41 (offline)
0 syntax errors; unit tests 237/237; mock session 40/40 checks (new: the LFG close button found and skinned), 0 pfUI
errors in all six profiles and with every option on, 0 layout findings in 43 skinned windows (885 items placed),
only the two documented exceptions in the taint scan, 0 protected changes in combat. The layout check estimates text
widths (half the font size per character) and cannot see textures: it finds placement problems, not every look.

### In-game checklist for build 41
1. Looking For Group: pfUI background, no portrait, pfUI close button, the two tabs side by side.
2. Mailbox (inbox and an open mail) and a merchant: everything inside the dark background, page buttons included.
3. Trade window: Trade / Cancel at Blizzard's places, not over the items. Battleground score: all columns inside.

## Build 40

### Reported in game and fixed
- **Map** (build 39's resize): the map area now has the map art's shape (no empty strip on the right); title,
  drop downs and the zoom hint sit inside the window; the Battle Map drop down moved to the strip below the map, beside
  "Switch to current zone" (the drop down row is wider than a small map).
- **Friends status**: /afk toggles, and a menu click reached pfUI twice (AFK on, then off). The choice is applied once
  on the next frame and only when it differs from the current flag; the icon follows the in-game flag. (The status
  tooltip is Blizzard's Battle.net value and stays "Available".)
- **Guild tab highlighted without a guild**: a tab is disabled both when selected and when unavailable; "selected" is
  now the tab the window records as selected. Friends bottom tabs all have the same width.
- **AddOn List**: the bottom buttons lose Blizzard's dividers (MagicButton separators, in the shared button skin) and
  get a small gap; the character drop down gets a width with its text left of the arrow; "Load out of date AddOns" is
  a normal size box with its label beside it.
- **Colour picker errors** (gui_rows.lua:300): the colour row's callback used 1.12's `this`, which Blizzard's picker
  does not set; it asks the picker whether it is still open.
- **Who list drop down**: 1.14 drop down menus are nearly opaque (the rows showed through at 80 %).
- **Skill bars**: the skill name sits in the vertical middle of pfUI's 12 px bars (Blizzard puts it 1 px up on every
  update, for its 15 px bars).
- **Config window**: the page list scrolled far below its last entry. 1.14.2's tree list counts collapsed entries for
  the scroll range but shows only open ones; pfUI's tree counts what is shown. The search icon and text sit inside the
  search box.
- **Share: "pfUI has been blocked from an action only available to the Blizzard UI"**: CopyToClipboard is
  Blizzard-only on 1.14. The shared CopyText helper selects the text instead (in the Share window, or in a small
  dialog for links) and says "Press Ctrl+C to copy".
- **Cursor jumping when clicking**: nothing in pfUI moves the cursor or starts mouse look on 1.14 (the nameplate
  right-click mouse look is 1.12 only). A cursor that jumps when clicking to turn the camera is a known Wine / Proton
  issue under Wayland. To be confirmed in game with pfUI disabled.

### Found by the new checks and fixed
- New mock session with **every on/off option on** (from the default config, without the "disable" / "hide"
  switches): code paths no profile turns on now run in the tests. Found: the auto-screenshot module did not load on
  1.14 (1.12's item quality colour at -1); the mana five second rule bar's duration had no IsActive.
- Tooltip item / spell ID lines, item counts, quest item and sell value tooltips read GetItem's third value, which
  only the 1.12 DLL gives; on 1.14 the ID comes from the link (shared helper GetTooltipItemID) and GetSpell's second
  value. GameTooltip:HasSpell added in compat (HasItem was there).
- Totem set name dialog: 1.14 calls a popup's functions as (dialog, data) and sets no `this`.
- A static scan of every SetScript on a Blizzard frame found no more replaced handlers (the rest are frames without a
  Blizzard handler, or 1.12-only code).

### Checks in build 40 (offline)
0 syntax errors; unit tests 237/237; mock session 39/39 checks (new: tree size of the config list, Share without
CopyToClipboard, tooltip item ID from a 1.14 link, AFK sent once), 0 pfUI errors in all six profiles and with every
option on, only the two documented exceptions in the taint scan, 0 protected changes in combat.

### In-game checklist for build 40
1. M: the map fills its frame, nothing outside it; Battle Map at the bottom right; Ctrl + wheel resizes.
2. Friends: Away / Busy / Available switch your flag once (one chat line each), the icon follows. Without a guild the
   Guild tab is grey, without a border; the bottom tabs are one even row.
3. Esc > AddOns: no dividers between the bottom buttons, the drop down shows "All" in its box.
4. /pfui: colour pickers change colours without errors; the page list stops at its last entry; search text inside the box.
5. Share: no "blocked" message; the text is selected, Ctrl+C copies it.
6. Who list: the column drop down's menu hides the rows behind it. Skills: names centred on the bars.
7. With pfUI disabled: does the cursor still jump when you click to turn the camera? (If yes, it is not pfUI.)

## Build 39

### Reported in game and fixed
- **Error when opening the map** (UIParent.lua: WorldMapFrame:SetPoint). pfUI replaced Blizzard's panel entry for the
  map (`UIPanelWindows.WorldMapFrame`, which has the `maximizePoint` Blizzard's map needs) with its own. On 1.14 the
  entry stays Blizzard's; pfUI puts the map back on its saved place after Blizzard centres it on opening.
- **Two AddOns entries in the game menu**: 1.14's menu has its own AddOns button (its list has pfUI's look since 36),
  so pfUI's "pfUI AddOns" entry is gone on 1.14.
- **Nostalgia profile errors** (SetPropagateMouseMotion, IsMouseMotionFocus, chat.lua:636): the profile turns on
  auto-hiding bars and chat tabs that show on mouse-over. Both used mouse motion passing (a newer client feature) and a
  bar the profile leaves out. 1.14 has no motion passing, so the hover helper there checks 20 times a second whether
  the cursor is over the frame (10 px margin) and runs the same enter / leave scripts. The mock now plays the session
  with every built-in profile (Modern, Nostalgia, Legacy, Adapta, Light, Slim); it reproduced these three errors on
  the old code and finds none now.
- **Tab text moving when selected**: 1.14 moves a selected tab's text 3 px down and the others 2 px up; pfUI puts it
  back in the centre after Blizzard selects / deselects, and the selected tab gets a class-coloured border. The tab
  skin no longer replaces the tabs' OnShow (that dropped Blizzard's handler): it hooks it and Blizzard's tab resize.
  The Friends tabs are laid out by the Friends skin only, all at least 50 px wide.
- **Available / Away / Busy did nothing**: Blizzard's menu sets the Battle.net status only, which does nothing without
  Battle.net (private servers). There pfUI sets the in-game AFK / DND flag (as /afk, /dnd) and the icon shows it.
- **Macro window**: "Enter Macro Commands:" above the text box, the character count below it, the slot grid shows
  whole rows. General macros have 120 slots and character macros 18: those are the game's limits (Blizzard's
  MAX_ACCOUNT_MACROS / MAX_CHARACTER_MACROS), not pfUI's.
- **PvP rank line**: "(Rank n)" uses the title's font, so both sit on one baseline.
- **pfUI's AddOn list** (opened from the datatext panel): names in pfUI's font (1.14's SetFontObject replaced it),
  cut before the check box, check boxes in pfUI's shared check box look.
- **Clock drop downs**: the hour / minute / AM-PM drop downs are 30 px wide and the number sat under the arrow. New
  shared helper `FitDropDownText` widens such a drop down a little and keeps its text left of the arrow, also after
  Blizzard sizes it again.

### Found by the new checks and fixed
- Blizzard handlers replaced with SetScript (the rule: HookScript only), found by a new mock check: mirror timers
  (pfUI's bar is its own now, Blizzard's keeps updating unseen), Blizzard cast bar (shared HideBlizzard helper), macro
  New / Change buttons (pfUI's icon picker opens when Blizzard's popup would), inspect slots, battleground minimap
  button (Blizzard's own click on 1.14), battleground join buttons. Tabs, see above.
- World map scale: pfUI replaced the map canvas' GetCursorPosition to correct the cursor for its scale. On 1.14 the
  map keeps scale 1 and is resized instead; its canvas refits through Blizzard's own OnFrameSizeChanged.
- Quest log position: through Blizzard's SetUIPanelAttribute instead of writing into UIPanelWindows.
- Master loot confirmation: pfUI's own dialog instead of a replaced OnAccept on Blizzard's (which on 1.14 also passed
  the dialog where the candidate was expected).
- GameTooltip:SetEquipmentSet and GetUnitGUID (equipment manager rows, tooltip health) are not on 1.14: guarded.

### Second documented exception: chat lines
pfUI's chat features (short channel tags, player levels, timestamps, links, class colours in the text) work on each
line through the chat frames' AddMessage. Blizzard's own route for addons, chat message filters, runs addon code at the
same place in the same Blizzard chat handler, so the replacement adds no taint the supported route would not, and the
short tags and levels have no other route on 1.14 (they would need Blizzard's CHAT_*_GET globals changed). It stays,
listed in the mock as a documented exception like the font constants of build 38.

### Checks in build 39 (offline)
New in the mock: a scan at the end of the session for Blizzard functions, widget methods and handlers pfUI replaced
(only the two documented exceptions remain), frames made from pfUI's templates count as pfUI's, one session per
built-in profile, map art data. New tool: tools/methodcheck.py lists frame methods pfUI calls that 1.14.2 does not
have (the API check only covered global functions). Results: 0 syntax errors; unit tests 234/234; mock session 34/34
checks (new: map opens without the panel error, one AddOns button, tab text centred, Away without Battle.net, master
loot confirmation, macro and clock layout), 0 pfUI errors in all six profiles, 0 protected changes in combat.

### In-game checklist for build 39
1. Press M: no error; the map opens where you left it, at pfUI's scale; Ctrl + wheel resizes it.
2. Esc: one AddOns button (Blizzard's).
3. Load the Nostalgia profile: no errors; bars that auto-hide show when the cursor comes near and stay while it is over
   their buttons; chat tabs show on mouse-over.
4. Character and Friends tabs: text stays in place when you click a tab; the selected one has a coloured border.
5. Friends list: Away / Busy / Available set your AFK / DND (your name shows <AFK> / <DND>).
6. Macro window: label above the text box, character count below, slot rows not cut.
7. Honor tab: rank name and "(Rank n)" on one line. Clock: the alarm numbers left of the arrows.
8. pfUI's addon list (datatext panel): names readable, check boxes like in the options.
9. Mirror timers (breath under water): pfUI bar in Blizzard's colour, counting down. Master loot: the confirmation for
   an epic gives the item to the player you chose.

## Build 38

### Fixed / added in build 38
- **Mailbox skin really runs on 1.14.** It ran in a "lenient" mode (an earlier port workaround) in which every
  missing Blizzard name became a dummy that swallowed calls: the skin styled frames that do not exist on 1.14 and
  never reached the real ones, without any error. The lenient mode is gone. The skin now uses 1.14's names: the
  window close buttons (MailFrameCloseButton, OpenMailFrameCloseButton), the **12 attachment slots to send** and the
  **16 to receive** (1.12 had one package slot), with the slot border in the item's quality colour.
- **Map class colours on 1.14**: party and raid members on the world map and the battlefield map are pfUI's circles
  in class colour, through the map pin's own appearance API (Blizzard's UnitPositionFrame: SetUseClassColor,
  SetPinTexture). The names in the map tooltip keep Blizzard's colour.
- **Swing timer: Slam restarts the swing**, like the server does. A swing that comes due during a cast was already
  drawn right (the bar stays full until the server swings after the cast and the combat log shows the hit), so that
  open item is closed.
- **Macro icon picker** (only used when pfUI's own picker, "macroicons", is turned off): OK / Cancel are the 1.14
  keys of the picker box; pfUI no longer replaces Blizzard's Escape handler of the name box on 1.14 (that taints it;
  Blizzard's own handler already closes the picker).
- Error hiding removed (rule: no pcall unless the notes say why): nameplates (hiding Blizzard's own plate), action
  bars (stance buttons, the secure pager), Chat Channels buttons, map cursor position, item compare. The nameplates'
  1.12 cast bar CVar is only set on 1.12. Fields pfUI kept on Blizzard frames for these moved into its own tables.
- Loot: when the loot window cannot open, the auto loot flag is read from the event on 1.14 (as Blizzard does).
- Font constants: `STANDARD_TEXT_FONT`, `DAMAGE_TEXT_FONT`, `NAMEPLATE_FONT`, `UNIT_NAME_FONT` are the one deliberate
  exception to "never re-assign a Blizzard global": only the game engine reads them (combat text, names over heads),
  no Blizzard Lua in 1.14.2 does, so they cannot spread taint, and there is no other way to change those fonts.
- Checks: the mock records the names of every frame of every Blizzard window (also the ones that load on demand), so
  tools/apicheck.py no longer lists window parts that do exist (98 -> 86 entries; the rest are 1.12-only or other
  addons' names that pfUI checks before use).

### pcall that stay (with the reason)
chat lines (the line is still shown, the error reported once), the reapply helper (reports the error, must clear its
guard), loot history (1.14's Item object raises for links it cannot resolve yet), profile share (decodes text a
player pasted), UnitXP / DLL probes (1.12 only), tooltip target name (upstream).

### Checks in build 38 (offline)
0 syntax errors; unit tests 234/234; mock session 25/25 checks (new: Slam restarts the swing, mail attachment slots and
close button styled), 0 pfUI errors, 0 of 122 modules / skins failing, 0 protected changes in combat. The mock sees
fields pfUI adds to Blizzard frames, not overwrites of fields Blizzard set (that would need a proxy per frame).

### In-game checklist for build 38
1. Mailbox: Send Mail tab: drop items into the slots: pfUI squares, border in the item's colour. Open a mail with
   items: same. The close buttons are pfUI's red X.
2. In a group, open the map (M) and the battlefield map: group members are circles in class colours.
3. Warrior: Slam: the swing bar starts again when Slam lands.
4. Nameplates: only pfUI's plates show (no Blizzard plate behind them), also after they come back into view.
5. Shapeshift / stance bar: buttons cast the form; action bar pages still switch in combat.

## Build 37

### Fixed / added in build 37
- **Right click on pfUI unit frames** opens the unit menu the secure way. 1.14.2's secure buttons have no "menu"
  action (1.12 had one); pfUI's frames asked for it, so the click fell back to pfUI's own menu code. They now use
  1.14's "togglemenu" action (also click-cast bindings set to "menu").
- **Mark tracking works on 1.14**: it finds who wears each raid mark among your target, focus, mouseover, your
  group's targets and the visible nameplates (1.12 used the DLL's mark units). Clicking a row to target is not possible
  on 1.14 (addons may not target).
- **Talents window skin**: 1.14 calls the window PlayerTalentFrame (1.12: TalentFrame); the skin failed and the window
  kept Blizzard's look.
- **Communities**: the community and member list rows get pfUI's look (dark rows, pfUI highlight and selection); the
  window's drop downs are styled now (the shared drop down helper failed on drop downs without a global name, which
  stopped the rest of this skin).
- GM Survey skin: does nothing when the survey window is not there instead of failing.
- Mock client: errors that reach the game's error handler are counted (pfUI's "errors to chat / hidden" setting had
  hidden three of them from the tests: the three above); templates' parent keys are set like the client does; a
  player in no community; three-part secure attributes (`*type2`).
- Checked: nameplate cast bars use the casting info of other units, which 1.14.2 gives (Blizzard's own target cast bar
  uses it), so they work.

### Checks in build 37 (offline)
0 syntax errors; unit tests 234/234; mock session 22/22 checks (new: right click opens the secure menu, talent window
skinned, Communities rows and drop downs styled), 0 pfUI errors, 0 of 122 modules / skins failing, 0 protected changes
in combat.

### In-game checklist for build 37
1. Right click your player, target, party and raid frames: the game's unit menu opens (also in combat).
2. In a group, mark a few mobs, target one or look at their nameplates: the mark tracking list shows them.
3. Open Talents (N): pfUI look, the tabs at the bottom.
4. Communities: the lists' rows are dark with pfUI highlight; the drop downs at the top are pfUI style.

## Build 36

### Added / fixed in build 36
- **New skins for 1.14 windows pfUI left in Blizzard's look** (found by listing every window 1.14.2 registers and
  comparing it with pfUI's skins): the game's **Interface**, **Video** and **Sound** option windows, **Key Bindings**,
  Blizzard's **AddOn list** (game menu > AddOns) and **Looking For Group**.
- New shared helper `SkinControls`: styles the standard controls inside a panel (check boxes, sliders, drop downs,
  panel buttons, scroll bars), again whenever the window opens, so option panels other addons add get the look too.
  The Communities window uses it as well (its scroll bars, buttons, drop downs).
- Slider skin: a label without an anchor no longer breaks it. This also fixes the Color Picker and Opacity skins, which
  failed in the mock; every module and skin (122) now loads there.

### Checks in build 36 (offline)
0 syntax errors; unit tests 234/234; mock session 17/17 checks (new: option window buttons and check boxes styled),
0 pfUI errors, 0 of 122 modules / skins failing, 0 protected changes in combat.

### In-game checklist for build 36
1. Esc > Interface, Video, Sound: pfUI backdrops, check boxes, sliders and drop downs in pfUI style; settings still change.
2. Esc > Key Bindings: pfUI look; binding a key still works.
3. Esc > AddOns: pfUI look; ticking an addon still works.
4. Looking For Group window (the LFG button / key): pfUI look, the lists scroll.
5. Communities: scroll bars and buttons in pfUI style.

## Build 35

### Fixed / added in build 35
- **Radar: click to target** group members again. The click goes to secure buttons that follow the blips and the name
  list. Secure buttons cannot move during combat, so in combat the radar still shows positions and tooltips but clicks
  do not target (right click still opens the menu).
- **Swing timer**: out-of-range colour (polls the range of the Attack ability and of your ranged attack: Auto Shot,
  wand, Throw, bow / gun) and parry haste (a parry of yours brings your next swing closer, like the server does).
- **Macro window**: the icon picker's grid of icons gets pfUI's look; the window uses the shared 1.14 window helper.
- Error hiding removed: several skins (Friends, Gossip and Quest, Popup Dialogs, Honor, Chat Channels, Macro, tooltips)
  and widget helpers wrapped every call in pcall, which swallowed real errors. They are reported now.
- tools/apicheck.py shows which legacy events compat maps to 1.14 ones.

### Checks in build 35 (offline)
0 syntax errors; unit tests 234/234; mock session 15/15 checks (new: parry haste), 0 pfUI errors, 0 protected changes
in combat. Not checked offline: the radar click buttons (the mock has no group members with positions).

### In-game checklist for build 35
1. In a group, open /radar, out of combat: left click a dot or a name in the list: you target that player. In combat:
   the dots keep moving, the tooltip works.
2. Melee: walk out of reach of your target: the swing bar turns to the out-of-range colour; back in reach: normal.
3. Tank something that you parry: the swing bar jumps closer to the end.
4. Macro window > Change Name/Icon: the icon grid has pfUI's look.
5. If you see a red error now where there was none before, that is an error the old code hid: please send it.

## Build 34

### Fixed / added in build 34
- **Bag sorting works on 1.14** (it did nothing): pfUI's own sorter (libs/libbagsort.lua) is back. It stacks partial stacks,
  then sorts; it now waits for the server between steps (a swap locks both slots until confirmed), so one click sorts
  everything. Bank bags too.
- **Chat class colours** for names outside your group: a chat message filter (the supported way) records each sender's
  class before the line is printed; group, guild, who list, target and mouseover fill it too.
- **Swing timer** on 1.14: white hits and misses (main / off hand), Heroic Strike / Cleave / Maul / Raptor Strike and
  Auto Shot / wand Shoot come from the combat log. Not covered: parry haste, out-of-range colouring.
- **Every chat window's edit box** is restyled and sits in pfUI's input bar (1.14 has one per window, whisper windows
  included); the build 10 "Enter did not send" safety net is gone (its cause was fixed long ago).
- **Unit menus**: master looter entries (banker / disenchanter), raid "Toggle as Tank" and the GM entries are added after
  Blizzard builds the menu, without editing Blizzard's menu tables (that tainted the chat name menu's "Target").
  "Reset instances" fix and chat "Ignore" are native on 1.14.
- **Profile sharing** works on 1.14: export / import / JSON view without the DLL's C_EncodingUtil (Lua CBOR and JSON).
  1.14 exports start with `!pf1n!` (not compressed); 1.12 exports (`!pf1!`) need the DLL's decompression to be read.
- **Skins**: Battlefield Map (1.14's map canvas), the Auction House dress up preview (SideDressUpFrame), new skins
  **Time Manager** (alarm clock, stopwatch) and **Communities**. One shared helper for 1.14's ButtonFrameTemplate
  windows (SkinButtonFrame); the Chat Channels skin no longer hides its errors behind pcall.
- Action bars: paging goes only through the secure pager on 1.14 (the old page switch called a Blizzard-only function),
  Priest Shadowform paging added to it ([stance:1]), the "Pageable" option is 1.12 only (on 1.14 it would block the
  page keys).
- Energy tick crash guard (a spell data call that 1.14 lacks).

### Not possible on 1.14 (new in this build)
- **Hunter range paging**: a bar page can only change in combat through a state driver, and those have no range
  condition. Option hidden on 1.14. Use modifier paging (`[mod:shift]` etc.) instead.
- **Map reveal and exploration points**: 1.14 only tells addons the explored map overlays. Options hidden on 1.14.

### Checks in build 34 (offline)
0 syntax errors; unit tests 234/234 (new: bag sort with server locks, CBOR / JSON with the RFC 8949 test vectors);
mock session 14/14 checks (new: class colour from the chat filter, swing bar from a combat log hit, every chat window's
edit box, Blizzard's unit menus untouched), 0 pfUI errors, 0 protected changes in combat.

### In-game checklist for build 34
1. Bags: messy bags, click the sort button: stacks merge, then items sort; no error. Same at the bank.
2. Chat: a player from another guild says something in /say: name in class colour.
3. Warrior / rogue: swing bar runs with each white hit; Heroic Strike hit restarts it.
4. Open a whisper in a new window: its typing bar looks like the main one, at the same place.
5. Raid leader / master looter: right click a raid member: "Set Banker", "Toggle as Tank"; right click a name in chat:
   "Target" works.
6. /pfui > Share: Export, copy, Import the same text: settings come back.
7. Time Manager (click the panel clock), Communities, Battlefield map: pfUI look.

## Build 33


### How the port is checked now (offline)
`test/run_all.sh` runs everything. It fetches two references at fixed revisions into `test/.cache`:
Blizzard's 1.14.2 UI source (Gethe/wow-ui-source tag 1.14.2) and the 1.14.2 API dumps (Ketho/BlizzardInterfaceResources
commit 938a761: every global function, event, frame, template, widget method of build 42214).
- **Syntax**: every Lua file through luac 5.1.
- **Unit tests**: test/test_*.lua (compat layer, events, Duration API, menus, UI shims).
- **Mock 1.14.2 client** (test/client): runs Blizzard's real FrameXML/SharedXML/Blizzard_* Lua, builds every Blizzard frame
  and template from the real XML, widget methods exactly as the 1.14.2 client has them (a method 1.14 lacks is absent, so
  calling it fails like in the game). Then loads pfUI from its TOC and plays a session: login, every config page, the search,
  every Blizzard addon and window, tab clicks, a fight under combat lockdown (roster, target, stance, page, focus, auras,
  casts, nameplates, totems, spells learned), chat lines. It reports pfUI errors, protected frames pfUI changes during
  combat, and taint: writes from pfUI code to Blizzard globals and to methods of Blizzard frames, protected functions called.
- **API check** (tools/apicheck.py): every global, namespace member, event and template pfUI uses that 1.14.2 lacks.

Result for build 33: 0 syntax errors, all unit tests pass, mock session 0 pfUI errors, 0 protected changes in combat,
9/9 scenario checks. **The mock is not the game**: it has no real layout, no textures, no server. Looks, sizes, clicks and
real combat can only be checked by you.

### Fixed in build 33
- **Rebased on current upstream** (36 upstream commits since the port's base): new config window (tree of pages, list rows,
  defaults, search), new totem bar, reactive spell indicator, taskbar flash on whispers/ready check/queue pop, error settings.
- **Taint, the cause of "Interface action failed because of an AddOn" / "forbidden object"**: the compat layer wrote
  SetScript/HookScript/RegisterEvent onto 4222 Blizzard frames, so Blizzard's own calls ran pfUI code. Removed: pfUI's
  625 handlers are wrapped where pfUI sets them (`pfScript`), Blizzard frames are never patched.
- Replaced Blizzard functions removed (each was taint for every caller): ActionButtonDown/Up and the MultiBar versions (keys
  go to pfUI's secure buttons), OpenAllBags/ToggleBackpack/ToggleBag/... (pfUI's bag follows Blizzard's, which run invisibly),
  UseContainerItem, SetItemRef, ChatFrame_OnHyperlinkShow, UnitPopup_OnClick, FriendsFrame_ShowDropdown, ToggleWorldMap,
  GroupLootFrame_OpenNewFrame, MerchantFrame_Update, FloatingChatFrame_Update, print, message, /reload's slash entry.
- Replaced methods on Blizzard frames removed (Show, Hide, SetTexture, SetNormalTexture, SetPoint, Lock/UnlockHighlight,
  Enable, Disable, SetAlpha, SetStatusBarColor, StartMoving, SetText, AddMessage-free): all skins and modules use three
  shared helpers now: `HideBlizzard`, `KillTexture`, `Reapply` (api/api.lua), plus `AfterCombat` for protected work.
- Blizzard globals no longer written: CHAT_*_GET (channel tags are shortened inside pfUI's chat line hook), the UI option
  globals (ALWAYS_SHOW_MULTIBARS, SHOW_BUFF_DURATIONS, combat text ...: set through their 1.14 CVars), CLASS_ICON_TCOORDS,
  UIDROPDOWNMENU_DEFAULT_TEXT_HEIGHT, QUESTS_DISPLAYED, NAMEPLATES_ON, slot/spellbook cooldown globals.
- Config window: tree navigation (1.14.2 has CreateTreeListDataProvider, not CreateTreeDataProvider), the retail Menu
  manager, dropdown rows (1.14's XML loader drops `<DropdownButton>`, so they are built in Lua), search box on the client's
  SearchBoxTemplate, the "gold" panel entry (no GOLD string on 1.14). In the mock every page opens without an error.
- Totem bar rebuilt the 1.14 way: element buttons and flyout entries are secure action buttons, the flyout opens and closes
  from secure snippets (works in combat), Drop Totem Set is a /castsequence button (one press per totem), key bindings click
  the buttons. Totems are recognised by name (1.14 has no spell effect info). Layout changes wait for combat to end.
- Quest log: 22 rows on 1.14 without touching Blizzard's QUESTS_DISPLAYED (pfUI fills rows 7-22 after Blizzard's update).
- Combat log: 1.14 has Classic's combat log natively; pfUI's 1.12 rebuild of it is off there, the native filter bar is styled.
- Action bars: range colouring polls IsActionInRange (no range events on 1.14), usable/out-of-mana colouring follows
  ACTIONBAR_UPDATE_USABLE.
- Events 1.14 renamed are mapped for pfUI's frames (with unit filter): PLAYER_AURAS_CHANGED, BUFF/DEBUFF_UPDATE_DURATION_SELF,
  PLAYER/UNIT_COMBO_POINTS, FACTION_STANDING_CHANGED, MINIMAP_ZONE_CHANGED.
- Unit frame range fading polls on 1.14 (no UNIT_IN_RANGE_UPDATE). HasUnitXP restored (its removal upstream left a crash).
- Nameplates: the engine plate takes the clicks (overlay click forwarding and right-click emulation called blocked
  functions); overlap = nameplateMotion CVar, click-through = C_NamePlate settings, applied out of combat.
- Addon messages through C_ChatInfo with registered prefixes (update notice, heal prediction).
- UIDropDownMenu_SetWidth argument order, Blizzard drop down no longer opened by pfUI to measure it (taint into the unit menus).
- Error stacks: compat's handler wrapper keeps the stack of the failing handler (BugSack showed only compat114.lua before).

### Module checklist (1.14)
works = loads and runs in the mock session without errors, nothing known missing; **needs your check in game** for looks.
| Module | Status | Notes |
|---|---|---|
| gui (config) | works | tree pages, rows, search, defaults; scrolling: verify (wheel, bar, drag) |
| unlock, hoverbind, firstrun, share, addons, updatenotify, notify | works | |
| actionbar | works | secure buttons, paging by state driver, range/usable colouring polled; pet autocast toggle not possible |
| gryphons, xpbar, panel, minimap, tracking, farmmode, addonbuttons, afkcam, screenshot, easteregg, gm, custom | works | |
| hunterbar | not possible | no secure range condition for paging; option hidden on 1.14 |
| chat, chatcopy, whisperproxy, bubbles | works | every chat window's edit box restyled (build 34); class colours from the player cache |
| combatlog, combatlog_config | works (native) | Blizzard's combat log, filter bar styled |
| player, target, targettarget(+target), pet, pettarget, group, raid, focus, uf_tukui | works | secure unit buttons; focus is the native focus unit; members joining in combat show via unit watch |
| mouseover (/pfcast), focus commands (/castfocus, /swapfocus, /focusname) | not possible | prints the native macro line (`/cast [@mouseover,exists]...`, `/cast [@focus]`, `/focus Name`) |
| castbar, mirrortimers, energytick, buffwatch, buff, combopoints, reactive | works | |
| swingtimer | works | combat log driven, range colour and parry haste (35) |
| nameplates | works offline, needs check | pfUI plates, debuffs, cast bars, raid icons; clicks native |
| bags, itemclick, autovendor, sellvalue, itemcount, newitem, questitem | works | sorting by libbagsort (34); item use goes through Blizzard's secure bag buttons |
| loot, roll, loothistory | works | master loot menu on compat's Menu |
| tooltip, eqcompare | works | |
| map | works | |
| mapcolors | works (38) | 1.14: class colour circles through the map pin's own API; map tooltip names keep Blizzard's colour |
| mapreveal | not possible | 1.14 gives addons only the explored overlays; options hidden |
| totems | rebuilt | see above; "right click targets totem" not possible on 1.14 |
| equipmentmanager, lossofcontrol, bgscore, innervatecall, infight, autoshift, unusable, socialmod, macroicons | works | |
| marktracking | works (37) | finds marks on target, focus, mouseover, group targets and nameplates; row click to target not possible on 1.14 |
| radar | works (35) | group members only (1.14 gives no positions of others); click to target out of combat |
| friendnotes | native | 1.14 menus have Set Note; module off |
| feigndeath, nampower, superwow, unitxp, dllstatus | not possible | DLL features, not loaded |
| thirdparty, addoncompat | works | |

### Skin checklist (1.14)
| Skin | Status |
|---|---|
| Character, Spellbook, Talents, Inspect, Friends/Who/Guild/Raid, Honor, Quest Log, Gossip and Quest, Merchant, Trade, Trainer, Profession, Mailbox, Pet Stable, Taxi, Tabard, Petition, Guild Registrar, Game Menu, Popup Dialogs, Readycheck, RaidUI, Battlefield, Battlefield Score, Books (item text), Dress Up, Tooltips, Chat Channels, Macro, Stack Split, Coin Pickup, Quest Timer, Tutorial | load without errors in the mock; looks need your check |
| Color Picker, Opacity | load in game (the mock has no XML anchors), check |
| Auctionhouse | works (34): 1.14's side dress up frame; Bid/Auctions have no page buttons on 1.14 |
| Battlefield Minimap | works (34): BattlefieldMapFrame |
| GM Survey | cannot be checked offline (its 1.14 files are not in the published UI source) |
| Options (interface/new/sound/video), KeyBindings, Help, LFT, Transmog, Turtle Shop, Barbershop, Everlook | not loaded (1.12 / Turtle frames) |
| Time Manager, Communities | new skins (34); Communities rows and drop downs (37) |
| Mailbox | 1.14 names and 12 / 16 attachment slots; lenient mode removed (38) |
| Talents | 1.14 window name PlayerTalentFrame (37) |
| Macro icon picker | works (45): pfUI's own picker (pfMacroIconPicker) takes over from Blizzard's popup on New / Change; icon lists from GetMacroIcons & co. (all four exist on 1.14.2, which also leaves out the spell icons first, as Blizzard's own picker does) |

### Still open (after build 39)
Nothing known. Not checked offline (needs the game): looks, real combat, group features.

### In-game checklist for build 33
1. Log in, type /pfui: pages on the left, settings on the right; scroll a long page with the wheel, the bar and by dragging.
2. Fight something: no "Interface action failed" popup, no red errors; action bars page (stance / modifier) in combat.
3. Out of range spell -> button turns red; out of mana -> blue.
4. Open bags with B and with the bag button; close with Escape: pfUI's bag only, no Blizzard bag behind it.
5. Guild/party chat lines show the short tag ([G], [P]); shift-click a name in chat.
6. Quest log: 22 rows, scrolls, clicking a quest shows it.
7. Shaman: totem bar casts on click and key, hover shows the flyout (also in combat), Drop Set button casts one totem per press.
8. Nameplates: pfUI plates, click to target, right click to attack.
9. Type /pfcast or /castfocus: a line with the macro to use instead.

---

# Earlier history (builds before 33)

# pfUI -> Classic Era (1.14+) port, first pass

Source: github.com/brues-code/pfUI (1.12.1 + ClassicAPI fork). **Never run in a real client** - everything
below was checked statically and with an offline Lua 5.1 test harness (`lua5.1 test/test_compat.lua`).

## Install
Copy the `pfUI` folder into `Interface/AddOns/`. Tick "Load out of date AddOns" if your build isn't in the
TOC list (11404, 11503-11508). Log in and type **/pfcompat**: it prints the client build, what the compat
layer backfilled, and every API pfUI calls that this client still lacks. Send me that output.

## What changed
| Area | Change |
|---|---|
| `compat/compat114.lua` (new, loads first) | Script globals `this/event/arg1..9`; SetBackdrop on plain frames; Lua 5.0 leftovers; legacy globals (GetNumRaidMembers, GetSpellName...); `ClassicAPI` table; missing `C_*` members; aura-slot API; Base64 |
| `pfUI.toc` | New, no DLL gate. `API_Check.lua`, `pfUI_ClassicAPI.toc`, `pfUI_Turtle.toc`, `init/turtle.xml` removed |
| `api/api.lua`, `api/unitframes.lua` | `HasUnitXP()` always false (1.14's `UnitXP` is the XP function, not the DLL) |
| `libs/libspell.lua` | Spellbook slot -> spell id via `GetSpellBookItemName/Info` (1.14 `GetSpellInfo` has no slot form) |
| `modules/{tooltip,mapreveal,screenshot}.lua` | Lua 5.0 implicit `arg` table -> `...` |
| `init/modules.xml` | Dropped nampower, superwow, unitxp, thirdparty-vanilla, hdgraphic (1.12 DLLs / addons) |
| `init/skins.xml` | Dropped help, options-sound/video/new/interface, keybindings (frames no longer exist) |

## Known gaps (expect these to be broken or empty)
- Cast bars for units other than the player: depends on the build's `UnitCastingInfo` for other units.
- Features that need DLL data: precise range/line-of-sight, swing range, radar for non-group units,
  loot history list, map overlay reveal, class cache for chat colouring, bag auto-sort (inert stubs).
- Skins: friends/auction/trade/mail/macro/inspect/character reference frame names that moved in 1.14.
  Helpers are nil-safe so those parts simply stay unskinned; each needs per-frame fixing.
- Focus frame/`focus` unit and equipment manager depend on what your build provides.
- The script-globals shim replaces SetScript/HookScript on widget metatables. If you ever see
  "action blocked" taint reports naming pfUI, set `pfUI_Compat114_NoScriptShim = true` before it loads
  (and tell me - the alternative is rewriting ~800 handlers to `function(self, ...)`).
- API availability was read from the current Classic Era (1.15.x) UI source. A 1.14.4 client has fewer
  `C_*` namespaces; every backfill is feature-detected for that reason, but only `/pfcompat` on your
  client tells the truth.


## Update 2 (from the first in-game errors, build 42597 / interface 11402 = 1.14.2)
- New `compat/events114.lua`: `EventUtil`, a working `pfUI.events` (replaces `CreateFromMixins(EventRegistry)`, which has no
  `RegisterFrameEventAndCallback` on 1.14.2), `TableIsEmpty`, `Enum.NumericRuleFormatRounding`,
  `C_StringUtil.CreateNumericRuleFormatter`, safe `RegisterEvent` (unknown events no longer throw; listed by /pfcompat),
  and `PARTY_MEMBERS_CHANGED`/`RAID_ROSTER_UPDATE` -> `GROUP_ROSTER_UPDATE` with the legacy event name still seen by handlers.
- New `compat/apis114.lua`: `C_AddOns`, `C_Item`, `C_Container`, `C_Reputation`, `C_ColorUtil`, `C_CreatureInfo.GetCreatureID`,
  `C_UnitAuras.UnitAura` etc., as wrappers over the legacy globals 1.14.2 has.
- Tests: `lua5.1 test/test_compat.lua` (60) and `lua5.1 test/test_events.lua` (27).
- NOT fixed, known big gap: cooldown text, cast bars, swing timer and mirror timers use 12.0-style Duration objects
  (`C_DurationUtil`, `StatusBar:SetTimerDuration`, `Enum.StatusBarInterpolation`, DurationTextBinding). 1.14.2 has none of these.
  They need rewriting to OnUpdate-driven timers. `/pfcompat` now reports whether the client has the Enums.

## Update 3
- pfUI.lua: game font objects are set through a nil-safe helper (1.14.2 has no `SystemFont`).
- compat/apis114.lua: `GetNumFriends`, `GetNumOnlineFriends`, `ShowFriends`, `GuildRoster` from `C_FriendList` / `C_GuildInfo`.
- /pfcompat now resolves dotted names (`Enum.X`) properly; it wrongly listed `Enum.NumericRuleFormatRounding` as missing before.
- OPEN: "Interface action failed because of an AddOn" at login. Suspected cause: the script shim replaces SetScript/HookScript
  on the shared frame metatables, so Blizzard's own calls run through addon code. Need the exact blocked-action popup text.

## Update 4 (second batch of in-game errors)
Root cause of the SkinButton / first-run / buff cascade: `api/ui-widgets.lua` aborted at `CreateFromMixins(MenuStyleMixin)`
(nil on 1.14.2), so everything defined after it never existed.
- New `compat/ui114.lua`: `RunNextFrame`, `GetPlayerMapPosition`, `SetMapToCurrentZone`, stub `MenuStyleMixin`/`MenuVariants`,
  `SmoothStatusBarMixin` (no smoothing), `DirtiableMixin`, Button `SetTextColor/SetFont/SetJustify*`, and Cooldown
  `GetCountdownFontString/SetCountdownFormatter/SetMinimumCountdownDuration` with pfUI-drawn countdown numbers.
- modules/map.lua: `WorldMapButton` falls back to the modern map's ScrollContainer. The world map module is otherwise untested/likely wrong.
- Tests: test_ui.lua (15).
- Still not done: Duration-object code (castbar, swing timer, mirror timers, nameplate cast), Menu/Dropdown restyling, icon picker.

## Update 5
- Real cause of the persistent `SkinButton` nil: ui-widgets.lua line 111 used `ButtonStateBehaviorMixin` /
  `DropdownSelectionTextMixin` (retail 10.x). Empty stubs added so the file loads.
- `/pfcompat errors` prints the first distinct pfUI errors of the session (later ones are mostly fallout).
- Shims: `IsFrameType`, `GetUnscaledWidth/Height`, `Cooldown:Clear`.
- BIG REMAINING GAP: the whole widget layer is retail/12.0-style and absent on 1.14.2: `DropdownButton` + `SetupMenu`/`MenuUtil`,
  `ScrollBox`/`ScrollUtil`/`DataProvider` lists, `ScrollingEditBoxTemplate`, `VerticalScrollBarTemplate`.
  `api/ui-widgets.xml` cannot load as is. Used by gui.lua (config), addons, share, chatcopy, equipmentmanager, unlock,
  loothistory, combatlog_config, icon picker. Needs compat implementations or rewrites on classic widgets.
- Also absent: C_LootHistory, C_NewItems, C_PlayerCache, C_LossOfControl, C_PaperDollInfo, C_MapExplorationInfo,
  C_MerchantFrame, C_QuestLog, UnitCastingDuration/UnitChannelDuration, SortBags.

## Update 6
- IMPORTANT fix in the script shim: if a handler threw, `this/event/arg1` were left pointing at the failed handler's frame, which
  corrupted every later handler (e.g. `pfUI.lua:412 pairs(nil)`, many cascades). The shim now restores them via pcall and rethrows.
- NUM_SHAPESHIFT_SLOTS, IsSpellOverlayed (stub), `IsEnabled()` is a boolean now (ui-widgets arrow buttons),
  bag search box texture parts, BlackoutWorld guard.
- Known remaining from this report: loothistory (ScrollBox), world map module (1.12 map frames).

## Update 7
- FOUND the "script ran too long" / "Interface action failed because of an AddOn": `C_QuestLog.GetQuestIDForLogIndex` returned 0
  (not nil) past the end of the log on 1.14.2, so `questitem.lua` Seed() looped forever. Fixed (nil only when the entry is missing, 0 for headers).
- `hooksecurefunc` callbacks now see `this` (first argument) - fixes skins/blizzard/character.lua:163.
- `GetFrameType`, `WorldMapButton` alias to the modern map's ScrollContainer.
- `/pfcompat log` opens a copyable box with the first distinct pfUI errors (captured from the chat frame, since another addon owns the error handler).
- Open: buff.lua cascade root cause unknown, `pfUI.chat.SetupRightChat` nil (chat module probably failed earlier), bags.lua:273.

## Update 8 (full error list from /pfcompat log era)
- TAINT FIX (`compat114.lua:156 forbidden object from code tainted`): the this/event/arg1 shim and the safe-RegisterEvent shim no longer
  replace methods on the shared frame metatables (Blizzard's own SetScript/RegisterEvent calls ran through addon code). They are now
  per-frame: `pfUI.env.CreateFrame` (set in pfUI.lua) shims every frame pfUI creates, and existing unprotected Blizzard frames are shimmed
  at load and after each Blizzard_* LoD addon loads. Frames pfUI gets some other way (e.g. a new ChatFrame from FCF_OpenNewWindow) are not shimmed.
- ROOT CAUSE of the buff cascade: `C_UnitAuras.UnitAuraBySlot(unit, nil)` compared nil >= 1000 (compat114.lua:422), aborting button creation.
- ROOT CAUSE of the chat cascade (SetupRightChat, panel.right, bags:273, firstrun:249): `LinkUtil.RegisterLinkHandler` missing -> shim via SetItemRef hook.
- ManaBarColor, ShowNameplates/HideNameplates/ShowFriendNameplates/HideFriendNameplates (CVars), GameTooltip:HasItem, Animation:SetChange,
  UnregisterEvent of unknown events no longer throws.
- NOT done: pfUIDropdownTemplate / pfUIScrollingEditBoxTemplate / ScrollBox (unlock, addons, share, loothistory, equipmentmanager, gui),
  Duration-object modules (castbar, swingtimer, roll, mirrortimers), farmmode (`CreateFrame("Minimap")`), mapcolors (WorldMapParty frames),
  skins for renamed frames (friends, gossipquest, mail, popup_dialogs), combatlog_config filter button, ui-widgets EnableModelControls nil frame.

## Update 9
- pfUI.lua: modules/skins now load through a logged xpcall (`pfUI.loadlog`), errors still go to the error handler.
- `/pfcompat modules` opens a copyable report: which modules/skins loaded, which failed (with trace), what config has disabled.
- Symptom that prompted this: log empty, no errors, wizard gone, but minimap/actionbars still Blizzard -> either saved
  config from the broken early sessions (pfUI_init steps marked done / modules disabled) or modules silently not running.

## Update 10
- ROOT CAUSE of "nothing but a few frames is pfUI": since the shim became per-frame (update 8), pfUI's own main frame (created in pfUI.lua,
  which does not run inside pfUI.env) was not shimmed. Its OnEvent handler reads `arg1`, so it never matched the addon name and the module
  loader never ran (/pfcompat modules: registered 113, attempted 0, bootup=true). pfUI.lua now creates it via the shimmed CreateFrame.

## Update 11
- Reported after modules finally loaded: chat not working, WASD dead (keyboard captured), mouse still works.
- `ChatFrameEditBox` (1.12 global) aliased to `ChatFrame1EditBox`; chat.lua:622 used it unguarded. 1.14 has one edit box per chat frame, so
  pfUI's single-edit-box chat restyle only covers the default frame.
- Login safety net: 2s after PLAYER_ENTERING_WORLD any keyboard focus is cleared; `/pfcompat focus` prints who holds focus (and who was released).

## Update 12
- chat.lua:378 `ChatFrameNResizeBottom` (1.12-only) guarded - this error fired on every chat message and made chat look dead.
- bags.lua:224 keyring bag guard; `C_Item.GetItemInfo(nil)` returns nothing instead of a usage error (bags.lua:483).
- popup_dialogs skin uses `dialog.wideEditBox` / `dialog.editBox`; EnableModelControls(nil) guarded.
- Keyboard: frames given OnKeyDown/OnKeyUp now also get `SetPropagateKeyboardInput(true)` (1.12 let bindings through; 1.14 swallows keys).
- `/pfcompat focus` shows the keyboard-focus history (poll every 0.25s) in the copyable box.
- STILL UNEXPLAINED: WASD/chat dead. Need the focus history output.

## Update 13
- chat.lua:565: scroll buttons are `ChatFrameNButtonFrame<Up|Down|Bottom>Button` on 1.14; handled with a fallback and nil guards.
- pfUI-created EditBoxes now get `SetAutoFocus(false)` by default.
- `ScrollUtil.InitScrollFrameWithScrollBar` for plain classic-slider scroll frames (XML OnLoad error).
- Keyboard diagnostics print to chat by themselves 6s and 20s after login: MOVEFORWARD / TURNLEFT / OPENCHAT bindings, keyboard-focus holder,
  and every visible frame with keyboard enabled. Needed because with a dead keyboard /pfcompat can't be typed.
- Still unknown: why WASD/Enter die. To check: does it happen with pfUI disabled?

## Update 14 - FOUND the dead keyboard
- Cause: the compat files' own probe frames. They create one frame of every widget type (incl. "EditBox") to find its metatable.
  On 1.14 a visible orphan EditBox autofocuses and grabs the keyboard -> WASD and Enter dead, only the mouse works.
  Confirmed by the login report: two `<anon EditBox of nil>` with keyboard enabled, one holding focus at 20s.
- Fix: `compat.probe()` creates probes hidden, EditBox with autofocus off + ClearFocus. All probe sites use it.
- `C_Container.GetContainerItemCharges` returns 0 (bags.lua:478 compared nil > 1).

## Update 15 (keyboard works; first full module report: 94 ok, 19 failed)
- NEW `compat/duration114.lua` (+ test_duration.lua, 26 tests): the Duration API rebuilt on one OnUpdate frame:
  `C_DurationUtil.CreateDuration/CreateDurationTextBinding`, `StatusBar:SetTimerDuration`, `UnitCastingDuration/UnitChannelDuration`,
  `Enum.StatusBarInterpolation/StatusBarTimerDirection/DurationTextBindingProperty/PlayerSwingType`.
  Targets: castbar, roll, mirrortimers, energytick, buffwatch, swingtimer (loads; swing events still need Nampower-style data), ui-widgets infobox.
- `C_UnitAuras.GetAuraDispelTypeColor` returns a colour object from DebuffTypeColor (player unit frame crashed on nil).
- `TEXT()` stub (raid), `pfUI.env.PlaySound` maps 1.12 sound names to SOUNDKIT ids, `pfUI.env.ChatFrameEditBox` = ChatFrame1EditBox
  (chat.lua:624: a non-frame global of that name already exists on 1.14.2, so the _G alias never applied).
- Remaining failures: dropdown/scroll-list widgets (unlock, addons, loothistory, equipmentmanager, share), farmmode (Minimap frame type),
  mapcolors, combatlog filter button, skins friends/gossipquest/mail/popup_dialogs/dressup.

## Update 16
- Report after update 15: bootup=true, only 13 of 113 modules attempted (loader stopped after `addons`). Cause not proven; the likely
  candidate is a throwing error handler ending the loop. The loader now calls the error handler under pcall and wraps each
  LoadModule/LoadSkin in pcall, so one bad module/handler cannot end the loop.
- NEW `compat/menu114.lua` (+ test_menu.lua, 17 tests): `CreateFrame("DropdownButton", ..., "pfUIDropdownTemplate")` is built in Lua
  (compat.BuildDropdown, via pfUI.env.CreateFrame): SetupMenu/GenerateMenu/SetDefaultText/SetEnabled, root:CreateRadio/CreateButton (with
  submenus)/CreateCheckbox/CreateTitle/CreateDivider, scrolling for long lists, click-away close. `MenuUtil.CreateContextMenu`,
  `MenuResponse`, no-op `SetPropagateMouseMotion/Clicks`.
- Not covered: ScrollBox lists (loothistory), ScrollingEditBox (share, popups), IconDataProvider (equipmentmanager), farmmode, mapcolors, skins.

## Update 17 (report: 100 ok / 13 failed; /pfui opens, but the pages are empty)
- Cause of the empty config pages: frames made by XML templates (pfUIScrollFrameTemplate: ScrollFrame, its Content scroll child, the scroll bar)
  were not shimmed, so their OnShow handlers had no `this`. compat.CreateFrame now shims the children of any frame created with a template.
- ScrollUtil.InitScrollFrameWithScrollBar handles pfUI's EventFrame scroll bar (Track/Thumb): wheel scrolling + thumb placement.
- UnitIsTapped/UnitIsTappedByPlayer (from UnitIsTapDenied), StatusBar:SetColorFill, pfUI.env.C_Item.GetItemInventoryType (slot table / link -> Enum.InventoryType),
  mapcolors guard.
- Still failing: share (ScrollingEditBox), farmmode (Minimap frame type), equipmentmanager (IconDataProvider), loothistory (ScrollBox list),
  skins friends / gossipquest / mail / popup_dialogs / dressup.

## Update 5
- compat/apis114.lua: `C_ColorUtil.GenerateTextColorCode` now returns `aarrggbb` (no `|c`), as pfUI expects. The old
  fallback returned `|cffffffff`, which pfUI prefixed with another `|c`, so the player frame showed raw `|c1 |cLitbrngr`.
- Not re-tested (no Lua in this environment). Still open: loot history list, 5 Blizzard skins, share/equipment/farm widgets.

## Update 6
- pfUI.lua `LoadSkin`: the skins Friends, Gossip and Quest, Mailbox, Popup Dialogs and Dress Up Frame run in a lenient
  environment. Any missing Blizzard global (or `_G["Name"]`) becomes a dummy object that swallows calls, so these skins no
  longer abort on frames that don't exist on 1.14.2. Parts for missing frames are simply not skinned.
- skins/blizzard/mail.lua: guarded the Stationery background lines (the locals are only filled in later).
- modules/loothistory.lua: `SetElementIndentCalculator` is skipped when the client's ScrollBox lacks it (rows not indented).
- Untested in a client and not run offline (no Lua available here).

## Update 7 (third batch of in-game errors)
- compat/ui114.lua: `UnitReactionColor` (fixes the player frame module), `IconDataProviderExtraType/IconType`,
  `CreateAndInitFromMixin`, a working `IconDataProviderMixin` (built from GetMacroIcons/GetMacroItemIcons).
- api/ui-widgets.lua: `pfUIScrollingEditBoxTemplate` rebuilt in Lua (scroll frame + multiline edit box) for the share window
  and chat copy.
- modules/mapcolors.lua: raid map buttons guarded. modules/farmmode.lua: skipped when the client can't create a Minimap frame.
- pfUI.lua: Friends, Gossip and Quest, Popup Dialogs and Dress Up Frame skins are skipped (Blizzard default look) until rewritten
  for the 1.14 frames; the lenient mode only stays on for Mailbox. The dummy object no longer returns functions for fields.
- Syntax of all edited files checked with a Lua 5.1 parser; behaviour untested in a client.

## Update 8 (visual problems from screenshots)
- SkinButton now hides the Left/Middle/Right/... pieces of Blizzard buttons (HideButtonArt) -> no more half Blizzard buttons.
- StripTextures also hides atlas-drawn textures and NineSlice/Bg child art.
- bags.lua: slot glow / quality border / new-item overlays are killed on every slot.
- actionbar.lua: MainMenuBar is parked under a hidden frame, Blizzard ActionButton1-12 and the MultiBar buttons are hidden.
- chat.lua: tab and edit box textures are hidden by type, not by region number (those numbers were 1.12-specific).
- New /pfdump [FrameName] prints textures and children of a frame (or the one under the mouse) for exact skin fixes.
- Not fixed: bag sorting (stub, needs a real implementation), world map layout and border, Friends / Quest Log / Gossip /
  Popup Dialogs / Dress Up skins.

## Update 9
- actionbar.lua: bar buttons are now SecureActionButtonTemplate buttons (type action / pet / spell attributes). 1.14 blocks
  UseAction from addon code ("pfUI has been blocked from an action only available to the Blizzard UI"). Keys are bound with
  SetOverrideBindingClick to the buttons. Limitation: attributes cannot change in combat, so page changes in combat are applied
  when combat ends. Pet autocast on right click and the grid/pickup-on-click mode are not available on secure buttons.
- chat.lua: the edit box is no longer reparented (1.14 finds its chat frame through the parent -> typed text did not send).
- tooltips skin: hides the Blizzard tooltip border; reaction/class border colours go to pfUI's border.
- minimap.lua: hides the Blizzard clock button.
- skins/blizzard/friends.lua rewritten defensively (every piece looked up by name, each call in pcall).

## Update 10
- chat.lua: Enter safety net (HookScript after Blizzard's handler). If the box is still open with text, plain text is sent with
  SendChatMessage and a one-line report (chat type, target, parent, chatFrame) is printed to find the real cause.

## Update 11
- chat.lua: found from a screen recording: typed text was sent but never appeared. The AddMessage hook called
  `GetCurrentChatEvent`, which does not exist on 1.14, so every chat line errored and was dropped. Now it falls back to "no
  sender info", every line is processed inside pcall and shown even if processing fails (the first error is printed once),
  and the history backfill is skipped when BackFillMessage is missing.

## Update 12 (from two screen recordings)
- Unit frames (player, target, party, ...) are now SecureUnitButtonTemplate buttons: left click targets, right click opens
  Blizzard's unit menu (PlayerFrameDropDown etc.) through the secure "menu" action. TargetUnit from addon code is blocked on 1.14,
  which is why you could not target yourself. Known limit: secure frames cannot be shown/hidden/moved in combat, so a unit frame that
  appears or changes size mid-fight may be blocked until combat ends (RegisterUnitWatch would be the next step).
- autoshift.lua: string.gfind -> string.gmatch. actionbar.lua / easteregg.lua: SetIgnoreFramerateThrottle only if it exists.
- tooltip.lua: GameTooltip:HasUnit / GetUnitGUID replaced by GetUnit() (returns the unit token on 1.14).
- combatlog.lua: AdditionalFilterButton nil-guard. (Still open: the combat log filter list uses Blizzard ScrollBox features
  1.14.2 lacks: ScrollBoxListView initializer, SetAlignmentOverlapIgnored.)
- pfUI.toc: [AllowLoadTextLocale] directives removed (1.14.2 treats them as part of the file name -> "Couldn't open locales_koKR.lua").
  The locale files only define tables, so loading all of them is harmless.
- Still blocked in 1.14: TargetUnit/CastSpellByName from addon code in focus.lua, mouseover.lua, radar.lua, superwow.lua, bags.lua
  (item use). Those modules need secure buttons or macros too.

## Update 18 (checked against the real 1.14.2 UI source, build 42214, in an offline client mock)
All 77 modules and 36 skins now load in the mock; nothing is skipped any more. Not run in a real client.
- Unit frames: "show while the unit exists" is handed to the client's unit watch (RegisterUnitWatch), so target / party /
  raid frames appear and disappear during combat. Unit changes, forced show/hide and raid re-sorting that 1.14 forbids in
  combat are queued and applied when combat ends (api/unitframes.lua, modules/raid.lua).
- Action bars: the main bar pages through a secure state driver (stances, forms, stealth, bar page, pagemaster modifiers),
  so it switches during combat. Buttons no longer get SetID on every refresh (it broke the slot on other pages and is
  blocked in combat). Bar layout / pet bar / shapeshift bar changes during combat are postponed; the pet bar also has a
  "[pet] show; hide" visibility driver.
- New compat/scroll114.lua: 1.14.2 has ScrollBox, but an older revision. pfUI's list views are adapted (initializer
  signature, one frame pool per row kind, grid cell size, ReinitializeFrames, RemoveDataProvider). Used by loot history,
  addon list, config search, equipment manager, combat log filters, icon picker. Loot history uses the client's own
  C_LootHistory.
- compat/final114.lua (now loaded): item-id helpers, repair cost, unit helpers; functions only Blizzard code may call
  (TargetUnit, CastSpellByName, UseAction ...) print one chat notice from pfUI modules instead of the "blocked" popup.
  Affects /pfcast, /castfocus, /swapfocus, totem bar clicks, radar clicks, auto-unshift. Use macros
  (/cast [@mouseover] Spell) for these. Bag disenchant / pick lock buttons are hidden for the same reason.
- Skins Gossip and Quest, Popup Dialogs, Dress Up Frame rewritten for 1.14 frame names and enabled again.
- World map: no resize of the 1.14 map canvas, black fullscreen backdrop removed, cursor corrected for the map scale,
  Ctrl / Shift + wheel on the canvas, coordinates from the canvas.
- Fixes: GROUP_ROSTER_UPDATE no longer reaches handlers that only registered the 1.12 names (nameplates error), portrait
  GetModel -> GetModelFileID, ready check bar (1.14 passes the time to ShowReadyCheck), farm mode backdrop, share / chat
  copy edit box no longer inherits the client template its Lua replacement conflicted with, paper doll border colour
  (pfUI.cache.er was never set), C_PaperDollInfo.GetInventorySlotInfoForInvSlot, TOC lists 11402.
- Still open: chat restyle covers the default chat frame's edit box only; raid members who join mid-fight show up after
  combat; pet autocast toggle by right click; focus emulation commands.

## Update 19 (from the first in-game screenshots of build 17)
- castbar.lua:116 `SetTimeSpan`: the Duration object gained SetTimeSpan, HasExpired, GetElapsedPercent,
  GetRemainingPercent and Assign (all of them are used by castbar / nameplates / swing timer / info box).
- "Lua Warning: Unable to create frame type: Minimap": farm mode no longer probes for a second Minimap.
- Icon picker (equipment manager) empty + "CalculateDataIndices unsupported size 2671/500": grid views get a fixed row
  height, which makes the old ScrollBox virtual (only visible cells are built).
- Bags: the 4 teal slots were the keyring; 1.14 reports its real size for container -2. pfUI's modules now see 0 there,
  so the keyring only shows when toggled.
- Minimap: north marker hidden; the Blizzard clock is hidden when Blizzard_TimeManager loads (it loads after pfUI).
- Character window: portrait hidden (background layer on 1.14).
- Friends / Who / Raid: frame art made transparent instead of hidden (Blizzard re-shows it on every page change), insets
  and who column headers skinned, tab width measured from the font string (the squeezed Guild tab).
- Game menu: pfUI's buttons sit above the Blizzard buttons, which are pushed down on every open (1.14 re-anchors them
  and resets the height each time). pfUI's addon list button is labelled "pfUI AddOns".
- Spellbook side tabs and scroll arrow buttons lose their leftover Blizzard art.
- The keyboard report that printed to chat 6s and 20s after login is removed (/pfcompat focus still shows it).
- chat.lua: the 1.14 chat resize handle (ChatFrameNResizeButton) is made invisible and unclickable.
- SkinButton: buttons were transparent because the Blizzard-art cleanup ran after the backdrop was applied and wiped the
  backdrop's own fill texture ("Center", which lives on the button on 1.14). Order swapped; affects every skinned button.
- gui.lua: config checkboxes used SetChecked() without an argument, which checks the box on 1.12 but unchecks it on 1.14.
  Every enabled option showed as unchecked, so clicking an "off" looking box wrote the value it already had.
- Config window scrolling: pfUI's scroll template stretches the content frame over the scroll frame and expects the
  client to measure the scroll range from the content's children (ClassicAPI does). 1.14 uses the content frame's own
  height, so the range was always 0: no bar, no wheel scrolling. compat/ui114.lua now sizes the content from its lowest
  shown child (on show, on resize, on UpdateScrollChildRect) and the thumb can be dragged / the track clicked.
  Could not be verified in the mock (it has no real layout); needs an in-game check.

## Update 20 (second batch of in-game screenshots)
- FloatingChatFrame.lua:970 in the setup wizard's chat step: 1.14's FCF_SetChatWindowFontSize takes (self, chatFrame, size).
  The error stopped the chat layout half way, which left the black chat backgrounds.
- Chat: the minimise button (ChatFrameNButtonFrameMinimizeButton) is hidden and unclickable.
- eqcompare.lua:21 SetHyperlinkCompareItem: 1.14 uses the client's own GameTooltip_ShowCompareItem.
- Tooltip border kept the class / reaction colour of the last unit (green item tooltips): reset on clear and hide.
- Friends window: bottom tabs and Friends / Ignore tabs are sized and placed by hand (no overlap, Guild tab full width),
  status drop down sits above the Friends / Ignore tabs, raid "all assist" check box skinned.
- Not done: the Chat Channels window (Blizzard_Channels, 1.14 only) has no pfUI skin. The one-off
  "<unnamed>:OnLoad: Attempt to access forbidden object from code tainted by an AddOn" is not traced yet.

## Update 21
- New skin "Chat Channels" (skins/blizzard/channels.lua) for the 1.14-only Blizzard_Channels window.
- Macro window: macro.lua:26 (`MAX_MACROS` is nil on 1.14) aborted the skin. 1.14 has its own branch now: Blizzard's
  layout is kept (button grid in a scroll frame, Save / Cancel), only the art is replaced.
- Icon picker: ui-widgets.lua:1158 `provider` nil. The icon provider is released when the popup closes, but rows were
  still refreshed afterwards; rows and clicks now recreate it.
- Equipment manager "Invalid inventory slot in SetInventoryItem": 1.14.2 has no EquipmentManager_UnpackLocation, so item
  locations had no slot. The packed location of GetInventoryItemsForSlot is decoded in compat/final114.lua.
- Honor tab: rank title and "(Rank n)" are anchored to each other on one line, centred on the bar.

## Update 22
- REGRESSION from build 22 fixed: empty config pages. Resizing the scroll content frame emptied the pages on the real
  client. The content frame is left untouched again; compat/ui114.lua keeps its own scroll range (lowest shown child
  minus the visible height) and uses it for the wheel, the bar and thumb dragging.
- ui-widgets.lua:493 (`icon` nil): arrow button handlers used `this`, which is not set for Blizzard buttons reached
  through a parentKey (Chat Channels scroll buttons).
- Drop down menus (chat tab menu, unit menu): both Blizzard border frames are made invisible, the list gets one pfUI backdrop.
- loot.lua:310 `dropdownFrame` nil: UIDROPDOWNMENU_INIT_MENU is a frame on 1.14, a name on 1.12 (GetDropDownInitMenu()).
- InputBoxTemplate edit boxes created by pfUI lose the Blizzard border art (equipment manager name / search boxes).
- Spellbook side tab: the checked overlay was additive (bright pink wash); now a faint flat highlight.
- Who page: backdrop on the edit box inset instead of the oversized edit box (it cut through the result count).
- World map: "Switch to current zone" toggle moved to the strip below the map (it sat on the Battle Map drop down).
- Open: "<unnamed>:OnLoad: Attempt to access forbidden object" when Chat Channels loads; Chat Channels header rows.

## Update 23
- Nameplates: nameplates.lua:1184 (`raidicon` nil) aborted the creation of every pfUI plate, so Blizzard's plates stayed.
  On 1.14 the plate frame has no regions of its own (Blizzard draws into plate.UnitFrame): pfUI now draws its own raid
  icon (RAID_TARGET_UPDATE) and hides plate.UnitFrame when a unit is bound.
- ClassicAPI unit events mapped in the event shim: UNIT_AURA_DELTA -> UNIT_AURA, UNIT_DYNAMIC_FLAGS -> UNIT_FLAGS
  (nameplate debuffs / tapped colour, buffwatch, loss of control, equipment manager triggers).
- tooltip.lua:279: GameTooltip:GetUnitGUID does not exist on 1.14; the GUID comes from the tooltip's unit token.
- Tracking menu: the client's own tracking list (repair, mailbox, trainers ...) is toggled with
  SetTracking(index, enabled); pfUI called it the ClassicAPI way (index only), so nothing happened. The check state comes
  from GetTrackingInfo's "active" value; MINIMAP_UPDATE_TRACKING refreshes the button.
- World map zone label: pfUI set WorldMapTextFont to 102pt for the 1.12 map canvas; 28pt on 1.14.
- Tracking button: icon, tooltip and left-click-off also cover the 1.14 tracking switches that are not spells.
- Spellbook: the side tab fixes of the last builds had landed on the spell buttons loop instead of the tab loop; moved.
- Chat Channels: channel button beside the chat restyled; ButtonFrameTemplate inset (strip between Add / Settings) removed;
  channel rows and category headers restyled whenever the list is rebuilt.
- Chat: Blizzard's screen clamp (SetClampRectInsets -35/35) pushed the chat frames sideways out of pfUI's panels; switched off and kept off.

## Update 24 (taint)
- "Attempt to access forbidden object from code tainted by an AddOn" (Chat Channels -> Communities_LoadUI): the compat layer
  replaced the global hooksecurefunc and re-assigned Blizzard's global tables (`_G.Enum = _G.Enum or {}` etc.), which
  taints them for all Blizzard code. hooksecurefunc's `this` wrapper now lives only in pfUI's environment
  (compat.envExtras, pfUI.api.hooksecurefunc); Blizzard globals are only created when missing.
- Chat frames: Blizzard's screen clamp switched off (text pushed out of the panels). Loot roll timer nil guard.
