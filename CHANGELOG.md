# Changelog

## 1.0.42

### Changed
- **pfQuest arrow** reads the player's map position 20 times a second (the facing still every frame): it was the largest part of pfUI's cost while the world map was open.
- **/pfcpu** names a frame without a name by its parent, kind and size.

### Fixed
- **Shop cards**: the top row's top border was cut off; the border is drawn above the card.

## 1.0.41

### Added
- **/pfcpu**: lists the frames whose scripts used the most time, to find what slows the game. `/pfcpu on` then `/reload` turns the game's script timing on; `/pfcpu reset` starts measuring; `/pfcpu` prints; `/pfcpu off` then `/reload` turns it off again.

### Changed
- **World map coordinates** update 20 times a second and are only redrawn when they change (they were rebuilt every frame while the map was open).

## 1.0.40

### Fixed
- **Shop**: no gold card flash when switching pages (the cards' pictures are checked every frame); Fashion's sub-buttons in pfUI's look (pictures the shop gives them after they're made are hidden too).

## 1.0.39

### Fixed
- **Shop cards**: the gold / silver backgrounds are hidden again; they're told apart from the Skins page's previews by use (the same picture on several cards is the card's art), not by size.
- **Shop categories**: the chosen category is the one the shop marks with its gold frame (Fashion no longer lights every button); Fashion's sub-buttons in pfUI's look (they sit in ShopFrameCategoriesScrollFrameChild).
- **Item preview window (Ctrl-click)**: Undress and the slot buttons act on the model shown (DressUpModelFrame on 1.14).

## 1.0.38

### Added
- **Icon pickers (macros, equipment sets)**: every spell's icon is offered, the server's own spells included (Crusader Strike), and the player's spellbook icons; they fill in about a second after the picker opens.

### Fixed
- **Icon picker search found nothing**: 1.14 lists most icons as file numbers; icons are now found by the names of the spells that use them.
- **Shop search box**: the blinking cursor and the magnifier are back (only the box's frame art is hidden now).

## 1.0.37

### Fixed
- **Shop cards**: the gold / silver half backgrounds are gone and the Skins page's previews show as the shop draws them. The card's background holds either the card's art (card-sized: hidden) or a preview drawn larger than the card (left as it is); nothing is cropped any more.
- **Shop category buttons**: with Fashion open, only the chosen category is lit (main buttons and sub-buttons are compared separately); the sub-buttons in pfUI's look.
- **Shop window**: 16 px room on the right.

## 1.0.36

### Fixed
- **Shop Skins page empty**: the shop swaps the previews in without a call pfUI sees, so a preview that replaced the card's art stayed hidden as card art; each card's pictures are told apart again while the shop is open.
- **Shop category buttons**: only the chosen category is lit (the hidden sub-buttons made every button look chosen); Fashion's sub-buttons (Head, Back, ...) in pfUI's look.
- **Shop item preview** inside the shop window's box (no box of its own).
- **Shop window**: 8 px room on the right for the cards, search box and page arrows.

## 1.0.35

### Fixed
- **Shop search box**: typed text showed nothing (pfUI hid it with the hint); only the "Search" hint hides now. The box keeps its place and size while the shop is open.
- **Shop category buttons**: only the chosen category is lit (all were), hover lights the border with a light fill; Fashion's sub-buttons (Head, Back, ...) in pfUI's look.
- **Shop tooltip and item preview window** in pfUI's look.
- **Shop Skins page**: the previews in the cards' background stay visible.

## 1.0.34

### Fixed
- **Shop error "Cannot anchor to a region dependent on it"** (ShopFrameSearchBox): the shop places its "Auto Preview" check box from the search box; the search box is placed from pfUI's window box now, the check box follows it.
- **Shop search box**: the "Search" hint is hidden while there's text; the field sits above its box (no blinking cursor).
- **Shop category buttons**: the red end pieces of the shop's art are hidden too.

## 1.0.33

### Fixed
- **Shop (RavenCraft)**: the Skins page's pictures show again (only the card's own art is hidden, told apart by its file, also when a card is pressed); the search box is one line high on the "Auto Preview" row; the page arrows are in pfUI's look and in line with the cards; the category buttons are pfUI boxes with their icons, the chosen one lit.
- **Friends / guild window**: the buttons and the first tab start on the window's edge.
- **Trade skill bar**: the skill's name and rank in the bar's middle.

## 1.0.32

### Fixed
- **Guild window**: the three buttons under the list in one even row, 4 px in from the window's edges on both sides (the friends page's buttons too); "Show Offline Members" check box in pfUI's look; the member details, Guild Information and Guild Control windows in pfUI's look (box, close button, buttons, note boxes).

## 1.0.31

### Fixed
- **Trade skill list empty (First Aid) and "Create All" error**: RavenCraft's data gives the profession a first entry with no name, where the game's list stops (with or without pfUI). pfUI fills in the rest of the list after the game (the nameless entry shows as the profession's name), and turns Create All off while the game has no count for it; the count box and Create still work.
- **Trade skill group drop down** hidden when the game's only group has no name; "All" no longer under the first drop down; the skill bar's box around the bar, not under it.
- **Shop (RavenCraft) cards** left out of the window's general control skin, which could wipe their item icons.
- **Inbox tooltip errors (GetInboxItem / GetInboxItemLink)**: aux, sell value and compare use the letter's first attachment when the game gives no slot.
- **Quest log "?" button error (urlcopy)**: the quest's database link opens in pfUI's copy dialog.

## 1.0.30

### Fixed
- **Trade skill list empty / "Create All" error (SetNumber)**: pfUI's +/- box was kept on the game's list rows under a name the game uses itself; the list update stopped halfway. The boxes are kept by pfUI now, the rows are left alone.
- **Trade skill window layout**: the list a gap in from the window's edge; "All", the two drop downs and the skill bar on one row.
- **Shop (RavenCraft)**: only the card's own art (as tall as the card) is hidden; the round item icons and their rings stay.

## 1.0.29

### Fixed
- **Small stutter when completing a quest**: pfQuest's search for new quest givers (after a turn-in or a level up) ran over the whole quest database in one go; it runs a part each frame now.
- **Shop (RavenCraft)**: the round item icons are back, and the gold hover box no longer covers the card (its border lights up instead). pfUI's box is a frame of its own behind each card; nothing is mixed into the shop's frames.
- **Trade skill preview** had the game's grey tooltip border.
- **Player names in chat**: both brackets in the line's colour (only the closing one took the class colour).

## 1.0.28

### Fixed
- **Error at logout / reload (chat.lua:1120)**: saving the chat history stopped at a line added without a colour; such lines are saved as white.

## 1.0.27

### Fixed
- **Quest window stayed open after taking the reward** (Complete Quest and Cancel did nothing, only the X closed it): the server doesn't close it; pfUI closes it when the game reports "<quest> completed." for the quest just turned in (after the fight, if in one).
- **First tab under a window wasn't aligned with the window** (talents, character, mail, merchant, auction house, battleground score, LFT): its edge is measured and lined up with the window's.

## 1.0.26

### Fixed
- **pfQuest's arrow pulsed**: it was drawn as two arrow pictures blended over each other, brighter where they overlapped. It is one picture again, turning in small steps, and it holds its picture while the direction wobbles between two.

## 1.0.25

### Fixed
- **Item tooltips jumped in size**: the game rebuilds an open item tooltip every second, which dropped pfUI's Bags / Bank / Equipped lines until the next rebuild; they are added on every rebuild now.
- **Quest progress text stuck on an old count** ("Chunk of Boar Meat: 1/4" after 4/4): with error messages set to one line, the message area keeps its size and each new message clears the older ones.

## 1.0.24

### Fixed
- **"|H[Item][Item] has been added to your appearance collection"**: the server wraps the item's link in a second, broken one; pfUI keeps the real link, so the line reads "[Item] has been added..." and the item can be clicked.
- **pfQuest's arrow flickered green / grey**: its two blended pictures had different colours near a target; they share one now. The arrow also fades out over the last steps to its target, where its direction swings with every step.

## 1.0.23

### Changed
- **Shift-clicking a name in chat** inserts it as [Name] in the colour it had in the line, as on 1.12 (Chat » Generate Playerlinks).
- **Party and raid members on the world map** are smaller (their icons filled their square and looked huge).

## 1.0.22

### Fixed
- **Error at login in 1.0.21** ("gossipquest.lua: attempt to call global 'pfScript'"): the new quest-window fix could not start; it works now.
- **pfQuest error "attempt to compare number with string"** (repeating): a quest whose group tag in the quest log is text, not a number.

## 1.0.21

### Fixed
- **Bag sort locked items until a relog**: every move was sent at once and the server dropped some, leaving items greyed out and unusable. The sort now moves one item at a time, each once the previous one is confirmed.
- **Quest window stayed open after turning in** (Complete Quest / Cancel did nothing, only X closed it): the server sends the reward page once more right after a turn-in; pfUI closes it again.
- **pfQuest's arrow flickered and changed colours**: it measured the player on whichever map pfQuest last looked at; it uses the map the player stands on now.
- **Disabled buttons looked clickable** (Continue without the quest items): their text is grey while the game has them off.
- **Quest and gossip line dots** sat below the text: centred on its first line.
- **pfQuest's item drop tooltip** in pfUI's look.

## 1.0.20

### Fixed
- **Quest window text unreadable after Cancel**: going back to the quest giver's greeting left its text in the parchment's dark ink on pfUI's dark page. Every quest page is recoloured when it shows now.

## 1.0.19

### Fixed
- **pfQuest's route line missing on the world map** (it showed on the minimap): it was drawn under the map's explored areas; it is drawn above the map's own art now, under the quest marks.
- **"|H[Item][Item] has been added to your appearance collection"**: the server sends a broken item link in that message; pfUI's chat shows the item's real link instead.

## 1.0.18

### Changed
- **Chat bubbles** fit their text: the box is sized around pfUI's text (the font size stays), with new "Chat Bubble Padding" and "Chat Bubble Max Width" settings (Chat » Chat Bubbles); longer messages wrap.
- **pfQuest's item drop panel** in pfUI's look (window, shadow, close button, font).

### Fixed
- **pfQuest map hints on a zone map** said "Ctrl-Alt-Click To Show Item Drops", but holding Ctrl hides those marks: they say Alt-Click now. Continent marks keep their Ctrl hints.

## 1.0.17

### Changed
- **Chat bubbles**: the border is black like pfUI's other frames by default, with new options for the border and background colours (Chat » Chat Bubbles). "Chat Bubble Borders In Chat Color" keeps the old coloured border.

### Fixed
- **Quest marks on the world map** still hidden under explored areas: pfQuest now places them above the highest layer the map uses.
- **Quest object tooltips** (like Milly's Harvest) missing the quest count on the first hover.
- **Cast bar showed "Opening - No Text"**: it shows the text the game displays for the cast.

## 1.0.16

### Fixed
- **Quest marks hidden on the world map** where a zone is explored: 1.14's map draws its explored areas above the layer pfQuest used. The marks now sit above the map's own art.
- **Heal estimate gone before the heal landed** when the cast was pushed back: it now follows the cast's new end.
- **Target of target (and pet target, party and raid targets, target of target of target) not updating**: 1.14 sends no updates for "someone's target", so these frames now follow their unit themselves.
- **Quest icon beside a nameplate** (sword, bag): centred on the bar with a small gap before the level, at the default icon position settings.

## 1.0.15

### Fixed
- **Loot window in combat**: it flashed and closed without opening (the game refuses to open an addon's window through its window manager in combat). It opens and closes directly now.
- **Tooltip jumping** between pfUI's spot and the game's own spot near the bags when the mouse went from one mob to the next: it stays where Tooltip » Position puts it.
- **Threat meter left the dock** after unlock mode was closed: unlock mode no longer moves it while it is docked.
- **No quest marks on the world map**: pfQuest's zone list could stay empty for the session, so every zone was read as its continent and the zone's marks were hidden.
- **Quest icon beside a nameplate** hung below the bar: it sits beside the level, centred on the bar.

## 1.0.14

### Fixed
- **pfQuest's quest lines missing on a mob's tooltip** when the mouse went from one mob to another: the tooltip stays open on 1.14 and only its mob changes. The lines are now added each time the game puts a mob in the tooltip.

## 1.0.13

### Fixed
- **Everything was looted at once, Shift or not**: the option "Disable Loot Confirmation Dialog (Without Group)" also took every item when loot opened. It now only skips the bind question; Shift and the game's Auto Loot setting decide again.

## 1.0.12

### Fixed
- **Loot window error** ("attempt to compare number with nil", every refresh): 1.14 gives a loot slot's quality one place later than 1.12 (a currency ID comes before it); pfUI read the wrong place. The loot window and the roll announcement read the right one now.

## 1.0.11

### Fixed
- **Quest names missing in the NPC talk window** (gossip and quest greeting): the game writes them in black ink, which pfUI's dark pages hid. They are white now.
- **Loot window error** ("Unknown frame type 'LootButton'"): the 1.14.2 client has no such frame type; the loot slots are plain buttons there and loot the same.

## 1.0.10

### Fixed
- **aux searches stuck on "Scanning auctions..."**: the server ignores a search sent right after its last answer (the game still says a search may be sent). aux now sends a search or the next page 2 seconds after the last answer.
- aux: an error when scrolling its auction lists.

## 1.0.9

### Changed
- **Mouseover highlight on unit frames**: new **Brighten** style, the default: the bars light up softly, fading in and out, with no outline. The old border default switches to it once; Tint, Border and Glow stay in Unit Frames » Mouseover Highlight.
- **Cursive is off by default.** While it is on, pfUI's mark tracking is hidden (both list the marked mobs).

### Fixed
- aux: an error when an item arrived after the auction house was opened (1.0.8). Its item list now stops after 20 requests to the server, so it can never hold up auction searches.
- Cursive: the "SetMinMaxValues" error for a mob the game no longer knows; a mob off the screen counts as out of combat 6 seconds after its last combat action, so its bar goes; the sliders in its menu (and DPSMate's) are in pfUI's look.
- **With pfUI switched off**, the minimap was square and spilled out of its round border, and the chat stayed dark: at logout and reload pfUI now gives back the game's round minimap and normal chat background (and restores its own at the next login with pfUI).

## 1.0.8

### Faster
- **Opening the bags**: no longer reads an item tooltip for every slot each time (whether you can use the item is remembered per item), and the slots are only moved when the layout really changed.
- **Fights**: pfUI's own work per combat event and per frame is roughly halved; the code that hands events to pfUI's modules makes no garbage any more (less stutter from Lua clean-ups).
- **Standing around**: about a fifth of the work it was. aux builds its item list the first time you open the auction house (not right after login), using at most 1 ms a frame; the chat scroll-down buttons, minimap coordinates, info panel texts, Outfitter label and pfQuest nameplate icons only update when something changed; Cursive's unit lookup is rebuilt at most ten times a second.

## 1.0.7

### Fixed
- **Auction house searches stuck on "searching"** (aux and Blizzard's window, new searches and page 2): at every login aux looked up every item number from 1 to 99,999, and on 1.14 each item the game had not seen yet is a request to the server. The server was busy with tens of thousands of them and auction searches got no answer. aux now builds its item list from the items the game already has, and adds others as they arrive.
- Threat meter: the server's threat numbers with decimals are read (as CawDPSMeter reads them); they left the meter empty. An empty reading from the game no longer hides the server's answer. `/pfthreat info` shows the last answer received.
- Cursive: its minimap button's right-click menu works; its tooltip says Cursive (it said pfUI); the "Cursive" title shows only with its bars, or while pfUI's settings or unlock mode are open to move it.
- Cursive's and DPSMate's menus close with Escape the game's own way, without replacing a game function.

## 1.0.6

### Fixed
- **The game froze on the loading screen** (1.0.5): the new built-in Rinse caused it. Rinse is switched off in this version until that is fixed; Cursive and everything else are unchanged.

### Added (from pfUI's own updates, 36 changes since the last merge)
- **Mouseover highlight** on unit frames: a tint, border or glow, with its colour, per frame (Unit Frames » each frame).
- **Rainbow health bar colour** (Unit Frames » Health Bar Color): the bar's colour cycles through the rainbow.
- **Boss frames** for an encounter's bosses (boss1–boss5), movable in unlock mode; hold Alt there to move one frame off its stack.
- **Totem bar**: Shift-drag a totem onto another to swap their places (out of combat).
- Tooltips: NPC names keep their reaction colour; the loot history window opens by itself and shows who has not rolled.

### Changed
- Faster: bags lay themselves out once when they open; 3D portraits load one per frame and stay loaded when hidden; empty raid slots no longer listen to every unit; buff and debuff colours are made once.
- The "new item" glow goes away when you hover the item or close the bags.

## 1.0.5

### Changed
- **Cursive is now Cursive's own code** (KameleonUK's version), not a look-alike: everything it does on 1.12 with Turtle WoW's mechanics — Dark Harvest speeding up your DoTs, tick counting, combo-point durations of Rip / Rupture / Kidney Shot, resist and expiring sounds, raid-mark and max-HP ordering, mob filters and the ignore list, shared Faerie Fire, multicurse's priorities. Its settings are pages of pfUI's settings (Combat » Cursive), its minimap menu has pfUI's look. On this client:
  - clicking a bar targets the mob (right-click also attacks); hovering it makes the mob your mouseover, so `/cast [@mouseover,harm] ...` macros cast at the bar under the cursor;
  - `/cursive multicurse` and `target` light up the mob they pick (the game lets no addon cast or target by itself);
  - a mob keeps its bar and timers for a minute when its nameplate goes off the screen.
- **Rinse is now Rinse's own code** (Otari's 2.11.3): its window, options, priority and skip lists in pfUI's look, its blacklist, filters, sounds and messages. Click a line to cure that member; **Rinse's key** (Key Bindings » Rinse) or `/click RinseCleanseButton` in a macro cures the first one in reach — in combat too.

### Fixed
- Character window lowering the frame rate: it redrew all its slots whenever any item's data arrived, over and over for an item the game cannot load.
- Smaller work every frame: the chat scroll buttons, the mark tracker and Cursive no longer redo what has not changed.
- Frame rate dropping (90 → 30) while an equipped item's tooltip is shown: aux worked out its prices again every frame; now once per item.
- aux: a search the server does not answer (nothing found on some servers) no longer stays on "Scanning auctions..." — after asking twice it ends as no auctions.

## 1.0.4

### Added
- **Rinse** built in (Combat → Rinse, `/rinse`): your group's debuffs you can remove; click a line to cure that member.
- **Cursive** built in (Combat → Cursive, `/cursive`): nearby enemies with your DoTs and curses and their time left; left-click a bar to target the mob, right-click to cast the spell you set.

### Changed
- DPSMate's settings moved under **Combat → DPSMate**.
- About page: the Donate button is gone, GitHub and Website are centred; Resolution shows the screen size.
- Buttons in the settings are as wide as their text (the threat meter's two buttons ran into each other).
- pfQuest's arrow turns smoothly: it eases toward the direction and blends between its pictures.
- Transmog window: the Items / Outfits tabs stay in pfUI's look; the search box is one line above the outfits list and Save, as wide as both.

### Fixed
- The game crashing when the RavenCraft / Turtle shop opens.
- Clock window: the gap between the check boxes and their words.
- Mark tracker: clicking a row targets the marked mob.
- DPSMate's report window and pop-ups have pfUI's look.
- pfQuest: the world map's quest filter showed "Custom" and ticked nothing after a choice.
- pfQuest: green squares by Quest Journal, Welcome Screen and Settings in its menu.
- aux: errors in the post tab and in tooltips (`aux_quantity`, `availability`, history), and the bright green rows and check box.
- Pet happiness icon showed green before the pet's mood was known.

## 1.0.3

### Added
- **DPSMate settings in pfUI's settings**: a DPSMate section with General, Windows, Bars, Title bar, Content, Data resets, Columns, Tooltips, Modes and Broadcasting pages. `/dps config`, the menu's *Configure* and the title bar's settings button open them; DPSMate's own options window is gone.

### Changed
- DPSMate's menus, detail windows, report window and pop-ups have pfUI's look.
- Docked meters (threat meter and DPSMate) sit on the chat panel's background, with a gap between them, above the panel's bottom bar.
- pfQuest's arrow turns smoothly (every frame).

### Fixed
- pfQuest: bright green rows and squares in its tracker, menus and browser.
- pfQuest: the welcome screen on every reload; its settings and quest history are now kept.
- pfQuest: errors when hovering or clicking the world map's level button.

## 1.0.2

### Fixed
- pfQuest error after every bag update (`GetItemInfo` usage): it read equipped items with the 1.12 item link layout. The loot roll window, the profession window and the SuperInspect skin read links the same way and are fixed too.
- DPSMate's load warnings: a template defined in 14 files, the text limit of its edit boxes, a key bindings file that is no longer there.

## 1.0.1

### Added
- **DPSMate** built in: damage, healing, damage taken, deaths, dispels, interrupts, auras and more, read from the 1.14 combat log. `/dps` opens its menu.
- **Combat → DPSMate** settings page: dock DPSMate into the right chat panel (the panel's button switches between chat and meters), give it the pfUI look, open its own settings.

### Fixed
- Feign Death and Vanish now keep DPSMate's fight going instead of starting a new one.

## 1.0.0

The first numbered release of the Classic Era port (it was "build 74" before).

### Added
- **aux** auction house built in — opens instead of Blizzard's window; the *Blizzard UI* button switches back and forth.
- **pfQuest** built in, with the Turtle WoW / Raven database (English).
- **Automation** (from _LazyPig), **Mailbox** helpers (from TurtleMail), **Action sets** (from SimpleActionSets), **Threat meter** (from TWThreat).
- Threat meter can be docked in the right chat panel; `/pfthreat test` and `/pfthreat info`.
- TrinketMenu: Shift+click links, Alt+click switches the auto queue, minimap button (left: show / hide, right: options).
- Swing timer shows Flurry charges.

### Changed
- Mark tracking keeps a marked mob listed when no one targets it, until it dies or loses its mark.
- Versions are now numbered 1.0.0, 1.0.1, …; the update notice only reports versions of this port.

### Fixed
- aux errors on opening (search filter, sounds) and its row highlight.
- Settings opened from the Escape menu showing behind it.
- Mailbox Log button covering the inbox's Next button.
- Shop pictures squeezed into the left of their cards.
