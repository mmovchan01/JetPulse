class_name EngineAudioSynth
extends Node

## Real-time procedural AudioStreamGenerator synthesizer driven strictly by JamJarState.
## Zero recorded loops. Gracefully skips playback in headless Dummy audio mode.

const MIX_RATE: float = 22050.0

var volume: float = 0.75

var _player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _active: bool = false
var _phase: float = 0.0
var _noise_lp: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _last_crack_cnt: int = 0
var _last_shatter_cnt: int = 0
var _last_misfire_cnt: int = 0
var _last_overheat_cnt: int = 0
var _crack_env: float = 0.0
var _crack_phase: float = 0.0
var _shatter_env: float = 0.0
var _overheat_env: float = 0.0
var _misfire_env: float = 0.0
var _misfire_is_rich: bool = false


func _ready() -> void:
	_rng.seed = 9001
	if DisplayServer.get_name() == "headless":
		return
	_player = AudioStreamPlayer.new()
	var gen: AudioStreamGenerator = AudioStreamGenerator.new()
	gen.mix_rate = MIX_RATE
	gen.buffer_length = 0.08
	_player.stream = gen
	add_child(_player)
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback
	_active = _playback != null


func _exit_tree() -> void:
	_active = false
	_playback = null
	if _player != null:
		_player.stop()
		_player.stream = null


func reset_counters(s: JamJarState) -> void:
	_last_crack_cnt = s.crack_event_counter
	_last_shatter_cnt = s.shatter_event_counter
	_last_misfire_cnt = s.misfire_event_counter
	_last_overheat_cnt = s.overheat_event_counter


func synthesize(s: JamJarState, time_scale: float, paused: bool) -> void:
	if not _active or _playback == null:
		return

	if s.crack_event_counter > _last_crack_cnt:
		_last_crack_cnt = s.crack_event_counter
		_crack_env = 1.0
		_crack_phase = 0.0
	if s.shatter_event_counter > _last_shatter_cnt:
		_last_shatter_cnt = s.shatter_event_counter
		_shatter_env = 1.0
	if s.overheat_event_counter > _last_overheat_cnt:
		_last_overheat_cnt = s.overheat_event_counter
		_overheat_env = 0.95
	if s.misfire_event_counter > _last_misfire_cnt:
		_last_misfire_cnt = s.misfire_event_counter
		_misfire_env = 0.9
		_misfire_is_rich = s.equivalence_ratio > SimConstants.PHI_RICH_LIMIT

	var frames: int = _playback.get_frames_available()
	if frames <= 0:
		return

	var mute_gain: float = 0.0 if paused else volume
	var slow_pitch: float = clampf(time_scale, 0.25, 1.0)
	if time_scale < 0.05:
		mute_gain *= 0.22

	var freq: float = maxf(s.pulse_freq_hz, 35.0) * slow_pitch
	var running_amp: float = clampf(s.combustion_intensity * 0.85, 0.0, 0.95) if s.running else 0.0
	var is_rich: bool = s.equivalence_ratio > 1.45
	var is_lean: bool = s.equivalence_ratio > 0.05 and s.equivalence_ratio < 0.72
	var spark_on: bool = s.igniter_active and not s.shattered and not s.overheated and s.assembly_complete

	for _i: int in range(frames):
		var out: float = 0.0

		if running_amp > 0.005:
			_phase = fposmod(_phase + TAU * freq / MIX_RATE, TAU)
			var raw_pulse: float = sin(_phase) + 0.55 * sin(_phase * 2.0) + 0.28 * sin(_phase * 3.0)
			if is_rich:
				raw_pulse = 0.95 * sin(_phase) + 0.22 * sin(_phase * 0.5)
			elif is_lean:
				raw_pulse = 0.55 * sin(_phase) + 0.50 * sin(_phase * 3.0) + 0.35 * sin(_phase * 5.0)
			var white: float = _rng.randf_range(-1.0, 1.0)
			var lp_coeff: float = 0.08 if is_rich else (0.34 if is_lean else 0.20)
			_noise_lp = lerpf(_noise_lp, white, lp_coeff)
			var gate: float = 0.45 + 0.55 * maxf(0.0, sin(_phase))
			out += (raw_pulse * 0.24 + _noise_lp * 0.36 * gate) * running_amp

		if spark_on and _rng.randf() < (18.0 / MIX_RATE):
			out += _rng.randf_range(-0.35, 0.35)

		if _misfire_env > 0.001:
			var wn: float = _rng.randf_range(-1.0, 1.0)
			if _misfire_is_rich:
				_noise_lp = lerpf(_noise_lp, wn, 0.06)
				out += _noise_lp * 0.55 * _misfire_env * (0.5 + 0.5 * sin(_phase * 0.7))
			else:
				out += (wn * 0.35 + sin(_phase * 6.0) * 0.15) * _misfire_env
			_misfire_env *= 0.9994

		if _crack_env > 0.001:
			_crack_phase = fposmod(_crack_phase + TAU * 3450.0 / MIX_RATE, TAU)
			out += (sin(_crack_phase) * 0.45 + _rng.randf_range(-0.2, 0.2)) * _crack_env
			_crack_env *= 0.9982

		if _shatter_env > 0.001:
			var sh_n: float = _rng.randf_range(-1.0, 1.0)
			var tinkle: float = sin(_crack_phase * 1.45) * 0.22
			_crack_phase = fposmod(_crack_phase + TAU * 4200.0 / MIX_RATE, TAU)
			out += (sh_n * 0.60 + tinkle) * _shatter_env
			_shatter_env *= 0.9991

		if _overheat_env > 0.001:
			# Hot metal sizzle & low groan when vessel hits softening limit
			var sz: float = _rng.randf_range(-0.4, 0.4)
			out += (sz * 0.45 + sin(_phase * 0.5) * 0.28) * _overheat_env
			_overheat_env *= 0.9995

		out = clampf(out * mute_gain, -0.95, 0.95)
		_playback.push_frame(Vector2(out, out))
