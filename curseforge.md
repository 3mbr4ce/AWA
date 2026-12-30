![AWA - Azeroth Weighing & Assay](https://raw.githubusercontent.com/3mbr4ce/AWA/main/docs/logo.png)

# AWA - Azeroth Weighing & Assay

[![YouTube](https://img.shields.io/badge/youtube-FF0000?logo=youtube&style=for-the-badge&logoColor=white)](https://www.youtube.com/@3mbr4ce) [![Ko-fi](https://img.shields.io/badge/ko--fi-FF5E5B?logo=kofi&style=for-the-badge&logoColor=white)](https://ko-fi.com/T1Y62C3ZJB) [![Linktree](https://img.shields.io/badge/linktree-43E55E?logo=linktree&style=for-the-badge&logoColor=white)](https://linktr.ee/3mbr4ce)

***
**Mining and herbalism tracker for World of Warcraft: Forever.** AWA tracks your mining and herbalism runs. Start a run, gather, and AWA counts every ore, stone, gem, herb and vein drop you loot. When you are done it tells you what your haul is worth and whether it is better to sell it raw or smelt it first. Type **/awa**.

![AWA: know what your farm is worth](https://raw.githubusercontent.com/3mbr4ce/AWA/main/docs/showcase/awa-4.0.0-01-cover.png)

***
## Features

* **Home**: your current run with its time, what you gathered, what it is worth so far and your gold per hour. Paused time and loot are not counted, and a run survives a reload or relog.
* **Everything counts**: all ores, stones, gems, elementals and herbs, including the Forever items like Heavy Thorium Ore, Pitchblende, Marefoil, Demonsage and Death Lotus. You can filter the list by type.
* **Location**: AWA remembers where you gather. Every run keeps its zone, area and map coordinates.
* **SCAN BAGS**: one click saves what the raw materials in your bags are worth. No timer needed.
* **Sessions**: AWA keeps your last 50 runs by itself, and you can save the ones you like. Every run shows timer, items, swaps, date, location, value and gold per hour. Saved runs can be renamed, combined and deleted, and you can sort by date or by gold per hour. Every run can have a note of up to 150 characters.
* **Smelting**: see what to smelt and what to sell raw, for your current run or a saved one, how much coal you need and how much smelting adds. All recipes are listed below with cost, worth and profit.
  * It only uses recipes your Mining skill allows.
  * Black Forge, Molten Foundry, the copper and bronze boosts and the 5% auction cut can be switched on and off.
* **Prices**: open the auction house and AWA reads the lowest price of every material by itself, once a minute at most. You can also do it with a click. Without a scan AWA uses the vendor price and marks it with a star.
* **Price chart**: a smooth average curve for every material. Point at a scan to see its details. Below it are the lowest, average and highest price and every scan with a price level bar from red to green.
* **Small window**: "-" turns AWA into a small window with the timer, the value, the buttons and what you looted. After Stop you can press Resume or Save right there. If AWA is closed during a run, it opens by itself when you gather (never in combat, can be turned off). "+" makes it big again.
* **Start reminder**: a small popup if you gather and no run is going. It never shows in combat and can be turned off.
* **Two looks**: Modern and Blizzard. You can switch without a reload.
* **English and German**: AWA starts in the language of your game, and you can change it in Settings.
* **Settings** you can search. Rarely used ones are hidden until you switch on "Show all settings".
* **Sample data**: made-up runs and prices to try things out or take screenshots. Nothing of it is saved, and your own data comes back when you switch it off.
* **Minimap button**, an entry in the addon menu at the minimap, and a page in the game's **Options > AddOns** with links.
***

## One demo run, from start to sale

**Start.** Three quick choices the first time. If you forget to start a run, AWA reminds you.

![Welcome screen and start reminder](https://raw.githubusercontent.com/3mbr4ce/AWA/main/docs/showcase/awa-4.0.0-02-start.png)

**Gather.** The small window counts while you play.

![The small window counts while you play](https://raw.githubusercontent.com/3mbr4ce/AWA/main/docs/showcase/awa-4.0.0-03-small-window.png)

**Look.** Home shows the value so far, your gold per hour and where you are.

![Home: your run at a glance](https://raw.githubusercontent.com/3mbr4ce/AWA/main/docs/showcase/awa-4.0.0-04-home.png)

**Save.** Stop, save and compare your runs.

![Sessions: stop, save, compare](https://raw.githubusercontent.com/3mbr4ce/AWA/main/docs/showcase/awa-4.0.0-05-sessions.png)

**Bags.** Value everything you carry with one click, or merge several runs into one.

![SCAN BAGS and merging runs](https://raw.githubusercontent.com/3mbr4ce/AWA/main/docs/showcase/awa-4.0.0-06-bags.png)

**Prices.** Open the auction house and AWA reads the prices by itself.

![Prices: chart, lowest, average and highest price](https://raw.githubusercontent.com/3mbr4ce/AWA/main/docs/showcase/awa-4.0.0-07-prices.png)

**Smelt.** A list that says what to smelt and what to sell raw.

![Smelting: sell it raw or smelt it](https://raw.githubusercontent.com/3mbr4ce/AWA/main/docs/showcase/awa-4.0.0-08-smelting.png)

**Your way.** Two looks, two languages and settings you can search.

![Looks, languages and settings](https://raw.githubusercontent.com/3mbr4ce/AWA/main/docs/showcase/awa-4.0.0-09-make-it-yours.png)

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

## Commands

* `/awa` opens or closes the window
* `/awa start`, `/awa pause`, `/awa resume`, `/awa stop`, `/awa reset` control the run
* `/awa mini` switches between the big and the small window
* `/awa swap` layer swaps through LayerSwap
* `/awa note <text>` writes a note for this run
* `/awa scan` scans the auction house while it is open
* `/awa bags` saves what the raw materials in your bags are worth
* `/awa calc` and `/awa trends` open Smelting or Prices
* `/awa settings` opens the settings
* `/awa reset-window` puts the window back in the middle
* `/awa lscheck` checks the connection to LayerSwap
* `/awa demo` turns the sample data on or off
* `/awa about` opens AWA's page in the game's options
* `/awa help` lists all commands
***

## Install

1. Install AWA with the CurseForge app, or unzip the AWA folder into `World of Warcraft\_forever_\Interface\AddOns`
2. Start the game and type `/awa`
***

## Why "AWA"?

The addon didn't have a name at first, so I picked the shortest thing I could type: AWA. Those keys sit right under your fingers on WASD, so it's quick to type and easy to remember. The full name came afterwards to fit the letters. "Weighing" is about tallying what you've gathered and what it's worth. "Assay" is the old word for testing ore to find its value. Together they describe what the addon does: it adds up your mining and herbalism farm and tells you what it's worth.
***

## Credits

LayerSwap is made by adam5288 and is a separate addon. AWA is not made by, affiliated with or endorsed by LayerSwap or its author. AWA does not need LayerSwap installed, except for the swap features.
***

## Author

Made by **3mbr4ce**. All my addons for WoW Forever are free.

* [All my addons on CurseForge](https://www.curseforge.com/members/3mbr4ce/projects)
* [Linktree](https://linktr.ee/3mbr4ce)
* [Ko-fi](https://ko-fi.com/T1Y62C3ZJB)

Source code on [GitHub](https://github.com/3mbr4ce/AWA). Found a bug or have an idea? Open an [issue on GitHub](https://github.com/3mbr4ce/AWA/issues).
***
## Support

AWA is free. If it saves you some time or makes your farming a bit more fun, feel free to buy me a coffee. No obligation at all.

[![ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/T1Y62C3ZJB)

## License

© 2026 3mbr4ce. All rights reserved. You may download AWA from its official pages (CurseForge and the GitHub releases) and use it in World of Warcraft. Please do not copy, modify or redistribute it without written permission.
