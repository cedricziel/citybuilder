"""The maths behind the rich stereo sounds: portable, and matching numpy's."""

from __future__ import annotations

import struct

import pytest

from audio import caf

np = pytest.importorskip("numpy")

from audio import exact  # noqa: E402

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
