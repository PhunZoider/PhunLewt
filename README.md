# PhunLewt

Zone based lewt reducers and respawner for Project Zomboid Build 42.

## Configuration storage

Admin customisations made in the PhunLewt editor are stored as JSON:

- Single-player: `<zomboid directory>/Lua/PhunLewt.json`
- Multiplayer: `<zomboid directory>/Server/<server-name>/Lua/PhunLewt.json` (server only — clients never hold this file)

From build 42.23 the file lives in `<zomboid directory>/mod_storage/phunlewt2.1/PhunLewt.json` instead. The first time PhunLewt starts on 42.23 it copies an existing `Lua/PhunLewt.json` there, says so in the log, and uses that copy from then on. The old file is left in place but is no longer read, so edit the `mod_storage` copy by hand. The copies made are listed in `mod_storage/phunlewt2.1/storage_migrated.txt`.

Going back to a build before 42.23: copy `PhunLewt.json` from `mod_storage/phunlewt2.1/` back into `Lua/` first. Older builds only read `Lua/`, so without that they load the file as it was before the move.

The file is written whenever configs are saved, and read once on load into `ModData`. Static data shipped with the mod is still plain Lua loaded through `require`; only this mutable admin file is JSON.

## Migrating from `PhunLewt.txt` (Build 42.20.4)

Build 42.20.4 removed `loadstring`, `load` and `loadfile` from the game's Lua runtime. PhunLewt previously stored customisations as executable Lua source in `PhunLewt.txt` and reloaded them with `loadstring`, so that file can no longer be read. Storage has moved to `PhunLewt.json`.

Existing `PhunLewt.txt` files must be converted before updating:

1. Back up `PhunLewt.txt`.
2. Open the [Phun configuration converter](https://phunzoider.github.io/PhunZones/converter/). It runs entirely in the browser and does not upload files.
3. Select or drag `PhunLewt.txt` into the converter.
4. Download the generated `PhunLewt.json`.
5. Place it in the same `Lua` directory as the old file.
6. Restart, then confirm your configs appear in the editor before deleting `PhunLewt.txt`.

If `PhunLewt.txt` is present but `PhunLewt.json` is not, the mod starts with no customisations and logs the conversion instructions to the console. Nothing is deleted or overwritten — the old file is left alone.

Configuration files containing hand-written Lua logic (functions, calls, expressions) cannot be converted; the converter accepts data tables only. Those need to be re-created in the editor, or exported once from an older game/mod version.
