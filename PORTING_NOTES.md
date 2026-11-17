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
