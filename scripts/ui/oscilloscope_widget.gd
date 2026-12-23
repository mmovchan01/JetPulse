class_name OscilloscopeWidget
extends Control

## Minimal dark-slate dual-strip telemetry chart matching reference style:
##   Top: fast acoustic oscilloscope — ΔP (amber) & neck velocity v (cyan)
##   Bottom: 12 s trend — average thrust gf (mint, dashed 5 gf goal) & wall temp °C (coral)
## Always ignores mouse events so it never intercepts first-person mouse look.

var dp_samples: PackedFloat32Array = PackedFloat32Array()
var v_samples: PackedFloat32Array = PackedFloat32Array()
var thrust_samples: PackedFloat32Array = PackedFloat32Array()
var wall_c_samples: PackedFloat32Array = PackedFloat32Array()
var strobe_active: bool = false
var strobe_phase_deg: float = 90.0
var is_utube_mode: bool = false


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
	draw_rect(Rect2(0.0, 0.0, w, osc_h), Color(0.032, 0.044, 0.055, 0.94), true)
	for g: int in range(1, 8):
		var gx: float = w * float(g) / 8.0
		var col_g: Color = Color(1.0, 1.0, 1.0, 0.07) if (g % 2 == 0) else Color(1.0, 1.0, 1.0, 0.035)
		draw_line(Vector2(gx, 0.0), Vector2(gx, osc_h), col_g, 1.0)
	for r: int in range(1, 4):
		var gy: float = osc_h * float(r) / 4.0
		var col_r: Color = Color(0.24, 0.89, 0.71, 0.24) if r == 2 else Color(1.0, 1.0, 1.0, 0.04)
		draw_line(Vector2(0.0, gy), Vector2(w, gy), col_r, 1.0)
	draw_rect(Rect2(0.5, 0.5, w - 1.0, osc_h - 1.0), Color(1.0, 1.0, 1.0, 0.09), false, 1.0)

	var dp_scale: float = 10000.0 if is_utube_mode else 2200.0
	var v_scale: float = 45.0 if is_utube_mode else 60.0
	var thr_scale: float = 140.0 if is_utube_mode else 30.0
	var thr_goal: float = 35.0 if is_utube_mode else 5.0
	var temp_scale: float = 920.0 if is_utube_mode else 520.0

	var mid_y: float = osc_h * 0.52
	if dp_samples.size() >= 2:
		var pts_p: PackedVector2Array = PackedVector2Array()
		pts_p.resize(dp_samples.size())
		for i: int in range(dp_samples.size()):
			var x: float = float(i) / float(dp_samples.size() - 1) * w
			var norm_p: float = clampf(dp_samples[i] / dp_scale, -1.0, 1.0)
			pts_p[i] = Vector2(x, mid_y - norm_p * (osc_h * 0.31))
		draw_polyline(pts_p, Color(0.95, 0.65, 0.22, 0.24), 4.5, true)
		draw_polyline(pts_p, Color(0.96, 0.68, 0.24, 0.98), 1.8, true)

	if v_samples.size() >= 2:
		var pts_v: PackedVector2Array = PackedVector2Array()
		pts_v.resize(v_samples.size())
		for j: int in range(v_samples.size()):
			var vx: float = float(j) / float(v_samples.size() - 1) * w
			var norm_v: float = clampf(v_samples[j] / v_scale, -1.0, 1.0)
			pts_v[j] = Vector2(vx, mid_y - norm_v * (osc_h * 0.29))
		draw_polyline(pts_v, Color(0.28, 0.80, 0.96, 0.20), 3.8, true)
		draw_polyline(pts_v, Color(0.32, 0.84, 0.98, 0.92), 1.35, true)

	if strobe_active:
		var sx: float = clampf(strobe_phase_deg / 360.0, 0.0, 1.0) * w
		draw_line(Vector2(sx, 0.0), Vector2(sx, osc_h), Color(0.98, 0.88, 0.30, 0.90), 1.5)
		if font != null:
			var label_x: float = clampf(sx + 4.0, 4.0, w - 34.0)
			draw_string(font, Vector2(label_x, osc_h - 4.0), "%.0f°" % strobe_phase_deg, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.98, 0.88, 0.30, 0.96))

	if font != null:
		draw_rect(Rect2(3.0, 2.0, 128.0, 12.0), Color(0.032, 0.044, 0.055, 0.78), true)
		draw_string(font, Vector2(6.0, 11.0), "ΔP изгиб ±10 кПа / u" if is_utube_mode else "Давление  +2,2 кПа / v", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.68, 0.76, 0.84, 0.92))
		draw_string(font, Vector2(6.0, osc_h - 4.0), "−10 кПа" if is_utube_mode else "−2,2 кПа", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.62, 0.70, 0.78, 0.84))
		draw_string(font, Vector2(w - 14.0, mid_y - 3.0), "0", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.24, 0.89, 0.71, 0.82))

	# --- Bottom: 12 s trend (thrust & wall temp) ---
	draw_rect(Rect2(0.0, tr_y, w, tr_h), Color(0.032, 0.044, 0.055, 0.94), true)
	for tg: int in range(1, 6):
		var tgx: float = w * float(tg) / 6.0
		draw_line(Vector2(tgx, tr_y), Vector2(tgx, tr_y + tr_h), Color(1.0, 1.0, 1.0, 0.04), 1.0)
	draw_rect(Rect2(0.5, tr_y + 0.5, w - 1.0, tr_h - 1.0), Color(1.0, 1.0, 1.0, 0.09), false, 1.0)

	var plot_h: float = tr_h - 18.0
	var plot_bot: float = tr_y + tr_h - 12.0
	var target_5_y: float = plot_bot - clampf(thr_goal / thr_scale, 0.0, 1.0) * plot_h
	var dx: float = 0.0
	while dx < w:
		draw_line(Vector2(dx, target_5_y), Vector2(minf(w, dx + 5.0), target_5_y), Color(0.24, 0.89, 0.71, 0.45), 1.0)
		dx += 9.0

	if thrust_samples.size() >= 2:
		var pts_t: PackedVector2Array = PackedVector2Array()
		pts_t.resize(thrust_samples.size())
		for ti: int in range(thrust_samples.size()):
			var tx: float = float(ti) / float(thrust_samples.size() - 1) * w
			var norm_t: float = clampf(thrust_samples[ti] / thr_scale, 0.0, 1.0)
			pts_t[ti] = Vector2(tx, plot_bot - norm_t * plot_h)
		draw_polyline(pts_t, Color(0.24, 0.89, 0.71, 0.24), 4.0, true)
		draw_polyline(pts_t, Color(0.24, 0.89, 0.71, 0.96), 1.65, true)

	if wall_c_samples.size() >= 2:
		var pts_w: PackedVector2Array = PackedVector2Array()
		pts_w.resize(wall_c_samples.size())
		for wi: int in range(wall_c_samples.size()):
			var wx: float = float(wi) / float(wall_c_samples.size() - 1) * w
			var norm_w: float = clampf((wall_c_samples[wi] - 20.0) / temp_scale, 0.0, 1.0)
			pts_w[wi] = Vector2(wx, plot_bot - norm_w * plot_h)
		draw_polyline(pts_w, Color(0.91, 0.33, 0.27, 0.92), 1.45, true)

	if font != null:
		draw_string(font, Vector2(6.0, tr_y + 11.0), "Тяга 140 гс / Изгиб 940 °C" if is_utube_mode else "Тяга 30 гс / Стенка 540 °C", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.68, 0.76, 0.84, 0.92))
		draw_string(font, Vector2(6.0, tr_y + tr_h - 3.0), "−12 с", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.62, 0.70, 0.78, 0.84))
		draw_string(font, Vector2(w - 22.0, tr_y + tr_h - 3.0), "0 с", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.62, 0.70, 0.78, 0.84))
		draw_string(font, Vector2(w - 34.0, target_5_y - 3.0), "35 гс" if is_utube_mode else "5 гс", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.24, 0.89, 0.71, 0.94))
