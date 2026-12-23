class_name HudController
extends CanvasLayer

## Entirely Russian player-facing HUD for Stage 1 (Level 1):
## telemetry, dual-strip graphs (ΔP/v + thrust/wall temp), recent event history,
## failure explanation card with «Понятно» acknowledgement, 3-part assembly drawer,
## sandbox geometry controls, career (3 missions + locked Level 2), and mission-complete screen.

signal resume_requested
signal reset_requested
signal refuel_requested
signal stand_toggled(installed: bool)
signal vessel_selected(vessel_type: int)
signal lid_selected(lid_preset: int)
signal fuel_charge_changed(mass_kg: float)
signal throttle_changed(value: float)
signal igniter_toggled(active: bool)
signal sandbox_geometry_changed(vol_l: float, diam_mm: float, len_mm: float)
signal cutaway_toggled(active: bool)
signal slow_motion_selected(scale_idx: int)
signal strobe_toggled(active: bool)
signal strobe_phase_changed(deg: float)
signal quality_selected(preset: int)
signal volume_changed(vol: float)
signal glass_explanation_confirmed
signal sandbox_start_requested
signal quit_requested

var _crosshair: Control
var _prompt_lbl: Label
var _mode_lbl: Label
var _mission_lbl: Label
var _events_lbl: Label
var _telemetry_lbl: Label
var _toast_lbl: Label
var _toast_timer: float = 0.0
var _debrief_panel: PanelContainer
var _debrief_title: Label
var _debrief_body: Label
var _debrief_ack_btn: Button
var _osc: OscilloscopeWidget

# Mission-complete summary modal
var _summary_modal: ColorRect
var _summary_body: Label

# Pause / workbench drawer root
var _overlay: Control
var _tab_container: TabContainer
var _stand_btn: CheckButton
var _vessel_opt: OptionButton
var _lid_opt: OptionButton
var _fuel_charge_slider: HSlider
var _fuel_charge_val_lbl: Label
var _throttle_slider: HSlider
var _throttle_val_lbl: Label
var _igniter_btn: CheckButton
var _cutaway_btn: CheckButton
var _strobe_btn: CheckButton
var _strobe_slider: HSlider
var _strobe_val_lbl: Label
var _slow_opt: OptionButton
var _quality_opt: OptionButton
var _vol_slider: HSlider

# Sandbox geometry sliders (unlocked after Mission 1)
var _sb_vol_slider: HSlider
var _sb_vol_lbl: Label
var _sb_diam_slider: HSlider
var _sb_diam_lbl: Label
var _sb_len_slider: HSlider
var _sb_len_lbl: Label
var _sandbox_btn: Button
var _sandbox_hint: Label

var _career_vbox: VBoxContainer
var _journal_text: RichTextLabel
var _ach_text: RichTextLabel
var _glossary_text: RichTextLabel
var _records_lbl: Label

var _syncing_ui: bool = false
var _last_failure_shown: int = JamJarState.FailureReason.NONE
var _debrief_dismissed_reason: int = JamJarState.FailureReason.NONE
var _cached_career_mastered: int = -1
var _cached_journal_sig: int = -1
var _cached_ach_sig: int = -1


func _ready() -> void:
	layer = 10
	_build_hud()
	_build_overlay()
	_build_summary_modal()
	_overlay.visible = false
	_summary_modal.visible = false


func get_action_key_label(action_name: StringName) -> String:
	if not InputMap.has_action(action_name):
		return "?"
	var events: Array[InputEvent] = InputMap.action_get_events(action_name)
	if events.is_empty():
		return "?"
	var ev: InputEvent = events[0]
	if ev is InputEventKey:
		var kev: InputEventKey = ev
		var txt: String = OS.get_keycode_string(kev.physical_keycode if kev.physical_keycode != 0 else kev.keycode)
		match txt:
			"Escape":
				return "Esc"
			"Space":
				return "Пробел"
			"Control":
				return "Ctrl"
			_:
				return txt
	return ev.as_text()


func set_overlay_open(open: bool) -> void:
	_overlay.visible = open
	var hud_vis: bool = not open and not _summary_modal.visible
	_crosshair.visible = hud_vis
	_prompt_lbl.visible = hud_vis
	if _prompt_lbl.get_parent() is PanelContainer:
		(_prompt_lbl.get_parent() as PanelContainer).visible = hud_vis


func is_overlay_open() -> bool:
	return _overlay.visible or _summary_modal.visible


func show_mission_complete_screen(ev: MissionEvaluator) -> void:
	_overlay.visible = false
	_crosshair.visible = false
	_prompt_lbl.visible = false
	if _prompt_lbl.get_parent() is PanelContainer:
		(_prompt_lbl.get_parent() as PanelContainer).visible = false
	_summary_body.text = (
		"Поздравляем! Вы выполнили все 3 миссии Уровня 1:\n\n"
		+ "  [✓] «Первый запуск» — алюминиевая банка > 5 с\n"
		+ "  [✓] «Стеклянный урок» — термошок стекла и разбор изучены\n"
		+ "  [✓] «Тяга» — удержание ≥ 5 гс в течение 3 с\n\n"
		+ "Измеренные результаты:\n"
		+ "• Макс. средняя тяга: %.2f гс (пик запуска %.1f гс)\n" % [ev.max_avg_thrust_gf, ev.max_peak_thrust_gf]
		+ "• Диапазон частот: %.1f – %.1f Гц (сдвиг %.1f %%)\n" % [ev.min_freq_hz, ev.max_freq_hz, ev.max_freq_shift_pct]
		+ "• Макс. температура стенки: %.0f °C\n\n" % ev.max_wall_temp_c
		+ "Песочница Уровня 1 открыта (настройка диаметра, длины горловины и объёма).\n"
		+ "Уровень 2 (U-образный ПуВРД Локвуда–Хиллера) пока ЗАБЛОКИРОВАН — следующий этап разработки."
	)
	_summary_modal.visible = true


func hide_summary_screen() -> void:
	_summary_modal.visible = false
	var hud_vis: bool = not _overlay.visible
	_crosshair.visible = hud_vis
	_prompt_lbl.visible = hud_vis
	if _prompt_lbl.get_parent() is PanelContainer:
		(_prompt_lbl.get_parent() as PanelContainer).visible = hud_vis


func push_toast(msg: String) -> void:
	_toast_lbl.text = msg
	_toast_lbl.visible = true
	if _toast_lbl.get_parent() is PanelContainer:
		(_toast_lbl.get_parent() as PanelContainer).visible = true
	_toast_timer = 4.2


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_lbl.visible = false
	if _toast_lbl.get_parent() is PanelContainer:
		(_toast_lbl.get_parent() as PanelContainer).visible = _toast_lbl.visible


func update_hud(
	s: JamJarState,
	tc: TimeControl,
	ev: MissionEvaluator,
	save_mgr: SaveManager,
	prompt_ru: String,
	cutaway_on: bool,
	inspect_on: bool,
	inspect_name: String,
	dp_hist: PackedFloat32Array,
	v_hist: PackedFloat32Array,
	thrust_hist: PackedFloat32Array,
	wall_c_hist: PackedFloat32Array
) -> void:
	if s.assembly_complete and _toast_lbl.text.begins_with("Соберите стенд"):
		_toast_lbl.visible = false
		_toast_timer = 0.0
		if _toast_lbl.get_parent() is PanelContainer:
			(_toast_lbl.get_parent() as PanelContainer).visible = false
	if inspect_on:
		_prompt_lbl.text = "Осмотр: %s | Колесо — зум | [%s] Выход" % [inspect_name, get_action_key_label(&"inspect")]
	elif prompt_ru != "":
		_prompt_lbl.text = "[ЛКМ / %s / %s] %s" % [get_action_key_label(&"interact"), get_action_key_label(&"pickup"), prompt_ru]
	else:
		var capture_hint: String = "ЛКМ — захват мыши | " if (DisplayServer.get_name() != "headless" and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not is_overlay_open()) else ""
		_prompt_lbl.text = "%s[%s] Стенд/Карьера | [%s] Присед | [%s] Разрез | [%s] Замедление | [%s] Строб | [%s] Сброс" % [
			capture_hint,
			get_action_key_label(&"pause"),
			get_action_key_label(&"crouch"),
			get_action_key_label(&"cutaway"),
			get_action_key_label(&"slow_motion"),
			get_action_key_label(&"strobe"),
			get_action_key_label(&"reset_experiment"),
		]

	var badges: PackedStringArray = PackedStringArray()
	if cutaway_on:
		badges.append("РАЗРЕЗ")
	if tc.scale_index == 1:
		badges.append("ЗАМЕДЛЕНИЕ 1/10")
	elif tc.scale_index == 2:
		badges.append("ЗАМЕДЛЕНИЕ 1/100")
	if tc.strobe_enabled:
		badges.append("СТРОБОСКОП %.0f°" % tc.strobe_phase_deg)
	if inspect_on:
		badges.append("ОСМОТР")
	_mode_lbl.text = "  •  ".join(badges)

	# Exact 3 Stage 1 missions with live simulation progress
	var m1_done: bool = ev.completed_missions.has(MissionEvaluator.M1_FIRST_RUN)
	var m2_done: bool = ev.completed_missions.has(MissionEvaluator.M2_GLASS_LESSON)
	var m3_done: bool = ev.completed_missions.has(MissionEvaluator.M3_THRUST)
	var m_lines: PackedStringArray = PackedStringArray()
	m_lines.append("Уровень 1 — Сборка: %s / %s / %s" % [
		"Крепл.✓" if s.stand_installed else "Крепл.×",
		"Сосуд✓" if s.vessel_installed else "Сосуд×",
		"Крыш.✓" if s.lid_installed else "Крыш.×",
	])
	m_lines.append("%s Первый запуск (Al > 5 с): %.1f / 5.0 с" % ["[✓]" if m1_done else "[ ]", minf(s.aluminum_stable_run_s, 5.0)])
	var m2_status: String = "выполн." if m2_done else ("прочтите разбор!" if ev.saw_glass_crack else "дождитесь трещин")
	m_lines.append("%s Стеклянный урок: %s" % ["[✓]" if m2_done else "[ ]", m2_status])
	m_lines.append("%s Тяга (≥ 5 гс × 3 с): %.1f / 3.0 с" % ["[✓]" if m3_done else "[ ]", minf(s.max_thrust_hold_5gf_s, 3.0)])
	_mission_lbl.text = "\n".join(m_lines)

	# Compact recent event history on HUD
	var ev_lines: PackedStringArray = PackedStringArray()
	ev_lines.append("События:")
	var shown: int = mini(3, save_mgr.journal.size())
	if shown == 0:
		ev_lines.append("  — пока нет событий")
	else:
		for i: int in range(shown):
			ev_lines.append("  • " + str(save_mgr.journal[i].get("summary", "")))
	_events_lbl.text = "\n".join(ev_lines)

	# Live SI telemetry + grams-force thrust
	var gas_c: float = s.gas_temp_k - 273.15
	var wall_in_c: float = s.wall_inner_temp_k - 273.15
	var wall_out_c: float = s.wall_outer_temp_k - 273.15
	var limit_c: float = s.wall_temp_limit_k - 273.15
	var dp_kpa: float = s.gauge_pressure_pa / 1000.0
	var state_line: String = (
		"Стекло: %s (%.0f %%)" % [CareerData.get_glass_label_ru(s.glass_state), s.stress_ratio * 100.0]
		if s.wall_is_brittle_glass
		else "Металл: %.0f / %.0f °C %s" % [wall_in_c, limit_c, "(ПЕРЕГРЕВ!)" if s.overheated else ""]
	)
	_telemetry_lbl.text = (
		"Сосуд: %s | Крышка: %s\n" % [CareerData.get_vessel_short_ru(s.vessel_type), CareerData.get_lid_short_ru(s.lid_preset)]
		+ "Тяга: %.2f гс (пик %.1f гс | %.3f Н)\n" % [s.avg_thrust_gf, s.peak_thrust_gf, s.thrust_n]
		+ "Частота: %.1f Гц (теор. %.1f Гц) | ΔP: %+.2f кПа\n" % [s.pulse_freq_hz, s.theoretical_freq_hz, dp_kpa]
		+ "Газ: %.0f °C | Стенка: %.0f / %.0f °C\n" % [gas_c, wall_in_c, wall_out_c]
		+ "Смесь φ: %.2f (%s) | Сажа: %.0f %%\n" % [s.equivalence_ratio, CareerData.get_mixture_label_ru(s.mixture_state), s.soot_level * 100.0]
		+ "Топливо: %.0f %% | %s" % [s.fuel_level_frac * 100.0, state_line]
	)

	_osc.update_waveforms(dp_hist, v_hist, thrust_hist, wall_c_hist, tc.strobe_enabled, tc.strobe_phase_deg)

	# Failure / Glass-crack debrief explanation card (requires «Понятно» for glass lesson!)
	var show_crack_hint: bool = (
		s.wall_is_brittle_glass
		and (s.glass_state == JamJarState.GlassState.CRACKED or s.shattered)
		and not ev.glass_explanation_read
	)
	if show_crack_hint:
		var g_info: Dictionary = CareerData.get_failure_text(JamJarState.FailureReason.THERMAL_SHOCK_SHATTER)
		_debrief_title.text = "Урок: " + str(g_info["title"])
		_debrief_body.text = str(g_info["body"])
		_debrief_ack_btn.visible = true
		_debrief_panel.visible = true
	elif s.failed and s.failure_reason != JamJarState.FailureReason.NONE and s.failure_reason != _debrief_dismissed_reason:
		if s.failure_reason != _last_failure_shown:
			_last_failure_shown = s.failure_reason
			var info: Dictionary = CareerData.get_failure_text(s.failure_reason)
			_debrief_title.text = str(info["title"])
			_debrief_body.text = str(info["body"])
		_debrief_ack_btn.visible = (s.failure_reason == JamJarState.FailureReason.THERMAL_SHOCK_SHATTER and not ev.glass_explanation_read)
		_debrief_panel.visible = true
	else:
		_last_failure_shown = JamJarState.FailureReason.NONE
		_debrief_panel.visible = false
		if not s.failed:
			_debrief_dismissed_reason = JamJarState.FailureReason.NONE

	if _overlay.visible:
		_sync_overlay_state(s, tc, ev, save_mgr, cutaway_on)


func _sync_overlay_state(s: JamJarState, tc: TimeControl, ev: MissionEvaluator, save_mgr: SaveManager, cutaway_on: bool) -> void:
	_syncing_ui = true
	_stand_btn.button_pressed = s.stand_installed
	_vessel_opt.select(s.vessel_type)
	_lid_opt.select(s.lid_preset)
	_fuel_charge_slider.value = s.fuel_charge_kg * 1000.0
	_fuel_charge_val_lbl.text = "%.1f г" % (s.fuel_charge_kg * 1000.0)
	_throttle_slider.value = s.throttle * 100.0
	_throttle_val_lbl.text = "%.0f %%" % (s.throttle * 100.0)
	_igniter_btn.button_pressed = s.igniter_active
	_cutaway_btn.button_pressed = cutaway_on
	_strobe_btn.button_pressed = tc.strobe_enabled
	_strobe_slider.value = tc.strobe_phase_deg
	_strobe_val_lbl.text = "%.0f°" % tc.strobe_phase_deg
	_slow_opt.select(tc.scale_index)
	_quality_opt.select(save_mgr.quality_preset)
	_vol_slider.value = save_mgr.master_volume * 100.0

	var sb_on: bool = ev.sandbox_unlocked
	_sandbox_btn.disabled = not sb_on
	_sb_vol_slider.editable = sb_on
	_sb_diam_slider.editable = sb_on
	_sb_len_slider.editable = sb_on
	_sb_vol_slider.value = s.chamber_volume_m3 * 1000.0
	_sb_vol_lbl.text = "%.2f л" % (s.chamber_volume_m3 * 1000.0)
	_sb_diam_slider.value = s.neck_diameter_m * 1000.0
	_sb_diam_lbl.text = "%.0f мм" % (s.neck_diameter_m * 1000.0)
	_sb_len_slider.value = s.neck_length_m * 1000.0
	_sb_len_lbl.text = "%.0f мм" % (s.neck_length_m * 1000.0)
	_sandbox_hint.text = (
		"Песочница открыта: свободно меняйте диаметр, длину горловины и объём камеры."
		if sb_on
		else "Заблокировано: выполните миссию «Первый запуск» (алюминиевая банка > 5 с)."
	)

	var mastered_flag: int = 1 if ev.is_level1_mastered() else 0
	if mastered_flag != _cached_career_mastered:
		_cached_career_mastered = mastered_flag
		for child: Node in _career_vbox.get_children():
			child.queue_free()
		for node_info: Dictionary in CareerData.get_career_nodes(ev.is_level1_mastered()):
			var box: PanelContainer = PanelContainer.new()
			var inner: VBoxContainer = VBoxContainer.new()
			var title: Label = Label.new()
			title.text = "%s — [%s]" % [str(node_info["title"]), str(node_info["status_ru"])]
			var sub: Label = Label.new()
			sub.text = "%s\n%s" % [str(node_info["subtitle"]), str(node_info["requirement_ru"])]
			sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			sub.modulate = Color(0.86, 0.92, 0.96) if bool(node_info["unlocked"]) else Color(0.68, 0.70, 0.74)
			inner.add_child(title)
			inner.add_child(sub)
			box.add_child(inner)
			_career_vbox.add_child(box)

	_records_lbl.text = (
		"Всего запусков: %d | Отказов: %d\n" % [save_mgr.total_runs, ev.total_failures]
		+ "Макс. средняя тяга: %.2f гс | Макс. пиковая: %.2f гс\n" % [ev.max_avg_thrust_gf, ev.max_peak_thrust_gf]
		+ "Частоты: %.1f – %.1f Гц (макс. сдвиг %.1f %%)\n" % [ev.min_freq_hz, ev.max_freq_hz, ev.max_freq_shift_pct]
		+ "Макс. стенка: %.0f °C" % ev.max_wall_temp_c
	)

	if save_mgr.journal.size() != _cached_journal_sig:
		_cached_journal_sig = save_mgr.journal.size()
		var j_lines: PackedStringArray = PackedStringArray()
		if save_mgr.journal.is_empty():
			j_lines.append("Журнал пока пуст.")
		else:
			for entry: Dictionary in save_mgr.journal:
				j_lines.append("• %s | %.1f Гц | %.1f гс | %.0f °C | φ=%.2f" % [
					str(entry.get("summary", "")),
					float(entry.get("freq_hz", 0.0)),
					float(entry.get("thrust_gf", 0.0)),
					float(entry.get("wall_c", 20.0)),
					float(entry.get("phi", 0.0)),
				])
		_journal_text.text = "\n".join(j_lines)

	if ev.achievements.size() != _cached_ach_sig:
		_cached_ach_sig = ev.achievements.size()
		var a_lines: PackedStringArray = PackedStringArray()
		for ach: Dictionary in CareerData.get_achievements_catalog():
			var got: bool = ev.achievements.has(str(ach["id"]))
			a_lines.append("%s %s — %s" % ["[✓]" if got else "[ ]", str(ach["title"]), str(ach["desc"])])
		_ach_text.text = "\n".join(a_lines)

	_syncing_ui = false


func _make_panel_style(bg: Color, border: Color, pad_x: float = 10.0, pad_y: float = 7.0) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.corner_radius_top_left = 6
	sb.corner_radius_top_right = 6
	sb.corner_radius_bottom_left = 6
	sb.corner_radius_bottom_right = 6
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


func _build_hud() -> void:
	var hud_panel_style: StyleBoxFlat = _make_panel_style(Color(0.04, 0.06, 0.09, 0.78), Color(0.28, 0.44, 0.56, 0.65))
	var warn_panel_style: StyleBoxFlat = _make_panel_style(Color(0.11, 0.04, 0.04, 0.88), Color(0.95, 0.36, 0.24, 0.85), 14.0, 10.0)

	_crosshair = Control.new()
	_crosshair.anchor_left = 0.5
	_crosshair.anchor_top = 0.5
	_crosshair.anchor_right = 0.5
	_crosshair.anchor_bottom = 0.5
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dot: ColorRect = ColorRect.new()
	dot.color = Color(0.96, 0.94, 0.82, 0.88)
	dot.size = Vector2(4.0, 4.0)
	dot.position = Vector2(-2.0, -2.0)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.add_child(dot)
	add_child(_crosshair)

	# Top-left missions + recent event history (strictly MOUSE_FILTER_IGNORE)
	var left_vbox: VBoxContainer = VBoxContainer.new()
	left_vbox.position = Vector2(14.0, 14.0)
	left_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_vbox.add_theme_constant_override("separation", 6)
	var mission_panel: PanelContainer = PanelContainer.new()
	mission_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mission_panel.add_theme_stylebox_override("panel", hud_panel_style)
	_mission_lbl = Label.new()
	_mission_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mission_lbl.add_theme_font_size_override("font_size", 12)
	mission_panel.add_child(_mission_lbl)
	left_vbox.add_child(mission_panel)

	var ev_panel: PanelContainer = PanelContainer.new()
	ev_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ev_panel.add_theme_stylebox_override("panel", hud_panel_style)
	_events_lbl = Label.new()
	_events_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_events_lbl.add_theme_font_size_override("font_size", 11)
	_events_lbl.modulate = Color(0.82, 0.89, 0.95)
	ev_panel.add_child(_events_lbl)
	left_vbox.add_child(ev_panel)
	add_child(left_vbox)

	# Top-right live telemetry + dual-strip graph (strictly MOUSE_FILTER_IGNORE)
	var tele_vbox: VBoxContainer = VBoxContainer.new()
	tele_vbox.anchor_left = 1.0
	tele_vbox.anchor_right = 1.0
	tele_vbox.offset_left = -372.0
	tele_vbox.offset_right = -14.0
	tele_vbox.offset_top = 14.0
	tele_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tele_vbox.add_theme_constant_override("separation", 6)
	var tele_panel: PanelContainer = PanelContainer.new()
	tele_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tele_panel.add_theme_stylebox_override("panel", hud_panel_style)
	_telemetry_lbl = Label.new()
	_telemetry_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_telemetry_lbl.add_theme_font_size_override("font_size", 12)
	tele_panel.add_child(_telemetry_lbl)
	tele_vbox.add_child(tele_panel)

	_osc = OscilloscopeWidget.new()
	_osc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_osc.custom_minimum_size = Vector2(356.0, 148.0)
	tele_vbox.add_child(_osc)
	var legend: Label = Label.new()
	legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legend.text = "Верх: ΔP (оранж.), v (голуб.)\nНиз: тяга гс (зел., цель 5 гс), стенка °C (красн.)"
	legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	legend.add_theme_font_size_override("font_size", 10)
	legend.modulate = Color(0.76, 0.84, 0.90)
	tele_vbox.add_child(legend)
	add_child(tele_vbox)

	# Top-center mode badges & toast pill
	_mode_lbl = Label.new()
	_mode_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mode_lbl.anchor_left = 0.5
	_mode_lbl.anchor_right = 0.5
	_mode_lbl.offset_left = -260.0
	_mode_lbl.offset_right = 260.0
	_mode_lbl.offset_top = 12.0
	_mode_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mode_lbl.modulate = Color(1.0, 0.85, 0.36)
	_mode_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.90))
	_mode_lbl.add_theme_constant_override("shadow_offset_y", 1)
	add_child(_mode_lbl)

	var toast_pill: PanelContainer = PanelContainer.new()
	toast_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_pill.add_theme_stylebox_override("panel", _make_panel_style(Color(0.03, 0.06, 0.08, 0.84), Color(0.32, 0.82, 0.56, 0.72), 12.0, 4.0))
	toast_pill.anchor_left = 0.5
	toast_pill.anchor_right = 0.5
	toast_pill.offset_left = -285.0
	toast_pill.offset_right = 285.0
	toast_pill.offset_top = 42.0
	toast_pill.visible = false
	_toast_lbl = Label.new()
	_toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_lbl.add_theme_font_size_override("font_size", 12)
	_toast_lbl.modulate = Color(0.55, 1.0, 0.72)
	_toast_lbl.visible = false
	toast_pill.add_child(_toast_lbl)
	add_child(toast_pill)

	# Failure / glass-lesson debrief banner (bottom-left)
	_debrief_panel = PanelContainer.new()
	_debrief_panel.add_theme_stylebox_override("panel", warn_panel_style)
	_debrief_panel.anchor_top = 1.0
	_debrief_panel.anchor_bottom = 1.0
	_debrief_panel.offset_left = 14.0
	_debrief_panel.offset_right = 520.0
	_debrief_panel.offset_top = -194.0
	_debrief_panel.offset_bottom = -46.0
	_debrief_panel.visible = false
	var dv: VBoxContainer = VBoxContainer.new()
	_debrief_title = Label.new()
	_debrief_title.modulate = Color(1.0, 0.45, 0.32)
	_debrief_title.add_theme_font_size_override("font_size", 14)
	_debrief_body = Label.new()
	_debrief_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_debrief_body.add_theme_font_size_override("font_size", 12)
	_debrief_ack_btn = Button.new()
	_debrief_ack_btn.text = "Понятно (прочитано)"
	_debrief_ack_btn.pressed.connect(func() -> void:
		glass_explanation_confirmed.emit()
		_debrief_dismissed_reason = _last_failure_shown
	)
	dv.add_child(_debrief_title)
	dv.add_child(_debrief_body)
	dv.add_child(_debrief_ack_btn)
	_debrief_panel.add_child(dv)
	add_child(_debrief_panel)

	# Bottom contextual prompt inside crisp dark translucent pill
	var prompt_pill: PanelContainer = PanelContainer.new()
	prompt_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_pill.add_theme_stylebox_override("panel", _make_panel_style(Color(0.03, 0.05, 0.08, 0.82), Color(0.28, 0.44, 0.56, 0.55), 14.0, 4.0))
	prompt_pill.anchor_left = 0.5
	prompt_pill.anchor_right = 0.5
	prompt_pill.anchor_top = 1.0
	prompt_pill.anchor_bottom = 1.0
	prompt_pill.offset_left = -490.0
	prompt_pill.offset_right = 490.0
	prompt_pill.offset_top = -38.0
	prompt_pill.offset_bottom = -8.0
	_prompt_lbl = Label.new()
	_prompt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.add_theme_font_size_override("font_size", 12)
	_prompt_lbl.modulate = Color(0.94, 0.96, 0.98)
	prompt_pill.add_child(_prompt_lbl)
	add_child(prompt_pill)


func _build_overlay() -> void:
	_overlay = ColorRect.new()
	_overlay.color = Color(0.02, 0.03, 0.05, 0.80)
	_overlay.anchor_right = 1.0
	_overlay.anchor_bottom = 1.0
	add_child(_overlay)

	var center: CenterContainer = CenterContainer.new()
	center.anchor_right = 1.0
	center.anchor_bottom = 1.0
	_overlay.add_child(center)

	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.075, 0.11, 0.96), Color(0.30, 0.48, 0.62, 0.88), 18.0, 14.0))
	card.custom_minimum_size = Vector2(840.0, 570.0)
	center.add_child(card)

	var main_v: VBoxContainer = VBoxContainer.new()
	card.add_child(main_v)

	var header: Label = Label.new()
	header.text = "JetPulse — Уровень 1: ПуВРД (срез Этапа 1)"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 19)
	main_v.add_child(header)

	_tab_container = TabContainer.new()
	_tab_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_v.add_child(_tab_container)

	_build_tab_stand()
	_build_tab_career()
	_build_tab_journal()
	_build_tab_glossary()
	_build_tab_settings()

	var footer: HBoxContainer = HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	var btn_resume: Button = Button.new()
	btn_resume.text = "Продолжить"
	btn_resume.pressed.connect(func() -> void: resume_requested.emit())
	var btn_reset: Button = Button.new()
	btn_reset.text = "Сбросить эксперимент"
	btn_reset.pressed.connect(func() -> void: reset_requested.emit())
	var btn_quit: Button = Button.new()
	btn_quit.text = "Выход"
	btn_quit.pressed.connect(func() -> void: quit_requested.emit())
	footer.add_child(btn_resume)
	footer.add_child(btn_reset)
	footer.add_child(btn_quit)
	main_v.add_child(footer)


func _build_tab_stand() -> void:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "Стенд"
	var v: VBoxContainer = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(v)
	_tab_container.add_child(scroll)

	_stand_btn = CheckButton.new()
	_stand_btn.text = "1. Крепление стенда установлено"
	_stand_btn.toggled.connect(func(on: bool) -> void:
		if not _syncing_ui:
			stand_toggled.emit(on)
	)
	v.add_child(_stand_btn)

	var v_row: HBoxContainer = HBoxContainer.new()
	var vl: Label = Label.new()
	vl.text = "2. Сосуд: "
	_vessel_opt = OptionButton.new()
	_vessel_opt.add_item(CareerData.get_vessel_label_ru(JamJarParams.VesselType.ALUMINUM_CAN), 0)
	_vessel_opt.add_item(CareerData.get_vessel_label_ru(JamJarParams.VesselType.GLASS_JAR), 1)
	_vessel_opt.add_item(CareerData.get_vessel_label_ru(JamJarParams.VesselType.STEEL_CAN), 2)
	_vessel_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_ui:
			vessel_selected.emit(idx)
	)
	v_row.add_child(vl)
	v_row.add_child(_vessel_opt)
	v.add_child(v_row)

	var l_row: HBoxContainer = HBoxContainer.new()
	var ll: Label = Label.new()
	ll.text = "3. Крышка / горловина: "
	_lid_opt = OptionButton.new()
	_lid_opt.add_item(CareerData.get_lid_label_ru(JamJarParams.LidPreset.STANDARD), 0)
	_lid_opt.add_item(CareerData.get_lid_label_ru(JamJarParams.LidPreset.WIDE_THROAT), 1)
	_lid_opt.add_item(CareerData.get_lid_label_ru(JamJarParams.LidPreset.LONG_NECK), 2)
	_lid_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_ui:
			lid_selected.emit(idx)
	)
	l_row.add_child(ll)
	l_row.add_child(_lid_opt)
	v.add_child(l_row)

	var fc_row: HBoxContainer = HBoxContainer.new()
	var fcl: Label = Label.new()
	fcl.text = "4. Начальная заправка топлива: "
	_fuel_charge_slider = HSlider.new()
	_fuel_charge_slider.min_value = 0.0
	_fuel_charge_slider.max_value = 25.0
	_fuel_charge_slider.step = 1.0
	_fuel_charge_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fuel_charge_slider.value_changed.connect(func(val: float) -> void:
		if not _syncing_ui:
			fuel_charge_changed.emit(val / 1000.0)
	)
	_fuel_charge_val_lbl = Label.new()
	_fuel_charge_val_lbl.text = "15.0 г"
	fc_row.add_child(fcl)
	fc_row.add_child(_fuel_charge_slider)
	fc_row.add_child(_fuel_charge_val_lbl)
	v.add_child(fc_row)

	var thr_row: HBoxContainer = HBoxContainer.new()
	var thr_lbl: Label = Label.new()
	thr_lbl.text = "5. Подготовка смеси / подача: "
	_throttle_slider = HSlider.new()
	_throttle_slider.min_value = 0.0
	_throttle_slider.max_value = 100.0
	_throttle_slider.step = 1.0
	_throttle_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_throttle_slider.value_changed.connect(func(val: float) -> void:
		if not _syncing_ui:
			throttle_changed.emit(val / 100.0)
	)
	_throttle_val_lbl = Label.new()
	_throttle_val_lbl.text = "0 %"
	thr_row.add_child(thr_lbl)
	thr_row.add_child(_throttle_slider)
	thr_row.add_child(_throttle_val_lbl)
	v.add_child(thr_row)

	var hint_mix: Label = Label.new()
	hint_mix.text = "Подсказка: < 16 % — бедная (нет пуска), ~35–55 % — рабочая, > 80 % — залив и копоть."
	hint_mix.add_theme_font_size_override("font_size", 11)
	hint_mix.modulate = Color(0.75, 0.84, 0.90)
	v.add_child(hint_mix)

	_igniter_btn = CheckButton.new()
	_igniter_btn.text = "6. Искра зажигания"
	_igniter_btn.toggled.connect(func(on: bool) -> void:
		if not _syncing_ui:
			igniter_toggled.emit(on)
	)
	v.add_child(_igniter_btn)

	_cutaway_btn = CheckButton.new()
	_cutaway_btn.text = "Режим разреза (просвечивание металлических сосудов + поля потока)"
	_cutaway_btn.toggled.connect(func(on: bool) -> void:
		if not _syncing_ui:
			cutaway_toggled.emit(on)
	)
	v.add_child(_cutaway_btn)

	var slow_row: HBoxContainer = HBoxContainer.new()
	var slow_lbl: Label = Label.new()
	slow_lbl.text = "Скорость времени: "
	_slow_opt = OptionButton.new()
	_slow_opt.add_item("1× (реальное)", 0)
	_slow_opt.add_item("1/10 (замедление)", 1)
	_slow_opt.add_item("1/100 (сверхзамедление)", 2)
	_slow_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_ui:
			slow_motion_selected.emit(idx)
	)
	slow_row.add_child(slow_lbl)
	slow_row.add_child(_slow_opt)
	v.add_child(slow_row)

	var st_row: HBoxContainer = HBoxContainer.new()
	_strobe_btn = CheckButton.new()
	_strobe_btn.text = "Стробоскоп"
	_strobe_btn.toggled.connect(func(on: bool) -> void:
		if not _syncing_ui:
			strobe_toggled.emit(on)
	)
	_strobe_slider = HSlider.new()
	_strobe_slider.min_value = 0.0
	_strobe_slider.max_value = 359.0
	_strobe_slider.step = 1.0
	_strobe_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_strobe_slider.value_changed.connect(func(val: float) -> void:
		if not _syncing_ui:
			strobe_phase_changed.emit(val)
	)
	_strobe_val_lbl = Label.new()
	_strobe_val_lbl.text = "90°"
	st_row.add_child(_strobe_btn)
	st_row.add_child(_strobe_slider)
	st_row.add_child(_strobe_val_lbl)
	v.add_child(st_row)

	var refuel_btn: Button = Button.new()
	refuel_btn.text = "Дозаправить резервуар"
	refuel_btn.pressed.connect(func() -> void: refuel_requested.emit())
	v.add_child(refuel_btn)

	# Sandbox virtual geometry sliders (strictly locked until Mission 1!)
	var sep: HSeparator = HSeparator.new()
	v.add_child(sep)
	_sandbox_btn = Button.new()
	_sandbox_btn.text = "Песочница Уровня 1 (сброс и старт)"
	_sandbox_btn.pressed.connect(func() -> void: sandbox_start_requested.emit())
	v.add_child(_sandbox_btn)
	_sandbox_hint = Label.new()
	_sandbox_hint.add_theme_font_size_override("font_size", 11)
	_sandbox_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_sandbox_hint)

	_sb_vol_slider = _add_sb_row(v, "Условный объём камеры:", 0.4, 2.4, 0.05, "0.50 л")
	_sb_vol_lbl = v.get_child(v.get_child_count() - 1).get_child(2) as Label
	_sb_diam_slider = _add_sb_row(v, "Условный диаметр горловины:", 12.0, 30.0, 1.0, "18 мм")
	_sb_diam_lbl = v.get_child(v.get_child_count() - 1).get_child(2) as Label
	_sb_len_slider = _add_sb_row(v, "Условная длина горловины:", 20.0, 70.0, 1.0, "36 мм")
	_sb_len_lbl = v.get_child(v.get_child_count() - 1).get_child(2) as Label


func _add_sb_row(parent: VBoxContainer, label_txt: String, lo: float, hi: float, st: float, init_val: String) -> HSlider:
	var row: HBoxContainer = HBoxContainer.new()
	var l: Label = Label.new()
	l.text = label_txt
	l.custom_minimum_size = Vector2(220.0, 0.0)
	var sl: HSlider = HSlider.new()
	sl.min_value = lo
	sl.max_value = hi
	sl.step = st
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.value_changed.connect(func(_v: float) -> void:
		if not _syncing_ui:
			sandbox_geometry_changed.emit(_sb_vol_slider.value, _sb_diam_slider.value, _sb_len_slider.value)
	)
	var val: Label = Label.new()
	val.text = init_val
	val.custom_minimum_size = Vector2(68.0, 0.0)
	row.add_child(l)
	row.add_child(sl)
	row.add_child(val)
	parent.add_child(row)
	return sl


func _build_tab_career() -> void:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "Карьера"
	_career_vbox = VBoxContainer.new()
	_career_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_career_vbox)
	_tab_container.add_child(scroll)


func _build_tab_journal() -> void:
	var v: VBoxContainer = VBoxContainer.new()
	v.name = "Журнал и рекорды"
	_records_lbl = Label.new()
	v.add_child(_records_lbl)
	var j_lbl: Label = Label.new()
	j_lbl.text = "История событий и замеров:"
	v.add_child(j_lbl)
	_journal_text = RichTextLabel.new()
	_journal_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_journal_text)
	var a_lbl: Label = Label.new()
	a_lbl.text = "Достижения:"
	v.add_child(a_lbl)
	_ach_text = RichTextLabel.new()
	_ach_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_ach_text)
	_tab_container.add_child(v)


func _build_tab_glossary() -> void:
	var v: VBoxContainer = VBoxContainer.new()
	v.name = "Глоссарий"
	_glossary_text = RichTextLabel.new()
	_glossary_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var lines: PackedStringArray = PackedStringArray()
	for entry: Dictionary in CareerData.get_glossary_entries():
		lines.append("[b]%s[/b]\n%s\n" % [str(entry["term"]), str(entry["text"])])
	_glossary_text.bbcode_enabled = true
	_glossary_text.text = "\n".join(lines)
	v.add_child(_glossary_text)
	_tab_container.add_child(v)


func _build_tab_settings() -> void:
	var v: VBoxContainer = VBoxContainer.new()
	v.name = "Настройки"
	var q_row: HBoxContainer = HBoxContainer.new()
	var q_lbl: Label = Label.new()
	q_lbl.text = "Качество графики (Forward+): "
	_quality_opt = OptionButton.new()
	_quality_opt.add_item("Низкое", 0)
	_quality_opt.add_item("Среднее", 1)
	_quality_opt.add_item("Высокое", 2)
	_quality_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_ui:
			quality_selected.emit(idx)
	)
	q_row.add_child(q_lbl)
	q_row.add_child(_quality_opt)
	v.add_child(q_row)

	var vol_row: HBoxContainer = HBoxContainer.new()
	var vol_lbl: Label = Label.new()
	vol_lbl.text = "Громкость звука: "
	_vol_slider = HSlider.new()
	_vol_slider.min_value = 0.0
	_vol_slider.max_value = 100.0
	_vol_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vol_slider.value_changed.connect(func(val: float) -> void:
		if not _syncing_ui:
			volume_changed.emit(val / 100.0)
	)
	vol_row.add_child(vol_lbl)
	vol_row.add_child(_vol_slider)
	v.add_child(vol_row)

	var note: Label = Label.new()
	note.text = "Все клавиши берутся из Input Map (project.godot).\nТолько образовательные виртуальные модели — без инструкций для реального изготовления."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.modulate = Color(0.75, 0.80, 0.86)
	v.add_child(note)
	_tab_container.add_child(v)


func _build_summary_modal() -> void:
	_summary_modal = ColorRect.new()
	_summary_modal.color = Color(0.02, 0.035, 0.055, 0.94)
	_summary_modal.anchor_right = 1.0
	_summary_modal.anchor_bottom = 1.0
	add_child(_summary_modal)

	var center: CenterContainer = CenterContainer.new()
	center.anchor_right = 1.0
	center.anchor_bottom = 1.0
	_summary_modal.add_child(center)

	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.045, 0.075, 0.11, 0.96), Color(0.32, 0.78, 0.56, 0.88), 22.0, 18.0))
	card.custom_minimum_size = Vector2(640.0, 390.0)
	center.add_child(card)

	var v: VBoxContainer = VBoxContainer.new()
	card.add_child(v)

	var title: Label = Label.new()
	title.text = "Уровень 1 завершён — Итоги"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.modulate = Color(0.45, 1.0, 0.65)
	v.add_child(title)

	_summary_body = Label.new()
	_summary_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_summary_body)

	var btn_row: HBoxContainer = HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var btn_close: Button = Button.new()
	btn_close.text = "Продолжить в песочнице"
	btn_close.pressed.connect(func() -> void:
		hide_summary_screen()
		resume_requested.emit()
	)
	btn_row.add_child(btn_close)
	v.add_child(btn_row)
