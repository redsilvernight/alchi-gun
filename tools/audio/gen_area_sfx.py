import numpy as np, wave, os, math

SR = 44100
rng = np.random.default_rng(20260905)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "wav")


def t(dur):
    return np.arange(int(SR * dur)) / SR


def noise(dur):
    return rng.uniform(-1.0, 1.0, int(SR * dur))


def env(n, attack, decay, curve=2.0):
    a = max(1, int(SR * attack))
    e = np.zeros(n)
    a = min(a, n)
    e[:a] = np.linspace(0.0, 1.0, a)
    rest = n - a
    if rest > 0:
        e[a:] = np.linspace(1.0, 0.0, rest) ** curve
    return e


def onepole_lp(x, cutoff):
    c = np.full(len(x), float(cutoff)) if np.isscalar(cutoff) else np.asarray(cutoff, dtype=float)
    c = np.clip(c, 20.0, SR / 2.2)
    a = np.exp(-2.0 * np.pi * c / SR)
    y = np.empty(len(x))
    prev = 0.0
    for i in range(len(x)):
        prev = (1.0 - a[i]) * x[i] + a[i] * prev
        y[i] = prev
    return y


def lp(x, cutoff, poles=3):
    y = x
    for _ in range(poles):
        y = onepole_lp(y, cutoff)
    return y


def hp(x, cutoff, poles=2):
    y = x
    for _ in range(poles):
        y = y - onepole_lp(y, cutoff)
    return y


def bp(x, low, high):
    return hp(lp(x, high), low)


def sweep(dur, f0, f1, curve=2.0):
    n = int(SR * dur)
    k = np.linspace(0.0, 1.0, n) ** curve
    f = f0 + (f1 - f0) * k
    return np.sin(2.0 * np.pi * np.cumsum(f) / SR)


def square_sweep(dur, f0, f1, duty=0.5, curve=1.0):
    n = int(SR * dur)
    k = np.linspace(0.0, 1.0, n) ** curve
    f = f0 + (f1 - f0) * k
    ph = np.cumsum(f) / SR % 1.0
    return np.where(ph < duty, 1.0, -1.0)


def crush(x, bits=8, hold=2):
    y = x.copy()
    if hold > 1:
        n = (len(y) // hold) * hold
        y[:n] = np.repeat(y[:n:hold], hold)
    lv = 2 ** (bits - 1)
    return np.round(y * lv) / lv


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[: len(p)] += p
    return out


def soft_clip(x, drive=1.0):
    return np.tanh(x * drive)


def finish(x, target_rms_db, peak_ceiling=0.89, fade=0.004):
    x = np.nan_to_num(x).astype(float)
    rms = np.sqrt(np.mean(x ** 2))
    if rms > 0:
        x = x * (10 ** (target_rms_db / 20.0) / rms)
    m = np.max(np.abs(x))
    if m > peak_ceiling:
        x = np.tanh(x / m * 1.35) * (peak_ceiling / np.tanh(1.35))
    f = int(SR * fade)
    if len(x) > 2 * f:
        x[:f] *= np.linspace(0.0, 1.0, f)
        x[-f:] *= np.linspace(1.0, 0.0, f)
    return x


def save(name, x, target_rms_db):
    os.makedirs(OUT, exist_ok=True)
    x = finish(x, target_rms_db)
    data = (np.clip(x, -1.0, 1.0) * 32767).astype("<i2")
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    print(name, "%.2fs" % (len(x) / SR))


# --- FEU : whoosh d'embrasement, corps grave dominant, souffle sourd descendant ---
def feu():
    d = 0.62
    n = int(SR * d)
    k = np.linspace(0.0, 1.0, n)
    breath = noise(d) * env(n, 0.012, d, 1.6)
    breath = lp(breath, 1500 - 1050 * k)
    breath = hp(breath, 130)
    body = sweep(d, 98, 44, 1.4) * env(n, 0.004, d, 2.6) * 1.5
    flick = noise(d) * env(n, 0.002, 0.09, 3.0) * 0.45
    flick = bp(flick, 400, 1600)
    return soft_clip(mix(breath * 1.6, body, flick), 1.2)


# --- GLACE : craquement cristallin bref puis givre grave qui se fige ---
def glace():
    d = 0.75
    n = int(SR * d)
    crack = noise(d) * env(n, 0.001, 0.09, 3.2)
    crack = bp(crack, 1900, 6200) * 1.5
    shards = np.zeros(n)
    for f, delay, life in ((2480.0, 0.0, 0.34), (1880.0, 0.02, 0.42), (3320.0, 0.045, 0.26)):
        s = int(SR * delay)
        seg = int(SR * life)
        if s + seg > n:
            seg = n - s
        tone = np.sin(2.0 * np.pi * f * np.arange(seg) / SR)
        shards[s : s + seg] += tone * env(seg, 0.002, life, 2.4) * 0.3
    settle = sweep(d, 280, 150, 1.0) * env(n, 0.02, d, 2.0) * 0.5
    settle = lp(settle, 700)
    return mix(crack, crush(shards, 9, 2), settle)


# --- POISON : relachement gazeux sourd, sifflement bande etroite + bulles graves ---
def poison():
    d = 0.9
    n = int(SR * d)
    k = np.linspace(0.0, 1.0, n)
    hiss = noise(d) * env(n, 0.09, d, 1.5)
    hiss = bp(hiss, 620 + 380 * k, 3000 - 1100 * k) * 1.4
    bubbles = np.zeros(n)
    for delay, f0, f1, life in ((0.06, 330, 140, 0.16), (0.26, 270, 115, 0.19), (0.52, 385, 165, 0.14)):
        s = int(SR * delay)
        seg = int(SR * life)
        if s + seg > n:
            seg = n - s
        tone = sweep(seg / SR, f0, f1, 1.6)
        bubbles[s : s + seg] += tone * env(seg, 0.004, life, 2.2) * 0.8
    return mix(hiss * 0.8, lp(bubbles, 1400))


# --- ELECTRIQUE : decharge courte, pulse buzz clippe + crepitement contenu ---
def electrique():
    d = 0.34
    n = int(SR * d)
    k = np.linspace(0.0, 1.0, n)
    fm = onepole_lp(noise(d), 90) * 230
    ph = np.cumsum(190 + 130 * (1 - k) + fm) / SR % 1.0
    buzz = np.where(ph < 0.34, 1.0, -1.0) * env(n, 0.001, d, 3.4)
    buzz = lp(crush(buzz, 7, 3), 4200)
    crackle = noise(d) * env(n, 0.001, 0.12, 4.0)
    crackle = bp(crackle, 2400, 6800) * 1.3
    zap = sweep(d, 1900, 480, 1.2) * env(n, 0.001, 0.07, 3.0) * 0.55
    return soft_clip(mix(buzz * 0.75, crackle, zap), 1.6)


# --- EXPLOSIF : transitoire large puis chute grave et queue de decombres ---
def explosif():
    d = 0.85
    n = int(SR * d)
    k = np.linspace(0.0, 1.0, n)
    boom = sweep(d, 150, 30, 1.7) * env(n, 0.002, d, 2.2) * 2.0
    blast = noise(d) * env(n, 0.001, 0.2, 2.6)
    blast = lp(blast, 1800 - 1400 * k) * 1.3
    rumble = lp(noise(d), 180) * env(n, 0.03, d, 1.5) * 1.1
    debris = noise(d) * env(n, 0.12, d, 2.0) * 0.14
    debris = bp(debris, 700, 2400)
    return soft_clip(mix(boom, blast, rumble, debris), 1.3)


# --- Couches de persistance (rejouees tant que la zone est active) ---


def feu_loop():
    d = 0.55
    n = int(SR * d)
    bed = lp(noise(d), 700) * env(n, 0.06, d, 1.4) * 1.1
    pops = np.zeros(n)
    for delay in (0.03, 0.14, 0.21, 0.33, 0.44):
        s = int(SR * delay)
        seg = int(SR * 0.05)
        if s + seg > n:
            continue
        pops[s : s + seg] += noise(0.05) * env(seg, 0.001, 0.05, 3.0) * rng.uniform(0.35, 0.7)
    pops = bp(pops, 300, 1500)
    return mix(bed, pops)


def poison_loop():
    d = 0.72
    n = int(SR * d)
    bed = bp(noise(d), 420, 1400) * env(n, 0.1, d, 1.3) * 0.5
    blips = np.zeros(n)
    for delay, f0, f1 in ((0.08, 290, 130), (0.38, 340, 150)):
        s = int(SR * delay)
        seg = int(SR * 0.15)
        if s + seg > n:
            continue
        blips[s : s + seg] += sweep(0.15, f0, f1, 1.6) * env(seg, 0.004, 0.15, 2.2) * 0.7
    return mix(bed, lp(blips, 1300))


# --- ELECTRIQUE (eclair unitaire) : claquement bref et tres brillant, tranche du buzz de zone ---
def electrique_bolt():
    d = 0.2
    n = int(SR * d)
    k = np.linspace(0.0, 1.0, n)
    crack = noise(d) * env(n, 0.0004, 0.05, 4.8)
    crack = bp(crack, 2700, 8400) * 1.7
    snap = noise(d) * env(n, 0.0006, 0.075, 3.4)
    snap = bp(snap, 850, 2300) * 1.5
    strike = sweep(d, 4600, 780, 2.2) * env(n, 0.0005, 0.05, 3.4) * 0.75
    fm = onepole_lp(noise(d), 120) * 300
    ph = np.cumsum(340 + 220 * (1 - k) + fm) / SR % 1.0
    buzz = np.where(ph < 0.3, 1.0, -1.0) * env(n, 0.001, 0.12, 5.0)
    buzz = hp(lp(crush(buzz, 6, 2), 6200), 500) * 0.5
    body = sweep(d, 210, 78, 1.8) * env(n, 0.001, 0.065, 3.0) * 0.9
    return soft_clip(mix(crack, snap, strike, buzz, body), 1.8)


# --- GLACE (prise du gel) : etau grave qui se referme, croute qui cristallise, pas d'eclat ---
def glace_grip():
    d = 0.3
    n = int(SR * d)
    tremolo = 1.0 + 0.35 * np.sin(2.0 * np.pi * 34.0 * np.arange(n) / SR)
    creak = sweep(d, 395, 155, 1.3) * env(n, 0.006, d, 2.0) * tremolo * 1.2
    creak = lp(creak, 900)
    crust = noise(d) * env(n, 0.008, 0.19, 2.6)
    crust = bp(crust, 950, 2600) * 0.95
    crust = crush(crust, 8, 3)
    lock = noise(d) * env(n, 0.0006, 0.022, 4.5)
    lock = bp(lock, 3000, 6000) * 0.35
    return soft_clip(mix(creak, crust, lock), 1.25)


def electrique_loop():
    d = 0.24
    n = int(SR * d)
    k = np.linspace(0.0, 1.0, n)
    fm = onepole_lp(noise(d), 80) * 160
    ph = np.cumsum(215 + 85 * (1 - k) + fm) / SR % 1.0
    buzz = np.where(ph < 0.36, 1.0, -1.0) * env(n, 0.001, d, 3.6)
    buzz = lp(crush(buzz, 7, 3), 3400)
    tick = bp(noise(d), 2200, 5600) * env(n, 0.001, 0.08, 4.0) * 0.9
    return soft_clip(mix(buzz * 0.8, tick), 1.4)


if __name__ == "__main__":
    for name, fn, target_rms_db, top in (
        ("impact_area_feu", feu, -18.0, 9000.0),
        ("impact_area_glace", glace, -20.0, 11000.0),
        ("impact_area_poison", poison, -21.0, 8000.0),
        ("impact_area_electrique", electrique, -18.0, 10000.0),
        ("impact_area_explosif", explosif, -16.0, 8000.0),
        ("impact_area_feu_loop", feu_loop, -26.0, 7000.0),
        ("impact_area_poison_loop", poison_loop, -27.0, 7000.0),
        ("impact_area_electrique_loop", electrique_loop, -25.0, 9000.0),
        ("impact_area_electrique_bolt", electrique_bolt, -19.0, 13000.0),
        ("impact_area_glace_grip", glace_grip, -24.0, 7000.0),
    ):
        save(name, lp(fn(), top, 2), target_rms_db)
