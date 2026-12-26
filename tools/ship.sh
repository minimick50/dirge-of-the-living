#!/bin/bash
# Builds the game into build/windows, and into build/linux when ENGINE_LINUX is set. The data is the same for both. What it needs is in pack.sh, and the engines:
# ENGINE and ENGINE_LINUX are the trimmed engine for either system: compile them as in tools/engine, or reuse the programs from the newest builds.
set -e
cd "$(dirname "$0")"; ENGINE=${ENGINE:?set ENGINE to the trimmed engine}
E=$(mktemp); cp "$ENGINE" "$E"; L=$(mktemp); [ -z "$ENGINE_LINUX" ] || cp "$ENGINE_LINUX" "$L"; rm -rf ../build/windows ../build/linux
papers() { mkdir -p $1/licenses; cp ../README.md $1/README.txt; cp ../CHANGELOG.md $1/CHANGELOG.txt; cp ../licenses/*.txt $1/licenses/; }
B=../build/windows; papers $B; ./pack.sh Windows $B; mv "$E" $B/BringOutTheDead.exe; chmod 755 $B/BringOutTheDead.exe; ls -la $B
if [ -n "$ENGINE_LINUX" ]; then B=../build/linux; papers $B; cp ../build/windows/*.pck $B/; mv "$L" $B/BringOutTheDead.x86_64; chmod 755 $B/BringOutTheDead.x86_64; ls -la $B; fi
