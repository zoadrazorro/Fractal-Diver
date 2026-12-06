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


def _cantor_keep(index: int, digits: int = 3) -> bool:
	"""Return True if index in base-3 representation contains no middle-third '1' digit."""
	v = index
	for _ in range(digits):
		if v % 3 == 1:
			return False
		v //= 3
	return True


def build_cantor_drop() -> list[float]:
	"""8 bars @ 105 BPM (exact 18.286 s = 403200 samples). Cold Cantor-dust ternary arpeggio + deep sub-bass."""
	bpm = 105.0
	spb = SR * 60.0 / bpm  # 12600.0 exact
	total_beats = 32  # 8 bars * 4 beats
	total_samples = int(round(total_beats * spb))  # 403200

	def beat_sample(b: float) -> int:
		return int(round(b * spb))

	bass_buf = sl.make_silence(total_samples)
	pad_buf = sl.make_silence(total_samples)
	arp_buf = sl.make_silence(total_samples)
	lead_buf = sl.make_silence(total_samples)
	perc_buf = sl.make_silence(total_samples)

	# Cold F# Phrygian / fractured minor progression
	chords = [
		("F#1", ["F#3", "C#4", "G4", "A4"]),
		("F#1", ["F#3", "C#4", "A4", "E5"]),
		("G1",  ["G3",  "D4",  "A4", "B4"]),
		("E1",  ["E3",  "B3",  "G4", "D5"]),
		("D2",  ["D3",  "A3",  "F#4", "C#5"]),
		("C#2", ["C#3", "G#3", "B3", "E4"]),
		("B1",  ["B2",  "F#3", "A3", "D4"]),
		("C#2", ["C#3", "G4",  "C#4", "F#4"]),
	]

	# Level-3 Cantor dust indices over 27 subdivisions of beats 0..3 (each step = 1/9 beat = 1400 samples)
	cantor_27 = [i for i in range(27) if _cantor_keep(i, 3)]  # [0, 2, 6, 8, 18, 20, 24, 26]
	cantor_9 = [i for i in range(9) if _cantor_keep(i, 2)]     # [0, 2, 6, 8]

	for bar, (bass_note, tones) in enumerate(chords):
		b0 = bar * 4.0
		root_hz = sl.note_to_hz(bass_note)
		fifth_hz = root_hz * 1.5

		# Deep cold sub-bass with Cantor middle-third void gap on beat 1.33..2.67 in bars 3 & 7
		bass_hits = [(0.0, root_hz, 1.30, 1.0)]
		if bar not in (3, 7):
			bass_hits.append((2.0, fifth_hz if bar % 2 == 1 else root_hz, 0.65, 0.78))
		bass_hits.append((2.0 + 2.0 / 3.0, root_hz, 1.15, 0.88))

		for off, hz, dur_b, gain in bass_hits:
			n = int(round(dur_b * spb))
			w = sl.triangle_4bit(hz, n)
			e = sl.adsr(n, attack_s=0.014, decay_s=0.18, sustain=0.68, release_s=0.16)
			sl.place_note(bass_buf, sl.apply_env(w, e), beat_sample(b0 + off), gain=gain, loop=True)

		# Cold hollow 50% pulse pad (root + 5th)
		n_pad = int(round(3.85 * spb))
		pe = sl.adsr(n_pad, attack_s=0.40, decay_s=0.55, sustain=0.48, release_s=0.65)
		for p_note in tones[:2]:
			pw = sl.pulse_osc(sl.note_to_hz(p_note), n_pad, duty=0.50)
			sl.place_note(pad_buf, sl.apply_env(pw, pe), beat_sample(b0), gain=0.13, loop=True)

		# Fractured Cantor-dust ternary arpeggio across beats 0..3 (27ths) + sparse tail dust on beat 3.667
		for idx_pos, step in enumerate(cantor_27):
			t_name = tones[idx_pos % len(tones)]
			hz = sl.note_to_hz(t_name) * (2.0 if step in (6, 20, 26) else 1.0)
			n = int(round(0.24 * spb))
			w = sl.pulse_osc(hz, n, duty=0.125)
			e = sl.adsr(n, attack_s=0.002, decay_s=0.055, sustain=0.12, release_s=0.03)
			gain = 0.34 if step in (0, 18) else 0.24
			sl.place_note(arp_buf, sl.apply_env(w, e), beat_sample(b0 + step / 9.0), gain=gain, loop=True)
			# Crystalline FM ice glint on outer Cantor boundaries
			if step in (0, 8, 18, 26):
				ice = sl.fm_bell(hz * 2.0, 2.0, 1.3, n, mod_decay=7.5)
				ie = sl.adsr(n, attack_s=0.002, decay_s=0.09, sustain=0.0, release_s=0.04)
				sl.place_note(arp_buf, sl.apply_env(ice, ie), beat_sample(b0 + step / 9.0), gain=0.18, loop=True)

		# Distant fractured tail dust in beat 3 (ternary)
		tail_note = tones[(bar + 2) % len(tones)]
		n_tail = int(round(0.28 * spb))
		tw = sl.pulse_osc(sl.note_to_hz(tail_note) * 2.0, n_tail, duty=0.125)
		te = sl.adsr(n_tail, attack_s=0.003, decay_s=0.08, sustain=0.06, release_s=0.04)
		sl.place_note(arp_buf, sl.apply_env(tw, te), beat_sample(b0 + 3.0 + 2.0 / 3.0), gain=0.20, loop=True)

		# Minimalist icy abyssal percussion aligned to Cantor_9
		for c9 in cantor_9:
			tick = _shimmer_hat(0.032, 10800.0, 2400.0)
			sl.place_note(perc_buf, tick, beat_sample(b0 + c9 / 3.0), gain=0.16 if c9 in (0, 6) else 0.09, loop=True)

	# Sparse haunting Phrygian lead melody
	melody = [
		(0.0, "C#5", 1.333), (2.667, "D5", 0.667),
		(4.0, "E5", 1.333), (6.0, "C#5", 0.667), (6.667, "A4", 1.0),
		(8.0, "B4", 1.333), (10.667, "G4", 1.0),
		(12.0, "G4", 1.333), (14.667, "B4", 0.667),
		(16.0, "A4", 1.333), (18.667, "C#5", 1.0),
		(20.0, "B4", 1.333), (22.667, "G#4", 0.667),
		(24.0, "D5", 1.333), (26.667, "B4", 1.0),
		(28.0, "C#5", 1.333), (30.667, "G4", 0.667),
	]
	for b_start, n_name, b_dur in melody:
		base_hz = sl.note_to_hz(n_name)
		n = int(round(b_dur * spb))
		w = sl.pulse_osc(
			lambda _i, t, f=base_hz: f * (1.0 + (0.004 if t > 0.14 else 0.0) * math.sin(2.0 * math.pi * 4.6 * t)),
			n,
			duty=0.25,
		)
		e = sl.adsr(n, attack_s=0.018, decay_s=0.18, sustain=0.45, release_s=0.18)
		sl.place_note(lead_buf, sl.apply_env(w, e), beat_sample(b_start), gain=0.38, loop=True)

	# Cold ternary echo on arp and lead
	arp_buf = sl.echo_delay(arp_buf, int(round((2.0 / 3.0) * spb)), feedback=0.30, wet=0.28, loop=True)
	lead_buf = sl.echo_delay(lead_buf, int(round((2.0 / 3.0) * spb)), feedback=0.26, wet=0.24, loop=True)

	# Percussion kick/snare (sparse hollow pulse)
	kick = _kick_sub(dur_s=0.17, f_start=110.0, f_end=38.0)
	snare = _snare_brush(dur_s=0.10)
	for bar in range(8):
		b0 = bar * 4.0
		sl.place_note(perc_buf, kick, beat_sample(b0 + 0.0), gain=0.68, loop=True)
		sl.place_note(perc_buf, kick, beat_sample(b0 + 2.0 + 2.0 / 3.0), gain=0.52, loop=True)
		sl.place_note(perc_buf, snare, beat_sample(b0 + 2.0), gain=0.28, loop=True)

	bass_f = sl.lpf(bass_buf, 440.0, loop=True)
	pad_f = sl.lpf(pad_buf, 680.0, loop=True)
	arp_f = sl.lpf(arp_buf, 1850.0, loop=True)
	lead_f = sl.lpf(lead_buf, 2000.0, loop=True)
	perc_f = sl.lpf(perc_buf, 2100.0, loop=True)

	mixed = sl.mix_tracks(
		[(bass_f, 0.90), (pad_f, 0.50), (arp_f, 0.72), (lead_f, 0.75), (perc_f, 0.62)],
		target_len=total_samples,
		loop=True,
	)
	mixed = sl.lpf(mixed, 3000.0, loop=True)
	return sl.normalize_peak(mixed, max_peak=0.80)


def build_descent_rush() -> list[float]:
	"""8 bars @ 140 BPM (exact 13.714 s = 302400 samples). High-energy shoot-'em-up Descent loop."""
	bpm = 140.0
	spb = SR * 60.0 / bpm  # 9450.0 exact
	total_beats = 32  # 8 bars * 4 beats
	total_samples = int(round(total_beats * spb))  # 302400

	def beat_sample(b: float) -> int:
		return int(round(b * spb))

	bass_buf = sl.make_silence(total_samples)
	arp_buf = sl.make_silence(total_samples)
	lead_buf = sl.make_silence(total_samples)
	perc_buf = sl.make_silence(total_samples)

	# Urgent E minor arcade shoot-'em-up chord progression
	chords = [
		("E2", ["E3", "B3", "E4", "G4"]),
		("C2", ["C3", "G3", "C4", "E4"]),
		("D2", ["D3", "A3", "D4", "F#4"]),
		("B1", ["B2", "F#3", "B3", "D#4"]),
		("E2", ["E3", "G3", "B3", "E4"]),
		("G2", ["G3", "D4", "G4", "B4"]),
		("A1", ["A2", "E3", "A3", "C4"]),
		("B1", ["B2", "F#3", "A3", "D#4"]),
	]

	arp_pattern = [0, 1, 2, 3, 2, 1, 3, 2, 0, 2, 3, 1, 2, 3, 1, 2]

	for bar, (bass_root, arp_notes) in enumerate(chords):
		b0 = bar * 4.0
		root_hz = sl.note_to_hz(bass_root)
		oct_hz = root_hz * 2.0
		fifth_hz = root_hz * 1.5

		# Driving 16th-note octave-pumping 4-bit triangle bass
		for s in range(16):
			if s in (3, 7, 11):
				continue
			hz = oct_hz if (s % 4 == 2 or s == 15) else (fifth_hz if s == 13 else root_hz)
			dur_b = 0.22 if s in (12, 13, 14, 15) else 0.24
			n = int(round(dur_b * spb))
			w = sl.triangle_4bit(hz, n)
			e = sl.adsr(n, attack_s=0.002, decay_s=0.045, sustain=0.65, release_s=0.025)
			gain = 1.0 if (s % 4 == 0) else 0.82
			sl.place_note(bass_buf, sl.apply_env(w, e), beat_sample(b0 + s * 0.25), gain=gain, loop=True)

		# Urgent 16th-note arpeggiated pulse (12.5% + 25% accent)
		for s in range(16):
			t_name = arp_notes[arp_pattern[s]]
			hz = sl.note_to_hz(t_name) * (2.0 if s in (7, 15) else 1.0)
			n = int(round(0.20 * spb))
			duty = 0.25 if (s % 4 == 0) else 0.125
			w = sl.pulse_osc(hz, n, duty=duty)
			e = sl.adsr(n, attack_s=0.002, decay_s=0.04, sustain=0.22, release_s=0.02)
			gain = 0.34 if (s % 4 == 0) else 0.24
			sl.place_note(arp_buf, sl.apply_env(w, e), beat_sample(b0 + s * 0.25), gain=gain, loop=True)

	# High-energy arcade pulse lead
	melody = [
		(0.0, "E5", 0.50), (0.5, "G5", 0.50), (1.0, "B5", 0.75), (1.75, "A5", 0.25),
		(2.0, "G5", 0.50), (2.5, "F#5", 0.50), (3.0, "E5", 0.75),
		(4.0, "C5", 0.50), (4.5, "E5", 0.50), (5.0, "G5", 0.75), (5.75, "F#5", 0.25),
		(6.0, "E5", 0.50), (6.5, "D5", 0.50), (7.0, "C5", 0.75),
		(8.0, "D5", 0.50), (8.5, "F#5", 0.50), (9.0, "A5", 0.75), (9.75, "G5", 0.25),
		(10.0, "F#5", 0.50), (10.5, "E5", 0.50), (11.0, "D5", 0.75),
		(12.0, "D#5", 0.75), (12.75, "F#5", 0.75), (13.5, "B5", 1.00), (14.75, "A5", 0.50), (15.25, "F#5", 0.50),
		(16.0, "E5", 0.50), (16.5, "B5", 0.50), (17.0, "E6", 0.75), (17.75, "D6", 0.25),
		(18.0, "B5", 0.50), (18.5, "G5", 0.50), (19.0, "E5", 0.75),
		(20.0, "G5", 0.50), (20.5, "B5", 0.50), (21.0, "D6", 0.75), (21.75, "C6", 0.25),
		(22.0, "B5", 0.50), (22.5, "A5", 0.50), (23.0, "G5", 0.75),
		(24.0, "A5", 0.50), (24.5, "C6", 0.50), (25.0, "E6", 0.75), (25.75, "D6", 0.25),
		(26.0, "C6", 0.50), (26.5, "B5", 0.50), (27.0, "A5", 0.75),
		(28.0, "B5", 0.50), (28.5, "F#5", 0.50), (29.0, "D#5", 0.75), (29.75, "F#5", 0.50),
		(30.5, "B5", 0.50), (31.0, "D#6", 0.75),
	]
	for b_start, n_name, b_dur in melody:
		base_hz = sl.note_to_hz(n_name)
		n = int(round(b_dur * spb))
		w = sl.pulse_osc(
			lambda _i, t, f=base_hz: f * (1.0 + (0.007 if t > 0.09 else 0.0) * math.sin(2.0 * math.pi * 6.8 * t)),
			n,
			duty=0.25,
		)
		e = sl.adsr(n, attack_s=0.004, decay_s=0.08, sustain=0.68, release_s=0.05)
		sl.place_note(lead_buf, sl.apply_env(w, e), beat_sample(b_start), gain=0.48, loop=True)

	lead_buf = sl.echo_delay(lead_buf, int(round(0.75 * spb)), feedback=0.22, wet=0.20, loop=True)

	# Punchy arcade drums
	kick = _kick_sub(dur_s=0.12, f_start=152.0, f_end=46.0)
	snare = _snare_brush(dur_s=0.11)
	hat_c = _shimmer_hat(0.035, 11200.0, 3200.0)
	hat_o = _shimmer_hat(0.068, 12800.0, 3600.0)

	for bar in range(8):
		b0 = bar * 4.0
		for kb in (0.0, 0.75, 1.5, 2.0, 2.75, 3.5):
			sl.place_note(perc_buf, kick, beat_sample(b0 + kb), gain=0.82 if kb in (0.0, 2.0) else 0.60, loop=True)
		sl.place_note(perc_buf, snare, beat_sample(b0 + 1.0), gain=0.58, loop=True)
		sl.place_note(perc_buf, snare, beat_sample(b0 + 3.0), gain=0.62, loop=True)
		if bar in (3, 7):
			sl.place_note(perc_buf, snare, beat_sample(b0 + 3.50), gain=0.45, loop=True)
			sl.place_note(perc_buf, snare, beat_sample(b0 + 3.75), gain=0.58, loop=True)
		for s in range(16):
			hat = hat_o if (s % 4 == 2) else hat_c
			g = 0.24 if (s % 2 == 0) else 0.14
			sl.place_note(perc_buf, hat, beat_sample(b0 + s * 0.25), gain=g, loop=True)

	bass_f = sl.lpf(bass_buf, 820.0, loop=True)
	arp_f = sl.lpf(arp_buf, 2500.0, loop=True)
	lead_f = sl.lpf(lead_buf, 2700.0, loop=True)
	perc_f = sl.lpf(perc_buf, 3200.0, loop=True)

	mixed = sl.mix_tracks(
		[(bass_f, 0.86), (arp_f, 0.66), (lead_f, 0.80), (perc_f, 0.76)],
		target_len=total_samples,
		loop=True,
	)
	mixed = sl.lpf(mixed, 3800.0, loop=True)
	return sl.normalize_peak(mixed, max_peak=0.84)


def build_seed_boss() -> list[float]:
	"""8 bars of 5/4 @ 150 BPM (exact 16.0 s = 352800 samples). Tense recursive D Phrygian boss loop for #20 The Diver Below."""
	bpm = 150.0
	spb = SR * 60.0 / bpm  # 8820.0 exact (16th = 2205.0 exact)
	beats_per_bar = 5.0
	total_beats = 8 * beats_per_bar  # 40 beats
	total_samples = int(round(total_beats * spb))  # 352800

	def beat_sample(b: float) -> int:
		return int(round(b * spb))

	bass_buf = sl.make_silence(total_samples)
	pad_buf = sl.make_silence(total_samples)
	arp_buf = sl.make_silence(total_samples)
	lead_buf = sl.make_silence(total_samples)
	perc_buf = sl.make_silence(total_samples)

	# D Phrygian / D harmonic-minor tension progression in 5/4 (3+2 / 2+3 recursive pulse)
	chords = [
		("D2",  ["D3",  "A3",  "Eb4", "F4"]),
		("Eb2", ["Eb3", "Bb3", "F4",  "G4"]),
		("C2",  ["C3",  "G3",  "Eb4", "Bb4"]),
		("A1",  ["A2",  "E3",  "C#4", "G4"]),
		("D2",  ["D3",  "F3",  "A3",  "Eb4"]),
		("Bb1", ["Bb2", "F3",  "D4",  "A4"]),
		("G1",  ["G2",  "D3",  "Bb3", "F4"]),
		("A1",  ["A2",  "Eb3", "C#4", "G4"]),
	]

	# Recursive 3-note cell shifting across 20 sixteenth-notes per 5/4 bar (polyrhythmic 3-over-5)
	rec_motif = [0, 2, 1, 3, 2, 0]

	for bar, (bass_root, arp_tones) in enumerate(chords):
		b0 = bar * beats_per_bar
		root_hz = sl.note_to_hz(bass_root)
		b2_hz = root_hz * (2.0 ** (1.0 / 12.0))
		fifth_hz = root_hz * 1.5
		oct_hz = root_hz * 2.0

		# Driving 5/4 (3+2) 4-bit triangle sub-bass ostinato
		bass_steps = [
			(0.00, root_hz,  0.46, 1.00),
			(0.50, oct_hz,   0.42, 0.80),
			(1.00, root_hz,  0.46, 0.88),
			(1.50, fifth_hz, 0.44, 0.84),
			(2.00, b2_hz if bar % 2 == 1 else oct_hz, 0.44, 0.82),
			(2.50, root_hz,  0.46, 0.92),
			(3.00, root_hz,  0.46, 0.96),
			(3.50, oct_hz,   0.42, 0.82),
			(4.00, fifth_hz, 0.44, 0.86),
			(4.50, b2_hz if bar in (3, 7) else oct_hz, 0.44, 0.90),
		]
		for off, hz, dur_b, gain in bass_steps:
			n = int(round(dur_b * spb))
			w = sl.triangle_4bit(hz, n)
			e = sl.adsr(n, attack_s=0.002, decay_s=0.06, sustain=0.68, release_s=0.03)
			sl.place_note(bass_buf, sl.apply_env(w, e), beat_sample(b0 + off), gain=gain, loop=True)

		# Ominous low-mid pressure drone (root + b2 / 5th)
		n_pad = int(round(4.85 * spb))
		pe = sl.adsr(n_pad, attack_s=0.14, decay_s=0.40, sustain=0.58, release_s=0.35)
		for idx_p, p_note in enumerate(arp_tones[:2]):
			pw = sl.pulse_osc(sl.note_to_hz(p_note), n_pad, duty=0.50 if idx_p == 0 else 0.25)
			sl.place_note(pad_buf, sl.apply_env(pw, pe), beat_sample(b0), gain=0.16, loop=True)

		# Polyrhythmic 3-over-5 recursive 16th arpeggio across 20 sixteenths per bar
		for s in range(20):
			t_idx = rec_motif[(s + bar * 2) % len(rec_motif)]
			hz = sl.note_to_hz(arp_tones[t_idx]) * (2.0 if (s % 3 == 0 and s % 4 != 0) else 1.0)
			n = int(round(0.20 * spb))
			accent = (s % 3 == 0) or (s in (0, 12))
			w = sl.pulse_osc(hz, n, duty=0.25 if accent else 0.125)
			e = sl.adsr(n, attack_s=0.002, decay_s=0.045, sustain=0.18, release_s=0.025)
			sl.place_note(arp_buf, sl.apply_env(w, e), beat_sample(b0 + s * 0.25), gain=0.34 if accent else 0.21, loop=True)
			if s % 6 == 0:
				bell = sl.fm_bell(hz * 2.0, 1.5, 1.8, n, mod_decay=6.5)
				be = sl.adsr(n, attack_s=0.001, decay_s=0.06, sustain=0.0, release_s=0.03)
				sl.place_note(arp_buf, sl.apply_env(bell, be), beat_sample(b0 + s * 0.25), gain=0.18, loop=True)

	# Urgent D Phrygian boss lead melody in 5/4
	melody = [
		(0.0,  "D5",  0.75), (0.75, "Eb5", 0.75), (1.50, "F5",  0.75), (2.25, "A5",  0.75), (3.00, "G5",  1.00), (4.00, "Eb5", 0.75),
		(5.0,  "Eb5", 0.75), (5.75, "F5",  0.75), (6.50, "G5",  0.75), (7.25, "Bb5", 0.75), (8.00, "A5",  1.00), (9.00, "F5",  0.75),
		(10.0, "G5",  0.75), (10.75, "Eb5", 0.75), (11.50, "C5", 0.75), (12.25, "D5", 0.75), (13.00, "Eb5", 1.00), (14.00, "G5", 0.75),
		(15.0, "A5",  1.25), (16.25, "G5",  0.50), (16.75, "E5", 0.75), (17.50, "C#5", 1.00), (18.50, "E5", 0.75), (19.25, "G5", 0.50),
		(20.0, "D6",  0.75), (20.75, "Eb6", 0.75), (21.50, "D6", 0.75), (22.25, "Bb5", 0.75), (23.00, "A5", 1.00), (24.00, "F5", 0.75),
		(25.0, "Bb5", 0.75), (25.75, "A5",  0.75), (26.50, "G5", 0.75), (27.25, "F5",  0.75), (28.00, "D5", 1.00), (29.00, "Bb4", 0.75),
		(30.0, "G5",  0.75), (30.75, "Bb5", 0.75), (31.50, "D6", 0.75), (32.25, "Eb6", 0.75), (33.00, "D6", 1.00), (34.00, "Bb5", 0.75),
		(35.0, "A5",  0.75), (35.75, "G5",  0.75), (36.50, "Eb5", 0.75), (37.25, "C#5", 1.00), (38.25, "E5", 0.75), (39.00, "A5", 0.75),
	]
	for b_start, n_name, b_dur in melody:
		base_hz = sl.note_to_hz(n_name)
		n = int(round(b_dur * spb))
		w = sl.pulse_osc(
			lambda _i, t, f=base_hz: f * (1.0 + (0.006 if t > 0.08 else 0.0) * math.sin(2.0 * math.pi * 6.4 * t)),
			n,
			duty=0.25,
		)
		e = sl.adsr(n, attack_s=0.004, decay_s=0.09, sustain=0.66, release_s=0.06)
		sl.place_note(lead_buf, sl.apply_env(w, e), beat_sample(b_start), gain=0.46, loop=True)

	arp_buf = sl.echo_delay(arp_buf, int(round(0.75 * spb)), feedback=0.24, wet=0.20, loop=True)
	lead_buf = sl.echo_delay(lead_buf, int(round(0.50 * spb)), feedback=0.24, wet=0.22, loop=True)

	# Asymmetric 5/4 boss percussion (3+2 heavy impact + recursive 3-against-5 rim ticks)
	kick = _kick_sub(dur_s=0.13, f_start=158.0, f_end=42.0)
	snare = _snare_brush(dur_s=0.11)
	hat_c = _shimmer_hat(0.032, 11800.0, 3100.0)
	hat_o = _shimmer_hat(0.065, 13200.0, 3600.0)

	for bar in range(8):
		b0 = bar * beats_per_bar
		for kb in (0.0, 1.5, 3.0, 4.25):
			sl.place_note(perc_buf, kick, beat_sample(b0 + kb), gain=0.86 if kb in (0.0, 3.0) else 0.64, loop=True)
		for sb in (1.0, 2.25, 3.5):
			sl.place_note(perc_buf, snare, beat_sample(b0 + sb), gain=0.58 if sb == 3.5 else 0.48, loop=True)
		if bar in (3, 7):
			sl.place_note(perc_buf, snare, beat_sample(b0 + 4.50), gain=0.52, loop=True)
			sl.place_note(perc_buf, snare, beat_sample(b0 + 4.75), gain=0.62, loop=True)
		for s in range(20):
			hat = hat_o if (s % 3 == 0) else hat_c
			g = 0.24 if (s % 3 == 0) else 0.13
			sl.place_note(perc_buf, hat, beat_sample(b0 + s * 0.25), gain=g, loop=True)

	bass_f = sl.lpf(bass_buf, 760.0, loop=True)
	pad_f = sl.lpf(pad_buf, 880.0, loop=True)
	arp_f = sl.lpf(arp_buf, 2400.0, loop=True)
	lead_f = sl.lpf(lead_buf, 2650.0, loop=True)
	perc_f = sl.lpf(perc_buf, 3100.0, loop=True)

	mixed = sl.mix_tracks(
		[(bass_f, 0.88), (pad_f, 0.45), (arp_f, 0.68), (lead_f, 0.82), (perc_f, 0.74)],
		target_len=total_samples,
		loop=True,
	)
	mixed = sl.hpf_dc(sl.lpf(mixed, 3700.0, loop=True), 22.0, loop=True)
	return sl.normalize_peak(mixed, max_peak=0.84)


def build_aleph_null() -> list[float]:
	"""8 bars @ 90 BPM (exact 21.333 s = 470400 samples). Dark crystalline Metafractal chamber loop for ALEPH-NULL / Deep Ruins."""
	bpm = 90.0
	spb = SR * 60.0 / bpm  # 14700.0 exact (16th = 3675 exact, triplet = 4900 exact)
	total_beats = 32  # 8 bars * 4 beats
	total_samples = int(round(total_beats * spb))  # 470400

	def beat_sample(b: float) -> int:
		return int(round(b * spb))

	bass_buf = sl.make_silence(total_samples)
	pad_buf = sl.make_silence(total_samples)
	crystal_buf = sl.make_silence(total_samples)
	lead_buf = sl.make_silence(total_samples)
	perc_buf = sl.make_silence(total_samples)

	# Ancient dark crystalline C# minor / Lydian-diminished Metafractal harmony
	chords = [
		("C#1", ["C#3", "G#3", "D#4", "E4",  "B4"]),
		("A1",  ["A2",  "E3",  "B3",  "D#4", "G#4"]),
		("F#1", ["F#2", "C#3", "G#3", "A3",  "E4"]),
		("G#1", ["G#2", "D#3", "A3",  "C#4", "F#4"]),
		("C#1", ["C#3", "G#3", "E4",  "F#4", "B4"]),
		("D1",  ["D3",  "A3",  "E4",  "F#4", "C#5"]),
		("B1",  ["B2",  "F#3", "C#4", "D#4", "G#4"]),
		("G#1", ["G#2", "D#3", "B3",  "C#4", "G4"]),
	]

	for bar, (bass_root, tones) in enumerate(chords):
		b0 = bar * 4.0
		root_hz = sl.note_to_hz(bass_root)
		fifth_hz = root_hz * 1.5

		# Deep monolithic sub-bass swell
		for off, hz, dur_b, gain in [(0.0, root_hz, 2.3, 0.96), (2.5, fifth_hz if bar % 2 == 1 else root_hz, 1.4, 0.78)]:
			n = int(round(dur_b * spb))
			w = sl.triangle_4bit(hz, n)
			e = sl.adsr(n, attack_s=0.05, decay_s=0.35, sustain=0.68, release_s=0.35)
			sl.place_note(bass_buf, sl.apply_env(w, e), beat_sample(b0 + off), gain=gain, loop=True)

		# Dark vaulted stone-chamber drone pad (50% pulse + pure sine overtone)
		n_pad = int(round(4.15 * spb))
		pe = sl.adsr(n_pad, attack_s=0.45, decay_s=0.60, sustain=0.58, release_s=0.70)
		for idx_p, p_note in enumerate(tones[:3]):
			hz = sl.note_to_hz(p_note)
			pw = sl.pulse_osc(hz, n_pad, duty=0.50 if idx_p == 0 else 0.25)
			sw = sl.sine_osc(hz * 2.0, n_pad)
			blend = [0.68 * pw[i] + 0.32 * sw[i] for i in range(n_pad)]
			sl.place_note(pad_buf, sl.apply_env(blend, pe), beat_sample(b0), gain=0.16, loop=True)

		# Crystalline Metafractal bell lattice in sextuplet fractal steps
		crystal_steps = [0, 2, 3, 5, 6, 8, 10, 12, 15, 18, 20, 22]
		for idx_c, step in enumerate(crystal_steps):
			t_name = tones[(idx_c + bar) % len(tones)]
			hz = sl.note_to_hz(t_name) * (2.0 if idx_c % 3 == 1 else 1.0)
			n = int(round(0.45 * spb))
			ratio = 2.41 if idx_c % 4 == 2 else 2.0
			bell = sl.fm_bell(hz, ratio, 1.6, n, mod_decay=4.8)
			p = sl.pulse_osc(hz, n, duty=0.125)
			e = sl.adsr(n, attack_s=0.003, decay_s=0.16, sustain=0.10, release_s=0.14)
			sig = [(0.74 * bell[i] + 0.26 * p[i]) * e[i] for i in range(n)]
			sl.place_note(crystal_buf, sig, beat_sample(b0 + step / 6.0), gain=0.28 if idx_c % 3 == 0 else 0.19, loop=True)

		# Distant ruin heartbeat + sparse crystal dust ticks
		kick = _kick_sub(dur_s=0.22, f_start=92.0, f_end=34.0)
		sl.place_note(perc_buf, kick, beat_sample(b0 + 0.0), gain=0.72, loop=True)
		sl.place_note(perc_buf, kick, beat_sample(b0 + 2.5), gain=0.50, loop=True)
		for dust_step in (0.5, 1.3333, 2.0, 3.3333):
			tick = _shimmer_hat(0.036, 9400.0, 2100.0)
			sl.place_note(perc_buf, tick, beat_sample(b0 + dust_step), gain=0.12, loop=True)

	# Solemn ancient Metafractal lead motif
	melody = [
		(0.0,  "G#4", 1.50), (1.5,  "D#5", 1.00), (2.5,  "E5",  1.25),
		(4.0,  "D#5", 1.50), (5.5,  "B4",  1.00), (6.5,  "G#4", 1.25),
		(8.0,  "A4",  1.50), (9.5,  "C#5", 1.00), (10.5, "E5",  1.25),
		(12.0, "D#5", 1.75), (14.0, "C#5", 0.75), (14.75, "B4", 0.75),
		(16.0, "E5",  1.50), (17.5, "F#5", 1.00), (18.5, "B5",  1.25),
		(20.0, "A5",  1.50), (21.5, "F#5", 1.00), (22.5, "E5",  1.25),
		(24.0, "D#5", 1.50), (25.5, "C#5", 1.00), (26.5, "G#4", 1.25),
		(28.0, "B4",  1.50), (29.5, "G4",  1.00), (30.5, "G#4", 1.25),
	]
	for b_start, n_name, b_dur in melody:
		base_hz = sl.note_to_hz(n_name)
		n = int(round(b_dur * spb))
		w = sl.pulse_osc(
			lambda _i, t, f=base_hz: f * (1.0 + (0.0035 if t > 0.20 else 0.0) * math.sin(2.0 * math.pi * 4.2 * t)),
			n,
			duty=0.125,
		)
		b = sl.fm_bell(base_hz, 2.0, 1.1, n, mod_decay=2.8)
		e = sl.adsr(n, attack_s=0.025, decay_s=0.25, sustain=0.45, release_s=0.24)
		sig = [(0.55 * w[i] + 0.45 * b[i]) * e[i] for i in range(n)]
		sl.place_note(lead_buf, sig, beat_sample(b_start), gain=0.42, loop=True)

	crystal_buf = sl.echo_delay(crystal_buf, int(round((2.0 / 3.0) * spb)), feedback=0.34, wet=0.32, loop=True)
	lead_buf = sl.echo_delay(lead_buf, int(round(0.75 * spb)), feedback=0.30, wet=0.28, loop=True)

	bass_f = sl.lpf(bass_buf, 380.0, loop=True)
	pad_f = sl.lpf(pad_buf, 740.0, loop=True)
	crystal_f = sl.lpf(crystal_buf, 2600.0, loop=True)
	lead_f = sl.lpf(lead_buf, 2200.0, loop=True)
	perc_f = sl.lpf(perc_buf, 1800.0, loop=True)

	mixed = sl.mix_tracks(
		[(bass_f, 0.88), (pad_f, 0.56), (crystal_f, 0.72), (lead_f, 0.76), (perc_f, 0.54)],
		target_len=total_samples,
		loop=True,
	)
	mixed = sl.hpf_dc(sl.lpf(mixed, 3200.0, loop=True), 20.0, loop=True)
	return sl.normalize_peak(mixed, max_peak=0.80)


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


def sfx_trench_dive() -> list[float]:
	"""Descending vortex sweep + sonar chord drop for entering a Dive Trench."""
	n = int(round(0.72 * SR))
	buf = sl.make_silence(n)
	# Swirling descending vortex whoosh
	vortex = sl.lfsr_noise(n, rate_hz=lambda _i, t: 6800.0 * math.exp(-2.8 * t) + 700.0, mode_short=True, seed=0x5F13)
	ev = sl.adsr(n, attack_s=0.03, decay_s=0.35, sustain=0.25, release_s=0.28)
	sl.place_note(buf, sl.lpf(sl.apply_env(vortex, ev), 1900.0), 0, gain=0.45)

	# Deep sub-triangle dive sweep
	sub_drop = sl.triangle_4bit(lambda _i, t: 42.0 + 160.0 * math.exp(-4.8 * t), n)
	es = sl.adsr(n, attack_s=0.015, decay_s=0.38, sustain=0.22, release_s=0.25)
	sl.place_note(buf, sl.lpf(sl.apply_env(sub_drop, es), 520.0), 0, gain=0.68)

	# Descending sonar chord cascade
	notes = [("D5", 0.00, 0.22), ("A4", 0.09, 0.24), ("F4", 0.18, 0.26), ("D4", 0.27, 0.30), ("A3", 0.36, 0.34)]
	for name, start_s, dur_s in notes:
		ln = int(round(dur_s * SR))
		hz = sl.note_to_hz(name)
		p = sl.pulse_osc(lambda _i, t, f=hz: f * (1.0 - 0.18 * t), ln, duty=0.25)
		b = sl.fm_bell(hz, 1.5, 1.1, ln, mod_decay=5.0)
		e = sl.adsr(ln, attack_s=0.006, decay_s=dur_s * 0.55, sustain=0.18, release_s=dur_s * 0.35)
		sl.place_note(buf, [0.45 * p[i] * e[i] + 0.45 * b[i] * e[i] for i in range(ln)], int(round(start_s * SR)), gain=0.48)

	return sl.normalize_peak(sl.lpf(sl.bitcrush(buf, 2, 8), 2800.0), 0.85)


def sfx_up_current() -> list[float]:
	"""Buoyant rising bubble chord for riding an Up-Current."""
	n = int(round(0.62 * SR))
	buf = sl.make_silence(n)
	# Buoyant rising bubble pops
	for idx, f0 in enumerate((280.0, 390.0, 520.0, 680.0)):
		ln = int(round(0.11 * SR))
		pop = sl.sine_osc(lambda _i, t, f=f0: f * (1.0 + 2.4 * t), ln)
		ep = sl.adsr(ln, attack_s=0.004, decay_s=0.06, sustain=0.0, release_s=0.03)
		sl.place_note(buf, sl.apply_env(pop, ep), int(round(idx * 0.065 * SR)), gain=0.42)

	# Rising Lydian buoyant chord (D4, F#4, A4, E5, A5)
	chord = [("D4", 0.02, 0.42), ("F#4", 0.08, 0.40), ("A4", 0.14, 0.38), ("E5", 0.20, 0.38), ("A5", 0.26, 0.35)]
	for name, start_s, dur_s in chord:
		ln = int(round(dur_s * SR))
		hz = sl.note_to_hz(name)
		p = sl.pulse_osc(hz, ln, duty=0.25)
		b = sl.fm_bell(hz, 2.0, 1.0, ln, mod_decay=4.5)
		e = sl.adsr(ln, attack_s=0.012, decay_s=dur_s * 0.5, sustain=0.24, release_s=dur_s * 0.35)
		sl.place_note(buf, [0.42 * p[i] * e[i] + 0.55 * b[i] * e[i] for i in range(ln)], int(round(start_s * SR)), gain=0.46)

	buf = sl.echo_delay(buf, int(round(0.11 * SR)), feedback=0.24, wet=0.24, loop=False)
	return sl.normalize_peak(sl.lpf(sl.bitcrush(buf, 2, 8), 3200.0), 0.85)


def sfx_laser_pulse() -> list[float]:
	"""Crisp retro energy zap for the Pulse Laser weapon."""
	n = int(round(0.21 * SR))
	zap = sl.pulse_osc(lambda _i, t: 210.0 + 1950.0 * math.exp(-28.0 * t), n, duty=0.125)
	chirp = sl.fm_bell(lambda _i, t: 620.0 + 1100.0 * math.exp(-24.0 * t), 2.0, 1.8, n, mod_decay=14.0)
	spark = sl.lfsr_noise(n, rate_hz=11500.0, mode_short=True, seed=0x4A97)
	ez = sl.adsr(n, attack_s=0.001, decay_s=0.13, sustain=0.04, release_s=0.05)
	es = sl.adsr(n, attack_s=0.001, decay_s=0.035, sustain=0.0, release_s=0.015)
	mix = [0.68 * zap[i] * ez[i] + 0.38 * chirp[i] * ez[i] + 0.28 * spark[i] * es[i] for i in range(n)]
	return sl.normalize_peak(sl.lpf(sl.bitcrush(mix, 2, 8), 3800.0), 0.85)


def sfx_crystal_drop() -> list[float]:
	"""Bright harmonic arpeggio chime for Data Crystal drops and pickups."""
	n = int(round(0.58 * SR))
	buf = sl.make_silence(n)
	notes = [("A5", 0.00, 0.16), ("C#6", 0.055, 0.18), ("E6", 0.11, 0.20), ("G#6", 0.165, 0.22), ("B6", 0.22, 0.34)]
	for name, start_s, dur_s in notes:
		ln = int(round(dur_s * SR))
		hz = sl.note_to_hz(name)
		p = sl.pulse_osc(hz, ln, duty=0.125)
		b = sl.fm_bell(hz, 2.0, 1.4, ln, mod_decay=4.2)
		e = sl.adsr(ln, attack_s=0.002, decay_s=dur_s * 0.55, sustain=0.22, release_s=dur_s * 0.35)
		sl.place_note(buf, [0.35 * p[i] * e[i] + 0.65 * b[i] * e[i] for i in range(ln)], int(round(start_s * SR)), gain=0.62)
	buf = sl.echo_delay(buf, int(round(0.095 * SR)), feedback=0.26, wet=0.26, loop=False)
	return sl.normalize_peak(sl.lpf(sl.bitcrush(buf, 2, 8), 4200.0), 0.86)


def _whale_phrase(
	dur_s: float,
	f0: float,
	f1: float,
	f2: float,
	vib_hz: float = 4.2,
	vib_depth: float = 0.014,
	seed: int = 0x91A3,
) -> list[float]:
	"""Synthesize a single harmonic whale vocalization phrase with throat breath."""
	n = int(round(dur_s * SR))
	tau = 2.0 * math.pi
	p1 = 0.0
	p2 = 0.0
	p3 = 0.0
	breath = sl.lpf(sl.lfsr_noise(n, rate_hz=2600.0, mode_short=False, seed=seed), 750.0)
	env = sl.adsr(n, attack_s=dur_s * 0.16, decay_s=dur_s * 0.25, sustain=0.62, release_s=dur_s * 0.34)
	out = [0.0] * n
	for i in range(n):
		u = i / float(max(1, n - 1))
		t = i / float(SR)
		# Smooth quadratic Bezier-like pitch contour f0 -> f1 -> f2
		freq_base = (1.0 - u) ** 2 * f0 + 2.0 * (1.0 - u) * u * f1 + (u ** 2) * f2
		vib = 1.0 + vib_depth * math.sin(tau * vib_hz * t) * min(1.0, u * 3.0)
		f = max(25.0, freq_base * vib)
		p1 = (p1 + f / SR) % 1.0
		p2 = (p2 + 2.0 * f / SR) % 1.0
		p3 = (p3 + 3.0 * f / SR) % 1.0
		# Swelling 2nd & 3rd harmonics create the resonant whale formant sweep
		harm2 = 0.38 * math.sin(tau * u)
		harm3 = 0.16 * (math.sin(tau * u * 0.5) ** 2)
		tone = math.sin(tau * p1) + harm2 * math.sin(tau * p2) + harm3 * math.sin(tau * p3)
		throat = 0.14 * breath[i] * math.exp(-3.2 * t)
		out[i] = (tone + throat) * env[i]
	return out


def sfx_whale_call_1() -> list[float]:
	"""Pixel-crushed two-phrase humpback song echoing across the abyss."""
	n = int(round(2.70 * SR))
	buf = sl.make_silence(n)
	p1 = _whale_phrase(1.25, 168.0, 305.0, 146.0, vib_hz=4.0, vib_depth=0.016, seed=0x51C1)
	p2 = _whale_phrase(1.15, 142.0, 202.0, 112.0, vib_hz=3.5, vib_depth=0.012, seed=0x51C2)
	sl.place_note(buf, p1, int(round(0.04 * SR)), gain=0.85)
	sl.place_note(buf, p2, int(round(1.36 * SR)), gain=0.72)
	wet = sl.echo_delay(buf, int(round(0.34 * SR)), feedback=0.40, wet=0.42, loop=False)
	crushed = sl.bitcrush(wet, hold_samples=2, bits=7)
	return sl.normalize_peak(sl.hpf_dc(sl.lpf(crushed, 1850.0), 32.0), 0.84)


def sfx_whale_call_2() -> list[float]:
	"""Pixel-crushed high harmonic whale cry with deep answering drop."""
	n = int(round(2.90 * SR))
	buf = sl.make_silence(n)
	p1 = _whale_phrase(1.35, 330.0, 465.0, 215.0, vib_hz=4.8, vib_depth=0.018, seed=0x62D1)
	p2 = _whale_phrase(1.25, 190.0, 240.0, 108.0, vib_hz=3.2, vib_depth=0.014, seed=0x62D2)
	sl.place_note(buf, p1, int(round(0.05 * SR)), gain=0.80)
	sl.place_note(buf, p2, int(round(1.44 * SR)), gain=0.78)
	wet = sl.echo_delay(buf, int(round(0.38 * SR)), feedback=0.43, wet=0.44, loop=False)
	crushed = sl.bitcrush(wet, hold_samples=2, bits=7)
	return sl.normalize_peak(sl.hpf_dc(sl.lpf(crushed, 2050.0), 32.0), 0.84)


def sfx_whale_call_deep() -> list[float]:
	"""Pixel-crushed abyssal leviathan / Voidwhale bass call."""
	n = int(round(3.25 * SR))
	buf = sl.make_silence(n)
	p1 = _whale_phrase(2.20, 82.0, 124.0, 58.0, vib_hz=2.6, vib_depth=0.015, seed=0x73E1)
	# Metallic deep-water FM sub-overtone under the vocal groan
	sub_fm = sl.fm_bell(lambda _i, t: 62.0 + 28.0 * math.sin(math.pi * min(1.0, t / 2.2)), 1.5, 1.4, int(round(2.2 * SR)), mod_decay=1.4)
	sub_env = sl.adsr(len(sub_fm), attack_s=0.35, decay_s=0.65, sustain=0.45, release_s=0.80)
	sl.place_note(buf, p1, int(round(0.06 * SR)), gain=0.88)
	sl.place_note(buf, sl.apply_env(sub_fm, sub_env), int(round(0.10 * SR)), gain=0.32)
	wet = sl.echo_delay(buf, int(round(0.46 * SR)), feedback=0.45, wet=0.45, loop=False)
	crushed = sl.bitcrush(wet, hold_samples=3, bits=7)
	return sl.normalize_peak(sl.hpf_dc(sl.lpf(crushed, 1400.0), 26.0), 0.85)


def sfx_ocean_bed() -> list[float]:
	"""8.0 s seamless loop: pixel-crushed oceanic hydrophone wash, rumble, and micro-bubbles."""
	dur_s = 8.0
	n = int(round(dur_s * SR))  # 176400 (divisible by 3)
	fade = int(round(0.45 * SR))
	tau = 2.0 * math.pi

	# Slow deep-water rumble + swelling hydrophone surf (wrapped seamlessly)
	rumble_raw = sl.lfsr_noise(n + fade, rate_hz=1750.0, mode_short=False, seed=0x8A11)
	rumble = sl.lpf(sl.loop_wrap_crossfade(rumble_raw, n, fade), 185.0, loop=True)

	surf_raw = sl.lfsr_noise(n + fade, rate_hz=4400.0, mode_short=False, seed=0x3F27)
	surf_wrap = sl.loop_wrap_crossfade(surf_raw, n, fade)
	# Exact integer cycles (2 and 3 cycles over 8 s) for seamless ocean swell breathing
	surf = [
		surf_wrap[i] * (0.58 + 0.28 * math.sin(tau * 0.25 * (i / SR)) + 0.14 * math.sin(tau * 0.375 * (i / SR) + 1.1))
		for i in range(n)
	]
	surf = sl.lpf(surf, 720.0, loop=True)

	# Submerged pressure harmonic drone (45 Hz = 360 cycles, 67.5 Hz = 540 cycles)
	d1 = sl.sine_osc(45.0, n)
	d2 = sl.sine_osc(67.5, n)
	drone = [
		(0.65 * d1[i] + 0.35 * d2[i]) * (0.65 + 0.35 * math.sin(tau * 0.125 * (i / SR)))
		for i in range(n)
	]

	# Sparse quantized underwater micro-bubbles scattered around the 8 s loop
	bubbles = sl.make_silence(n)
	rng = sl.seeded_rng(0xB0BB1E)
	for _ in range(16):
		start = rng.randrange(0, n)
		bdur = rng.uniform(0.045, 0.080)
		bn = int(round(bdur * SR))
		f_lo = rng.uniform(290.0, 560.0)
		f_hi = f_lo * rng.uniform(1.7, 2.3)
		pop = sl.sine_osc(lambda _i, t, a=f_lo, b=f_hi, d=bdur: a + (b - a) * (t / d), bn)
		be = sl.adsr(bn, attack_s=0.004, decay_s=bdur * 0.65, sustain=0.0, release_s=bdur * 0.25)
		sl.place_note(bubbles, sl.apply_env(pop, be), start, gain=rng.uniform(0.16, 0.30), loop=True)
	bubbles = sl.echo_delay(bubbles, int(round(0.16 * SR)), feedback=0.25, wet=0.28, loop=True)

	mixed = sl.mix_tracks(
		[(rumble, 0.72), (surf, 0.68), (drone, 0.20), (bubbles, 0.42)],
		target_len=n,
		loop=True,
	)
	crushed = sl.bitcrush(mixed, hold_samples=3, bits=7)
	cleaned = sl.hpf_dc(sl.lpf(crushed, 1450.0, loop=True), 24.0, loop=True)
	return sl.normalize_peak(cleaned, 0.78)


def sfx_ocean_bubbles() -> list[float]:
	"""Pixel-crushed cluster of rising oceanic bubbles."""
	n = int(round(0.88 * SR))
	buf = sl.make_silence(n)
	specs = [
		(0.00, 240.0, 580.0, 0.08, 0.48),
		(0.09, 320.0, 740.0, 0.09, 0.62),
		(0.17, 290.0, 680.0, 0.07, 0.50),
		(0.28, 410.0, 920.0, 0.09, 0.72),
		(0.39, 360.0, 840.0, 0.08, 0.58),
		(0.50, 480.0, 1120.0, 0.08, 0.68),
		(0.60, 540.0, 1240.0, 0.07, 0.54),
	]
	for start_s, f0, f1, dur_s, gain in specs:
		ln = int(round(dur_s * SR))
		w = sl.sine_osc(lambda _i, t, a=f0, b=f1, d=dur_s: a + (b - a) * (1.0 - math.exp(-3.2 * t / d)), ln)
		e = sl.adsr(ln, attack_s=0.003, decay_s=dur_s * 0.65, sustain=0.0, release_s=dur_s * 0.25)
		sl.place_note(buf, sl.apply_env(w, e), int(round(start_s * SR)), gain=gain)
	fizz = sl.lfsr_noise(n, rate_hz=4800.0, mode_short=False, seed=0xB1B2)
	fe = sl.adsr(n, attack_s=0.04, decay_s=0.35, sustain=0.15, release_s=0.30)
	sl.place_note(buf, sl.lpf(sl.apply_env(fizz, fe), 1100.0), 0, gain=0.14)
	wet = sl.echo_delay(buf, int(round(0.13 * SR)), feedback=0.28, wet=0.30, loop=False)
	crushed = sl.bitcrush(wet, hold_samples=2, bits=7)
	return sl.normalize_peak(sl.hpf_dc(sl.lpf(crushed, 2500.0), 36.0), 0.82)


def sfx_ocean_surge() -> list[float]:
	"""Pixel-crushed deep current swell passing the submarine."""
	n = int(round(1.65 * SR))
	surf = sl.lfsr_noise(n, rate_hz=lambda _i, t: 1500.0 + 3800.0 * math.sin(math.pi * min(1.0, t / 1.65)), mode_short=False, seed=0xC441)
	sub = sl.triangle_4bit(lambda _i, t: 46.0 + 24.0 * math.sin(math.pi * min(1.0, t / 1.65)), n)
	es = sl.adsr(n, attack_s=0.45, decay_s=0.35, sustain=0.45, release_s=0.65)
	mix = [0.65 * surf[i] * es[i] + 0.45 * sub[i] * es[i] for i in range(n)]
	wet = sl.echo_delay(sl.lpf(mix, 950.0), int(round(0.18 * SR)), feedback=0.25, wet=0.26, loop=False)
	crushed = sl.bitcrush(wet, hold_samples=3, bits=7)
	return sl.normalize_peak(sl.hpf_dc(sl.lpf(crushed, 1450.0), 26.0), 0.80)


def sfx_hull_creak() -> list[float]:
	"""Pixel-crushed deep-oceanic pressure groan on the hull."""
	n = int(round(1.40 * SR))
	groan = sl.fm_bell(
		lambda _i, t: 88.0 - 22.0 * math.sin(math.pi * min(1.0, t / 1.40)),
		1.37,
		2.1,
		n,
		mod_decay=1.6,
	)
	sub = sl.triangle_4bit(lambda _i, t: 62.0 - 14.0 * (t / 1.40), n)
	tick = sl.lfsr_noise(n, rate_hz=2800.0, mode_short=True, seed=0x7C22)
	eg = sl.adsr(n, attack_s=0.14, decay_s=0.45, sustain=0.42, release_s=0.55)
	et = sl.adsr(n, attack_s=0.002, decay_s=0.05, sustain=0.0, release_s=0.03)
	buf = [0.65 * groan[i] * eg[i] + 0.42 * sub[i] * eg[i] for i in range(n)]
	sl.place_note(buf, [tick[i] * et[i] for i in range(n)], int(round(0.24 * SR)), gain=0.25)
	wet = sl.echo_delay(buf, int(round(0.16 * SR)), feedback=0.30, wet=0.30, loop=False)
	crushed = sl.bitcrush(wet, hold_samples=3, bits=7)
	return sl.normalize_peak(sl.hpf_dc(sl.lpf(crushed, 1300.0), 26.0), 0.82)


def sfx_turbine_hum() -> list[float]:
	"""2.0 s seamless loop: pixel-crushed submarine propulsion turbine hum + blade cavitation."""
	dur_s = 2.0
	n = int(round(dur_s * SR))  # 44100 (divisible by 2 and 3)
	fade = int(round(0.22 * SR))
	tau = 2.0 * math.pi

	# Integer-cycle motor harmonics (64 Hz = 128 cyc, 128 Hz = 256 cyc, 192 Hz = 384 cyc)
	m_fund = sl.triangle_4bit(64.0, n)
	m_oct = sl.sine_osc(128.0, n)
	m_whine = sl.pulse_osc(192.0, n, duty=0.25)
	# 16 Hz propeller blade chop (32 exact cycles in 2 s)
	motor = [
		(0.58 * m_fund[i] + 0.32 * m_oct[i] + 0.14 * m_whine[i])
		* (0.76 + 0.24 * math.sin(tau * 16.0 * (i / SR)))
		for i in range(n)
	]

	# Seamless cavitation water rush behind the blades
	cav_raw = sl.lfsr_noise(n + fade, rate_hz=3600.0, mode_short=False, seed=0x2D49)
	cav_wrap = sl.loop_wrap_crossfade(cav_raw, n, fade)
	cav = sl.lpf(
		[cav_wrap[i] * (0.80 + 0.20 * math.sin(tau * 16.0 * (i / SR))) for i in range(n)],
		820.0,
		loop=True,
	)

	mixed = sl.mix_tracks([(motor, 0.72), (cav, 0.36)], target_len=n, loop=True)
	crushed = sl.bitcrush(mixed, hold_samples=2, bits=8)
	cleaned = sl.hpf_dc(sl.lpf(crushed, 1350.0, loop=True), 25.0, loop=True)
	return sl.normalize_peak(cleaned, 0.80)


def sfx_turbine_boost() -> list[float]:
	"""2.0 s seamless loop: high-RPM pixel-crushed boost / plunge cavitation turbine roar."""
	dur_s = 2.0
	n = int(round(dur_s * SR))  # 44100
	fade = int(round(0.22 * SR))
	tau = 2.0 * math.pi

	# Higher-RPM integer-cycle harmonics (112 Hz = 224 cyc, 224 Hz = 448 cyc, 336 Hz = 672 cyc)
	t1 = sl.triangle_4bit(112.0, n)
	t2 = sl.pulse_osc(224.0, n, duty=0.25)
	t3 = sl.sine_osc(336.0, n)
	# 24 Hz rapid impeller pulse (48 exact cycles)
	rotor = [
		(0.50 * t1[i] + 0.34 * t2[i] + 0.22 * t3[i])
		* (0.72 + 0.28 * math.sin(tau * 24.0 * (i / SR)))
		for i in range(n)
	]

	# Heavy crushed cavitation wake
	wake_raw = sl.lfsr_noise(n + fade, rate_hz=7200.0, mode_short=False, seed=0x9B17)
	wake_wrap = sl.loop_wrap_crossfade(wake_raw, n, fade)
	wake = sl.lpf(
		[wake_wrap[i] * (0.78 + 0.22 * math.sin(tau * 24.0 * (i / SR))) for i in range(n)],
		1950.0,
		loop=True,
	)

	mixed = sl.mix_tracks([(rotor, 0.62), (wake, 0.56)], target_len=n, loop=True)
	crushed = sl.bitcrush(mixed, hold_samples=2, bits=7)
	cleaned = sl.hpf_dc(sl.lpf(crushed, 2200.0, loop=True), 28.0, loop=True)
	return sl.normalize_peak(cleaned, 0.84)


def sfx_sonic_pulse() -> list[float]:
	"""Pixel-crushed radial AoE sonic concussive shockwave."""
	n = int(round(0.42 * SR))
	thump = sl.triangle_4bit(lambda _i, t: 54.0 + 185.0 * math.exp(-16.0 * t), n)
	ring = sl.fm_bell(lambda _i, t: 380.0 - 210.0 * (t / 0.42), 1.5, 2.4, n, mod_decay=5.5)
	shimmer = sl.pulse_osc(lambda _i, t: 620.0 * math.exp(-3.8 * t), n, duty=0.125)
	burst = sl.lfsr_noise(n, rate_hz=lambda _i, t: 8200.0 * math.exp(-6.0 * t), mode_short=True, seed=0x4E81)
	et = sl.adsr(n, attack_s=0.002, decay_s=0.18, sustain=0.04, release_s=0.14)
	er = sl.adsr(n, attack_s=0.004, decay_s=0.22, sustain=0.10, release_s=0.16)
	eb = sl.adsr(n, attack_s=0.001, decay_s=0.07, sustain=0.0, release_s=0.04)
	mix = [
		0.72 * thump[i] * et[i] + 0.58 * ring[i] * er[i] + 0.26 * shimmer[i] * er[i] + 0.34 * burst[i] * eb[i]
		for i in range(n)
	]
	wet = sl.echo_delay(mix, int(round(0.11 * SR)), feedback=0.26, wet=0.26, loop=False)
	crushed = sl.bitcrush(wet, hold_samples=2, bits=7)
	return sl.normalize_peak(sl.hpf_dc(sl.lpf(crushed, 2800.0), 28.0), 0.86)


def sfx_artifact_enter() -> list[float]:
	"""Deep fractal resonance portal chord for entering an Artifact Dive."""
	n = int(round(1.15 * SR))
	buf = sl.make_silence(n)
	# Sub-bass portal fold sweep
	sub = sl.triangle_4bit(lambda _i, t: 48.0 + 52.0 * math.sin(math.pi * min(1.0, t / 1.15)), n)
	esub = sl.adsr(n, attack_s=0.08, decay_s=0.40, sustain=0.45, release_s=0.45)
	sl.place_note(buf, sl.apply_env(sub, esub), 0, gain=0.68)

	# Staggered fractal resonance chord (D3, A3, E4, F4, C5, G5)
	chord = [
		("D3", 0.00, 0.95), ("A3", 0.045, 0.92), ("E4", 0.09, 0.88),
		("F4", 0.135, 0.85), ("C5", 0.18, 0.80), ("G5", 0.225, 0.78),
	]
	for name, start_s, dur_s in chord:
		ln = int(round(dur_s * SR))
		hz = sl.note_to_hz(name)
		p = sl.pulse_osc(lambda _i, t, f=hz: f * (1.0 + 0.008 * math.sin(2.0 * math.pi * 4.5 * t)), ln, duty=0.25)
		b = sl.fm_bell(hz, 1.5, 1.7, ln, mod_decay=2.8)
		e = sl.adsr(ln, attack_s=0.05, decay_s=dur_s * 0.38, sustain=0.35, release_s=dur_s * 0.42)
		sl.place_note(buf, [0.38 * p[i] * e[i] + 0.56 * b[i] * e[i] for i in range(ln)], int(round(start_s * SR)), gain=0.34)

	breath = sl.lpf(sl.lfsr_noise(n, rate_hz=3600.0, mode_short=False, seed=0xA471), 1250.0)
	eb = sl.adsr(n, attack_s=0.10, decay_s=0.45, sustain=0.15, release_s=0.40)
	sl.place_note(buf, sl.apply_env(breath, eb), 0, gain=0.18)

	wet = sl.echo_delay(buf, int(round(0.15 * SR)), feedback=0.34, wet=0.34, loop=False)
	crushed = sl.bitcrush(wet, hold_samples=2, bits=8)
	return sl.normalize_peak(sl.hpf_dc(sl.lpf(crushed, 2600.0), 24.0), 0.85)


def sfx_jump_gate() -> list[float]:
	"""Shimmering ascending warp-out cadence for Jump Gate stratum traversal."""
	n = int(round(0.95 * SR))
	buf = sl.make_silence(n)
	# Slipstream warp pitch sweep
	warp = sl.sine_osc(lambda _i, t: 185.0 * (2.0 ** (2.5 * min(1.0, t / 0.85))), n)
	ew = sl.adsr(n, attack_s=0.03, decay_s=0.35, sustain=0.30, release_s=0.35)
	sl.place_note(buf, sl.apply_env(warp, ew), 0, gain=0.38)

	hiss = sl.lfsr_noise(n, rate_hz=lambda _i, t: 2200.0 + 7600.0 * min(1.0, t / 0.75), mode_short=False, seed=0x5A7E)
	eh = sl.adsr(n, attack_s=0.05, decay_s=0.35, sustain=0.20, release_s=0.32)
	sl.place_note(buf, sl.lpf(sl.apply_env(hiss, eh), 2600.0), 0, gain=0.22)

	# Shimmering ascending warp cadence
	cadence = [
		("D4", 0.00, 0.22), ("A4", 0.06, 0.24), ("D5", 0.12, 0.26),
		("F#5", 0.18, 0.28), ("A5", 0.24, 0.30), ("D6", 0.30, 0.34), ("A6", 0.36, 0.52),
	]
	for name, start_s, dur_s in cadence:
		ln = int(round(dur_s * SR))
		hz = sl.note_to_hz(name)
		p = sl.pulse_osc(hz, ln, duty=0.125)
		b = sl.fm_bell(hz, 2.0, 1.5, ln, mod_decay=4.2)
		e = sl.adsr(ln, attack_s=0.004, decay_s=dur_s * 0.48, sustain=0.24, release_s=dur_s * 0.38)
		sl.place_note(buf, [0.42 * p[i] * e[i] + 0.58 * b[i] * e[i] for i in range(ln)], int(round(start_s * SR)), gain=0.45)

	wet = sl.echo_delay(buf, int(round(0.095 * SR)), feedback=0.30, wet=0.30, loop=False)
	crushed = sl.bitcrush(wet, hold_samples=2, bits=8)
	return sl.normalize_peak(sl.hpf_dc(sl.lpf(crushed, 3700.0), 28.0), 0.86)


def sfx_restore_beacon() -> list[float]:
	"""Warm temporal anchor bell chime for Restore Beacons."""
	n = int(round(1.05 * SR))
	buf = sl.make_silence(n)
	# Warm triangle anchor root
	anchor = sl.triangle_4bit(sl.note_to_hz("F3"), n)
	ea = sl.adsr(n, attack_s=0.025, decay_s=0.35, sustain=0.35, release_s=0.45)
	sl.place_note(buf, sl.apply_env(anchor, ea), 0, gain=0.46)

	# Warm golden bell triad + resolving fifth
	bells = [("F4", 0.00, 0.52), ("C5", 0.10, 0.54), ("A5", 0.20, 0.58), ("G5", 0.34, 0.65)]
	for name, start_s, dur_s in bells:
		ln = int(round(dur_s * SR))
		hz = sl.note_to_hz(name)
		b = sl.fm_bell(hz, 2.0, 1.1, ln, mod_decay=3.2)
		p = sl.pulse_osc(hz, ln, duty=0.50)
		e = sl.adsr(ln, attack_s=0.008, decay_s=dur_s * 0.45, sustain=0.25, release_s=dur_s * 0.42)
		sl.place_note(buf, [0.68 * b[i] * e[i] + 0.26 * p[i] * e[i] for i in range(ln)], int(round(start_s * SR)), gain=0.48)

	wet = sl.echo_delay(buf, int(round(0.14 * SR)), feedback=0.32, wet=0.30, loop=False)
	crushed = sl.bitcrush(wet, hold_samples=2, bits=8)
	return sl.normalize_peak(sl.hpf_dc(sl.lpf(crushed, 2800.0), 24.0), 0.85)


def sfx_substation_hum() -> list[float]:
	"""Soft low-tech dock pulse for Artifact Substations."""
	dur_s = 1.15
	n = int(round(dur_s * SR))
	tau = 2.0 * math.pi
	t_fund = sl.triangle_4bit(58.0, n)
	p_oct = sl.pulse_osc(116.0, n, duty=0.50)
	s_harm = sl.sine_osc(174.0, n)
	env = sl.adsr(n, attack_s=0.14, decay_s=0.30, sustain=0.65, release_s=0.42)
	buf = [
		(0.56 * t_fund[i] + 0.26 * p_oct[i] + 0.22 * s_harm[i])
		* (0.58 + 0.42 * math.sin(tau * 3.5 * (i / SR)))
		* env[i]
		for i in range(n)
	]
	# Soft low-tech telemetry dock pulses
	for note, start_s in [("A3", 0.14), ("E4", 0.42), ("A3", 0.70)]:
		ln = int(round(0.24 * SR))
		bell = sl.fm_bell(sl.note_to_hz(note), 2.0, 0.8, ln, mod_decay=6.0)
		eb = sl.adsr(ln, attack_s=0.015, decay_s=0.12, sustain=0.10, release_s=0.10)
		sl.place_note(buf, sl.apply_env(bell, eb), int(round(start_s * SR)), gain=0.28)

	crushed = sl.bitcrush(buf, hold_samples=2, bits=8)
	return sl.normalize_peak(sl.hpf_dc(sl.lpf(crushed, 1150.0), 24.0), 0.78)


def sfx_boss_roar() -> list[float]:
	"""Pixel-crushed sub-bass fractal Depth Warden / Seed roar."""
	n = int(round(1.45 * SR))
	tau = 2.0 * math.pi
	sub = sl.triangle_4bit(
		lambda _i, t: 74.0 + 38.0 * math.sin(math.pi * min(1.0, t / 0.85)) - 32.0 * min(1.0, t / 1.45),
		n,
	)
	fm_growl = sl.fm_bell(
		lambda _i, t: (92.0 - 44.0 * min(1.0, t / 1.45)) * (1.0 + 0.055 * math.sin(tau * 6.5 * t)),
		1.414,
		3.4,
		n,
		mod_decay=1.1,
	)
	tritone_a = sl.pulse_osc(lambda _i, t: 92.5 * (1.0 - 0.28 * min(1.0, t / 1.45)), n, duty=0.25)
	tritone_b = sl.pulse_osc(lambda _i, t: 130.8 * (1.0 - 0.30 * min(1.0, t / 1.45)), n, duty=0.25)
	rumble = sl.lfsr_noise(n, rate_hz=lambda _i, t: 3800.0 * math.exp(-1.1 * t) + 600.0, mode_short=False, seed=0xB055)

	es = sl.adsr(n, attack_s=0.04, decay_s=0.45, sustain=0.55, release_s=0.55)
	ef = sl.adsr(n, attack_s=0.06, decay_s=0.50, sustain=0.48, release_s=0.52)
	er = sl.adsr(n, attack_s=0.03, decay_s=0.42, sustain=0.35, release_s=0.50)

	mix = [
		0.72 * sub[i] * es[i]
		+ 0.62 * fm_growl[i] * ef[i]
		+ 0.28 * (tritone_a[i] + tritone_b[i]) * ef[i]
		+ 0.34 * rumble[i] * er[i]
		for i in range(n)
	]
	wet = sl.echo_delay(mix, int(round(0.17 * SR)), feedback=0.32, wet=0.28, loop=False)
	crushed = sl.bitcrush(wet, hold_samples=3, bits=7)
	return sl.normalize_peak(sl.hpf_dc(sl.lpf(crushed, 1650.0), 22.0), 0.87)


def sfx_lore_chime() -> list[float]:
	"""Crystalline data archive unlock triad."""
	n = int(round(0.92 * SR))
	buf = sl.make_silence(n)
	triad = [("E5", 0.00, 0.34), ("B5", 0.08, 0.36), ("F#6", 0.16, 0.40), ("E6", 0.24, 0.62)]
	for name, start_s, dur_s in triad:
		ln = int(round(dur_s * SR))
		hz = sl.note_to_hz(name)
		b = sl.fm_bell(hz, 2.0, 1.5, ln, mod_decay=4.5)
		p = sl.pulse_osc(hz, ln, duty=0.125)
		e = sl.adsr(ln, attack_s=0.003, decay_s=dur_s * 0.45, sustain=0.24, release_s=dur_s * 0.42)
		sl.place_note(buf, [0.68 * b[i] * e[i] + 0.32 * p[i] * e[i] for i in range(ln)], int(round(start_s * SR)), gain=0.52)

	wet = sl.echo_delay(buf, int(round(0.10 * SR)), feedback=0.28, wet=0.28, loop=False)
	crushed = sl.bitcrush(wet, hold_samples=2, bits=8)
	return sl.normalize_peak(sl.hpf_dc(sl.lpf(crushed, 4000.0), 30.0), 0.85)


def sfx_mastery_ding() -> list[float]:
	"""Crisp ascending arpeggio on skill/mastery rank up."""
	n = int(round(0.78 * SR))
	buf = sl.make_silence(n)
	arp = [
		("D5", 0.00, 0.14), ("F#5", 0.055, 0.14), ("A5", 0.11, 0.16),
		("D6", 0.165, 0.18), ("F#6", 0.22, 0.20), ("A6", 0.275, 0.46),
	]
	for name, start_s, dur_s in arp:
		ln = int(round(dur_s * SR))
		hz = sl.note_to_hz(name)
		p = sl.pulse_osc(hz, ln, duty=0.25)
		b = sl.fm_bell(hz, 2.0, 1.3, ln, mod_decay=5.0)
		e = sl.adsr(ln, attack_s=0.002, decay_s=dur_s * 0.45, sustain=0.25, release_s=dur_s * 0.38)
		sl.place_note(buf, [0.54 * p[i] * e[i] + 0.50 * b[i] * e[i] for i in range(ln)], int(round(start_s * SR)), gain=0.54)

	wet = sl.echo_delay(buf, int(round(0.085 * SR)), feedback=0.22, wet=0.22, loop=False)
	crushed = sl.bitcrush(wet, hold_samples=2, bits=8)
	return sl.normalize_peak(sl.hpf_dc(sl.lpf(crushed, 4100.0), 30.0), 0.86)


def sfx_mindvirus_alert() -> list[float]:
	"""Harsh glitchy warning sweep for Mindvirus infection / breach alerts."""
	n = int(round(0.68 * SR))
	# Stepped dissonant glitch pulse + sweeping tritone alert
	glitch = sl.pulse_osc(
		lambda _i, t: (1174.7 if int(t * 38.0) % 3 == 0 else (830.6 if int(t * 38.0) % 3 == 1 else 1568.0))
		* (1.0 - 0.18 * (t / 0.68)),
		n,
		duty=0.125,
	)
	siren = sl.pulse_osc(
		lambda _i, t: 340.0 + 1140.0 * math.sin(math.pi * min(1.0, t / 0.52)),
		n,
		duty=0.25,
	)
	eg = sl.adsr(n, attack_s=0.002, decay_s=0.22, sustain=0.45, release_s=0.18)
	buf = [0.62 * glitch[i] * eg[i] + 0.42 * siren[i] * eg[i] for i in range(n)]

	# Three sharp short-mode LFSR static warning bursts
	for start_s in (0.00, 0.21, 0.42):
		ln = int(round(0.085 * SR))
		st = sl.lfsr_noise(ln, rate_hz=9600.0, mode_short=True, seed=0xD15E + int(start_s * 100))
		est = sl.adsr(ln, attack_s=0.001, decay_s=0.055, sustain=0.0, release_s=0.025)
		sl.place_note(buf, sl.apply_env(st, est), int(round(start_s * SR)), gain=0.48)

	crushed = sl.bitcrush(buf, hold_samples=3, bits=6)
	return sl.normalize_peak(sl.hpf_dc(sl.lpf(crushed, 3400.0), 32.0), 0.86)


def sfx_singularity_warp() -> list[float]:
	"""Ascending phase-shift harmonic sweep for Singularity Warp / deep fold transition."""
	n = int(round(0.90 * SR))
	buf = sl.make_silence(n)
	tau = 2.0 * math.pi

	# Dual phase-shifted harmonic sweep rising cleanly across 2.5 octaves
	sweep_a = sl.sine_osc(lambda _i, t: 130.0 * (2.0 ** (2.6 * min(1.0, t / 0.84))), n)
	sweep_b = sl.fm_bell(
		lambda _i, t: 260.0 * (2.0 ** (2.5 * min(1.0, t / 0.84))) * (1.0 + 0.025 * math.sin(tau * 11.0 * t)),
		1.5,
		2.2,
		n,
		mod_decay=1.8,
	)
	es = sl.adsr(n, attack_s=0.02, decay_s=0.35, sustain=0.45, release_s=0.28)
	sl.place_note(buf, [(0.42 * sweep_a[i] + 0.48 * sweep_b[i]) * es[i] for i in range(n)], 0, gain=0.65)

	# Ascending phase-locked crystalline harmonic ladder
	ladder = [
		("D4", 0.00, 0.22), ("A4", 0.06, 0.22), ("E5", 0.12, 0.24),
		("B5", 0.18, 0.26), ("F#6", 0.24, 0.30), ("D6", 0.32, 0.50),
	]
	for name, start_s, dur_s in ladder:
		ln = int(round(dur_s * SR))
		hz = sl.note_to_hz(name)
		p = sl.pulse_osc(hz, ln, duty=0.125)
		b = sl.fm_bell(hz, 2.0, 1.6, ln, mod_decay=3.6)
		e = sl.adsr(ln, attack_s=0.004, decay_s=dur_s * 0.45, sustain=0.25, release_s=dur_s * 0.38)
		sl.place_note(buf, [(0.44 * p[i] + 0.56 * b[i]) * e[i] for i in range(ln)], int(round(start_s * SR)), gain=0.42)

	# Upward slipstream noise shimmer
	shimmer = sl.lfsr_noise(n, rate_hz=lambda _i, t: 2000.0 + 8200.0 * min(1.0, t / 0.78), mode_short=False, seed=0x9A4D)
	eh = sl.adsr(n, attack_s=0.04, decay_s=0.32, sustain=0.18, release_s=0.30)
	sl.place_note(buf, sl.lpf(sl.apply_env(shimmer, eh), 3200.0), 0, gain=0.20)

	wet = sl.echo_delay(buf, int(round(0.085 * SR)), feedback=0.28, wet=0.28, loop=False)
	crushed = sl.bitcrush(wet, hold_samples=2, bits=8)
	return sl.normalize_peak(sl.hpf_dc(sl.lpf(crushed, 3800.0), 28.0), 0.86)


def sfx_overdrive_burst() -> list[float]:
	"""Punchy thermal/reactor capacitor surge for Overdrive Burst."""
	n = int(round(0.62 * SR))
	tau = 2.0 * math.pi

	# Immediate capacitor discharge sub-punch + surging reactor core tone
	punch = sl.triangle_4bit(lambda _i, t: 48.0 + 190.0 * math.exp(-20.0 * t), n)
	ep = sl.adsr(n, attack_s=0.001, decay_s=0.14, sustain=0.08, release_s=0.12)

	surge = sl.pulse_osc(
		lambda _i, t: (105.0 + 360.0 * (1.0 - math.exp(-5.5 * t))) * (1.0 + 0.04 * math.sin(tau * 32.0 * t)),
		n,
		duty=0.25,
	)
	crunch = sl.fm_bell(lambda _i, t: 165.0 + 290.0 * min(1.0, t / 0.35), 1.5, 3.6, n, mod_decay=3.2)
	es = sl.adsr(n, attack_s=0.004, decay_s=0.24, sustain=0.32, release_s=0.22)

	plasma = sl.lfsr_noise(n, rate_hz=lambda _i, t: 9400.0 * math.exp(-3.4 * t) + 1400.0, mode_short=True, seed=0xC0DE)
	epl = sl.adsr(n, attack_s=0.002, decay_s=0.18, sustain=0.12, release_s=0.16)

	mix = [
		0.72 * punch[i] * ep[i]
		+ 0.48 * surge[i] * es[i]
		+ 0.44 * crunch[i] * es[i]
		+ 0.36 * plasma[i] * epl[i]
		for i in range(n)
	]
	wet = sl.echo_delay(mix, int(round(0.065 * SR)), feedback=0.22, wet=0.20, loop=False)
	crushed = sl.bitcrush(wet, hold_samples=2, bits=7)
	return sl.normalize_peak(sl.hpf_dc(sl.lpf(crushed, 3300.0), 26.0), 0.87)


def main() -> int:
	root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
	music_dir = os.path.join(root, "audio", "music")
	sfx_dir = os.path.join(root, "audio", "sfx")

	music_specs = [
		("sunlit_lattice.wav", build_sunlit_lattice),
		("primus_dock.wav", build_primus_dock),
		("cantor_drop.wav", build_cantor_drop),
		("descent_rush.wav", build_descent_rush),
		("seed_boss.wav", build_seed_boss),
		("aleph_null.wav", build_aleph_null),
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
		("trench_dive.wav", sfx_trench_dive),
		("up_current.wav", sfx_up_current),
		("laser_pulse.wav", sfx_laser_pulse),
		("crystal_drop.wav", sfx_crystal_drop),
		("whale_call_1.wav", sfx_whale_call_1),
		("whale_call_2.wav", sfx_whale_call_2),
		("whale_call_deep.wav", sfx_whale_call_deep),
		("ocean_bed.wav", sfx_ocean_bed),
		("ocean_bubbles.wav", sfx_ocean_bubbles),
		("ocean_surge.wav", sfx_ocean_surge),
		("hull_creak.wav", sfx_hull_creak),
		("turbine_hum.wav", sfx_turbine_hum),
		("turbine_boost.wav", sfx_turbine_boost),
		("sonic_pulse.wav", sfx_sonic_pulse),
		("artifact_enter.wav", sfx_artifact_enter),
		("jump_gate.wav", sfx_jump_gate),
		("restore_beacon.wav", sfx_restore_beacon),
		("substation_hum.wav", sfx_substation_hum),
		("boss_roar.wav", sfx_boss_roar),
		("lore_chime.wav", sfx_lore_chime),
		("mastery_ding.wav", sfx_mastery_ding),
		("mindvirus_alert.wav", sfx_mindvirus_alert),
		("singularity_warp.wav", sfx_singularity_warp),
		("overdrive_burst.wav", sfx_overdrive_burst),
	]

	print("=== Fractal Diver Audio Verification Report ===")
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
