![AWA - Azeroth Weighing & Assay](https://raw.githubusercontent.com/3mbr4ce/AWA/main/docs/logo.png)

# AWA - Azeroth Weighing & Assay

[![YouTube](https://img.shields.io/badge/youtube-FF0000?logo=youtube&style=for-the-badge&logoColor=white)](https://www.youtube.com/@3mbr4ce) [![Ko-fi](https://img.shields.io/badge/ko--fi-FF5E5B?logo=kofi&style=for-the-badge&logoColor=white)](https://ko-fi.com/T1Y62C3ZJB) [![Linktree](https://img.shields.io/badge/linktree-43E55E?logo=linktree&style=for-the-badge&logoColor=white)](https://linktr.ee/3mbr4ce)

***
**Mining and herbalism tracker for World of Warcraft: Forever.** AWA tracks your mining and herbalism runs. Start a session, gather, and AWA counts every ore, stone, gem, herb and vein drop you loot. When you are done it tells you what your haul is worth and whether it is better to sell it raw or smelt it first. Type **/awa**.

![Live Counter](https://raw.githubusercontent.com/3mbr4ce/AWA/main/docs/img/awa-01-live.png)

***
## Features

* **Session timer** with start, pause, resume, stop and reset. Paused time and loot are not counted, and a paused session stays paused after a reload or relog.
* **Live counter** for all ores, stones, gems, elementals and herbs, including the Forever items like Heavy Thorium Ore, Pitchblende, Marefoil, Demonsage and Death Lotus. You can filter by herbs, ores, stones, gems and elementals.
* **Session notes** up to 150 characters, for the live session, history and saved sessions.
* **Start reminder**: a small popup if you mine or pick herbs without a running session. It has a cooldown, never shows in combat and can be turned off.
* **History** keeps your last 50 runs automatically. **Saved sessions** can be renamed, merged and deleted.

![Saved sessions](https://raw.githubusercontent.com/3mbr4ce/AWA/main/docs/img/awa-03-sessions.png)

* **Scan for AH prices**: open the auction house and AWA scans by itself, or click the scan button in the title bar. A scan gets the lowest price of every material AWA knows. It scans at most once a minute, never in demo mode, and it tells you if the auction house is busy. The auto-scan can be turned off in Settings > AH & Smelting.
* **Session values**: every saved session and history entry shows what it is worth, raw or smelted, whichever is better. The Plan button shows what to smelt and what to sell as is.
* **Gold/hour**: every session shows its value per hour of active time (paused time is not counted). In Saved sessions the best one gets a green border, and a sort button puts the best Gold/hour first.
* **Smelting calculator**: pick your live run, a saved session or a history entry and see the best value, the raw value, the smelting gain and how much coal you need, plus a table of every smelting recipe.
  * It only uses recipes your mining skill allows.
  * Black Forge and Molten Foundry can be switched on or off.
  * Copper 2x and Bronze 3x boosts can be switched on (off by default).
  * You can turn the 5 percent auction house cut on or off.

![Smelting calculator](https://raw.githubusercontent.com/3mbr4ce/AWA/main/docs/img/awa-04-calculator.png)

* **Prices**: last scanned AH price first. If an item was never scanned, AWA uses the vendor price and marks it. If it has neither, it says "need AH scan".
* **Trends**: a searchable list of every scanned material with an arrow showing if the price went up or down. Open one for a simple line graph, lowest, highest and average price and a short hint, like "the price is higher than usual". History is kept for 60 days by default.

![Trends](https://raw.githubusercontent.com/3mbr4ce/AWA/main/docs/img/awa-05-trends.png)

* **Wide window** with tabs at the top: Live counter, Saved sessions, History, Smelting calculator, Trends and LayerSwap. Drag the grip in the bottom-right corner to make it bigger; AWA remembers the size. ESC closes it (you can turn that off in Settings > General).
* **Two looks**: Modern (flat dark slate, the default) and Blizzard (dialog border, red buttons, gold text). Settings > Appearance, then reload.
* **Mini mode**: one click turns AWA into a small window with the timer, start, pause and stop, the swap button, what you looted and the session value. It stays small while you farm. AWA remembers if you used the full or the mini window, even after a reload.

![Mini mode](https://raw.githubusercontent.com/3mbr4ce/AWA/main/docs/img/awa-02-mini.png)

* **English and German**. German clients get German text automatically, every other client uses English.
* **Settings** with a cog button: General, Tracking, Reminder, LayerSwap, Appearance, AH and Smelting, and About.

![Settings](https://raw.githubusercontent.com/3mbr4ce/AWA/main/docs/img/awa-07-settings.png)

* **Demo mode** (Settings > General or `/awa demo`): shows made-up sessions, history and prices for screenshots. Your own data is put aside and comes back when you turn it off, log out or reload. Nothing from demo mode is saved, and real loot is not counted while it is on.
* **Minimap button**: left-click opens AWA, right-click opens the settings, drag to move it. It can be hidden in Settings > General. AWA is also in the game's addon compartment.
* A page in the game's **Options > AddOns** with buttons to open AWA, the About text and copyable links.
***

## Requirements

* WoW Forever, game version 1.60.1 (Interface 16001)
* LayerSwap is optional. You only need it for the swap features (see below). Everything else works without it.
***

## LayerSwap

AWA has an optional connection to the LayerSwap addon by adam5288.

* The swap button in AWA only forwards your click to LayerSwap. LayerSwap does the actual swap.
* AWA reads the swap data that LayerSwap already keeps, so it can show how many swaps you have left in your zone, how long to wait, and how many swaps you did in each session.
* AWA never changes LayerSwap, its settings or its data. By default AWA does not even offer buttons that change LayerSwap options.
* The LayerSwap addon is required to use the swap features. Without it the swap button is greyed out and says "no LS". Everything else in AWA works as normal.
* If you do not want any LayerSwap parts, switch the integration off in the AWA settings and all LayerSwap buttons and the tab disappear.

![LayerSwap tab](https://raw.githubusercontent.com/3mbr4ce/AWA/main/docs/img/awa-06-layerswap.png)

LayerSwap is made by adam5288 and is a separate addon. AWA is not made by, affiliated with or endorsed by LayerSwap or its author. All credit for layer swapping goes to them. You can get LayerSwap here: [https://www.curseforge.com/wow/addons/layer](https://www.curseforge.com/wow/addons/layer)
***

## How it works

* Prices come from your own scans. The more you scan, the better the values and trends.
* Values are estimates. Real prices on the auction house can change at any time.
***

## Commands

* `/awa` opens or closes the window
* `/awa start`, `/awa pause`, `/awa resume`, `/awa stop`, `/awa reset` control the session
* `/awa mini` switches between the full and the mini window
* `/awa swap` layer swaps through LayerSwap
* `/awa note text` sets the note of the live session
* `/awa scan` scans AH prices (the auction house must be open)
* `/awa calc` and `/awa trends` open the smelting calculator or the Trends tab
* `/awa settings` opens the settings
* `/awa lscheck` checks the connection to LayerSwap
* `/awa demo` turns demo mode on or off (made-up data for screenshots)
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
