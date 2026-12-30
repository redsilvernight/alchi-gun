"""Sons de la refonte : brute, Athanor, feu. Synthese seule (numpy + ffmpeg), graines fixes.

python tools/audio/gen_refonte_sfx.py <dossier wav temporaire> [cle ...]   fabrique et controle
python tools/audio/gen_refonte_sfx.py --check                              controle seul
"""
import os, re, subprocess, sys

import numpy as np

import gen_area_sfx as g
from gen_area_sfx import SR, bp, env, hp, lp, mix, noise, soft_clip, sweep

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SFX = os.path.join(ROOT, "assets", "audio", "sfx")
PEAK = 0.84  # marge : l'encodage Vorbis depasse un peu la crete du wav


def at(delay, x):
    return np.concatenate([np.zeros(int(SR * delay)), x])


def curve(d, *points):
    """Enveloppe lineaire par points (instant, niveau)."""
    ts, vs = zip(*points)
    return np.interp(np.arange(int(SR * d)) / SR, ts, vs)


def modal(d, modes):
    """Corps qui resonne : (frequence, extinction a -60 dB, niveau)."""
    ts = np.arange(int(SR * d)) / SR
    return sum(a * np.sin(2 * np.pi * f * ts) * np.exp(-6.9 * ts / life) for f, life, a in modes)


def debris(d, count, low, high, life=0.05, spread=1.6):
    """Eclats de plus en plus rares et faibles."""
    out = np.zeros(int(SR * (d + life * 2)))
    for u in np.sort(g.rng.random(count)) ** spread:
        f = g.rng.uniform(low, high)
        chip = modal(life, ((f, life, 0.6), (f * 1.53, life * 0.6, 0.35)))
        chip += bp(noise(life), f * 0.7, f * 2.2) * env(len(chip), 0.0005, life, 4.0) * 1.4
        s = int(SR * u * d)
        out[s : s + len(chip)] += chip * (1.0 - 0.8 * u) * g.rng.uniform(0.5, 1.0)
    return out


def growl(d, f0, f1, formants, rough=27.0):
    """Gorge : impulsions irregulieres passees dans des resonances fixes."""
    n = int(SR * d)
    f = np.linspace(f0, f1, n) * (1.0 + 0.35 * lp(noise(d), 14, 1) * 6)
    saw = 2.0 * (np.cumsum(f) / SR % 1.0) - 1.0
    saw *= 1.0 + 0.45 * np.sin(2 * np.pi * rough * np.arange(n) / SR)
    saw += noise(d) * 0.25
    spec, freqs = np.fft.rfft(saw), np.fft.rfftfreq(n, 1 / SR)
    gain = sum(a / (1.0 + ((freqs - fc) / bw) ** 2) for fc, bw, a in formants)
    return np.fft.irfft(spec * gain, n)


def furnace(d, bright=1.0):
    """Souffle de fournaise : la matiere commune a tous les sons de l'Athanor."""
    flutter = 1.0 + 0.4 * lp(noise(d), 18, 1) * 7
    return bp(noise(d), 110, 900 * bright) * 2.2 * flutter


def brute_windup():
    d = 0.7
    throat = growl(d, 58, 92, ((290, 110, 1.0), (720, 170, 0.6), (1500, 300, 0.16)))
    throat *= curve(d, (0, 0), (0.025, 0.55), (0.45, 1.0), (0.6, 0.9), (d, 0))
    k = np.linspace(0, 1, int(SR * d))
    breath = bp(noise(d), 380 + 420 * k, 1300 + 1500 * k)
    breath *= curve(d, (0, 0.1), (0.3, 0.35), (0.62, 1.0), (d - 0.02, 0))
    return soft_clip(mix(throat * 1.5, breath * 1.1), 1.2)


def brute_slam():
    d = 0.75
    n = int(SR * d)
    thud = sweep(d, 135, 38, 0.7) * env(n, 0.001, d, 3.2) * 1.7
    slap = bp(noise(d), 300, 2600) * env(n, 0.0005, d, 26.0) * 3.0
    stone = modal(d, ((187, 0.22, 0.7), (311, 0.16, 0.6), (468, 0.12, 0.5), (742, 0.07, 0.4)))
    dust = lp(noise(d), 420) * env(n, 0.01, d, 3.0) * 1.6
    return soft_clip(mix(thud, slap, stone, dust, at(0.05, debris(0.5, 13, 380, 1500)) * 0.4), 1.3)


def creature_shatter():
    d = 0.4
    n = int(SR * d)
    thump = sweep(0.16, 210, 70, 0.8) * env(int(SR * 0.16), 0.001, 0.16, 2.2) * 1.0
    snap = bp(noise(d), 700, 4200) * env(n, 0.0005, d, 18.0) * 2.2
    wet = bp(noise(d), 250, 900) * env(n, 0.004, d, 5.0) * 1.2
    return soft_clip(mix(thump, snap, wet, debris(0.27, 24, 750, 2300, 0.045, 1.2) * 0.75), 1.2)


def athanor_intro():
    d = 1.95  # rugissement sur l'image 11 (1,1 s), la queue depasse l'animation
    n = int(SR * d)
    spark = bp(noise(0.12), 900, 4000) * env(int(SR * 0.12), 0.0005, 0.12, 6.0) * 1.0
    catch = furnace(d, 1.0) * curve(d, (0, 0), (0.05, 0.05), (0.16, 0.55), (0.4, 0.22), (0.95, 0.6), (1.1, 1.0), (1.35, 0.8), (d, 0))
    fire = debris(1.0, 16, 500, 1500, 0.03, 1.0) * 0.3
    roar_d = d - 1.02
    roar = growl(roar_d, 82, 44, ((210, 90, 1.0), (540, 140, 0.7), (1150, 260, 0.25)), 31.0)
    roar *= curve(roar_d, (0, 0), (0.08, 1.0), (0.4, 0.75), (roar_d, 0))
    thump = sweep(0.5, 105, 40, 0.8) * env(int(SR * 0.5), 0.004, 0.5, 2.0)
    return soft_clip(mix(spark, catch, fire, at(1.02, roar * 2.0), at(1.08, thump * 0.9)), 1.2)[:n]


def athanor_charge():
    d = 1.1  # elan 0,73 s, depart, puis la fonte racle
    n = int(SR * d)
    k = np.clip(np.arange(n) / SR / 0.73, 0, 1)
    pumps = 0.7 + 0.3 * np.cos(2 * np.pi * 3.4 * np.arange(n) / SR * (0.7 + 0.6 * k)) ** 2
    bellows = bp(noise(d), 130 + 260 * k, 520 + 1500 * k) * 2.0 * pumps
    bellows *= curve(d, (0, 0), (0.03, 0.25), (0.7, 1.0), (0.85, 0.7), (d, 0))
    drone = growl(d, 48, 105, ((240, 100, 1.0), (610, 150, 0.4)), 22.0)
    drone *= curve(d, (0, 0), (0.05, 0.3), (0.73, 0.9), (d, 0))
    scrape = np.zeros(n)
    s = 0.42
    while s < d - 0.12:  # accroche-glisse : la patte de fonte saute sur la pierre
        grit = modal(0.09, ((412, 0.08, 0.5), (967, 0.07, 0.4), (1590, 0.05, 0.25)))
        grit += bp(noise(0.09), 700, 2600) * env(len(grit), 0.001, 0.09, 3.0) * 1.2
        i = int(SR * s)
        scrape[i : i + len(grit)] += grit * g.rng.uniform(0.6, 1.0) * np.interp(s, (0.42, 0.75, d), (0.25, 1.0, 0.15))
        s += g.rng.uniform(0.022, 0.045)
    return soft_clip(mix(bellows, drone * 1.3, scrape * 0.75), 1.1)


def athanor_impact():
    d = 0.95
    n = int(SR * d)
    iron = modal(d, ((143, 0.8, 0.6), (236, 0.75, 0.7), (377, 0.7, 0.8), (594, 0.6, 0.8), (871, 0.5, 0.65), (1327, 0.35, 0.5), (2010, 0.22, 0.35)))
    thud = sweep(0.5, 120, 36, 0.7) * env(int(SR * 0.5), 0.001, 0.5, 3.4) * 1.1
    slap = bp(noise(d), 350, 3400) * env(n, 0.0005, d, 30.0) * 3.0
    return soft_clip(mix(iron, thud, slap, at(0.06, debris(0.6, 14, 350, 1300)) * 0.4), 1.4)


def athanor_spit():
    d = 0.55
    n = int(SR * d)
    k = np.linspace(0, 1, n)
    cough = growl(d, 130, 62, ((330, 120, 1.0), (820, 180, 0.6)), 38.0) * env(n, 0.003, d, 4.0) * 2.4
    puff = bp(noise(d), 260, 2600 - 1900 * k ** 0.6) * env(n, 0.002, d, 3.4) * 2.2
    push = sweep(0.22, 175, 62, 0.8) * env(int(SR * 0.22), 0.002, 0.22, 2.0) * 1.1
    return soft_clip(mix(cough, puff, push, at(0.05, debris(0.4, 11, 700, 1900, 0.025, 1.1)) * 0.45), 1.2)


def athanor_phase():
    d = 1.35  # rupture sur l'image 6 (0,6 s)
    out = np.zeros(int(SR * d))
    for when, level in ((0.0, 0.35), (0.19, 0.4), (0.34, 0.55), (0.45, 0.6), (0.53, 0.75)):
        crack = modal(0.12, ((g.rng.uniform(260, 420), 0.09, 0.6), (g.rng.uniform(600, 900), 0.06, 0.5)))
        crack += bp(noise(0.12), 500, 3200) * env(len(crack), 0.0005, 0.12, 8.0) * 2.0
        out = mix(out, at(when, crack * level))
    strain = growl(0.6, 45, 88, ((230, 90, 1.0), (560, 120, 0.4)), 19.0) * curve(0.6, (0, 0), (0.05, 0.25), (0.6, 0.9))
    tail = d - 0.6
    n = int(SR * tail)
    burst = sweep(tail, 130, 36, 0.6) * env(n, 0.001, tail, 3.0) * 1.7
    burst += bp(noise(tail), 300, 3000) * env(n, 0.0005, tail, 22.0) * 2.6
    k = np.linspace(0, 1, n)
    steam = bp(noise(tail), 900 - 500 * k, 4600 - 3000 * k) * curve(tail, (0, 0.5), (0.05, 1.0), (0.3, 0.55), (tail, 0)) * 1.1
    return soft_clip(mix(out, strain, at(0.6, burst + steam), at(0.63, debris(0.5, 13, 350, 1400)) * 0.5)[: int(SR * d)], 1.2)


def athanor_death():
    d = 2.3  # chute sur l'image 6 (0,6 s), extinction bien apres l'animation
    n = int(SR * d)
    moan = growl(0.75, 96, 40, ((230, 90, 1.0), (590, 140, 0.6), (1100, 250, 0.2)), 24.0)
    moan *= curve(0.75, (0, 0), (0.02, 0.9), (0.45, 0.6), (0.75, 0)) * 1.7
    fall = d - 0.6
    m = int(SR * fall)
    crash = sweep(0.9, 115, 32, 0.6) * env(int(SR * 0.9), 0.001, 0.9, 2.6) * 1.8
    iron = modal(fall, ((131, 0.8, 0.8), (219, 0.6, 0.6), (352, 0.5, 0.5), (561, 0.3, 0.4), (836, 0.2, 0.3)))
    slap = bp(noise(fall), 300, 3000) * env(m, 0.0005, fall, 34.0) * 2.8
    second = at(0.21, bp(noise(0.3), 200, 1500) * env(int(SR * 0.3), 0.001, 0.3, 6.0) * 1.6 + modal(0.3, ((173, 0.25, 0.7), (290, 0.2, 0.5))))
    fire = furnace(d, 0.9) * curve(d, (0, 0.35), (0.5, 0.45), (0.65, 0.8), (1.0, 0.4), (1.6, 0.16), (d, 0))
    k = np.linspace(0, 1, m)
    hiss = bp(noise(fall), 700, 3600 - 2400 * k) * curve(fall, (0, 0), (0.25, 0.3), (0.6, 0.22), (fall, 0))
    parts = mix(crash, iron, slap, second, at(0.05, debris(1.1, 26, 300, 1300)) * 0.55, hiss)
    return soft_clip(mix(moan, fire, at(0.6, parts))[:n], 1.2)


def fire_feu():
    d = 0.3
    n = int(SR * d)
    k = np.linspace(0, 1, n)
    whoosh = bp(noise(d), 320, 2900 - 2100 * k ** 0.7) * env(n, 0.006, d, 2.6) * 2.0
    flick = bp(noise(d), 1100, 3600) * env(n, 0.0005, d, 24.0) * 1.3
    body = sweep(d, 215, 88, 0.8) * env(n, 0.002, d, 5.0) * 0.5
    return soft_clip(mix(whoosh, flick, body), 1.2)


def impact_feu():
    d = 0.36
    n = int(SR * d)
    k = np.linspace(0, 1, n)
    slap = bp(noise(d), 450, 2800) * env(n, 0.0005, d, 20.0) * 2.0
    bloom = bp(noise(d), 160, 1700 - 1200 * k) * env(n, 0.008, d, 2.8) * 2.3
    body = sweep(d, 150, 58, 0.9) * env(n, 0.001, d, 4.4) * 0.8
    return soft_clip(mix(slap, bloom, body, at(0.04, debris(0.24, 6, 650, 1600, 0.022, 1.0)) * 0.5), 1.2)


def status_feu_loop():
    """Boucle circulaire : le bruit est filtre par FFT et les crepitements repassent par le debut."""
    d = 2.4
    n = int(SR * d)
    freqs = np.fft.rfftfreq(n, 1 / SR)
    gain = (freqs / 190) ** 2 / (1 + (freqs / 190) ** 2) / (1 + (freqs / 620) ** 2)
    bed = np.fft.irfft(np.fft.rfft(noise(d)) * gain, n)
    phase = 2 * np.pi * np.arange(n) / n
    bed *= 1 + 0.22 * np.sin(5 * phase + 0.7) + 0.16 * np.sin(11 * phase + 2.1) + 0.1 * np.sin(23 * phase)
    pops = np.zeros(n)
    for start in np.linspace(0, n, 19, endpoint=False) + g.rng.uniform(-0.05, 0.05, 19) * SR:
        pop = debris(0.001, 1, 600, 1500, 0.02) * g.rng.uniform(0.4, 1.3)
        pops[(int(start) + np.arange(len(pop))) % n] += pop
    return bed * 2.2 + pops


# cle : (fabrique, RMS vise en dB, coupe-haut en Hz)
SOUNDS = {
    "enemy_brute_windup": (brute_windup, -19.0, 7000),
    "enemy_brute_slam": (brute_slam, -16.0, 7000),
    "creature_shatter": (creature_shatter, -18.0, 9000),
    "boss_athanor_intro": (athanor_intro, -17.5, 8000),
    "boss_athanor_charge": (athanor_charge, -18.0, 8000),
    "boss_athanor_impact": (athanor_impact, -17.0, 9000),
    "boss_athanor_spit": (athanor_spit, -18.0, 8000),
    "boss_athanor_phase": (athanor_phase, -17.5, 9000),
    "boss_athanor_death": (athanor_death, -18.0, 8000),
    "fire_mixture_feu": (fire_feu, -19.0, 8000),
    "impact_feu": (impact_feu, -18.0, 8000),
    "status_feu_loop": (status_feu_loop, -27.0, 7000),
}
NEIGHBOURS = (
    "cry_melee_brute", "enemy_attack_melee", "hit_enemy", "death", "cry_boss", "boss_attack_ranged", "boss_phase",
    "boss_death", "fire_water", "fire_mixture", "impact_mixture", "impact_area_explosif", "impact_area_feu", "impact_area_feu_loop",
)


def write(folder, name):
    fn, rms_db, top = SOUNDS[name]
    g.rng = np.random.default_rng(sum(name.encode()) + 20261230)
    x = fn()
    if name.endswith("_loop"):
        x = x * 10 ** (rms_db / 20) / np.sqrt(np.mean(x ** 2))  # ni fondu ni filtre : raccord intact
    else:
        x = g.finish(lp(x, top, 2), rms_db, PEAK, 0.0008)
        n = int(SR * 0.03)
        x[-n:] *= np.linspace(1, 0, n)
    wav, ogg = os.path.join(folder, name + ".raw"), os.path.join(SFX, name + ".ogg")
    (np.clip(x, -1, 1) * 32767).astype("<i2").tofile(wav)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", wav,
                    "-c:a", "libvorbis", "-q:a", "5", "-fflags", "+bitexact", "-flags:a", "+bitexact", ogg], check=True)


def decode(name):
    path = next(p for p in (os.path.join(SFX, name + e) for e in (".ogg", ".wav")) if os.path.exists(p))
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-rematrix_maxval", "1", "-ar", str(SR), "-f", "f32le", "-"],
                         check=True, capture_output=True).stdout
    return np.frombuffer(raw, "<f4").astype(float)


def loudness(x, window=0.1):
    """Niveau percu : RMS maximal sur 100 ms apres ponderation K approchee (coupe-bas 60 Hz, +4 dB au-dessus de 1,7 kHz)."""
    spec, f = np.fft.rfft(x, len(x) + SR), np.fft.rfftfreq(len(x) + SR, 1 / SR)
    r = (f / 1700) ** 4
    y = np.fft.irfft(spec * (f ** 2 / (f ** 2 + 60 ** 2)) * np.sqrt((1 + 2.51 * r) / (1 + r)))
    power = np.convolve(y ** 2, np.ones(int(SR * window)) / int(SR * window), "valid")
    return 10 * np.log10(power.max() + 1e-12)


def check():
    with open(os.path.join(ROOT, "scripts", "autoload", "audio_mix.gd"), encoding="utf-8") as f:
        block = f.read().split("SFX_GAIN_DB")[1].split("}")[0]
    gains = {k: float(v) for k, v in re.findall(r'"(\w+)": (-?[\d.]+)', block)}
    failed = []
    print("%-22s %5s %6s %6s %5s %7s %6s" % ("cle", "duree", "crete", "RMS", "gain", "en jeu", "att ms"))
    for name in NEIGHBOURS + tuple(SOUNDS):
        x = decode(name)
        peak = 20 * np.log10(np.abs(x).max())
        rms = 10 * np.log10(np.mean(x ** 2))
        onset = np.argmax(np.abs(x) > np.abs(x).max() * 0.1) / SR * 1000
        gain = gains.get(name, 0.0)
        print("%-22s %5.2f %6.1f %6.1f %5.1f %7.1f %6.1f" % (name, len(x) / SR, peak, rms, gain, loudness(x) + gain, onset))
        if name in SOUNDS:
            end = 20 * np.log10(np.abs(x[-int(SR * 0.005):]).max() + 1e-9) - peak
            jump, usual = abs(x[0] - x[-1]), np.percentile(np.abs(np.diff(x)), 99.5)
            loop = name.endswith("_loop")
            if peak > -1.0 or onset > 20 or name not in gains or (jump > usual if loop else end > -40):
                failed.append("%s crete %.1f attaque %.0f fin %.0f saut %.4f/%.4f" % (name, peak, onset, end, jump, usual))
    print("REFUS\n" + "\n".join(failed) if failed else "OK : %d sons" % len(SOUNDS))
    return 1 if failed else 0


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    if sys.argv[1] != "--check":
        os.makedirs(sys.argv[1], exist_ok=True)
        for key in sys.argv[2:] or SOUNDS:
            write(sys.argv[1], key)
    sys.exit(check())
