# awa - azeroth weighing & assay

awa tracks your mining and herbalism runs in wow forever. start a session, gather, and awa counts every ore, stone, gem, herb and vein drop you loot. when you are done it tells you what your haul is worth and whether it is better to sell it raw or smelt it first.

## what it does

- session timer with start, pause, resume, stop and reset. paused time and loot are not counted, and a paused session stays paused after a reload or relog.
- live counter for all ores, stones, gems, elementals and herbs, including the forever items like heavy thorium ore, pitchblende, marefoil, demonsage and death lotus. you can filter by herbs, ores, stones, gems and elementals.
- session notes up to 150 characters, for the live session, history and saved sessions.
- start reminder: a small popup if you mine or pick herbs without a running session. it has a cooldown, never shows in combat and can be turned off.
- history keeps your last 50 runs automatically. saved sessions can be renamed, merged and deleted.
- scan for ah prices: open the auction house and a scan button appears in the title bar. one click gets the lowest price of every material awa knows. it only scans when you click, at most once a minute, and it tells you if the auction house is busy.
- session values: every saved session and history entry shows what it is worth, raw or smelted, whichever is better. the plan button shows what to smelt and what to sell as is.
- smelting calculator: pick your live run, a saved session or a history entry and see the best value, the raw value, the smelting gain and how much coal you need, plus a table of every smelting recipe. it only uses recipes your mining skill allows. black forge and molten foundry can be switched on or off, copper 2x and bronze 3x boosts can be switched on (off by default), and you can turn the 5 percent auction house cut on or off.
- prices: last scanned ah price first. if an item was never scanned, awa uses the vendor price and marks it. if it has neither, it says need ah scan.
- trends: a searchable list of every scanned material with an arrow showing if the price went up or down. open one for a simple line graph, lowest, highest and average price and a short hint, like the price is higher than usual. history is kept for 60 days by default.
- wide window with tabs at the top: live counter, saved sessions, history, smelting calculator, trends and layerswap.
- mini mode: one click turns awa into a small window with the timer, start, pause and stop, the swap button, what you looted and the session value. it stays small while you farm. awa remembers if you used the full or the mini window, even after a reload.
- english and german. german clients get german text automatically, every other client uses english.
- settings with a cog button: general, tracking, reminder, layerswap, appearance, and ah and smelting.

## requirements

- wow forever, game version 1.60.1 (interface 16001)
- layerswap is optional. you only need it for the swap features (see below). everything else works without it.

## layerswap

awa has an optional connection to the layerswap addon by adam5288.

- the swap button in awa only forwards your click to layerswap. layerswap does the actual swap.
- awa reads the swap data that layerswap already keeps, so it can show how many swaps you have left in your zone, how long to wait, and how many swaps you did in each session.
- awa never changes layerswap, its settings or its data. by default awa does not even offer buttons that change layerswap options.
- the layerswap addon is required to use the swap features. without it the swap button is greyed out and says no ls. everything else in awa works as normal.
- if you do not want any layerswap parts, switch the integration off in the awa settings and all layerswap buttons and the tab disappear.

layerswap is made by adam5288 and is a separate addon. awa is not made by, affiliated with or endorsed by layerswap or its author. all credit for layer swapping goes to them. you can get layerswap here: https://www.curseforge.com/wow/addons/layer

## commands

- /awa - open or close the window
- /awa start, /awa pause, /awa resume, /awa stop, /awa reset - control the session
- /awa mini - switch between the full and the mini window
- /awa swap - layer swap through layerswap
- /awa note text - set the note of the live session
- /awa scan - scan ah prices (auction house must be open)
- /awa calc and /awa trends - open the smelting calculator or the trends tab
- /awa settings - open the settings
- /awa lscheck - check the connection to layerswap
- /awa help - list all commands

## install

see install below.

## notes

- prices come from your own scans. the more you scan, the better the values and trends.
- values are estimates. real prices on the auction house can change at any time.
- source code and issues: https://github.com/3mbr4ce/AWA

## install (from github)

1. open the releases page of this repo and download awa-2.0.0.zip.
2. unzip it so the awa folder ends up in world of warcraft\_forever_\interface\addons
3. the path should look like ...\_forever_\interface\addons\AWA\AWA.toc
4. start the game and type /awa

you can also install it with the curseforge app by searching for awa.

## folder

the addon itself is in the AWA folder of this repo. copy that folder into your addons folder.

## credits

layerswap is made by adam5288 and is a separate addon. awa is not made by, affiliated with or endorsed by layerswap or its author.

## Author
Made by **3mbr4ce** · [Linktree](https://linktr.ee/3mbr4ce)

My addons for WoW Forever, all free:

| Addon | What it does |
|---|---|
| [DSD - Deal Some Death](https://github.com/3mbr4ce/dsd) | world PvP kills, deaths and assists, kill streaks and an announcer, shared with your friends |
| [DWD - Ding When Done](https://github.com/3mbr4ce/dwd) | grind tracker: time and kills left to your next level |
| [AWA - Azeroth Weighing & Assay](https://github.com/3mbr4ce/AWA) | mining and herbalism sessions and what your haul is worth |

## Support
AWA is free. If it saves you some time or makes your farming a bit more fun, feel free to buy me a coffee. No obligation at all.

[![ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/T1Y62C3ZJB)

## License
© 2026 3mbr4ce. All rights reserved. See [LICENSE](LICENSE).
You may download AWA from its official pages (CurseForge and the GitHub releases) and use it in World of Warcraft.
Please do not copy, modify or redistribute it without written permission.
