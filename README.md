# Lanternfall

Lanternfall is a native Linux ARM64 2D tower-defense game built in Godot 4 with the OpenGL Compatibility renderer and packaged as an AppImage by GitHub Actions. It has six original maps, eight keepers, three heroes, four Knowledge trees, authored rounds through round 100, escalating bosses, Endless scaling, and a date-seeded daily run.

## Run locally

1. Install Godot 4.8 with the OpenGL Compatibility renderer.
2. Import `project.godot` or run `godot --path .` from this directory.
3. For an ARM64 Linux build, run `godot --headless --export-release "Linux ARM64" build/lanternfall.arm64` after installing the 4.8 export templates.

The GitHub Actions workflow runs the unit tests, exports the Linux ARM64 build, packages an AppImage, and uploads the artifact.

## Controls

- Tap a map card, mode button, and hero button on the route screen.
- Tap **START** to place the map on screen, then choose a keeper or **PLACE HERO** and tap clear ground.
- Tap a placed keeper to buy upgrades. Tap it again to cycle **Front**, **Rear**, **Closest**, and **Toughest** targeting.
- **START** launches the next round. **AUTO** starts each following round automatically.
- **PAUSE**, **2X SPEED**, and **FPS** control the run. The **BUILD** button clears the current selection.
- Killing enemies and clearing rounds earns coins. Selling returns 70 percent of the invested cost, except in CHIMPS.
- Round 40, 60, 80, and 100 contain bosses. Shadow-lane segments resist targeting, stealth needs a Lamplighter or illumination, and Menders heal and armor nearby allies.

## Systems

- **Maps:** Mill Road, Meadow Glade, Twin Bridges, Crosswind Valley, Sunken Chapel, and Infernal Abyss.
- **Keepers:** Slinger, Bellringer, Kiln, Harpooner, Beekeeper, Lamplighter, Miller, and Stormcaller, each with three five-tier paths, crosspath limits, and a same-class Paragon merge.
- **Heroes:** Wren, Bram, and Ysolde place for free, gain XP from pops and round clears, and unlock passives at levels 2, 4, 7, 10, 14, 17, and 20. Each hero also has one manually triggered active skill with its own cooldown, shown in the hero panel while that hero is selected and placed.
- **Modes:** Easy Standard, Primary Only, and Deflation; Medium Standard, Reverse, Apopalypse, and Military Only; Hard Standard, ABR, Impoppable, Half Cash, CHIMPS, and Magic Only; Boss Rush; Endless; Daily Seed. Deflation is a fixed-cash 40-round challenge. Impoppable gives one life and raises prices by 20 percent. CHIMPS uses standard pop and round income but blocks bonus income, selling, and Knowledge. Boss Rush is a 10-round boss-and-escort ladder with 1,200 starting coins and 50 lives, ending with an empowered Void Reaver.
- **Knowledge:** Kinetic, Thermal, Economic, and Hero trees bought with Embers. Bonuses are disabled during CHIMPS.
- **Saving:** JSON at `user://lanternfall_save.json`, with schema migration, a previous-save backup, and recovery when the primary file is unreadable.
- **Enemy Field Guide:** Reachable from map selection, with separate Enemies and Bosses card grids and a detail panel for base stats, stealth, behavior, and abilities. Entries unlock when that enemy first appears in a run and persist in the save file.
- **Map Records:** Reachable from map selection, with map artwork, Bronze/Silver/Gold completion medals for reaching rounds 25, 50, and 100, and per-mode best-round records that keep Daily Seed runs separate from standard runs.
- **Achievements:** Reachable from map selection, with Combat, Collection, and Mastery badge groups, progress details, one-time Ember rewards, and milestones for victories, map medals, Paragons, CHIMPS, the Field Guide, and hero active skills.
- **Safe-point resume:** Each cleared round saves the map, mode, coins, lives, round, keeper placement and upgrade paths, hero level and XP, active skill cooldowns, and Knowledge allowances. A Resume Run control on map selection restores the next round; the snapshot is replaced on later clears and removed when a run ends, restarts, or a new run starts.
- **Next-round preview:** The gameplay HUD includes a compact upcoming-round panel listing enemy counts and boss escorts with the field-guide silhouettes and colors, highlighting boss rounds, summarizing freeplay beyond round 100, and staying inside the header so lanes and buildable ground remain clear.
- **Settings:** 30/60 FPS cap, Battery Saver (30 FPS, reduced effects, no combat sound effects), screen auto-rotation on mobile, and synthesized music/sound playback.

## Tests

Run the headless suite from the project root:

```sh
godot --headless --script tests/RunTests.gd
```

The suite covers combat math, all keeper paths and crosspaths, round and boss data, the Boss Rush ladder, six map layouts and build capacity, mode income rules, Daily Seed determinism, hero passives and active skills, Knowledge, save migration, achievement unlocks and one-time Ember rewards, touch-target sizes, shadow-lane coverage, Splitter child scaling, Enemy Field Guide discovery data, per-map/per-mode records and medals, safe-point resume snapshots, next-round preview states, and a 500-enemy/60-keeper simulation budget.
