# Working on it

Small scripts used while building the game. Put this folder on the path. They expect the project at `$DIRGE` (default
`~/necromancer`) and keep their litter in `$DIRGE_TMP` (default `/tmp/dirge`).

- `gcheck` reads every script and says which do not compile.
- `gt NAME SECS test=...` runs one headless test in its own save folder. `gdbg` does the same with the debugger attached.
- `gsee 960x540 what=... out=...` takes pictures of the running game on a software renderer. See `game/tests/shots.gd`.
- `gpack`, then `gtc NAME SECS test=...`, runs a test on the trimmed engine with packaged data, which is what players get.
- `gdraw` says what a view costs to draw. `gship` makes the Windows build and checks it.

Needs Godot 4.8 on the path as `godot`, the engine built as in `tools/engine`, `xvfb`, and for new models a Python with `bpy`,
`numpy`, `scipy`, `numba` and `pillow`. When moving to a new machine, change the paths to the two Pythons and the engine at the top of
`gpack` and `gship`.
