<div align="center">

# pfUI — Classic Era

**The complete pfUI interface for the WoW Classic Era client (1.14)**
Made for Turtle WoW based servers on that client — RavenCraft *Mysteries of Azeroth* and CapyCraft / Capybara Paradise — and works on any 1.14 Classic Era server.

[![Version](https://img.shields.io/badge/version-1.0.42-33ffcc)](https://github.com/rotaruandrei93/pfUI-Classic-Era/releases/latest)
![Client](https://img.shields.io/badge/client-1.14%20Classic%20Era-blue)
![No DLLs](https://img.shields.io/badge/DLLs-none%20needed-green)

</div>

---

## 📦 Install

### With an addon manager (WowUp, CurseBreaker, …)

Use **Install from URL** and paste:

```
https://github.com/rotaruandrei93/pfUI-Classic-Era
```

The manager takes the newest release and keeps it updated.

### By hand

1. Download **`pfUI-x.y.z.zip`** from the [latest release](https://github.com/rotaruandrei93/pfUI-Classic-Era/releases/latest).
2. Delete the old `Interface/AddOns/pfUI` folder, if there is one.
3. Unzip into `Interface/AddOns` — you get `Interface/AddOns/pfUI`.

> 💡 Your settings are kept between versions. If the game says the addon is out of date, tick **Load out of date AddOns** on the character screen.

---

## ✨ What you get

| | |
|---|---|
| 🧩 **The whole pfUI** | Unit frames, action bars, bags, chat, nameplates, minimap, tooltips, castbars, buffs and a skin for every Blizzard window |
| 🛒 **aux** | The auction house replacement: search, post, bids, price history |
| 🗺️ **pfQuest** | Quest markers on the map and minimap, tracker, database browser — with the Turtle WoW / Raven quests |
| 🎽 **Outfitter** | Outfits that swap by themselves (riding, city, forms, …) |
| 💍 **TrinketMenu** | Trinket bar, swap menu and auto queue |
| 📊 **Character stats** | A full stats panel and enchant checks beside the character window |
| 📈 **DPSMate** | Damage, healing, deaths, dispels, interrupts and more, per fight and in total |
| 🧼 **Rinse** | *Off in 1.0.6 (it froze the loading screen); back in a later version.* Your group's debuffs you can remove — click a line or press Rinse's key to cure |
| 💀 **Cursive** | Cursive itself, with Turtle WoW's mechanics (Dark Harvest, ticks, combo points): enemies with your DoTs and their timers — click to target, hover to cast with mouseover macros |
| ⚔️ **Threat meter** | Group threat with the pull-aggro line and a warning sound |
| 🎯 **Combat helpers** | Proc alerts, auto marker, mark tracking, swing timer with Flurry charges |
| 🤖 **Automation** | Skip gossip, quest with Alt, accept invites and summons, auto loot rolls, chat filters (from _LazyPig) |
| ✉️ **Mailbox** | Take-all right click, returned / auction marks, a mail log (from TurtleMail) |
| 🗂️ **Action sets** | Save and swap your action bars (`/sas`) |
| 🎨 **Media** | Extra fonts, bar textures, gryphons and skins for many addons |

Open the settings with **`/pfui`** or from the **Escape menu**.

---

## 🗒️ Versions

See the [changelog](CHANGELOG.md). Versions count up from **1.0.0** (1.0.1, 1.0.2, …).

---

## 🐞 Something wrong?

[Open an issue](https://github.com/rotaruandrei93/pfUI-Classic-Era/issues) with:

- a **screenshot** of the problem,
- the **error text** (or the output of `/pfcompat log`),
- the **pfUI profile** you use (Modern, Nostalgia, …).

<details>
<summary><b>Useful commands</b></summary>

| Command | Does |
|---|---|
| `/pfui` | Settings |
| `/unlock` or Ctrl+Shift+U | Move frames (Ctrl+Z / Ctrl+Y undo / redo) |
| `/aux` | Auction house settings |
| `/db` | pfQuest database browser |
| `/sas` | Action sets |
| `/trinket` | TrinketMenu options |
| `/dps` | DPSMate menu |
| `/cursive` | Cursive settings |
| `/pfthreat test` · `/pfthreat info` | Threat meter test / diagnostics |
| `/pfmail log` | Mail log |
| `/pfcompat` | What the compatibility layer filled in |

</details>

---

## 🙏 Credits

<details>
<summary><b>pfUI and the addons built into this port</b></summary>

**pfUI** by Shagu, continued by me0wg4ming and brues ([brues-code/pfUI](https://github.com/brues-code/pfUI)). This port keeps pfUI's license (`pfUI/LICENSE`).

| Built in | Authors |
|---|---|
| [aux](https://github.com/rotaruandrei93/aux-addon-ClassicAPI-HearthDB) | shirsig; ClassicAPI fork by rotaruandrei93 (MIT) |
| [pfQuest](https://github.com/rivi-s/pfQuest) + [pfQuest-turtle](https://github.com/rivi-s/pfQuest-turtle) | Shagu, txtsd, Rivi and contributors |
| [Outfitter](https://github.com/pepopo978/Outfitter) | Baylord (John Stephen), pepopo978's version |
| [TrinketMenu](https://github.com/jrc13245/TrinketMenu) | Gello and Torio, fixed by Ogrisch |
| [Better Character Panel](https://github.com/rotaruandrei93/BetterCharacterPanel) | Walter Bennet, rotaruandrei93 (public domain) |
| [Better Character Stats](https://github.com/USS-Enterprise-Guild/BetterCharacterStats) | moh, Bennylava, Lexie, Spit, Pepopo, MarcelineVQ |
| [ProcDoc](https://github.com/thezephyrsong/ProcDoc) | Clempton, Clumpton, Fruiter, Poot, Zeph, rexarlet |
| [AutoMarker](https://github.com/MarcelineVQ/AutoMarker) | MarcelineVQ (Weird Vibes) |
| [TWThreat](https://github.com/MarcelineVQ/TWThreat) | MarcelineVQ, Xerron |
| [SP_SwingTimer](https://github.com/MarcelineVQ/SP_SwingTimer) | EinBaum |
| [_LazyPig](https://github.com/jrc13245/_LazyPig) | Ogrisch, jrc13245 |
| [TurtleMail](https://github.com/sica42/TurtleMail) | sica42 |
| [Rinse](https://github.com/Otari98/Rinse) | Otari, Spit |
| [Cursive](https://github.com/KameleonUK/Cursive) | Pepopo, Heallios; KameleonUK's version |
| [DPSMate](https://github.com/jrc13245/DPSMate) | Shino &lt;Synced&gt; (Kronos), Torio; jrc13245's version (GPL-3.0) |
| [SimpleActionSets](https://github.com/pepopo978/SimpleActionSets) | Brodrick, Weird Vibes |
| [pfUI-CustomMedia](https://github.com/mr-rosh/pfUI-CustomMedia) | Mr_Rosh (MIT) |
| [pfUI-chatscrollbutton](https://github.com/vakos1/pfUI-chatscrollbutton) | Vakos (MIT) |
| [pfUI-eliteoverlay](https://github.com/shagu/pfUI-eliteoverlay) | Shagu; dragon art by [GaMu-ChAn](https://www.deviantart.com/gamu-chan/art/WOW-Elite-frame-143568653) |
| [pfUI-DQB](https://github.com/jKalfis/pfUI-DQB) | jKalfis (public domain) |
| [pfUI-addonskinner](https://github.com/vakos1/pfUI-addonskinner) | dein0s, RoadBlock, jrc13245; Roby_Brok's OctoWoW fork |

Addons without a license file are included with credit to their authors. The fonts keep their own licenses (most are open fonts; Microsoft YaHei, ZhunYuan, FZ BeiWei KaiShu, Verdana and ITC Quorum are commercial fonts) and are included as provided.

</details>

The Classic Era port: [rotaruandrei93](https://github.com/rotaruandrei93). Development, tests and porting notes live on the [`dev` branch](https://github.com/rotaruandrei93/pfUI-Classic-Era/tree/dev).
