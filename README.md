# VividStasis Break Skip

An unofficial mod for the rhythm game **vivid/stasis** that lets you **skip
long breaks with SPACE** in Rhythm Play, as in osu!. It is made for the story
scenes that play in the middle of "acta est fabula, plaudite" and
"SUPERNOVA ~Life Cycle of a Star~": once you have seen them, you no longer
have to wait through them on every replay.

## What it does

- In a stretch of at least 10 seconds without notes, a small **SPACE SKIP**
  prompt appears above the text box area. Press SPACE to skip.
- A skip does not cut. The music fades out, the song runs forward along an
  eased curve (it speeds up, then slows back down, in about a second) while
  the screen dims, and the music fades back in.
- You land 2.5 seconds before the next note, with time to get ready.
- It works in any song: long intros and breaks can be skipped the same way.
- Every chart event and scene step of the skipped part still happens, only
  very fast, so backgrounds, scroll changes and text boxes are in the state
  they would be in anyway.
- It is only in Rhythm Play: not in Soundscan, courses, story songs, Nexus
  boss-bar songs, multiplayer or the Betweenspace / Shatter modes. A story
  scene you have not seen yet can never be skipped by accident.

What it saves in the two songs, at most:

| Song | Breaks | Together |
|---|---|---|
| "acta est fabula, plaudite" (all difficulties) | 5 | about 3 min 40 s |
| "SUPERNOVA ~Life Cycle of a Star~" (FINALE) | 10 | about 5 min 20 s |

(In "acta est fabula, plaudite" the game itself already jumps over most of
the intro in Rhythm Play.)

The details and the settings (the key, the shortest break, the time left
before the next note) are in
[mods/break-skip/README.md](mods/break-skip/README.md).

## Fair play: scores, records and online

Nothing about a play changes. No note is skipped, so the score, the clear and
everything that is recorded or uploaded are the same as without the skip. A
stretch with mines in it is not skipped, and neither is the end of a song.

## Requirements

- vivid/stasis **6.2.2.2** from Steam, on Windows, or on Linux or a Steam Deck
  through Proton. (It also fits the 1.0.0 offline release.)
- About 6 GB of free space on the drive the game is on: the installer keeps
  the game's own data file (2.8 GB) as a backup.
- About 4 GB of free memory while the installer runs: UndertaleModTool reads
  the whole data file.
- An internet connection the first time: the installer downloads
  [UndertaleModTool](https://github.com/UnderminersTeam/UndertaleModTool)'s
  command-line tool, version 0.9.2.0 (about 65 MB), and checks its SHA-256
  before using it.

## Install on Windows

1. Download `VividStasis_Break_Skip-v1.0.0.zip` from
   [Releases](https://github.com/RyanY2021/VividStasis_Break_Skip/releases)
   and unzip it anywhere (not inside the game folder).
2. Close the game.
3. Double-click `install-windows.bat`. It finds the game in your Steam
   libraries (if it cannot, it asks for the game folder; you can also drag the
   game folder onto `install-windows.bat`), asks before it downloads
   UndertaleModTool's command-line tool, and applies the mod. This can take a
   minute or two.
4. Start the game and pick a song in Rhythm Play. In a long break, press
   SPACE.

If Windows says "Windows protected your PC", choose **More info**, then
**Run anyway**. The installer is a plain-text PowerShell script
(`install-windows.ps1`), so you can read it first.

## Install on Linux or Steam Deck

On a Steam Deck, switch to Desktop Mode first.

1. Download and unzip the release, and close the game.
2. Open a terminal (Konsole on the Steam Deck) in the unzipped folder and run:

   ```bash
   bash install.sh
   ```

   If the game is not found in your Steam libraries, give its folder:
   `bash install.sh "/path/to/the game folder"`.

## With Song Speed or another mod

Each mod's installer builds the game's data file again from the game's own
file, with the mods in its own `mods` folder. So installing one mod on its own
replaces the other. This installer tells you when another mod is installed and
asks before it goes on.

To have Break Skip together with
[Song Speed](https://github.com/RyanY2021/VividStasis_Speed_Multiplier):

1. Copy the folder `mods/song-speed` from the Song Speed download into the
   `mods` folder of this download, next to `break-skip`.
2. Run this installer. It installs both, and keeps both each time you run it
   again.

Installing Song Speed with its own installer afterwards would leave only Song
Speed: run this installer again to get both back.

## Remove the mod

- Windows: double-click `uninstall-windows.bat`.
- Linux and Steam Deck: `bash install.sh --uninstall`.
- Or in Steam: right-click vivid/stasis > Properties > Installed Files >
  **Verify integrity of game files**, which puts the game's own files back.

This puts the game's own data file back, so it removes every installed mod
(the uninstaller asks first if there is one it does not know).

## After a game update

Steam replaces the game's data file when the game updates, which removes the
mod. Run the installer again. If the update changed the parts of the game the
mod relies on, the installer stops without changing anything; then wait for a
new release of the mod.

## Your save

Installing or removing the mod does not touch your save.

## Problems

- **"Close the game first"**: the game is still running. Close it and run the
  installer again.
- **Access denied** (Windows): if the game is in a protected folder,
  right-click `install-windows.bat` and choose **Run as administrator**.
- **"The mods could not be applied"**: nothing was changed. `install.log`,
  next to the installer, says why. If the game has just updated, the mod may
  need a new release: you can
  [open an issue](https://github.com/RyanY2021/VividStasis_Break_Skip/issues)
  and attach the log.
- **SPACE also presses a lane**: if one of your lane or bumper keys is SPACE,
  choose another skip key at the top of `mods/break-skip/break_skip.gml` and
  run the installer again with `-Force` (Linux: `--force`).

## How it works

The game's code is in its data file, `data.win`. The installer keeps the
game's own file as `data.win.original` and runs the mod loader
(`tools/mods/apply_mods.csx`) with UndertaleModTool's command-line tool. The
loader compiles the GML in `mods/break-skip/` into the game's code, and the
result becomes the new `data.win`.

Break Skip adds one script and three new events (on the song panel and on the
object that runs a song); it edits none of the game's own code. During a skip
it moves the song's clock forward a little further every frame, so the game
plays through the skipped part itself.

This repository contains no game files. Other mods can be added the same way:
see [mods/README.md](mods/README.md).

## Credits and licence

- vivid/stasis belongs to its developers. This is an unofficial fan mod, not
  made, endorsed or supported by them. Changing the game's files is at your
  own risk: keep the backup.
- [UndertaleModTool](https://github.com/UnderminersTeam/UndertaleModTool), by
  the Underminers team (GPL-3.0), reads and writes the data file. The
  installers download it from its official release; it is not included here.
- The code in this repository is under the [MIT licence](LICENSE).
