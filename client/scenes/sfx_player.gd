class_name SfxPlayer
extends Node

const SFX_RATE := 22050
const MUSIC_RATE := 16000

var muted: bool = true
var music_enabled: bool = true
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_idx: int = 0
var _music_player: AudioStreamPlayer
var _music_stream: AudioStreamWAV

func _ready() -> void:
	for i in range(6):
		var p := AudioStreamPlayer.new()
		p.volume_db = -10.0
		add_child(p)
		_players.append(p)

	_music_player = AudioStreamPlayer.new()
	_music_player.volume_db = -16.0
	add_child(_music_player)

	# Soft wooden / marimba / kalimba UI & strategy cues + filtered percussive impacts
	_streams["tap"] = _make_marimba_chime([587.33], 0.0, 0.055, 0.12, 0.36)
	_streams["move"] = _make_soft_thud(155.0, 108.0, 0.085, 0.16, 0.42)
	_streams["attack"] = _make_soft_thud(145.0, 74.0, 0.14, 0.30, 0.56)
	_streams["ranged"] = _make_soft_thud(380.0, 210.0, 0.13, 0.22, 0.46)
	_streams["harvest"] = _make_marimba_chime([523.25, 659.25], 0.055, 0.14, 0.22, 0.48)
	_streams["build"] = _make_soft_thud(190.0, 128.0, 0.14, 0.24, 0.48)
	_streams["tech"] = _make_marimba_chime([392.0, 493.88, 587.33, 783.99], 0.055, 0.22, 0.26, 0.46)
	_streams["upgrade"] = _make_marimba_chime([349.23, 440.0, 523.25], 0.050, 0.18, 0.24, 0.48)
	_streams["diplomacy"] = _make_marimba_chime([293.66, 392.0, 440.0], 0.060, 0.22, 0.28, 0.44)
	_streams["turn_start"] = _make_marimba_chime([392.0, 523.25], 0.065, 0.18, 0.22, 0.42)
	_streams["level_up"] = _make_marimba_chime([392.0, 493.88, 587.33, 783.99], 0.060, 0.28, 0.28, 0.50)
	_streams["capture"] = _make_marimba_chime([329.63, 440.0, 523.25, 659.25], 0.055, 0.26, 0.26, 0.50)
	_streams["victory"] = _make_marimba_chime([392.0, 493.88, 587.33, 783.99, 987.77], 0.075, 0.42, 0.30, 0.52)

	_sync_music()

func has_sfx(key: String) -> bool:
	return _streams.has(key)

func has_music() -> bool:
	if _music_stream == null:
		_music_stream = _make_ambient_music()
	return _music_stream != null and _music_stream.data.size() > 0

func set_muted(is_muted: bool) -> void:
	muted = is_muted
	_sync_music()

func set_music_enabled(enabled: bool) -> void:
	music_enabled = enabled
	_sync_music()

func pause_audio() -> void:
	if _music_player != null and _music_player.playing:
		_music_player.stop()

func resume_audio() -> void:
	_sync_music()

func _sync_music() -> void:
	if _music_player == null:
		return
	if not muted and music_enabled:
		if _music_stream == null:
			_music_stream = _make_ambient_music()
		if _music_player.stream != _music_stream:
			_music_player.stream = _music_stream
		if not _music_player.playing:
			_music_player.play()
	else:
		if _music_player.playing:
			_music_player.stop()

func play(key: String) -> void:
	if muted or not _streams.has(key) or _players.is_empty():
		return
	var p := _players[_next_idx]
	_next_idx = (_next_idx + 1) % _players.size()
	p.stream = _streams[key]
	p.play()

func _make_marimba_chime(notes: Array, step_sec: float, tail_sec: float, warmth: float = 0.25, gain: float = 0.5) -> AudioStreamWAV:
	var total_sec := maxf(0.05, float(maxi(0, notes.size() - 1)) * step_sec + tail_sec)
	var total_samples := int(total_sec * float(SFX_RATE))
	var mix_buf := PackedFloat32Array()
	mix_buf.resize(total_samples)

	var atk_samples := maxf(1.0, 0.006 * float(SFX_RATE))
	for n_idx: int in range(notes.size()):
		var freq: float = float(notes[n_idx])
		var start_sample := int(float(n_idx) * step_sec * float(SFX_RATE))
		var note_len := total_samples - start_sample
		if note_len <= 0:
			continue
		var d1 := TAU * freq / float(SFX_RATE)
		var d2 := d1 * 2.0
		var d3 := d1 * 3.0
		var decay_rate := 5.5 / maxf(0.05, tail_sec)
		for j: int in range(note_len):
			var idx := start_sample + j
			var t_sec := float(j) / float(SFX_RATE)
			var attack := 0.5 - 0.5 * cos(PI * minf(1.0, float(j) / atk_samples))
			var decay := exp(-t_sec * decay_rate)
			var env := attack * decay
			var s := sin(float(j) * d1) * (1.0 - warmth * 0.35)
			s += sin(float(j) * d2) * (warmth * 0.45) * exp(-t_sec * decay_rate * 1.4)
			s += sin(float(j) * d3) * (warmth * 0.18) * exp(-t_sec * decay_rate * 2.8)
			mix_buf[idx] += s * env

	return _finalize_wav(mix_buf, SFX_RATE, 0.38, gain, false)

func _make_soft_thud(f_start: float, f_end: float, dur: float, noise_mix: float = 0.2, gain: float = 0.5) -> AudioStreamWAV:
	var total_samples := maxi(64, int(dur * float(SFX_RATE)))
	var mix_buf := PackedFloat32Array()
	mix_buf.resize(total_samples)
	var rng := RandomNumberGenerator.new()
	rng.seed = 97
	var phase := 0.0
	var lp_noise := 0.0
	var atk_samples := maxf(1.0, 0.005 * float(SFX_RATE))

	for i: int in range(total_samples):
		var t := float(i) / float(total_samples)
		var freq := lerpf(f_start, f_end, minf(1.0, t * 1.35))
		phase += TAU * freq / float(SFX_RATE)
		var atk := 0.5 - 0.5 * cos(PI * minf(1.0, float(i) / atk_samples))
		var decay := exp(-t * 4.2) * (1.0 - t * 0.25)
		var env := atk * decay
		lp_noise += 0.22 * (rng.randf_range(-1.0, 1.0) - lp_noise)
		var body := sin(phase) * (1.0 - noise_mix * 0.3)
		var sample := body + lp_noise * noise_mix * maxf(0.0, 1.0 - t * 3.0)
		mix_buf[i] = sample * env

	return _finalize_wav(mix_buf, SFX_RATE, 0.35, gain, false)

func _make_ambient_music() -> AudioStreamWAV:
	# 16-second gentle 4-chord ambient loop (Cmaj7 -> Am7 -> Fmaj7 -> G6) with soft kalimba notes
	var dur := 16.0
	var total_samples := int(dur * float(MUSIC_RATE))
	var mix_buf := PackedFloat32Array()
	mix_buf.resize(total_samples)

	var chords := [
		[130.81, 196.00, 246.94, 329.63], # Cmaj7
		[110.00, 164.81, 220.00, 261.63], # Am7
		[87.31, 130.81, 174.61, 220.00],  # Fmaj7
		[98.00, 146.83, 196.00, 246.94],  # G6
	]
	var chord_samples := total_samples / 4
	var atk_s := float(MUSIC_RATE) * 0.35
	var rel_s := float(MUSIC_RATE) * 0.45

	for c_idx: int in range(4):
		var c_notes: Array = chords[c_idx]
		var base_idx := c_idx * chord_samples
		var d0 := TAU * float(c_notes[0]) / float(MUSIC_RATE)
		var d1 := TAU * float(c_notes[1]) / float(MUSIC_RATE)
		var d2 := TAU * float(c_notes[2]) / float(MUSIC_RATE)
		var d3 := TAU * float(c_notes[3]) / float(MUSIC_RATE)
		for j: int in range(chord_samples):
			var idx := base_idx + j
			var fade_in := minf(1.0, float(j) / atk_s)
			var fade_out := minf(1.0, float(chord_samples - j) / rel_s)
			var pad_env := 0.5 - 0.5 * cos(PI * minf(fade_in, fade_out))
			var breath := 0.85 + 0.15 * sin(TAU * float(idx) / (float(MUSIC_RATE) * 8.0))
			var pad := sin(float(j) * d0) * 0.34 + sin(float(j) * d1) * 0.25 + sin(float(j) * d2) * 0.20 + sin(float(j) * d3) * 0.16
			mix_buf[idx] += pad * pad_env * breath * 0.42

	# Sparse pentatonic kalimba notes gently spaced every 1.0s
	var plucks := [
		[0.5, 523.25], [2.0, 392.00], [4.5, 440.00], [6.0, 523.25],
		[8.5, 349.23], [10.0, 440.00], [12.5, 392.00], [14.0, 493.88],
	]
	var p_atk := maxf(1.0, 0.015 * float(MUSIC_RATE))
	var p_len := int(1.8 * float(MUSIC_RATE))
	for pk: Array in plucks:
		var start_i := int(float(pk[0]) * float(MUSIC_RATE))
		var freq: float = float(pk[1])
		var d1 := TAU * freq / float(MUSIC_RATE)
		var d2 := d1 * 2.0
		for j: int in range(p_len):
			var idx := (start_i + j) % total_samples
			var t_s := float(j) / float(MUSIC_RATE)
			var env := minf(1.0, float(j) / p_atk) * exp(-t_s * 3.2)
			var bell := sin(float(j) * d1) * 0.82 + sin(float(j) * d2) * 0.18 * exp(-t_s * 5.0)
			mix_buf[idx] += bell * env * 0.26

	# 120ms boundary crossfade so loop seam is completely seamless
	var xf := mini(chord_samples / 2, int(0.12 * float(MUSIC_RATE)))
	for i: int in range(xf):
		var w := float(i) / float(xf)
		var head := mix_buf[i]
		var tail := mix_buf[total_samples - xf + i]
		var avg := head * w + tail * (1.0 - w)
		mix_buf[i] = avg
		mix_buf[total_samples - xf + i] = avg

	return _finalize_wav(mix_buf, MUSIC_RATE, 0.18, 0.46, true)

func _finalize_wav(mix_buf: PackedFloat32Array, rate: int, lp_alpha: float, gain: float, loop: bool) -> AudioStreamWAV:
	var n := mix_buf.size()
	var data := PackedByteArray()
	data.resize(n * 2)
	var lp := 0.0
	for i: int in range(n):
		lp += lp_alpha * (mix_buf[i] - lp)
		var clamped := clampf(lp * gain, -0.95, 0.95)
		var val := clampi(int(clamped * 32767.0), -32767, 32767)
		data.encode_s16(i * 2, val)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = n
	return wav
