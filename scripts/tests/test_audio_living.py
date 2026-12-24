"""The fire, animal and crowd sounds: right length, level and edges, heard on a
phone speaker, and quiet enough to sit under the music."""

from __future__ import annotations

import math

import pytest

from audio import dsp, sounds
from tests.test_audio_originals import MUSIC, db, load, loudest_rms
from tests.test_audio_ships import phone

# path: (min seconds, max seconds)
ONE_SHOTS = {
    "sfx/sheep.caf": (0.5, 1.3),
    "sfx/sheep-2.caf": (0.4, 1.3),
    "sfx/cow.caf": (1.0, 2.2),
    "sfx/cow-2.caf": (0.8, 2.2),
    "sfx/hen.caf": (0.5, 1.6),
    "sfx/hen-2.caf": (0.5, 1.6),
    "sfx/cheer.caf": (1.8, 3.2),
    "sfx/cheer-2.caf": (1.8, 3.2),
}
FIRES = ["ambient/fire.caf", "ambient/fire-2.caf"]
CROWDS = ["ambient/crowd.caf", "ambient/crowd-2.caf"]
FESTIVALS = ["ambient/festival.caf", "ambient/festival-2.caf"]
BEDS = FIRES + CROWDS + FESTIVALS


def game_level(path: str) -> list[float]:
    """The sound as loud as the game would play it."""
    signal, _ = load(path)
    return [x * sounds.PROPOSED_VOLUMES[path] for x in signal]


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


@pytest.mark.parametrize("path", BEDS)
def test_bed_has_the_right_length_and_level(path):
    signal, rate = load(path)
    assert 6 <= len(signal) / rate <= 12
    assert max(abs(x) for x in signal) <= 0.96
    assert abs(sum(signal) / len(signal)) < 0.01
    assert abs(db(dsp.rms(signal)) - db(sounds.LEVELS["ambient"])) < 1.0


@pytest.mark.parametrize("path", BEDS)
def test_bed_is_heard_on_a_phone(path):
    signal, rate = load(path)
    assert db(dsp.rms(signal)) - db(dsp.rms(phone(signal, rate))) < 8.0


@pytest.mark.parametrize("path", BEDS)
def test_bed_sits_under_the_music(path):
    music, _ = load(MUSIC)
    assert db(dsp.rms(game_level(path))) <= db(dsp.rms(music)) - 5.0


@pytest.mark.parametrize("path", ONE_SHOTS)
def test_call_sits_under_the_music(path):
    music, rate = load(MUSIC)
    under = 8.0 if path.startswith("sfx/cheer") else 13.0
    assert db(loudest_rms(game_level(path), rate // 20)) <= db(loudest_rms(music, rate // 20)) - under


def test_the_loudest_moment_of_the_new_sounds_stays_under_the_music():
    # Each sound has one voice however many buildings, so the worst case is one
    # of each at once: a fire during a festival.
    music, _ = load(MUSIC)
    together = sum(max(dsp.rms(game_level(path)) ** 2 for path in paths) for paths in (FIRES, FESTIVALS))
    assert db(math.sqrt(together)) <= db(dsp.rms(music)) - 3.0
