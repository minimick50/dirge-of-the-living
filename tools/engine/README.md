# The trimmed engine

The game ships its own compile of Godot 4.8-stable, for Windows and for Linux, with everything this game never touches left out:
physics, navigation, networking, VR, video, 2D physics, baked lighting, unused file formats. Same renderer, same drivers
(Vulkan first, Direct3D 12 if that fails). About 64 MB in place of 105.

    git clone --depth 1 -b 4.8-stable https://github.com/godotengine/godot && cd godot
    cp ../custom.py . && patch -p1 < ../virtualprotect.patch && patch -p1 < ../audiograveyard.patch && patch -p1 < ../deadcalls.patch
    cp -r ../bod ../bod.cpp core/io/ && patch -p1 < ../bod.patch
    python misc/scripts/install_d3d12_sdk_windows.py
    scons platform=windows arch=x86_64 use_mingw=yes d3d12=yes lto=full

For Linux the last line is

    PATH=SDK/bin:$PATH scons platform=linuxbsd arch=x86_64 lto=full wayland=no

where SDK is `x86_64-godot-linux-gnu_sdk-buildroot` from https://github.com/godotengine/buildroot/releases, unpacked, with its `relocate-sdk.sh` run once.
That is the toolchain Godot's own builds are made with. It asks for glibc 2.28, so the game starts on systems from 2018 on. A compile with the tools of a
newer system starts only on systems as new as that one.

The result replaces the program Godot's exporter writes.
The first patch passes Windows a pointer it requires in one call. The second stops the sound mixer reading settings that were just freed,
which could crash the game when frames are very short. The third makes a script's call on something already freed do nothing,
as it does in the editor, where the stock release engine may crash.

## The packing

`bod/`, `bod.cpp` and `bod.patch` teach the engine one more way to unpack: compression mode 5, used for the models, the textures and the sound.
Mode 6 does the same for a model ahead of time, on another thread, and keeps the bytes until the main thread loads it (`src/ahead.gd`).
The loading itself stays on the main thread on purpose: this engine can lock up when several threads make meshes at once.
Nothing in it throws anything away. General packers see only bytes; this one knows what the bytes are:

- `bodpack.h` has the number coder, and meshes. It walks over each surface triangle by triangle and predicts every position, direction, texture
  coordinate and bone weight from its neighbours, so that only the surprise has to be stored. What can be worked out again (the order of the
  triangles, the simple mesh for shadows) is worked out again.
- `bodsound.h` takes Ogg Vorbis files apart into the encoder's own choices, stores those by what came before, and writes the same file again.
  Every one of the 978 voice files used to carry its own copy of the same 3 KB of settings.
- `bodtex.h` does the same with the blocks of a BC7 texture.
- `bodfile.h` is what the engine includes. `bodtool.cpp` is the packer, which unpacks everything it has packed and compares it, byte for byte, before it is kept.

`data/common.bod` is what all of them share: the body that sixty people have in common, and where the statistics start.
`../pack.sh` runs the whole thing. A build made by the plain Godot editor does not use any of it: the game finds no `common.bod`, and loads the original files.

A clone carries the right version stamp by itself. From a source archive, first write 6b1d9928daae3867beddb1110a99468b4b09cf34 into `.git/HEAD`,
or the engine ignores the shaders the editor baked.
It is also the `BringOutTheDead.exe` or `BringOutTheDead.x86_64` in the newest build, unchanged, so it can simply be reused.
