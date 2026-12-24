"""Recipes for the game's procedural sounds.

Each recipe returns mono samples at its sample rate. Loops are periodic:
events are scheduled into a buffer of the loop's length and their tails
wrap around to the start, so the end flows into the beginning.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Callable

from audio import dsp

SR = 44100  # every sound renders at this rate

# Loudness targets per bus, as linear RMS. One-shots are measured over their
# loudest 50 ms, loops and beds over their whole length, so a coin and a
# chime sound equally loud, and every workshop sits at one level under them.
LEVELS = {"sfx": 0.22, "loop": 0.10, "ambient": 0.06}


@dataclass(frozen=True)
class Sound:
    path: str
    title: str
    bus: str
    render: Callable[[], list[float]]


def room(signal: list[float], sr: int, wrap: bool = False, wet: float = 0.35) -> list[float]:
    """A small timber room: a handful of early reflections, darker as they arrive later."""
    out = list(signal)
    for delay, gain in ((0.019, 0.5), (0.031, 0.38), (0.047, 0.3), (0.067, 0.22), (0.089, 0.15)):
        echo = dsp.lowpass(signal, 5000 - delay * 30000, sr)
        dsp.mix_into(out, echo, int(delay * sr), wet * gain, wrap=wrap)
    return out


def wood_knock(sr: int, pitch: float, rng: dsp.Rng, length: float = 0.25) -> list[float]:
    """A mallet or axe on timber: a short noise click exciting a few inharmonic body modes."""
    n = int(length * sr)
    click = dsp.mul(dsp.highpass(dsp.white(n, rng), 1500, sr), dsp.decay_env(n, 0.0005, 0.004, sr))
    body = dsp.silence(n)
    for ratio, decay, amp in ((1.0, 0.07, 1.0), (2.32, 0.04, 0.55), (4.1, 0.025, 0.3), (6.7, 0.015, 0.15)):
        dsp.mix_into(body, dsp.mode(n, pitch * ratio * rng.uniform(0.98, 1.02), decay, sr, amp), 0)
    return [c * 0.6 + b for c, b in zip(click, body)]


def saw_stroke(sr: int, length: float, brightness: float, rng: dsp.Rng) -> list[float]:
    """One pull of a frame saw: rasping teeth over a wooden body, swelling and fading."""
    n = int(length * sr)
    noise = dsp.white(n, rng)
    rasp = dsp.bandpass(noise, 2400 * brightness, 1.1, sr)
    body = dsp.bandpass(noise, 520, 2.0, sr)
    out = []
    for i in range(n):
        t = i / n
        swell = dsp.sin_turns(t / 2)  # 0 → 1 → 0 over the stroke
        teeth = 0.55 + 0.45 * abs(dsp.sin_turns(i * 38 / sr))
        out.append(swell * swell * teeth * (rasp[i] * 1.4 + body[i] * 0.8))
    return out


def sawmill() -> list[float]:
    rng = dsp.Rng(11)
    n = int(3.0 * SR)
    out = dsp.silence(n)
    for k, start in enumerate((0.0, 0.75, 1.5, 2.25)):
        stroke = saw_stroke(SR, 0.72, 1.12 if k % 2 == 0 else 0.92, rng)
        dsp.mix_into(out, stroke, int(start * SR), 1.0 if k % 2 == 0 else 0.8, wrap=True)
    return room(out, SR, wrap=True, wet=0.25)


def lumberjack() -> list[float]:
    rng = dsp.Rng(23)
    n = int(3.0 * SR)
    out = dsp.silence(n)
    for start, pitch, gain in ((0.1, 190.0, 1.0), (1.55, 175.0, 0.85)):
        dsp.mix_into(out, wood_knock(SR, pitch, rng, 0.4), int(start * SR), gain, wrap=True)
        # The blade working loose: a quieter, higher knock just after.
        dsp.mix_into(out, wood_knock(SR, pitch * 2.6, rng, 0.15), int((start + 0.09) * SR), 0.18 * gain, wrap=True)
    return room(out, SR, wrap=True, wet=0.45)


def chirp(sr: int, start_hz: float, end_hz: float, length: float, vibrato: float = 0.0) -> list[float]:
    """One bird syllable: a pure tone gliding between two pitches with a soft envelope."""
    n = int(length * sr)
    phase = 0.0
    out = []
    for i in range(n):
        t = i / n
        freq = start_hz + (end_hz - start_hz) * t + vibrato * dsp.sin_turns(i * 30 / sr)
        phase += freq / sr
        env = dsp.sin_turns(t / 2)
        out.append(env * env * dsp.sin_turns(phase))
    return out


def forest_birds() -> list[float]:
    """A spring wood: leaves stirring under scattered song from three kinds of bird."""
    rng = dsp.Rng(47)
    sr = SR
    n = int(16.0 * sr)
    breeze = dsp.lowpass(dsp.lowpass(dsp.lowpass(dsp.white(n + sr, rng), 700, sr), 900, sr), 1200, sr)
    swell = [0.6 + 0.4 * dsp.sin_turns(i / (n + sr) * 2) for i in range(n + sr)]
    out = dsp.scale(dsp.loop_crossfade(dsp.mul(breeze, swell), n), 2.0)
    t = 0.3
    while t < 16.0:
        kind = rng.next_u64() % 3
        at = int(t * sr)
        gain = rng.uniform(0.25, 0.6)
        if kind == 0:  # trill: a quick run of falling notes
            base = rng.uniform(3600, 4600)
            for k in range(int(rng.uniform(5, 10))):
                dsp.mix_into(out, chirp(sr, base, base * 0.8, 0.045), at + int(k * 0.06 * sr), gain, wrap=True)
        elif kind == 1:  # whistle: two long glides, up then down
            base = rng.uniform(2200, 2900)
            dsp.mix_into(out, chirp(sr, base, base * 1.35, 0.22, 40), at, gain, wrap=True)
            dsp.mix_into(out, chirp(sr, base * 1.3, base * 0.95, 0.3, 40), at + int(0.3 * sr), gain * 0.8, wrap=True)
        else:  # warble: short notes hopping around
            for k in range(int(rng.uniform(3, 6))):
                hz = rng.uniform(2600, 4200)
                dsp.mix_into(out, chirp(sr, hz, hz * rng.uniform(0.85, 1.2), 0.08, 120), at + int(k * 0.11 * sr), gain, wrap=True)
        t += rng.uniform(0.7, 2.2)
    return out


def metal_strike(sr: int, pitch: float, rng: dsp.Rng, length: float = 0.9) -> list[float]:
    """Hammer on an anvil: a bright click, then inharmonic ringing modes."""
    n = int(length * sr)
    out = dsp.mul(dsp.highpass(dsp.white(n, rng), 3000, sr), dsp.decay_env(n, 0.0003, 0.003, sr))
    for ratio, decay, amp in ((1.0, 0.35, 0.6), (2.76, 0.22, 0.5), (5.40, 0.12, 0.35), (8.93, 0.07, 0.2)):
        dsp.mix_into(out, dsp.mode(n, pitch * ratio, decay, sr, amp), 0)
    return out


def swell(n: int, rng: dsp.Rng, cutoff: float, sr: int, rate: float) -> list[float]:
    """Filtered noise breathing in and out `rate` times over its length."""
    noise = dsp.lowpass(dsp.lowpass(dsp.white(n, rng), cutoff, sr), cutoff, sr)
    return [x * (0.55 + 0.45 * dsp.sin_turns(i * rate / n)) for i, x in enumerate(noise)]


def mill() -> list[float]:
    """Millstones rumbling under a turning shaft that creaks once a revolution."""
    rng = dsp.Rng(67)
    n = int(4.0 * SR)
    rumble = dsp.loop_crossfade(dsp.lowpass(swell(n + SR // 2, rng, 160, SR, 2), 220, SR), n)
    out = dsp.scale(rumble, 3.0)
    for at in (0.3, 2.3):
        m = int(0.45 * SR)
        phase = 0.0
        creak = []
        for i in range(m):
            t = i / m
            phase += (190 + 70 * t) / SR
            saw = phase - int(phase) - 0.5
            env = dsp.sin_turns(t / 2)
            creak.append(saw * env * env * (0.7 + 0.3 * rng.noise()))
        dsp.mix_into(out, dsp.bandpass(creak, 900, 2.5, SR), int(at * SR), 0.9, wrap=True)
    return room(out, SR, wrap=True)


def oven() -> list[float]:
    """A wood fire: a low roar with sparks crackling at random."""
    rng = dsp.Rng(71)
    n = int(4.0 * SR)
    roar = dsp.loop_crossfade(dsp.bandpass(swell(n + SR // 2, rng, 900, SR, 3), 250, 0.6, SR), n)
    out = dsp.scale(roar, 2.0)
    t = 0.0
    while t < 4.0:
        m = int(rng.uniform(0.002, 0.008) * SR)
        crack = dsp.mul(dsp.highpass(dsp.white(m, rng), 2000, SR), dsp.decay_env(m, 0.0002, m / SR / 3, SR))
        dsp.mix_into(out, crack, int(t * SR), rng.uniform(0.2, 0.9), wrap=True)
        t += rng.uniform(0.03, 0.35)
    return out


def forge() -> list[float]:
    """A smith at the anvil: two heavy blows and a light one, with the bellows breathing."""
    rng = dsp.Rng(73)
    n = int(3.0 * SR)
    bellows = dsp.loop_crossfade(dsp.bandpass(swell(n + SR // 2, rng, 1200, SR, 1), 320, 0.8, SR), n)
    out = dsp.scale(bellows, 0.8)
    for at, pitch, gain in ((0.2, 860.0, 1.0), (0.75, 870.0, 0.95), (1.15, 1240.0, 0.4)):
        dsp.mix_into(out, metal_strike(SR, pitch, rng), int(at * SR), gain, wrap=True)
    return room(out, SR, wrap=True)


def mine() -> list[float]:
    """A pick biting rock, chips of stone skittering after each blow."""
    rng = dsp.Rng(79)
    n = int(3.0 * SR)
    out = dsp.silence(n)
    for at in (0.15, 1.6):
        m = int(0.3 * SR)
        hit = dsp.mul(dsp.highpass(dsp.white(m, rng), 1200, SR), dsp.decay_env(m, 0.0002, 0.012, SR))
        for ratio, decay in ((1.0, 0.03), (1.9, 0.02), (3.3, 0.015)):
            dsp.mix_into(hit, dsp.mode(m, 1450 * ratio, decay, SR, 0.4), 0)
        dsp.mix_into(out, hit, int(at * SR), 1.0, wrap=True)
        for k in range(6):
            chip = dsp.mul(dsp.bandpass(dsp.white(400, rng), rng.uniform(2500, 5000), 3, SR), dsp.decay_env(400, 0.0002, 0.002, SR))
            dsp.mix_into(out, chip, int((at + 0.08 + k * rng.uniform(0.02, 0.06)) * SR), rng.uniform(0.15, 0.4), wrap=True)
    return room(out, SR, wrap=True, wet=0.55)


def bubble(sr: int, freq: float, length: float) -> list[float]:
    """One bubble bursting: a quick decaying tone whose pitch rises as it shrinks."""
    n = int(length * sr)
    phase = 0.0
    out = []
    for i in range(n):
        t = i / n
        phase += freq * (1 + 1.5 * t) / sr
        out.append((1 - t) * (1 - t) * dsp.sin_turns(phase))
    return out


def brewing() -> list[float]:
    """A vat working: bubbles rising through wort, a low slosh underneath."""
    rng = dsp.Rng(83)
    n = int(4.0 * SR)
    out = dsp.scale(dsp.loop_crossfade(dsp.lowpass(swell(n + SR // 2, rng, 300, SR, 2), 400, SR), n), 1.5)
    t = 0.0
    while t < 4.0:
        dsp.mix_into(out, bubble(SR, rng.uniform(300, 950), rng.uniform(0.02, 0.06)), int(t * SR), rng.uniform(0.15, 0.5), wrap=True)
        t += rng.uniform(0.04, 0.25)
    return room(out, SR, wrap=True)


def shipwright() -> list[float]:
    """Caulking a hull: a mallet driving a caulking iron, in a broken rhythm."""
    rng = dsp.Rng(89)
    n = int(3.0 * SR)
    out = dsp.silence(n)
    for at in (0.0, 0.32, 0.64, 1.4, 1.72, 2.25):
        dsp.mix_into(out, wood_knock(SR, rng.uniform(125, 140), rng, 0.35), int(at * SR), 1.0, wrap=True)
        dsp.mix_into(out, dsp.mode(int(0.15 * SR), 2300, 0.03, SR, 0.15), int(at * SR), 1.0, wrap=True)
    return room(out, SR, wrap=True, wet=0.5)


def bed(seconds: float, seed: int, cutoff: float, gusts: float, level: float) -> tuple[list[float], dsp.Rng, int]:
    """A seamless stretch of breeze: noise darkened to `cutoff`, swelling `gusts` times."""
    rng = dsp.Rng(seed)
    n = int(seconds * SR)
    breeze = dsp.lowpass(dsp.lowpass(dsp.white(n + SR, rng), cutoff, SR), cutoff * 1.5, SR)
    shaped = [x * (0.5 + 0.5 * dsp.sin_turns(i * gusts / (n + SR))) for i, x in enumerate(breeze)]
    return dsp.scale(dsp.loop_crossfade(shaped, n), level), rng, n


def summer_meadow() -> list[float]:
    """A hot afternoon: crickets pulsing in chorus, cicadas swelling, a lazy breeze."""
    out, rng, n = bed(16.0, 173, 600, 2, 1.5)
    for voice in range(5):  # crickets: short 4–5 kHz chirps in steady trains
        hz, rate, at = rng.uniform(4200, 5200), rng.uniform(2.5, 4.0), rng.uniform(0, 1)
        pulse = chirp(SR, hz, hz, 0.035)
        t = at
        while t < 16.0:
            for k in range(3):
                dsp.mix_into(out, pulse, int((t + k * 0.045) * SR), 0.12 + 0.03 * voice, wrap=True)
            t += 1 / rate * rng.uniform(0.9, 1.1)
    for at in (2.0, 9.5):  # cicadas: a buzzing swell, rising and falling
        m = int(4.0 * SR)
        buzz = dsp.bandpass(dsp.white(m, rng), 6500, 4, SR)
        for i in range(m):
            swell_shape = dsp.sin_turns(i / m / 2)
            buzz[i] *= swell_shape * swell_shape * (0.6 + 0.4 * dsp.sin_turns(i * 180 / SR))
        dsp.mix_into(out, buzz, int(at * SR), 1.4, wrap=True)
    return out


def autumn_wind() -> list[float]:
    """Gusts through drying leaves, and now and then a crow far off."""
    out, rng, n = bed(16.0, 179, 900, 5, 2.4)
    leaves = dsp.highpass(dsp.white(n, rng), 3000, SR)
    gust = [0.5 + 0.5 * dsp.sin_turns(i * 5 / n) for i in range(n)]
    for i in range(n):
        out[i] += leaves[i] * gust[i] * gust[i] * 0.05
    for at in (3.0, 11.2):
        for k in range(2):  # caw: a harsh, falling, nasal tone
            m = int(0.28 * SR)
            phase = 0.0
            caw = []
            for i in range(m):
                t = i / m
                phase += (720 - 180 * t) / SR
                saw = phase - int(phase) - 0.5
                env = dsp.sin_turns(t / 2)
                caw.append(saw * env * (0.8 + 0.2 * rng.noise()))
            dsp.mix_into(out, dsp.bandpass(caw, 1400, 1.5, SR), int((at + k * 0.42) * SR), 0.25, wrap=True)
    return room(out, SR, wrap=True, wet=0.5)


def winter_wind() -> list[float]:
    """A cold wind: a low roar and a thin whistle that rises and falls, nothing alive."""
    out, rng, n = bed(16.0, 181, 400, 3, 2.0)
    howl = dsp.white(n + SR, rng)
    # A resonance that drifts between 500 and 900 Hz, the wind finding a gap.
    shaped = []
    y1 = y2 = 0.0
    for i, x in enumerate(howl):
        centre = 700 + 200 * dsp.sin_turns(i * 3 / (n + SR))
        w = centre / SR
        r = 0.9985
        y = x * 0.02 + 2 * r * dsp.cos_turns(w) * y1 - r * r * y2
        y2, y1 = y1, y
        shaped.append(y * (0.4 + 0.6 * dsp.sin_turns(i * 2 / (n + SR)) * dsp.sin_turns(i * 2 / (n + SR))))
    whistle = dsp.loop_crossfade(shaped, n)
    for i in range(n):
        out[i] += whistle[i] * 0.4
    return out


def coast() -> list[float]:
    """A beach: waves swelling in and breaking every few seconds, gulls overhead."""
    rng = dsp.Rng(191)
    n = int(18.0 * SR)
    out = bed(18.0, 193, 300, 3, 1.0)[0]
    for at in (0.0, 6.2, 11.8):  # each wave: a rising wash, a break, a long hiss back
        m = int(6.5 * SR)
        wash = dsp.lowpass(dsp.white(m, rng), 1600, SR)
        hiss = dsp.highpass(dsp.white(m, rng), 2500, SR)
        wave = []
        for i in range(m):
            t = i / m
            rise = t / 0.35 if t < 0.35 else dsp.exp(-(t - 0.35) * 5)
            wave.append(wash[i] * rise + hiss[i] * rise * rise * 0.35)
        wave = dsp.fade_edges(wave, 0.0, 0.02, SR)
        dsp.mix_into(out, wave, int(at * SR), 0.9, wrap=True)
    for at in (2.5, 9.0, 14.5):  # gull: a high cry falling away, twice
        for k in range(2):
            m = int(0.35 * SR)
            phase = 0.0
            cry = []
            for i in range(m):
                t = i / m
                phase += (1500 - 500 * t) / SR
                env = dsp.sin_turns(t / 2)
                cry.append(env * (dsp.sin_turns(phase) + 0.4 * dsp.sin_turns(2 * phase) + 0.2 * dsp.sin_turns(3 * phase)))
            dsp.mix_into(out, cry, int((at + k * 0.45) * SR), 0.12, wrap=True)
    return out


def tick(pitch: float, seed: int, length: float = 0.06) -> list[float]:
    """A light tap on wood: a tiny knock with almost no body."""
    rng = dsp.Rng(seed)
    knock = wood_knock(SR, pitch, rng, length)
    return dsp.fade_edges(knock, 0.0003, 0.02, SR)


def parchment(rising: bool, seed: int) -> list[float]:
    """A sheet of parchment unrolled (or rolled up): a papery swish sweeping in pitch."""
    rng = dsp.Rng(seed)
    n = int(0.22 * SR)
    noise = dsp.white(n, rng)
    out = []
    low = 0.0
    for i, x in enumerate(noise):
        t = i / n
        sweep = t if rising else 1 - t
        a = dsp.onepole_coeff(1500 + 5000 * sweep, SR)
        low += a * (x - low)
        env = dsp.sin_turns(t / 2)
        out.append((x - low) * env * env)
    return out


def ui_open() -> list[float]:
    out = parchment(True, 211)
    dsp.mix_into(out, tick(900, 213, 0.05), int(0.17 * SR), 0.6)
    return dsp.fade_edges(out, 0.001, 0.02, SR)


def ui_close() -> list[float]:
    out = parchment(False, 217)
    dsp.mix_into(out, tick(260, 219, 0.08), int(0.16 * SR), 0.8)
    return dsp.fade_edges(out, 0.001, 0.02, SR)


def ui_select() -> list[float]:
    out = dsp.silence(int(0.12 * SR))
    dsp.mix_into(out, tick(1300, 223), 0, 1.0)
    dsp.mix_into(out, tick(1650, 227), int(0.045 * SR), 0.8)
    return out


def ui_toggle() -> list[float]:
    """A wooden latch clicking over: a click, then the catch settling."""
    out = dsp.silence(int(0.14 * SR))
    dsp.mix_into(out, tick(1100, 229), 0, 1.0)
    dsp.mix_into(out, tick(520, 233, 0.08), int(0.035 * SR), 0.9)
    return out


# Partials of a cast bronze bell (hum, prime, tierce, quint, nominal and up),
# each with its share of the strike and how long it rings relative to the hum.
BELL_PARTIALS = ((0.5, 0.5, 1.0), (1.0, 1.0, 0.7), (1.183, 0.6, 0.55), (1.506, 0.35, 0.45),
                 (2.0, 0.55, 0.35), (2.514, 0.25, 0.25), (3.011, 0.2, 0.18), (4.166, 0.12, 0.12))


def bell(sr: int, pitch: float, ring: float, rng: dsp.Rng, length: float | None = None,
         partials: tuple[tuple[float, float, float], ...] = BELL_PARTIALS) -> list[float]:
    """A struck bell at `pitch` (its prime), the hum ringing for about `ring` seconds."""
    n = int((length or ring * 1.6) * sr)
    out = dsp.mul(dsp.bandpass(dsp.white(n, rng), pitch * 3, 1.0, sr), dsp.decay_env(n, 0.0005, 0.008, sr))
    out = dsp.scale(out, 0.4)
    for ratio, amp, life in partials:
        # A slight detuning beats against the partial, as in a real casting.
        for detune in (1.0, 1.0015):
            dsp.mix_into(out, dsp.mode(n, pitch * ratio * detune, ring * life, sr, amp * 0.5, rng.uniform(0, 1)), 0)
    return dsp.fade_edges(out, 0.0005, 0.05, sr)


def peal(pitches: list[float], gap: float, ring: float, seed: int) -> list[float]:
    rng = dsp.Rng(seed)
    n = int((gap * len(pitches) + ring * 1.6) * SR)
    out = dsp.silence(n)
    for k, pitch in enumerate(pitches):
        dsp.mix_into(out, bell(SR, pitch, ring, rng), int(k * gap * SR), 0.9 if k else 1.0)
    return dsp.fade_edges(room(out, SR, wet=0.4), 0.0005, 0.2, SR)


def coins(seed: int, count: int) -> list[float]:
    """A handful of coins settling: bright, short metal clinks tumbling closer together."""
    rng = dsp.Rng(seed)
    n = int(0.6 * SR)
    out = dsp.silence(n)
    t = 0.0
    for k in range(count):
        m = int(0.12 * SR)
        clink = dsp.mul(dsp.highpass(dsp.white(m, rng), 5000, SR), dsp.decay_env(m, 0.0002, 0.002, SR))
        base = rng.uniform(3800, 5200)
        for ratio, decay in ((1.0, 0.05), (2.41, 0.03), (3.9, 0.02)):
            dsp.mix_into(clink, dsp.mode(m, base * ratio, decay, SR, 0.4), 0)
        dsp.mix_into(out, clink, int(t * SR), 1.0 - 0.6 * k / count)
        t += rng.uniform(0.03, 0.09) * (1 - 0.5 * k / count)
    return dsp.fade_edges(room(out, SR, wet=0.2), 0.0005, 0.05, SR)


def demolish() -> list[float]:
    """Timber giving way: a creak, a crack, then beams tumbling onto each other."""
    rng = dsp.Rng(101)
    n = int(1.6 * SR)
    out = dsp.silence(n)
    crack = dsp.mul(dsp.lowpass(dsp.white(int(0.4 * SR), rng), 2500, SR), dsp.decay_env(int(0.4 * SR), 0.002, 0.08, SR))
    dsp.mix_into(out, crack, int(0.05 * SR), 1.2)
    t = 0.15
    for _ in range(7):
        dsp.mix_into(out, wood_knock(SR, rng.uniform(90, 180), rng, 0.4), int(t * SR), rng.uniform(0.5, 1.0))
        t += rng.uniform(0.06, 0.18)
    rumble = dsp.mul(dsp.lowpass(dsp.white(n, rng), 200, SR), dsp.decay_env(n, 0.1, 0.4, SR))
    dsp.mix_into(out, rumble, 0, 2.0)
    return dsp.fade_edges(room(out, SR, wet=0.5), 0.0005, 0.2, SR)


def rejected() -> list[float]:
    """Two dull knocks, lower the second time: no."""
    rng = dsp.Rng(103)
    out = dsp.silence(int(0.45 * SR))
    dsp.mix_into(out, wood_knock(SR, 150, rng, 0.25), 0, 1.0)
    dsp.mix_into(out, wood_knock(SR, 118, rng, 0.25), int(0.14 * SR), 0.9)
    return dsp.fade_edges(out, 0.0005, 0.03, SR)


def chimes(pitches: list[float], gap: float, seed: int, ring: float = 1.2) -> list[float]:
    """Small bells struck lightly, like a wind chime or a hand chime."""
    rng = dsp.Rng(seed)
    n = int((gap * len(pitches) + ring * 1.6) * SR)
    out = dsp.silence(n)
    for k, pitch in enumerate(pitches):
        dsp.mix_into(out, bell(SR, pitch, ring, rng), int((k * gap + rng.uniform(0, gap * 0.2)) * SR), rng.uniform(0.6, 1.0))
    return dsp.fade_edges(room(out, SR, wet=0.3), 0.0005, 0.2, SR)


def embers() -> list[float]:
    """A fire going out: a falling hiss and the last few crackles."""
    rng = dsp.Rng(107)
    n = int(1.2 * SR)
    hiss = dsp.highpass(dsp.white(n, rng), 2500, SR)
    out = [x * (1 - i / n) * (1 - i / n) * 0.6 for i, x in enumerate(hiss)]
    for _ in range(6):
        m = int(0.005 * SR)
        crack = dsp.mul(dsp.highpass(dsp.white(m, rng), 2000, SR), dsp.decay_env(m, 0.0002, 0.0015, SR))
        dsp.mix_into(out, crack, int(rng.uniform(0.0, 0.8) * SR), rng.uniform(0.4, 1.0))
    return dsp.fade_edges(out, 0.005, 0.1, SR)


# D Dorian, the mode the period tunes lean on: the pitches the bells and chimes use.
D4, E4, F4, G4, A4, B4, C5, D5, E5, A5 = 293.66, 329.63, 349.23, 392.0, 440.0, 493.88, 523.25, 587.33, 659.26, 880.0


def ui_click() -> list[float]:
    """A soft click: a small wooden tick with a hint of body, a touch heavier than `tick`."""
    rng = dsp.Rng(241)
    out = wood_knock(SR, 780, rng, 0.09)
    return dsp.fade_edges(room(out, SR, wet=0.15), 0.0003, 0.03, SR)


def game_over() -> list[float]:
    """Two bells tolling down a fourth, the second left to ring out."""
    rng = dsp.Rng(271)
    out = dsp.silence(int(2.6 * SR))
    dsp.mix_into(out, bell(SR, D4, 0.9, rng), 0, 0.9)
    dsp.mix_into(out, bell(SR, A4 / 2, 1.2, rng), int(0.7 * SR), 1.0)
    return dsp.fade_edges(room(out, SR, wet=0.4), 0.0005, 0.4, SR)


# MARK: Foley. Struck bodies, grain textures and a yard's reflections, for the
# sounds a player hears most. Hits are built from a contact time and many short
# modes, so they keep their body on a phone speaker, which plays little below 500 Hz.

TIMBER = (1.0, 1.47, 2.09, 2.76, 3.42, 4.21, 5.4, 6.8, 8.9, 11.2)
NAIL = (1.0, 1.9, 2.7, 4.1, 5.3)
COIN = (1.0, 1.73, 2.33, 3.91, 4.11, 6.3)  # modes of a free disc


def struck(seconds: float, base: float, ratios: tuple[float, ...], ring: float, contact: float,
           rng: dsp.Rng, damping: float = 1.0, spread: float = 0.02) -> list[float]:
    """A struck body. `contact` is how long the hammer touches, in seconds: longer
    is softer and duller. High modes die faster; `spread` detunes each mode."""
    n = int(seconds * SR)
    out = dsp.silence(n)
    for k, ratio in enumerate(ratios):
        freq = base * ratio * rng.uniform(1 - spread, 1 + spread)
        soft = freq * contact
        amp = rng.uniform(0.7, 1.0) / (1 + soft * soft) / (1 + 0.15 * k)
        dsp.mix_into(out, dsp.mode(n, freq, ring / (1 + damping * (ratio - 1) * 0.45), SR, amp), 0)
    return dsp.fade_edges(out, 0.00005, 0.03, SR)


def burst(seconds: float, decay: float, low: float, high: float, rng: dsp.Rng, attack: float = 0.0004) -> list[float]:
    """Contact noise between `low` and `high` Hz."""
    n = int(seconds * SR)
    noise = dsp.highpass(dsp.lowpass(dsp.lowpass(dsp.white(n, rng), high, SR), high, SR), low, SR)
    return dsp.mul(noise, dsp.decay_env(n, attack, decay, SR))


def grains(seconds: float, count: int, low: float, high: float, rng: dsp.Rng,
           shape: Callable[[float], float] = lambda t: 1 - t) -> list[float]:
    """Tiny specks of noise: soil, straw, sacking. `shape` sets their level over 0–1."""
    n = int(seconds * SR)
    out = dsp.silence(n)
    for _ in range(count):
        t = rng.uniform()
        m = int(rng.uniform(0.002, 0.009) * SR)
        speck = dsp.bandpass(dsp.white(m, rng), rng.uniform(low, high), 1.2, SR)
        speck = [x * dsp.sin_turns(i / m / 2) for i, x in enumerate(speck)]
        dsp.mix_into(out, speck, int(t * n), rng.uniform(0.2, 1.0) * shape(t))
    return out


def yard(signal: list[float], wet: float, seed: int, tail: float = 0.15) -> list[float]:
    """Nine uneven reflections off nearby walls, each darker than the last."""
    rng = dsp.Rng(seed)
    out = signal + dsp.silence(int(tail * SR))
    for k in range(9):
        delay = 0.005 + 0.0115 * k + rng.uniform(0, 0.007)
        echo = dsp.lowpass(signal, 6500 - 580 * k, SR)
        dsp.mix_into(out, echo, int(delay * SR), wet * (1 - k / 10) * (1 if k % 2 else -1))
    return dsp.fade_edges(out, 0.0001, 0.06, SR)


def moving_band(noise: list[float], centre: Callable[[int], float], q: float) -> list[float]:
    """A bandpass whose centre, `centre(i)` Hz, moves (state-variable filter)."""
    low = band = f = 0.0
    out = []
    for i, x in enumerate(noise):
        if i % 32 == 0:
            f = 2 * dsp.sin_turns(centre(i) / SR / 2)
        low += f * band
        band += f * (x - low - band / q)
        out.append(band / q)
    return out


def place_thunk(take: int) -> list[float]:
    """One solid blow: a beam dropped into its footing, soil giving under it.
    A single brighter hit, where `rejected` is two dull falling knocks."""
    rng = dsp.Rng(1001 + take)
    out = dsp.silence(int(0.4 * SR))
    base = rng.uniform(385, 425)
    dsp.mix_into(out, struck(0.35, base, TIMBER, 0.085, 0.00022, rng, 0.6), 0, 0.8)
    dsp.mix_into(out, burst(0.08, 0.009, 900, 5200, rng), 0, 1.4)
    dsp.mix_into(out, struck(0.2, 105, (1.0, 1.6), 0.04, 0.002, rng), 0, 0.45)
    dsp.mix_into(out, grains(0.22, 50, 900, 3800, rng), int(0.008 * SR), 0.6)
    return yard(out, 0.2, 1101 + take)


def goods_down(take: int) -> list[float]:
    """A carrier's load set down softly: a crate, a sack, a basket or a small barrel."""
    rng = dsp.Rng(1201 + take)
    out = dsp.silence(int(0.26 * SR))
    thump = burst(0.12, 0.022, 200, 1100, rng, 0.003)
    if take == 0:  # crate
        dsp.mix_into(out, struck(0.2, 430, TIMBER[:6], 0.035, 0.0006, rng), 0, 0.8)
        dsp.mix_into(out, struck(0.15, 510, TIMBER[:5], 0.028, 0.0008, rng), int(0.052 * SR), 0.4)
        dsp.mix_into(out, thump, 0, 1.2)
    elif take == 1:  # sack of grain
        dsp.mix_into(out, thump, 0, 2.6)
        dsp.mix_into(out, grains(0.2, 110, 1200, 3600, rng, lambda t: (1 - t) * (1 - t)), int(0.004 * SR), 0.7)
    elif take == 2:  # wicker basket
        dsp.mix_into(out, grains(0.14, 34, 700, 2400, rng), 0, 1.5)
        dsp.mix_into(out, struck(0.12, 520, TIMBER[:5], 0.018, 0.001, rng, 1, 0.06), int(0.01 * SR), 0.6)
        dsp.mix_into(out, thump, 0, 1.0)
    else:  # small barrel
        dsp.mix_into(out, struck(0.22, 340, (1.0, 1.72, 2.4, 3.6, 4.8), 0.045, 0.0007, rng), 0, 0.9)
        dsp.mix_into(out, burst(0.05, 0.006, 700, 3000, rng, 0.001), 0, 0.9)
    return yard(out, 0.16, 1301 + take, 0.1)


def work_finished(take: int) -> list[float]:
    """The last two hammer taps on a nail, then one small warm bell."""
    rng = dsp.Rng(1401 + take)
    out = dsp.silence(int(0.85 * SR))
    gap = rng.uniform(0.115, 0.135)
    for k in range(2):
        at = int(k * gap * SR)
        dsp.mix_into(out, struck(0.2, rng.uniform(480, 520) * (1 + 0.08 * k), TIMBER, 0.045, 0.0002, rng), at, 0.4 + 0.15 * k)
        dsp.mix_into(out, struck(0.15, 2350 * (1 + 0.04 * k), NAIL, 0.022, 0.00006, rng), at, 0.12)
        dsp.mix_into(out, burst(0.04, 0.004, 1500, 6000, rng), at, 0.45)
    m = int(0.56 * SR)
    ring = dsp.silence(m)
    pitch = (A5, G4 * 2, B4 * 2)[take]
    for ratio, amp, life in ((0.5, 0.25, 0.3), (1.0, 0.8, 0.26), (1.19, 0.12, 0.17), (1.5, 0.12, 0.15),
                             (2.0, 0.34, 0.14), (2.66, 0.1, 0.08), (4.1, 0.05, 0.04)):
        for detune in (1.0, 1.0021):
            dsp.mix_into(ring, dsp.mode(m, pitch * ratio * detune, life, SR, amp * 0.5, rng.uniform()), 0)
    dsp.mix_into(out, dsp.fade_edges(ring, 0.004, 0.25, SR), int((2 * gap + 0.03) * SR), 0.75)
    return yard(out, 0.16, 1501 + take, 0.1)


def purse(take: int) -> list[float]:
    """Taxes: a few small coins into a purse on a table. Darker and shorter than a
    lone ringing coin, because it plays every five seconds."""
    rng = dsp.Rng(1601 + take)
    out = dsp.silence(int(0.7 * SR))
    count, t = (4, 5, 6)[take], 0.0
    for k in range(count):
        muffled = k / count  # later coins land on coins and ring less
        coin = struck(0.3, rng.uniform(1700, 2500), COIN, 0.085 * (1 - 0.55 * muffled), 0.00012 + 0.00006 * muffled, rng, 0.5, 0.012)
        dsp.mix_into(coin, burst(0.03, 0.0015, 1500, 5000, rng), 0, 0.5)
        dsp.mix_into(coin, struck(0.1, 430, TIMBER[:5], 0.022, 0.0006, rng), 0, 0.7)
        dsp.mix_into(out, coin, int(t * SR), rng.uniform(0.65, 1.0) * (1 - 0.35 * muffled))
        if k == 0:
            dsp.mix_into(out, coin, int(0.055 * SR), 0.28)  # the first one bounces
        t += rng.uniform(0.045, 0.1)
    dsp.mix_into(out, grains(0.25, 40, 1200, 3200, rng), int(0.05 * SR), 0.25)
    return yard(out, 0.13, 1701 + take)


def fields() -> list[float]:
    """Twelve seconds of harvest: gusts through standing corn, a scythe at a mower's
    uneven pace, and a hoe while the mower steps on."""
    rng = dsp.Rng(1801)
    n = int(12.0 * SR)
    total = n + SR

    def gust(i: int) -> float:
        return 0.5 + 0.28 * dsp.sin_turns(2 * i / n) + 0.22 * dsp.sin_turns(5 * i / n + 0.3)

    air = moving_band(dsp.white(total, rng), lambda i: 380 + 420 * gust(i), 0.6)
    leaves = dsp.highpass(dsp.lowpass(dsp.lowpass(dsp.white(total, rng), 3400, SR), 3400, SR), 1200, SR)
    flutter, slow = 0.0, dsp.onepole_coeff(14, SR)
    for i in range(total):
        flutter += slow * (abs(rng.noise()) - flutter)
        g = gust(i)
        air[i] = air[i] * 0.42 * g + leaves[i] * g * g * (flutter * 2 - 0.55) * 0.16
    out = dsp.loop_crossfade(air, n)
    for at, power in ((0.5, 0.9), (2.05, 1.0), (3.7, 0.8), (5.2, 0.95), (8.1, 0.85), (9.65, 1.0), (11.1, 0.75)):
        seconds = rng.uniform(0.42, 0.55)
        m = int(seconds * SR)
        peak, skew = rng.uniform(2700, 3800), rng.uniform(0.5, 0.65)
        shape = [dsp.sin_turns((i / m / skew if i / m < skew else 1 - (i / m - skew) / (1 - skew)) / 4) for i in range(m)]
        blade = moving_band(dsp.white(m, rng), lambda i, p=peak, s=shape: 1100 + (p - 1100) * s[i], 1.4)
        stroke = [b * s * s for b, s in zip(blade, shape)]
        dsp.mix_into(stroke, grains(seconds, 90, 1300, 4200, rng, lambda t: dsp.sin_turns(t / 2)), 0, 0.5)
        dsp.mix_into(stroke, grains(0.2, 30, 700, 2400, rng), int(seconds * 0.75 * SR), 0.35)
        dsp.mix_into(out, stroke, int((at + rng.uniform(-0.05, 0.05)) * SR), 0.5 * power, wrap=True)
    for at in (6.75, 7.2):
        dsp.mix_into(out, struck(0.2, 260, TIMBER[:6], 0.03, 0.0008, rng, 1, 0.05), int(at * SR), 0.28, wrap=True)
        dsp.mix_into(out, grains(0.16, 40, 800, 3200, rng), int(at * SR), 0.45, wrap=True)
    return out


def fire_alarm() -> list[float]:
    """A handbell rung hard and fast over the first crackle: fire."""
    rng = dsp.Rng(1901)
    out = dsp.silence(int(2.2 * SR))
    for k in range(8):
        dsp.mix_into(out, bell(SR, D5 * (1.0 if k % 2 else 1.012), 0.35, rng), int((k * 0.15 + rng.uniform(0, 0.012)) * SR), 0.8 if k % 2 else 1.0)
    dsp.mix_into(out, grains(1.8, 90, 900, 4000, rng, lambda t: 0.4 + 0.6 * t * (1 - t) * 4), int(0.2 * SR), 0.6)
    return yard(dsp.fade_edges(out, 0.0005, 0.4, SR), 0.14, 1903)


# MARK: Ships.

# A ship's bell is struck in a pair and left to ring. It sits well above the work
# bell (G5 to B5) and the fire handbell (D5), which is rung eight times.
# A thin little bell: the strike note leads, with little of a church bell's hum.
SHIP_BELL_PARTIALS = ((0.5, 0.12, 0.6), (1.0, 1.0, 0.8), (1.183, 0.35, 0.45), (1.506, 0.2, 0.35),
                      (2.0, 0.6, 0.4), (2.514, 0.25, 0.25), (3.011, 0.15, 0.18))
# pitch, seconds between the strokes, how long the hum rings
SHIP_BELLS = ((E5 * 2, 0.42, 0.75), (E5 * 2, 0.24, 0.9), (G4 * 4, 0.36, 0.65))


def ship_bell(take: int) -> list[float]:
    pitch, gap, ring = SHIP_BELLS[take]
    rng = dsp.Rng(2001 + take)
    out = dsp.silence(int((gap + ring * 1.6) * SR))
    for k in range(2):
        # The clapper's return damps the first stroke, so the pair doesn't blur.
        stroke = bell(SR, pitch, ring if k else ring * 0.45, rng, partials=SHIP_BELL_PARTIALS)
        dsp.mix_into(out, stroke, int(k * gap * SR), 1.0 if k else 0.85)
    return yard(dsp.fade_edges(out, 0.0005, 0.25, SR), 0.1, 2011 + take, 0.1)


def creak(seconds: float, start_hz: float, end_hz: float, rng: dsp.Rng) -> list[float]:
    """Rope or timber under strain: it sticks and slips, an uneven run of ticks
    that rings a wooden body."""
    n = int(seconds * SR)
    ticks = dsp.silence(n)
    t = 0.0
    while t < seconds:
        ticks[int(t * SR)] = rng.uniform(0.5, 1.0) * dsp.sin_turns(t / seconds / 2)
        t += rng.uniform(0.8, 1.2) / (start_hz + (end_hz - start_hz) * t / seconds)
    out = dsp.silence(n)
    for centre, q, gain in ((560, 9.0, 8.0), (980, 11.0, 6.0), (1750, 12.0, 3.0)):
        dsp.mix_into(out, dsp.bandpass(ticks, centre, q, SR), 0, gain)
    return out


def ship_cargo(take: int) -> list[float]:
    """A winch takes the weight, its pawl clicking over, and the load comes down
    in two thuds: crates, or barrels."""
    rng = dsp.Rng(2101 + take)
    out = dsp.silence(int(1.4 * SR))
    t, step = 0.0, (0.075, 0.1)[take]
    while t < 0.68:
        dsp.mix_into(out, struck(0.09, rng.uniform(850, 950), NAIL, 0.012, 0.0003, rng), int(t * SR), 0.3)
        dsp.mix_into(out, burst(0.02, 0.002, 1500, 5000, rng), int(t * SR), 0.3)
        t += step + 0.02 * t
    dsp.mix_into(out, creak(0.65, 60, 110, rng), 0, 0.25)
    body, base = ((TIMBER[:6], 520), ((1.0, 1.72, 2.4, 3.6, 4.8), 430))[take]
    for k, at in enumerate((0.8, 1.02)):
        dsp.mix_into(out, struck(0.25, base * (1 + 0.12 * k), body, 0.05, 0.0008, rng), int(at * SR), 0.9 - 0.3 * k)
        dsp.mix_into(out, burst(0.12, 0.022, 400, 2400, rng, 0.003), int(at * SR), 1.3 - 0.4 * k)
    return yard(out, 0.18, 2111 + take, 0.1)


def ship_sail(take: int) -> list[float]:
    """Leaving port: the canvas fills and cracks, and the ropes take up. The second
    take starts on the ropes."""
    rng = dsp.Rng(2201 + take)
    n = int(1.2 * SR)
    out = dsp.silence(n)
    start = (0.0, 0.3)[take]
    m = int(0.75 * SR)
    wind = moving_band(dsp.white(m, rng), lambda i: 500 + 1100 * dsp.sin_turns(i / m / 2), 0.8)
    wind = [x * dsp.sin_turns(i / m / 2) ** 2 for i, x in enumerate(wind)]
    dsp.mix_into(out, wind, int(start * SR), 0.5)
    for at, power in ((0.3, 1.0), (0.45, 0.7), (0.66, 0.4)):
        dsp.mix_into(out, burst(0.11, 0.018, 250, 2600, rng, 0.002), int((start + at) * SR), power)
    dsp.mix_into(out, creak(0.6, 45, 90, rng), int((0.55, 0.0)[take] * SR), 0.45)
    return yard(out, 0.14, 2211 + take, 0.1)


def ship_water() -> list[float]:
    """Eight seconds under way: the wash along the hull, waves slapping the planks
    and the rigging working."""
    rng = dsp.Rng(2301)
    n = int(8.0 * SR)
    total = n + SR
    wash = dsp.highpass(dsp.lowpass(dsp.lowpass(dsp.white(total, rng), 1100, SR), 1100, SR), 220, SR)
    wash = [x * (0.7 + 0.3 * dsp.sin_turns(3 * i / n)) for i, x in enumerate(wash)]
    out = dsp.loop_crossfade(wash, n)
    for at in (0.5, 1.7, 3.3, 4.2, 5.8, 7.3):
        m = int(rng.uniform(0.28, 0.45) * SR)
        slap = moving_band(dsp.white(m, rng), lambda i, m=m: 1500 - 1000 * i / m, 1.1)
        slap = [x * dsp.sin_turns(min(i / m * 4, 1) / 4) * (1 - i / m) ** 2 for i, x in enumerate(slap)]
        dsp.mix_into(out, slap, int(at * SR), rng.uniform(0.5, 0.9), wrap=True)
        for _ in range(3):
            drop = bubble(SR, rng.uniform(500, 1100), rng.uniform(0.03, 0.07))
            dsp.mix_into(out, drop, int((at + rng.uniform(0.08, 0.4)) * SR), rng.uniform(0.02, 0.06), wrap=True)
    for at in (2.5, 6.4):
        dsp.mix_into(out, creak(0.7, 30, 55, rng), int(at * SR), 0.12, wrap=True)
    return out


# MARK: Fire.


def flicker(n: int, rate: float, floor: float, rng: dsp.Rng) -> list[float]:
    """A level wandering between `floor` and 1, about `rate` times a second,
    that ends where it began."""
    steps = max(2, int(n / SR * rate))
    marks = [rng.uniform(floor, 1.0) for _ in range(steps)]
    out = []
    for i in range(n):
        at = i * steps / n
        k = int(at)
        out.append(marks[k] + (marks[(k + 1) % steps] - marks[k]) * (at - k))
    return out


# roar, crackles a second, pops in the loop
FIRE_TAKES = ((1.0, 14.0, 9), (0.45, 26.0, 5))


def house_fire(take: int) -> list[float]:
    """A building alight: a surging roar, a busy crackle and timber popping.
    Bigger and rougher than the oven's steady wood fire."""
    roar_level, crackles, pops = FIRE_TAKES[take]
    rng = dsp.Rng(3001 + take)
    n = int(8.0 * SR)
    total = n + SR
    surge = flicker(total, 5, 0.35, rng)
    low = dsp.lowpass(dsp.lowpass(dsp.white(total, rng), 750, SR), 750, SR)
    breath = moving_band(dsp.white(total, rng), lambda i: 550 + 900 * surge[i], 0.8)
    roar = [(a * 1.5 + b * 0.12) * g for a, b, g in zip(low, breath, surge)]
    out = dsp.scale(dsp.loop_crossfade(dsp.highpass(roar, 110, SR), n), roar_level)
    t = 0.0
    while t < 8.0:
        # Sparks come in little flurries, not at an even rate.
        for k in range(int(rng.uniform(1, 5))):
            crack = burst(rng.uniform(0.004, 0.014), rng.uniform(0.0006, 0.003), 900, rng.uniform(3000, 6500), rng, 0.0004)
            dsp.mix_into(out, crack, int((t + k * rng.uniform(0.008, 0.025)) * SR), rng.uniform(0.3, 1.5) * rng.uniform(0.3, 1.0), wrap=True)
        t += rng.uniform(0.2, 1.8) * 2.5 / crackles
    for k in range(pops):
        at = (k + rng.uniform(0.1, 0.9)) * 8.0 / pops
        pop = struck(0.16, rng.uniform(420, 900), TIMBER[:5], 0.018, 0.00025, rng, 1.0, 0.06)
        dsp.mix_into(pop, burst(0.03, 0.004, 700, 4000, rng), 0, 0.8)
        dsp.mix_into(out, pop, int(at * SR), rng.uniform(0.45, 0.85), wrap=True)
    dsp.mix_into(out, creak(0.8, 40, 22, rng), int(5.1 * SR), 0.18, wrap=True)
    # No spark may jump out of the fire: peaks stay within eight times its level.
    level = dsp.rms(out)
    return [dsp.soft_clip(x, 8 * level, 4 * level) for x in out]


# MARK: Animals and people. A voice is a buzzing source through the mouth's
# resonances (formants), which move as the mouth opens and closes.

Curve = Callable[[float], float]


def curve(points: tuple[tuple[float, float], ...]) -> Curve:
    """Straight lines through (position 0–1, value)."""

    def at(t: float) -> float:
        for (t0, v0), (t1, v1) in zip(points, points[1:]):
            if t <= t1:
                return v0 + (v1 - v0) * max(0.0, t - t0) / (t1 - t0)
        return points[-1][1]

    return at


def voice(seconds: float, pitch: Curve, formants: tuple[tuple[Curve, float, float], ...], level: Curve,
          rng: dsp.Rng, breath: float = 0.08, rough: float = 0.02) -> list[float]:
    """`formants` are (centre, q, gain); `rough` wavers the pitch from cycle to cycle."""
    n = int(seconds * SR)
    source = []
    phase, waver = 0.0, 1.0
    for i in range(n):
        phase += pitch(i / n) * waver / SR
        if phase >= 1:
            phase -= 1
            waver = 1 + rng.uniform(-rough, rough)
        source.append(1 - 2 * phase + breath * rng.noise())
    source = dsp.lowpass(source, 4500, SR)
    out = dsp.silence(n)
    for centre, q, gain in formants:
        dsp.mix_into(out, moving_band(source, lambda i, c=centre: c(i / n), q), 0, gain)
    shaped = [x * level(i / n) for i, x in enumerate(out)]
    return dsp.fade_edges(dsp.highpass(shaped, 90, SR), 0.004, 0.03, SR)


def hold(value: float) -> Curve:
    return lambda t: value


# seconds, pitch, tremors a second, the open mouth's two formants
SHEEP = ((0.85, 330.0, 8.0, 760.0, 1650.0), (0.55, 505.0, 10.0, 950.0, 2100.0))


def sheep(take: int) -> list[float]:
    """A bleat: a short closed "m", then "eh" shaking fast. The second take is a lamb."""
    seconds, pitch, tremor, f1, f2 = SHEEP[take]
    rng = dsp.Rng(3101 + take)
    swell = curve(((0, 0), (0.06, 0.45), (0.18, 1), (0.7, 0.8), (1, 0)))

    def shake(t: float) -> float:
        return dsp.sin_turns(t * seconds * tremor)

    out = voice(
        seconds,
        lambda t: pitch * (1.05 - 0.12 * t) * (1 + 0.035 * shake(t)),
        ((curve(((0, 330), (0.14, f1), (1, f1 * 0.85))), 6.0, 1.0),
         (curve(((0, 1100), (0.14, f2), (1, f2 * 0.9))), 9.0, 0.75),
         (hold(2700), 8.0, 0.3)),
        lambda t: swell(t) * (0.6 + 0.4 * shake(t)),
        rng, 0.16, 0.035,
    )
    return yard(out, 0.12, 3111 + take, 0.12)


def cow(take: int) -> list[float]:
    """A low: lips closed, opening to "oo" and "oh", closing again. The second
    take is shorter and lower."""
    seconds, pitch = ((1.6, 140.0), (1.15, 112.0))[take]
    rng = dsp.Rng(3201 + take)
    bend = curve(((0, 0.9), (0.3, 1.12), (0.7, 1.08), (1, 0.82)))
    out = voice(
        seconds,
        lambda t: pitch * bend(t),
        ((curve(((0, 280), (0.3, 430), (0.55, 650), (1, 330))), 5.0, 0.7),
         (curve(((0, 850), (0.3, 880), (0.55, 1150), (1, 800))), 7.0, 1.0),
         (hold(2350), 6.0, 0.35)),
        curve(((0, 0), (0.08, 0.35), (0.35, 0.85), (0.6, 1), (0.85, 0.6), (1, 0))),
        rng, 0.1, 0.015,
    )
    return yard(out, 0.16, 3211 + take, 0.15)


def cluck(length: float, start_hz: float, end_hz: float, rng: dsp.Rng) -> list[float]:
    return voice(
        length, curve(((0, start_hz), (1, end_hz))),
        ((hold(1150), 4.0, 1.0), (hold(2300), 6.0, 0.7), (hold(3200), 6.0, 0.25)),
        curve(((0, 0), (0.08, 1), (0.45, 0.6), (1, 0))),
        rng, 0.25, 0.06,
    )


def hen(take: int) -> list[float]:
    """Hens talking: a few short "bok"s. The second take ends on a rising "gawk"."""
    rng = dsp.Rng(3301 + take)
    out = dsp.silence(int(1.0 * SR))
    t = 0.02
    for k in range((4, 3)[take]):
        dsp.mix_into(out, cluck(rng.uniform(0.055, 0.085), rng.uniform(560, 680), 430, rng), int(t * SR), rng.uniform(0.55, 1.0))
        t += rng.uniform(0.13, 0.2)
    if take == 1:
        gawk = voice(
            0.34, curve(((0, 520), (0.35, 900), (1, 620))),
            ((curve(((0, 900), (0.35, 1400), (1, 1100))), 4.0, 1.0), (hold(2600), 6.0, 0.7)),
            curve(((0, 0), (0.12, 1), (0.7, 0.8), (1, 0))),
            rng, 0.25, 0.05,
        )
        dsp.mix_into(out, gawk, int(t * SR), 1.1)
    return yard(out, 0.12, 3311 + take, 0.1)


# Vowels as two formants: a, e, i, o, u.
VOWELS = ((730.0, 1090.0), (530.0, 1840.0), (340.0, 2250.0), (570.0, 840.0), (360.0, 870.0))


def syllable(pitch: float, rng: dsp.Rng) -> list[float]:
    """One syllable of talk that says nothing."""
    f1, f2 = VOWELS[rng.next_u64() % len(VOWELS)]
    g1, g2 = VOWELS[rng.next_u64() % len(VOWELS)]
    return voice(
        rng.uniform(0.09, 0.23),
        curve(((0, pitch * rng.uniform(0.92, 1.15)), (1, pitch * rng.uniform(0.85, 1.08)))),
        ((curve(((0, f1), (1, g1))), 5.0, 1.0), (curve(((0, f2), (1, g2))), 7.0, 0.6)),
        curve(((0, 0), (0.25, 1), (0.7, 0.7), (1, 0))),
        rng, 0.2,
    )


def talk(out: list[float], seconds: float, speakers: int, pause: float, rng: dsp.Rng) -> None:
    """`speakers` voices each saying phrase after phrase around the loop."""
    for _ in range(speakers):
        pitch, nearness = rng.uniform(105, 250), rng.uniform(0.3, 1.0)
        t = rng.uniform(0, 1.0)
        end = t + seconds
        while t < end - 0.3:
            for _ in range(int(rng.uniform(2, 8))):
                said = syllable(pitch, rng)
                if t + len(said) / SR >= end:
                    break
                dsp.mix_into(out, said, int(t * SR), nearness * rng.uniform(0.6, 1.0), wrap=True)
                t += len(said) / SR * rng.uniform(0.75, 1.1)
            t += rng.uniform(0.4, 1.6) * pause


# speakers, seconds between a voice's phrases
CROWD_TAKES = ((16, 1.0), (7, 1.4))


def crowd(take: int) -> list[float]:
    """The plaza by day: many voices talking at once, no word to be made out.
    The second take has fewer people, standing closer."""
    speakers, pause = CROWD_TAKES[take]
    rng = dsp.Rng(3401 + take)
    n = int(10.0 * SR)
    out = dsp.silence(n)
    talk(out, 10.0, speakers, pause, rng)
    for at in (1.3, 4.6, 7.9):  # a cup or a tool set down on a stall
        dsp.mix_into(out, struck(0.12, rng.uniform(900, 1500), TIMBER[:4], 0.015, 0.0004, rng), int(at * SR), 0.12, wrap=True)
    return room(out, SR, wrap=True, wet=0.55 - 0.25 * take)


def clap(rng: dsp.Rng) -> list[float]:
    out = dsp.silence(int(0.09 * SR))
    for k in range(3):  # fingers meet a hair before the palms
        dsp.mix_into(out, burst(0.05, 0.005, 800, 3800, rng, 0.0002), int(k * rng.uniform(0.002, 0.006) * SR), 0.5 + 0.25 * k)
    return out


def laugh(pitch: float, rng: dsp.Rng) -> list[float]:
    out = dsp.silence(int(0.9 * SR))
    for k in range(int(rng.uniform(3, 6))):
        hz = pitch * (1.25 - 0.08 * k)
        ha = voice(0.11, curve(((0, hz), (1, hz * 0.85))), ((hold(760), 5.0, 1.0), (hold(1250), 7.0, 0.6)),
                   curve(((0, 0), (0.3, 1), (1, 0))), rng, 0.5)
        dsp.mix_into(out, ha, int(k * 0.15 * SR), 1 - 0.12 * k)
    return out


def festival(take: int) -> list[float]:
    """A festival on the plaza: a livelier crowd, laughing and clapping. The
    second take adds a hand drum and jingles."""
    rng = dsp.Rng(3501 + take)
    n = int(10.0 * SR)
    out = dsp.silence(n)
    talk(out, 10.0, 16, 0.7, rng)
    for at in (1.1, 3.9, 6.2, 8.7):
        dsp.mix_into(out, laugh(rng.uniform(190, 330), rng), int(at * SR), rng.uniform(0.7, 1.0), wrap=True)
    # Clapping: in time among a few, ragged among the rest.
    for beat in range(16):
        for _ in range(4):
            dsp.mix_into(out, clap(rng), int((beat * 0.625 + rng.uniform(-0.03, 0.03)) * SR), rng.uniform(0.08, 0.35), wrap=True)
    if take == 1:
        for beat in range(16):
            drum = struck(0.3, 170 if beat % 4 == 0 else 240, (1.0, 1.59, 2.14, 2.65), 0.07, 0.0012, rng)
            dsp.mix_into(drum, burst(0.04, 0.006, 400, 2500, rng), 0, 0.4)
            dsp.mix_into(out, drum, int(beat * 0.625 * SR), 1.1 if beat % 4 == 0 else 0.6, wrap=True)
            jingle = burst(0.12, 0.03, 5000, 9000, rng)
            dsp.mix_into(out, jingle, int((beat + 0.5) * 0.625 * SR), 0.3, wrap=True)
    return room(out, SR, wrap=True, wet=0.45)


def cheer(take: int) -> list[float]:
    """The festival is on: a crowd's "hey" swelling and dying into applause.
    The second take cheers twice."""
    rng = dsp.Rng(3601 + take)
    n = int(2.4 * SR)
    out = dsp.silence(n)
    shouts = ((0.0, 1.5),) if take == 0 else ((0.0, 0.5), (0.65, 1.2))
    for start, length in shouts:
        for _ in range(18):
            pitch = rng.uniform(170, 390)
            shout = voice(
                length * rng.uniform(0.75, 1.0),
                curve(((0, pitch * 0.8), (0.2, pitch * 1.15), (1, pitch * 0.95))),
                ((curve(((0, 530), (0.3, 750), (1, 600))), 5.0, 1.0), (curve(((0, 1800), (0.3, 1250), (1, 1100))), 7.0, 0.6),
                 (hold(2700), 8.0, 0.2)),
                curve(((0, 0), (0.12, 1), (0.6, 0.75), (1, 0))),
                rng, 0.3, 0.04,
            )
            dsp.mix_into(out, shout, int((start + rng.uniform(0, 0.14)) * SR), rng.uniform(0.3, 1.0))
    for _ in range(90):
        at = rng.uniform(0.5, 2.2)
        dsp.mix_into(out, clap(rng), int(at * SR), rng.uniform(0.2, 0.8) * (2.3 - at))
    return yard(dsp.fade_edges(out, 0.005, 0.4, SR), 0.2, 3611 + take, 0.2)


SOUNDS = [
    Sound("loop/sawmill.caf", "Sawmill: frame saw", "loop", sawmill),
    Sound("loop/lumberjack.caf", "Lumberjack: axe on timber", "loop", lumberjack),
    Sound("sfx/carrier-clink.caf", "A crate set down", "sfx", lambda: goods_down(0)),
    Sound("sfx/goods-sack.caf", "A sack set down", "sfx", lambda: goods_down(1)),
    Sound("sfx/goods-basket.caf", "A basket set down", "sfx", lambda: goods_down(2)),
    Sound("sfx/goods-barrel.caf", "A small barrel set down", "sfx", lambda: goods_down(3)),
    Sound("ambient/forest-birds.caf", "Spring wood with birdsong", "ambient", forest_birds),
    Sound("loop/fields.caf", "Fields: gusts, a scythe and a hoe", "loop", fields),
    Sound("loop/mill.caf", "Mill: millstones and a creaking shaft", "loop", mill),
    Sound("loop/oven.caf", "Oven: a crackling wood fire", "loop", oven),
    Sound("loop/forge.caf", "Forge: anvil and bellows", "loop", forge),
    Sound("loop/mine.caf", "Mine: a pick on rock", "loop", mine),
    Sound("loop/brewing.caf", "Brewing: a bubbling vat", "loop", brewing),
    Sound("loop/shipwright.caf", "Shipwright: caulking mallet", "loop", shipwright),
    Sound("sfx/demolish.caf", "Timber collapsing", "sfx", demolish),
    Sound("sfx/rejected.caf", "Two dull knocks", "sfx", rejected),
    Sound("sfx/warning-bell.caf", "A low warning bell", "sfx", lambda: peal([D4 / 2], 0.0, 2.2, 109)),
    Sound("sfx/relief.caf", "Two rising chimes", "sfx", lambda: chimes([A4 * 2, D5 * 2], 0.18, 113)),
    Sound("sfx/season.caf", "A wind chime stirs", "sfx", lambda: chimes([D5 * 2, A4 * 2, E5 * 2, C5 * 2, A5 * 2], 0.14, 127, 1.0)),
    Sound("sfx/handbell.caf", "A handbell rung three times", "sfx", lambda: chimes([A5, A5, A5], 0.32, 131, 0.8)),
    Sound("sfx/age-peal.caf", "A peal of four bells", "sfx", lambda: peal([D5, C5, A4, G4], 0.42, 2.0, 137)),
    Sound("sfx/victory-peal.caf", "A rising peal", "sfx", lambda: peal([D4, F4, A4, D5, F4 * 2, A5], 0.3, 1.8, 139)),
    Sound("sfx/great-bell.caf", "A deep great bell", "sfx", lambda: peal([D4 / 2], 0.0, 3.0, 149)),
    Sound("sfx/embers.caf", "Embers hissing out", "sfx", embers),
    Sound("sfx/commission.caf", "A soft two-note chime", "sfx", lambda: chimes([G4 * 2, D5 * 2], 0.22, 151)),
    Sound("sfx/coins-1.caf", "A few coins", "sfx", lambda: coins(157, 4)),
    Sound("sfx/coins-2.caf", "A handful of coins", "sfx", lambda: coins(163, 7)),
    Sound("sfx/coins-3.caf", "A purse emptied", "sfx", lambda: coins(167, 11)),
    Sound("ambient/summer-meadow.caf", "Summer: crickets, cicadas and a lazy breeze", "ambient", summer_meadow),
    Sound("ambient/autumn-wind.caf", "Autumn: gusts through dry leaves, a distant crow", "ambient", autumn_wind),
    Sound("ambient/winter-wind.caf", "Winter: a cold wind whistling", "ambient", winter_wind),
    Sound("ambient/coast.caf", "Coast: waves on a beach and gulls", "ambient", coast),
    Sound("ui/tap.caf", "A light wooden tick", "sfx", lambda: tick(1000, 239)),
    Sound("ui/select.caf", "Two quick bright ticks", "sfx", ui_select),
    Sound("ui/toggle.caf", "A latch clicking over", "sfx", ui_toggle),
    Sound("ui/open.caf", "Parchment unfurling", "sfx", ui_open),
    Sound("ui/close.caf", "Parchment rolled up", "sfx", ui_close),
    Sound("ui/click.caf", "A soft wooden click", "sfx", ui_click),
    Sound("ui/place-thunk.caf", "A beam dropped into its footing", "sfx", lambda: place_thunk(0)),
    Sound("ui/place-thunk-2.caf", "A beam dropped into its footing", "sfx", lambda: place_thunk(1)),
    Sound("ui/place-thunk-3.caf", "A beam dropped into its footing", "sfx", lambda: place_thunk(2)),
    Sound("construction/chime.caf", "Two hammer taps and a small bell", "sfx", lambda: work_finished(0)),
    Sound("construction/chime-2.caf", "Two hammer taps and a small bell", "sfx", lambda: work_finished(1)),
    Sound("construction/chime-3.caf", "Two hammer taps and a small bell", "sfx", lambda: work_finished(2)),
    Sound("economy/coin.caf", "Coins into a purse", "sfx", lambda: purse(0)),
    Sound("economy/coin-2.caf", "Coins into a purse", "sfx", lambda: purse(1)),
    Sound("economy/coin-3.caf", "Coins into a purse", "sfx", lambda: purse(2)),
    Sound("economy/game-over.caf", "Two bells tolling down", "sfx", game_over),
    Sound("sfx/fire-alarm.caf", "A handbell rung for a fire", "sfx", fire_alarm),
    Sound("sfx/ship-bell.caf", "A ship's bell, two strokes", "sfx", lambda: ship_bell(0)),
    Sound("sfx/ship-bell-2.caf", "A ship's bell, two quick strokes", "sfx", lambda: ship_bell(1)),
    Sound("sfx/ship-bell-3.caf", "A small ship's bell, two strokes", "sfx", lambda: ship_bell(2)),
    Sound("sfx/ship-cargo.caf", "A winch and crates set down", "sfx", lambda: ship_cargo(0)),
    Sound("sfx/ship-cargo-2.caf", "A winch and barrels set down", "sfx", lambda: ship_cargo(1)),
    Sound("sfx/ship-sail.caf", "A sail filling, then ropes", "sfx", lambda: ship_sail(0)),
    Sound("sfx/ship-sail-2.caf", "Ropes, then a sail filling", "sfx", lambda: ship_sail(1)),
    Sound("ambient/ship-water.caf", "Water along a hull and working rigging", "ambient", ship_water),
    Sound("ambient/fire.caf", "A building on fire: roar and popping timber", "ambient", lambda: house_fire(0)),
    Sound("ambient/fire-2.caf", "A building on fire: a sharp crackle", "ambient", lambda: house_fire(1)),
    Sound("sfx/sheep.caf", "A sheep bleating", "sfx", lambda: sheep(0)),
    Sound("sfx/sheep-2.caf", "A lamb bleating", "sfx", lambda: sheep(1)),
    Sound("sfx/cow.caf", "A cow lowing", "sfx", lambda: cow(0)),
    Sound("sfx/cow-2.caf", "A cow lowing briefly", "sfx", lambda: cow(1)),
    Sound("sfx/hen.caf", "Hens clucking", "sfx", lambda: hen(0)),
    Sound("sfx/hen-2.caf", "A hen clucking and squawking", "sfx", lambda: hen(1)),
    Sound("ambient/crowd.caf", "A crowd murmuring on a square", "ambient", lambda: crowd(0)),
    Sound("ambient/crowd-2.caf", "A few people talking on a square", "ambient", lambda: crowd(1)),
    Sound("ambient/festival.caf", "A festival crowd, laughing and clapping", "ambient", lambda: festival(0)),
    Sound("ambient/festival-2.caf", "A festival crowd with a hand drum", "ambient", lambda: festival(1)),
    Sound("sfx/cheer.caf", "A crowd cheering", "sfx", lambda: cheer(0)),
    Sound("sfx/cheer-2.caf", "A crowd cheering twice", "sfx", lambda: cheer(1)),
]

# How loud the game is to play each of these, set for the listening page; the
# playback change copies them into bindings.json.
PROPOSED_VOLUMES = {
    "ambient/fire.caf": 1.0, "ambient/fire-2.caf": 1.0,
    "ambient/crowd.caf": 0.85, "ambient/crowd-2.caf": 0.85,
    "ambient/festival.caf": 0.9, "ambient/festival-2.caf": 0.9,
    "sfx/sheep.caf": 0.3, "sfx/sheep-2.caf": 0.3,
    "sfx/cow.caf": 0.3, "sfx/cow-2.caf": 0.3,
    "sfx/hen.caf": 0.25, "sfx/hen-2.caf": 0.25,
    "sfx/cheer.caf": 0.5, "sfx/cheer-2.caf": 0.5,
}


def render(sound: Sound) -> list[float]:
    signal = sound.render()
    if sound.bus == "sfx":
        measured = dsp.loudest_window_rms(signal, SR // 20)
    else:
        measured = dsp.rms(signal)
    return dsp.normalise(signal, LEVELS[sound.bus], measured)
