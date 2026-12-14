# Changelog

## 1.0.0 (2026-12-14)

First release.

- **Break Skip 1.0.0**: in Rhythm Play, SPACE skips a stretch of at least 10
  seconds without notes: the story scenes inside "acta est fabula, plaudite"
  and "SUPERNOVA ~Life Cycle of a Star~", and long intros and breaks in any
  song. The music fades, the song runs forward along an eased curve and lands
  2.5 seconds before the next note. No note is skipped, so scores and records
  are unchanged.
- Installers for Windows (`install-windows.bat`, `uninstall-windows.bat`) and
  for Linux and Steam Deck (`install.sh`). They keep the game's own `data.win`
  as `data.win.original`, and download UndertaleModTool's command-line tool
  0.9.2.0, checked by its SHA-256. If another mod (for example Song Speed) is
  installed, they say so and ask before replacing it.
- Made for vivid/stasis 6.2.2.2 (Steam) and 1.0.0 (offline release).
