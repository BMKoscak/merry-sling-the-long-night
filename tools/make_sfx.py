"""Procedurally synthesise every sound effect (no third-party samples). python tools/make_sfx.py <out_dir>
Each effect gets 3 variants (name_1..3) where it plays often, so repeats never sound identical."""
import sys, os
import numpy as np
from scipy import signal
from scipy.io import wavfile

SR = 44100
OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(1)

def t(d): return np.arange(int(SR * d)) / SR
def noise(d): return rng.uniform(-1, 1, int(SR * d))
def env(d, a=0.005, decay=0.3, curve=4.0):
    x = t(d)
    e = np.minimum(x / max(a, 1e-4), 1.0) * np.exp(-np.maximum(x - a, 0) / decay * curve / 4)
    return e
def lp(x, f, o=2): b, a = signal.butter(o, min(f / (SR / 2), 0.99), 'low'); return signal.lfilter(b, a, x)
def hp(x, f, o=2): b, a = signal.butter(o, min(f / (SR / 2), 0.99), 'high'); return signal.lfilter(b, a, x)
def bp(x, f1, f2, o=2): b, a = signal.butter(o, [f1 / (SR / 2), min(f2 / (SR / 2), 0.99)], 'band'); return signal.lfilter(b, a, x)
def sweep_lp(x, f0, f1):
    out = np.zeros_like(x); n = len(x); step = 512; zi = None
    for i in range(0, n, step):
        f = f0 + (f1 - f0) * (i / n)
        b, a = signal.butter(2, min(max(f, 30) / (SR / 2), 0.99), 'low')
        if zi is None: zi = signal.lfilter_zi(b, a) * 0
        out[i:i + step], zi = signal.lfilter(b, a, x[i:i + step], zi=zi)
    return out
def pad(x, d):
    y = np.zeros(int(SR * d)); y[:min(len(x), len(y))] = x[:len(y)]; return y
def mix(*xs):
    n = max(len(x) for x in xs); y = np.zeros(n)
    for x in xs: y[:len(x)] += x
    return y
def reverb(x, size=0.6, wet=0.25):
    ir_len = int(SR * size * 2.5)
    ir = rng.normal(0, 1, ir_len) * np.exp(-np.arange(ir_len) / (SR * size * 0.5))
    ir = lp(ir, 5000); ir /= np.abs(ir).sum() ** 0.5 * 8
    w = signal.fftconvolve(x, ir)[:len(x) + ir_len]
    return mix(x * (1 - wet), w * wet * 3)
def save(name, x, gain=0.9):
    x = np.asarray(x, dtype=np.float64)
    fade = min(len(x), int(SR * 0.01)); x[-fade:] *= np.linspace(1, 0, fade)
    peak = np.max(np.abs(x)) or 1
    x = np.tanh(x / peak * 1.2) / np.tanh(1.2) * gain
    wavfile.write(os.path.join(OUT, name + '.wav'), SR, (x * 32767).astype(np.int16))

def thump(d=0.5, f0=120, f1=40):
    x = t(d); ph = 2 * np.pi * np.cumsum(np.linspace(f0, f1, len(x))) / SR
    return np.sin(ph) * env(d, 0.002, d * 0.5)

for v in range(1, 4):
    k = 1 + (v - 2) * 0.08
    # wood: sharp crack + splintery noise + hollow knocks
    crack = hp(noise(0.05), 2500) * env(0.05, 0.0005, 0.02)
    splinter = bp(noise(0.6), 800 * k, 4000) * env(0.6, 0.002, 0.18) * 0.6
    knocks = sum(np.sin(2 * np.pi * f * t(0.4)) * env(0.4, 0.001, 0.06) * 0.3 for f in rng.uniform(180, 420, 4) * k)
    save('break_wood_%d' % v, reverb(mix(crack, splinter, knocks, thump(0.3, 150 * k, 60) * 0.5), 0.3, 0.15))
    # stone: low crunch, gravel tail
    crunch = lp(noise(0.9), 1400 * k) * env(0.9, 0.003, 0.35)
    gravel = bp(noise(1.2), 1500, 6000) * (rng.uniform(0, 1, int(SR * 1.2)) > 0.985) * 1.5 * env(1.2, 0.05, 0.6)
    save('break_stone_%d' % v, reverb(mix(crunch, gravel, thump(0.6, 90 * k, 35)), 0.5, 0.2))
    # ice: glassy shards (inharmonic sines) + bright noise
    shards = sum(np.sin(2 * np.pi * f * t(1.0)) * env(1.0, 0.0005, rng.uniform(0.05, 0.3)) * rng.uniform(0.2, 0.5)
                 for f in rng.uniform(2200, 7500, 14) * k)
    save('break_ice_%d' % v, reverb(mix(hp(noise(0.25), 3000) * env(0.25, 0.0005, 0.05), shards * 0.5, thump(0.25, 200, 80) * 0.3), 0.7, 0.3))
    save('break_crate_%d' % v, reverb(mix(crack, splinter * 0.8, knocks * 1.3, thump(0.3, 130 * k, 55) * 0.6), 0.3, 0.15))
    # keg pop handled by explosion; small wood thunk too
    save('break_keg_%d' % v, mix(knocks, thump(0.4, 110, 40)))
    # hero landing thud
    save('hero_hit_%d' % v, mix(thump(0.45, 140 * k, 45), lp(noise(0.3), 900) * env(0.3, 0.001, 0.08) * 0.6), 0.8)
    # launch: elastic twang + air
    x = t(0.7)
    twang = signal.sawtooth(2 * np.pi * np.cumsum(np.linspace(220 * k, 90, len(x))) / SR) * env(0.7, 0.002, 0.2)
    air = sweep_lp(noise(0.7), 4000, 600) * env(0.7, 0.05, 0.4) * 0.8
    save('launch_%d' % v, mix(lp(twang, 1800) * 0.6, air))
    # shade death: reversed ghostly breath + falling tone
    x = t(1.2)
    ghost = bp(noise(1.2), 300, 2500) * np.linspace(0, 1, len(x)) ** 2
    fall = np.sin(2 * np.pi * np.cumsum(np.linspace(900 * k, 120, len(x))) / SR) * env(1.2, 0.3, 0.5) * 0.4
    save('shade_die_%d' % v, reverb(mix(ghost[::-1] * env(1.2, 0.01, 0.6), fall, shards[:len(x)] * 0.2), 0.8, 0.35))

# explosion: sub thump + noise body with lowpass sweep + crackle tail
d = 2.6
body = sweep_lp(noise(d), 6000, 200) * env(d, 0.003, 0.9)
crackle = hp(noise(d), 2000) * (rng.uniform(0, 1, int(SR * d)) > 0.992) * 2 * env(d, 0.2, 1.2)
save('explosion', reverb(mix(thump(1.2, 80, 25) * 1.6, body, crackle), 1.0, 0.3), 0.95)
save('slam', reverb(mix(thump(0.9, 70, 22) * 1.8, lp(noise(0.8), 600) * env(0.8, 0.002, 0.3)), 0.8, 0.25))
x = t(0.6)
save('slam_whoosh', sweep_lp(noise(0.6), 300, 5000) * np.sin(np.pi * x / 0.6) ** 2)
save('dash', mix(sweep_lp(noise(0.8), 500, 7000) * env(0.8, 0.02, 0.35), thump(0.4, 300, 80) * 0.5))
save('split', reverb(mix(*[np.sin(2 * np.pi * f * t(0.5)) * env(0.5, 0.002, 0.15) * 0.4 for f in (1318, 1568, 2093)], hp(noise(0.2), 4000) * env(0.2, 0.001, 0.05)), 0.4, 0.3))
x = t(1.6)
chimes = sum(np.sin(2 * np.pi * f * x) * env(1.6, 0.002 + i * 0.03, 0.5) * 0.25 for i, f in enumerate([1760, 2349, 2637, 3136, 3520, 4186]))
save('freeze', reverb(mix(chimes, sweep_lp(noise(1.6), 8000, 1500) * env(1.6, 0.01, 0.4) * 0.4), 1.0, 0.4))
# stretch: creaking rubber
x = t(0.8)
creak = signal.sawtooth(2 * np.pi * (60 + 30 * np.sin(2 * np.pi * 7 * x)) * x) * np.minimum(x / 0.3, 1) * np.exp(-x * 1.5)
save('stretch', lp(creak, 900) * 0.6)
# UI
save('ui_move', bp(noise(0.03), 2000, 6000) * env(0.03, 0.0005, 0.01) + np.sin(2 * np.pi * 2400 * t(0.03)) * env(0.03, 0.0005, 0.01) * 0.3, 0.4)
save('ui_confirm', reverb(mix(np.sin(2 * np.pi * 880 * t(0.4)) * env(0.4, 0.002, 0.12), pad(np.sin(2 * np.pi * 1320 * t(0.4)) * env(0.4, 0.002, 0.15), 0.4)), 0.4, 0.3), 0.55)
for i, f in enumerate([1046.5, 1318.5, 1568.0]):
    x = t(1.4)
    tone = sum(np.sin(2 * np.pi * f * h * x) / h for h in (1, 2, 3, 4.2)) * env(1.4, 0.002, 0.6)
    save('star_%d' % (i + 1), reverb(tone, 0.9, 0.4), 0.7)
save('bonus', reverb(sum(np.sin(2 * np.pi * f * t(0.8)) * env(0.8, 0.002, 0.3) for f in (1568, 2093)), 0.6, 0.3), 0.6)
# beacon ignite: big whoosh into fire roar
d = 3.0
whoosh = sweep_lp(noise(d), 200, 3000) * env(d, 0.4, 1.4)
roar = lp(noise(d), 700) * np.minimum(t(d) / 0.8, 1) * 0.6
save('beacon_ignite', reverb(mix(whoosh, roar, thump(1.5, 60, 30)), 1.2, 0.35))
save('final_blow', reverb(mix(thump(1.4, 60, 20) * 2.0, sweep_lp(noise(1.5), 8000, 100) * env(1.5, 0.002, 0.5), shards * 0.3 if len(shards) else 0), 1.6, 0.45))
save('boss_hurt', reverb(mix(bp(noise(0.8), 200, 1200) * env(0.8, 0.01, 0.3), np.sin(2 * np.pi * np.cumsum(np.linspace(300, 120, int(SR * 0.8))) / SR) * env(0.8, 0.01, 0.4)), 1.0, 0.4))
save('golem_die', reverb(mix(lp(noise(1.4), 900) * env(1.4, 0.003, 0.6), thump(1.0, 70, 25) * 1.5, shards * 0.4), 0.8, 0.3))
print('done', len(os.listdir(OUT)))
