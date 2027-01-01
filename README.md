<p align="center"><img src="docs/logo.png" alt="AWA - Azeroth Weighing & Assay" width="160"></p>

# AWA - Azeroth Weighing & Assay

**Part of [WASD AddOn Suite](https://github.com/3mbr4ce/wasd-addon-suite) by 3mbr4ce**

[![YouTube](https://img.shields.io/badge/youtube-FF0000?logo=youtube)](https://www.youtube.com/@3mbr4ce) [![Ko-fi](https://img.shields.io/badge/ko--fi-FF5E5B?logo=kofi)](https://ko-fi.com/T1Y62C3ZJB) [![Linktree](https://img.shields.io/badge/linktree-43E55E?logo=linktree)](https://linktr.ee/3mbr4ce)

***
**Mining and herbalism tracker for World of Warcraft: Forever.** Start a run, gather, and AWA counts every ore, stone, gem, herb and vein drop you loot. When you are done it tells you what your haul is worth and whether it is better to sell it raw or smelt it first. Type **/awa**.

![AWA: was that farm worth your time?](docs/slides/awa-5.0.0-01-cover.png)

***
## Features

* **Home**: your current run with its time, what you gathered, what it is worth so far and your gold per hour. Paused time and loot are not counted, and a run survives a reload or relog.

![Home: your run at a glance](docs/slides/awa-5.0.0-04-home.png)

* **Everything counts**: all ores, stones, gems, elementals and herbs, including the Forever items like Heavy Thorium Ore, Pitchblende, Marefoil, Demonsage and Death Lotus. You can filter the list by type.
* **Location**: AWA remembers where you gather. Every run keeps its zone, area and map coordinates.
* **SCAN BAGS**: one click saves what the raw materials in your bags are worth. No timer needed.
* **Sessions**: AWA keeps your last 50 runs by itself, and you can save the ones you like. Every run shows timer, items, swaps, date, location, value and gold per hour. Saved runs can be renamed, combined and deleted, and you can sort by date or by gold per hour. Every run can have a note of up to 150 characters.

![Sessions: compare your runs](docs/slides/awa-5.0.0-05-sessions.png)

* **Smelting**: see what to smelt and what to sell raw, for your current run or a saved one, how much coal you need and how much smelting adds. All recipes are listed below with cost, worth and profit.
  * It only uses recipes your Mining skill allows.
  * Black Forge, Molten Foundry, the copper and bronze boosts and the 5% auction cut can be switched on and off.

![Smelting: sell it raw or smelt it](docs/slides/awa-5.0.0-08-smelting.png)

* **Prices**: open the auction house and AWA reads the lowest price of every material by itself, once a minute at most. You can also do it with a click. Without a scan AWA uses the vendor price and marks it with a star.
* **Price chart**: a smooth average curve for every material. Point at a scan to see its details. Below it are the lowest, average and highest price and every scan with a price level bar from red to green.

![Prices: chart, lowest, average and highest price](docs/slides/awa-5.0.0-07-prices.png)

* **Small window**: "-" turns AWA into a small window with the timer, the value, the buttons and what you looted. After Stop you can press Resume or Save right there. If AWA is closed during a run, it opens by itself when you gather (never in combat, can be turned off). "+" makes it big again.

![The small window counts while you play](docs/slides/awa-5.0.0-03-small-window.png)

* **Start reminder**: a small popup if you gather and no run is going. It never shows in combat and can be turned off.
* **Two looks**: Modern and Blizzard. You can switch without a reload.
* **English and German**: AWA starts in the language of your game. Switch in Settings, without a reload.
* **Settings** you can search. Rarely used ones are hidden until you switch on "Show all settings".
* **Sample data**: made-up runs and prices to try things out or take screenshots. Nothing of it is saved, and your own data comes back when you switch it off.
* **Minimap button**, an entry in the addon menu at the minimap, and a page in the game's **Options > AddOns**.

***
## Your first run

**Start.** Three quick choices the first time, then press Start. If you forget to start a run, AWA reminds you.

![Welcome screen and start reminder](docs/slides/awa-5.0.0-02-quick-start.png)

**Gather.** The small window counts while you play. Pause whenever you like.

**Save.** Press Stop, then Save. You find the run under Sessions, named after the place where you gathered.

**Sell.** Open the auction house once, so AWA knows the prices. Smelting then tells you what to smelt and what to sell raw.

**No run going?** SCAN BAGS values what you already carry.

![SCAN BAGS: what is in your bags?](docs/slides/awa-5.0.0-06-bags.png)

The pictures are drawn from AWA's own code with made-up data. In the game you see the game's font and item icons.

***
## Requirements

* WoW Forever, game version 1.60.1 (Interface 16001)
* LayerSwap is optional. You only need it for the swap features (see below). Everything else works without it.

***
## LayerSwap

AWA has an optional connection to the LayerSwap addon by adam5288.

* The SWAP button in AWA only passes your click on to LayerSwap. LayerSwap does the actual swap.
* AWA reads the swap data that LayerSwap already keeps, so it can show how many swaps you have left in your zone, how long to wait, and how many swaps you did in each run.
* By default AWA only reads. It can change LayerSwap options only if you allow it in Settings, and only when you click one.
* Without LayerSwap the button is grey and says "No LS". Everything else in AWA works as normal.
* If you do not want any LayerSwap parts, switch off "Show LayerSwap in AWA" in Settings.

LayerSwap is made by adam5288 and is a separate addon. AWA is not made by, affiliated with or endorsed by LayerSwap or its author. All credit for layer swapping goes to them. You can get LayerSwap here: [https://www.curseforge.com/wow/addons/layer](https://www.curseforge.com/wow/addons/layer)

***
## How it works

* Prices come from your own scans. The more you scan, the better the values and trends.
* Values are estimates. Real prices on the auction house can change at any time.

***
## Installation

1. Open the [Releases](https://github.com/3mbr4ce/awa/releases) page and download the latest `AWA-...zip`.
2. Unzip it so the **`AWA`** folder ends up in `<WoW Forever>/_forever_/Interface/AddOns/`
   (the path should look like `..._forever_/Interface/AddOns/AWA/AWA.toc`).
3. Start the game, then type `/awa`.

You can also install it with the CurseForge app by searching for AWA. The addon itself is in the `AWA` folder
of this repo, so you can also copy that folder into your AddOns folder.

***
## Commands

| | |
|---|---|
| `/awa` | open or close the window |
| `/awa start`, `/awa pause`, `/awa resume`, `/awa stop`, `/awa reset` | control the run |
| `/awa mini` | switch between the big and the small window |
| `/awa swap` | layer swap through LayerSwap |
| `/awa note <text>` | write a note for this run |
| `/awa scan` | scan the auction house while it is open |
| `/awa bags` | save what the raw materials in your bags are worth |
| `/awa calc`, `/awa trends` | open Smelting or Prices |
| `/awa settings` | open the settings |
| `/awa reset-window` | put the window back in the middle |
| `/awa lscheck` | check the connection to LayerSwap |
| `/awa demo` | turn the sample data on or off |
| `/awa about` | AWA and the WASD AddOn Suite |
| `/awa help` | list all commands |

***
## Why "AWA"?

The addon didn't have a name at first, so I picked the shortest thing I could type: AWA. Those keys sit right under your fingers on WASD, so it's quick to type and easy to remember. The full name came afterwards to fit the letters. "Weighing" is about tallying what you've gathered and what it's worth. "Assay" is the old word for testing ore to find its value. Together they describe what the addon does: it adds up your mining and herbalism farm and tells you what it's worth.

***
## Credits

* LayerSwap is made by **adam5288** and is a separate addon ([CurseForge](https://www.curseforge.com/wow/addons/layer)).
  AWA is not made by, affiliated with or endorsed by LayerSwap or its author.

***
## WASD AddOn Suite

Four small addons for World of Warcraft: Forever, each made for one job. Same look, same version, an update every second Saturday.

| Addon | Type | What it does |
|---|---|---|
| [**AWA** - Azeroth Weighing & Assay](https://github.com/3mbr4ce/awa) | `/awa` | Counts the ore and herbs you gather and tells you what they are worth. |
| [**DSD** - Deal Some Death](https://github.com/3mbr4ce/dsd) | `/dsd` | Tracks your world PvP kills, deaths and assists, and shares them with your friends. |
| [**DWD** - Ding When Done](https://github.com/3mbr4ce/dwd) | `/dwd` | Shows the time and kills left until your next level. |
| [**WSW** - Whisper Some Wishes](https://github.com/3mbr4ce/wsw) | `/wsw` | Asks players near you for buffs and portals with one click. |

I build these addons for the way I play: small, simple, and each one made for one job. I still use plenty of other addons too. If you were looking for something this simple, they are for you as well.

***
## Author

Made by **3mbr4ce**. Find all my addons on [CurseForge](https://www.curseforge.com/members/3mbr4ce/projects) and everything else on [Linktree](https://linktr.ee/3mbr4ce).

Found a bug or have an idea? Open an [issue on GitHub](https://github.com/3mbr4ce/awa/issues).

***
## Support

AWA is free, like everything in the WASD AddOn Suite. If it makes your time in Azeroth a bit more fun, feel free to buy me a coffee. No obligation at all.

[![ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/T1Y62C3ZJB)

***
## License

© 2026-2027 3mbr4ce. All rights reserved. You may download AWA from its official pages (CurseForge and the GitHub releases) and use it in World of Warcraft. Please do not copy, modify or redistribute it without written permission.

***
<sub>**Made with the help of AI.** I'm a generalist. I grew up with PCs and have been experimenting with all sorts of software since 2000, and in another community I'm a 3D artist who makes visual novels. So I know both sides: AI has hurt real artists of all kinds, and I take that seriously. I think the problem is the people who abuse it, not the tool. In the right hands, and in artists' hands too, it opens doors to so much more.</sub>
