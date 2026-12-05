"""Pure Python 3.14 stdlib chiptune & underwater pixel-audio synthesis library.

No third-party dependencies (wave, struct, math, array, random only).
Outputs 22050 Hz 16-bit signed mono PCM WAVs with safe peak headroom (< 0.90).
"""

from __future__ import annotations

import array
import math
import os
import random
import sys
import wave
from typing import Callable, Iterable, Sequence

SAMPLE_RATE: int = 22050
MAX_AMP_SAFE: float = 0.88  # < 0.90 of 32767 (max peak <= 28835)

_NOTE_OFFSETS: dict[str, int] = {
	"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11,
}


def note_to_hz(note: str | int | float) -> float:
	"""Convert MIDI note number or name (e.g. 'D4', 'F#3', 'Bb4') to Hz."""
	if isinstance(note, (int, float)):
		return 440.0 * (2.0 ** ((float(note) - 69.0) / 12.0))
	s = note.strip()
	if not s:
		raise ValueError("Empty note name")
	letter = s[0].upper()
	if letter not in _NOTE_OFFSETS:
		raise ValueError(f"Unknown note letter in {note!r}")
	idx = 1
	accidental = 0
	while idx < len(s) and s[idx] in ("#", "b"):
		accidental += 1 if s[idx] == "#" else -1
		idx += 1
	octave = int(s[idx:])
	midi = (octave + 1) * 12 + _NOTE_OFFSETS[letter] + accidental
	return 440.0 * (2.0 ** ((midi - 69) / 12.0))


def make_silence(num_samples: int) -> list[float]:
	"""Return a zero-filled float buffer."""
	return [0.0] * max(0, int(num_samples))


def _resolve_freq(freq: float | Sequence[float] | Callable[[int, float], float], i: int, sr: int) -> float:
	if callable(freq):
		return float(freq(i, i / sr))
	if isinstance(freq, Sequence) and not isinstance(freq, (str, bytes)):
		return float(freq[i])
	return float(freq)


def _poly_blep(t: float, dt: float) -> float:
	"""PolyBLEP residual for step discontinuity smoothing."""
	if dt <= 0.0:
		return 0.0
	if t < dt:
		t /= dt
		return t + t - t * t - 1.0
	if t > 1.0 - dt:
		t = (t - 1.0) / dt
		return t * t + t + t + 1.0
	return 0.0


def pulse_osc(
	freq: float | Sequence[float] | Callable[[int, float], float],
	num_samples: int,
	duty: float = 0.25,
	phase: float = 0.0,
	sr: int = SAMPLE_RATE,
	blep: bool = True,
	zero_mean: bool = True,
) -> list[float]:
	"""Generate a duty-cycle pulse wave (e.g. 0.125, 0.25, 0.50)."""
	duty = max(0.02, min(0.98, duty))
	dc = (2.0 * duty - 1.0) if zero_mean else 0.0
	out = [0.0] * num_samples
	p = phase % 1.0
	for i in range(num_samples):
		f = max(1.0, _resolve_freq(freq, i, sr))
		dt = min(0.45, f / sr)
		val = 1.0 if p < duty else -1.0
		if blep:
			val += _poly_blep(p, dt)
			p_fall = (p - duty) % 1.0
			val -= _poly_blep(p_fall, dt)
		out[i] = val - dc
		p = (p + dt) % 1.0
	return out


def triangle_4bit(
	freq: float | Sequence[float] | Callable[[int, float], float],
	num_samples: int,
	phase: float = 0.0,
	sr: int = SAMPLE_RATE,
) -> list[float]:
	"""Generate an NES-style 4-bit (16-level) quantized triangle wave."""
	out = [0.0] * num_samples
	p = phase % 1.0
	for i in range(num_samples):
		f = max(1.0, _resolve_freq(freq, i, sr))
		dt = f / sr
		# Continuous triangle in [-1, 1] starting at 0 rising -> peak at 0.25 -> -1 at 0.75
		tri = 4.0 * p if p < 0.25 else (2.0 - 4.0 * p if p < 0.75 else 4.0 * p - 4.0)
		q = round((tri + 1.0) * 7.5) / 7.5 - 1.0
		out[i] = q
		p = (p + dt) % 1.0
	return out


def sine_osc(
	freq: float | Sequence[float] | Callable[[int, float], float],
	num_samples: int,
	phase: float = 0.0,
	sr: int = SAMPLE_RATE,
) -> list[float]:
	"""Generate a pure sine wave."""
	out = [0.0] * num_samples
	p = phase % 1.0
	tau = 2.0 * math.pi
	for i in range(num_samples):
		f = max(0.0, _resolve_freq(freq, i, sr))
		out[i] = math.sin(tau * p)
		p = (p + f / sr) % 1.0
	return out


def fm_bell(
	carrier_hz: float | Callable[[int, float], float],
	mod_ratio: float,
	mod_index: float,
	num_samples: int,
	mod_decay: float = 3.5,
	sr: int = SAMPLE_RATE,
) -> list[float]:
	"""Generate a 2-operator FM bell / sonar harmonic chime."""
	out = [0.0] * num_samples
	pc = 0.0
	pm = 0.0
	tau = 2.0 * math.pi
	for i in range(num_samples):
		t = i / sr
		fc = max(1.0, _resolve_freq(carrier_hz, i, sr))
		fm = fc * mod_ratio
		idx = mod_index * math.exp(-mod_decay * t)
		out[i] = math.sin(tau * pc + idx * math.sin(tau * pm))
		pc = (pc + fc / sr) % 1.0
		pm = (pm + fm / sr) % 1.0
	return out


def lfsr_noise(
	num_samples: int,
	rate_hz: float | Callable[[int, float], float] = 11025.0,
	mode_short: bool = False,
	seed: int = 0x7FFF,
	sr: int = SAMPLE_RATE,
) -> list[float]:
	"""Generate 1-bit 15-bit NES-style LFSR noise (+1.0 / -1.0)."""
	reg = (seed & 0x7FFF) or 0x7FFF
	tap_shift = 6 if mode_short else 1
	out = [0.0] * num_samples
	phase = 0.0
	cur = 1.0 if (reg & 1) else -1.0
	for i in range(num_samples):
		r = max(10.0, _resolve_freq(rate_hz, i, sr))
		phase += r / sr
		while phase >= 1.0:
			phase -= 1.0
			fb = ((reg & 1) ^ ((reg >> tap_shift) & 1)) & 1
			reg = (reg >> 1) | (fb << 14)
			cur = 1.0 if (reg & 1) else -1.0
		out[i] = cur
	return out


def adsr(
	num_samples: int,
	attack_s: float = 0.005,
	decay_s: float = 0.08,
	sustain: float = 0.6,
	release_s: float = 0.08,
	sr: int = SAMPLE_RATE,
) -> list[float]:
	"""Generate an ADSR amplitude envelope of exact length num_samples."""
	if num_samples <= 0:
		return []
	a = max(0, int(round(attack_s * sr)))
	d = max(0, int(round(decay_s * sr)))
	r = max(0, int(round(release_s * sr)))
	if a + d + r > num_samples:
		scale = num_samples / float(a + d + r)
		a = int(a * scale)
		d = int(d * scale)
		r = max(1 if num_samples > 2 else 0, num_samples - a - d)
	s_len = max(0, num_samples - a - d - r)
	env = [0.0] * num_samples
	idx = 0
	for i in range(a):
		env[idx] = (i + 1) / float(a)
		idx += 1
	for i in range(d):
		t = (i + 1) / float(d)
		env[idx] = 1.0 + (sustain - 1.0) * t
		idx += 1
	for _ in range(s_len):
		env[idx] = sustain
		idx += 1
	start_level = env[idx - 1] if idx > 0 else sustain
	for i in range(r):
		t = (i + 1) / float(r)
		env[idx] = start_level * (1.0 - t)
		idx += 1
	return env


def apply_env(samples: Sequence[float], env: Sequence[float]) -> list[float]:
	"""Multiply sample buffer by envelope."""
	n = min(len(samples), len(env))
	return [samples[i] * env[i] for i in range(n)]


def lpf(
	samples: Sequence[float],
	cutoff_hz: float,
	sr: int = SAMPLE_RATE,
	loop: bool = False,
) -> list[float]:
	"""Gentle underwater 1-pole low-pass filter."""
	if not samples:
		return []
	rc = 1.0 / (2.0 * math.pi * max(20.0, cutoff_hz))
	dt = 1.0 / sr
	alpha = dt / (rc + dt)
	n = len(samples)
	y = 0.0
	if loop and n > 0:
		warm = min(n, int(sr * 0.25))
		for k in range(n - warm, n):
			y += alpha * (samples[k] - y)
	out = [0.0] * n
	for i in range(n):
		y += alpha * (samples[i] - y)
		out[i] = y
	return out


def hpf_dc(samples: Sequence[float], cutoff_hz: float = 18.0, sr: int = SAMPLE_RATE, loop: bool = False) -> list[float]:
	"""Gentle 1-pole high-pass filter to remove sub-audible DC drift."""
	if not samples:
		return []
	rc = 1.0 / (2.0 * math.pi * max(1.0, cutoff_hz))
	dt = 1.0 / sr
	alpha = rc / (rc + dt)
	n = len(samples)
	prev_x = samples[-1] if loop else samples[0]
	prev_y = 0.0
	if loop and n > 0:
		warm = min(n, int(sr * 0.25))
		for k in range(n - warm, n):
			x = samples[k]
			prev_y = alpha * (prev_y + x - prev_x)
			prev_x = x
	out = [0.0] * n
	for i in range(n):
		x = samples[i]
		prev_y = alpha * (prev_y + x - prev_x)
		out[i] = prev_y
		prev_x = x
	return out


def bitcrush(samples: Sequence[float], hold_samples: int = 2, bits: int = 8) -> list[float]:
	"""8-bit sample-and-hold pixel quantizer for retro underwater grit."""
	hold = max(1, int(hold_samples))
	levels = float((1 << max(2, bits - 1)) - 1)
	out = [0.0] * len(samples)
	held = 0.0
	for i, s in enumerate(samples):
		if i % hold == 0:
			clamped = max(-1.0, min(1.0, s))
			held = round(clamped * levels) / levels
		out[i] = held
	return out


def echo_delay(
	samples: Sequence[float],
	delay_samples: int,
	feedback: float = 0.25,
	wet: float = 0.28,
	loop: bool = False,
) -> list[float]:
	"""Simple delay line; when loop=True, wraps cleanly around buffer length."""
	n = len(samples)
	if n == 0 or delay_samples <= 0:
		return list(samples)
	d = delay_samples % n if loop else delay_samples
	if d == 0:
		return list(samples)
	buf = list(samples)
	if loop:
		# Two-pass cyclic delay approximates steady-state looped echo without seam
		ring = [0.0] * n
		for _ in range(2):
			for i in range(n):
				src = (i - d) % n
				ring[i] = samples[i] + feedback * ring[src]
		return [samples[i] + wet * (ring[i] - samples[i]) for i in range(n)]
	delay_buf = [0.0] * n
	for i in range(n):
		val = samples[i]
		if i >= d:
			val += feedback * delay_buf[i - d]
		delay_buf[i] = val
		buf[i] = samples[i] + wet * (delay_buf[i] - samples[i])
	return buf


def place_note(
	buf: list[float],
	note_samples: Sequence[float],
	start_sample: int,
	gain: float = 1.0,
	loop: bool = False,
) -> None:
	"""Accumulate note_samples into buf starting at start_sample (wraps if loop=True)."""
	n = len(buf)
	if n == 0:
		return
	if loop:
		for i, s in enumerate(note_samples):
			buf[(start_sample + i) % n] += s * gain
	else:
		end = min(n, start_sample + len(note_samples))
		start = max(0, start_sample)
		for idx in range(start, end):
			buf[idx] += note_samples[idx - start_sample] * gain


def mix_tracks(
	tracks: Iterable[Sequence[float] | tuple[Sequence[float], float]],
	target_len: int | None = None,
	loop: bool = False,
	crossfade_samples: int = 48,
) -> list[float]:
	"""Sum weighted tracks and optionally enforce seamless loop boundaries."""
	parsed: list[tuple[Sequence[float], float]] = []
	max_len = 0
	for item in tracks:
		if isinstance(item, tuple):
			buf, gain = item
			parsed.append((buf, float(gain)))
			max_len = max(max_len, len(buf))
		else:
			parsed.append((item, 1.0))
			max_len = max(max_len, len(item))
	out_len = int(target_len) if target_len is not None else max_len
	out = [0.0] * out_len
	for buf, gain in parsed:
		n = min(out_len, len(buf))
		for i in range(n):
			out[i] += buf[i] * gain
	if out_len == 0:
		return out
	# Remove residual DC offset
	mean = sum(out) / out_len
	if abs(mean) > 1e-6:
		out = [s - mean for s in out]
	if loop and out_len > 4 and crossfade_samples > 0:
		delta = abs(out[-1] - out[0])
		if delta > 1e-4:
			# Smooth micro-ramp at loop seam so wrap-around discontinuity is inaudible
			m = min(crossfade_samples, out_len // 8)
			mid = 0.5 * (out[0] + out[-1])
			for i in range(m):
				t = 1.0 - (i / float(m))
				out[i] = out[i] * (1.0 - 0.5 * t) + mid * (0.5 * t)
				out[out_len - 1 - i] = out[out_len - 1 - i] * (1.0 - 0.5 * t) + mid * (0.5 * t)
	return out


def loop_wrap_crossfade(samples: Sequence[float], target_len: int, fade_samples: int) -> list[float]:
	"""Fold the tail of a longer buffer back onto its start for a seamless non-periodic loop."""
	n = max(1, int(target_len))
	if len(samples) < n:
		out = list(samples) + [0.0] * (n - len(samples))
		return out
	fade = min(max(0, int(fade_samples)), len(samples) - n, n // 2)
	out = list(samples[:n])
	for i in range(fade):
		t = i / float(fade)
		out[i] = out[i] * t + samples[n + i] * (1.0 - t)
	return out


def normalize_peak(samples: Sequence[float], max_peak: float = MAX_AMP_SAFE) -> list[float]:
	"""Peak-normalize samples safely below clipping (max_peak < 0.90)."""
	target = min(0.899, max(0.05, max_peak))
	peak = max((abs(s) for s in samples), default=0.0)
	if peak <= 1e-9:
		return list(samples)
	scale = target / peak
	return [s * scale for s in samples]


def to_pcm16(samples: Sequence[float]) -> array.array:
	"""Convert normalized float samples in [-1, 1] to 16-bit signed PCM array."""
	pcm = array.array("h")
	for s in samples:
		v = int(round(max(-1.0, min(1.0, s)) * 32767.0))
		pcm.append(max(-32767, min(32767, v)))
	if sys.byteorder != "little":
		pcm.byteswap()
	return pcm


def save_wav(path: str, samples: Sequence[float], sr: int = SAMPLE_RATE) -> dict:
	"""Write 16-bit mono PCM WAV to path and return verification metrics."""
	parent = os.path.dirname(path)
	if parent:
		os.makedirs(parent, exist_ok=True)
	pcm = to_pcm16(samples)
	with wave.open(path, "wb") as wf:
		wf.setnchannels(1)
		wf.setsampwidth(2)
		wf.setframerate(sr)
		wf.writeframes(pcm.tobytes())
	return inspect_wav(path)


def inspect_wav(path: str) -> dict:
	"""Read back a WAV file and verify header, sample count, peak, RMS, and loop delta."""
	with wave.open(path, "rb") as wf:
		nchannels = wf.getnchannels()
		sampwidth = wf.getsampwidth()
		framerate = wf.getframerate()
		nframes = wf.getnframes()
		raw = wf.readframes(nframes)
	pcm = array.array("h")
	pcm.frombytes(raw)
	if sys.byteorder != "little":
		pcm.byteswap()
	if not pcm:
		return {
			"path": path,
			"channels": nchannels,
			"sampwidth": sampwidth,
			"framerate": framerate,
			"samples": 0,
			"duration_s": 0.0,
			"peak": 0,
			"rms": 0.0,
			"loop_delta": 0,
		}
	peak = max(abs(x) for x in pcm)
	rms = math.sqrt(sum(x * x for x in pcm) / len(pcm))
	loop_delta = abs(pcm[-1] - pcm[0])
	return {
		"path": path,
		"channels": nchannels,
		"sampwidth": sampwidth,
		"framerate": framerate,
		"samples": nframes,
		"duration_s": nframes / float(framerate),
		"peak": peak,
		"rms": rms,
		"loop_delta": loop_delta,
	}


def seeded_rng(seed: int) -> random.Random:
	"""Deterministic stdlib PRNG helper."""
	return random.Random(seed)
