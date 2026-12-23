class_name OscilloscopeWidget
extends Control

## Styled CRT-like dual-strip telemetry graph:
##   Top: fast acoustic oscilloscope — gauge pressure ΔP (Pa) & neck velocity v (m/s)
##   Bottom: 12-second trend — average thrust (gf, dashed 5 gf line) & wall temp (°C)
## Always ignores mouse events so it never intercepts first-person mouse look.

var dp_samples: PackedFloat32Array = PackedFloat32Array()
var v_samples: PackedFloat32Array = PackedFloat32Array()
var thrust_samples: PackedFloat32Array = PackedFloat32Array()
var wall_c_samples: PackedFloat32Array = PackedFloat32Array()
var strobe_active: bool = false
var strobe_phase_deg: float = 90.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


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
	var gap: float = 8.0
	var tr_y: float = osc_h + gap
	var tr_h: float = h - tr_y
	var font: Font = ThemeDB.fallback_font

	# --- Top: fast oscilloscope (ΔP & v) ---
	draw_rect(Rect2(0.0, 0.0, w, osc_h), Color(0.03, 0.055, 0.075, 0.92), true)
	for g: int in range(1, 8):
		var gx: float = w * float(g) / 8.0
		var col_g: Color = Color(0.18, 0.30, 0.36, 0.48) if (g % 2 == 0) else Color(0.14, 0.24, 0.28, 0.25)
		draw_line(Vector2(gx, 0.0), Vector2(gx, osc_h), col_g, 1.0)
	for r: int in range(1, 4):
		var gy: float = osc_h * float(r) / 4.0
		var col_r: Color = Color(0.26, 0.42, 0.50, 0.65) if r == 2 else Color(0.14, 0.24, 0.28, 0.25)
		draw_line(Vector2(0.0, gy), Vector2(w, gy), col_r, 1.0)
	draw_rect(Rect2(0.5, 0.5, w - 1.0, osc_h - 1.0), Color(0.28, 0.44, 0.54, 0.92), false, 1.0)

	var mid_y: float = osc_h * 0.5
	if dp_samples.size() >= 2:
		var pts_p: PackedVector2Array = PackedVector2Array()
		pts_p.resize(dp_samples.size())
		for i: int in range(dp_samples.size()):
			var x: float = float(i) / float(dp_samples.size() - 1) * w
			var norm_p: float = clampf(dp_samples[i] / 2200.0, -1.0, 1.0)
			pts_p[i] = Vector2(x, mid_y - norm_p * (osc_h * 0.42))
		draw_polyline(pts_p, Color(1.0, 0.56, 0.16, 0.26), 5.0, true)
		draw_polyline(pts_p, Color(1.0, 0.66, 0.22, 0.98), 1.9, true)

	if v_samples.size() >= 2:
		var pts_v: PackedVector2Array = PackedVector2Array()
		pts_v.resize(v_samples.size())
		for j: int in range(v_samples.size()):
			var vx: float = float(j) / float(v_samples.size() - 1) * w
			var norm_v: float = clampf(v_samples[j] / 60.0, -1.0, 1.0)
			pts_v[j] = Vector2(vx, mid_y - norm_v * (osc_h * 0.40))
		draw_polyline(pts_v, Color(0.28, 0.85, 1.0, 0.22), 4.0, true)
		draw_polyline(pts_v, Color(0.36, 0.90, 1.0, 0.92), 1.4, true)

	if strobe_active:
		var sx: float = clampf(strobe_phase_deg / 360.0, 0.0, 1.0) * w
		draw_line(Vector2(sx, 0.0), Vector2(sx, osc_h), Color(0.98, 0.95, 0.36, 0.90), 1.6)

	if font != null:
		draw_string(font, Vector2(5.0, 11.0), "+2.2 кПа", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.75, 0.84, 0.90, 0.72))
		draw_string(font, Vector2(5.0, osc_h - 4.0), "-2.2 кПа", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.75, 0.84, 0.90, 0.72))

	# --- Bottom: 12-second trends (thrust gf & wall temp C) ---
	draw_rect(Rect2(0.0, tr_y, w, tr_h), Color(0.03, 0.05, 0.068, 0.92), true)
	for tg: int in range(1, 6):
		var tgx: float = w * float(tg) / 6.0
		draw_line(Vector2(tgx, tr_y), Vector2(tgx, tr_y + tr_h), Color(0.14, 0.24, 0.28, 0.28), 1.0)
	draw_rect(Rect2(0.5, tr_y + 0.5, w - 1.0, tr_h - 1.0), Color(0.28, 0.44, 0.54, 0.92), false, 1.0)

	# Dashed 5 gf Mission 3 target line
	var target_5_y: float = tr_y + tr_h - clampf(5.0 / 30.0, 0.0, 1.0) * (tr_h - 6.0) - 3.0
	var dx: float = 0.0
	while dx < w:
		draw_line(Vector2(dx, target_5_y), Vector2(minf(w, dx + 6.0), target_5_y), Color(0.36, 0.95, 0.58, 0.55), 1.1)
		dx += 10.0

	if thrust_samples.size() >= 2:
		var pts_t: PackedVector2Array = PackedVector2Array()
		pts_t.resize(thrust_samples.size())
		for ti: int in range(thrust_samples.size()):
			var tx: float = float(ti) / float(thrust_samples.size() - 1) * w
			var norm_t: float = clampf(thrust_samples[ti] / 30.0, 0.0, 1.0)
			pts_t[ti] = Vector2(tx, tr_y + tr_h - norm_t * (tr_h - 6.0) - 3.0)
		draw_polyline(pts_t, Color(0.38, 0.96, 0.58, 0.24), 4.5, true)
		draw_polyline(pts_t, Color(0.42, 0.98, 0.62, 0.96), 1.7, true)

	if wall_c_samples.size() >= 2:
		var pts_w: PackedVector2Array = PackedVector2Array()
		pts_w.resize(wall_c_samples.size())
		for wi: int in range(wall_c_samples.size()):
			var wx: float = float(wi) / float(wall_c_samples.size() - 1) * w
			var norm_w: float = clampf((wall_c_samples[wi] - 20.0) / 520.0, 0.0, 1.0)
			pts_w[wi] = Vector2(wx, tr_y + tr_h - norm_w * (tr_h - 6.0) - 3.0)
		draw_polyline(pts_w, Color(1.0, 0.36, 0.26, 0.94), 1.5, true)

	if font != null:
		draw_string(font, Vector2(5.0, tr_y + 11.0), "30 гс / 540 °C", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.75, 0.84, 0.90, 0.72))
		draw_string(font, Vector2(w - 38.0, target_5_y - 2.0), "5 гс", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.42, 0.98, 0.62, 0.85))
