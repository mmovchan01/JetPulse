class_name OscilloscopeWidget
extends Control

## Live procedural dual-strip graph:
##   Top: high-speed acoustic oscilloscope — gauge pressure ΔP (Pa) & neck flow v (m/s)
##   Bottom: 12-second trend — average thrust (gf, with 5 gf target line) & wall temp (°C)

var dp_samples: PackedFloat32Array = PackedFloat32Array()
var v_samples: PackedFloat32Array = PackedFloat32Array()
var thrust_samples: PackedFloat32Array = PackedFloat32Array()
var wall_c_samples: PackedFloat32Array = PackedFloat32Array()
var strobe_active: bool = false
var strobe_phase_deg: float = 90.0


func update_waveforms(
	dp_data: PackedFloat32Array,
	v_data: PackedFloat32Array,
	thrust_data: PackedFloat32Array = PackedFloat32Array(),
	wall_c_data: PackedFloat32Array = PackedFloat32Array(),
	strobe_on: bool = false,
	phase_deg: float = 90.0
) -> void:
	dp_samples = dp_data
	v_samples = v_data
	thrust_samples = thrust_data
	wall_c_samples = wall_c_data
	strobe_active = strobe_on
	strobe_phase_deg = phase_deg
	queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 10.0 or h < 20.0:
		return

	var osc_h: float = h * 0.56
	var gap: float = 6.0
	var tr_y: float = osc_h + gap
	var tr_h: float = h - tr_y

	# --- Top: fast oscilloscope (ΔP & v) ---
	draw_rect(Rect2(0.0, 0.0, w, osc_h), Color(0.05, 0.07, 0.09, 0.90), true)
	draw_rect(Rect2(0.0, 0.0, w, osc_h), Color(0.28, 0.35, 0.42, 0.9), false, 1.0)
	var mid_y: float = osc_h * 0.5
	draw_line(Vector2(0.0, mid_y), Vector2(w, mid_y), Color(0.28, 0.38, 0.44, 0.55), 1.0)
	for g: int in range(1, 4):
		var gx: float = w * float(g) / 4.0
		draw_line(Vector2(gx, 0.0), Vector2(gx, osc_h), Color(0.20, 0.28, 0.34, 0.4), 1.0)

	if dp_samples.size() >= 2:
		var pts_p: PackedVector2Array = PackedVector2Array()
		pts_p.resize(dp_samples.size())
		for i: int in range(dp_samples.size()):
			var x: float = float(i) / float(dp_samples.size() - 1) * w
			var norm_p: float = clampf(dp_samples[i] / 2200.0, -1.0, 1.0)
			pts_p[i] = Vector2(x, mid_y - norm_p * (osc_h * 0.42))
		draw_polyline(pts_p, Color(1.0, 0.62, 0.22, 0.95), 1.8, true)

	if v_samples.size() >= 2:
		var pts_v: PackedVector2Array = PackedVector2Array()
		pts_v.resize(v_samples.size())
		for j: int in range(v_samples.size()):
			var vx: float = float(j) / float(v_samples.size() - 1) * w
			var norm_v: float = clampf(v_samples[j] / 60.0, -1.0, 1.0)
			pts_v[j] = Vector2(vx, mid_y - norm_v * (osc_h * 0.40))
		draw_polyline(pts_v, Color(0.32, 0.86, 1.0, 0.85), 1.4, true)

	if strobe_active:
		var sx: float = clampf(strobe_phase_deg / 360.0, 0.0, 1.0) * w
		draw_line(Vector2(sx, 0.0), Vector2(sx, osc_h), Color(0.95, 0.95, 0.35, 0.85), 1.5)

	# --- Bottom: 12-second trends (thrust gf & wall temp C) ---
	draw_rect(Rect2(0.0, tr_y, w, tr_h), Color(0.05, 0.06, 0.08, 0.90), true)
	draw_rect(Rect2(0.0, tr_y, w, tr_h), Color(0.28, 0.35, 0.42, 0.9), false, 1.0)

	# 5 gf target line (for Mission 3 «Тяга»)
	var target_5_y: float = tr_y + tr_h - clampf(5.0 / 30.0, 0.0, 1.0) * (tr_h - 6.0) - 3.0
	draw_line(Vector2(0.0, target_5_y), Vector2(w, target_5_y), Color(0.38, 0.92, 0.56, 0.42), 1.0)

	if thrust_samples.size() >= 2:
		var pts_t: PackedVector2Array = PackedVector2Array()
		pts_t.resize(thrust_samples.size())
		for ti: int in range(thrust_samples.size()):
			var tx: float = float(ti) / float(thrust_samples.size() - 1) * w
			var norm_t: float = clampf(thrust_samples[ti] / 30.0, 0.0, 1.0)
			pts_t[ti] = Vector2(tx, tr_y + tr_h - norm_t * (tr_h - 6.0) - 3.0)
		draw_polyline(pts_t, Color(0.38, 0.95, 0.56, 0.95), 1.6, true)

	if wall_c_samples.size() >= 2:
		var pts_w: PackedVector2Array = PackedVector2Array()
		pts_w.resize(wall_c_samples.size())
		for wi: int in range(wall_c_samples.size()):
			var wx: float = float(wi) / float(wall_c_samples.size() - 1) * w
			var norm_w: float = clampf((wall_c_samples[wi] - 20.0) / 520.0, 0.0, 1.0)
			pts_w[wi] = Vector2(wx, tr_y + tr_h - norm_w * (tr_h - 6.0) - 3.0)
		draw_polyline(pts_w, Color(1.0, 0.36, 0.28, 0.92), 1.5, true)
