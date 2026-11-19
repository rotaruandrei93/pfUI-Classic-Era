# pfUI for WoW Classic Era (1.14)

A port of [pfUI](https://github.com/brues-code/pfUI), the complete user interface replacement, from the
1.12.1 client (with the ClassicAPI / Nampower / SuperWoW / UnitXP DLLs) to the **unmodified 1.14 Classic Era
client** (interface 11402 and later). No DLLs needed.

Current build: **74**, based on upstream pfUI commit `be738b67` (18 Nov 2026).

## Install
1. Download `pfUI-1.14-port_74.zip`, the newest build, from the `releases/` folder of this repository (only the newest
   build is kept there).
2. Delete the folder `Interface/AddOns/pfUI` of your game.
3. Unzip and copy the `pfUI` folder into `Interface/AddOns`.
4. If your game build is newer than the TOC lists, tick "Load out of date AddOns" on the character screen.

Your settings are kept. Type `/pfui` in game to open the settings. `/pfcompat` prints what the compatibility
layer filled in for your client, `/pfcompat log` shows the first pfUI errors of the session.

## What works
Nearly every pfUI module and skin loads and runs on 1.14. Features the 1.14 client forbids to addons were rebuilt
the 1.14 way: action bars, unit frames and the totem bar use secure buttons, so they work in combat and never cause
"Interface action failed because of an AddOn". Windows that only 1.14 has (Chat Channels, Communities, Time Manager,
the game's option windows, Key Bindings, the AddOn list, Looking For Group) get pfUI's look too, and the windows
Blizzard rebuilt for 1.14 (mailbox, merchant, trade) are fitted to their new shape. The full module and skin
checklist, with what is still open and what cannot work on 1.14, is in [PORTING_NOTES.md](PORTING_NOTES.md).

Servers with Turtle WoW's content on the 1.14 client (RavenCraft, CapyCraft / Capybara Paradise) are known by their
realm name or Turtle WoW's own windows (General > Interface > Turtle WoW Content: automatic, always, never): Turtle
WoW's enchants and formulas in the character panel, its raids in the auto marker, its rested XP cap.

Built in since build 47, with their settings in `/pfui`: pfUI-CustomMedia (about 80 fonts, 400 bar textures, 30
gryphon pictures, button and bag slot backgrounds), pfUI-chatscrollbutton (a jump-to-bottom button in scrolled-up
chat), pfUI-eliteoverlay (dragons on elite and rare unit frames), pfUI-DQB (white text on dark pages in the quest,
gossip, quest log, book and letter windows, on by default, in General > Appearance) and pfUI-addonskinner (pfUI's look for 64 other addons; written
for their 1.12 versions, so some may not fit their 1.14 versions: a failing skin says so in chat and can be switched
off). Also ten Chinese-capable fonts. Do not install those addons separately any more.

Built in since build 52 (Character > Enchants & Stats): Better Character Panel (the enchant of each item beside its
slot on the character and inspect windows, the weapon's temporary enchant, a red mark on items that could be
enchanted but are not) and Better Character Stats (a stats panel beside the character window: hit, crit, spell power
by school, mana regeneration, avoidance and the numbers against a level 63 boss). Rebuilt on the 1.14 client's own
functions: Nampower is not needed. Do not install those two addons separately.

Built in since build 53 (Combat > Proc Alerts): ProcDoc (big pulsing pictures around the character while a proc is
up, such as Clearcasting, Shadow Trance or Overpower, with the seconds left and a sound). Do not install it
separately.

Built in since build 54 (Actionbar > Trinkets): TrinketMenu (your two trinkets as buttons, a menu of the trinkets in
your bags to swap in, and an auto queue that swaps in the next one when a trinket goes on cooldown; /tm). Do not
install it separately.

Built in since build 55 (Combat > Auto Marker): AutoMarker (save a pack's raid marks once with /am, then mark the
whole pack again with one key or Shift+Ctrl over one of its mobs; its own packs for Turtle WoW's raids and dungeons;
some encounters marked by themselves). On 1.14 it marks through visible nameplates and targets. Do not install it
separately.

Built in since build 56 (the Outfits button on the character window, Character > Outfits): Outfitter, in place of
the equipment manager (outfits, accessory outfits worn over them, and special outfits worn by themselves: riding,
dining, swimming, cities, battlegrounds, the Argent Dawn zones, stances and forms, and Pepo's boss / trash outfits by
target). Do not install it separately.

The port follows upstream pfUI: its new features come in with each merge (the latest brought the redesigned config
window with live previews of unit frames, raid grids and nameplates, and cast bars on party and raid frames).

Without Battle.net (private servers) the Friends list's Available / Away / Busy menu sets your in-game AFK / DND, as
/afk and /dnd do (Blizzard's menu only sets the Battle.net status).

pfUI never replaces Blizzard's functions, handlers or settings, with two documented exceptions: the font constants the
game engine reads (combat text, names over heads) and the chat windows' AddMessage, which pfUI's chat features need;
both are explained in PORTING_NOTES.md (builds 38 and 39) and checked by the offline tests.

Copying text (Share, chat links, the website on the About page): 1.14 lets only Blizzard's own code use the
clipboard, so pfUI selects the text and you press Ctrl+C.

Not possible on 1.14 (and what replaces it):
- `/pfcast`, `/castfocus`, `/swapfocus`, `/focusname`: addons may not cast, target or focus. The commands print the
  game's own macro line that does the same, e.g. `/cast [@mouseover,exists][@target,exists][@player] Spell`.
- Clicks through buff and aura icons (no SetPassThroughButtons on 1.14.2). Hunter range paging (no secure range
  condition; use modifier paging), map reveal (1.14 gives addons no data on
  unexplored areas), right click on a totem to target it, pet autocast toggle by right click.
- DLL features (Nampower spell queue, SuperWoW, UnitXP distances).
- More macro slots: 120 general and 18 per character are the game's limits.

Still open in build 74: Inspect does not open for some players with pfUI (if it happens, the chat asks for the text
of /pfcompat inspect, which shows where it stopped), and whether RavenCraft / CapyCraft keep Turtle WoW's spawn
numbers, which AutoMarker's built-in packs depend on (/am get on a raid trash mob names its pack if they do). To be
confirmed in game: aux in the auction house (build 72), the new automation, mailbox, action sets and threat meter modules (build 71), build 63's fixes (outfits switching one item at a time, scrolling to the ends of lists, clock and shop windows), build 62's fixes (Outfitter, settings pages, friends, keybind highlight, bags, auction house, scroll bars, world map, trinket queue window and bar), build 61's fixes (outfits laid out as on 1.12, keybind mode highlight, stats panel inside the character window, scroll bar width, trinket bar look, world map size and its zone outline, model zoom, auction search row), the spellbook / talents opening beside the stats panel (build 59), the Turtle WoW content (build
57), outfits (build 56), the auto marker (build 55), the trinket bar (build 54), proc alerts (build 53), the
character panel (build 52: enchant texts in place, the panel's numbers against your gear, spell hit in particular),
build 51's fixes (world map outline and error, keybind mode, settings search, macro window, smooth scrolling,
auction house rarity box, server windows), build 49's and 50's fixes, the built-in extras (build 47), and a cursor
that jumps when clicking to turn the camera (seen on Linux; likely Wine / Proton under Wayland, not pfUI).
Looks, real combat and group features are checked in the game.

## Reporting a problem
A screenshot of what looks wrong (the window, with the problem marked) is the most useful report: the offline tests
check errors, taint and layout, but cannot see the game. For a Lua error, add the error window's text or the output
of `/pfcompat log`, and say which profile you use (Nostalgia, Modern, ...).

## Build history
- **74**: pfQuest built in; aux errors fixed; threat meter dock and diagnostics; marks remembered; TrinketMenu as on 1.12; shop pictures.
- **73**: aux loads on Windows (folder renamed); settings from the Escape menu in front; mail Log button moved.
- **72**: aux built in (auction house).
- **71**: automation (from _LazyPig), mailbox helpers (TurtleMail), action sets (SimpleActionSets), threat meter (TWThreat), Flurry on the swing timer.
- **70**: chat cursor back; slash commands in the shared chat history.
- **69**: Display Overheal applies at once; shared, kept chat history (arrow keys); inspect trace step.
- **68**: Kalimdor outline from its zones' positions; stats panel wheel glides; stopwatch title stays; clock options closer.
- **67**: Outfitter tick follows the gear; equipment manager removed; stats panel bar and icons; clock / stopwatch; help window frame; inspect quality borders and target switching; /pfmap.
- **66**: map outline error fixed; Outfitter keeps hand changes and has its on-screen button; auction page line; stats panel icons and scroll bar; keybind highlight; clock; help window, friend tooltip, unlock arrows; unlock mode by Ctrl+Shift+U with undo / redo.
- **65**: Kalimdor's outline on the world map placed onto Kalimdor (the game draws it beside it).
- **64**: Outfitter: a click on an outfit's name wears it and selects it, its border level with the character window; colour settings no longer turn black by themselves; auction house page arrows; stats panel scroll bar; lighter keybind highlight; smaller map, world outline hidden; radio copy window.
- **63**: Outfitter switches items one at a time (items stayed greyed), its window level and simpler; lists scroll to their ends, cyan settings bars, Share error; keybind highlight; trinket spacing; clock, shop, help windows; map size limits and outline setting.
- **62**: your build 61 reports: Outfitter as on 1.12 (window, menus, key bindings, bank, Optimize for, options, minimap button), Proc Alerts / Auto Marker back in the settings, friends list error and buttons, keybind highlight, gold click closes bags, auction house spacing and page arrows, scroll bars to both ends, stats panel scroll bar, world map row and coordinates, trinket queue window and bar background, radio drop down.
- **61**: your build 60 report: outfits laid out as Outfitter on 1.12, keybind mode highlight, stats / outfits inside the character window, wider scroll bars without Blizzard's art, trinket bar look, smaller world map, model zoom, auction search row, Friends / Who / clock fixes.
- **60**: the Outfits button moved clear of the close button; the offline layout check sees pfUI's own buttons again.
- **59**: a second window (spellbook, talents, ...) opens right of the stats / outfits panel, not under it.
- **58**: inspect steps recorded (/pfcompat inspect after a window that did not open); /pfcompat log keeps the game's
  own errors too.
- **57**: Turtle WoW content on RavenCraft / CapyCraft: AutoMarker's Turtle packs and encounter rules, Turtle WoW's
  enchants and formulas in the character panel, its rested XP cap; General > Interface > Turtle WoW Content.
- **56**: Outfitter built in, in place of the equipment manager (Outfits on the character window): outfits, accessory
  outfits and special outfits worn by themselves (riding, city, forms, boss / trash targets).
- **55**: AutoMarker built in (Combat > Auto Marker, /am): packs you make are marked again with one key.
- **54**: TrinketMenu built in (Actionbar > Trinkets): trinket bar, swap menu, auto queue with profiles.
- **53**: ProcDoc built in (Combat > Proc Alerts): pulsing proc pictures with timers and a sound.
- **52**: Better Character Panel and Better Character Stats built in (Character > Enchants & Stats): enchants beside
  the slots, missing enchant marks, a stats panel beside the character window.
- **51**: world map error and outline, settings search error, keybind mode finds the hovered button, smooth
  scrolling in skinned windows, gold and wider scroll thumbs, macro window, auction house rarity box, spellbook tab
  highlight, mail centred, FPS click opens the AddOns window, server windows skinned, one GM-Mode switch, Friends
  status menu hidden without Battle.net, new option Chat > Text > Channel Names (short or full).
- **50**: map highlight in place, option windows and key bindings without silver borders, keybind mode binds,
  no red tint on usable bank items, bank search; fonts with Chinese characters as defaults; gold highlight borders.
- **49**: errors on the Bars page, in search, chat bubbles, model drag and unlock mode fixed; trade, mail,
  merchant, auction house and option windows without Blizzard art; dark pages on by default; keybind mode and bag
  search work again.
- **48**: font menus write each font in its own style on 1.14 too (did not depend on an undocumented result).
- **47**: pfUI-addonskinner, pfUI-chatscrollbutton, pfUI-CustomMedia, pfUI-DQB and pfUI-eliteoverlay built in;
  ten Chinese-capable fonts; long menus open at their selection with previews.
- **46**: Looking For Group window without Blizzard art (Comment box, activity pictures, list headers);
  edit boxes in panels pfUI styles get pfUI boxes.
- **45**: upstream pfUI's latest 2 commits merged (compare tooltips beside a cursor tooltip pick the side
  with room; the rez icon shows on raid frames).
- **44**: breath bar counts down while diving; Away / Busy in the Friends list set the flag again.
- **43**: upstream pfUI's latest 22 commits merged (new config window with live previews, party and raid cast
  bars, and more); combat log data reaches combo points, the totem kill message, the Innervate call and heal
  prediction on 1.14.
- **42**: the layout check covers every tab page, pfUI's own windows, all profiles and every option; quest log
  +/- boxes fit their rows with thick borders.
- **41**: Looking For Group skinned; mailbox, merchant, trade and battleground score windows fitted to 1.14's
  window shapes; a new offline layout check finds text and buttons outside windows or overlapping.
- **40**: map layout, friends status and tabs, AddOn list, colour picker, config list scrolling and search, Share
  without the "blocked" message, skill bars, Who list menu; tests with every option on found and fixed the
  screenshot module, tooltip IDs, item counts and the five second rule bar.
- **39**: map error, double AddOns entry and Nostalgia profile errors fixed; tab text, friends status (AFK / DND
  without Battle.net), macro window, PvP rank, clock drop downs and pfUI's addon list; no more Blizzard handlers or
  functions replaced (two documented exceptions: font constants, chat lines).
- **38**: mailbox skin fixed for 1.14 (12 / 16 attachment slots, close buttons), class colour circles on the
  maps, Slam restarts the swing timer, macro icon picker buttons, more hidden errors removed.
- **37**: right click on unit frames opens the game's menu the secure way, mark tracking works, Talents window
  skin fixed, Communities list rows and drop downs styled.
- **36**: pfUI look for the game's Interface / Video / Sound options, Key Bindings, the AddOn list and Looking
  For Group; option panels of other addons styled too.
- **35**: radar click to target (out of combat), swing timer range colour and parry haste, macro icon picker
  skin, skins report their errors instead of hiding them.
- **34**: bag sorting, chat class colours for everyone, swing timer from the combat log, every chat window's typing
  bar styled, unit menu entries (master loot, tank toggle, GM) without touching Blizzard's menus, profile share
  without the DLL, skins for the battlefield map, Time Manager, Communities and the auction dress up preview.
  Hunter range paging and map reveal turned off on 1.14 (not possible there).
- **33**: rebased on current upstream pfUI; the main cause of "Interface action failed because of an AddOn" removed
  (pfUI no longer patches or replaces Blizzard frames and functions); new config window working on 1.14; totem bar
  rebuilt with secure buttons; action bar range / mana colours; 22-row quest log; native combat log and nameplate clicks.
- **32 and earlier**: the first port builds (see PORTING_NOTES.md).

## Repository layout
| Path | What |
|---|---|
| `pfUI/` | the addon (copy this folder) |
| `pfUI/compat/` | the 1.14 compatibility layer, loaded before pfUI |
| `PORTING_NOTES.md` | every change, the module/skin checklist, the in-game checklist |
| `test/` | offline tests: unit tests and a mock 1.14.2 client |
| `tools/` | the 1.14.2 API checker and the helpers that generate the mock client |
| `pfUI/addonskins/` | the skins for other addons (from pfUI-addonskinner) |
| `releases/` | the newest packaged build |

## Offline checks
`test/run_all.sh` (needs `lua5.1`, `python3`, `git`) checks the syntax of every file, runs the unit tests, checks
every API, event and template pfUI uses against the real 1.14.2 lists, and plays a session in a mock 1.14.2 client
built from Blizzard's 1.14.2 UI source: login, every config page, every window, a fight under combat lockdown. The session also runs with each built-in profile and with every on/off option switched on, and checks the layout
of every skinned window (text or buttons outside the window or overlapping) against Blizzard's own. It
reports Lua errors, protected frames changed in combat and taint. It cannot show looks or real combat: those are
checked in the game.

## Credits
pfUI by Shagu, modified by me0wg4ming and brues. This port keeps pfUI's license (see `pfUI/LICENSE`).

Built in from pfUI's extra addons:
- [pfUI-CustomMedia](https://github.com/mr-rosh/pfUI-CustomMedia) by Mr_Rosh (MIT): fonts, bar textures, gryphons,
  backgrounds and the menu ideas.
- [pfUI-chatscrollbutton](https://github.com/vakos1/pfUI-chatscrollbutton) by Vakos (MIT).
- [pfUI-eliteoverlay](https://github.com/shagu/pfUI-eliteoverlay) by Shagu; dragon artwork by
  [GaMu-ChAn](https://www.deviantart.com/gamu-chan/art/WOW-Elite-frame-143568653).
- [pfUI-DQB](https://github.com/jKalfis/pfUI-DQB) by jKalfis (public domain).
- [pfUI-addonskinner](https://github.com/vakos1/pfUI-addonskinner) by dein0s, RoadBlock and jrc13245, in Roby_Brok's
  OctoWoW fork.

- [Better Character Panel](https://github.com/rotaruandrei93/BetterCharacterPanel) by Walter Bennet and
  rotaruandrei93 (public domain): its enchant database and translations.
- [TrinketMenu](https://github.com/jrc13245/TrinketMenu) by Gello and Torio (fixed by Ogrisch, jrc13245's version):
  its trinket bar, menu, auto queue rules and gear picture.
- [Outfitter](https://github.com/pepopo978/Outfitter) by Baylord (John Stephen), pepopo978's version: its outfits,
  special occasions and Pepo's target outfits.
- [AutoMarker](https://github.com/MarcelineVQ/AutoMarker) by MarcelineVQ (Weird Vibes): its commands, pack marking and
  encounter rules.
- [ProcDoc](https://github.com/thezephyrsong/ProcDoc) by Clempton, Clumpton, Fruiter, Poot, Zeph and rexarlet: its
  proc lists, pictures and sound.
- [Better Character Stats](https://github.com/USS-Enterprise-Guild/BetterCharacterStats) by moh, Bennylava, Lexie,
  Spit, Pepopo and MarcelineVQ (USS Enterprise edition): its stats and formulas.

pfUI-eliteoverlay, pfUI-addonskinner, Better Character Stats, ProcDoc, TrinketMenu, AutoMarker and
Outfitter come without a license file; they are included with credit to their
authors. The fonts keep their own licenses (most of CustomMedia's are open fonts; Microsoft YaHei, ZhunYuan, FZ
BeiWei KaiShu, Verdana and ITC Quorum are commercial fonts) and are included as provided.
