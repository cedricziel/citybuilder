"""numpy maths that gives the same bytes on every machine.

numpy's sin, exp, powers, FFT and reductions use whatever SIMD or libm the
machine has, and may differ in the last bit. Everything here uses only
elementwise +, -, *, /, sqrt and exact operations (floor, ldexp, frexp), in a
fixed order. Complex numbers are pairs of real arrays, since numpy's complex
product may fuse its multiply-add.
"""

from __future__ import annotations

import math
from functools import lru_cache

import numpy as np

from audio import dsp

TAU = dsp.TAU
LN2 = dsp.LN2
# The largest factor the FFT combines directly; a larger prime goes through Bluestein.
_LARGEST_RADIX = 31


def sin_turns(turns):
    """sin(2π · turns), to double precision."""
    x = turns - np.floor(turns + 0.5)
    x = np.where(x > 0.25, 0.5 - x, np.where(x < -0.25, -0.5 - x, x))
    y = TAU * x
    y2 = y * y
    term = 1.0
    for k in (19, 17, 15, 13, 11, 9, 7, 5, 3):
        term = 1 - y2 / (k * (k - 1)) * term
    return y * term


def sin(x):
    return sin_turns(x / TAU)


def cos(x):
    return sin_turns(x / TAU + 0.25)


def exp(x):
    x = np.maximum(x, -700.0)
    k = np.floor(x / LN2)
    f = x - k * LN2
    term = np.ones_like(f)
    total_ = np.ones_like(f)
    for n in range(1, 18):
        term = term * f / n
        total_ = total_ + term
    return np.ldexp(total_, k.astype(np.int64))


def log(x):
    mantissa, exponent = np.frexp(x)
    z = (mantissa - 1) / (mantissa + 1)
    z2 = z * z
    series = 0.0
    for k in range(37, 0, -2):  # |z| <= 1/3
        series = series * z2 + 1 / k
    return 2 * z * series + exponent * LN2


def power(x, p):
    """x ** p for x >= 0 and p > 0."""
    return np.where(x > 0, exp(p * log(np.where(x > 0, x, 1.0))), 0.0)


def tanh(x):
    e = exp(2 * np.minimum(x, 350.0))
    return (e - 1) / (e + 1)


def total(x) -> float:
    """The exactly rounded sum: numpy's own depends on its SIMD width."""
    return math.fsum(np.ravel(x).tolist())


def mean(x) -> float:
    return total(x) / x.size


def std(x) -> float:
    d = x - mean(x)
    return math.sqrt(mean(d * d))


def _radix(n: int) -> int:
    for p in (4, 2, 3, 5):
        if n % p == 0:
            return p
    for p in range(7, _LARGEST_RADIX + 1, 2):
        if n % p == 0:
            return p
    return 0


@lru_cache(maxsize=256)
def _roots(n: int, p: int):
    """e^(-2πi·rk/n) for r below p and k below n/p, as (cos, sin) rows."""
    turns = -((np.arange(p)[:, None] * np.arange(n // p)) % n) / n
    return sin_turns(turns + 0.25), sin_turns(turns)


def _fft(re, im):
    """The DFT of each row of `re` + i·`im`, mixed radix, decimating in time."""
    batch, n = re.shape
    if n == 1:
        return re, im
    p = _radix(n)
    if not p:
        return _bluestein(re, im)
    m = n // p
    re, im = _fft(*(a.reshape(batch, m, p).transpose(0, 2, 1).reshape(batch * p, m) for a in (re, im)))
    re, im = re.reshape(batch, p, m), im.reshape(batch, p, m)
    cos_, sin_ = _roots(n, p)
    re, im = re * cos_ - im * sin_, re * sin_ + im * cos_
    out_re, out_im = np.empty((batch, p, m)), np.empty((batch, p, m))
    for q in range(p):
        sum_re, sum_im = re[:, 0].copy(), im[:, 0].copy()
        for r in range(1, p):
            turns = -((r * q) % p) / p
            c, s = float(sin_turns(turns + 0.25)), float(sin_turns(turns))
            sum_re += re[:, r] * c - im[:, r] * s
            sum_im += re[:, r] * s + im[:, r] * c
        out_re[:, q], out_im[:, q] = sum_re, sum_im
    return out_re.reshape(batch, n), out_im.reshape(batch, n)


def _bluestein(re, im):
    """The DFT of a length with a large prime factor, as a convolution of chirps."""
    batch, n = re.shape
    size = 1 << (2 * n - 1).bit_length()
    k = np.arange(n)
    turns = -((k * k) % (2 * n)) / (2 * n)
    c, s = sin_turns(turns + 0.25), sin_turns(turns)
    a_re, a_im = np.zeros((batch, size)), np.zeros((batch, size))
    a_re[:, :n], a_im[:, :n] = re * c - im * s, re * s + im * c
    b_re, b_im = np.zeros((1, size)), np.zeros((1, size))
    b_re[0, :n], b_im[0, :n] = c, -s
    b_re[0, size - n + 1 :], b_im[0, size - n + 1 :] = b_re[0, n - 1 : 0 : -1], b_im[0, n - 1 : 0 : -1]
    a_re, a_im = _fft(a_re, a_im)
    b_re, b_im = _fft(b_re, b_im)
    # The inverse transform as a forward one of the conjugate.
    out_re, out_im = _fft(a_re * b_re - a_im * b_im, -(a_re * b_im + a_im * b_re))
    out_re, out_im = out_re[:, :n] / size, -out_im[:, :n] / size
    return out_re * c - out_im * s, out_re * s + out_im * c


def rfft(x, n: int | None = None):
    """numpy's `rfft`, as (real, imaginary)."""
    n = len(x) if n is None else n
    padded = np.zeros(n)
    padded[: min(n, len(x))] = x[:n]
    re, im = _fft(padded[None, :], np.zeros((1, n)))
    return re[0, : n // 2 + 1], im[0, : n // 2 + 1]


def irfft(re, im, n: int):
    """numpy's `irfft` of the spectrum `re` + i·`im`, `n` samples long."""
    half = n // 2 + 1
    full_re, full_im = np.zeros(n), np.zeros(n)
    used = min(half, len(re))
    full_re[:used], full_im[:used] = re[:used], im[:used]
    full_im[0] = 0
    if n % 2 == 0:
        full_im[n // 2] = 0
    mirror = n - half
    full_re[half:], full_im[half:] = full_re[mirror:0:-1], -full_im[mirror:0:-1]
    out, _ = _fft(full_re[None, :], -full_im[None, :])
    return out[0] / n
