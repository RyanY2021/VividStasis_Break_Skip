# Break Skip

In **Rhythm Play**, press **SPACE** during a long stretch without notes to
skip it, as in osu!. It is made for the story scenes that play in the middle
of "acta est fabula, plaudite" and "SUPERNOVA ~Life Cycle of a Star~", and it
works the same way in any song with a long intro or break.

Made for vivid/stasis 6.2.2.2 (Steam); it also applies to the 1.0.0 offline
build, whose song clock works the same way.

## How it plays

- While a skip is possible, a small **SPACE SKIP** prompt sits above the text
  box area. The line under it runs out with the time left to use it. After four
  seconds the prompt turns faint, so it does not sit on the scene.
- A skip is offered in a stretch of at least **10 seconds** without notes,
  from 0.6 seconds after the last note (or after the start of the song) until
  skipping would save less than 3 seconds.
- A skip does not cut. The music fades out, the song runs forward along an
  eased curve (it speeds up, then slows back down to normal speed; 0.7 to 1.4
  seconds, longer for a longer stretch) while the screen dims, and the music
  fades back in.
- The song lands **2.5 seconds before the next note**.
- The song really plays through the skipped part, only very fast: every chart
  event and every step of a scene in it still happens, in order. Backgrounds,
  scroll changes and text boxes end up in the state they would be in anyway.
- Nothing else changes. No note is skipped, so the score, the clear and what
  is recorded or uploaded are the same as without the skip. Mines count as
  notes: a stretch with mines in it is not skipped. The end of a song (after
  the last note) is not skipped either.
- It works with autoplay, with retries (pause menu and the quick-restart key),
  and with the Song Speed mod: the times above stay the same in real time at
  any speed.

## Where it is not offered

Only a song started with BEGIN SONG from the Rhythm Play song panel has it.
Soundscan, courses, story songs, Nexus boss-bar songs, multiplayer and the
Betweenspace / Shatter modes do not: a first-time story scene can never be
skipped by accident. In "acta est fabula, plaudite" the game itself already
jumps over most of the intro in Rhythm Play, so no prompt shows there.

## What it can skip in the two songs

Times are song time at 100% speed (`tools/charts/chart_gaps.py` lists them
for any chart).

| "acta est fabula, plaudite" (all difficulties) | Saved |
|---|---|
| 2:29 → 3:11 | about 38 s |
| 4:55 → 6:05 | about 65 s |
| 6:53 → 8:11 | about 73 s |
| 10:32 → 11:06 | about 30 s |
| 11:53 → 12:12 | about 15 s |

| "SUPERNOVA ~Life Cycle of a Star~" (FINALE) | Saved |
|---|---|
| 0:00 → 0:53 | about 48 s |
| 2:02 → 2:12, 2:14 → 2:49, 2:49 → 3:05, 3:06 → 3:18 | about 55 s together |
| 4:28 → 5:17 | about 44 s |
| 6:21 → 7:34, then 7:34 → 8:05 (one note in between) | about 95 s together |
| 10:18 → 10:53 | about 31 s |
| 11:48 → 12:39 | about 47 s |

## Settings

At the top of `break_skip.gml` (real seconds; build and install again after a
change):

| Setting | Default | |
|---|---|---|
| `vsmod_break_skip_key`, `_key_name` | `vk_space`, `"SPACE"` | the key and its name in the prompt |
| `vsmod_break_skip_min_break` | 10 | shortest stretch without notes that can be skipped |
| `vsmod_break_skip_lead_in` | 0.6 | after the last note before the skip is offered |
| `vsmod_break_skip_clearance` | 2.5 | left before the next note after a skip |
| `vsmod_break_skip_min_saved` | 3 | the skip is offered while it would save at least this much |
| `vsmod_break_skip_fade_out`, `_fade_in` | 0.15, 0.6 | music fades around the skip |
| `vsmod_break_skip_dim` | 0.6 | how dark the screen gets during the skip (0 = not at all) |

If a lane or bumper key is bound to SPACE, pressing it during a break also
skips: pick another key here.

## How it works

The mod adds one script and three events; it edits none of the game's code, so
it cannot collide with another mod's edits.

- **Rhythm Play only.** A new End Step event on the song panel
  (`o_songselect_newconfirm`) wraps the panel's BEGIN SONG on its first frame,
  when the panel belongs to Rhythm Play, to mark the song it starts. The
  conductor (`cc`) takes the mark on its first Step if the play is a plain
  Rhythm Play one; a retry keeps it, any other start of a song drops it.
- **Finding the stretches.** On the conductor's first Step the note times of
  all seven lanes are sorted once, and the gaps of at least 10 seconds between
  one note's end (a hold's end) and the next note's start are kept.
- **The skip.** A new Step event on the conductor runs after its Begin Step,
  where the game reads the song time and runs the chart. During a skip it moves
  the song time a little further every frame, along
  `from + speed·t + (to − from − speed·D)·smootherstep(t / D)`: the run starts
  and ends at the song's normal speed, so nothing jumps. With the game's
  precise audio engine the time is moved in the engine (the conductor reads it
  from there); with GameMaker audio the conductor's own clock is moved and the
  music is put in place once, at the end. The game does the same kind of jump
  itself at the start of "acta est fabula, plaudite".
- **Drawing.** A new Draw GUI End event on the conductor draws the dimming and
  the prompt over the rest of the song screen.

## Files

| File | |
|---|---|
| `mod.json` | the patches: one script, three new events |
| `break_skip.gml` | all the logic (the global script `vsmod_break_skip`) and the settings |
| `panel_end_step.gml` | marks a song started from the Rhythm Play panel |
| `conductor_step.gml` | offers the skip, reads the key, runs the song forward |
| `conductor_draw_gui_end.gml` | the prompt and the dimming |
