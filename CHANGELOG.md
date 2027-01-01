# Changelog

## 5.0.0 (2027-01-01)
**Welcome to the WASD AddOn Suite.** AWA, DSD, DWD and WSW now belong together: same look, same version number, and an update every second Saturday.

**New**
* AWA is now part of the WASD AddOn Suite by 3mbr4ce.
* The About page shows all four addons of the suite, in English and German.

**Changed**
* No donation link in the game any more. Linktree stays.
* `/awa about` opens the new About page in AWA's own window.

Your runs, history, prices and settings stay.

## 4.0.0 (2026-12-30)

**New design**
* AWA has a new window with four pages: Home, Sessions, Smelting and Prices. Settings sit at the top right.
* Home shows the current run: time, items, value so far and gold per hour, and next to it where you are and your latest runs.
* Sessions has your saved runs and your history in one place. Click a run to see its details on the right.
* Smelting has a "What to do" list on top and all recipes below it.
* The small window is new too. "-" makes AWA small, "+" makes it big again. ESC now only closes the big window.
* Save from the small window: press Stop, then choose Resume or Save. Saved runs are under Sessions, named after the place where you gathered.
* The small window opens by itself when you mine or pick herbs while a run is going and AWA is closed. Never in combat. Turn it off in Settings under Gathering.
* Gold, silver and copper have their own colours in every price and value. A blue star marks vendor prices.
* New players get a short welcome screen with three questions. If you already use AWA, you do not see it.

**New**
* Location: AWA remembers where you gather. Every run keeps its zone, area and map coordinates, next to Timer, Items, Swaps and Date. Runs from before 4.0.0 have no location.
* SCAN BAGS: a yellow button to the left of SWAP (or `/awa bags`). It saves what the raw materials in your bags are worth as "Manual Scan of Bags" under Sessions. No timer needed.
* Language: switch between English and German in Settings, without a reload.
* Look: switch between Modern and Blizzard without a reload.
* Search in Settings, and a "Show all settings" switch for the rarely used ones.
* `/awa reset-window` puts the window back in the middle.

**Prices (was Trends)**
* Fixed the line that ran back through the chart. It was left over from the material you looked at before.
* A smooth average curve instead of straight lines, with dates below it.
* Point at a scan in the chart to see its price, date, how far it is from the average and how many were listed.
* The lowest, average and highest price stand above the list of scans. The best price is green, the lowest is red.
* Every scan has a price level bar that goes from red over orange to green.

**Changed**
* The LayerSwap tab is gone. Your layer and swaps are on Home, the rest is in Settings under LayerSwap.
* The German texts now say "du".
* Demo mode is now called "Try with sample data", in Settings under Data and help.

Your runs, history, prices and settings from older versions stay.

## 3.0.0 (2026-12-18)
* AWA scans the auction house by itself when you open it. It keeps the one-scan-per-minute limit and never scans in demo mode. Turn it off in Settings > AH & Smelting ("Auto-scan when the AH opens").
* Gold/hour for every saved session and history entry: the session value from AH prices divided by the active time, so paused time is not counted.
* Saved sessions: the session with the best Gold/hour gets a green border and a "(best Gold/hour)" tag, and a new sort button switches between newest first and best Gold/hour first.
* All screenshots now show the new AWA badge icon instead of the old pickaxe icon.
* The settings window is a little taller to fit the new auto-scan option.

## 2.2.0 (2026-12-13)
* New icon and logo in the same badge style as DSD and DWD: an ore chunk and a herb behind the letters.
* Settings tabs are as wide as their names, so "AH & Smelting" no longer overlaps "Appearance".
* Screenshots in the README and on CurseForge.
* About links now point to Linktree, all my addons on CurseForge, Ko-fi, YouTube and AWA's source, instead of each addon on its own.
* ESC now closes the AWA window. You can turn that off in Settings > General.
* The window can be resized with the grip in the bottom-right corner, and the size is saved. Lists and cards get wider with it.
* New Blizzard look (dialog border, red buttons, gold text) next to the Modern look. Settings > Appearance, then reload.

## 2.1.0 (2026-12-13)
* Demo mode: a checkbox in Settings > General (or `/awa demo`) shows made-up sessions, history and AH prices for screenshots. Your own data comes back when you turn it off, log out or reload. Nothing from demo mode is saved.
* AWA now has a page in the game's Options > AddOns: buttons to open the settings and the Live Counter, the About text and copyable links. `/awa about` opens it.
* New About tab in the settings with the same text and links.
* Minimap button: left-click opens AWA, right-click opens the settings, drag to move it. It can be hidden in Settings > General.
* AWA is in the game's addon compartment.
* Reset settings now needs two clicks.
* The settings window is a bit wider to fit the new tab.
