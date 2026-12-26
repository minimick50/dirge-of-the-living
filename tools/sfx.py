import sys, subprocess, os
from multiprocessing import Pool
import numpy as np, soundfile as sf
from scipy.signal import butter, sosfilt, fftconvolve
OUT = sys.argv[1]; SR = 44100; TAU = 2 * np.pi
def rng(s): return np.random.default_rng(s)
def T(d): return np.arange(int(SR * d)) / SR
def N(d, s=0): return rng(s).normal(size=int(SR * d))
def bp(x, a, b, o=2): return sosfilt(butter(o, [a, min(b, 21000)], "band", fs=SR, output="sos"), x)
def lp(x, a, o=2): return sosfilt(butter(o, a, "low", fs=SR, output="sos"), x)
def hp(x, a, o=2): return sosfilt(butter(o, a, "high", fs=SR, output="sos"), x)
def env(d, a=.005, k=6.0, h=0.0): t = T(d); return np.minimum(t / a, 1) * np.exp(-np.maximum(t - a - h, 0) * k)
def sw(f0, f1, d, c=1.0): t = T(d); f = f0 + (f1 - f0) * (t / d) ** c; return np.sin(TAU * np.cumsum(f) / SR)
def mix(*p):
    n = max(int(o * SR) + len(x) for x, g, o in p); y = np.zeros(n)
    for x, g, o in p: i = int(o * SR); y[i:i + len(x)] += x * g
    return y
def verb(x, t=1.6, w=.3, l=5000, s=9): n = int(SR * t); h = N(t, s) * np.exp(-np.arange(n) / SR * 6.9 / t); h = lp(h, l); h /= np.sqrt((h ** 2).sum()); y = fftconvolve(np.concatenate([x, np.zeros(n)]), h)[: len(x) + n]; return np.concatenate([x, np.zeros(n)]) * (1 - w * .5) + y * w
def bandswp(x, f0, f1, q=.5): # moving bandpass by blocks
    y = np.zeros(len(x)); n = 1024; w = np.hanning(n)
    for i in range(0, len(x) - n, n // 2): k = i / len(x); f = f0 * (f1 / f0) ** k; y[i:i + n] += bp(x[i:i + n], f * (1 - q * .5), f * (1 + q * .7), 1) * w
    return y
def formant(f, d, F, s=0, vib=4, jit=.01): t = T(d); ph = np.cumsum(f * (1 + .02 * np.sin(TAU * vib * t) + jit * lp(N(d, s), 30) * 8)) / SR; src = (ph % 1) * 2 - 1 + N(d, s + 1) * .15; return sum(bp(src, a * .9, a * 1.12, 1) * g for a, g in F)
def crackle(d, n, lo, hi, s=0, dec=60): r = rng(s); y = np.zeros(int(SR * d)); [y.__setitem__(slice(i, i + 900), y[i:i + 900] + (bp(N(.03, s + k), lo, hi, 1)[:900] * np.exp(-np.arange(900) / SR * dec * r.uniform(.6, 3)) * r.uniform(.2, 1))[: len(y[i:i + 900])]) for k, i in enumerate(r.integers(0, max(1, int(SR * d) - 950), n))]; return y
D = {}
def d(name, x, peak=.85): D[name] = (x, peak)
def build():
    # what lives in a village
    q = lambda f, dd, F, s, vib, k: formant(f, dd, F, s, vib, .02) * env(dd, .03, k, dd * .45)
    d("baa", verb(q(330, .75, ((700, 1.0), (1500, .6), (2600, .25)), 51, 9, 7) * (1 + .5 * np.sin(TAU * 9.5 * T(.75))), .5, .16), .7)
    d("moo", verb(lp(formant(98, 1.5, ((260, 1.0), (620, .7), (1500, .12)), 52, 2.2, .01), 1500) * np.minimum(T(1.5) / .25, 1) * np.minimum((1.5 - T(1.5)) / .5, 1), .8, .2), .75)
    d("oink", mix(*[(bandswp(N(.16, 53 + k), 380, 900) * env(.16, .02, 16) * (1 + .8 * np.sin(TAU * 42 * T(.16))), 1.0 - .2 * k, .2 * k) for k in range(3)], (formant(210, .3, ((500, 1.0), (1100, .4)), 56, 20, .05) * env(.3, .04, 9), .35, .05)), .6)
    d("cluck", mix(*[(sw(620 + 60 * (k % 2), 430, .07) * env(.07, .004, 40) + bp(N(.07, 57 + k), 800, 3000) * env(.07, .003, 60) * .35, 1.0 if k < 3 else 1.3, o) for k, o in enumerate((0, .14, .26, .4))], (sw(520, 980, .2, .6) * env(.2, .02, 10), .7, .47)), .55)
    d("pour", verb(mix((bp(N(1.1, 61), 500, 5200) * np.minimum(T(1.1) / .06, 1) * np.exp(-T(1.1) * 1.5), .5, 0), *[(sw(380 + 60 * k, 760 + 90 * k, .06) * env(.06, .004, 34), .35, .07 * k + .05) for k in range(12)]), .5, .18), .6)
    d("bones", mix(*[(sum(np.sin(TAU * f * T(.06) + k) * np.exp(-T(.06) * 75) for f in (1650 + 130 * (k % 3), 2900 + 90 * (k % 4), 4300)) * .4 + hp(N(.06, 63 + k), 2500) * env(.06, .001, 110) * .4, 1.0 - .07 * k, o) for k, o in enumerate((0, .06, .11, .19, .25, .36, .42, .55))]), .7)
    d("anvil", verb(mix((sum(np.sin(TAU * f * T(.9) + i) * np.exp(-T(.9) * (5 + 2.2 * i)) / (1 + i * .5) for i, f in enumerate((1240, 2010, 3150, 4480, 6010))), .6, 0), (hp(N(.03, 72), 3000) * env(.03, .001, 90), .5, 0)), 1.0, .16), .6)
    d("swing", bandswp(N(.28, 1), 400, 2600) * np.sin(np.pi * T(.28) / .28) ** 1.5); d("hit_flesh", mix((sw(170, 55, .16) * env(.16, .002, 22), 1, 0), (lp(N(.14, 2), 1500) * env(.14, .001, 30), .7, 0), (crackle(.12, 7, 500, 2600, 3), .5, .01)))
    ring = lambda fs, dd, k: sum(np.sin(TAU * f * T(dd) + i) * np.exp(-T(dd) * k * (1 + i * .35)) / (1 + i * .4) for i, f in enumerate(fs)); d("hit_metal", mix((ring((820, 1370, 2210, 3140, 4720), .5, 11), .5, 0), (hp(N(.06, 4), 2500) * env(.06, .001, 60), .8, 0), (sw(200, 80, .09) * env(.09, .001, 30), .7, 0))); d("block", mix((ring((410, 1020, 1790, 2900), .45, 13), .7, 0), (lp(N(.1, 5), 1800) * env(.1, .001, 40), .8, 0)))
    d("slam", verb(mix((sw(110, 28, .7, .5) * env(.7, .003, 6), 1.2, 0), (lp(N(.6, 6), 700) * env(.6, .002, 9), 1.2, 0), (crackle(.7, 50, 300, 3500, 7), .7, .03)), 1.2, .25)); d("bow", mix((sw(320, 130, .12) * env(.12, .001, 26), .7, 0), (bandswp(N(.22, 8), 3200, 900) * env(.22, .01, 14), .7, .02)))
    mag = lambda f0, f1, dd, s: mix((sw(f0, f1, dd) * env(dd, .01, 7), .4, 0), (sw(f0 * 1.51, f1 * 1.49, dd) * env(dd, .01, 8), .25, 0), (bandswp(N(dd, s), f0 * 2, f1 * 3) * env(dd, .01, 7), .9, 0)); d("cast_small", verb(mag(500, 900, .35, 9), .8, .3)); d("cast_bolt", verb(mix((mag(780, 260, .32, 10), 1, 0), (sw(150, 60, .16) * env(.16, .002, 18), .7, 0)), .9, .3)); d("lance", verb(mix((bandswp(N(.45, 11), 600, 3800) * env(.45, .01, 8), 1, 0), (crackle(.25, 24, 900, 5000, 12), .8, 0), (sw(240, 70, .25) * env(.25, .002, 13), .8, 0)), 1.0, .3))
    cho = lambda f, dd, s=0: sum(formant(np.full(int(SR * dd), f * q), dd, ((650, 1), (1080, .6), (2650, .25), (2900, .2)), s + i, 5 + i * .3) for i, q in enumerate((1, 1.004, .996, 1.5, 2.0))); ce = lambda dd, a: np.minimum(T(dd) / a, 1) * np.minimum((dd - T(dd)) / (dd * .5), 1)
    d("heal", verb(cho(330, 1.0, 1) * ce(1.0, .2), 1.6, .5)); d("choir_hit", verb(mix((cho(220, 1.6, 2) * ce(1.6, .08), 1, 0), (cho(277, 1.6, 5) * ce(1.6, .08), .7, 0)), 2.4, .5)); d("holy", verb(mix((cho(294, 1.4, 3) * ce(1.4, .02), .8, 0), (ring((587, 880, 1174, 1760, 2637), 1.6, 3.5), .5, 0), (sw(90, 35, .6) * env(.6, .003, 7), 1.0, 0), (hp(N(.8, 13), 3000) * env(.8, .005, 7), .25, 0)), 2.0, .4)); d("holy_small", verb(mix((ring((880, 1320, 2093), .7, 8), .7, 0), (sw(120, 50, .3) * env(.3, .002, 14), .8, 0), (lp(N(.2, 14), 2600) * env(.2, .001, 18), .5, 0)), 1.0, .35))
    mon = lambda f0, f1, dd, s, F=((420, 1), (760, .8), (1500, .4), (2600, .2)): np.tanh(formant(np.linspace(f0, f1, int(SR * dd)), dd, F, s, 7, .05) * 2.4); d("roar", verb(mix((mon(95, 62, 1.3, 15) * ce(1.3, .12), 1, 0), (mon(48, 34, 1.3, 16) * ce(1.3, .12), .8, 0), (bp(N(1.3, 17), 300, 2400) * ce(1.3, .1), .35, 0)), 1.4, .3)); d("monster", verb(mix((mon(70, 38, 1.9, 18) * ce(1.9, .2), 1, 0), (mon(35, 25, 1.9, 19) * ce(1.9, .2), 1, 0), (crackle(1.7, 60, 150, 900, 20), .6, .1)), 2.0, .35)); d("growl", mon(70, 58, .9, 21) * ce(.9, .1) * (1 + .7 * np.sin(TAU * 26 * T(.9))))
    t = T(1.9); f = 380 + 330 * np.sin(np.pi * np.clip(t / 1.7, 0, 1)) ** .7; d("howl", verb(formant(f, 1.9, ((600, 1), (1000, .7), (1700, .25)), 22, 5) * ce(1.9, .15), 2.6, .5)); d("whinny", verb(formant(np.interp(np.linspace(0, 1, int(SR * 1.5)), [0, .12, .5, 1], [620, 1250, 820, 300]) * (1 + .09 * np.sin(np.linspace(0, 1, int(SR * 1.5)) ** .8 * 95)), 1.5, ((900, 1), (1700, .8), (2900, .35)), 31, 16) * env(1.5, .04, 5), 1.8, .35)); d("whine", formant(np.linspace(900, 420, int(SR * .45)), .45, ((900, 1), (1800, .5)), 23, 9) * env(.45, .02, 5)); d("banshee", verb(mix((formant(700 + 500 * np.sin(np.pi * T(1.5) / 1.5), 1.5, ((900, 1), (1900, .8), (3100, .5)), 24, 11, .03) * ce(1.5, .15), 1, 0), (formant(1060 + 700 * np.sin(np.pi * T(1.5) / 1.5), 1.5, ((1100, 1), (2400, .7)), 25, 13, .03) * ce(1.5, .15), .6, 0)), 2.4, .5))
    d("crumble", crackle(.8, 46, 500, 4200, 26, 90) * env(.8, .005, 3.5)); d("bone_up", mix((crackle(.6, 70, 400, 4000, 27, 70), 1, 0), (sw(60, 140, .35) * env(.35, .02, 9), .9, 0), (lp(N(.4, 28), 900) * env(.4, .01, 9), .8, 0)))
    d("raise", verb(mix((sw(48, 96, 1.2) * ce(1.2, .5), .9, 0), (cho(98, 1.4, 6) * ce(1.4, .5), .7, 0), (crackle(1.0, 60, 200, 2400, 29), .7, .1), (bandswp(N(1.3, 30), 200, 2600) * ce(1.3, .6), .5, 0)), 2.0, .45)); d("dash", mix((bandswp(N(.4, 31), 300, 1900) * np.sin(np.pi * T(.4) / .4), 1, 0), (sw(200, 420, .4) * np.sin(np.pi * T(.4) / .4), .18, 0)))
    horn = lambda f, dd, s: lp(sum(np.sin(TAU * f * k * T(dd) + .3 * np.sin(TAU * 5 * T(dd))) / k for k in range(1, 9)), 1700) * ce(dd, .12); d("horn", verb(mix((horn(147, 1.1, 0), 1, 0), (horn(220, 1.6, 1), 1, .75)), 2.6, .45)); d("blink", verb(mix((sw(1600, 200, .25) * env(.25, .003, 9), .5, 0), (bandswp(N(.3, 32), 5000, 400) * env(.3, .003, 9), 1, 0)), 1.0, .4)); t = T(1.8); d("beam", lp(np.sign(np.sin(TAU * 87 * t)) * .5 + np.sin(TAU * 174.5 * t) + np.sin(TAU * 523 * t) * .3, 3200) * ce(1.8, .1) * (1 + .25 * np.sin(TAU * 17 * t))); d("ice", verb(mix((ring((1870, 2790, 3960, 5230, 6640), .5, 12), .6, 0), (crackle(.4, 26, 2500, 9000, 33, 120), 1, 0), (sw(160, 60, .2) * env(.2, .002, 17), .6, 0)), .9, .3))
    d("whisper", verb(sum(bandswp(N(1.4, 34 + i), 1400 + 700 * i, 3400 - 600 * i, .4) * np.clip(np.sin(TAU * (3 + i) * T(1.4) + i), 0, 1) for i in range(3)) * ce(1.4, .2), 2.2, .6)); d("explode", verb(mix((sw(130, 26, .8, .4) * env(.8, .002, 6), 1.3, 0), (lp(N(.7, 37), 2200) * env(.7, .001, 8), 1.3, 0), (crackle(.9, 70, 400, 5000, 38), .9, .02)), 1.3, .25)); d("storm", verb(mix((bandswp(N(3.0, 39), 300, 1100) * ce(3.0, .4) * (1 + .5 * np.sin(TAU * 2.2 * T(3.0))), 1, 0), (crackle(2.8, 180, 700, 4500, 40), .8, .1)), 1.2, .25)); d("quake", verb(mix((lp(N(2.4, 41), 90) * ce(2.4, .3), 6, 0), (sw(42, 30, 2.4) * ce(2.4, .3), .8, 0), (crackle(2.2, 120, 150, 1600, 42), .8, .1)), 1.5, .25))
    d("curse", verb(mix((cho(117, 1.2, 7) * ce(1.2, .1), .8, 0), (cho(124, 1.2, 8) * ce(1.2, .1), .8, 0), (sw(900, 90, 1.0) * env(1.0, .02, 4), .3, 0)), 2.2, .5)); d("drain", verb(mix((bandswp(N(1.5, 43), 2600, 500) * ce(1.5, .2), 1, 0), (cho(196, 1.5, 9) * ce(1.5, .3), .5, 0)), 1.5, .4)); d("devour", mix((crackle(.8, 40, 200, 1800, 44, 40), 1, 0), (lp(N(.7, 45), 500) * ce(.7, .1) * (1 + np.sin(TAU * 9 * T(.7))), 1.4, 0))); d("order", verb(mix((horn(98, .5, 3), .8, 0), (cho(98, .6, 10) * ce(.6, .05), .7, 0)), 1.6, .45))
    d("step", mix((lp(N(.11, 46), 900) * env(.11, .004, 34), 1, 0), (crackle(.1, 9, 900, 5000, 47, 140), .35, 0))); d("hurt_body", mix((sw(140, 60, .14) * env(.14, .002, 24), 1, 0), (lp(N(.1, 48), 1800) * env(.1, .001, 34), .7, 0))); d("player_death", verb(mix((sw(110, 30, 2.4) * ce(2.4, .05), 1, 0), (cho(82, 2.6, 11) * ce(2.6, .2), .9, 0), (ring((98, 147, 233, 311), 3.0, 1.4), .6, 0)), 3.0, .5)); d("soul_in", verb(mix((sw(700, 1250, .22) * env(.22, .01, 12), .6, 0), (sw(1050, 1880, .22) * env(.22, .01, 14), .3, .03)), .7, .4))
    d("levelup", verb(mix(*[(ring((f, f * 2, f * 3), 2.2, 2.0), .5, i * .13) for i, f in enumerate((147, 220, 294, 349, 440, 587))], (cho(147, 2.2, 12) * ce(2.2, .5), .9, .3), (sw(40, 80, 1.6) * ce(1.6, .6), .7, 0)), 2.8, .5)); d("deny", lp(np.sign(np.sin(TAU * 110 * T(.16))), 900) * env(.16, .005, 14)); d("ui_click", mix((ring((620, 1240), .12, 40), .7, 0), (crackle(.05, 5, 1500, 6000, 49, 200), .6, 0))); d("ui_open", verb(mix((bandswp(N(.4, 50), 500, 2500) * np.sin(np.pi * T(.4) / .4), .8, 0), (ring((196, 294), .8, 6), .5, .08)), 1.2, .4)); d("page", bandswp(N(.3, 51), 1800, 5000) * np.sin(np.pi * T(.3) / .3) ** 2)
    d("quest", verb(mix(*[(ring((f, f * 2.01), 1.8, 2.6), .6, i * .16) for i, f in enumerate((220, 277, 330))], (cho(110, 1.6, 13) * ce(1.6, .4), .5, 0)), 2.4, .5)); d("chest", mix((lp(np.sign(np.sin(TAU * (70 + 40 * np.sin(TAU * 2 * T(.6))) * T(.6))), 1200) * ce(.6, .1), .4, 0), (crackle(.3, 12, 300, 2000, 52), .9, .45), (ring((880, 1320, 1760), 1.0, 5), .4, .55))); d("shrine", verb(mix((ring((587, 880, 1480, 2217), .8, 5), .6, 0), (sw(700, 60, 1.4) * env(1.4, .01, 3), .5, .05), (crackle(.8, 50, 600, 5000, 53), 1, .05), (cho(104, 1.8, 14) * ce(1.8, .6), .8, .3)), 2.4, .45))
    d("bell", verb(ring((196, 233.5, 294, 392, 494, 588, 784), 4.5, .9), 2.6, .35)); d("ward_break", verb(mix((ring((880, 1110, 1480, 1975, 2637, 3520), 1.8, 3), .6, 0), (crackle(1.6, 220, 1500, 9000, 54, 110), 1.3, 0), (sw(120, 25, 1.6, .5) * env(1.6, .003, 2.6), 1.3, 0), (N(1.4, 55) * env(1.4, .002, 5), .35, 0), (cho(131, 2.2, 15) * ce(2.2, .1), .8, .1)), 3.0, .4)); d("fire", mix((bp(N(2.0, 56), 200, 1400) * ce(2.0, .2), .8, 0), (crackle(2.0, 90, 700, 6000, 57, 130), 1, 0)))
def build2():
    ce = lambda dd, a: np.minimum(T(dd) / a, 1) * np.minimum((dd - T(dd)) / (dd * .5), 1); cho = lambda f, dd, s=0: sum(formant(np.full(int(SR * dd), f * q), dd, ((650, 1), (1080, .6), (2650, .25), (2900, .2)), s + i, 5 + i * .3) for i, q in enumerate((1, 1.004, .996, 1.5, 2.0))); ring = lambda fs, dd, k: sum(np.sin(TAU * f * T(dd) + i) * np.exp(-T(dd) * k * (1 + i * .35)) / (1 + i * .4) for i, f in enumerate(fs))
    caw = lambda f, dd, s: formant(np.linspace(f, f * .82, int(SR * dd)), dd, ((1100, 1), (1700, .9), (2900, .5)), s, 9, .06) * env(dd, .015, 7) * (1 + .6 * np.sin(TAU * 62 * T(dd)))
    d("crows", verb(mix(*[(caw(330 + 40 * (i % 3), .3, 80 + i), .8, t_) for i, t_ in enumerate((0, .28, .52, .9, 1.25, 1.45))], *[(bp(N(.07, 90 + i), 300, 2600) * np.hanning(int(SR * .07)), .5, .1 + i * .085) for i in range(16)]), 1.4, .3)); d("thunder", verb(mix((lp(N(3.2, 58), 130) * env(3.2, .05, 1.3) * np.clip(1 + lp(N(3.2, 59), 4, 1) * 60, .2, 2.2), 6, 0), (lp(N(1.0, 57), 900) * env(1.0, .01, 5), 1.2, .05)), 3.0, .4))
    th = lambda f, a: np.sin(TAU * f * T(.3) * (1 + .5 * np.exp(-T(.3) * 30))) * env(.3, .006, 16) * a; d("heart", mix((th(52, 1), .95, 0), (th(44, .8), .8, .2)))
    d("evolve", verb(mix((sw(60, 180, 1.0) * ce(1.0, .7), .9, 0), (cho(131, 1.4, 16) * ce(1.4, .6), .8, .1), (ring((392, 587, 784, 1175), 1.4, 3), .5, .55), (crackle(.8, 40, 400, 3000, 95), .7, .1)), 2.0, .45)); d("paper", bandswp(N(.45, 96), 1500, 4200) * np.sin(np.pi * T(.45) / .45) ** 1.2)
def build3():
    t = T(2.6); r = .5 + .5 * np.sin(TAU * 25 * t + 1.3 * np.sin(TAU * .4 * t)); g = np.clip(np.sin(TAU * .42 * t + .4), .15, 1); d("purr", (bp(N(2.6, 311), 60, 420) * 1.4 + bp(N(2.6, 312), 400, 1600, 1) * .25) * r ** 3 * g * np.minimum(t / .2, 1) * np.minimum((2.6 - t) / .4, 1), .5)
def build4():
    d("breath", mix((bandswp(N(1.3, 401), 260, 1500, .8) * np.sin(np.pi * T(1.3) / 1.3) ** 1.3, 1, 0), (formant(np.full(int(SR * 1.2), 74.0), 1.2, ((420, 1), (900, .5)), 402, 3, .05) * np.sin(np.pi * T(1.2) / 1.2) ** 2, .5, .05)), .8)
    r = rng(403); q = []
    for i in range(34): f = r.uniform(1900, 3900); dd = r.uniform(.04, .12); q.append((sw(f, f * r.uniform(.8, 1.35), dd) * np.sin(np.pi * T(dd) / dd) ** 2, r.uniform(.08, .3), r.uniform(0, 1.35)))
    d("rats", mix(*q, (crackle(1.6, 220, 700, 5200, 404, 120), .9, 0)), .7)
    d("glass", mix((sum(np.sin(TAU * f * T(.5)) * np.exp(-T(.5) * k) for f, k in ((2900, 16), (4300, 20), (5900, 24), (7600, 30))), .4, 0), (hp(N(.14, 405), 3200) * env(.14, .001, 34), 1, 0), (crackle(.6, 26, 2600, 11000, 406, 90), .7, .04)), .7)
    d("body", mix((sw(120, 42, .3) * env(.3, .003, 14), 1.1, 0), (lp(N(.35, 407), 500) * env(.35, .004, 13), 1.2, 0), (bp(N(.3, 408), 700, 2600, 1) * env(.3, .05, 14), .25, .05)), .7)
    d("crate", mix((sw(190, 70, .22) * env(.22, .002, 20), 1, 0), (crackle(.7, 34, 300, 2400, 409, 50), 1, .0), (sw(150, 60, .2) * env(.2, .002, 20), .7, .16)), .75)
    k = mix((sw(210, 92, .12) * env(.12, .001, 30), 1, 0), (bp(N(.09, 410), 300, 1500, 1) * env(.09, .001, 48), .8, 0)); d("knock", verb(mix((k, 1, 0), (k, .9, .3), (k, 1, .6)), .5, .16), .8)
    t = T(3.2); w_ = .5 + .5 * np.sin(TAU * 1.25 * t); d("wheels", (lp(N(3.2, 411), 240) * 1.5 + bp(N(3.2, 412), 240, 900, 1) * .5 * w_ + crackle(3.2, 60, 200, 1500, 413, 40) * .7 + sum(np.sin(TAU * f * t + 2 * np.sin(TAU * .625 * t)) * np.clip(np.sin(TAU * .625 * t + .6), 0, 1) ** 9 * .16 for f in (720, 1085))) * np.minimum(t / .15, 1) * np.minimum((3.2 - t) / .3, 1), .5)
    d("steam", bp(N(2.4, 414), 1500, 9000, 1) * env(2.4, .02, 1.7) + bp(N(2.4, 415), 300, 1200, 1) * env(2.4, .01, 3) * .6, .7)
    c = lambda f, dd, s: formant(np.linspace(f, f * .8, int(SR * dd)), dd, ((900, 1), (2400, .5)), s, 7, .05) * np.sin(np.pi * T(dd) / dd) ** .7; d("cough", mix((c(150, .16, 416), 1, 0), (c(138, .2, 418), .9, .25), (bp(N(.2, 420), 600, 3400, 1) * env(.2, .01, 16), 1, 0), (bp(N(.24, 421), 500, 3000, 1) * env(.24, .01, 14), 1, .25)), .6)
def build5():
    # what a pot sounds like
    r = rng(501); bl = lambda f, dd: sw(f, f * 1.9, dd, .7) * env(dd, .006, 5 / dd)
    d("bubble", verb(mix(*[(bl(r.uniform(130, 340), r.uniform(.07, .16)), r.uniform(.3, .9), t_) for t_ in np.sort(r.uniform(0, 1.3, 16))], (lp(N(1.6, 502), 300) * ce5(1.6), .5, 0)), .4, .15), .65)
    d("gulp", mix(*[(mix((sw(300 - 40 * i, 120, .11) * env(.11, .008, 22), 1, 0), (sw(160, 420, .07) * env(.07, .006, 34), .5, .09)), 1, .24 * i) for i in range(3)], (formant(np.linspace(150, 110, int(SR * .5)), .5, ((700, 1), (1200, .5)), 503, 3, .2) * ce5(.5), .25, .8)), .75)
    d("cork", mix((sw(260, 900, .05) * env(.05, .002, 40), 1.2, .02), (bp(N(.05, 504), 500, 3000, 1) * env(.05, .001, 70), .9, .02), (sw(420, 380, .16) * env(.16, .002, 30), .4, .03)), .7)
    d("fizz", mix((bp(N(1.5, 505), 2600, 9500, 1) * env(1.5, .02, 2.6), .7, 0), (crackle(1.4, 160, 1500, 7000, 506, 120), .8, 0), (sw(120, 60, .4) * env(.4, .01, 8), .5, 0)), .7)
    g = .5 + .5 * np.sin(TAU * 3.4 * T(.9)); d("grind", mix((bp(N(.9, 507), 500, 2600, 1) * g ** 2 * ce5(.9), 1, 0), (crackle(.9, 90, 700, 4200, 508, 90), .8, 0)), .6)
    d("drop", mix((bl(210, .15), 1, .03), (bl(330, .1), .6, .14), (bp(N(.12, 509), 700, 5000, 1) * env(.12, .002, 32), .7, 0)), .65)
    d("pick", mix((bp(N(.1, 510), 900, 6000, 1) * env(.1, .002, 40), .9, 0), (crackle(.35, 90, 900, 6000, 511, 130), .7, .02), (sw(190, 90, .09) * env(.09, .002, 34), .8, .03)), .65)
    d("dig", mix((bp(N(.3, 512), 250, 2200, 1) * env(.3, .03, 12), 1, 0), (crackle(.5, 60, 300, 2600, 513, 70), .9, .1), (lp(N(.2, 514), 260) * env(.2, .004, 18), 1.2, .32)), .7)
def build6():
    # out of one body and into another; and something very large, going over
    t = T(1.1); d("borrow", verb(mix((sw(620, 90, 1.1, .5) * ce5(1.1) ** 2, .5, 0), (bandswp(N(1.1, 601), 3800, 300, .5) * ce5(1.1) ** 1.6, 1.0, 0), (formant(np.linspace(196, 98, len(t)), 1.1, ((500, 1), (1300, .5)), 602, 4, .05) * ce5(1.1), .5, 0), (sw(66, 40, .5) * env(.5, .004, 7), 1.0, .5)), .9, .35), .7)
    fl = np.sin(np.pi * T(.7) / .7) ** 2.2; d("flap", mix((lp(N(.7, 603), 420) * fl, 1.3, 0), (bandswp(N(.7, 604), 260, 900, .7) * fl, .8, .04), (crackle(.5, 30, 500, 2400, 605, 60), .35, .12)), .75)
    n = int(SR * 2.8); q = np.clip(T(2.8) / .25, 0, 1) * np.clip((2.8 - T(2.8)) / 1.3, 0, 1); f = 74 + 46 * np.sin(np.pi * np.clip(T(2.8) / 1.5, 0, 1)); d("wyrm", verb(mix((formant(f, 2.8, ((340, 1), (820, .7), (1700, .3)), 606, 6, .16) * q, 1, 0), (formant(f * .5, 2.8, ((240, 1), (600, .5)), 607, 5, .2) * q, .9, 0), (bandswp(N(2.8, 608), 500, 1500, .6) * q, .5, 0), (sw(1500, 900, 1.8) * np.pad(ce5(1.6), (0, int(SR * 1.8) - int(SR * 1.6))) ** 2, .1, .3)), 1.6, .4), .9)
    t = T(3.0); q = np.clip(t / .18, 0, 1) * np.clip((3.0 - t) / .8, 0, 1); d("breathe", mix((lp(N(3.0, 609), 700) * q * (1 + .4 * np.sin(TAU * 17 * t)), 1.2, 0), (bp(N(3.0, 610), 900, 5200, 1) * q, .5, 0), (crackle(2.8, 260, 600, 5000, 611, 60), .6, .05), (sw(70, 46, 3.0) * q, .7, 0)), .8)
    d("creak", mix(*[(sw(190 + 40 * i, 150 + 30 * i, .35) * ce5(.35) * (np.sin(TAU * (31 + 7 * i) * T(.35)) > -.2), .4, .22 * i) for i in range(4)], (bp(N(.9, 612), 300, 1800, 1) * ce5(.9) ** 2, .25, 0)), .6)
    d("thunk", mix((sw(240, 60, .25) * env(.25, .001, 18), 1.2, 0), (bp(N(.18, 613), 600, 5000, 1) * env(.18, .001, 34), .8, 0), (sum(np.sin(TAU * f * T(.6)) * np.exp(-T(.6) * 9) for f in (311, 466, 740)), .22, .01)), .85)
ce5 = lambda dd: np.sin(np.pi * T(dd) / dd) ** .6
def amb(n, dd=14):
    t = T(dd); lf = lambda s, f: 1 + lp(N(dd, s), f, 1) * 30 * .5
    if n == "wind": x = bandswp(N(dd, 60), 300, 420, .9) * np.clip(lf(61, .4), .2, 2) + lp(N(dd, 62), 200) * .8
    elif n == "forest": x = bp(N(dd, 63), 400, 3000, 1) * .22 * np.clip(lf(64, .5), .2, 2) + sum(np.roll(np.pad(sw(2300 + 300 * i, 2900 + 200 * i, .14) * env(.14, .02, 12), (0, len(t) - len(T(.14)))), int(SR * (1.1 + i * 2.3))) * .16 for i in range(5)) + sum(np.roll(np.pad(formant(np.full(int(SR * .5), 410.), .5, ((420, 1),), 65, 2) * env(.5, .05, 5), (0, len(t) - int(SR * .5))), int(SR * k)) * .5 for k in (4.2, 4.9, 11.0))
    elif n == "night": x = lp(N(dd, 66), 260) * .7 + sum(np.sin(TAU * f * t) * (np.sin(TAU * r * t + f) > .55) * .035 for f, r in ((4100, 13), (4520, 11), (3870, 15))) * np.clip(lf(67, .3), .1, 1.6)
    elif n == "field": x = bp(N(dd, 68), 500, 4000, 1) * .26 * np.clip(lf(69, .6), .2, 2) + sum(np.roll(np.pad(np.concatenate([sw(3000, 3900, .07), sw(3700, 3100, .08)]) * .12, (0, len(t) - len(T(.07)) - len(T(.08)))), int(SR * k)) for k in (1, 1.3, 1.6, 5.2, 5.5, 9.4, 9.7, 10.0))
    elif n == "city": x = bp(N(dd, 70), 200, 1500, 1) * .3 * np.clip(lf(71, .8), .3, 2) + np.roll(np.pad(sum(np.sin(TAU * f * T(5)) * np.exp(-T(5) * .9) for f in (392, 494, 588, 784)) * .12, (0, len(t) - len(T(5)))), int(SR * 3))
    elif n == "rain": x = bp(N(dd, 97), 900, 9000, 1) * .3 + bp(N(dd, 98), 200, 900, 1) * .16 + crackle(dd, 900, 1500, 7000, 99, 220) * .5
    else: x = lp(N(dd, 72), 160) * 1.4 + sum(formant(np.full(len(t), f), dd, ((500, 1), (900, .5)), 73 + i, .3) * (.5 + .5 * np.sin(TAU * t / dd * (i + 1))) for i, f in enumerate((55, 58.3, 82.4))) * .35
    k = int(SR * 2); y = x[:-k].copy(); r = np.linspace(0, 1, k); y[:k] = y[:k] * r ** .5 + x[-k:] * (1 - r) ** .5; return y
def hum(n):
    """what a thing goes on sounding like for as long as you stand beside it. The end runs into the beginning"""
    dd = {"water": 9, "fire": 11, "mill": 16.28, "shore": 15, "stone": 14, "bees": 10}[n]; t = T(dd); L = len(t); r = rng({"water": 701, "fire": 711, "mill": 721, "shore": 731, "stone": 741, "bees": 751}[n]); q = int(r.integers(1000, 9000))
    slow = lambda f, k: (lambda z: z / (np.abs(z).max() + 1e-9))(lp(N(dd, q + k), f, 1)); y = np.zeros(L)
    def drop(x, o, g): i = int(o * SR); m = min(len(x), L - i); y[i:i + m] += x[:m] * g
    if n == "water":
        y += bp(N(dd, q), 500, 2600, 1) * .30 * (1 + .35 * slow(3, 1)) + bp(N(dd, q + 2), 2400, 8500, 1) * .17 * (1 + .5 * slow(6, 3)) + lp(N(dd, q + 4), 320) * .55 * (1 + .3 * slow(2, 5))
        for o in r.uniform(0, dd - .12, 520): f = r.uniform(300, 1700); u = r.uniform(.025, .09); drop(sw(f, f * r.uniform(1.25, 1.9), u) * env(u, .003, 3.2 / u), o, r.uniform(.12, .62) ** 1.4)
    elif n == "fire":
        y += lp(N(dd, q), 190) * 1.0 * (1 + .5 * slow(2.5, 1)) + bp(N(dd, q + 2), 260, 1300, 1) * .16 * (1 + .7 * slow(4, 3)); heat = np.clip(.5 + .9 * slow(.5, 4), .08, 1.4)
        for o in r.uniform(0, dd - .08, 420):
            if r.uniform() < heat[int(o * SR)]: f = r.uniform(900, 6500); drop(bp(N(.03, int(r.integers(1e6))), f * .6, f * 1.6, 1) * np.exp(-T(.03) * r.uniform(150, 420)), o, r.uniform(.1, 1.0) ** 2 * 1.7)
        for o in r.uniform(0, dd - .3, 13): drop(mix((lp(N(.12, int(r.integers(1e6))), 1500) * env(.12, .001, 46), 1, 0), (crackle(.2, 9, 700, 5000, int(r.integers(1e6)), 160), .7, .01)), o, r.uniform(.5, 1.5))
    elif n == "mill":  # a fourteenth of a turn to a sail: one of the four goes by every 7.14 seconds, and the wood complains twice as often
        turn = (dd - 2) / 2; y += bp(N(dd, q), 120, 620, 1) * .5 * (.35 + .65 * np.clip(np.cos(TAU * t / turn), 0, 1) ** 2)
        for k in range(5):
            u = r.uniform(.9, 1.5); a = T(u); rate = np.interp(a / u, [0, .4, 1], [r.uniform(16, 22), r.uniform(34, 46), r.uniform(20, 26)]); ph = np.cumsum(rate * (1 + .12 * lp(N(u, q + 20 + k), 14))) / SR; tick = np.r_[0, np.diff(np.floor(ph))] * r.uniform(.6, 1.0, len(a)); c = sum(bp(tick, f * .94, f * 1.06, 1) * g for f, g in ((290, 1.0), (640, .9), (1180, .6), (2100, .25))) * np.sin(np.pi * a / u) ** .7; drop(c / abs(c).max(), .4 + k * turn / 2 * .98 + r.uniform(-.3, .3), r.uniform(.45, .8))
        for k in range(4): drop(mix((sw(150, 70, .3) * env(.3, .002, 15), 1, 0), (bp(N(.12, q + 40 + k), 300, 1800, 1) * env(.12, .001, 38), .7, 0)), 2.1 + k * turn / 2 + r.uniform(-.35, .35), r.uniform(.1, .3))
    elif n == "shore":
        for k, o in enumerate(np.arange(0, dd - 4.2, 3.25)):
            o += r.uniform(-.35, .35) * (k > 0); u = r.uniform(3.4, 4.1); a = T(u) / u; come = np.interp(a, [0, .24, .34, 1], [0, .55, 1, 0]) ** 1.6; drop(bandswp(N(u, q + k), 420, 1500, 1.1) * come * .9 + bp(N(u, q + 30 + k), 2200, 7500, 1) * np.interp(a, [0, .3, .42, 1], [0, .1, .7, 0]) ** 1.5 * .35 + lp(N(u, q + 60 + k), 240) * come * .6, max(o, 0), r.uniform(.7, 1.0))
            for z in r.uniform(1.2, 3.0, 9): f = r.uniform(260, 780); drop(sw(f, f * 1.7, .06) * env(.06, .004, 46), max(o, 0) + z, r.uniform(.04, .16))
        y += lp(N(dd, q + 90), 300) * .14
    elif n == "stone":
        for i, (f, g) in enumerate(((73.4, .5), (110.0, .8), (146.8, .75), (174.6, .5), (220.0, .55), (293.7, .32), (440.0, .14), (587.3, .06))): y += sum(np.sin(TAU * f * m * t + i + 2 * c + .35 * np.sin(TAU * .13 * (i + 1) * t + c)) for c, m in enumerate((1, 1.0035, .9968))) * g * .2 * (.6 + .4 * np.sin(TAU * t / 12 * (1 + i % 3) + i))
        y += bp(N(dd, q), 500, 1500, 1) * .05 * (1 + .8 * slow(.7, 1)) + sum(formant(np.full(L, f), dd, ((480, 1), (850, .5)), q + 5 + i, .4) * (.5 + .5 * np.sin(TAU * t / 12 * (i + 1))) for i, f in enumerate((110, 146.8))) * .24
    elif n == "bees":
        for k in range(16):
            f = r.uniform(205, 262) * (1 + .035 * slow(3, k)); ph = np.cumsum(f) / SR; g = np.clip(.35 + .9 * slow(.6, 40 + k), .02, 1.3); y += ((ph % 1) * 2 - 1) * g * .1
        y = bp(y, 180, 2600, 1)
    k = int(SR * 2); z = y[:-k].copy(); u = np.linspace(0, 1, k); z[:k] = z[:k] * u ** .5 + y[-k:] * (1 - u) ** .5; z *= .1 / np.sqrt((z ** 2).mean()); return np.where(abs(z) > .35, np.sign(z) * (.35 + .4 * np.tanh((abs(z) - .35) / .4)), z)  # all as loud as one another
def w(a):
    n, x, pk, q = a; x = x - x.mean(); x = x / max(abs(x).max(), 1e-9) * pk
    if not n.startswith(("amb", "hum")): x[-300:] *= np.linspace(1, 0, 300)
    f = f"/tmp/sfx_{n}.wav"; sf.write(f, x.astype("f4"), SR); subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", f, "-c:a", "libvorbis", "-q:a", q, f"{OUT}/{n}.ogg"]); os.remove(f); return n
if __name__ == "__main__":
    ONLY = sys.argv[2].split(",") if len(sys.argv) > 2 else None; build(); build2(); build3(); build4(); build5(); build6(); L = [(n, x, p, "3") for n, (x, p) in D.items() if n in ONLY] + [(n, x, abs(x).max(), "3") for n in ONLY if n.startswith("hum_") for x in [hum(n[4:])]] if ONLY else [(n, x, p, "3") for n, (x, p) in D.items()] + [("amb_" + n, amb(n), .5, "2") for n in ("wind", "forest", "night", "field", "city", "dead", "rain")] + [("hum_" + n, x, abs(x).max(), "3") for n in ("water", "fire", "mill", "shore", "stone", "bees") for x in [hum(n)]]
    with Pool(3) as p: print(len(p.map(w, L)))
