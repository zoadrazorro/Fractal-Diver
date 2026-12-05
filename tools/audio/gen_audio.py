"""Generates Fractal Diver's Wave 1 chiptune music loops and pixel SFX.

Run from project root:
    python3 tools/audio/gen_audio.py
"""

from __future__ import annotations

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import synth_lib as sl

SR = sl.SAMPLE_RATE


def _kick_sub(dur_s: float = 0.14, f_start: float = 128.0, f_end: float = 44.0) -> list[float]:
	n = int(round(dur_s * SR))
	sig = sl.triangle_4bit(lambda _i, t: f_end + (f_start - f_end) * math.exp(-28.0 * t), n)
	env = sl.adsr(n, attack_s=0.002, decay_s=dur_s * 0.65, sustain=0.1, release_s=dur_s * 0.30)
	return sl.lpf(sl.apply_env(sig, env), 420.0)


def _shimmer_hat(dur_s: float = 0.055, rate_hz: float = 9800.0, cutoff: float = 2800.0) -> list[float]:
	n = int(round(dur_s * SR))
	noise = sl.lfsr_noise(n, rate_hz=rate_hz, mode_short=False, seed=0x5A31)
	env = sl.adsr(n, attack_s=0.002, decay_s=dur_s * 0.75, sustain=0.0, release_s=dur_s * 0.2)
	return sl.lpf(sl.apply_env(noise, env), cutoff)


def _snare_brush(dur_s: float = 0.12) -> list[float]:
	n = int(round(dur_s * SR))
	noise = sl.lfsr_noise(n, rate_hz=6400.0, mode_short=True, seed=0x3C71)
	tone = sl.triangle_4bit(lambda _i, t: 185.0 * math.exp(-16.0 * t), n)
	env_n = sl.adsr(n, attack_s=0.002, decay_s=0.09, sustain=0.0, release_s=0.025)
	env_t = sl.adsr(n, attack_s=0.001, decay_s=0.045, sustain=0.0, release_s=0.02)
	mixed = [0.65 * noise[i] * env_n[i] + 0.55 * tone[i] * env_t[i] for i in range(n)]
	return sl.lpf(mixed, 1950.0)


# ── Music Tracks ─────────────────────────────────────────────────────────────

def build_sunlit_lattice() -> list[float]:
	"""8 bars @ 120 BPM (exact 16.0 s = 352800 samples). D Dorian underwater chiptune."""
	bpm = 120.0
	spb = SR * 60.0 / bpm  # 11025.0 exact
	step_16 = int(round(spb / 4.0))  # 16th note = 2756.25 -> compute exact step positions from beat index
	total_beats = 32  # 8 bars * 4 beats
	total_samples = int(round(total_beats * spb))  # 352800

	def beat_sample(b: float) -> int:
		return int(round(b * spb))

	bass_buf = sl.make_silence(total_samples)
	arp_buf = sl.make_silence(total_samples)
	lead_buf = sl.make_silence(total_samples)
	pad_buf = sl.make_silence(total_samples)
	perc_buf = sl.make_silence(total_samples)

	# 8-bar D Dorian chord progression (1 bar per entry):
	# Dm9 -> Dm9 -> G13 -> Cmaj7 -> Fmaj7 -> G6 -> Am7 -> C/G
	chords = [
		("D2", ["D3", "A3", "E4", "F4"]),
		("D2", ["D3", "A3", "C4", "E4"]),
		("G2", ["G3", "D4", "B4", "E4"]),
		("C2", ["C3", "G3", "B3", "E4"]),
		("F2", ["F3", "C4", "A4", "E4"]),
		("G2", ["G3", "D4", "A4", "B4"]),
		("A2", ["A3", "E4", "C4", "G4"]),
		("G2", ["C3", "G3", "E4", "A4"]),
	]

	# Prime-step index pattern mod 4 (echoes PRIMES = 2, 3, 5, 7, 11)
	prime_seq = [0, 2, 3, 1, 2, 3, 0, 2, 1, 3, 2, 0, 3, 1, 2, 3]

	# Warm submerged 4-bit triangle bass + aquatic pulse pad + prime arpeggios
	for bar, (bass_root, arp_notes) in enumerate(chords):
		b0 = bar * 4.0
		root_hz = sl.note_to_hz(bass_root)
		fifth_hz = root_hz * 1.5
		oct_hz = root_hz * 2.0

		# Bass pattern per bar (quarter + dotted-8th/16th groove)
		bass_hits = [
			(0.0, root_hz, 0.72, 1.0),
			(1.0, oct_hz, 0.38, 0.72),
			(1.5, fifth_hz, 0.44, 0.80),
			(2.0, root_hz, 0.72, 0.96),
			(3.0, fifth_hz, 0.42, 0.78),
			(3.5, oct_hz, 0.40, 0.72),
		]
		for off, hz, dur_b, gain in bass_hits:
			n = int(round(dur_b * spb))
			w = sl.triangle_4bit(hz, n)
			e = sl.adsr(n, attack_s=0.008, decay_s=0.09, sustain=0.72, release_s=0.07)
			sl.place_note(bass_buf, sl.apply_env(w, e), beat_sample(b0 + off), gain=gain, loop=True)

		# Soft warm chord pad (50% pulse, very gentle underwater swell)
		pad_dur = int(round(3.9 * spb))
		pad_env = sl.adsr(pad_dur, attack_s=0.35, decay_s=0.45, sustain=0.55, release_s=0.55)
		for p_note in arp_notes[:3]:
			pw = sl.pulse_osc(sl.note_to_hz(p_note), pad_dur, duty=0.50)
			sl.place_note(pad_buf, sl.apply_env(pw, pad_env), beat_sample(b0), gain=0.14, loop=True)

		# Prime-interval 12.5% pulse shimmer arpeggio (16th notes)
		for s in range(16):
			note_name = arp_notes[prime_seq[s]]
			hz = sl.note_to_hz(note_name) * (2.0 if s in (6, 14) else 1.0)
			n = int(round(0.22 * spb))
			w = sl.pulse_osc(hz, n, duty=0.125)
			e = sl.adsr(n, attack_s=0.004, decay_s=0.06, sustain=0.25, release_s=0.03)
			accent = 0.28 if (s % 4 == 0) else 0.18
			sl.place_note(arp_buf, sl.apply_env(w, e), beat_sample(b0 + s * 0.25), gain=accent, loop=True)

	# Prime-interval pulse lead melody (25% duty with gentle vibrato)
	# Intervals emphasize +2, +3, +5, +7 semitones (prime/Dorian lattice)
	melody = [
		(0.0, "A4", 0.75), (0.75, "C5", 0.75), (1.5, "D5", 1.25), (3.0, "E5", 0.75),
		(4.0, "F5", 1.00), (5.0, "E5", 0.50), (5.5, "C5", 1.00), (7.0, "A4", 0.75),
		(8.0, "B4", 0.75), (8.75, "D5", 0.75), (9.5, "G5", 1.25), (11.0, "E5", 0.75),
		(12.0, "E5", 1.50), (14.0, "D5", 0.75), (14.75, "C5", 0.75),
		(16.0, "A4", 0.75), (16.75, "E5", 0.75), (17.5, "F5", 1.25), (19.0, "C5", 0.75),
		(20.0, "D5", 1.00), (21.0, "B4", 0.50), (21.5, "G4", 1.00), (23.0, "B4", 0.75),
		(24.0, "C5", 0.75), (24.75, "E5", 0.75), (25.5, "G5", 1.00), (27.0, "E5", 0.75),
		(28.0, "D5", 1.00), (29.0, "C5", 0.75), (29.75, "A4", 0.75), (30.5, "E4", 1.00),
	]
	for b_start, n_name, b_dur in melody:
		base_hz = sl.note_to_hz(n_name)
		n = int(round(b_dur * spb))
		# Slight underwater vibrato after 0.12 s
		w = sl.pulse_osc(
			lambda _i, t, f=base_hz: f * (1.0 + (0.005 if t > 0.12 else 0.0) * math.sin(2.0 * math.pi * 5.2 * t)),
			n,
			duty=0.25,
		)
		e = sl.adsr(n, attack_s=0.012, decay_s=0.14, sustain=0.58, release_s=0.12)
		sl.place_note(lead_buf, sl.apply_env(w, e), beat_sample(b_start), gain=0.45, loop=True)
		# Soft FM bell harmonic kiss on long notes
		if b_dur >= 1.0:
			bell = sl.fm_bell(base_hz * 2.0, 2.0, 1.4, n, mod_decay=5.0)
			be = sl.adsr(n, attack_s=0.005, decay_s=0.22, sustain=0.05, release_s=0.10)
			sl.place_note(lead_buf, sl.apply_env(bell, be), beat_sample(b_start), gain=0.14, loop=True)

	# Dotted-8th underwater echo on the lead & arp, wrapped around loop
	delay_samp = int(round(0.75 * spb))
	lead_buf = sl.echo_delay(lead_buf, delay_samp, feedback=0.28, wet=0.28, loop=True)
	arp_buf = sl.echo_delay(arp_buf, delay_samp, feedback=0.22, wet=0.20, loop=True)

	# Percussion: soft sub kick, brush snare, LFSR bubble hats
	kick = _kick_sub()
	snare = _snare_brush()
	hat_a = _shimmer_hat(0.045, 9200.0, 2600.0)
	hat_b = _shimmer_hat(0.075, 11800.0, 3100.0)
	for bar in range(8):
		b0 = bar * 4.0
		sl.place_note(perc_buf, kick, beat_sample(b0 + 0.0), gain=0.72, loop=True)
		sl.place_note(perc_buf, kick, beat_sample(b0 + 2.0), gain=0.65, loop=True)
		sl.place_note(perc_buf, kick, beat_sample(b0 + 2.5), gain=0.42, loop=True)
		sl.place_note(perc_buf, snare, beat_sample(b0 + 1.0), gain=0.36, loop=True)
		sl.place_note(perc_buf, snare, beat_sample(b0 + 3.0), gain=0.38, loop=True)
		for eighth in range(8):
			hat = hat_b if (eighth % 2 == 1) else hat_a
			g = 0.18 if (eighth % 2 == 1) else 0.10
			sl.place_note(perc_buf, hat, beat_sample(b0 + eighth * 0.5), gain=g, loop=True)

	# Filter each stem for deep underwater warmth
	bass_f = sl.lpf(bass_buf, 680.0, loop=True)
	pad_f = sl.lpf(pad_buf, 950.0, loop=True)
	arp_f = sl.lpf(arp_buf, 1750.0, loop=True)
	lead_f = sl.lpf(lead_buf, 1900.0, loop=True)
	perc_f = sl.lpf(perc_buf, 2400.0, loop=True)

	mixed = sl.mix_tracks(
		[(bass_f, 0.85), (pad_f, 0.55), (arp_f, 0.62), (lead_f, 0.82), (perc_f, 0.68)],
		target_len=total_samples,
		loop=True,
	)
	mixed = sl.lpf(mixed, 3200.0, loop=True)
	return sl.normalize_peak(mixed, max_peak=0.82)


def build_primus_dock() -> list[float]:
	"""4 bars @ 120 BPM (exact 8.0 s = 176400 samples). Calm Benthic Station chord loop."""
	bpm = 120.0
	spb = SR * 60.0 / bpm  # 11025.0
	total_samples = int(round(16 * spb))  # 176400 = exact 8.0 s

	def beat_sample(b: float) -> int:
		return int(round(b * spb))

	bass_buf = sl.make_silence(total_samples)
	pad_buf = sl.make_silence(total_samples)
	chime_buf = sl.make_silence(total_samples)
	noise_buf = sl.make_silence(total_samples)

	# Calm suspended Benthic Station harmony: Dm9 -> Bbmaj7 -> Gm9 -> Asus4
	chords = [
		("D2", ["D3", "A3", "E4", "F4"]),
		("Bb1", ["Bb2", "F3", "A3", "D4"]),
		("G1", ["G2", "D3", "A3", "Bb3"]),
		("A1", ["A2", "E3", "G3", "D4"]),
	]

	for bar, (sub_note, tones) in enumerate(chords):
		b0 = bar * 4.0
		# Warm slow triangle sub-bass drone
		n_bass = int(round(3.9 * spb))
		bw = sl.triangle_4bit(sl.note_to_hz(sub_note), n_bass)
		be = sl.adsr(n_bass, attack_s=0.18, decay_s=0.5, sustain=0.72, release_s=0.65)
		sl.place_note(bass_buf, sl.apply_env(bw, be), beat_sample(b0), gain=0.75, loop=True)

		# Lush filtered 50% + 25% pulse choir pad
		n_pad = int(round(4.2 * spb))
		pe = sl.adsr(n_pad, attack_s=0.45, decay_s=0.6, sustain=0.62, release_s=0.75)
		for idx, t_name in enumerate(tones):
			duty = 0.50 if idx < 2 else 0.25
			pw = sl.pulse_osc(sl.note_to_hz(t_name), n_pad, duty=duty)
			sl.place_note(pad_buf, sl.apply_env(pw, pe), beat_sample(b0), gain=0.22, loop=True)

		# Calm station FM glass-bell telemetry chimes (2 notes per bar)
		c_notes = [(0.5, tones[2], 1.8), (2.5, tones[3], 1.8)]
		for off, cname, dur_b in c_notes:
			nc = int(round(dur_b * spb))
			hz = sl.note_to_hz(cname) * 2.0
			cw = sl.fm_bell(hz, 2.0, 1.1, nc, mod_decay=3.0)
			ce = sl.adsr(nc, attack_s=0.015, decay_s=0.45, sustain=0.12, release_s=0.40)
			sl.place_note(chime_buf, sl.apply_env(cw, ce), beat_sample(b0 + off), gain=0.26, loop=True)

	# Ultra-gentle LFSR hydrophone current hiss
	hydro = sl.lfsr_noise(total_samples, rate_hz=3200.0, mode_short=False, seed=0x41D2)
	hydro = sl.lpf(hydro, 480.0, loop=True)
	sl.place_note(noise_buf, hydro, 0, gain=0.045, loop=True)

	chime_buf = sl.echo_delay(chime_buf, int(round(0.75 * spb)), feedback=0.30, wet=0.30, loop=True)

	bass_f = sl.lpf(bass_buf, 420.0, loop=True)
	pad_f = sl.lpf(pad_buf, 880.0, loop=True)
	chime_f = sl.lpf(chime_buf, 2200.0, loop=True)

	mixed = sl.mix_tracks(
		[(bass_f, 0.80), (pad_f, 0.72), (chime_f, 0.65), (noise_buf, 1.0)],
		target_len=total_samples,
		loop=True,
	)
	return sl.normalize_peak(mixed, max_peak=0.78)


# ── Pixel SFX (22050 Hz, 16-bit mono, bitcrushed retro underwater aesthetic) ───

def sfx_sonar_ping() -> list[float]:
	n = int(round(0.78 * SR))
	ping = sl.fm_bell(1318.5, 2.0, 0.9, n, mod_decay=6.0)
	sub_harm = sl.sine_osc(659.25, n)
	env = sl.adsr(n, attack_s=0.004, decay_s=0.35, sustain=0.08, release_s=0.35)
	dry = [0.75 * ping[i] * env[i] + 0.30 * sub_harm[i] * env[i] for i in range(n)]
	wet = sl.echo_delay(dry, int(round(0.22 * SR)), feedback=0.36, wet=0.38, loop=False)
	crushed = sl.bitcrush(wet, hold_samples=2, bits=8)
	return sl.normalize_peak(sl.lpf(crushed, 3400.0), 0.85)


def sfx_dart_fire() -> list[float]:
	n = int(round(0.22 * SR))
	tone = sl.pulse_osc(lambda _i, t: 160.0 + 680.0 * math.exp(-22.0 * t), n, duty=0.25)
	noise = sl.lfsr_noise(n, rate_hz=lambda _i, t: 9000.0 * math.exp(-10.0 * t), mode_short=False, seed=0x2B91)
	et = sl.adsr(n, attack_s=0.002, decay_s=0.14, sustain=0.05, release_s=0.06)
	en = sl.adsr(n, attack_s=0.002, decay_s=0.08, sustain=0.0, release_s=0.04)
	mix = [0.72 * tone[i] * et[i] + 0.35 * noise[i] * en[i] for i in range(n)]
	return sl.normalize_peak(sl.lpf(sl.bitcrush(mix, 2, 8), 2800.0), 0.85)


def sfx_dart_hit() -> list[float]:
	n = int(round(0.18 * SR))
	thud = sl.triangle_4bit(lambda _i, t: 65.0 + 210.0 * math.exp(-32.0 * t), n)
	crunch = sl.lfsr_noise(n, rate_hz=7200.0, mode_short=True, seed=0x61C3)
	et = sl.adsr(n, attack_s=0.001, decay_s=0.11, sustain=0.0, release_s=0.05)
	ec = sl.adsr(n, attack_s=0.001, decay_s=0.06, sustain=0.0, release_s=0.03)
	mix = [0.75 * thud[i] * et[i] + 0.55 * crunch[i] * ec[i] for i in range(n)]
	return sl.normalize_peak(sl.lpf(sl.bitcrush(mix, 2, 8), 2400.0), 0.86)


def sfx_pilotfish_zap() -> list[float]:
	n = int(round(0.20 * SR))
	# Rapid electric pulse trill
	zap = sl.pulse_osc(
		lambda _i, t: (1760.0 if int(t * 95.0) % 2 == 0 else 1174.7) * math.exp(-3.5 * t),
		n,
		duty=0.125,
	)
	spark = sl.lfsr_noise(n, rate_hz=12000.0, mode_short=True, seed=0x19F4)
	ez = sl.adsr(n, attack_s=0.002, decay_s=0.12, sustain=0.05, release_s=0.06)
	es = sl.adsr(n, attack_s=0.001, decay_s=0.07, sustain=0.0, release_s=0.03)
	mix = [0.75 * zap[i] * ez[i] + 0.40 * spark[i] * es[i] for i in range(n)]
	return sl.normalize_peak(sl.lpf(sl.bitcrush(mix, 2, 8), 3800.0), 0.84)


def sfx_lock_tick() -> list[float]:
	n = int(round(0.085 * SR))
	blip = sl.pulse_osc(987.77, n, duty=0.125)
	bell = sl.fm_bell(1975.5, 1.5, 1.0, n, mod_decay=18.0)
	env = sl.adsr(n, attack_s=0.001, decay_s=0.05, sustain=0.0, release_s=0.03)
	mix = [0.55 * blip[i] * env[i] + 0.45 * bell[i] * env[i] for i in range(n)]
	return sl.normalize_peak(sl.lpf(sl.bitcrush(mix, 2, 8), 3500.0), 0.80)


def sfx_lock_complete() -> list[float]:
	n = int(round(0.56 * SR))
	buf = sl.make_silence(n)
	notes = [("D5", 0.00, 0.14), ("F5", 0.08, 0.14), ("A5", 0.16, 0.16), ("D6", 0.24, 0.30)]
	for name, start_s, dur_s in notes:
		ln = int(round(dur_s * SR))
		w = sl.pulse_osc(sl.note_to_hz(name), ln, duty=0.25)
		b = sl.fm_bell(sl.note_to_hz(name), 2.0, 1.2, ln, mod_decay=5.0)
		e = sl.adsr(ln, attack_s=0.003, decay_s=dur_s * 0.6, sustain=0.2, release_s=dur_s * 0.3)
		sl.place_note(buf, [0.55 * w[i] * e[i] + 0.45 * b[i] * e[i] for i in range(ln)], int(round(start_s * SR)))
	return sl.normalize_peak(sl.lpf(sl.bitcrush(buf, 2, 8), 3600.0), 0.85)


def sfx_lock_perfect() -> list[float]:
	n = int(round(0.72 * SR))
	buf = sl.make_silence(n)
	notes = [("D5", 0.00, 0.18), ("F#5", 0.07, 0.18), ("A5", 0.14, 0.20), ("C#6", 0.21, 0.24), ("E6", 0.28, 0.42)]
	for name, start_s, dur_s in notes:
		ln = int(round(dur_s * SR))
		hz = sl.note_to_hz(name)
		w = sl.pulse_osc(hz, ln, duty=0.125)
		b = sl.fm_bell(hz, 2.0, 1.6, ln, mod_decay=4.0)
		e = sl.adsr(ln, attack_s=0.003, decay_s=dur_s * 0.55, sustain=0.25, release_s=dur_s * 0.35)
		sl.place_note(buf, [0.45 * w[i] * e[i] + 0.60 * b[i] * e[i] for i in range(ln)], int(round(start_s * SR)))
	buf = sl.echo_delay(buf, int(round(0.11 * SR)), feedback=0.25, wet=0.25, loop=False)
	return sl.normalize_peak(sl.lpf(sl.bitcrush(buf, 2, 8), 4200.0), 0.86)


def sfx_lock_fail() -> list[float]:
	n = int(round(0.42 * SR))
	buf = sl.make_silence(n)
	notes = [("A4", 0.00, 0.13), ("Eb4", 0.11, 0.14), ("A3", 0.22, 0.19)]
	for name, start_s, dur_s in notes:
		ln = int(round(dur_s * SR))
		hz = sl.note_to_hz(name)
		w = sl.pulse_osc(lambda _i, t, f=hz: f * (1.0 - 0.15 * t), ln, duty=0.50)
		e = sl.adsr(ln, attack_s=0.004, decay_s=dur_s * 0.6, sustain=0.2, release_s=dur_s * 0.3)
		sl.place_note(buf, sl.apply_env(w, e), int(round(start_s * SR)))
	return sl.normalize_peak(sl.lpf(sl.bitcrush(buf, 3, 8), 2000.0), 0.84)


def sfx_krill_bite() -> list[float]:
	n = int(round(0.18 * SR))
	chirp = sl.pulse_osc(lambda _i, t: 220.0 + 980.0 * math.exp(-36.0 * t), n, duty=0.125)
	snap = sl.lfsr_noise(n, rate_hz=8800.0, mode_short=True, seed=0x4E21)
	ec = sl.adsr(n, attack_s=0.001, decay_s=0.09, sustain=0.0, release_s=0.04)
	es = sl.adsr(n, attack_s=0.001, decay_s=0.05, sustain=0.0, release_s=0.02)
	mix = [0.70 * chirp[i] * ec[i] + 0.55 * snap[i] * es[i] for i in range(n)]
	return sl.normalize_peak(sl.lpf(sl.bitcrush(mix, 2, 8), 3000.0), 0.85)


def sfx_krill_pop() -> list[float]:
	n = int(round(0.16 * SR))
	bubble = sl.sine_osc(lambda _i, t: 260.0 + 740.0 * (1.0 - math.exp(-26.0 * t)), n)
	pop = sl.lfsr_noise(n, rate_hz=5400.0, mode_short=False, seed=0x77A2)
	eb = sl.adsr(n, attack_s=0.002, decay_s=0.09, sustain=0.0, release_s=0.04)
	ep = sl.adsr(n, attack_s=0.001, decay_s=0.035, sustain=0.0, release_s=0.015)
	mix = [0.80 * bubble[i] * eb[i] + 0.40 * pop[i] * ep[i] for i in range(n)]
	return sl.normalize_peak(sl.lpf(sl.bitcrush(mix, 2, 8), 2900.0), 0.84)


def sfx_shield_break() -> list[float]:
	n = int(round(0.46 * SR))
	sweep = sl.pulse_osc(lambda _i, t: 180.0 + 1320.0 * math.exp(-9.0 * t), n, duty=0.25)
	shatter = sl.lfsr_noise(n, rate_hz=lambda _i, t: 11000.0 * math.exp(-4.0 * t), mode_short=True, seed=0x5D19)
	bell = sl.fm_bell(740.0, 1.414, 3.2, n, mod_decay=7.0)
	e1 = sl.adsr(n, attack_s=0.002, decay_s=0.28, sustain=0.05, release_s=0.14)
	e2 = sl.adsr(n, attack_s=0.001, decay_s=0.22, sustain=0.0, release_s=0.12)
	mix = [0.50 * sweep[i] * e1[i] + 0.55 * shatter[i] * e2[i] + 0.45 * bell[i] * e1[i] for i in range(n)]
	return sl.normalize_peak(sl.lpf(sl.bitcrush(mix, 2, 8), 3600.0), 0.87)


def sfx_hull_hit() -> list[float]:
	n = int(round(0.32 * SR))
	boom = sl.triangle_4bit(lambda _i, t: 44.0 + 115.0 * math.exp(-20.0 * t), n)
	clang = sl.fm_bell(290.0, 1.414, 2.8, n, mod_decay=9.0)
	noise = sl.lfsr_noise(n, rate_hz=3200.0, mode_short=False, seed=0x33B8)
	e_boom = sl.adsr(n, attack_s=0.002, decay_s=0.20, sustain=0.0, release_s=0.09)
	e_clang = sl.adsr(n, attack_s=0.001, decay_s=0.15, sustain=0.0, release_s=0.08)
	mix = [0.78 * boom[i] * e_boom[i] + 0.45 * clang[i] * e_clang[i] + 0.35 * noise[i] * e_clang[i] for i in range(n)]
	return sl.normalize_peak(sl.lpf(sl.bitcrush(mix, 2, 8), 1600.0), 0.87)


def sfx_rim_flip() -> list[float]:
	n = int(round(0.48 * SR))
	up = sl.fm_bell(lambda _i, t: 330.0 * (2.0 ** (t * 2.2)), 1.5, 2.0, n, mod_decay=3.0)
	down = sl.pulse_osc(lambda _i, t: 880.0 * (0.5 ** (t * 2.2)), n, duty=0.125)
	whoosh = sl.lfsr_noise(n, rate_hz=lambda _i, t: 2400.0 + 5200.0 * math.sin(math.pi * min(1.0, t / 0.48)), mode_short=True, seed=0x6F01)
	env = sl.adsr(n, attack_s=0.04, decay_s=0.18, sustain=0.35, release_s=0.20)
	mix = [0.55 * up[i] * env[i] + 0.38 * down[i] * env[i] + 0.25 * whoosh[i] * env[i] for i in range(n)]
	return sl.normalize_peak(sl.lpf(sl.bitcrush(mix, 2, 8), 3200.0), 0.85)


def sfx_dock_chime() -> list[float]:
	n = int(round(0.65 * SR))
	buf = sl.make_silence(n)
	notes = [("G4", 0.00, 0.24), ("D5", 0.14, 0.26), ("B4", 0.28, 0.35)]
	for name, start_s, dur_s in notes:
		ln = int(round(dur_s * SR))
		hz = sl.note_to_hz(name)
		b = sl.fm_bell(hz, 2.0, 1.3, ln, mod_decay=4.0)
		t = sl.triangle_4bit(hz, ln)
		e = sl.adsr(ln, attack_s=0.008, decay_s=dur_s * 0.55, sustain=0.2, release_s=dur_s * 0.35)
		sl.place_note(buf, [0.65 * b[i] * e[i] + 0.35 * t[i] * e[i] for i in range(ln)], int(round(start_s * SR)))
	return sl.normalize_peak(sl.lpf(buf, 2800.0), 0.84)


def sfx_undock_tide() -> list[float]:
	n = int(round(0.76 * SR))
	buf = sl.make_silence(n)
	# Pressurized airlock hiss + rising Tide chord
	hiss = sl.lfsr_noise(n, rate_hz=lambda _i, t: 5500.0 * math.exp(-2.5 * t), mode_short=False, seed=0x7A42)
	eh = sl.adsr(n, attack_s=0.015, decay_s=0.30, sustain=0.05, release_s=0.25)
	sl.place_note(buf, sl.lpf(sl.apply_env(hiss, eh), 1400.0), 0, gain=0.45)

	sub_sweep = sl.triangle_4bit(lambda _i, t: 55.0 + 55.0 * min(1.0, t / 0.55), n)
	es = sl.adsr(n, attack_s=0.05, decay_s=0.30, sustain=0.35, release_s=0.25)
	sl.place_note(buf, sl.lpf(sl.apply_env(sub_sweep, es), 500.0), 0, gain=0.60)

	for idx, name in enumerate(["D4", "A4", "E5"]):
		ln = int(round(0.55 * SR))
		w = sl.pulse_osc(sl.note_to_hz(name), ln, duty=0.25)
		ew = sl.adsr(ln, attack_s=0.06, decay_s=0.24, sustain=0.22, release_s=0.20)
		sl.place_note(buf, sl.apply_env(w, ew), int(round((0.12 + idx * 0.05) * SR)), gain=0.26)

	return sl.normalize_peak(sl.lpf(sl.bitcrush(buf, 2, 8), 2600.0), 0.85)


def main() -> int:
	root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
	music_dir = os.path.join(root, "audio", "music")
	sfx_dir = os.path.join(root, "audio", "sfx")

	music_specs = [
		("sunlit_lattice.wav", build_sunlit_lattice),
		("primus_dock.wav", build_primus_dock),
	]
	sfx_specs = [
		("sonar_ping.wav", sfx_sonar_ping),
		("dart_fire.wav", sfx_dart_fire),
		("dart_hit.wav", sfx_dart_hit),
		("pilotfish_zap.wav", sfx_pilotfish_zap),
		("lock_tick.wav", sfx_lock_tick),
		("lock_complete.wav", sfx_lock_complete),
		("lock_perfect.wav", sfx_lock_perfect),
		("lock_fail.wav", sfx_lock_fail),
		("krill_bite.wav", sfx_krill_bite),
		("krill_pop.wav", sfx_krill_pop),
		("shield_break.wav", sfx_shield_break),
		("hull_hit.wav", sfx_hull_hit),
		("rim_flip.wav", sfx_rim_flip),
		("dock_chime.wav", sfx_dock_chime),
		("undock_tide.wav", sfx_undock_tide),
	]

	print("=== Fractal Diver Audio Wave 1 Verification Report ===")
	failed = False
	for fname, builder in music_specs:
		path = os.path.join(music_dir, fname)
		stats = sl.save_wav(path, builder())
		ok = (
			stats["channels"] == 1
			and stats["sampwidth"] == 2
			and stats["framerate"] == SR
			and 0 < stats["peak"] <= 29500
			and stats["rms"] > 100.0
		)
		if not ok:
			failed = True
		print(
			f"[MUSIC] {fname:20s} | samples={stats['samples']:6d} | dur={stats['duration_s']:6.3f}s | "
			f"peak={stats['peak']:5d} | rms={stats['rms']:7.1f} | loop_delta={stats['loop_delta']:4d} | ok={ok}"
		)

	for fname, builder in sfx_specs:
		path = os.path.join(sfx_dir, fname)
		stats = sl.save_wav(path, builder())
		ok = (
			stats["channels"] == 1
			and stats["sampwidth"] == 2
			and stats["framerate"] == SR
			and 0 < stats["peak"] <= 29500
			and stats["rms"] > 50.0
		)
		if not ok:
			failed = True
		print(
			f"[SFX]   {fname:20s} | samples={stats['samples']:6d} | dur={stats['duration_s']:6.3f}s | "
			f"peak={stats['peak']:5d} | rms={stats['rms']:7.1f} | ok={ok}"
		)

	return 1 if failed else 0


if __name__ == "__main__":
	raise SystemExit(main())
