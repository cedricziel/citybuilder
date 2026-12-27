"""The rich stereo sounds: the portable maths matches numpy's, and the committed
files are stereo, seamless where they loop, and at their bus's level."""

from __future__ import annotations

import math
import struct

import pytest

from audio import caf, generate, sounds
from tests.test_audio_generator import decode_ima4

np = pytest.importorskip("numpy")

from audio import exact  # noqa: E402

# path: (seconds, level as linear RMS over both channels)
LOOPS = {"loop/forge.caf": (24.0, 0.10), "ambient/coast.caf": (36.0, None), "ambient/harbour.caf": (36.0, None),
         "ambient/town-murmur.caf": (40.0, 0.06)}
PLACED = ["ui/place-thunk.caf", "ui/place-thunk-2.caf", "ui/place-thunk-3.caf"]


def load_stereo(path: str) -> tuple[list[list[float]], int]:
    data = (generate.AUDIO_DIR / path).read_bytes()
    pos, rate, channels, frames, payload = 8, 0, 0, 0, b""
    while pos < len(data):
        kind, size = data[pos : pos + 4], struct.unpack(">q", data[pos + 4 : pos + 12])[0]
        body = data[pos + 12 : pos + 12 + size]
        if kind == b"desc":
            rate, channels = int(struct.unpack(">d", body[:8])[0]), struct.unpack(">I", body[24:28])[0]
        elif kind == b"pakt":
            frames = struct.unpack(">q", body[8:16])[0]
        elif kind == b"data":
            payload = body[4:]
        pos += 12 + size
    packet = caf.BYTES_PER_PACKET
    sides = []
    for side in range(channels):
        own = b"".join(payload[i : i + packet] for i in range(side * packet, len(payload), channels * packet))
        sides.append([s / 32768 for s in decode_ima4(own, frames)])
    return sides, rate


def test_fft_matches_numpy():
    rng = np.random.default_rng(1)
    for n in (8, 90, 128, 1155, 2 * 3 * 1031):  # radix 4, mixed radices, a large prime
        x = rng.standard_normal(n)
        re, im = exact.rfft(x)
        want = np.fft.rfft(x)
        assert np.abs(re + 1j * im - want).max() < 1e-9 * n, n
        assert np.abs(exact.irfft(re, im, n) - x).max() < 1e-12, n


def test_irfft_reads_the_spectrum_as_numpy_does():
    spectrum = np.fft.rfft(np.random.default_rng(2).standard_normal(64)) * 1j
    for n in (63, 64, 100):
        assert np.abs(exact.irfft(spectrum.real, spectrum.imag, n) - np.fft.irfft(spectrum, n)).max() < 1e-12


def test_elementary_functions_match_numpy():
    x = np.linspace(-40, 40, 20001)
    positive = np.linspace(1e-6, 40, 20001)
    assert np.abs(exact.sin(x) - np.sin(x)).max() < 1e-13
    assert np.abs(exact.cos(x) - np.cos(x)).max() < 1e-13
    assert np.abs(exact.exp(x) / np.exp(x) - 1).max() < 1e-13
    assert np.abs(exact.log(positive) - np.log(positive)).max() < 1e-13
    assert np.abs(exact.power(positive, 2.2) / positive**2.2 - 1).max() < 1e-12
    assert np.abs(exact.tanh(x) - np.tanh(x)).max() < 1e-13
    assert exact.power(np.array([0.0]), 1.4)[0] == 0


def test_stereo_caf_interleaves_a_packet_per_channel():
    left, right = [0.5] * 128, [-0.5] * 128
    data = caf.write_caf_stereo(left, right, 48000)
    rate, fmt, _, bpp, fpp, channels, _ = struct.unpack(">dIIIIII", data[20:52])
    assert (rate, fmt.to_bytes(4, "big"), bpp, fpp, channels) == (48000.0, b"ima4", 68, 64, 2)
    payload = data[-4 * caf.BYTES_PER_PACKET :]
    assert payload[0:34] + payload[68:102] == caf.encode_ima4(caf.to_pcm16(left))
    assert payload[34:68] + payload[102:136] == caf.encode_ima4(caf.to_pcm16(right))


def rms(x: list[float]) -> float:
    return math.sqrt(sum(v * v for v in x) / len(x))


@pytest.mark.parametrize("path", LOOPS)
def test_rich_loop_is_stereo_seamless_and_at_its_bus_level(path):
    seconds, level = LOOPS[path]
    (left, right), rate = load_stereo(path)
    assert rate == 48000 and len(left) == len(right) == int(seconds * rate)
    assert left != right
    if level:
        assert abs(20 * math.log10(rms(left + right) / level)) < 0.5
    for side in (left, right):
        assert max(abs(v) for v in side) <= 0.96
        # The wrap is no bigger a step than the loop takes anyway.
        steps = sorted(abs(b - a) for a, b in zip(side, side[1:]))
        assert abs(side[0] - side[-1]) <= steps[int(len(steps) * 0.999)]


# Every stereo sound but the one-shots, whose pegs and boards land where they land.
BEDS = [sound.path for sound in sounds.SOUNDS if sound.stereo and not sound.path.startswith("ui/")]
# The smithy's anvil stands a little to the right; the approved sound stays as it is.
TILT = {"loop/forge.caf": 1.0}


@pytest.mark.scenario("No stereo bed leans to one side")
@pytest.mark.parametrize("path", BEDS)
def test_no_stereo_bed_leans_to_one_side(path):
    """Over the whole loop the ears are within 0.5 dB: a building in the middle of the screen sounds there."""
    (left, right), _ = load_stereo(path)
    assert abs(20 * math.log10(rms(right) / rms(left))) <= TILT.get(path, 0.5)


def test_shore_and_harbour_add_up_to_the_approved_level():
    shore, _ = load_stereo("ambient/coast.caf")
    quay, _ = load_stereo("ambient/harbour.caf")
    together = [a + b for one, other in zip(shore, quay) for a, b in zip(one, other)]
    assert abs(20 * math.log10(rms(together) / 0.06)) < 0.5


def tone(x: list[float], hertz: float, rate: int) -> float:
    """The strength of `hertz` in `x` (Goertzel)."""
    coeff = 2 * math.cos(2 * math.pi * hertz / rate)
    one = two = 0.0
    for v in x:
        one, two = v + coeff * one - two, one
    return math.sqrt(max(one * one + two * two - coeff * one * two, 0.0)) / len(x)


@pytest.mark.scenario("The shore bed holds nothing of the quay")
def test_the_ship_bell_is_only_in_the_harbour_bed():
    # The bell is struck at 14.3 s and 14.75 s, with a partial at 987 Hz.
    (quay, _), rate = load_stereo("ambient/harbour.caf")
    (shore, _), _ = load_stereo("ambient/coast.caf")
    struck = slice(int(14.3 * rate), int(15.8 * rate))
    assert tone(quay[struck], 987, rate) > 8 * tone(shore[struck], 987, rate)


@pytest.mark.scenario("The town's murmur is steady and has no beat")
def test_the_murmur_is_steady_and_has_no_beat():
    (left, right), rate = load_stereo("ambient/town-murmur.caf")
    step = rate // 20
    loud = [rms(left[i : i + step] + right[i : i + step]) for i in range(0, len(left) - step + 1, step)]
    average = sum(loud) / len(loud)
    # Never a swell or a gap, unlike any workshop's loop.
    assert max(loud) < 1.6 * average and min(loud) > average / 2
    # Its loudness stops resembling itself within 1.5 s, and no pace brings it back.
    apart = [v - average for v in loud]
    power = sum(v * v for v in apart)
    likeness = [sum(a * b for a, b in zip(apart, apart[k:] + apart[:k])) / power for k in range(121)]
    first = next(k for k, v in enumerate(likeness) if v < 0.25)
    assert first <= 30 and max(likeness[first:]) < 0.35


@pytest.mark.parametrize("path", PLACED)
def test_placed_sound_is_stereo_and_ends_on_silence(path):
    (left, right), rate = load_stereo(path)
    assert rate == 48000 and len(left) == int(1.9 * rate) and left != right
    for side in (left, right):
        assert max(abs(v) for v in side) <= 0.96
        assert abs(side[0]) < 0.02
        assert max(abs(v) for v in side[-rate // 1000 :]) < 0.01
