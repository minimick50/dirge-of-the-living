"""Composes and renders the score with FluidSynth."""
import sys, subprocess, os
from multiprocessing import Pool
import numpy as np, soundfile as sf, mido
from scipy.signal import fftconvolve, butter, sosfilt
OUT = sys.argv[1]; SF2 = "/usr/share/sounds/sf2/FluidR3_GM.sf2"; SR = 44100
P = dict(str=48, slow=49, trem=44, pizz=45, choir=52, ooh=53, organ=19, bell=14, harp=46, cel=8, box=10, cello=42, vln=40, horn=60, tbn=57, tuba=58, timp=47, taiko=116, flute=73, oboe=68, clar=71, piano=0, pad=91, sweep=95, bass=43, brass=61, reed=20, dulc=15, viola=41)
MIN, MAJ, PHR, DOR, HARM = [0, 2, 3, 5, 7, 8, 10], [0, 2, 4, 5, 7, 9, 11], [0, 1, 3, 5, 7, 8, 10], [0, 2, 3, 5, 7, 9, 10], [0, 2, 3, 5, 7, 8, 11]
class Song:
    def __init__(s, bpm, root, scale, bars, beats=4): s.bpm, s.root, s.scale, s.bars, s.beats = bpm, root, scale, bars, beats; s.ev = []; s.ch = {}; s.r = np.random.default_rng(int(bpm * 7 + root))
    def deg(s, d, o=0): return s.root + 12 * (o + d // 7) + s.scale[d % 7]
    def n(s, ins, t, note, dur, vel=70, hum=.012):
        if ins not in s.ch: c = len(s.ch); s.ch[ins] = c + (c >= 9)
        t = max(0, t + s.r.normal() * hum); s.ev.append((t, s.ch[ins], int(note), max(.05, dur), int(np.clip(vel + s.r.normal() * 3, 1, 127))))
    def chord(s, ins, bar, d, dur=None, vel=60, o=0, voicing=(0, 2, 4), spread=0.0):
        for i, v in enumerate(voicing): s.n(ins, bar * s.beats + i * spread, s.deg(d + v, o), (dur or s.beats) * 1.02, vel)
    def line(s, ins, start, seq, o=0, vel=72, leg=1.0):
        t = start * s.beats
        for d, l in seq:
            if d is not None: s.n(ins, t, s.deg(d, o), l * leg, vel)
            t += l
        return t / s.beats
    def render(s, name, vol=None, wetness=.22, tail=5.0):
        m = mido.MidiFile(ticks_per_beat=480); tr = mido.MidiTrack(); m.tracks.append(tr); tr.append(mido.MetaMessage("set_tempo", tempo=int(6e7 / s.bpm))); E = []
        for ins, c in s.ch.items(): E += [(0, 0, mido.Message("program_change", channel=c, program=P[ins])), (0, 0, mido.Message("control_change", channel=c, control=7, value=(vol or {}).get(ins, 100))), (0, 0, mido.Message("control_change", channel=c, control=91, value=70)), (0, 0, mido.Message("control_change", channel=c, control=10, value=int(np.clip(64 + (c * 37 % 60) - 30, 20, 108))))]
        for t, c, k, d, v in s.ev: E += [(int(t * 480), 2, mido.Message("note_on", channel=c, note=int(np.clip(k, 0, 127)), velocity=v)), (int((t + d) * 480), 1, mido.Message("note_off", channel=c, note=int(np.clip(k, 0, 127))))]
        E.sort(key=lambda e: (e[0], e[1])); last = 0
        for t, _, msg in E: msg.time = t - last; last = t; tr.append(msg)
        f = f"/tmp/mus_{name}"; m.save(f + ".mid"); subprocess.run(["fluidsynth", "-ni", "-g", ".55", "-r", str(SR), "-F", f + ".wav", SF2, f + ".mid"], capture_output=True); x, _ = sf.read(f + ".wav"); L = int(s.bars * s.beats * 60 / s.bpm * SR); T = int(tail * SR); x = np.concatenate([x, np.zeros((max(0, L + T - len(x)), 2))])[:L + T]; r = np.random.default_rng(3); k = int(SR * 3.2); h = r.normal(size=(k, 2)) * np.exp(-np.arange(k) / SR * 2.0)[:, None]; h = sosfilt(butter(2, 3800, "low", fs=SR, output="sos"), h, axis=0); h /= np.sqrt((h ** 2).sum(0)); w = np.stack([fftconvolve(x[:, i], h[:, i])[: len(x)] for i in (0, 1)], 1); x = x * (1 - wetness * .5) + w * wetness; y = x[:L].copy(); tl = x[L:]; y[: len(tl)] += tl * np.linspace(1, 0, len(tl))[:, None] ** .5
        y = y - y.mean(0); y = y / max(np.sqrt((y ** 2).mean()), 1e-6) * .11; y = np.tanh(y * 1.15) / 1.15; sf.write(f + ".wav", y, SR); subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", f + ".wav", "-c:a", "libvorbis", "-q:a", "3.5", f"{OUT}/mus_{name}.ogg"]); os.remove(f + ".wav"); os.remove(f + ".mid")
DIRGE = [(0, 3), (2, 1), (1, 3), (-1, 1), (0, 4), (None, 4)]; DIRGE2 = [(4, 3), (5, 1), (4, 2), (2, 2), (3, 3), (1, 1), (0, 4)]
DAWN = [(0, 1.5), (4, .5), (5, 1), (4, 1), (7, 3), (6, 1), (5, 2), (4, 2), (2, 4)]; DAWN2 = [(4, 1.5), (5, .5), (7, 2), (8, 1), (7, 1), (5, 2), (6, 2), (4, 6), (None, 2)]
S = {}
def song(f): S[f.__name__] = f; return f
@song
def title():
    s = Song(54, 50, HARM, 24); pr = [0, 0, 5, 4, 0, 3, 4, 4, 0, 5, 3, 4, 0, 5, 3, 4, 5, 2, 3, 4, 0, 5, 4, 0]
    for b, d in enumerate(pr): s.chord("slow", b, d, vel=52, o=0); s.chord("choir", b, d, vel=58 if b >= 8 else 40, o=1, voicing=(0, 2, 4) if b < 16 else (0, 2, 4, 7)); s.n("bass", b * 4, s.deg(d, -2), 4, 74); s.n("organ", b * 4, s.deg(d, -1), 4.1, 44 if b >= 12 else 20); s.n("bell", b * 4, s.deg(d, 0), 4, 62 if b % 4 == 0 else 26)
    s.line("cello", 4, DIRGE + DIRGE2, 0, 84); s.line("vln", 12, DIRGE + DIRGE2, 1, 78); s.line("horn", 20, [(0, 3), (2, 1), (1, 2), (-1, 2), (0, 8)], 0, 80)
    for b in range(12, 24): s.n("timp", b * 4, s.deg(pr[b], -2), 2, 60); s.n("timp", b * 4 + 3.5, s.deg(pr[b], -2), .5, 48)
    s.render("title")
@song
def moor():
    s = Song(50, 50, MIN, 20); pr = [0, 5, 0, 3, 0, 5, 2, 4, 0, 6, 5, 4, 0, 3, 5, 4, 0, 5, 4, 0]
    for b, d in enumerate(pr): s.chord("slow", b, d, vel=38, voicing=(0, 4, 9)); s.n("bass", b * 4, s.deg(d, -2), 4, 50); [s.n("harp", b * 4 + i * .5, s.deg(d + v, 1), 2, 40 + 6 * (i == 0)) for i, v in enumerate((0, 4, 7, 9, 11, 9, 7, 4)) if (b % 4 != 3)]
    s.line("oboe", 4, DIRGE, 1, 60); s.line("clar", 9, DIRGE2, 0, 58); s.line("oboe", 14, [(4, 2), (3, 1), (2, 1), (1, 3), (2, 1), (0, 6)], 1, 56); [s.n("bell", b * 4, s.deg(0, 0), 6, 34) for b in (0, 8, 16)]; s.render("moor")
@song
def harrow():
    s = Song(72, 55, MAJ, 24, 3); pr = [0, 4, 5, 3, 0, 4, 3, 3, 5, 2, 3, 0, 3, 0, 4, 4, 0, 4, 5, 3, 1, 4, 0, 0]
    for b, d in enumerate(pr): s.chord("slow", b, d, vel=42); s.n("bass", b * 3, s.deg(d, -2), 3, 46); [s.n("harp", b * 3 + i * .5, s.deg(d + v, 0), 1.6, 50) for i, v in enumerate((0, 4, 7, 9, 7, 4))]; s.n("dulc", b * 3, s.deg(d, 1), 2, 40)
    s.line("flute", 2, [(4, 1), (5, .5), (4, .5), (2, 1), (4, 2), (1, 1), (2, 1), (3, 1), (2, 1), (0, 3)], 1, 72); s.line("vln", 8, [(7, 2), (6, 1), (4, 2), (5, 1), (3, 1), (4, 1), (5, 1), (4, 3), (3, 2), (2, 1), (4, 3), (1, 6)], 0, 66); s.line("flute", 16, [(4, 1), (5, .5), (7, .5), (8, 1), (7, 2), (5, 1), (4, 1), (2, 1), (3, 1), (1, 2), (2, 1), (0, 6)], 1, 72); s.render("harrow")
@song
def pine():
    s = Song(84, 48, PHR, 24); pr = [0, 0, 1, 0, 0, 0, 3, 1, 0, 0, 5, 1, 0, 6, 1, 0, 0, 0, 1, 1, 3, 1, 0, 0]
    for b, d in enumerate(pr):
        s.chord("trem", b, d, vel=26, o=0, voicing=(0, 4)); s.n("bass", b * 4, s.deg(d, -2), 4, 52); [s.n("pizz", b * 4 + i * .5, s.deg(d + v, 0), .4, 46 + 12 * (i in (0, 3, 6))) for i, v in enumerate((0, 4, 2, 7, 4, 2, 5, 4)) if (i + b) % 5]
        if b % 2 == 0: s.n("taiko", b * 4, 40, 1, 62); s.n("taiko", b * 4 + 2.5, 43, 1, 40)
    s.line("clar", 4, [(0, 1.5), (1, .5), (0, 1), (-2, 1), (0, 4), (3, 1.5), (4, .5), (3, 1), (1, 1), (0, 4)], 0, 66); s.line("flute", 13, [(7, 3), (8, 1), (7, 4), (4, 2), (5, 2), (4, 4)], 0, 48); s.line("cello", 17, DIRGE, 0, 66); s.render("pine")
@song
def frost():
    s = Song(60, 52, MIN, 20); pr = [0, 5, 2, 6, 0, 5, 3, 4, 5, 6, 0, 0, 3, 5, 6, 4, 0, 5, 6, 0]
    for b, d in enumerate(pr): s.chord("ooh", b, d, vel=46, o=1); s.chord("slow", b, d, vel=40, o=0, voicing=(0, 4, 7)); s.n("bass", b * 4, s.deg(d, -2), 4, 50); [s.n("cel", b * 4 + i * .5, s.deg(d + v, 2), 1.4, 44 + 10 * (i % 4 == 0)) for i, v in enumerate((0, 4, 7, 4, 9, 7, 4, 2)) if s.r.random() < .8]
    s.line("vln", 4, [(4, 3), (5, 1), (6, 2), (4, 2), (7, 4), (6, 2), (4, 2)], 1, 62); s.line("horn", 10, DAWN, 0, 62); s.line("vln", 15, DIRGE2, 1, 60); s.render("frost")
@song
def dawn():
    s = Song(76, 50, MAJ, 24); pr = [0, 3, 0, 4, 5, 3, 4, 4, 0, 3, 0, 4, 5, 1, 4, 0, 3, 4, 5, 2, 3, 0, 4, 0]
    for b, d in enumerate(pr):
        s.chord("str", b, d, vel=50, voicing=(0, 2, 4, 7)); s.chord("choir", b, d, vel=52, o=1); s.n("tuba", b * 4, s.deg(d, -2), 3.8, 60); s.n("timp", b * 4, s.deg(d, -2), 1, 56); s.n("timp", b * 4 + 3, s.deg(d, -2), .5, 40); [s.n("harp", b * 4 + i * .5, s.deg(d + v, 0), 1.4, 44) for i, v in enumerate((0, 2, 4, 7, 9, 7, 4, 2))]
    s.line("horn", 0, DAWN + DAWN2, 0, 86); s.line("brass", 8, DAWN + DAWN2, 0, 72); s.line("vln", 8, DAWN + DAWN2, 1, 72); s.line("horn", 16, [(7, 3), (8, 1), (9, 2), (8, 2), (7, 3), (5, 1), (4, 4), (5, 2), (7, 2), (4, 4), (0, 8)], 0, 84); s.render("dawn")
@song
def ash():
    s = Song(58, 45, PHR, 20); pr = [0, 0, 1, 0, 0, 3, 1, 0, 5, 5, 1, 0, 0, 6, 1, 1, 0, 0, 1, 0]
    for b, d in enumerate(pr): s.chord("tbn", b, d, vel=44, o=-1, voicing=(0, 4)); s.chord("choir", b, d, vel=40, o=0, voicing=(0, 4, 7)); s.n("bass", b * 4, s.deg(d, -1), 4, 62); s.n("taiko", b * 4, 36, 1, 80); s.n("taiko", b * 4 + 1.5, 38, 1, 46); s.n("taiko", b * 4 + 3, 36, 1, 58)
    s.line("cello", 3, DIRGE + DIRGE2, 0, 80); s.line("horn", 12, DIRGE, 0, 70); s.render("ash")
@song
def dead():
    s = Song(46, 49, HARM, 18); pr = [0, 0, 5, 5, 0, 0, 3, 4, 0, 5, 1, 4, 0, 0, 5, 4, 0, 0]
    for b, d in enumerate(pr): s.chord("pad", b, d, vel=46, o=0, voicing=(0, 4)); s.chord("choir", b, d, vel=36, o=0); s.n("bass", b * 4, s.deg(d, -2), 4, 60); s.n("organ", b * 4, s.deg(0, -2), 4, 26)
    s.line("box", 2, DIRGE, 2, 64); s.line("box", 6, DIRGE2, 2, 60); s.line("box", 11, [(4, 1), (2, 1), (0, 2), (-1, 4), (2, 1), (1, 1), (0, 2), (0, 4)], 2, 62); [s.n("bell", b * 4 + 2, s.deg(0, 0), 5, 36) for b in range(0, 18, 3)]; s.line("ooh", 12, DIRGE, 1, 56); s.render("dead", wetness=.34)
def drums(s, b, big=False):
    for i, v in enumerate((100, 0, 60, 78, 0, 88, 60, 70)):
        if v: s.n("taiko", b * 4 + i * .5, 36 if i in (0, 5) else 41, .8, v)
    if big: s.n("timp", b * 4, s.deg(0, -2), 1, 92); s.n("timp", b * 4 + 2.5, s.deg(4, -2), .6, 80); [s.n("taiko", b * 4 + 3 + i * .25, 45, .3, 66 + i * 8) for i in range(4) if b % 4 == 3]
@song
def battle():
    s = Song(128, 50, HARM, 32); pr = [0, 0, 5, 4, 0, 0, 3, 4] * 2 + [5, 5, 3, 3, 4, 4, 0, 0] + [0, 5, 3, 4, 0, 5, 4, 0]
    for b, d in enumerate(pr):
        drums(s, b, b >= 8); [s.n("str", b * 4 + i * .5, s.deg(d + v, 0), .34, 78 + 14 * (i in (0, 3, 6))) for i, v in enumerate((0, 0, 4, 0, 2, 0, 4, 5))]; [s.n("cello", b * 4 + i * .5, s.deg(d, -1), .34, 84) for i in range(8)]; s.n("bass", b * 4, s.deg(d, -2), 3.8, 88); s.chord("choir", b, d, vel=66 if b >= 16 else 38, o=1)
        if b % 2 == 0: s.chord("tbn", b, d, 1.2, 84, -1, (0, 4, 7))
    s.line("horn", 8, DIRGE + DIRGE2, 0, 98); s.line("brass", 16, [(4, 2), (5, 2), (7, 4), (5, 2), (4, 2), (3, 4), (4, 3), (6, 1), (8, 4), (7, 8)], 0, 92); s.line("vln", 24, DIRGE + DIRGE2, 1, 92); s.render("battle", wetness=.15)
@song
def boss():
    s = Song(140, 48, HARM, 40); pr = [0, 0, 1, 0, 0, 0, 5, 4] + [0, 5, 3, 4] * 2 + [5, 6, 0, 0, 3, 4, 0, 4] + [0, 0, 1, 1, 3, 3, 4, 4] + [0, 5, 3, 4, 0, 1, 4, 0]
    for b, d in enumerate(pr):
        drums(s, b, True); [s.n("str", b * 4 + i * .5, s.deg(d + v, 0), .32, 82 + 16 * (i in (0, 3, 6))) for i, v in enumerate((0, 7, 4, 7, 0, 7, 5, 4))]; [s.n("cello", b * 4 + i * .5, s.deg(d, -1), .32, 90) for i in range(8)]; s.chord("organ", b, d, vel=62 if b >= 8 else 40, o=0, voicing=(0, 2, 4, 7)); s.chord("choir", b, d, vel=82 if b >= 8 else 60, o=1, voicing=(0, 2, 4)); s.n("tuba", b * 4, s.deg(d, -2), 3.6, 90)
        if b % 2 == 0: s.chord("brass", b, d, .8, 92, 0); s.chord("brass", b + .375, d, .4, 84, 0)
    s.line("brass", 8, DIRGE + DIRGE2, 0, 100); s.line("horn", 8, DIRGE + DIRGE2, 0, 104); s.line("vln", 16, [(7, 3), (8, 1), (9, 4), (8, 2), (7, 2), (4, 4), (5, 3), (6, 1), (7, 4), (4, 8)], 1, 96); s.line("horn", 32, DIRGE + DIRGE2, 0, 104); s.line("bell", 32, DIRGE, 0, 90); s.render("boss", wetness=.15)
@song
def late():
    s = Song(156, 47, HARM, 40); pr = [0, 0, 5, 4, 0, 0, 1, 4] + [0, 3, 5, 4, 0, 1, 4, 4] + [5, 5, 3, 3, 1, 1, 4, 4] + [0, 5, 3, 4, 0, 5, 1, 4] + [0, 0, 1, 1, 5, 3, 4, 4]
    for b, d in enumerate(pr):
        drums(s, b, True); [s.n("str", b * 4 + i * .5, s.deg(d + v, 0), .3, 88 + 16 * (i in (0, 3, 6))) for i, v in enumerate((0, 4, 7, 4, 8, 7, 4, 2))]; [s.n("cello", b * 4 + i * .5, s.deg(d + (4 if i in (3, 6) else 0), -1), .3, 94) for i in range(8)]; s.chord("choir", b, d, vel=92, o=1, voicing=(0, 2, 4, 7)); s.chord("organ", b, d, vel=66, o=0); s.n("tuba", b * 4, s.deg(d, -2), 1.8, 96); s.n("tuba", b * 4 + 2, s.deg(d, -2), 1.8, 92)
        for q in (0, 1.5, 3): s.chord("brass", b + q / 4, d, .4, 96, 0)
    s.line("horn", 0, DIRGE + DIRGE2, 1, 108); s.line("brass", 8, [(7, 1), (8, 1), (9, 2), (8, 1), (7, 1), (4, 2), (5, 2), (4, 1), (3, 1), (4, 4), (7, 1), (9, 1), (11, 2), (9, 1), (8, 1), (7, 2), (8, 4), (7, 4)], 0, 102); s.line("vln", 16, DIRGE + DIRGE2, 2, 100); s.line("horn", 24, DAWN + DAWN2, 0, 104); s.line("bell", 24, DIRGE + DIRGE2, 0, 92); s.line("vln", 32, DIRGE + DIRGE2, 2, 104); s.render("late", wetness=.14)
@song
def final():
    s = Song(132, 50, MIN, 40); pr = [0, 5, 2, 6, 0, 5, 3, 4] + [5, 6, 0, 0, 5, 6, 0, 4] + [0, 5, 2, 6, 3, 0, 4, 4] + [5, 2, 6, 0, 5, 2, 3, 4] + [0, 5, 2, 6, 0, 5, 4, 0]
    for b, d in enumerate(pr):
        drums(s, b, True); [s.n("str", b * 4 + i * .5, s.deg(d + v, 0), .4, 80 + 14 * (i % 4 == 0)) for i, v in enumerate((0, 4, 7, 4, 9, 7, 4, 2))]; [s.n("cello", b * 4 + i * .5, s.deg(d, -1), .34, 86) for i in range(8)]; s.chord("choir", b, d, vel=84, o=1, voicing=(0, 2, 4, 7)); s.n("tuba", b * 4, s.deg(d, -2), 3.7, 88); s.chord("organ", b, d, vel=44)
    s.line("horn", 0, DAWN + DAWN2, 0, 100); s.line("brass", 8, DAWN + DAWN2, 0, 90); s.line("vln", 16, DAWN + DAWN2, 1, 94); s.line("horn", 24, DIRGE + DIRGE2, 0, 104); s.line("brass", 32, DAWN + DAWN2, 0, 98); s.line("vln", 32, DAWN + DAWN2, 1, 98); s.render("final", wetness=.18)
@song
def under():
    s = Song(40, 36, PHR, 16); pr = [0, 0, 1, 0, 0, 5, 1, 1, 0, 0, 3, 1, 0, 6, 1, 0]
    for b, d in enumerate(pr):
        s.n("bass", b * 4, s.deg(d, -1), 4, 62); s.chord("choir", b, d, vel=30, o=1, voicing=(0, 4)); s.n("organ", b * 4, s.deg(0, -1), 4, 30)
        if b % 2: s.n("bell", b * 4 + 1.5, s.deg(d + 4, 2), 6, 30)
        if b % 4 == 3: s.n("timp", b * 4 + 2, s.deg(0, 0), 2, 48); s.n("timp", b * 4 + 2.75, s.deg(0, 0), 2, 38)
    s.line("cello", 3, [(0, 3), (1, 1), (0, 4), (None, 4), (-2, 3), (-1, 1), (0, 6)], 1, 58); s.line("box", 9, DIRGE, 3, 40); s.line("ooh", 10, [(4, 4), (3, 4), (1, 4), (0, 8)], 2, 48); s.render("under", wetness=.46)
@song
def sad():
    s = Song(56, 50, MIN, 16); pr = [0, 5, 2, 6, 3, 0, 4, 4, 0, 5, 2, 6, 3, 4, 0, 0]
    for b, d in enumerate(pr): s.chord("slow", b, d, vel=40 if b >= 4 else 24); s.n("bass", b * 4, s.deg(d, -2), 4, 40); [s.n("piano", b * 4 + i, s.deg(d + v, 0), 2, 46) for i, v in enumerate((0, 4, 7, 9))]
    s.line("cello", 1, [(4, 2), (3, 1), (2, 1), (4, 3), (6, 1), (5, 2), (4, 2), (2, 4)], 0, 74); s.line("vln", 8, DAWN + [(4, 2), (3, 2), (2, 4), (1, 4), (0, 6)], 1, 68); s.render("sad")
@song
def dread():
    s = Song(48, 45, PHR, 12)
    for b, d in enumerate([0, 0, 1, 1, 0, 0, 5, 5, 1, 1, 0, 0]): s.chord("trem", b, d, vel=34, o=0, voicing=(0, 1, 4)); s.chord("choir", b, d, vel=44, o=0, voicing=(0, 4)); s.n("bass", b * 4, s.deg(d, -1), 4, 66); s.n("bell", b * 4, s.deg(0, 0), 5, 48 if b % 2 == 0 else 0); s.n("timp", b * 4 + 2, s.deg(0, -1), 2, 38)
    s.render("dread", wetness=.32)
@song
def ending():
    s = Song(50, 50, MIN, 24); pr = [0, 5, 2, 6, 0, 5, 3, 4, 0, 5, 2, 6, 3, 4, 5, 6, 0, 5, 2, 6, 3, 4, 0, 0]
    for b, d in enumerate(pr): s.chord("slow", b, d, vel=52); s.chord("choir", b, d, vel=30 + b * 2, o=1); s.n("bass", b * 4, s.deg(d, -2), 4, 60); s.n("organ", b * 4, s.deg(d, -1), 4, 20 + b); s.n("bell", b * 4, s.deg(d, 0), 5, 50 if b % 4 == 0 else 0); [s.n("piano", b * 4 + i, s.deg(d + v, 1), 2, 44) for i, v in enumerate((0, 4, 7, 4)) if b < 12]
    s.line("cello", 2, DIRGE + DIRGE2, 0, 78); s.line("vln", 10, DAWN + DAWN2, 1, 74); s.line("horn", 18, DIRGE + [(0, 8)], 0, 84); s.line("box", 21, [(0, 1.5), (4, .5), (5, 1), (4, 1), (7, 4)], 2, 70); s.render("ending", wetness=.3)
@song
def sea():
    """a rowing song, for people who no longer need to breathe between the lines"""
    s = Song(66, 45, DOR, 24, 3); pr = [0, 0, 3, 0, 0, 4, 0, 0, 2, 2, 3, 0, 6, 4, 0, 0, 0, 3, 5, 4, 2, 6, 0, 0]
    for b, d in enumerate(pr):
        t = b * 3; s.n("bass", t, s.deg(d, -1), 2.8, 78); s.n("cello", t, s.deg(d, 0), 2.9, 58); s.chord("reed", b, d, vel=34 if b < 8 else 44, o=1); s.n("taiko", t, 45, 1, 60); s.n("taiko", t + 2, 45, .6, 36)
        if b >= 8: s.chord("ooh", b, d, vel=54, o=1, voicing=(0, 4, 7))
        if b % 4 == 3: s.n("bell", t + 1, s.deg(0, 1), 4, 34)
    V = [(4, 1), (4, .5), (3, .5), (2, 1), (0, 1.5), (-1, .5), (0, 1), (3, 1), (4, 1), (5, 1), (4, 3), (4, 1), (4, .5), (3, .5), (2, 1), (4, 1.5), (3, .5), (1, 1), (0, 6)]
    s.line("vln", 0, V, 1, 70); s.line("vln", 16, V, 1, 82); s.line("choir", 8, [(6, 2), (5, 1), (4, 3), (5, 2), (3, 1), (4, 3), (8, 2), (7, 1), (6, 2), (4, 1), (2, 3), (0, 3)], 1, 78); s.line("horn", 16, V, 0, 58); s.render("sea", wetness=.3)
@song
def lamp():
    """what somebody hums when they have been awake for a very long time and do not mind"""
    s = Song(58, 53, MAJ, 24, 3); pr = [0, 5, 3, 4, 0, 2, 3, 4, 5, 2, 3, 0, 1, 4, 0, 0, 5, 2, 3, 0, 1, 4, 0, 0]
    M = [(4, 1), (2, 1), (4, 1), (7, 2), (4, 1), (5, 1), (4, 1), (2, 1), (1, 3), (2, 1), (4, 1), (2, 1), (4, 2), (2, 1), (3, 1), (2, 1), (0, 1), (1, 3)]; E = [(7, 1), (6, 1), (4, 1), (6, 2), (2, 1), (5, 1), (4, 1), (3, 1), (4, 3), (3, 1), (2, 1), (1, 1), (4, 2), (1, 1), (0, 6)]
    for b, d in enumerate(pr): [s.n("harp", b * 3 + i, s.deg(d + v, 0), 2.4, 44) for i, v in enumerate((0, 4, 7))]; s.chord("slow", b, d, vel=26 if b < 8 else 36, o=0); s.n("bass", b * 3, s.deg(d, -2), 3, 34)
    s.line("box", 0, M, 2, 62); s.line("box", 8, E, 2, 64); s.line("box", 16, E, 2, 58); s.line("cello", 8, [(0, 3), (2, 3), (3, 3), (0, 3), (1, 3), (4, 3), (0, 6)], 0, 56); s.line("ooh", 16, E, 1, 46); s.render("lamp", wetness=.36)
@song
def fair():
    """they have been practising"""
    s = Song(116, 50, DOR, 16, 6); pr = [0, 0, 6, 0, 0, 0, 6, 0] + [2, 2, 6, 6, 0, 0, 6, 0]
    A = [(0, 1), (2, 1), (4, 1), (4, 1.5), (3, .5), (2, 1), (3, 1), (1, 1), (6, 1), (3, 2), (2, 1), (0, 1), (2, 1), (4, 1), (7, 1.5), (6, .5), (4, 1), (3, 1), (1, 1), (-1, 1), (0, 3)]; B = [(4, 1), (6, 1), (8, 1), (8, 1.5), (7, .5), (6, 1), (5, 1), (3, 1), (1, 1), (5, 2), (4, 1), (4, 1), (2, 1), (4, 1), (7, 1.5), (6, .5), (4, 1), (3, 1), (1, 1), (-1, 1), (0, 3)]
    for b, d in enumerate(pr):
        for i in (0, 3): s.n("cello", b * 6 + i, s.deg(d + (4 if i else 0), -1), 1.4, 66); [s.n("dulc", b * 6 + i + k, s.deg(d + v, 0), .9, 46) for k, v in ((1, 2), (2, 4))]; s.n("taiko", b * 6 + i, 50, .6, 52 if i == 0 else 34)
        if b % 2: s.n("taiko", b * 6 + 5, 57, .4, 36)
    s.line("flute", 0, A + A, 1, 78, .9); s.line("vln", 8, B + B, 1, 72, .85); s.line("clar", 8, [(0, 6), (4, 6), (3, 6), (2, 6), (0, 6), (4, 6), (1, 6), (0, 6)], 0, 48)
    s.render("fair", wetness=.16)
@song
def hymn():
    """the evening service: four parts and an organ, plain as bread"""
    s = Song(66, 50, MAJ, 16, 4); pr = [0, 4, 5, 3, 0, 3, 1, 4, 0, 5, 3, 4, 2, 5, 3, 0]; T_ = [(4, 1), (4, 1), (2, 1), (4, 1), (5, 2), (4, 2), (7, 1), (6, 1), (5, 1), (4, 1), (3, 2), (1, 2), (4, 1), (5, 1), (6, 1), (7, 1), (8, 2), (7, 2), (6, 1), (5, 1), (4, 1), (5, 1), (4, 4), (4, 1), (4, 1), (2, 1), (4, 1), (5, 2), (7, 2), (9, 1), (8, 1), (7, 1), (5, 1), (6, 2), (4, 2), (8, 1), (7, 1), (6, 1), (7, 1), (9, 2), (7, 2), (5, 1), (7, 1), (6, 1), (4, 1), (7, 4)]
    s.line("choir", 0, T_, 1, 92, .97); s.line("ooh", 0, T_, 1, 70, .97)
    for b, d in enumerate(pr): s.chord("choir", b, d, vel=66, voicing=(0, 2, 4)); s.n("choir", b * 4, s.deg(d, -1), 4, 72); s.chord("organ", b, d, vel=40, voicing=(0, 4, 7)); s.n("organ", b * 4, s.deg(d, -2), 4.05, 58); s.n("bell", b * 4, s.deg(0, 0), 5, 26) if b % 4 == 0 else None
    s.render("hymn", dict(ooh=80, organ=84), .38)
@song
def softly():
    """one old voice, and nobody else left to sing it with"""
    s = Song(54, 50, MAJ, 8, 4); T_ = [(4, 1), (4, 1), (2, 1), (4, 1), (5, 2), (4, 2), (7, 1), (6, 1), (5, 1), (4, 1), (3, 2), (1, 2), (4, 1), (5, 1), (6, 1), (7, 1), (8, 2), (7, 2), (6, 1), (5, 1), (4, 1), (5, 1), (4, 3), (None, 1)]
    s.line("ooh", 0, T_, 1, 74, .96)
    for b, d in enumerate([0, 4, 5, 3, 0, 3, 1, 4]): s.n("slow", b * 4, s.deg(d, -1), 4, 30); s.n("slow", b * 4, s.deg(d + 4, -1), 4, 24)
    s.render("softly", None, .5)
@song
def stacks():
    """a clock, and somebody trying not to be heard over it"""
    s = Song(60, 45, HARM, 16); pr = [0, 0, 3, 0, 5, 3, 1, 4, 0, 0, 3, 0, 5, 1, 4, 0]
    for b, d in enumerate(pr):
        for k in range(4): s.n("pizz", b * 4 + k, s.deg(d if k % 2 == 0 else d + 4, 0), .3, 34 if k else 44, .004)
        s.n("bass", b * 4, s.deg(d, -1), 3.8, 38); s.chord("slow", b, d, vel=20, o=1, voicing=(0, 4))
        if b % 2: s.n("cel", b * 4 + 2.5, s.deg(d + 9, 1), 1.5, 34); s.n("cel", b * 4 + 3, s.deg(d + 7, 1), 2, 30)
    s.line("clar", 2, [(4, 3), (5, 1), (4, 2), (2, 2), (3, 3), (1, 1), (0, 4)], 1, 40); s.line("box", 6, [(7, 1.5), (6, .5), (7, 1), (9, 1), (8, 4), (None, 4), (7, 1), (5, 1), (4, 2), (2, 4)], 2, 34); s.line("clar", 10, [(0, 3), (2, 1), (1, 3), (-1, 1), (0, 4), (None, 2), (4, 2), (3, 4), (2, 6)], 1, 38); s.render("stacks", dict(pizz=80, slow=60), .34)
@song
def tallow():
    """a cart, a long way off, and a bell for each house"""
    s = Song(52, 47, PHR, 24); pr = [0, 0, 5, 5, 3, 3, 1, 1, 0, 0, 5, 3, 1, 1, 4, 0, 0, 5, 3, 1, 5, 4, 1, 0]
    for b, d in enumerate(pr):
        s.n("bass", b * 4, s.deg(d, -1), 3.6, 50); s.chord("slow", b, d, vel=26 + (b % 8) * 2, o=0, voicing=(0, 2, 4)); s.n("bell", b * 4, s.deg(4 if b % 2 else 0, 1), 5, 34 if b % 4 != 3 else 0)
        for k in (1.0, 1.5, 3.0): s.n("pizz", b * 4 + k, s.deg(d + (4 if k == 3.0 else 0), 0), .3, 30, .01)
        if b % 8 == 7: s.n("timp", b * 4 + 2, s.deg(0, -1), 2, 40); s.n("timp", b * 4 + 3, s.deg(0, -1), 1, 34)
        if b >= 12: s.chord("choir", b, d, vel=28, o=1, voicing=(0, 4))
    s.line("clar", 2, [(4, 2), (5, 1), (4, 1), (3, 3), (1, 1), (2, 2), (1, 2), (0, 4)], 1, 54); s.line("oboe", 8, [(7, 3), (8, 1), (7, 2), (5, 2), (4, 3), (3, 1), (4, 4)], 1, 46); s.line("cello", 12, [(0, 2), (1, 1), (0, 1), (-2, 4), (0, 2), (3, 2), (1, 4)], 1, 64)
    s.line("vln", 16, [(4, 3), (5, 1), (7, 4), (8, 2), (7, 2), (5, 4), (4, 6)], 1, 56); s.line("box", 21, [(4, 1), (3, 1), (1, 2), (0, 4)], 2, 40); s.render("tallow", wetness=.38)
@song
def village():
    """a fine morning, and somebody new saying good day. It is in the wrong mode for it by one note, and nobody has noticed"""
    s = Song(76, 55, MAJ, 32); pr = [0, 0, 3, 0, 5, 3, 4, 4, 0, 0, 3, 0, 5, 4, 0, 0, 3, 3, 0, 0, 5, 5, 4, 4, 0, 0, 3, 0, 5, 4, 0, 0]
    for b, d in enumerate(pr):
        for k, v in enumerate((0, 2, 4, 2)): s.n("harp", b * 4 + k, s.deg(d + v, 0), 1.6, 40 + 6 * (k == 0), .02)
        s.n("bass", b * 4, s.deg(d, -2), 3.4, 46)
        if b % 2 == 0: s.n("pizz", b * 4 + 2, s.deg(d + 4, -1), .4, 38)
        if b >= 8: s.chord("slow", b, d, vel=30, o=0)
        if b >= 24: s.chord("choir", b, d, vel=24, o=0, voicing=(0, 4))
    A = [(4, 1.5), (5, .5), (7, 1), (4, 1), (2, 2), (None, 2), (3, 1.5), (4, .5), (5, 1), (3, 1), (4, 3), (None, 1)]; B = [(7, 1.5), (8, .5), (9, 1), (7, 1), (5, 2), (7, 2), (4, 1.5), (5, .5), (4, 1), (2, 1), (1, 3), (None, 1)]
    s.line("flute", 2, A, 1, 58); s.line("clar", 8, A, 1, 50); s.line("flute", 12, B, 1, 56); s.line("vln", 16, B, 1, 54); s.line("oboe", 20, A, 1, 48); s.line("flute", 24, A, 1, 54); s.line("vln", 24, [(2, 4), (0, 4), (0, 4), (2, 4)], 1, 36)
    s.n("cello", 28 * 4, s.deg(5, -1) - 1, 6, 46); s.line("clar", 28, [(4, 2), (3, 2), (2, 2), (1, 2), (0, 6)], 1, 46); s.render("village", dict(harp=88, flute=80), .3)
@song
def dance():
    """the one about the goose"""
    s = Song(132, 57, DOR, 32); pr = [0, 0, 6, 6, 0, 0, 4, 0] * 4; r = np.random.default_rng(5)
    G1 = [(4, .5), (4, .5), (7, .5), (6, .5), (4, 1), (2, 1), (3, .5), (3, .5), (5, .5), (4, .5), (3, 1), (1, 1), (4, .5), (4, .5), (7, .5), (8, .5), (9, 1), (7, 1), (8, .5), (7, .5), (6, .5), (4, .5), (4, 2)]
    G2 = [(9, .5), (8, .5), (7, .5), (9, .5), (11, 1), (9, 1), (8, .5), (7, .5), (6, .5), (8, .5), (10, 1), (8, 1), (9, .5), (8, .5), (7, .5), (6, .5), (4, .5), (6, .5), (7, 1), (6, .5), (4, .5), (3, .5), (1, .5), (0, 2)]
    for b, d in enumerate(pr):
        for k in range(4): s.n("pizz", b * 4 + k, s.deg(d + (0 if k % 2 == 0 else 2), -1), .4, 62 if k % 2 == 0 else 48); s.n("harp", b * 4 + k + .5, s.deg(d + 4, 0), .4, 40)
        s.n("bass", b * 4, s.deg(d, -2), 1.5, 64); s.n("bass", b * 4 + 2, s.deg(d + 4, -2), 1.2, 54); s.n("taiko", b * 4, 48, .4, 44); s.n("taiko", b * 4 + 2, 52, .3, 34); s.n("taiko", b * 4 + 3.5, 55, .3, 28)
        if b >= 16: s.chord("slow", b, d, vel=30, o=0)
    for b, m in ((0, G1), (4, G1), (8, G2), (12, G1), (16, G2), (20, G2), (24, G1), (28, G1)): s.line("vln", b, m, 0, 82, .85)
    s.line("flute", 12, G1, 1, 48, .8); s.line("flute", 20, G2, 0, 50, .8); s.line("clar", 24, G1, 0, 50, .8); s.render("dance", dict(vln=96, pizz=80), .22)
@song
def wyrm():
    """up, and out over all of it. She remembers this part"""
    s = Song(92, 50, DOR, 32, 6); pr = [0, 0, 6, 3, 0, 0, 3, 4, 0, 6, 5, 3, 0, 6, 3, 4, 2, 6, 5, 3, 2, 6, 3, 4, 0, 6, 5, 3, 0, 3, 6, 0]
    for b, d in enumerate(pr):
        for k, v in enumerate((0, 4, 7, 9, 7, 4)): s.n("harp", b * 6 + k, s.deg(d + v, -1), 1.1, 50 + 12 * (k == 0) + (6 if b >= 16 else 0), .02)
        s.n("bass", b * 6, s.deg(d, -2), 5.4, 62)
        if b >= 4: s.chord("slow", b, d, vel=44 + min(b, 20), o=0)
        if b >= 8: s.n("taiko", b * 6, 43, 1.0, 74); s.n("taiko", b * 6 + 3, 48, .6, 48); s.n("taiko", b * 6 + 5, 50, .4, 36)
        if b >= 16: s.chord("choir", b, d, vel=46, o=0, voicing=(0, 4, 7)); s.n("timp", b * 6, s.deg(d, -2), 2, 66)
    A = [(4, 3), (7, 2), (8, 1), (9, 4), (8, 1), (7, 1), (6, 3), (8, 2), (6, 1), (5, 6), (4, 3), (7, 2), (8, 1), (9, 3), (11, 3), (10, 2), (9, 1), (8, 2), (7, 1), (8, 6)]
    B = [(9, 3), (11, 2), (9, 1), (8, 3), (6, 3), (7, 3), (9, 2), (7, 1), (5, 6), (9, 3), (11, 2), (13, 1), (12, 3), (11, 3), (10, 2), (9, 1), (8, 2), (7, 1), (8, 6)]
    s.line("horn", 0, [(4, 6), (7, 6), (6, 6), (5, 6), (4, 6), (7, 6), (5, 6), (6, 6)], 0, 70); s.line("vln", 8, A, 0, 80); s.line("horn", 16, B, 0, 88); s.line("vln", 16, B, 1, 78); s.line("vln", 24, A, 1, 84); s.line("horn", 24, A, 0, 82); s.line("ooh", 24, [(4, 6), (6, 6), (5, 6), (3, 6), (4, 6), (5, 6), (6, 6), (4, 6)], 1, 50); s.render("wyrm", dict(vln=100, horn=100), .34)
@song
def vigil():
    """by yourself, underneath, in somebody else's shoes"""
    s = Song(58, 47, MIN, 16); pr = [0, 0, 5, 3, 0, 0, 1, 4, 0, 5, 3, 4, 0, 5, 1, 0]
    for b, d in enumerate(pr):
        s.n("bass", b * 4, s.deg(d, -1), 3.8, 44); s.n("taiko", b * 4, 40, .8, 38); s.n("taiko", b * 4 + .7, 40, .6, 26)
        for k, v in ((1, 4), (2.5, 7), (3, 2)): s.n("harp", b * 4 + k, s.deg(d + v, 0), 2.2, 34, .03)
        if b % 2 == 0: s.n("box", b * 4 + 3.5, s.deg(d + 9, 1), 1.5, 26)
        if b >= 4: s.chord("slow", b, d, vel=28, o=-1)
        if b >= 8: s.chord("choir", b, d, vel=24, o=0, voicing=(0, 4))
    s.line("cello", 4, [(4, 3), (3, 1), (2, 4), (1, 3), (2, 1), (0, 4)], 0, 52); s.line("oboe", 8, [(7, 3), (8, 1), (5, 4), (4, 2), (3, 2), (4, 4)], 0, 44); s.line("cello", 12, [(4, 3), (5, 1), (3, 4), (1, 2), (2, 2), (0, 4)], 0, 54); s.render("vigil", wetness=.44)
@song
def gale():
    """she is very good at this, and there is only one of her"""
    s = Song(138, 50, MIN, 32, 6); pr = [0, 0, 0, 5, 0, 0, 3, 4] * 2 + [5, 5, 6, 0, 5, 5, 3, 4] + [0, 0, 5, 3, 0, 5, 4, 0]
    for b, d in enumerate(pr):
        for k in range(6): s.n("cello", b * 6 + k, s.deg(d + (0 if k % 3 == 0 else 4 if k % 3 == 1 else 2), -1), .5, 74 if k % 3 == 0 else 54)
        s.n("taiko", b * 6, 41, .7, 88); s.n("taiko", b * 6 + 3, 45, .5, 70); s.n("taiko", b * 6 + 4.5, 48, .3, 50); s.n("bass", b * 6, s.deg(d, -2), 2.6, 74); s.n("bass", b * 6 + 3, s.deg(d + 4, -2), 2.4, 62)
        if b >= 8: s.chord("slow", b, d, vel=56, o=0)
        if b >= 16: s.chord("choir", b, d, vel=54, o=0, voicing=(0, 4, 7)); s.n("timp", b * 6, s.deg(d, -2), 1, 74)
    A = [(4, 1.5), (5, .5), (4, 1), (7, 3), (4, 1.5), (5, .5), (7, 1), (9, 3), (8, 1.5), (7, .5), (5, 1), (4, 3), (3, 1.5), (4, .5), (5, 1), (7, 3)]
    s.line("vln", 4, A, 0, 86); s.line("vln", 8, A, 1, 88); s.line("horn", 8, [(0, 6), (4, 6), (5, 6), (3, 6), (0, 6), (4, 6), (5, 6), (6, 6)], 0, 76); s.line("horn", 16, [(9, 3), (11, 2), (9, 1), (8, 3), (6, 3), (7, 3), (9, 2), (7, 1), (5, 6), (9, 3), (11, 3), (12, 3), (11, 3), (10, 3), (9, 3), (8, 6)], 0, 90); s.line("vln", 24, A + A, 1, 90); s.line("horn", 24, A + A, 0, 80); s.render("gale", dict(vln=100, horn=100), .2)
def go(k): S[k](); return k
if __name__ == "__main__":
    with Pool(3) as p: print(p.map(go, sys.argv[2].split(",") if len(sys.argv) > 2 else list(S), 1))
