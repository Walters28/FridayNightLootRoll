# Friday Night Loot Roll

A standalone WoW Forever addon that displays per-item group loot rolls, confirmed winners, and a local win tally. Roll choice order reflects what your client observed; the addon does not infer an order when it cannot verify one.

- Left-click the dice minimap button for History. Right-click it for Settings. Drag to reposition.
- Award cards show the winner and rolls. With Hide in Combat enabled, the result timer pauses while hidden.
- Use /fnlr popup for a preview, /fnlr history for History, and /fnlr settings for Settings.
- No dependencies. It does not roll on your behalf or broadcast results.

Install the FridayNightLootRoll folder in the Forever client's Interface/AddOns directory, then reload the UI. For offline regression checks, run ReplayTest.lua with the repository root as the first argument in a Lua 5.1 runner.
