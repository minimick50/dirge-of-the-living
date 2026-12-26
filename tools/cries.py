import sys, subprocess, numpy as np, soundfile as sf
sys.path.insert(0, "/home/user/necromancer/tools"); from kokoro_onnx import Kokoro
K = Kokoro("/opt/voice/kokoro.onnx", "/opt/voice/voices.bin"); A = "/home/user/necromancer/game/assets/audio/"
for n, t, v, sp, f in (("death_m", "Aaargh! Ugh.", "am_adam", 1.15, .96), ("death_f", "Aaah! Ah.", "bf_emma", 1.1, 1.0), ("hurt", "Ngh!", "bm_lewis", 1.1, .8)):
    a, sr = K.create(t, voice=v, speed=sp, lang="en-gb"); a = a / max(abs(a).max(), 1e-6) * .8; sf.write("/tmp/c.wav", a, sr); subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", "/tmp/c.wav", "-af", f"asetrate={int(sr*f)},aresample=44100,silenceremove=start_periods=1:start_threshold=-40dB", "-c:a", "libvorbis", "-q:a", "4", A + n + ".ogg"]); print(n, len(a) / sr)
