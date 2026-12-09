# AWA — Azeroth Weighing & Assay

A lightweight **World of Warcraft: Forever** (`## Interface: 16001`) **Mining & Herbalism** session tracker with a live ore/herb counter, pause, session notes, a start-session reminder, an optional **LayerSwap** hub console and (v2.0.0) an **Auction House price scan, Smelting Calculator and price Trends**. English and German (deDE) interface, with its own logo.

## Features
- Open anytime in-game with **`/awa`** (`/awa help` lists all commands)
- **Session timer with Pause**: Start / Pause / Resume / Stop / Reset. Paused time and loot are not counted, and a paused session stays paused across `/reload` and relog.
- **Live Ore & Herb Counter**: all Classic ores, stones, gems and vein elementals, **all Classic herbs** (including Swiftthistle and Wildvine procs), plus the WoW: Forever additions (Heavy Thorium Ore, Pyrite, Bauxite, Pitchblende, Torbernite, Fel Crystal, Marefoil, Demonsage, Death Lotus, Frilled Lichen, Rosecap, Stranglevine, Herb Seeds). Filters: All · Collected · Herbs · Ores · Stones · Gems · Elem
- **Works on any client language**: loot is detected from the item ID in the loot message, so German (and other) clients count correctly
- **Session notes** (max 150 characters) for the live session, History entries and Saved Sessions
- **Start-session reminder**: a small popup when you mine or gather herbs (or loot a tracked item) while no session is running. It has a cooldown, never shows in combat and can be turned off
- **Auto-Saved History (Max 50)** and **Saved Sessions** (rename, merge, delete). Merging adds up the time, items and layer swaps
- **Wide window with tabs at the top** (v2.0.0): Live Counter · Saved Sessions · History · Smelting Calculator · Trends · LayerSwap (hidden when the LayerSwap integration is off). The **mini window** stays small (timer, Start/Pause/Stop, SWAP, loot line and — once prices exist — the session value). The `-`/`+` button or `/awa mini` switches in one click; full/mini and the last tab are remembered across `/reload`.
- **Scan for AH Prices** (v2.0.0): the button appears in the title bar while the Auction House is open. One click scans the lowest unit price of every ore, bar, stone, gem, elemental, herb, Coal and Forever material (`C_AuctionHouse.SearchForItemKeys`, up to 100 items per search). At most one scan per minute; a clear message is shown when the AH is busy (throttled). Scans happen **only** on click.
- **Session value + smelting plan** (v2.0.0): every Saved Session and History entry shows its best value (raw vs. smelted), the smelting gain and the Coal needed. "Plan" unfolds what to smelt and what to sell raw; "Calculator" opens it in the Smelting Calculator.
- **Smelting Calculator** (v2.0.0): pick the live run, a Saved Session or a History entry; see best value / all-raw value / smelting gain / Coal, a plan per material and a smelting table (cost, bar value and profit per smelt). Only recipes your Mining skill allows; Black Forge (Dark Iron) and Molten Foundry (Heavy Thorium) toggles; Copper 2x / Bronze 3x boosts (off by default); 5% AH cut toggle. Legionite (Alchemy) is not included.
- **Prices**: last scanned AH price → vendor sell price (blue with `*`) → "Need AH Scan". Coal cost: AH price, else 5s vendor price. Prices are stored per realm + faction.
- **Trends** (v2.0.0): searchable/filterable list of every scanned material with price now and an up/down arrow vs. the previous scan; detail page with a line graph (7 days / 30 days / all), lowest / highest / average, last scans and a simple hint ("higher than usual – good time to sell"). History keeps 60 days / 200 scans per item (configurable).
- **Settings window** (cog button in the header): General · Tracking · Reminder · LayerSwap · Appearance · AH & Smelting
- **LayerSwap Hub Console (optional companion to LayerSwap)**: the SWAP button sits in the Start/Stop bar (main and mini window) and turns **red** ("Wait m:ss", disabled) when LayerSwap has no swap left in your zone. AWA counts the layer swaps for each session from LayerSwap's own records and saves the count with History/Saved Sessions. Turn the integration off in Settings to hide all LayerSwap UI.
- **Languages**: English (base) and German. German clients get the German interface automatically; every other client uses English.

## Slash commands
| Command | What it does |
| --- | --- |
| `/awa` | open / close the window |
| `/awa start` · `pause` · `resume` · `stop` · `reset` | session control |
| `/awa mini` | toggle the mini window |
| `/awa swap` | layer swap through LayerSwap |
| `/awa note <text>` | set the live session note (no text opens the editor) |
| `/awa settings` | open the settings window |
| `/awa lscheck` | read-only check of the LayerSwap connection (version, zone, swaps used, taint check) |
| `/awa scan` | scan AH prices (Auction House must be open) |
| `/awa calc` · `/awa trends` | open the Smelting Calculator / Trends tab |

## Folder structure
```
AWA/
  AWA.toc
  AWA.lua            main addon
  AWA_Catalog.lua    ore / herb / bar catalog (item IDs) and smelting recipes
  AWA_Pricing.lua    AH scanner, price store + history, smelting engine (no UI)
  AWA_Market.lua     Smelting Calculator + Trends tabs
  README.md
  Locales/
    enUS.lua         English base language (defines AWA.L; English text is the fallback)
    deDE.lua         German translation (only used when the client language is deDE)
  Media/
    Logo.tga         256x256 logo (herb + pickaxe), shown in the settings window
    Icon.tga         64x64 icon, shown in the main window header and as the AddOns-list icon
```

## Installation (WoW: Forever)
1. Copy the entire `AWA` folder into your WoW: Forever AddOns directory:
   - `<WoW Forever Folder>/_forever_/Interface/AddOns/AWA`
2. Keep **LayerSwap** installed alongside **AWA** if you want the SWAP button, swap counter and the LayerSwap tab.
3. Restart the client (new files need a full restart, not just `/reload`).
4. Type `/awa` in chat.

## Changelog

### v2.0.1
- fixed: the "x/10 left" swap display (and the red no-swaps state and the per-session swap counter) did not follow layerswap on wow forever for characters that have a surname. layerswap saves those characters as "first surname", awa only knew "first" and "first-realm", so it thought the data belonged to someone else and always showed 10/10. awa now builds the name exactly like layerswap does.
- awa still only reads layerswap data and never writes to it.

### v2.0.0
- New wide window (780×640) with all tabs directly under the title bar; new **Smelting Calculator** and **Trends** tabs; the LayerSwap tab is hidden when the integration is off.
- Mini window unchanged in size (372 px) and still minimal; it now also shows the session value once AH prices exist. Full/mini and the last tab are remembered across `/reload`, even without a running session (fixes v1.3: mini was only restored when a run was active).
- **Scan for AH Prices** button (AH open only, click only, 60 s minimum gap, throttle-aware), lowest unit price per item, stored per realm + faction with price history.
- Session valuation (best of raw / smelted, incl. chains like Iron Ore → Iron Bar → Steel Bar, Bronze from Copper + Tin, Azerothium from Pitchblende + Coal) on Saved Sessions, History, the timer box and the Live Counter (unit price column).
- Catalog: all smelted bars + Coal (Azerothium Bar 249726, Heavy Thorium Bar 251291 verified on Wowhead Forever). Bars are priced but not loot-tracked.
- New settings tab **AH & Smelting**: AH cut, Copper 2x, Bronze 3x, Black Forge, Molten Foundry, vendor-price highlight, Mining skill override, history days / max scans.
- Saved data migrates automatically (DB v3 → v4, only adds fields).
- All new texts in English and German.

### v1.3.0
- **New: German translation.** The whole interface, the reminder popup, the settings and the chat messages are available in German on German clients. English is the base language and the fallback. New folders `Locales` (`enUS.lua`, `deDE.lua`) and `Media`.
- **New: AWA logo** (a herb and a pickaxe) in the settings window, a small icon in the main window header and as the icon in the AddOns list.
- **Changed: swap detection now reads LayerSwap's real data** instead of guessing. A swap is counted only after LayerSwap has recorded that the game really moved you to another layer, never just because a button was clicked. Several swaps in the same second are all counted.
- **Changed: "no swaps left"** is now exactly LayerSwap's own state: 10 swaps per hour per zone, or LayerSwap's hold after the game refused a swap. The SWAP button turns red and shows "Wait m:ss". With 3 swaps or fewer left it shows "(N left)". The limit only applies on WoW Forever clients.
- **New: `/awa lscheck`** prints whether LayerSwap is found, its version, the zone, swaps used, wait time and a taint check.
- **Safer:** AWA only reads LayerSwap's data. Buttons that change LayerSwap settings (host, options, reset) are off until you turn on "Allow changing LayerSwap settings" in Settings > LayerSwap. If AWA ever taints LayerSwap's protected data, AWA warns once and switches its own SWAP button off.
- **Fixed:** an old v1.2.x session that was running during the update keeps counting without counting old swaps again.
- **Saved data:** fully compatible with v1.2.x. Only new fields are added.

### v1.2.0
- **New: Herbalism.** All raw Classic herbs, the Swiftthistle and Wildvine procs, and the Forever herbs and extras, all with verified item IDs. New **Herbs** filter.
- **New: Pause / Resume** in the control bar and the mini window. The timer shows "PAUSED", and paused time is not counted.
- **New: Layer swap counter per session.** It counts confirmed swaps from LayerSwap's move history, or SWAP clicks if that history is not available. It is shown live and saved to History and Saved Sessions, and merges add the counts up.
- **New: Session notes** (150 characters with a counter) for the live session, History and Saved Sessions.
- **New: Start-session reminder popup** with Start/Resume and Dismiss buttons, an adjustable cooldown and no popups in combat.
- **New: Settings window** behind the cog button. Settings: reminder on/off and cooldown, remind-on-loot, LayerSwap integration on/off, track Mining / track Herbalism, background opacity 0–100 %, window scale, lock window, button click feedback.
- **Changed:** the SWAP button moved into the Start/Stop bar (main and mini window). It turns red when no swaps are left.
- **Changed:** every button now has a subtle pressed look: slightly darker, a thin inner shadow and a 1px text shift.
- **Fixed:** loot is counted on non-English clients. The addon now reads the item ID through the client's own loot message format instead of looking for the English text "You receive".
- **Fixed:** the bag counts in the Live list now match by item ID, so they also work on non-English clients.
- **Removed:** the "Legionite Ore" placeholder. That ore does not exist in Forever; Legionite comes from an Alchemy transmute. Your old saved sessions keep their counts.
- **Saved data:** v1.1.0 sessions and history are migrated automatically. The update only adds new fields and deletes nothing.

### v1.1.0
- Mining timer, ore/stone/gem counter, History (50), Saved Sessions with rename/merge, LayerSwap console.
