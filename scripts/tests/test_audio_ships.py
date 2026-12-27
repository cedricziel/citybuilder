"""The ship sounds: right length, level and edges, loops without a seam, and a
bell that can't be taken for the fire alarm or a finished building, also on a
phone speaker."""

from __future__ import annotations

import math

import pytest

from audio import dsp, sounds
from tests.test_audio_originals import db, load, loudest_rms

BELLS = ["sfx/ship-bell.caf", "sfx/ship-bell-2.caf", "sfx/ship-bell-3.caf"]
# path: (min seconds, max seconds)
ONE_SHOTS = {
    **{path: (1.0, 2.4) for path in BELLS},
    "sfx/ship-cargo.caf": (1.0, 2.0),
    "sfx/ship-cargo-2.caf": (1.0, 2.0),
    "sfx/ship-sail.caf": (0.9, 1.8),
    "sfx/ship-sail-2.caf": (0.9, 1.8),
}
WATER = "ambient/ship-water.caf"
# The sounds a bell must not be mistaken for, and where each one's pitch is
# heard: the work-finished bell follows its two hammer taps.
NOT_A_SHIP = {
    "sfx/fire-alarm.caf": 0.0,
    "construction/chime.caf": 0.3,
    "construction/chime-2.caf": 0.3,
    "construction/chime-3.caf": 0.3,
}
PHONE_CUT = 500  # a phone speaker plays little below this


def phone(signal: list[float], rate: int) -> list[float]:
    return dsp.highpass(dsp.highpass(signal, PHONE_CUT, rate), PHONE_CUT, rate)


def strongest_pitch(signal: list[float], rate: int) -> float:
    """The strongest quarter tone a phone plays, by the Goertzel algorithm."""
    best, found = 0.0, 0.0
    for step in range(0, 73):
        freq = PHONE_CUT * 2 ** (step / 24)
        coeff = 2 * math.cos(2 * math.pi * freq / rate)
        s1 = s2 = 0.0
        for x in signal:
            s1, s2 = x + coeff * s1 - s2, s1
        power = s1 * s1 + s2 * s2 - coeff * s1 * s2
        if power > best:
            best, found = power, freq
    return found


def strikes(signal: list[float], rate: int) -> list[float]:
    """When the sound is struck: each sharp rise in level, in seconds."""
    window = rate // 100
    levels = [dsp.rms(signal[i : i + window]) for i in range(0, len(signal) - window, window)]
    loud = 0.3 * max(levels)
    found: list[float] = []
    previous = 0.0
    for k, level in enumerate(levels):
        at = k * window / rate
        if level > loud and level > 1.4 * previous and (not found or at - found[-1] > 0.1):
            found.append(at)
        previous = level
    return found


@pytest.mark.parametrize("path", ONE_SHOTS)
def test_one_shot_has_the_right_length_level_and_edges(path):
    signal, rate = load(path)
    low, high = ONE_SHOTS[path]
    assert low <= len(signal) / rate <= high
    assert max(abs(x) for x in signal) <= 0.96  # never clips
    assert abs(sum(signal) / len(signal)) < 0.01  # no DC offset
    assert -15.0 <= db(loudest_rms(signal, rate // 20)) <= -11.5
    assert max(abs(x) for x in signal[-rate // 1000 :]) < 0.01  # ends on silence, not a cut
    assert abs(signal[0]) < 0.02  # no click on the first sample


@pytest.mark.parametrize("path", ONE_SHOTS)
def test_one_shot_keeps_its_body_on_a_phone(path):
    signal, rate = load(path)
    lost = db(loudest_rms(signal, rate // 20)) - db(loudest_rms(phone(signal, rate), rate // 20))
    assert lost < 6.0


def test_water_loop_has_the_right_length_and_level():
    signal, rate = load(WATER)
    assert 6 <= len(signal) / rate <= 12
    assert max(abs(x) for x in signal) <= 0.96
    assert abs(sum(signal) / len(signal)) < 0.01
    assert abs(db(dsp.rms(signal)) - db(sounds.LEVELS["ambient"])) < 1.0


@pytest.mark.parametrize("path", [s.path for s in sounds.SOUNDS if s.bus in ("loop", "ambient")])
def test_loop_has_no_seam(path):
    signal, _ = load(path)
    steps = sorted(abs(b - a) for a, b in zip(signal, signal[1:]))
    # The jump from the last sample back to the first is one the loop makes anyway.
    assert abs(signal[0] - signal[-1]) <= steps[len(steps) * 999 // 1000]


@pytest.mark.parametrize("bell", BELLS)
def test_bell_strikes_twice(bell):
    signal, rate = load(bell)
    assert len(strikes(signal, rate)) == 2


@pytest.mark.parametrize("bell", BELLS)
@pytest.mark.parametrize("other", NOT_A_SHIP)
def test_bell_is_pitched_apart(bell, other):
    ship, rate = load(bell)
    signal, other_rate = load(other)
    pitch = strongest_pitch(ship, rate)
    heard = strongest_pitch(signal[int(NOT_A_SHIP[other] * other_rate) :], other_rate)
    assert abs(12 * math.log2(pitch / heard)) >= 3, (pitch, heard)
