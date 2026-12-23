class_name EngineAudioSynth
extends Node

## Real-time procedural AudioStreamGenerator synthesizer driven strictly by JamJarState.
## Uses a 2-pole resonant Helmholtz formant bandpass filter tuned to pulse_freq_hz
## so aluminum (~250 Hz), steel (~174 Hz), glass (~149 Hz), wide/long necks sound unmistakably distinct.
## Zero recorded loops. Gracefully skips playback in headless Dummy audio mode.

const MIX_RATE: float = 22050.0

var volume: float = 0.75

var _player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _active: bool = false
var _phase: float = 0.0
var _noise_lp: float = 0.0
var _bp_y1: float = 0.0
var _bp_y2: float = 0.0
var _bp_x1: float = 0.0
var _bp_x2: float = 0.0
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
var _last_valve_impact_cnt: int = 0
var _last_valve_broken: bool = false
var _reed_clap_env: float = 0.0
var _reed_snap_env: float = 0.0
var _turb_whine_phase: float = 0.0
var _last_turbine_surge_cnt: int = 0
var _last_turbine_fail_cnt: int = 0
var _surge_bark_env: float = 0.0
var _turb_fail_env: float = 0.0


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
	_bp_y1 = 0.0; _bp_y2 = 0.0; _bp_x1 = 0.0; _bp_x2 = 0.0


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
	var slow_pitch: float = clampf(time_scale, 0.16, 1.0)
	if time_scale < 0.05:
		mute_gain *= 0.28

	# Real physical pitch tracks actual or theoretical Helmholtz pulse frequency
	var base_hz: float = s.pulse_freq_hz if s.pulse_freq_hz > 20.0 else s.theoretical_freq_hz
	var freq: float = clampf(base_hz, 40.0, 420.0) * slow_pitch
	var running_amp: float = clampf(s.combustion_intensity * 0.88, 0.0, 0.96) if s.running else 0.0
	var is_rich: bool = s.equivalence_ratio > 1.45
	var is_lean: bool = s.equivalence_ratio > 0.05 and s.equivalence_ratio < 0.72
	var is_glass: bool = s.vessel_type == JamJarParams.VesselType.GLASS_JAR
	var is_steel: bool = s.vessel_type == JamJarParams.VesselType.STEEL_CAN
	var spark_on: bool = s.igniter_active and not s.shattered and not s.overheated and s.assembly_complete

	# Compute biquad bandpass coefficients tuned directly to the vessel's Helmholtz formant!
	var res_hz: float = clampf(freq * (1.85 if is_glass else (2.35 if is_steel else 2.75)), 90.0, 3200.0)
	var omega: float = TAU * res_hz / MIX_RATE
	var sn: float = sin(omega)
	var cs: float = cos(omega)
	var q: float = 3.2 if is_glass else (2.6 if is_steel else 2.1)
	var alpha: float = sn / (2.0 * q)
	var a0_inv: float = 1.0 / (1.0 + alpha)
	var b0: float = alpha * a0_inv
	var b2: float = -alpha * a0_inv
	var a1: float = (-2.0 * cs) * a0_inv
	var a2: float = (1.0 - alpha) * a0_inv

	for _i: int in range(frames):
		var out: float = 0.0

		if running_amp > 0.005:
			_phase = fposmod(_phase + TAU * freq / MIX_RATE, TAU)
			# Asymmetric pulse wave: sharp combustion pop followed by smooth suction tail
			var p_sin: float = sin(_phase)
			var pop: float = pow(maxf(0.0, p_sin), 2.4) * 1.4 - 0.35 * maxf(0.0, -p_sin)
			var harm2: float = 0.42 * sin(_phase * 2.0)
			var harm3: float = (0.34 if not is_rich else 0.08) * sin(_phase * 3.0)
			var bell: float = (0.14 if is_glass else (0.18 if is_steel else 0.22)) * sin(_phase * (4.0 if is_glass else 5.0)) * maxf(0.0, p_sin)
			var raw_pulse: float = pop + harm2 + harm3 + bell
			if is_rich:
				raw_pulse = 0.90 * sin(_phase) + 0.25 * sin(_phase * 0.5) + 0.14 * pop
			elif is_lean:
				raw_pulse = 0.48 * pop + 0.46 * sin(_phase * 3.0) + 0.32 * sin(_phase * 5.0)

			var white: float = _rng.randf_range(-1.0, 1.0)
			var lp_coeff: float = 0.08 if is_rich else (0.34 if is_lean else 0.20)
			_noise_lp = lerpf(_noise_lp, white, lp_coeff)
			var chuff_gate: float = 0.28 + 0.72 * pow(0.5 + 0.5 * p_sin, 1.8)
			var exc: float = raw_pulse * 0.28 + _noise_lp * 0.52 * chuff_gate

			# Run exhaust excitation through resonant cavity formant filter
			var bp: float = b0 * exc + b2 * _bp_x2 - a1 * _bp_y1 - a2 * _bp_y2
			_bp_x2 = _bp_x1; _bp_x1 = exc
			_bp_y2 = _bp_y1; _bp_y1 = clampf(bp, -2.0, 2.0)

			out += (raw_pulse * 0.18 + bp * 0.48 + _noise_lp * 0.16 * chuff_gate) * running_amp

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
			var sz: float = _rng.randf_range(-0.4, 0.4)
			out += (sz * 0.45 + sin(_phase * 0.5) * 0.28) * _overheat_env
			_overheat_env *= 0.9995

		out = clampf(out * mute_gain, -0.95, 0.95)
		_playback.push_frame(Vector2(out, out))


func reset_utube_counters(s: UTubeState) -> void:
	_last_misfire_cnt = s.misfire_event_counter
	_last_overheat_cnt = s.overheat_event_counter
	_bp_y1 = 0.0; _bp_y2 = 0.0; _bp_x1 = 0.0; _bp_x2 = 0.0


func synthesize_utube(s: UTubeState, time_scale: float, paused: bool) -> void:
	if not _active or _playback == null:
		return

	if s.overheat_event_counter > _last_overheat_cnt:
		_last_overheat_cnt = s.overheat_event_counter
		_overheat_env = 0.95
	if s.misfire_event_counter > _last_misfire_cnt:
		_last_misfire_cnt = s.misfire_event_counter
		_misfire_env = 0.90
		_misfire_is_rich = s.equivalence_ratio > 2.25

	var frames: int = _playback.get_frames_available()
	if frames <= 0:
		return

	var mute_gain: float = 0.0 if paused else volume
	var slow_pitch: float = clampf(time_scale, 0.16, 1.0)
	if time_scale < 0.05:
		mute_gain *= 0.28

	# Deeper hollow organ-pipe roar driven by live half-wave U-tube frequency (f ~ 100-175 Hz!)
	var base_hz: float = s.pulse_freq_hz if s.pulse_freq_hz > 25.0 else s.theoretical_freq_hz
	var freq: float = clampf(base_hz, 40.0, 320.0) * slow_pitch
	var running_amp: float = clampf(s.combustion_intensity * 0.92, 0.0, 1.0) if s.running else 0.0
	var is_rich: bool = s.equivalence_ratio > 1.50
	var spark_on: bool = s.igniter_active and not s.overheated and s.assembly_complete

	# Double-open pipe emphasizes stronger fundamental + resonant 2nd harmonic
	var res_hz: float = clampf(freq * 1.92, 85.0, 2200.0)
	var omega: float = TAU * res_hz / MIX_RATE
	var sn: float = sin(omega)
	var cs: float = cos(omega)
	var alpha: float = sn / (2.0 * 3.1)
	var a0_inv: float = 1.0 / (1.0 + alpha)
	var b0: float = alpha * a0_inv
	var b2: float = -alpha * a0_inv
	var a1: float = (-2.0 * cs) * a0_inv
	var a2: float = (1.0 - alpha) * a0_inv

	for _i: int in range(frames):
		var out: float = 0.0
		if running_amp > 0.005:
			_phase = fposmod(_phase + TAU * freq / MIX_RATE, TAU)
			# Dual open-end organ pulse: deep chesty thump + trailing secondary echo (~pi/4 offset)
			var p1: float = sin(_phase)
			var p2: float = sin(_phase - 0.65)
			var thump: float = pow(maxf(0.0, p1), 1.9) * 1.25 + 0.55 * pow(maxf(0.0, p2), 2.2) - 0.42 * maxf(0.0, -p1)
			var sub_h: float = 0.34 * sin(_phase * 0.5)
			var harm2: float = 0.48 * sin(_phase * 2.0)
			var harm3: float = (0.20 if not is_rich else 0.06) * sin(_phase * 3.0)
			var white: float = _rng.randf_range(-1.0, 1.0)
			_noise_lp = lerpf(_noise_lp, white, 0.14 if is_rich else 0.24)
			var gate: float = 0.26 + 0.74 * pow(0.5 + 0.5 * p1, 1.6)
			var exc: float = (thump + sub_h + harm2 + harm3) * 0.26 + _noise_lp * 0.58 * gate

			var bp: float = b0 * exc + b2 * _bp_x2 - a1 * _bp_y1 - a2 * _bp_y2
			_bp_x2 = _bp_x1; _bp_x1 = exc
			_bp_y2 = _bp_y1; _bp_y1 = clampf(bp, -2.0, 2.0)
			out += (exc * 0.24 + bp * 0.58) * running_amp

		if spark_on and _rng.randf() < (18.0 / MIX_RATE):
			out += _rng.randf_range(-0.32, 0.32)
		if _misfire_env > 0.001:
			var wn: float = _rng.randf_range(-1.0, 1.0)
			_noise_lp = lerpf(_noise_lp, wn, 0.07)
			out += _noise_lp * 0.50 * _misfire_env
			_misfire_env *= 0.9994
		if _overheat_env > 0.001:
			out += (_rng.randf_range(-0.35, 0.35) + sin(_phase * 0.5) * 0.30) * _overheat_env
			_overheat_env *= 0.9995

		out = clampf(out * mute_gain, -0.95, 0.95)
		_playback.push_frame(Vector2(out, out))


func reset_valved_counters(s: ValvedState) -> void:
	_last_misfire_cnt = s.misfire_event_counter
	_last_overheat_cnt = s.overheat_event_counter
	_last_valve_impact_cnt = s.valve_impact_count
	_last_valve_broken = s.valve_broken
	_reed_clap_env = 0.0
	_reed_snap_env = 0.0
	_bp_y1 = 0.0; _bp_y2 = 0.0; _bp_x1 = 0.0; _bp_x2 = 0.0


func synthesize_valved(s: ValvedState, time_scale: float, paused: bool) -> void:
	if not _active or _playback == null:
		return

	if s.overheat_event_counter > _last_overheat_cnt:
		_last_overheat_cnt = s.overheat_event_counter
		_overheat_env = 0.95
	if s.misfire_event_counter > _last_misfire_cnt:
		_last_misfire_cnt = s.misfire_event_counter
		_misfire_env = 0.85
		_misfire_is_rich = s.equivalence_ratio > 2.15
	if s.valve_impact_count > _last_valve_impact_cnt:
		_last_valve_impact_cnt = s.valve_impact_count
		_reed_clap_env = minf(1.0, 0.45 + 0.55 * s.valve_impact_norm)
	if s.valve_broken and not _last_valve_broken:
		_last_valve_broken = true
		_reed_snap_env = 1.0
	elif not s.valve_broken:
		_last_valve_broken = false

	var frames: int = _playback.get_frames_available()
	if frames <= 0:
		return

	var mute_gain: float = 0.0 if paused else volume
	var slow_pitch: float = clampf(time_scale, 0.16, 1.0)
	if time_scale < 0.05:
		mute_gain *= 0.30

	# Brassy quarter-wave bark + metallic reed-seat clatter driven by actual valve FSI
	var base_hz: float = s.pulse_freq_hz if s.pulse_freq_hz > 25.0 else s.theoretical_freq_hz
	var freq: float = clampf(base_hz, 40.0, 320.0) * slow_pitch
	var running_amp: float = clampf(s.combustion_intensity * 0.90, 0.0, 1.0) if s.running else 0.0
	var leak_amt: float = clampf(s.reverse_leak_frac + s.reverse_puff_intensity * 0.4, 0.0, 1.0)
	var spark_on: bool = s.igniter_active and not s.failed and s.assembly_complete

	var res_hz: float = clampf(freq * 2.45, 110.0, 2900.0)
	var omega: float = TAU * res_hz / MIX_RATE
	var sn: float = sin(omega)
	var cs: float = cos(omega)
	var alpha: float = sn / (2.0 * 2.5)
	var a0_inv: float = 1.0 / (1.0 + alpha)
	var b0: float = alpha * a0_inv
	var b2: float = -alpha * a0_inv
	var a1: float = (-2.0 * cs) * a0_inv
	var a2: float = (1.0 - alpha) * a0_inv

	for _i: int in range(frames):
		var out: float = 0.0
		if running_amp > 0.005:
			_phase = fposmod(_phase + TAU * freq / MIX_RATE, TAU)
			var p1: float = sin(_phase)
			var bark: float = pow(maxf(0.0, p1), 3.1) * 1.55 - 0.30 * maxf(0.0, -p1)
			var harm3: float = 0.42 * sin(_phase * 3.0)
			var harm5: float = 0.24 * sin(_phase * 5.0)
			var white: float = _rng.randf_range(-1.0, 1.0)
			_noise_lp = lerpf(_noise_lp, white, 0.28 + 0.14 * leak_amt)
			var gate: float = 0.20 + 0.80 * pow(0.5 + 0.5 * p1, 2.0)
			var leak_chuff: float = _noise_lp * 0.65 * leak_amt * (0.4 + 0.6 * maxf(0.0, -p1))
			var exc: float = (bark + harm3 + harm5) * 0.26 + _noise_lp * 0.48 * gate + leak_chuff

			var bp: float = b0 * exc + b2 * _bp_x2 - a1 * _bp_y1 - a2 * _bp_y2
			_bp_x2 = _bp_x1; _bp_x1 = exc
			_bp_y2 = _bp_y1; _bp_y1 = clampf(bp, -2.0, 2.0)
			out += (exc * 0.26 + bp * 0.54) * running_amp

		if _reed_clap_env > 0.002:
			_crack_phase = fposmod(_crack_phase + TAU * 1680.0 * slow_pitch / MIX_RATE, TAU)
			out += (sin(_crack_phase) * 0.38 + _rng.randf_range(-0.24, 0.24)) * _reed_clap_env * 0.55
			_reed_clap_env *= 0.9945
		if _reed_snap_env > 0.002:
			_crack_phase = fposmod(_crack_phase + TAU * 3100.0 / MIX_RATE, TAU)
			out += (sin(_crack_phase) * 0.60 + _rng.randf_range(-0.45, 0.45)) * _reed_snap_env
			_reed_snap_env *= 0.9985
		if spark_on and _rng.randf() < (18.0 / MIX_RATE):
			out += _rng.randf_range(-0.30, 0.30)
		if _misfire_env > 0.001:
			var wn: float = _rng.randf_range(-1.0, 1.0)
			_noise_lp = lerpf(_noise_lp, wn, 0.08)
			out += _noise_lp * 0.48 * _misfire_env
			_misfire_env *= 0.9994
		if _overheat_env > 0.001:
			out += (_rng.randf_range(-0.35, 0.35) + sin(_phase * 0.5) * 0.28) * _overheat_env
			_overheat_env *= 0.9995

		out = clampf(out * mute_gain, -0.95, 0.95)
		_playback.push_frame(Vector2(out, out))


func reset_turbine_counters(s: TurbineState) -> void:
	_last_turbine_surge_cnt = s.surge_events
	_last_turbine_fail_cnt = s.fail_events
	_surge_bark_env = 0.0
	_turb_fail_env = 0.0
	_turb_whine_phase = 0.0
	_bp_y1 = 0.0; _bp_y2 = 0.0; _bp_x1 = 0.0; _bp_x2 = 0.0


func synthesize_turbine(s: TurbineState, time_scale: float, paused: bool) -> void:
	if not _active or _playback == null:
		return

	if s.surge_events > _last_turbine_surge_cnt:
		_last_turbine_surge_cnt = s.surge_events
		_surge_bark_env = 1.0
	if s.fail_events > _last_turbine_fail_cnt:
		_last_turbine_fail_cnt = s.fail_events
		_turb_fail_env = 1.0

	var frames: int = _playback.get_frames_available()
	if frames <= 0:
		return

	var mute_gain: float = 0.0 if paused else volume
	var slow_pitch: float = clampf(time_scale, 0.20, 1.0)
	if time_scale < 0.05:
		mute_gain *= 0.30

	# Continuous Brayton turbine soundscape: smooth jet roar + high-pitch impeller whine
	# (scaled into audible band 260..3400 Hz) + electric starter hum + violent 11.5 Hz surge bark!
	var n_norm: float = clampf(s.n_norm, 0.0, 1.2)
	var whine_hz: float = (260.0 + n_norm * 2900.0) * slow_pitch
	var roar_amp: float = clampf(s.combustion_intensity * 0.72 + n_norm * 0.25, 0.0, 0.95) if (s.flame_lit or n_norm > 0.08) else 0.0
	var whine_amp: float = clampf(n_norm * 0.24, 0.0, 0.28)
	var starter_amp: float = 0.16 if s.starter_active and not s.failed else 0.0
	var surge_amp: float = clampf(s.surge_intensity, 0.0, 1.0)

	var lp_alpha: float = clampf(0.06 + n_norm * 0.18 + (0.08 if s.flame_lit else 0.0), 0.05, 0.34)
	for _i: int in range(frames):
		var out: float = 0.0
		var wn: float = _rng.randf_range(-1.0, 1.0)
		_noise_lp = lerpf(_noise_lp, wn, lp_alpha)

		if roar_amp > 0.005:
			var surge_mod: float = 1.0 - 0.55 * surge_amp * maxf(0.0, sin(s.surge_phase_rad))
			out += _noise_lp * roar_amp * 0.68 * surge_mod

		if whine_amp > 0.005:
			_turb_whine_phase = fposmod(_turb_whine_phase + TAU * whine_hz / MIX_RATE, TAU)
			out += (sin(_turb_whine_phase) * 0.65 + 0.25 * sin(_turb_whine_phase * 2.0)) * whine_amp

		if starter_amp > 0.005:
			_phase = fposmod(_phase + TAU * (135.0 + n_norm * 420.0) * slow_pitch / MIX_RATE, TAU)
			out += (sin(_phase) * 0.55 + 0.25 * sin(_phase * 3.0)) * starter_amp

		if surge_amp > 0.08:
			var bark: float = pow(maxf(0.0, sin(s.surge_phase_rad)), 2.2)
			out += (_noise_lp * 0.90 + sin(_phase * 0.5) * 0.25) * bark * surge_amp * 0.65

		if _surge_bark_env > 0.002:
			out += _noise_lp * 0.55 * _surge_bark_env
			_surge_bark_env *= 0.9990
		if _turb_fail_env > 0.002:
			out += (_rng.randf_range(-0.45, 0.45) + sin(_turb_whine_phase * 0.4) * 0.35) * _turb_fail_env
			_turb_fail_env *= 0.9994

		out = clampf(out * mute_gain, -0.95, 0.95)
		_playback.push_frame(Vector2(out, out))


func reset_turbojet_counters(s: TurbojetState) -> void:
	_last_turbine_surge_cnt = s.surge_events
	_last_turbine_fail_cnt = s.fail_events
	_surge_bark_env = 0.0
	_turb_fail_env = 0.0
	_turb_whine_phase = 0.0
	_bp_y1 = 0.0; _bp_y2 = 0.0; _bp_x1 = 0.0; _bp_x2 = 0.0


func synthesize_turbojet(s: TurbojetState, time_scale: float, paused: bool) -> void:
	if not _active or _playback == null:
		return
	if s.surge_events > _last_turbine_surge_cnt:
		_last_turbine_surge_cnt = s.surge_events
		_surge_bark_env = 1.0
	if s.fail_events > _last_turbine_fail_cnt:
		_last_turbine_fail_cnt = s.fail_events
		_turb_fail_env = 1.0
	var frames: int = _playback.get_frames_available()
	if frames <= 0:
		return
	var mute_gain: float = 0.0 if paused else volume
	var slow_pitch: float = clampf(time_scale, 0.20, 1.0)
	if time_scale < 0.05:
		mute_gain *= 0.30
	# Micro-turbojet signature: crisp compressor scream (360..4200 Hz) + high-velocity nozzle hiss/roar
	var n_norm: float = clampf(s.n_norm, 0.0, 1.25)
	var whine_hz: float = (360.0 + n_norm * 3600.0) * slow_pitch
	var roar_amp: float = clampf(s.exhaust_mach * 0.95 + n_norm * 0.22, 0.0, 1.0) if (s.flame_lit or n_norm > 0.08) else 0.0
	var whine_amp: float = clampf(n_norm * 0.30, 0.0, 0.34)
	var starter_amp: float = 0.18 if s.starter_active else 0.0
	var surge_amp: float = clampf(s.surge_intensity, 0.0, 1.0)
	var lp_alpha: float = clampf(0.10 + s.exhaust_mach * 0.36, 0.10, 0.48)
	for _i: int in range(frames):
		var out: float = 0.0
		var wn: float = _rng.randf_range(-1.0, 1.0)
		_noise_lp = lerpf(_noise_lp, wn, lp_alpha)
		if roar_amp > 0.005:
			var surge_mod: float = 1.0 - 0.58 * surge_amp * maxf(0.0, sin(s.surge_phase_rad))
			out += _noise_lp * roar_amp * 0.72 * surge_mod
		if whine_amp > 0.005:
			_turb_whine_phase = fposmod(_turb_whine_phase + TAU * whine_hz / MIX_RATE, TAU)
			out += (sin(_turb_whine_phase) * 0.70 + 0.24 * sin(_turb_whine_phase * 2.0)) * whine_amp
		if starter_amp > 0.005:
			_phase = fposmod(_phase + TAU * (160.0 + n_norm * 480.0) * slow_pitch / MIX_RATE, TAU)
			out += (sin(_phase) * 0.50 + 0.20 * sin(_phase * 3.0)) * starter_amp
		if surge_amp > 0.08:
			var bark: float = pow(maxf(0.0, sin(s.surge_phase_rad)), 2.4)
			out += (_noise_lp * 0.92 + sin(_phase * 0.5) * 0.28) * bark * surge_amp * 0.68
		if _surge_bark_env > 0.002:
			out += _noise_lp * 0.55 * _surge_bark_env
			_surge_bark_env *= 0.9990
		if _turb_fail_env > 0.002:
			out += (_rng.randf_range(-0.45, 0.45) + sin(_turb_whine_phase * 0.35) * 0.35) * _turb_fail_env
			_turb_fail_env *= 0.9994
		out = clampf(out * mute_gain, -0.95, 0.95)
		_playback.push_frame(Vector2(out, out))
