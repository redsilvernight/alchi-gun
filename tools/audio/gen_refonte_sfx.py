"""Sons de la refonte : mixtures, boss, ennemis. Synthese seule (numpy + ffmpeg), graines fixes.

python tools/audio/gen_refonte_sfx.py <dossier wav temporaire> [cle ...]   fabrique et controle
python tools/audio/gen_refonte_sfx.py --check                              controle seul
python tools/audio/gen_refonte_sfx.py --preview <sortie.ogg>               piste d'ecoute et liste minutee
"""
import os, re, subprocess, sys

import numpy as np

import gen_area_sfx as g
from gen_area_sfx import SR, bp, env, hp, lp, mix, noise, soft_clip, sweep

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SFX = os.path.join(ROOT, "assets", "audio", "sfx")
LEVEL = -11.0  # niveau percu des fichiers avant le gain de audio_mix.gd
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
    whoosh = bp(noise(d), near(320), near(2900, 0.1) - 2100 * k ** 0.7) * env(n, 0.006, d, 2.6) * 2.0
    flick = bp(noise(d), 1100, 3600) * env(n, 0.0005, d, 24.0) * 1.3
    body = sweep(d, near(215), near(88), 0.8) * env(n, 0.002, d, 5.0) * 0.5
    return soft_clip(mix(whoosh, flick, body), 1.2)


def impact_feu():
    d = 0.36
    n = int(SR * d)
    k = np.linspace(0, 1, n)
    slap = bp(noise(d), 450, 2800) * env(n, 0.0005, d, 20.0) * 2.0
    bloom = bp(noise(d), 160, near(1700, 0.1) - 1200 * k) * env(n, 0.008, d, 2.8) * 2.3
    body = sweep(d, near(150), near(58), 0.9) * env(n, 0.001, d, 4.4) * 0.8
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


def ring(n, *parts):
    """Boucle circulaire : chaque (instant, son) qui depasse la fin repasse par le debut."""
    out = np.zeros(n)
    for when, x in parts:
        np.add.at(out, (int(SR * when) + np.arange(len(x))) % n, x)
    return out


def ring_noise(n, low, high):
    """Bruit filtre par FFT, donc sans raccord."""
    f = np.fft.rfftfreq(n, 1 / SR)
    gain = (f / low) ** 2 / (1 + (f / low) ** 2) / (1 + (f / high) ** 4)
    return np.fft.irfft(np.fft.rfft(g.rng.uniform(-1, 1, n)) * gain, n)


def near(value, spread=0.08):
    """Ecart propre a chaque variante."""
    return value * g.rng.uniform(1 - spread, 1 + spread)


def crystal(f, life):
    """Glace : partiels inharmoniques aigus, attaque seche."""
    x = modal(life, ((f, life, 0.6), (f * 1.58, life * 0.7, 0.4), (f * 2.41, life * 0.45, 0.25)))
    x[: int(SR * 0.004)] += g.rng.uniform(-1, 1, int(SR * 0.004)) * 0.9
    return x


def bubble(f, d, rise=2.0):
    """Liquide epais : la hauteur monte quand la bulle creve."""
    n = int(SR * d)
    return sweep(d, f, f * rise, 1.7) * env(n, 0.004, d, 1.4)


def crack(d=0.03):
    """Electrique : claquement large et tres court."""
    n = int(SR * d)
    return (hp(noise(d), 1500, 1) * 1.3 + np.sign(sweep(d, 3400, 500, 0.5)) * 0.6) * env(n, 0.0003, d, 3.0)


def buzz(d, f):
    """Electrique : arc a front raide, hauteur instable."""
    n = int(SR * d)
    phase = np.cumsum(f * (1 + 2.5 * lp(noise(d), 90, 1))) / SR % 1.0
    return hp(lp(np.where(phase < 0.3, 1.0, -1.0), 5200, 1), 260, 1) * env(n, 0.0005, d, 1.2)


def chime(f, d):
    """Soin : partiels harmoniques, attaque douce."""
    x = modal(d, ((f, d, 0.7), (f * 2, d * 0.6, 0.25), (f * 3, d * 0.35, 0.1), (f * 1.004, d, 0.35)))
    a = int(SR * 0.006)
    x[:a] *= np.linspace(0, 1, a)
    return x


def spring(d, f, wobble, depth):
    """Rebond : la hauteur oscille et l'oscillation s'eteint."""
    ts = np.arange(int(SR * d)) / SR
    freq = f * (1 + depth * np.exp(-ts * 7) * np.sin(2 * np.pi * wobble * ts))
    phase = 2 * np.pi * np.cumsum(freq) / SR
    return (np.sin(phase) + 0.35 * np.sin(2 * phase) + 0.15 * np.sin(3 * phase)) * env(len(ts), 0.001, d, 2.0)


def suction(d, low, high, level=0.16):
    """Attraction : tout enfle vers la fin puis se coupe, comme un son lu a l'envers."""
    n = int(SR * d)
    k = np.linspace(0, 1, n)
    swell = (level + (1 - level) * k ** 2.6) * np.minimum(1, (1 - k) * d / 0.02)
    swell *= 1 + 0.3 * np.sin(2 * np.pi * np.cumsum(7 + 20 * k) / SR)
    air = bp(noise(d), 60 + low * k, 160 + high * k ** 1.5) * 3.2
    return mix(air, sweep(d, low * 0.8, low * 1.9, 2.0) * 1.1) * swell


def glass(f, life, level=1.0):
    """Verre de la Cornue : modes d'une cloche de verre."""
    return modal(life, ((f, life, 0.6), (f * 2.32, life * 0.75, 0.5), (f * 4.25, life * 0.45, 0.35), (f * 6.63, life * 0.25, 0.2))) * level


def brass(f, life):
    """Laiton de la Cornue : partiels serres et battements."""
    return modal(life, ((f, life, 0.6), (f * 1.012, life, 0.4), (f * 2.0, life * 0.8, 0.5), (f * 2.74, life * 0.6, 0.45), (f * 3.76, life * 0.4, 0.3)))


def gurgle(d, count, low, high, rising=0.0):
    """Bulles dans un ventre de verre, de plus en plus aigues si le niveau monte."""
    parts = []
    for u in np.sort(g.rng.random(count)):
        size = g.rng.uniform(0.05, 0.12)
        parts.append(at(u * max(d - size, 0), bubble(g.rng.uniform(low, high) * (1 + rising * u), size, 1.7) * g.rng.uniform(0.4, 1.0)))
    return mix(np.zeros(int(SR * d)), *parts)[: int(SR * d)]


def fire_glace():
    f = near(2350)
    return soft_clip(mix(crystal(f, 0.16), at(0.045, crystal(f * 1.27, 0.12) * 0.7), at(0.08, crystal(f * 1.6, 0.18) * 0.55), np.zeros(int(SR * 0.28))), 1.2)


def impact_glace():
    d = 0.45
    n = int(SR * d)
    snap = hp(noise(d), 1700) * env(n, 0.0003, d, 30.0) * 1.8
    knock = modal(d, ((near(640), 0.05, 0.8), (near(1090), 0.04, 0.6)))
    return soft_clip(mix(snap, knock, debris(0.33, 26, 2100, 5600, 0.055, 1.5) * 0.8, crystal(near(2900), 0.3) * 0.5), 1.2)


def status_glace_loop():
    n = int(SR * 2.4)
    parts = []
    for start in (0.05, 0.62, 0.97, 1.71):  # le gel travaille : grappes de craquements qui accelerent
        for step in range(g.rng.integers(3, 6)):
            parts.append((start + 0.13 * step ** 0.6 + g.rng.uniform(0, 0.02), crystal(g.rng.uniform(1700, 3600), 0.07) * g.rng.uniform(0.3, 1.0)))
    return ring(n, *parts) + ring_noise(n, 2500, 5200) * 0.12


def fire_poison():
    d = 0.32
    n = int(SR * d)
    spit = bp(noise(d), 180, 820) * env(n, 0.004, d, 7.0) * 2.6
    return soft_clip(mix(spit, bubble(near(170), 0.13, 2.4) * 1.1, at(0.11, bubble(near(260), 0.08) * 0.8), at(0.2, bubble(near(330), 0.07) * 0.5)), 1.2)


def impact_poison():
    d = 0.5
    n = int(SR * d)
    burst = sweep(0.12, near(300), 85, 0.6) * env(int(SR * 0.12), 0.001, 0.12, 1.6) * 1.3
    wet = bp(noise(d), 200, 900) * env(n, 0.003, d, 4.0) * (1 + 0.6 * np.sin(2 * np.pi * near(23) * np.arange(n) / SR)) * 1.6
    return soft_clip(mix(burst, wet, at(0.12, gurgle(0.36, 5, 170, 340)) * 0.9), 1.2)


def status_poison_loop():
    n = int(SR * 2.4)
    bubbles = [(start + g.rng.uniform(-0.09, 0.09), bubble(g.rng.uniform(130, 330), g.rng.uniform(0.07, 0.16)) * g.rng.uniform(0.35, 1.0)) for start in np.linspace(0.1, 2.3, 10)]
    return ring(n, *bubbles) + ring_noise(n, 140, 420) * 0.35


def fire_electrique():
    out = mix(crack() * 1.2, buzz(0.035, near(140)) * 0.6)
    return soft_clip(mix(out, at(near(0.055, 0.03), mix(crack(0.02), buzz(0.03, near(180)) * 0.6)), at(near(0.115, 0.03), mix(crack(0.025) * 0.7, buzz(0.05, near(120)) * 0.5)), np.zeros(int(SR * 0.22))), 1.3)


def impact_electrique():
    parts = [np.zeros(int(SR * 0.36)), sweep(0.05, 260, 90) * env(int(SR * 0.05), 0.0005, 0.05) * 0.8]
    for when, level in ((0.0, 1.2), (near(0.06), 0.7), (near(0.105), 0.9), (near(0.19), 0.6), (near(0.255), 0.45)):
        parts.append(at(when, mix(crack(0.022), buzz(g.rng.uniform(0.025, 0.05), g.rng.uniform(110, 210)) * 0.8) * level))
    return soft_clip(mix(*parts), 1.3)


def status_electrique_loop():
    n = int(SR * 2.4)
    parts = []
    for start in (0.03, 0.41, 0.55, 1.12, 1.6, 1.71, 2.13):  # a-coups irreguliers, silence entre eux
        parts.append((start, buzz(g.rng.uniform(0.05, 0.12), g.rng.uniform(95, 170)) * g.rng.uniform(0.4, 0.8)))
        parts.append((start, crack(0.018) * g.rng.uniform(0.3, 0.7)))
    return ring(n, *parts) + ring_noise(n, 900, 2600) * 0.05


def fire_explosif():
    d = 0.4
    n = int(SR * d)
    fuse = bp(noise(0.06), 2200, 5000) * env(int(SR * 0.06), 0.001, 0.06, 1.0) * 0.4
    thump = sweep(d, near(150), 42, 0.6) * env(n, 0.002, d, 2.6) * 1.8
    blow = lp(noise(d), 330) * env(n, 0.004, d, 2.4) * 2.8
    return soft_clip(mix(fuse, thump, blow), 1.3)


def impact_explosif():
    d = 0.6
    n = int(SR * d)
    boom = sweep(d, near(118), 32, 0.55) * env(n, 0.001, d, 2.4) * 2.0
    slap = lp(noise(d), 1300) * env(n, 0.0005, d, 18.0) * 2.6
    blow = lp(noise(d), 260) * env(n, 0.006, d, 2.0) * 3.2
    return soft_clip(mix(boom, slap, blow), 1.5)


def status_explosif_loop():
    """Meche : souffle fin sur une pulsation sourde qui menace."""
    n = int(SR * 2.4)
    beats = [(0.3 * i, sweep(0.14, 92, 55) * env(int(SR * 0.14), 0.008, 0.14, 1.6) * (1.5 if i % 2 == 0 else 0.9)) for i in range(8)]
    sparks = [(g.rng.uniform(0, 2.4), bp(noise(0.008), 2500, 6000) * 0.9) for _ in range(45)]
    return ring(n, *beats, *sparks) + ring_noise(n, 2400, 4600) * 0.3


def fire_soin():
    f = near(523, 0.012)
    breath = bp(noise(0.3), 700, 2000) * env(int(SR * 0.3), 0.05, 0.3, 2.0) * 0.35
    return soft_clip(mix(chime(f, 0.3), at(0.075, chime(f * 1.5, 0.3) * 0.85), breath), 1.0)


def impact_soin():
    f = near(523, 0.012)
    notes = [at(0.07 * i, chime(f * ratio, 0.55) * level) for i, (ratio, level) in enumerate(((1, 0.8), (1.25, 0.8), (1.5, 0.85), (2, 0.9)))]
    return soft_clip(mix(*notes), 1.0)


def fire_rebond():
    return soft_clip(spring(0.32, near(270), near(17), 0.55), 1.1)


def impact_rebond():
    d = 0.3
    thud = sweep(0.09, near(190), 95, 0.7) * env(int(SR * 0.09), 0.001, 0.09, 1.6) * 1.2
    slap = bp(noise(0.03), 400, 1500) * env(int(SR * 0.03), 0.0005, 0.03) * 1.2
    stretch = sweep(d, near(240), near(560), 0.8) * (1 + 0.5 * np.sin(2 * np.pi * 27 * np.arange(int(SR * d)) / SR)) * env(int(SR * d), 0.03, d, 2.2)
    return soft_clip(mix(thud, slap, stretch * 0.9), 1.2)


def fire_attraction():
    return soft_clip(suction(0.36, near(95), near(900)), 1.2)


def impact_attraction():
    d = 0.42
    inward = suction(0.27, near(80), near(620), 0.3)
    shut = sweep(0.15, near(105), 44) * env(int(SR * 0.15), 0.002, 0.15, 1.8) * 1.5
    return soft_clip(mix(inward, at(0.26, shut), np.zeros(int(SR * d))), 1.3)


def area_attraction():
    d = 1.15
    deep = suction(0.85, 62, 480, 0.2) * 1.2
    shut = sweep(0.3, 88, 34) * env(int(SR * 0.3), 0.002, 0.3, 1.8) * 1.6
    return soft_clip(mix(deep, at(0.83, shut), np.zeros(int(SR * d))), 1.3)


def area_attraction_pull():
    return suction(0.9, 55, 260, 0.25)


def cornue_intro():
    d = 2.0  # le ventre se remplit de 0,1 a 0,8 s, le jet part a 1,1 s
    n = int(SR * d)
    valve = brass(410, 0.3) * 0.5
    fill = at(0.1, gurgle(0.95, 22, 190, 330, 1.6)) * 1.1
    hum = glass(392, 1.1) * curve(1.1, (0, 0), (0.7, 0.5), (1.1, 0.9)) * np.exp(np.linspace(0, 5, int(SR * 1.1))) * 0.02
    tail = d - 1.08
    m = int(SR * tail)
    jet = bp(noise(tail), 900, 4200) * curve(tail, (0, 0), (0.02, 1.0), (0.35, 0.7), (tail, 0)) * 1.3
    toll = mix(glass(523, tail) * 0.9, brass(147, tail) * 0.9)
    return soft_clip(mix(valve, fill, hum, at(1.08, mix(jet, toll, gurgle(tail, 12, 260, 620) * 0.5)))[:n], 1.2)


def cornue_sweep():
    d = 1.85  # pression 0,7 s, puis jet balaye pendant 1 s
    n = int(SR * d)
    press = gurgle(0.7, 15, 170, 300, 2.2) * curve(0.7, (0, 0.4), (0.7, 1.0))
    whistle = sweep(0.7, 480, 1150, 1.6) * curve(0.7, (0, 0.02), (0.6, 0.35), (0.7, 0.1))
    tail = d - 0.7
    m = int(SR * tail)
    k = np.linspace(0, 1, m)
    centre = 1500 + 900 * np.sin(np.pi * k)
    jet = bp(noise(tail), centre * 0.6, centre * 2.0) * (1 + 0.35 * np.sin(2 * np.pi * 31 * np.arange(m) / SR))
    jet *= curve(tail, (0, 0), (0.03, 1.0), (0.9, 0.75), (tail, 0)) * 1.7
    return soft_clip(mix(press, whistle, at(0.69, mix(jet, gurgle(tail, 20, 300, 800) * 0.5, glass(440, 0.5, 0.4))))[:n], 1.2)


def cornue_peck():
    d = 0.75
    beak = brass(310, 0.45) * 1.0
    slap = bp(noise(0.05), 600, 4000) * env(int(SR * 0.05), 0.0004, 0.05, 2.0) * 1.8
    thud = sweep(0.2, 150, 60) * env(int(SR * 0.2), 0.001, 0.2, 2.0) * 0.9
    splash = bp(noise(0.4), 500, 2400) * env(int(SR * 0.4), 0.03, 0.4, 2.5) * 0.7
    return soft_clip(mix(beak, slap, thud, glass(740, d, 0.6), at(0.04, splash), at(0.1, gurgle(0.5, 7, 260, 600)) * 0.7), 1.2)


def cornue_lob():
    d = 0.75
    glug = mix(bubble(150, 0.13, 2.8) * 1.3, at(0.07, bubble(230, 0.1, 2.2)), at(0.03, bp(noise(0.12), 350, 1600) * env(int(SR * 0.12), 0.004, 0.12, 2.0)) * 1.2)
    drops = [at(0.1 + 0.055 * i, bubble(420 + 75 * i, 0.07, 1.6) * 0.65) for i in range(6)]
    return soft_clip(mix(glug, *drops, glass(587, d, 0.45)), 1.2)


def cornue_phase():
    d = 1.6  # fissures, puis le verre cede a 0,55 s (0,6 et 0,5 s selon la phase)
    cracks = [at(when, mix(glass(g.rng.uniform(900, 1700), 0.12), crack(0.012) * 0.8) * level) for when, level in ((0.0, 0.5), (0.16, 0.45), (0.29, 0.6), (0.39, 0.7), (0.47, 0.9))]
    strain = sweep(0.55, 620, 1240, 1.8) * curve(0.55, (0, 0), (0.55, 0.35))
    tail = d - 0.55
    crash = bp(noise(0.3), 1200, 6000) * env(int(SR * 0.3), 0.0005, 0.3, 6.0) * 1.8
    shards = debris(0.75, 34, 1300, 4300, 0.09, 1.6) * 0.8
    spill = bp(noise(tail), 300, 1500) * curve(tail, (0, 0), (0.12, 0.8), (0.5, 0.35), (tail, 0)) * 1.0
    bell = brass(196, tail) * 1.0
    return soft_clip(mix(*cracks, strain, at(0.55, mix(crash, shards, spill, bell, gurgle(tail, 16, 200, 520) * 0.7)))[: int(SR * d)], 1.2)


def cornue_burst():
    d = 0.95  # eclats a 0,07 s
    cork = bubble(210, 0.07, 1.8) * 0.9
    pop = sweep(0.18, 240, 70, 0.6) * env(int(SR * 0.18), 0.001, 0.18, 2.0) * 1.2
    spray = bp(noise(0.4), 1400, 5200) * env(int(SR * 0.4), 0.001, 0.4, 4.5) * 1.7
    fan = debris(0.55, 24, 1500, 3800, 0.1, 1.2) * 0.9
    return soft_clip(mix(cork, at(0.065, mix(pop, spray, fan, glass(660, 0.85, 0.8))), np.zeros(int(SR * d))), 1.2)


def cornue_death():
    d = 2.5  # le col plie, le ventre s'effondre a 0,77 s, le liquide se vide
    n = int(SR * d)
    groan = sweep(0.8, 560, 250, 1.2) * (1 + 0.5 * np.sin(2 * np.pi * 13 * np.arange(int(SR * 0.8)) / SR)) * curve(0.8, (0, 0.5), (0.6, 0.35), (0.8, 0))
    leak = gurgle(0.8, 14, 220, 480, -0.4) * 0.8
    crash = bp(noise(0.5), 700, 5200) * env(int(SR * 0.5), 0.0005, 0.5, 6.0) * 2.0
    thud = sweep(0.4, 120, 42) * env(int(SR * 0.4), 0.001, 0.4, 2.4) * 1.3
    tail = d - 0.77
    shards = debris(1.2, 46, 1000, 4200, 0.12, 1.9) * 0.8
    spill = bp(noise(tail), 220, 1100) * curve(tail, (0, 0), (0.15, 0.9), (0.8, 0.35), (tail, 0)) * 1.2
    drain = gurgle(tail, 24, 150, 380, -0.45) * curve(tail, (0, 0.6), (0.6, 1.0), (tail, 0.25)) * 0.9
    bells = mix(brass(165, tail) * 1.1, at(0.3, brass(220, 0.8) * 0.5))
    return soft_clip(mix(glass(494, 0.6, 0.6), groan, leak, at(0.77, mix(crash, thud, shards, spill, drain, bells)))[:n], 1.2)


def hoop(f, life):
    """Cercle de laiton de l'Ouroboros : modes d'un anneau libre, bien plus ecartes que ceux d'une cloche."""
    return modal(life, ((f, life, 0.6), (f * 1.007, life, 0.35), (f * 2.83, life * 0.7, 0.55), (f * 5.42, life * 0.45, 0.35)))


def mercury(d, low, high, wave=6.0):
    """Mercure : masse lourde qui glisse, resonances graves qui ondulent, surface lisse par-dessus."""
    n = int(SR * d)
    ts = np.arange(n) / SR
    base = np.linspace(low, high, n)
    out = np.zeros(n)
    for ratio, level in ((1.0, 0.55), (1.52, 0.6), (2.27, 0.65), (3.41, 0.5), (5.13, 0.3)):
        drift = 1 + 0.16 * np.sin(2 * np.pi * wave * g.rng.uniform(0.7, 1.3) * ts + g.rng.uniform(0, 6.28))
        out += level * np.sin(2 * np.pi * np.cumsum(base * ratio * drift) / SR)
    slick = bp(noise(d), base * 9, base * 34) * (0.65 + 0.35 * np.sin(2 * np.pi * wave * ts))
    return out * 0.45 + slick * 1.7


def hoops(times, low, high, life=0.16):
    """Cercles qui s'entrechoquent un a un, du plus grave au plus aigu."""
    pitches = np.linspace(low, high, len(times))
    return mix(*[at(when, hoop(f * g.rng.uniform(0.97, 1.03), life) * g.rng.uniform(0.7, 1.0)) for when, f in zip(times, pitches)])


def serpent_roar(d):
    """Cri creux : gorge tres grave dans un tube de metal, souffle siffle."""
    throat = growl(d, 60, 33, ((165, 45, 1.0), (455, 50, 0.8), (1290, 90, 0.35)), 17.0) * 1.9
    hiss = bp(noise(d), 1900, 5200) * 0.7
    return mix(throat, hiss) * curve(d, (0, 0), (0.04, 1.0), (d * 0.45, 0.7), (d, 0))


def ouroboros_intro():
    d = 2.75  # le corps sort de la flaque pendant 2 s, un cercle par piece ; cri a 2,1 s
    n = int(SR * d)
    pool = sweep(0.3, 130, 48) * env(int(SR * 0.3), 0.003, 0.3, 2.0) * 1.2
    slide = mercury(2.05, 62, 118, 4.0) * curve(2.05, (0, 0.25), (0.3, 0.45), (1.9, 0.85), (2.05, 0))
    rings = hoops(0.3 + 0.135 * np.arange(12), 330, 760, 0.22) * 0.9
    bell = mix(hoop(196, d - 2.08) * 0.8, sweep(0.4, 95, 36) * env(int(SR * 0.4), 0.002, 0.4, 2.0) * 1.2)
    return soft_clip(mix(pool, slide, rings, at(2.08, mix(serpent_roar(d - 2.08) * 1.5, bell)))[:n], 1.2)


def ouroboros_constrict():
    d = 1.66  # l'anneau se resserre : les cercles frottent de plus en plus vite, fermeture a 1,6 s
    n = int(SR * d)
    swell = curve(d, (0, 0.35), (0.05, 0.5), (1.55, 1.0), (1.6, 0.9), (d, 0))
    slide = mercury(d, 84, 215, 5.0) * swell
    times = 1.55 * (np.arange(18) / 18) ** 0.62
    rings = hoops(times, 420, 960, 0.12) * 1.3
    strain = growl(d, 38, 92, ((190, 60, 1.0), (510, 70, 0.7)), 13.0) * swell ** 2 * 0.6
    return soft_clip(mix(slide, strain, rings * np.interp(np.arange(len(rings)) / SR, (0, 1.5), (0.6, 1.0)))[:n] * curve(d, (0, 1), (1.6, 1), (d, 0)), 1.2)


def ouroboros_bite():
    d = 1.3  # la gueule s'ouvre, machoire fermee a 0,72 s ; l'anneau qui se ferme n'en joue que la fin
    n = int(SR * d)
    k = np.linspace(0, 1, int(SR * 0.72))
    draw = bp(noise(0.72), 700 + 900 * k, 2200 + 3000 * k) * (0.25 + 0.75 * k ** 1.5) * 0.9
    slide = mercury(0.72, 80, 190, 9.0) * (0.3 + 0.5 * k)
    cue = mix(hoop(520, 0.2), at(0.11, hoop(690, 0.2))) * 0.8
    windup = mix(mix(draw, slide) * curve(0.72, (0, 0.5), (0.02, 1), (0.69, 1), (0.72, 0)), cue) * 1.5
    teeth = mix(hoop(405, 0.5), hoop(573, 0.38) * 0.8, at(0.022, hoop(842, 0.25) * 0.5))
    snap = bp(noise(0.05), 700, 4200) * env(int(SR * 0.05), 0.0004, 0.05, 2.0) * 2.0
    weight = sweep(0.3, 120, 38, 0.7) * env(int(SR * 0.3), 0.001, 0.3, 2.2) * 1.5
    wet = mercury(0.45, 140, 60, 11.0) * env(int(SR * 0.45), 0.01, 0.45, 2.4) * 0.8
    return soft_clip(mix(windup, at(0.72, mix(teeth, snap, weight, wet)), np.zeros(n)), 1.2)


def ouroboros_spit():
    d = 1.25  # jet, vol de 0,7 s qui descend, puis les flaques lourdes
    n = int(SR * d)
    heave = growl(0.3, 88, 44, ((180, 60, 1.0), (470, 70, 0.8)), 21.0) * env(int(SR * 0.3), 0.003, 0.3, 2.2) * 1.8
    gush = mercury(0.4, 230, 95, 12.0) * env(int(SR * 0.4), 0.003, 0.4, 2.0) * 1.3
    flight = sweep(0.68, 610, 270, 1.4) * curve(0.68, (0, 0), (0.12, 0.12), (0.6, 0.3), (0.68, 0)) * (1 + 0.4 * np.sin(2 * np.pi * 14 * np.arange(int(SR * 0.68)) / SR))
    splats = [at(0.7 + 0.028 * i, mix(sweep(0.16, 175 - 14 * i, 52) * env(int(SR * 0.16), 0.001, 0.16, 1.8), mercury(0.3, 170 - 15 * i, 70, 13.0) * env(int(SR * 0.3), 0.004, 0.3, 2.4) * 0.7) * (0.8 - 0.15 * i)) for i in range(3)]
    return soft_clip(mix(heave, gush, hoop(465, 0.3) * 0.6, flight, *splats, np.zeros(n)), 1.2)


def ouroboros_split():
    d = 1.55  # les cercles cedent, le corps se coupe a 0,6 s, deux moities s'ecartent
    n = int(SR * d)
    snaps = [at(when, mix(hoop(f, 0.14), crack(0.01) * 0.5) * level) for when, f, level in ((0.0, 610, 0.5), (0.18, 540, 0.5), (0.32, 660, 0.6), (0.42, 500, 0.7), (0.5, 720, 0.8), (0.56, 580, 0.9))]
    strain = mercury(0.6, 100, 240, 8.0) * curve(0.6, (0, 0.2), (0.6, 0.9))
    tail = d - 0.6
    m = int(SR * tail)
    burst = mix(sweep(0.4, 140, 40, 0.6) * env(int(SR * 0.4), 0.001, 0.4, 2.2) * 1.6, bp(noise(0.12), 500, 3600) * env(int(SR * 0.12), 0.0005, 0.12, 4.0) * 1.8)
    halves = mix(hoop(294, tail) * 0.8, at(0.13, hoop(371, tail - 0.13) * 0.8))
    slides = mix(mercury(tail, 160, 62, 7.0), mercury(tail, 205, 88, 9.0) * 0.7) * env(m, 0.01, tail, 1.8) * 0.7
    fallen = hoops(0.12 + 0.7 * np.sort(g.rng.random(9)), 820, 480, 0.12) * 0.45
    return soft_clip(mix(*snaps, strain, at(0.6, mix(burst, halves, slides, fallen)))[:n], 1.2)


def ouroboros_phase():
    d = 2.1  # les moities se rejoignent, la carapace eclate a 1,1 s, cri
    n = int(SR * d)
    pull = mix(mercury(1.1, 75, 200, 5.0), mercury(1.1, 270, 201, 7.0) * 0.6) * curve(1.1, (0, 0.3), (0.05, 0.4), (1.05, 1.0), (1.1, 0.6)) * 0.9
    rings = hoops(1.05 * (np.arange(11) / 11) ** 0.55, 380, 700, 0.14) * 1.2
    tail = d - 1.1
    burst = mix(sweep(0.6, 130, 32, 0.6) * env(int(SR * 0.6), 0.001, 0.6, 2.4) * 1.8, bp(noise(0.15), 400, 3600) * env(int(SR * 0.15), 0.0005, 0.15, 4.0) * 2.0)
    shell = hoops(0.03 + 0.65 * np.sort(g.rng.random(16)) ** 1.5, 900, 420, 0.18) * 0.5
    return soft_clip(mix(pull, rings, at(1.1, mix(burst, hoop(220, tail) * 0.8, shell, serpent_roar(tail) * 1.2)))[:n], 1.2)


def ouroboros_death():
    d = 2.95  # une piece eclate toutes les 75 ms, la tete a 1,2 s, puis un cercle finit de tourner
    n = int(SR * d)
    pops = []
    for i in range(13):
        pop = mix(sweep(0.09, 210 - 6 * i, 70) * env(int(SR * 0.09), 0.001, 0.09, 1.8), hoop(720 - 26 * i, 0.15) * 0.7, bp(noise(0.03), 700, 3200) * env(int(SR * 0.03), 0.0005, 0.03) * 0.8)
        pops.append(at(0.075 * i, pop * (0.55 + 0.03 * i)))
    moan = growl(1.2, 74, 36, ((165, 45, 1.0), (430, 50, 0.7)), 15.0) * curve(1.2, (0, 0.3), (0.1, 0.8), (1.17, 0.9), (1.2, 0)) * 1.4
    tail = d - 1.2
    m = int(SR * tail)
    burst = mix(sweep(0.7, 120, 30, 0.6) * env(int(SR * 0.7), 0.001, 0.7, 2.4) * 1.9, bp(noise(0.2), 400, 3200) * env(int(SR * 0.2), 0.0005, 0.2, 4.0) * 1.8, hoop(185, 1.3) * 0.9)
    spill = mercury(tail, 150, 48, 6.0) * curve(tail, (0, 0), (0.08, 0.9), (0.7, 0.4), (tail, 0)) * 0.8
    spins, when = [], 0.35
    for i in range(15):  # le cercle qui tombe tourne de plus en plus vite, de plus en plus bas
        spins.append(at(when, hoop(470, 0.13) * 0.55 * (1 - i / 17)))
        when += 0.15 * 0.86 ** i
    gather = mercury(1.2, 60, 170, 7.0) * curve(1.2, (0, 0.05), (0.7, 0.3), (1.17, 0.9), (1.2, 0)) * 0.8
    return soft_clip(mix(*pops, moan, gather, at(1.2, mix(burst, spill, *spins)[:m]))[:n], 1.2)


def sniper_aim():
    d = 0.78  # la ligne se fige a 0,5 s : cran, puis note tenue jusqu'au tir
    n = int(SR * d)
    k = np.minimum(np.arange(n) / SR / 0.5, 1)
    phase = 2 * np.pi * np.cumsum(620 + 700 * k ** 1.5) / SR
    tone = (np.sin(phase) + 0.4 * np.sin(2.01 * phase)) * curve(d, (0, 0.12), (0.5, 0.45), (0.52, 0.7), (d - 0.03, 0.75), (d, 0))
    ticks = [at(when, modal(0.03, ((1900, 0.03, 0.5), (3100, 0.02, 0.4)))) for when in (0.0, 0.17, 0.3, 0.39, 0.45)]
    lock = at(0.5, mix(modal(0.09, ((880, 0.08, 0.9), (2300, 0.05, 0.7))), crack(0.008)))
    return soft_clip(mix(tone * 0.8, *ticks, lock)[:n], 1.1)


def gunner_aim():
    """Barillet qu'on arme : trois crans et un verrou."""
    clicks = [at(when, mix(modal(0.1, ((near(720), 0.1, 0.9), (near(1310), 0.08, 0.7), (near(2150), 0.05, 0.4))), crack(0.006) * 0.4) * level) for when, level in ((0.0, 0.6), (0.075, 0.7), (0.15, 0.8), (0.27, 1.2))]
    return soft_clip(mix(*clicks, np.zeros(int(SR * 0.36))), 1.2)


def shell_fall():
    d = 0.8
    k = np.linspace(0, 1, int(SR * d))
    phase = 2 * np.pi * np.cumsum(1500 - 1020 * k ** 1.4) / SR
    whistle = (np.sin(phase) + 0.25 * np.sin(2 * phase)) * (1 + 0.15 * np.sin(2 * np.pi * 19 * np.arange(len(k)) / SR))
    return soft_clip(mix(whistle * 0.8, bp(noise(d), 500, 1800) * 0.6) * curve(d, (0, 0.12), (0.7, 1.0), (d, 0)), 1.1)


def bomber_swell():
    d = 0.86  # gonfle jusqu'a l'explosion : les battements se resserrent
    n = int(SR * d)
    k = np.linspace(0, 1, n)
    beat = np.abs(np.sin(np.pi * np.cumsum(5 + 17 * k) / SR)) ** 0.7
    skin = growl(d, 120, 330, ((520, 160, 1.0), (1150, 260, 0.6)), 41.0) * (0.25 + 0.75 * k)
    gas = bp(noise(d), 600 + 900 * k, 1500 + 2300 * k) * (0.1 + 0.9 * k ** 2) * 1.2
    return soft_clip(mix(skin * 1.6, gas) * (0.35 + 0.65 * beat) * curve(d, (0, 0), (0.01, 1), (d - 0.02, 1), (d, 0)), 1.2)


def enemy_blast():
    d = 0.75
    n = int(SR * d)
    boom = sweep(d, near(165), 40, 0.5) * env(n, 0.0008, d, 2.8) * 1.6
    slap = bp(noise(d), 500, 4200) * env(n, 0.0004, d, 20.0) * 3.0
    return soft_clip(mix(boom, slap, bp(noise(d), 150, 1100) * env(n, 0.004, d, 3.4) * 2.0, at(0.05, debris(0.45, 14, 500, 1700)) * 0.6), 1.5)


def phantom_fade():
    d = 0.66  # disparait, puis revient d'un coup a 0,45 s
    n = int(SR * d)
    k = np.linspace(0, 1, n)
    ghost = growl(d, 210, 150, ((900, 120, 1.0), (1750, 200, 0.7)), 9.0) * curve(d, (0, 0.7), (0.05, 1), (0.36, 0.12), (d, 0)) * 1.6
    air = bp(noise(d), 1900 - 1300 * k, 3800 - 2200 * k) * curve(d, (0, 0.6), (0.33, 0.1), (d, 0))
    back = suction(0.2, 380, 2600, 0.1) * 1.4
    return soft_clip(mix(ghost, air, at(0.44, back))[:n], 1.2)


def swift_leap():
    d = 0.28
    n = int(SR * d)
    k = np.linspace(0, 1, n)
    whip = bp(noise(d), 700 + 1700 * k, 1700 + 3600 * k) * env(n, 0.004, d, 2.2) * 1.8
    return soft_clip(mix(whip, sweep(0.16, near(520), near(1250), 0.8) * env(int(SR * 0.16), 0.002, 0.16, 1.6) * 0.8), 1.2)


def turret_aim():
    """Tourelle : moteur qui pivote en montant, puis deux cliquets de verrou."""
    d = 0.4
    n = int(SR * d)
    k = np.linspace(0, 1, n)
    phase = np.cumsum(190 + 260 * k ** 0.6) / SR
    motor = lp(np.where(phase % 1.0 < 0.4, 1.0, -1.0), 1900, 1) * (0.75 + 0.25 * np.sin(2 * np.pi * phase / 6))
    motor *= curve(d, (0, 0), (0.012, 0.9), (0.24, 0.8), (0.28, 0), (d, 0)) * 0.7
    clicks = [at(when, mix(modal(0.09, ((410, 0.09, 0.9), (985, 0.06, 0.7), (2600, 0.03, 0.4))), crack(0.007) * 0.5)) for when in (0.27, 0.325)]
    return soft_clip(mix(motor, *clicks)[:n], 1.2)


def ranged_aim():
    """Tireur : gorge qui se remplit en montant, puis claquement de machoire au verrou, a 0,3 s."""
    d = 0.42
    n = int(SR * d)
    k = np.linspace(0, 1, n)
    throat = growl(d, 85, 170, ((420, 130, 1.0), (980, 200, 0.6)), 21.0) * curve(d, (0, 0.2), (0.02, 0.7), (0.26, 1.0), (0.31, 0), (d, 0)) * 1.4
    breath = bp(noise(d), 700 + 900 * k, 1900 + 1700 * k) * curve(d, (0, 0.1), (0.25, 0.9), (0.3, 0), (d, 0)) * 0.7
    snap = at(0.3, mix(modal(0.1, ((330, 0.08, 1.0), (870, 0.05, 0.7), (2100, 0.03, 0.4))), crack(0.008) * 0.7))
    return soft_clip(mix(throat, breath, snap)[:n], 1.2)


def charger_windup():
    """Bete qui renacle et gratte le sol : le souffle monte jusqu'au depart, a 0,6 s."""
    d = 0.6
    n = int(SR * d)
    k = np.linspace(0, 1, n)
    chest = growl(d, 52, 96, ((260, 100, 1.0), (690, 160, 0.6)), 24.0) * curve(d, (0, 0.5), (0.02, 0.8), (0.55, 1.0), (d, 0)) * 1.5
    snort = bp(noise(d), 500 + 500 * k, 1400 + 1300 * k) * curve(d, (0, 0.2), (0.03, 0.9), (0.14, 0.15), (0.3, 0.2), (0.36, 1.0), (0.57, 0.7), (d, 0)) * 1.2
    scrapes = [at(when, bp(noise(0.1), 300, 1100) * env(int(SR * 0.1), 0.012, 0.1, 2.0) * level) for when, level in ((0.1, 1.2), (0.25, 1.5), (0.41, 1.9))]
    return soft_clip(mix(chest, snort, *scrapes)[:n], 1.2)


def charger_dash():
    d = 0.6
    parts = [bp(noise(d), 140, 700) * curve(d, (0, 0.3), (0.05, 1.0), (0.4, 0.8), (d, 0)) * 1.6]
    parts.append(growl(d, 74, 104, ((310, 120, 1.0), (840, 200, 0.5)), 33.0) * curve(d, (0, 0.4), (0.04, 1.0), (d, 0)) * 1.4)
    for i in range(6):  # sabots
        hoof = mix(sweep(0.07, 210, 90) * env(int(SR * 0.07), 0.0008, 0.07), bp(noise(0.03), 700, 2200) * env(int(SR * 0.03), 0.0005, 0.03) * 0.9)
        parts.append(at(0.005 + 0.082 * i, hoof * (1.2 if i % 2 == 0 else 0.8)))
    return soft_clip(mix(*parts)[: int(SR * d)], 1.2)


def charger_crash():
    d = 0.8
    n = int(SR * d)
    horn = modal(d, ((263, 0.18, 0.8), (447, 0.14, 0.7), (815, 0.1, 0.6), (1290, 0.06, 0.4)))
    wall = sweep(0.35, 140, 44, 0.6) * env(int(SR * 0.35), 0.0008, 0.35, 2.4) * 1.5
    slap = bp(noise(d), 450, 3400) * env(n, 0.0004, d, 28.0) * 2.8
    return soft_clip(mix(horn, wall, slap, at(0.07, debris(0.6, 26, 420, 2100, 0.05, 1.3)) * 0.8), 1.3)


def enemy_parry():
    d = 0.42
    f = near(1180, 0.05)
    plate = modal(d, ((f, 0.4, 0.6), (f * 1.47, 0.32, 0.55), (f * 2.09, 0.24, 0.45), (f * 2.94, 0.14, 0.3)))
    return soft_clip(mix(plate, crack(0.012) * 1.2, modal(0.08, ((near(330), 0.07, 0.9),))), 1.3)


def heal_channel():
    """Bourdon de roseau qui monte : plus grave et plus organique que le soin du joueur."""
    d = 0.78
    k = np.linspace(0, 1, int(SR * d))
    reed = growl(d, 165, 247, ((660, 130, 1.0), (1320, 200, 0.6), (2100, 260, 0.25)), 11.0)
    shimmer = [at(0.09 * i, chime(495 * (1 + 0.09 * i), 0.16) * (0.25 + 0.06 * i)) for i in range(7)]
    return soft_clip(mix(reed * (0.35 + 0.65 * k) * 1.3, *shimmer)[: len(k)] * curve(d, (0, 0.2), (0.05, 0.6), (0.72, 1.0), (d, 0)), 1.1)


def heal_bloom():
    leaf = bp(noise(0.35), 900, 3000) * env(int(SR * 0.35), 0.02, 0.35, 2.4) * 0.6
    return soft_clip(mix(chime(330, 0.5) * 0.9, at(0.04, chime(494, 0.46) * 0.8), leaf), 1.1)


def enemy_split():
    d = 0.52  # chair qui s'etire, dechiree a la fin
    n = int(SR * d)
    k = np.linspace(0, 1, n)
    stretch = growl(d, 62, 175, ((380, 120, 1.0), (930, 180, 0.7)), 17.0) * (0.4 + 0.6 * k) * 1.6
    tears = [at(when, bp(noise(0.05), 600, 2800) * env(int(SR * 0.05), 0.001, 0.05) * (0.5 + when * 2)) for when in (0.0, 0.14, 0.25, 0.33, 0.39, 0.44)]
    return soft_clip(mix(stretch, gurgle(d, 7, 160, 420, 0.8) * 0.8, *tears)[:n] * curve(d, (0, 1), (d - 0.03, 1), (d, 0)), 1.2)


def mine_tick():
    return soft_clip(mix(modal(0.09, ((1480, 0.08, 0.9), (2960, 0.05, 0.35), (4100, 0.03, 0.3))), crack(0.005)), 1.2)


FAMILIES = ("feu", "glace", "poison", "electrique", "explosif", "soin", "rebond", "attraction")
# niveau percu vise en jeu, gain compris (dB)
FIRE, IMPACT, LOOP, ALERT, BLAST, BOSS = -15.2, -16.3, -33.3, -13.8, -13.5, -11.8


# cle : (fabrique, RMS vise en dB, coupe-haut en Hz[, niveau en jeu, variantes])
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
    "fire_mixture_feu": (fire_feu, -19.0, 8000, FIRE, 3),
    "impact_feu": (impact_feu, -18.0, 8000, IMPACT, 3),
    "status_feu_loop": (status_feu_loop, -27.0, 7000),
    "fire_mixture_glace": (fire_glace, -19.0, 11000, FIRE, 3),
    "impact_glace": (impact_glace, -19.0, 11000, IMPACT, 3),
    "status_glace_loop": (status_glace_loop, -30.0, 0, LOOP),
    "fire_mixture_poison": (fire_poison, -18.0, 5000, FIRE, 3),
    "impact_poison": (impact_poison, -18.0, 5000, IMPACT, 3),
    "status_poison_loop": (status_poison_loop, -27.0, 0, LOOP),
    "fire_mixture_electrique": (fire_electrique, -18.0, 10000, FIRE, 3),
    "impact_electrique": (impact_electrique, -18.0, 10000, IMPACT, 3),
    "status_electrique_loop": (status_electrique_loop, -28.0, 0, LOOP),
    "fire_mixture_explosif": (fire_explosif, -15.0, 6000, FIRE, 3),
    "impact_explosif": (impact_explosif, -14.0, 6000, IMPACT, 3),
    "status_explosif_loop": (status_explosif_loop, -27.0, 0, LOOP),
    "fire_mixture_soin": (fire_soin, -18.0, 8000, FIRE, 3),
    "impact_soin": (impact_soin, -18.0, 8000, IMPACT, 3),
    "fire_mixture_rebond": (fire_rebond, -17.0, 6000, FIRE, 3),
    "impact_rebond": (impact_rebond, -17.0, 6000, IMPACT, 3),
    "fire_mixture_attraction": (fire_attraction, -16.0, 5000, FIRE, 3),
    "impact_attraction": (impact_attraction, -16.0, 5000, IMPACT, 3),
    "impact_area_attraction": (area_attraction, -15.0, 4000, -19.0),
    "impact_area_attraction_pull": (area_attraction_pull, -21.0, 3000, -31.0),
    "boss_cornue_intro": (cornue_intro, -18.0, 9000, BOSS),
    "boss_cornue_sweep": (cornue_sweep, -18.0, 9000, ALERT),
    "boss_cornue_peck": (cornue_peck, -18.0, 9000, ALERT),
    "boss_cornue_lob": (cornue_lob, -18.0, 9000, ALERT),
    "boss_cornue_phase": (cornue_phase, -18.0, 10000, BOSS),
    "boss_cornue_burst": (cornue_burst, -18.0, 10000, ALERT),
    "boss_cornue_death": (cornue_death, -18.0, 9000, BOSS),
    "boss_ouroboros_intro": (ouroboros_intro, -18.0, 8000, BOSS),
    "boss_ouroboros_constrict": (ouroboros_constrict, -18.0, 8000, ALERT),
    "boss_ouroboros_bite": (ouroboros_bite, -18.0, 9000, ALERT),
    "boss_ouroboros_spit": (ouroboros_spit, -18.0, 8000, ALERT),
    "boss_ouroboros_split": (ouroboros_split, -18.0, 9000, BOSS),
    "boss_ouroboros_phase": (ouroboros_phase, -18.0, 9000, BOSS),
    "boss_ouroboros_death": (ouroboros_death, -18.0, 8000, BOSS),
    "enemy_sniper_aim": (sniper_aim, -18.0, 9000, ALERT),
    "enemy_gunner_aim": (gunner_aim, -20.0, 9000, ALERT),
    "enemy_shell_fall": (shell_fall, -17.0, 8000, ALERT),
    "enemy_bomber_swell": (bomber_swell, -17.0, 8000, ALERT),
    "enemy_blast": (enemy_blast, -16.0, 8000, BLAST, 3),
    "enemy_phantom_fade": (phantom_fade, -18.0, 8000, ALERT),
    "enemy_swift_leap": (swift_leap, -18.0, 9000, ALERT, 2),
    "enemy_ranged_aim": (ranged_aim, -19.0, 9000, ALERT),
    "enemy_turret_aim": (turret_aim, -19.0, 9000, ALERT),
    "enemy_charger_windup": (charger_windup, -17.0, 7000, ALERT),
    "enemy_charger_dash": (charger_dash, -17.0, 7000, ALERT),
    "enemy_charger_crash": (charger_crash, -17.0, 8000, BLAST),
    "enemy_parry": (enemy_parry, -18.0, 10000, -14.5, 3),
    "enemy_heal_channel": (heal_channel, -18.0, 7000, ALERT),
    "enemy_heal_bloom": (heal_bloom, -18.0, 7000, -15.5),
    "enemy_split": (enemy_split, -17.0, 7000, ALERT),
    "enemy_mine_arm": (mine_tick, -16.0, 10000, ALERT),
}
VARIANTS = {name: spec[4] for name, spec in SOUNDS.items() if len(spec) > 4}
NEIGHBOURS = (
    "cry_melee_brute", "enemy_attack_melee", "hit_enemy", "death", "cry_boss", "boss_attack_ranged", "boss_phase",
    "boss_death", "fire_water", "fire_mixture", "impact_mixture", "impact_area_explosif", "impact_area_feu", "impact_area_feu_loop",
)


def files():
    """Tous les fichiers : la cle, puis cle_2 et cle_3 quand elle a des variantes."""
    return [key + ("" if i == 1 else "_%d" % i) for key in SOUNDS for i in range(1, VARIANTS.get(key, 1) + 1)]


def key_of(name):
    return name if name in SOUNDS else name[:-2]


def write(folder, name):
    fn, rms_db, top = SOUNDS[key_of(name)][:3]
    g.rng = np.random.default_rng(sum(name.encode()) + 20261230)
    x = fn()
    if name.endswith("_loop"):
        x = x * 10 ** (rms_db / 20) / np.sqrt(np.mean(x ** 2))  # ni fondu ni filtre : raccord intact
    else:
        x = g.finish(lp(x, top, 2), rms_db, PEAK, 0.0008)
        if len(SOUNDS[key_of(name)]) > 3:  # variantes au meme niveau percu, queue muette de 10 ms
            x = np.pad(x, (0, int(SR * 0.03)))
            x *= min(10 ** ((LEVEL - loudness(x)) / 20), PEAK * 0.95 / np.abs(x).max())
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


def portrait(x):
    """Matiere et rythme : 12 tranches de 40 ms, 14 bandes de 60 Hz a 10 kHz, en dB sous le maximum, plancher -45."""
    size = int(SR * 0.04)
    x = np.resize(np.concatenate([x, np.zeros(size * 12)]), size * 12)
    power = np.abs(np.fft.rfft(x.reshape(12, size) * np.hanning(size), 4096)) ** 2
    bands = np.digitize(np.fft.rfftfreq(4096, 1 / SR), np.geomspace(60, 10000, 15))
    db = 10 * np.log10(np.array([power[:, bands == b].sum(axis=1) for b in range(1, 15)]) + 1e-12)
    return np.maximum(db - db.max(), -45)


def distance(a, b):
    """Ecart moyen la ou l'un des deux sonne : le silence commun ne rapproche pas deux sons brefs."""
    return np.abs(a - b)[(a > -45) | (b > -45)].mean() if (a != b).any() else 0.0


def families_apart():
    """Chaque famille doit etre plus loin des sept autres que ses propres variantes ne le sont entre elles."""
    failed = []
    for label, keys in (("tir", "fire_mixture_%s"), ("impact", "impact_%s"), ("zone", "impact_area_%s"), ("statut", "status_%s_loop")):
        shapes = {}
        for family in FAMILIES:
            key = keys % family
            if os.path.exists(os.path.join(SFX, key + ".ogg")):
                shapes[family] = [portrait(decode(n)) for n in [key] + ["%s_%d" % (key, i) for i in range(2, VARIANTS.get(key, 1) + 1)]]
        for family, own in shapes.items():
            inside = max((distance(a, b) for a in own for b in own), default=0.0)
            gap, other = min((min(distance(a, b) for a in own for b in theirs), name) for name, theirs in shapes.items() if name != family)
            print("%-7s %-11s variantes %4.1f dB, plus proche %-11s %4.1f dB" % (label, family, inside, other, gap))
            if gap < max(6.0, 1.3 * inside):
                failed.append("%s %s trop proche de %s : %.1f dB" % (label, family, other, gap))
    return failed


def read_gains():
    with open(os.path.join(ROOT, "scripts", "autoload", "audio_mix.gd"), encoding="utf-8") as f:
        block = f.read().split("SFX_GAIN_DB")[1].split("}")[0]
    return {k: float(v) for k, v in re.findall(r'"(\w+)": (-?[\d.]+)', block)}


PREVIEW_LOOP_BOOST = 12.0


def preview(path):
    """Enchaine les sons aux gains du jeu ; boucles de statut et sons repetes de zone releves de 12 dB."""
    gains, parts, when = read_gains(), [np.zeros(int(SR * 0.5))], 0.5
    chapters = [(f.capitalize(), ["fire_mixture_" + f, "impact_" + f, "impact_area_" + f, "status_%s_loop" % f]) for f in FAMILIES]
    chapters[-1][1].append("impact_area_attraction_pull")
    chapters.append(("La Cornue", [k for k in SOUNDS if k.startswith("boss_cornue")]))
    chapters.append(("Ennemis", [k for k in SOUNDS if k.startswith("enemy_") and len(SOUNDS[k]) > 3]))
    chapters.append(("L'Ouroboros", [k for k in SOUNDS if k.startswith("boss_ouroboros")]))
    print("| Instant | Groupe | Sons dans l'ordre |\n|---|---|---|")
    for title, keys in chapters:
        heard, start = [], when
        for key in keys:
            if key not in gains:
                continue
            heard.append("%s `%s`%s" % ("%d:%04.1f" % divmod(when, 60), key, " x%d" % VARIANTS[key] if key in VARIANTS else ""))
            boost = PREVIEW_LOOP_BOOST if key.endswith(("_loop", "_pull")) else 0
            for name in [key] + ["%s_%d" % (key, i) for i in range(2, VARIANTS.get(key, 1) + 1)]:
                x = np.concatenate([decode(name) * 10 ** ((gains[key] + boost) / 20), np.zeros(int(SR * 0.3))])
                parts.append(x)
                when += len(x) / SR
        parts.append(np.zeros(int(SR * 0.9)))
        when += 0.9
        print("| %d:%02d | %s | %s |" % (*divmod(int(start), 60), title, ", ".join(heard)))
    x = np.concatenate(parts)
    print("duree %.1f s, crete %.1f dB" % (len(x) / SR, 20 * np.log10(np.abs(x).max())))
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "5",
                    "-fflags", "+bitexact", "-flags:a", "+bitexact", path], input=x.astype("<f4").tobytes(), check=True)


def check():
    gains = read_gains()
    failed = []
    print("%-27s %5s %6s %6s %5s %7s %6s" % ("cle", "duree", "crete", "RMS", "gain", "en jeu", "att ms"))
    for name in NEIGHBOURS + tuple(files()):
        key = name if name in NEIGHBOURS else key_of(name)
        x = decode(name)
        peak = 20 * np.log10(np.abs(x).max())
        rms = 10 * np.log10(np.mean(x ** 2))
        onset = np.argmax(np.abs(x) > np.abs(x).max() * 0.1) / SR * 1000
        gain = gains.get(key, 0.0)
        print("%-27s %5.2f %6.1f %6.1f %5.1f %7.1f %6.1f" % (name, len(x) / SR, peak, rms, gain, loudness(x) + gain, onset))
        if key in SOUNDS:
            end = 20 * np.log10(np.abs(x[-int(SR * 0.005):]).max() + 1e-9) - peak
            jump, usual = abs(x[0] - x[-1]), np.percentile(np.abs(np.diff(x)), 99.5)
            loop = name.endswith("_loop")
            if peak > -1.0 or (onset > 20 and not loop) or key not in gains or (jump > usual if loop else end > -40):
                failed.append("%s crete %.1f attaque %.0f fin %.0f saut %.4f/%.4f" % (name, peak, onset, end, jump, usual))
            if len(SOUNDS[key]) > 3 and abs(loudness(x) + gain - SOUNDS[key][3]) > 1.5:
                failed.append("%s en jeu %.1f, vise %.1f" % (name, loudness(x) + gain, SOUNDS[key][3]))
    failed += families_apart()
    print("REFUS\n" + "\n".join(failed) if failed else "OK : %d sons" % len(files()))
    return 1 if failed else 0


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    if sys.argv[1] == "--preview":
        preview(sys.argv[2])
        sys.exit()
    if sys.argv[1] != "--check":
        os.makedirs(sys.argv[1], exist_ok=True)
        for key in sys.argv[2:] or files():
            write(sys.argv[1], key)
    sys.exit(check())
