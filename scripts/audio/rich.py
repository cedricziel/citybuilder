"""The rich recipes: 48 kHz stereo, struck modes and shaped noise in a synthetic room.

A smithy, a harbour and a building set down. Loops are built on a circle
(periodic noise, wrapped events, circular convolution), so they have no seam.
Needs numpy; all its maths goes through `audio.exact`, so the bytes are the
same on every machine. The numbers are those of the sounds as approved:
changing a seed or the order of random draws changes what is heard.
"""

from __future__ import annotations

import copy
import math

import numpy as np

from audio import exact
from audio.exact import cos, exp, power, sin

SR = 48000
PI = math.pi
Rng = np.random.Generator


def rfreq(n: int) -> np.ndarray:
    return np.arange(n // 2 + 1) * (1.0 / (n * (1 / SR)))


def filtered(sound: np.ndarray, response: np.ndarray, size: int) -> np.ndarray:
    """`sound` through a real frequency response, circular over `size` samples."""
    re, im = exact.rfft(sound, size)
    return exact.irfft(re * response, im * response, size)


def resonant(sound: np.ndarray, peaks) -> np.ndarray:
    """`sound` through parallel resonances, each a (centre, q, level)."""
    n = len(sound)
    f = np.maximum(rfreq(n), 1)
    body_re = body_im = 0.0
    for centre, q, level in peaks:
        detune = q * (f / centre - centre / f)
        scale = level / (1 + detune * detune)
        body_re = body_re + scale
        body_im = body_im - scale * detune
    re, im = exact.rfft(sound)
    return exact.irfft(re * body_re - im * body_im, re * body_im + im * body_re, n)


def shaped(n: int, rng: Rng, curve) -> np.ndarray:
    """Periodic noise whose spectrum follows `curve(f)`, scaled to unit RMS."""
    out = filtered(rng.standard_normal(n), curve(np.maximum(rfreq(n), 1)), n)
    return out / (exact.std(out) + 1e-12)


def band(low: float, high: float, slope: float = 2):
    return lambda f: 1 / np.sqrt(1 + power(low / f, 2 * slope)) / np.sqrt(1 + power(f / high, 2 * slope))


def wander(n: int, rng: Rng, hertz: float, low: float = 0, high: float = 1) -> np.ndarray:
    """A slow periodic drift between `low` and `high`."""
    f = rfreq(n)
    x = filtered(rng.standard_normal(n), exp(-((f / hertz) * (f / hertz))) * (f > 0), n)
    x = (x - x.min()) / np.ptp(x)
    return low + (high - low) * x


def modes(seconds: float, freqs, decays, amps, rng: Rng) -> np.ndarray:
    t = np.arange(int(seconds * SR)) / SR
    out = np.zeros(len(t))
    for f, d, a in zip(freqs, decays, amps):
        if f < 18000:
            out += a * exp(-t / d) * sin(2 * PI * f * t + rng.uniform(0, 0.6))
    return out


def click(seconds: float, decay: float, low: float, high: float, rng: Rng) -> np.ndarray:
    n = int(seconds * SR)
    env = exp(-np.arange(n) / SR / decay) * np.minimum(1, np.arange(n) / (0.0003 * SR))
    return shaped(n, rng, band(low, high)) * env


class Stage:
    """A stereo field with a room. Each event has a place (pan) and a distance, which dulls it and wets it."""

    def __init__(self, seconds: float, loop: bool):
        self.n = int(seconds * SR)
        self.loop = loop
        self.dry = np.zeros((2, self.n))
        self.send = np.zeros((2, self.n))

    def put(self, sound: np.ndarray, at: float, gain: float = 1, pan: float = 0, far: float = 0) -> None:
        if far > 0:
            size = len(sound) + 256
            corner = rfreq(size) / (15000 * ((1 - far) * (1 - far)) + 900)
            sound = filtered(sound, 1 / np.sqrt(1 + corner * corner), size)
        angle = (pan + 1) * PI / 4
        for side, level in enumerate((float(cos(angle)), float(sin(angle)))):
            lag = int(max(0, pan if side == 0 else -pan) * 0.0006 * SR)
            where = int(at * SR) + lag + np.arange(len(sound))
            keep = slice(None) if self.loop else where < self.n
            np.add.at(self.dry[side], where[keep] % self.n, sound[keep] * gain * level * (1 - 0.7 * far))
            np.add.at(self.send[side], where[keep] % self.n, sound[keep] * gain * level * (0.35 + 0.65 * far))

    def mix(self, rng: Rng, tail: float, wet: float, dark: float, first: float = 0.008, walls: int = 14) -> np.ndarray:
        """Convolves the send with a synthetic space: uneven early walls, then a tail whose highs die first."""
        m = min(self.n, int(tail * 1.6 * SR))
        t = np.arange(m) / SR
        out = np.zeros_like(self.dry)
        for side in range(2):
            impulse = np.zeros(m)
            for low, high, share in ((80, 400, 1.0), (400, 1600, 0.8), (1600, 5000, 0.55 * dark), (5000, 12000, 0.3 * dark * dark)):
                impulse += shaped(m, rng, band(low, high)) * exp(-t / (tail / 6.9 * 3 * share + 0.01)) * share
            impulse *= np.minimum(1, t / 0.02) * 0.1
            for wall in range(walls):
                at = int((first + 0.004 * float(power(float(wall), 1.35)) + rng.uniform(0, 0.004)) * SR)
                if at < m:
                    impulse[at] += rng.choice([-1, 1]) * 0.55 * math.prod([0.84] * wall)
            size = self.n if self.loop else self.n + m
            a_re, a_im = exact.rfft(self.send[side], size)
            b_re, b_im = exact.rfft(impulse, size)
            wetted = exact.irfft(a_re * b_re - a_im * b_im, a_re * b_im + a_im * b_re, size)[: self.n]
            out[side] = self.dry[side] + wet * wetted
        if not self.loop:
            fade = int(0.08 * SR)
            out[:, -fade:] *= np.linspace(1, 0, fade)
        return out


def bubble(stage: Stage, rng: Rng, at: float, gain: float, pan: float, far: float = 0) -> None:
    """A bubble rings at a pitch set by its size and rises as it nears the surface."""
    f = float(exp(rng.uniform(float(exact.log(380.0)), float(exact.log(2600.0)))))
    m = int(min(0.09, 26 / f) * SR)
    t = np.arange(m) / SR
    tone = sin(2 * PI * (f * t + f * rng.uniform(0.5, 3) * t * t)) * exp(-t * f / 9) * np.minimum(1, t / 0.0007)
    stage.put(tone, at, gain * rng.uniform(0.2, 1), pan + rng.normal(0, 0.15), far)


# MARK: a smithy

ANVIL = np.array([1, 1.42, 1.93, 2.31, 2.86, 3.37, 4.05, 4.62, 5.41, 6.3, 7.2, 8.4, 9.7, 11.3])


def hammer(rng: Rng, strength_of: float, on_iron: bool) -> np.ndarray:
    """One blow. Hot iron on the anvil swallows the ring; a bare anvil sings. Where the hammer lands
    decides which modes speak, so no two blows are alike."""
    spot = rng.uniform(0.15, 0.85)
    strength = np.abs(sin(PI * spot * np.arange(1, len(ANVIL) + 1))) / (1 + 0.10 * np.arange(len(ANVIL)) / strength_of)
    ring = 0.055 if on_iron else 0.5
    out = np.zeros(int(1.4 * SR))

    def lay(x, gain):
        out[: len(x)] += x[: len(out)] * gain

    base = 742
    lay(modes(1.3, base * ANVIL * rng.uniform(0.998, 1.002, len(ANVIL)), ring / (1 + 0.16 * (ANVIL - 1)), strength, rng), 0.17 if on_iron else 0.24)
    lay(modes(1.3, base * ANVIL * 1.0017, ring * 0.9 / (1 + 0.16 * (ANVIL - 1)), strength, rng), 0.14 if on_iron else 0.2)  # a slow beat
    lay(modes(0.25, [88, 143, 211, 305], [0.05, 0.04, 0.03, 0.02], [1, 0.8, 0.5, 0.35], rng), 0.26 * strength_of)  # the block under it
    lay(click(0.03, 0.0016, 1800, 11000, rng), 0.85 * strength_of)
    lay(click(0.09, 0.016, 600, 4200, rng), 0.42 * strength_of if on_iron else 0.12 * strength_of)
    if on_iron:  # scale flying off
        for _ in range(rng.integers(5, 14)):
            spark = click(0.012, 0.0014, 3500, 14000, rng) * rng.uniform(0.02, 0.09)
            at = int(rng.uniform(0.004, 0.16) * SR)
            out[at : at + len(spark)] += spark
    return out * strength_of


def crackle(stage: Stage, rng: Rng, seconds: float, rate: float, gain: float, pan: float, far: float = 0) -> None:
    for _ in range(rng.poisson(rate * seconds)):
        loud = rng.pareto(2.2) * 0.22
        pop = click(0.03, rng.uniform(0.0006, 0.004), rng.uniform(500, 1800), rng.uniform(3500, 11000), rng)
        stage.put(pop, rng.uniform(0, seconds), min(1, loud) * gain, pan + rng.normal(0, 0.12), far)


def smithy() -> np.ndarray:
    rng, seconds = np.random.default_rng(4101), 24.0
    stage = Stage(seconds, True)
    n = stage.n
    t = np.arange(n) / SR

    def stroke(phase, start, length):
        s = sin(PI * np.clip((phase - start) / length, 0, 1))
        return np.where((phase >= start) & (phase < start + length), s * s, 0)

    # Bellows: a leather breath in and out, driving the fire; six uneven strokes.
    breath = np.zeros(n)
    for at in np.arange(6) * 4 + rng.uniform(-0.35, 0.35, 6):
        phase = (t - at) % seconds
        breath += stroke(phase, 0, 1.7) + 0.35 * stroke(phase, 2.0, 1.1)
    for side, seed in ((0, 1), (1, 2)):
        own = np.random.default_rng(4110 + seed)
        roar = shaped(n, own, band(60, 420, 1.4)) * (0.35 + 0.9 * breath) + shaped(n, own, band(500, 2300, 1.5)) * breath * 0.42
        air = shaped(n, own, band(1800, 6500, 1)) * (breath * breath) * 0.09
        stage.dry[side] += (roar + air) * 0.030
        stage.send[side] += roar * 0.012
    crackle(stage, rng, seconds, 9, 0.16, -0.45)
    # Work comes in bursts, as a smith works a heat: blows on iron, a tap on the bare anvil, a turn of the piece.
    at = 0.5
    for heat, (blows, pace) in enumerate(((7, 0.56), (9, 0.50), (6, 0.60), (4, 0.42))):
        for blow in range(blows):
            tap = blow % 4 == 3
            stage.put(hammer(rng, rng.uniform(0.32, 0.45) if tap else rng.uniform(0.78, 1.05), not tap), at, 0.62, 0.12 + rng.normal(0, 0.03))
            if tap:
                stage.put(hammer(rng, 0.18, False), at + 0.13, 0.5, 0.12)  # the hammer bounces
            at += pace * rng.uniform(0.92, 1.1) * (0.8 if tap else 1)
        if heat == 1:  # quench
            m = int(2.2 * SR)
            hiss = shaped(m, rng, band(1500, 9000, 1)) * exp(-np.arange(m) / SR / 0.55) * np.minimum(1, np.arange(m) / SR / 0.03)
            stage.put(hiss, at + 0.35, 0.11, 0.5)
            for _ in range(60):
                bubble(stage, rng, at + 0.4 + rng.exponential(0.5), 0.05, 0.5)
        else:  # tongs and a bar laid down
            for k in range(3):
                bar = modes(0.35, 1130 * np.array([1, 2.76, 5.4, 8.9]) * rng.uniform(0.9, 1.1), [0.09, 0.05, 0.03, 0.02], [1, 0.7, 0.5, 0.3], rng)
                stage.put(bar + np.pad(click(0.02, 0.002, 1500, 9000, rng), (0, len(bar) - int(0.02 * SR))), at + 0.25 + k * rng.uniform(0.07, 0.13), 0.07 / (k + 1), 0.55)
        at += 1.9 + rng.uniform(0, 0.5)
    return stage.mix(rng, tail=0.7, wet=0.42, dark=0.8)


# MARK: a harbour

def creak(rng: Rng, seconds: float, low: float, high: float) -> np.ndarray:
    """Rope and timber under strain: stick and slip, each slip knocking the wood."""
    n = int(seconds * SR)
    out, at, force = np.zeros(n), 0.0, rng.uniform(0.6, 1)
    while at < seconds - 0.03:
        swell = float(sin(PI * at / seconds))
        slip = exp(-np.arange(int(0.02 * SR)) / SR / 0.0011) * rng.uniform(0.6, 1) * swell * force
        i = int(at * SR)
        out[i : i + len(slip)] += slip[: n - i]
        at += 1 / (low + (high - low) * swell) * rng.uniform(0.82, 1.2)
    out = resonant(out, ((rng.uniform(260, 340), 9, 1), (rng.uniform(590, 720), 12, 0.8), (rng.uniform(1150, 1400), 14, 0.5), (2300, 10, 0.2)))
    return out / (np.abs(out).max() + 1e-9)


def gull(rng: Rng, seconds: float, pitch: float, fall: float) -> np.ndarray:
    """One cry: a harsh voice that breaks upward, holds and falls, through a beak's resonances."""
    n = int(seconds * SR)
    x = np.arange(n) / n
    rise = (x - 0.22) / 0.16
    contour = pitch * (0.78 + 0.34 * exp(-(rise * rise)) + 0.2 * (1 - x) - fall * (x * x))
    contour *= 1 + 0.012 * wander(n, rng, 26, -1, 1)
    phase = 2 * PI * np.cumsum(contour) / SR
    voice = sum(sin(k * phase + 0.4 * sin(phase / 2)) / float(power(float(k), 0.85)) for k in range(1, 9))
    voice = voice * (1 + 0.35 * sin(phase / 2)) + shaped(n, rng, band(1500, 6000)) * 0.16
    out = resonant(voice, ((1450, 2.6, 1), (2900, 3.5, 0.8), (4700, 4, 0.35))) * np.minimum(1, x / 0.07) * power(np.minimum(1, (1 - x) / 0.35), 1.4)
    return out / np.abs(out).max()


VOWELS = np.array([[730, 1090, 2440], [530, 1840, 2480], [390, 1990, 2550], [570, 840, 2410], [440, 1020, 2240], [490, 1350, 1690]])


def talker(rng: Rng, seconds: float, pitch: float) -> np.ndarray:
    """Someone talking too far off to understand: syllables with a voice's melody and vowels, no words."""
    n = int(seconds * SR)
    out, at = np.zeros(n), rng.uniform(0, 0.5)
    while at < seconds - 0.4:
        phrase = int(rng.integers(3, 10))
        for k in range(phrase):
            length = rng.uniform(0.10, 0.24)
            m = int(length * SR)
            if int(at * SR) + m >= n:
                break
            x = np.arange(m) / m
            melody = pitch * (1.18 - 0.3 * k / phrase) * (1 + 0.1 * sin(PI * x + rng.uniform(0, 3)))
            phase = np.cumsum(melody) / SR
            source = -np.diff(power(np.mod(phase, 1), 2.2), prepend=0) + rng.standard_normal(m) * 0.015
            vowel = VOWELS[rng.integers(len(VOWELS))] * (1.16 if pitch > 170 else 1)
            voiced = resonant(source, [(c, 7, a) for c, a in zip(vowel, (1, 0.5, 0.2))])
            out[int(at * SR) : int(at * SR) + m] += voiced * power(np.maximum(sin(PI * x), 0), 0.8) * rng.uniform(0.5, 1)
            at += length * rng.uniform(0.85, 1.1)
        at += rng.uniform(0.35, 2.2)
    return out / (exact.std(out) + 1e-9)


def harbour() -> tuple[np.ndarray, np.ndarray]:
    """The quay scene as two layers in one room: the shore (sea, wind, gulls), which any coast has,
    and the quay (people, cooper, moorings, a hull and a ship's bell), which only a harbour has.
    One stream of random draws places both, so added together they are the scene as approved."""
    rng, seconds = np.random.default_rng(4207), 36.0
    shore, quay = Stage(seconds, True), Stage(seconds, True)
    n = shore.n
    swell = wander(n, rng, 0.16)
    for side in range(2):
        own = np.random.default_rng(4220 + side)
        near = np.roll(swell, int(side * 0.35 * SR))
        sea = shaped(n, own, band(70, 700, 1)) * (0.25 + 0.6 * near) + shaped(n, own, band(900, 5200, 1)) * power(near, 2.2) * 0.24
        breeze = shaped(n, own, band(180, 900, 1.5))
        gusts = wander(n, own, 0.12)
        wind = breeze * (gusts * gusts) * 0.22
        shore.dry[side] += (sea + wind) * 0.05
        shore.send[side] += sea * 0.01
    # Water slapping the piles: each slap is a wash with a cloud of bubbles behind it.
    at = 0.3
    while at < seconds:
        pan, force = rng.uniform(-0.75, 0.75), rng.uniform(0.4, 1)
        m = int(rng.uniform(0.35, 0.8) * SR)
        x = np.arange(m) / m
        shore.put(shaped(m, rng, band(260, 2600, 1)) * np.minimum(1, x / 0.12) * power(1 - x, 2.2), at, 0.055 * force, pan)
        for _ in range(int(26 * force)):
            bubble(shore, rng, at + 0.04 + rng.gamma(2, 0.13), 0.055 * force, pan)
        at += rng.uniform(0.7, 2.1)
    for at, length in ((2.4, 1.3), (9.1, 0.9), (13.2, 1.7), (21.5, 1.1), (27.8, 1.5), (33.6, 0.8)):  # moorings
        quay.put(creak(rng, length, 16, rng.uniform(48, 85)), at, 0.085, rng.uniform(-0.6, -0.1), 0.15)
    for at in (3.9, 10.3, 15.2, 22.9, 29.6):  # a hull nudging the quay
        hull = modes(0.5, np.array([96, 151, 233, 342, 518]) * rng.uniform(0.93, 1.07), [0.13, 0.1, 0.07, 0.05, 0.03], [1, 0.9, 0.6, 0.4, 0.2], rng)
        quay.put(hull, at, 0.05, -0.35, 0.2)
    for at, count, pan, far in ((5.0, 5, 0.6, 0.45), (12.0, 2, -0.7, 0.7), (18.6, 7, 0.1, 0.3), (26.2, 3, -0.3, 0.6), (31.0, 2, 0.8, 0.75)):
        pitch = rng.uniform(820, 1010)
        for k in range(count):
            length = 0.62 if k == 0 else rng.uniform(0.24, 0.36)
            shore.put(gull(rng, length, pitch * (1 - 0.02 * k), rng.uniform(0.18, 0.4)), at, 0.085 * (1 - 0.07 * k), pan + 0.05 * k, far)
            at += length * rng.uniform(1.0, 1.25)
    for person in range(9):  # the quay's people, too far off to follow
        quay.put(talker(rng, seconds, rng.uniform(95, 135) if person % 3 else rng.uniform(185, 235)), 0, 0.0065, rng.uniform(-0.57, 0.53), 0.62)
    for at in (7.6, 7.95, 8.32, 16.9, 17.3, 24.1, 24.45, 24.8):  # a cooper at work, further up
        quay.put(modes(0.3, np.array([310, 497, 760, 1130, 1660]) * rng.uniform(0.96, 1.04), [0.05, 0.04, 0.03, 0.02, 0.012], [1, 0.8, 0.6, 0.4, 0.3], rng), at, 0.045, 0.55, 0.6)
    bell = np.array([0.5, 1, 1.183, 1.506, 2, 2.514, 2.662, 3.011, 4.166, 5.43])
    for at in (14.3, 14.75):  # a ship's bell
        quay.put(modes(3.5, 987 * bell, 1.5 / (0.6 + bell), [0.3, 0.8, 0.5, 0.3, 0.7, 0.2, 0.2, 0.3, 0.2, 0.1], rng), at, 0.022, -0.6, 0.55)
    same_room = copy.deepcopy(rng)
    return tuple(stage.mix(draws, tail=1.8, wet=0.38, dark=0.55, first=0.03) for stage, draws in ((shore, rng), (quay, same_room)))


# MARK: a town from above

def town() -> np.ndarray:
    """A working town heard from high up: a low hum, many voices with no words, far knocks and carts.
    Everything comes at its own random time, so there is no beat to pick out, and everything is far
    off and dulled, so no single workshop stands forward."""
    rng, seconds = np.random.default_rng(4401), 40.0
    stage, distant = Stage(seconds, True), Stage(seconds, True)  # what is far off is dulled in one go
    n = stage.n
    for side in range(2):
        own = np.random.default_rng(4410 + side)
        hum = shaped(n, own, band(70, 320, 1.5)) * wander(n, own, 0.11, 0.6, 1)
        stir = shaped(n, own, band(280, 1100, 1)) * wander(n, own, 0.23, 0.25, 1)
        stage.dry[side] += hum * 0.022 + stir * 0.011
        stage.send[side] += stir * 0.006
    for person in range(7):  # each heard from two places, half a loop apart: as good as fourteen
        voice = talker(rng, seconds, rng.uniform(95, 140) if person % 3 else rng.uniform(180, 240))
        pan = rng.uniform(-0.9, 0.9)
        rng.uniform(-0.9, 0.9)  # unused; it keeps every later draw where it was
        distant.put(voice, 0, 0.0038, pan)
        distant.put(voice, seconds / 2, 0.0038, -pan)  # the mirror place, so neither ear gets the crowd
    for _ in range(rng.poisson(1.7 * seconds)):  # work going on, too far off to name
        pitch = float(exp(rng.uniform(float(exact.log(180.0)), float(exact.log(900.0)))))
        ratios = np.array([1, 1.6, 2.4, 3.3]) * rng.uniform(0.9, 1.1, 4)
        knock = modes(0.25, pitch * ratios, [0.05, 0.035, 0.025, 0.015], [1, 0.6, 0.35, 0.2], rng)
        distant.put(knock, rng.uniform(0, seconds), float(power(rng.uniform(0.2, 1), 2)) * 0.022, rng.uniform(-0.8, 0.8))
    for _ in range(9):  # carts crossing cobbles
        m = int(rng.uniform(2.5, 5) * SR)
        swell = sin(PI * np.arange(m) / m)
        cart = shaped(m, rng, band(90, 600, 1.5)) * swell * swell * wander(m, rng, 9, 0.3, 1)
        distant.put(cart, rng.uniform(0, seconds), 0.007, rng.uniform(-0.8, 0.8))
    corner = rfreq(n) / 1200
    dull = 1 / np.sqrt(1 + corner * corner)
    for side in range(2):
        far_off = filtered(distant.dry[side], dull, n)
        stage.dry[side] += far_off * 0.4
        stage.send[side] += far_off * 0.9
    mixed = stage.mix(rng, tail=1.6, wet=0.55, dark=0.45, first=0.035)
    edge = rfreq(n) / 2200
    softer = 1 / np.sqrt(1 + edge * edge * edge * edge)
    return np.stack([filtered(side, softer, n) for side in mixed])


# MARK: a building set down

def placed(take: int) -> np.ndarray:
    """A frame lands on its footing: the beam, the ground under it, loose boards, then two pegs driven home."""
    rng = np.random.default_rng(4300 + take)
    stage = Stage(1.9, False)
    beam = np.array([1, 1.51, 2.07, 2.78, 3.4, 4.3, 5.5, 6.9, 9.1]) * rng.uniform(262, 292)
    stage.put(modes(0.6, beam * rng.uniform(0.98, 1.02, 9), 0.11 / (1 + 0.42 * np.arange(9)), 1 / (1 + 0.35 * np.arange(9)), rng), 0.012, 0.52, -0.08)
    stage.put(modes(0.35, [52, 79, 118], [0.075, 0.06, 0.04], [1, 0.8, 0.4], rng), 0.010, 0.30, 0)
    stage.put(click(0.12, 0.011, 900, 8000, rng), 0.011, 0.9, 0)
    stage.put(click(0.3, 0.055, 250, 2200, rng), 0.014, 0.42, 0.05)
    for _ in range(90):  # soil and grit
        stage.put(click(0.012, 0.0022, rng.uniform(700, 2500), rng.uniform(3000, 9000), rng), 0.02 + rng.gamma(1.6, 0.055), 0.14 * rng.uniform(0.2, 1), rng.normal(0, 0.45))
    at = 0.075
    for board in range(3 + take % 2):  # boards settling on each other
        tone = np.array([1, 1.7, 2.6, 3.9, 5.2]) * rng.uniform(300, 520)
        fade = math.prod([0.72] * board)
        stage.put(modes(0.25, tone, 0.045 / (1 + 0.5 * np.arange(5)), [1, 0.7, 0.5, 0.3, 0.2], rng), at, 0.24 * fade, rng.uniform(-0.45, 0.45))
        stage.put(click(0.03, 0.003, 900, 7000, rng), at, 0.2 * fade, 0)
        at += rng.uniform(0.045, 0.085)
    at = 0.52 + rng.uniform(-0.03, 0.03)
    for peg in range(2):
        rise = 1 + 0.09 * peg
        stage.put(modes(0.3, np.array([415, 655, 1010, 1540, 2280]) * rise * rng.uniform(0.98, 1.02), [0.055, 0.04, 0.03, 0.018, 0.012], [1, 0.8, 0.6, 0.45, 0.3], rng), at, 0.24 + 0.05 * peg, 0.25)
        stage.put(click(0.03, 0.0022, 1200, 9000, rng), at, 0.36, 0.25)
        at += 0.215 + rng.uniform(-0.012, 0.012)
    return stage.mix(rng, tail=0.75, wet=0.36, dark=0.7, first=0.012)


def finish(x: np.ndarray, rms: float | None = None, peak: float = 0.84) -> np.ndarray:
    """Brings `x` to `rms`, or else to `peak`, then a soft knee instead of a hard clip."""
    x = x - np.array([[exact.mean(side)] for side in x])
    x = x * (rms / math.sqrt(exact.mean(x * x)) if rms else peak / np.abs(x).max())
    knee = 0.7 * peak
    over = np.abs(x) > knee
    x[over] = np.sign(x[over]) * (knee + (peak - knee) * exact.tanh((np.abs(x[over]) - knee) / (peak - knee)))
    return x


def finish_layers(layers, rms: float, peak: float = 0.84) -> list[np.ndarray]:
    """Each layer at the gain that brings their sum to `rms`, as `finish` would bring the sum. Their
    files add back to that only while the sum stays under the soft knee, so it must."""
    centred = [x - np.array([[exact.mean(side)] for side in x]) for x in layers]
    whole = sum(centred[1:], centred[0])
    gain = rms / math.sqrt(exact.mean(whole * whole))
    assert np.abs(whole).max() * gain <= 0.7 * peak, "the layers' sum would reach the soft knee"
    return [x * gain for x in centred]
