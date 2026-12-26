#!/bin/bash
# pack.sh PRESET OUT [tests] : exports the game's data into OUT as BringOutTheDead.pck and BringOutTheDead2.pck, packed as small as it goes with nothing lost.
# Needs Godot 4.8 on the path as "godot", g++, and a Python with zstandard and Pillow (PY). ZSTD says how to find the zstd library.
set -e
T="$(cd "$(dirname "$0")" && pwd)"; OUT="$(mkdir -p "$2" && cd "$2" && pwd)"; BOD="$T/../build/bod"; PY=${PY:-python3}; cd "$T/../game"; mkdir -p "$BOD"; W=$(mktemp -d)
C="g++ -O2 -msse4.2 -mpopcnt -std=c++17 $T/engine/bod/bodtool.cpp"
for x in bodtool bodlearn; do if [ ! -e "$BOD/$x" ] || [ -n "$(find "$T/engine/bod" -newer "$BOD/$x")" ]; then $C $([ $x = bodlearn ] && echo -DBODTRAIN) -o "$BOD/$x" ${ZSTD:--lzstd} -lpthread & fi; done; wait
godot --headless --import --path . 2>&1 | grep -E "^ERROR|SCRIPT" || true
$PY "$T/repack.py" ".godot/imported/*.scn" "assets/chars/*.res"
$PY "$T/bodall.py" "$BOD/bodtool" "$BOD/bodlearn" "$W" "$BOD"
# the editor cannot read what follows, so it is only there for as long as the export takes
cp export_presets.cfg "$W/presets"; undo() { cp "$W/presets" export_presets.cfg; rm -f assets/tex/*.bc7 data/common.bod data/sound.bod; rm -rf "$W"; }; trap undo EXIT
LEAVE='assets/audio/*,assets/tex/*_a.webp,assets/tex/*_n.webp,assets/tex/*_m.webp,assets/tex/leaf.webp,assets/tex/needle*.webp'  # their packed selves go instead
sed -i "s#exclude_filter=\"tests/\*\"#exclude_filter=\"$([ -n "$3" ] || echo 'tests/*,')$LEAVE\"#" export_presets.cfg
cp "$BOD"/tex/*.bc7 assets/tex/; cp "$BOD/common.bod" "$BOD/sound.bod" data/
if [ -n "$3" ]; then godot --headless --path . --export-pack "$1" "$OUT/BringOutTheDead.pck" 2>&1 | grep -E "^ERROR|SCRIPT" || true
# this one draws, so that every shader ships ready-made; on a machine with no screen set SCREEN="xvfb-run -a"
else ${SCREEN:-} godot --path . --rendering-driver vulkan --audio-driver Dummy --export-release "$1" "$OUT/BringOutTheDead.exe" 2>&1 | grep -E "^ERROR|SCRIPT" || true; fi
$PY "$T/split.py" "$OUT/BringOutTheDead.pck" "$OUT/BringOutTheDead2.pck" "$BOD"
