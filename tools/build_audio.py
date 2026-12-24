"""Synthesizes all sound effects and the biome music loops (original, royalty-free).

Usage: python tools/build_audio.py      (needs numpy and ffmpeg)
"""
import subprocess, wave
from pathlib import Path
import numpy as np

SR = 44100
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio"
OUT.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(7)


def T(d): return np.arange(int(SR * d)) / SR
def env(d, a=0.004, p=4.0): t = T(d); return np.minimum(t / a, 1) * np.exp(-p * t / d) * np.minimum((d - t) / 0.006, 1).clip(0)
def sweep(d, f0, f1, shape="sine", curve=1.0):
    t = T(d) / d
    f = f0 * (f1 / f0) ** (t ** curve)
    ph = np.cumsum(f) / SR
    if shape == "square": return np.sign(np.sin(2 * np.pi * ph)) * 0.6
    if shape == "tri": return 2 * np.abs(2 * (ph % 1) - 1) - 1
    if shape == "saw": return 2 * (ph % 1) - 1
    return np.sin(2 * np.pi * ph)
def lp(x, fc):
    k = 1 - np.exp(-2 * np.pi * np.broadcast_to(fc, x.shape) / SR); y = np.empty_like(x); s = 0.0
    for i in range(len(x)): s += k[i] * (x[i] - s); y[i] = s
    return y
def noise(d): return rng.uniform(-1, 1, int(SR * d))
def mix(*xs):
    n = max(len(x) for x in xs); o = np.zeros(n)
    for x in xs: o[:len(x)] += x
    return o
def at(x, delay): return np.concatenate([np.zeros(int(SR * delay)), x])
def save(name, x, peak=0.8):
    x = np.tanh(x * 1.1); x = x / (np.abs(x).max() + 1e-9) * peak
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype("<i2").tobytes())
def note(d, f, shape="tri", p=4.0): return sweep(d, f, f, shape) * env(d, p=p)
def shot(d, body0, body1, crack, thump=0.8):
    return mix(lp(noise(d), np.linspace(crack, 300, int(SR * d))) * env(d, 0.001, 7), sweep(d, body0, body1, "tri") * env(d, 0.001, 6) * thump)

save("jump", sweep(0.16, 260, 620, "tri", 0.7) * env(0.16, p=3), 0.5)
save("land", lp(noise(0.08), 700) * env(0.08, p=5) + sweep(0.08, 150, 70) * env(0.08), 0.5)
save("shoot", shot(0.2, 420, 80, 7000))
save("shoot_revolver", shot(0.34, 300, 50, 6000, 1.1))
save("shoot_shotgun", mix(shot(0.34, 220, 40, 4500, 1.2), at(shot(0.1, 500, 200, 5000) * 0.3, 0.2)))
save("shoot_ball", sweep(0.2, 180, 480, "tri", 0.5) * env(0.2, p=4) + sweep(0.2, 90, 240) * env(0.2))
save("shoot_bubble", mix(*[at(sweep(0.09, 500 + i * 190, 1100 + i * 160) * env(0.09, p=3), i * 0.035) for i in range(3)]), 0.6)
save("shoot_boomerang", lp(noise(0.3), 1400 + 900 * np.sin(2 * np.pi * 17 * T(0.3))) * env(0.3, 0.02, 3), 0.6)
save("shoot_rail", mix(sweep(0.4, 2600, 180, "saw", 0.5) * env(0.4, 0.001, 5) * 0.6, shot(0.4, 160, 40, 9000)))
save("shoot_freeze", mix(*[at(note(0.25, f, "sine", 6), i * 0.02) for i, f in enumerate([2093, 2637, 3136])], shot(0.12, 700, 300, 8000) * 0.4), 0.55)
save("shoot_flame", lp(noise(0.28), 1100) * env(0.28, 0.03, 3), 0.5)
save("shoot_zapper", sweep(0.2, 1300, 240, "square", 0.6) * env(0.2, 0.001, 4) * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 60 * T(0.2)))), 0.45)
save("shoot_rocket", mix(shot(0.5, 140, 45, 2200, 1.2), lp(noise(0.5), 1800) * env(0.5, 0.06, 3) * 0.6))
save("shoot_minigun", shot(0.09, 520, 160, 8000), 0.6)
save("shoot_cosmic", sweep(0.34, 880, 110, "sine", 0.6) * env(0.34, p=4) * (1 + 0.5 * np.sin(2 * np.pi * 28 * T(0.34))), 0.6)
save("shoot_crossbow", mix(sweep(0.12, 900, 180, "tri") * env(0.12, 0.001, 6), at(lp(noise(0.06), 2500) * env(0.06, p=6), 0.02)), 0.6)
save("ricochet", sweep(0.22, 2900, 1500, "sine", 0.5) * env(0.22, 0.001, 6) + lp(noise(0.22), 6000) * env(0.22, 0.001, 25) * 0.6, 0.55)
save("coin", mix(note(0.07, 1318, "square", 3), at(note(0.2, 1760, "square", 5), 0.05)), 0.4)
save("gem", mix(*[at(note(0.25, f, "tri", 5), i * 0.05) for i, f in enumerate([1046, 1318, 1568, 2093])]), 0.55)
save("powerup", mix(*[at(note(0.22, f, "square", 4) * 0.6 + note(0.22, f / 2, "tri", 3), i * 0.06) for i, f in enumerate([523, 659, 784, 1046])]), 0.55)
save("kill", mix(sweep(0.2, 700, 90, "square", 0.6) * env(0.2, p=5) * 0.6, lp(noise(0.2), 2600) * env(0.2, p=7)), 0.65)
save("close", sweep(0.2, 900, 2400, "sine", 0.6) * env(0.2, 0.03, 3), 0.5)
save("explode", mix(lp(noise(0.8), np.linspace(2600, 120, int(SR * 0.8))) * env(0.8, 0.002, 5) * 1.5, sweep(0.8, 120, 28) * env(0.8, 0.002, 4)), 0.9)
save("hurt", mix(sweep(0.5, 520, 70, "saw", 0.7) * env(0.5, 0.002, 4) * 0.7, lp(noise(0.5), 1800) * env(0.5, 0.001, 9), at(sweep(0.3, 260, 60, "tri") * env(0.3), 0.12)), 0.9)
save("shield_break", mix(*[at(note(0.3, f, "sine", 7), i * 0.012) for i, f in enumerate([3100, 2480, 3720, 1980])], lp(noise(0.3), 7000) * env(0.3, 0.001, 9) * 0.8), 0.7)
save("spring", sweep(0.3, 180, 760, "tri", 0.5) * env(0.3, p=3) * (1 + 0.35 * np.sin(2 * np.pi * 34 * T(0.3))), 0.6)
save("crack", mix(*[at(lp(noise(0.05), 3000) * env(0.05, 0.001, 6), d) for d in (0, 0.05, 0.08)]), 0.55)
save("crumble", mix(*[at(lp(noise(0.12), 900 + 200 * i) * env(0.12, 0.001, 5), i * 0.05) for i in range(6)]), 0.6)
save("lunge", sweep(0.24, 240, 660, "saw", 0.7) * env(0.24, 0.02, 3), 0.4)
save("biome", mix(*[note(1.3, f, "tri", 3) for f in (220, 277.2, 329.6, 440)], at(note(0.9, 659.3, "tri", 3), 0.16)), 0.65)
save("event", mix(note(0.16, 740, "square", 3), at(note(0.16, 740, "square", 3), 0.18), at(note(0.35, 988, "square", 4), 0.36)), 0.45)
save("boss", mix(*[note(1.4, f, "saw", 2.4) for f in (55, 58.3, 82.4)], sweep(1.4, 70, 40) * env(1.4, 0.05, 2)), 0.8)
save("boss_hit", mix(sweep(0.18, 340, 90, "square") * env(0.18, p=5), lp(noise(0.18), 3000) * env(0.18, 0.001, 6)), 0.7)
save("boss_down", mix(*[at(note(0.5, f, "square", 4) * 0.5 + note(0.5, f / 2, "tri", 3), i * 0.11) for i, f in enumerate([392, 523, 659, 784, 1046])], lp(noise(0.9), 1500) * env(0.9, 0.001, 4)), 0.8)
save("click", note(0.05, 880, "tri", 4) + lp(noise(0.05), 4000) * env(0.05, 0.001, 10) * 0.4, 0.45)
save("deny", mix(note(0.1, 220, "square", 3), at(note(0.16, 165, "square", 4), 0.09)), 0.4)
save("buy", mix(note(0.08, 988, "square", 3), at(note(0.3, 1318, "square", 5), 0.07), at(lp(noise(0.1), 8000) * env(0.1, p=8) * 0.4, 0.07)), 0.5)
save("unlock", mix(*[at(note(0.6, f, "tri", 4) + note(0.6, f * 2, "sine", 6) * 0.4, i * 0.09) for i, f in enumerate([523, 659, 784, 1046, 1318])]), 0.65)
save("perk", mix(*[at(note(0.4, f, "tri", 4), i * 0.05) for i, f in enumerate([440, 554, 659, 880])]), 0.55)
save("tick", note(0.03, 1500, "square", 4), 0.3)

# --- Music ------------------------------------------------------------------
def hz(m): return 440 * 2 ** ((m - 69) / 12)
def kick(): return sweep(0.26, 150, 42, "sine", 0.4) * env(0.26, 0.001, 4) * 1.2
def snare(): return lp(noise(0.18), 5200) * env(0.18, 0.001, 6) * 0.7 + sweep(0.18, 240, 150, "tri") * env(0.18, 0.001, 7) * 0.4
def hat(): x = noise(0.05); return (x - lp(x, 6500)) * env(0.05, 0.001, 6) * 0.35


def song(name, bpm, chords, bass_pat, arp_pat, lead, lead_shape, drums, arp_shape="tri", swing=0.0):
    """chords: list of MIDI triads, one per bar. Patterns are 16th-note strings or lists."""
    s16 = 60 / bpm / 4; bars = len(chords); n = int(SR * s16 * 16 * bars)
    L, R = np.zeros(n + SR * 3), np.zeros(n + SR * 3)
    def put(x, step, gain, pan=0.0):
        i = int(SR * (step + (swing if int(step) % 2 else 0)) * s16)
        L[i:i + len(x)] += x * gain * (1 - max(0, pan)); R[i:i + len(x)] += x * gain * (1 + min(0, pan))
    K, S, H = kick(), snare(), hat()
    for b, ch in enumerate(chords):
        o = b * 16
        for i, c in enumerate(bass_pat):
            if c != ".":
                m = ch[0] - 24 + (12 if c == "8" else 7 if c == "5" else 0)
                d = s16 * 1.8
                put(lp(sweep(d, hz(m), hz(m), "saw") * env(d, 0.004, 2), 620), o + i, 0.62)
        for i, c in enumerate(arp_pat):
            if c != ".":
                k = int(c); m = ch[k % 3] + 12 * (k // 3)
                put(note(s16 * 1.7, hz(m), arp_shape, 4), o + i, 0.17, 0.45 if i % 2 else -0.45)
        for f in ch:
            d = s16 * 16; t = T(d)
            pad = (np.sin(2 * np.pi * hz(f) * t) + np.sin(2 * np.pi * hz(f) * 1.004 * t)) * np.minimum(t / 0.3, 1) * np.minimum((d - t) / 0.3, 1)
            put(pad, o, 0.045)
        for i in range(16):
            for smp, pat, g in ((K, drums[0], 0.85), (S, drums[1], 0.6), (H, drums[2], 0.5)):
                p = pat[(b % (len(pat) // 16)) * 16 + i]
                if p == "x": put(smp, o + i, g)
    for step, length, m in lead:
        d = s16 * length * 0.95; t = T(d)
        ph = 2 * np.pi * np.cumsum(hz(m) * (1 + 0.005 * np.sin(2 * np.pi * 5.5 * t) * np.minimum(t / 0.25, 1))) / SR
        w = np.sign(np.sin(ph)) * 0.35 if lead_shape == "square" else np.sin(ph) + 0.3 * np.sin(2 * ph)
        x = lp(w * env(d, 0.01, 1.6), 3200)
        put(x, step, 0.26, 0.1); put(x, step + 3, 0.09, -0.5)
    for ch in (L, R): ch[:SR * 3] += ch[n:n + SR * 3]      # wrap tails so the loop is seamless
    a = np.stack([L[:n], R[:n]], 1); a = np.tanh(a * 0.9); a = a / np.abs(a).max() * 0.82
    tmp = OUT / f"_{name}.wav"
    with wave.open(str(tmp), "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((a * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", str(tmp), "-c:a", "libvorbis", "-q:a", "4", str(OUT / f"music_{name}.ogg")], check=True)
    tmp.unlink()


Am, F, C, G, Dm, Em, E = (57, 60, 64), (53, 57, 60), (55, 60, 64), (55, 59, 62), (50, 53, 57), (52, 55, 59), (52, 56, 59)
melA = [(0, 6, 76), (6, 2, 74), (8, 4, 72), (12, 4, 69), (16, 6, 72), (22, 2, 74), (24, 8, 69), (32, 6, 76), (38, 2, 79), (40, 4, 76), (44, 4, 72), (48, 12, 74),
        (64, 6, 76), (70, 2, 74), (72, 4, 72), (76, 4, 69), (80, 6, 72), (86, 2, 74), (88, 8, 77), (96, 4, 76), (100, 4, 72), (104, 4, 71), (108, 4, 69), (112, 14, 69)]
song("fungus", 112, [Am, F, C, G, Am, F, E, Am] * 2, "0.....0.5...8...", "0.1.2.1.3.2.1.2.", melA, "sine",
     ("x.......x..x....", "....x.......x...", "..x...x...x...x."), "sine", 0.18)
melC = [(0, 3, 74), (3, 3, 77), (6, 2, 81), (8, 8, 79), (16, 3, 77), (19, 3, 74), (22, 2, 72), (24, 8, 74), (32, 3, 74), (35, 3, 77), (38, 2, 81), (40, 4, 82), (44, 4, 81), (48, 12, 76)]
Bb, A = (58, 62, 65), (57, 61, 64)
song("clock", 132, [Dm, Dm, Bb, A, Dm, F, Bb, A] * 2, "0.0.8.0.0.0.5.8.", "0212321202123212", melC + [(s + 64, l, m) for s, l, m in melC] , "square",
     ("x...x...x...x...", "....x.......x..x", "x.x.x.x.x.x.x.xx"), "tri")
melV = [(0, 12, 71), (12, 4, 74), (16, 14, 78), (32, 12, 76), (44, 4, 74), (48, 14, 71), (64, 12, 74), (76, 4, 76), (80, 14, 79), (96, 8, 78), (104, 8, 74), (112, 14, 76)]
Gm7, D, Bm = (55, 59, 62), (50, 54, 57), (59, 62, 66)
song("void", 98, [Em, Bm, C, D, Em, Gm7, C, D] * 2, "0.......8.....5.", "0123454321234543", melV, "sine",
     ("x.........x.....", "........x.......", "..x...x...x..xx."), "sine")
melB = [(0, 2, 69), (3, 2, 69), (6, 2, 72), (8, 6, 71), (16, 2, 69), (19, 2, 69), (22, 2, 67), (24, 6, 69), (32, 2, 69), (35, 2, 69), (38, 2, 74), (40, 6, 72), (48, 4, 71), (52, 4, 68), (56, 8, 64)]
song("boss", 148, [Am, Am, F, E] * 2, "0.00.08.0.00.05.", "0.2.1.2.0.2.1.3.", melB + [(s + 64, l, m + (0 if s < 32 else 0)) for s, l, m in melB], "square",
     ("x..x..x.x..x..x.", "....x.......x...", "x.x.x.x.x.x.x.x."), "square")
subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", str(OUT.parent.parent / "legacy/Audio/bullet_well_bgm.wav"), "-c:a", "libvorbis", "-q:a", "4", str(OUT / "music_brick.ogg")], check=True)
print("ok")
