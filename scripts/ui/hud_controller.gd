class_name HudController
extends CanvasLayer

## Modern dark-slate Russian laboratory UI inspired by precision aerospace test stands:
##   - Welcoming onboarding card introducing the player to JetPulse stages & 3-step workflow
##   - Compact top-left live step-by-step objective strip + mini mission progress bars
##   - Sleek right-side telemetry card: status dot, 2×3 KPI metric tiles, visual mixture bar, oscilloscope
##   - Compact bottom action dock with keycap pills & dynamic active mode highlights
##   - Restyled workbench/career/settings drawer (Esc), glass debrief card, & summary KPI modal
## Passive HUD elements ALWAYS use MOUSE_FILTER_IGNORE so FP mouse look never locks up.

signal welcome_dismissed
signal resume_requested
signal reset_requested
signal refuel_requested
signal stand_toggled(installed: bool)
signal assemble_all_requested
signal vessel_selected(vessel_type: int)
signal lid_selected(lid_preset: int)
signal fuel_charge_changed(mass_kg: float)
signal throttle_changed(value: float)
signal igniter_toggled(active: bool)
signal sandbox_geometry_changed(vol_l: float, diam_mm: float, len_mm: float)
signal cutaway_toggled(active: bool)
signal lights_toggled(on: bool)
signal particle_density_selected(preset: int)
signal slow_motion_selected(scale_idx: int)
signal strobe_toggled(active: bool)
signal strobe_phase_changed(deg: float)
signal quality_selected(preset: int)
signal sdfgi_toggled(enabled: bool)
signal volume_changed(vol: float)
signal csv_export_requested
signal glass_explanation_confirmed
signal utube_lesson_confirmed
signal level_switch_requested(level_id: int)
signal utube_material_selected(m_type: int)
signal utube_length_selected(preset: int)
signal utube_geometry_changed(len_m: float, ratio: float, diam_mm: float)
signal valved_lesson_confirmed
signal valved_preset_selected(preset: int)
signal valved_replace_requested(preset: int)
signal valved_inspect_requested
signal valved_geometry_changed(len_m: float, stiff_mult: float, area_mult: float)
signal turbine_preset_selected(preset_id: int)
signal turbine_starter_toggled(active: bool)
signal turbine_oil_pump_toggled(on: bool)
signal turbine_fuel_changed(val: float)
signal turbine_intake_throttle_changed(val: float)
signal turbine_load_demand_changed(val: float)
signal turbine_lesson_confirmed
signal turbine_surge_acknowledged
signal turbojet_preset_selected(preset_id: int)
signal turbojet_starter_toggled(active: bool)
signal turbojet_cutoff_toggled(cut: bool)
signal turbojet_throttle_changed(val: float)
signal turbojet_intake_throttle_changed(val: float)
signal turbojet_governor_toggled(on: bool)
signal turbojet_hot_start_clear_requested
signal turbojet_sandbox_changed(active: bool, noz_area: float, pr_mult: float, inertia_mult: float)
signal turbojet_lesson_confirmed
signal debrief_visibility_changed(visible: bool)
signal sandbox_start_requested
signal quit_requested

const COL_BG: Color = Color(0.062, 0.072, 0.088, 0.90)
const COL_BG_DEEP: Color = Color(0.042, 0.050, 0.062, 0.94)
const COL_TILE: Color = Color(0.095, 0.110, 0.132, 0.86)
const COL_BORDER: Color = Color(1.0, 1.0, 1.0, 0.10)
const COL_AMBER: Color = Color(0.95, 0.65, 0.22)
const COL_MINT: Color = Color(0.24, 0.89, 0.71)
const COL_CORAL: Color = Color(0.91, 0.33, 0.27)
const COL_CYAN: Color = Color(0.32, 0.84, 0.98)
const COL_TEXT: Color = Color(0.93, 0.95, 0.97)
const COL_MUTED: Color = Color(0.56, 0.62, 0.70)

var _crosshair: Control
var _prompt_pill: PanelContainer
var _prompt_lbl: Label
var _dock_bar: PanelContainer
var _dock_capture_chip: PanelContainer
var _dock_cut_lbl: Label
var _dock_lights_lbl: Label
var _dock_slow_lbl: Label
var _dock_strobe_lbl: Label
var _mode_pill: PanelContainer
var _mode_lbl: Label
var _legend_pill: PanelContainer
var _legend_lbl: Label

# Top-left compact objective & missions card
var _obj_card: PanelContainer
var _obj_eye_lbl: Label
var _tele_card: PanelContainer
var _step_lbl: Label
var _asm_stand_lbl: Label
var _asm_vessel_lbl: Label
var _asm_lid_lbl: Label
var _m1_bar: ProgressBar
var _m1_txt: Label
var _m1_title: Label
var _m2_bar: ProgressBar
var _m2_txt: Label
var _m2_title: Label
var _m3_bar: ProgressBar
var _m3_txt: Label
var _m3_title: Label
var _m4_vbox: VBoxContainer
var _m4_bar: ProgressBar
var _m4_txt: Label
var _m4_title: Label
var active_level: int = 1

# Right-side KPI telemetry card
var _status_dot: ColorRect
var _status_lbl: Label
var _vessel_chip_lbl: Label
var _kpi_freq: Label
var _kpi_thrust: Label
var _kpi_press: Label
var _kpi_wall: Label
var _kpi_fuel: Label
var _kpi_soot: Label
var _kpi_press_lbl: Label
var _kpi_wall_lbl: Label
var _osc_legend_lbl: Label
var _mix_marker: ColorRect
var _mix_val_lbl: Label
var _osc: OscilloscopeWidget

# Toast & debrief
var _toast_pill: PanelContainer
var _toast_lbl: Label
var _toast_timer: float = 0.0
var _debrief_panel: PanelContainer
var _debrief_title: Label
var _debrief_body: Label
var _debrief_ack_btn: Button

# Welcome onboarding modal (shown at startup)
var _welcome_modal: ColorRect
var _welcome_open: bool = true

# Mission-complete summary modal
var _summary_modal: ColorRect
var _summary_title: Label
var _summary_thrust: Label
var _summary_freq: Label
var _summary_temp: Label
var _summary_body: Label

# Pause / workbench drawer root
var _overlay: Control
var _tab_container: TabContainer
var _dev_level_opt: OptionButton
var _l1_bench_box: VBoxContainer
var _l2_bench_box: VBoxContainer
var _l2_mat_opt: OptionButton
var _l2_len_opt: OptionButton
var _l2_sb_len_slider: HSlider
var _l2_sb_len_lbl: Label
var _l2_sb_ratio_slider: HSlider
var _l2_sb_ratio_lbl: Label
var _l2_sb_diam_slider: HSlider
var _l2_sb_diam_lbl: Label
var _l2_sb_hint: Label
var _l3_bench_box: VBoxContainer
var _l3_preset_opt: OptionButton
var _l3_replace_opt: OptionButton
var _l3_sb_len_slider: HSlider
var _l3_sb_len_lbl: Label
var _l3_sb_stiff_slider: HSlider
var _l3_sb_stiff_lbl: Label
var _l3_sb_area_slider: HSlider
var _l3_sb_area_lbl: Label
var _l3_sb_hint: Label
var _l4_bench_box: VBoxContainer
var _l4_preset_opt: OptionButton
var _l4_starter_btn: CheckButton
var _l4_oil_btn: CheckButton
var _l4_fuel_slider: HSlider
var _l4_fuel_lbl: Label
var _l4_intake_slider: HSlider
var _l4_intake_lbl: Label
var _l4_load_slider: HSlider
var _l4_load_lbl: Label
var _l4_surge_ack_btn: Button
var _l4_hint_lbl: Label
var _turbine_ev_ref: TurbineMissionEvaluator = null
var _turbojet_ev_ref: TurbojetMissionEvaluator = null
var _l5_bench_box: VBoxContainer
var _l5_preset_opt: OptionButton
var _l5_starter_btn: CheckButton
var _l5_cutoff_btn: CheckButton
var _l5_gov_btn: CheckButton
var _l5_thr_slider: HSlider
var _l5_thr_lbl: Label
var _l5_intake_slider: HSlider
var _l5_intake_lbl: Label
var _l5_clear_hot_btn: Button
var _l5_sandbox_btn: CheckButton
var _l5_noz_slider: HSlider
var _l5_noz_lbl: Label
var _l5_pr_slider: HSlider
var _l5_pr_lbl: Label
var _l5_iner_slider: HSlider
var _l5_iner_lbl: Label
var _l5_tutorial_lbl: Label
var _m5_vbox: VBoxContainer
var _m5_bar: ProgressBar
var _m5_txt: Label
var _m5_title: Label
var _compare_lbl: Label
var _inspect_modal: PanelContainer
var _inspect_title: Label
var _inspect_body: Label
var _inspect_replace_opt: OptionButton
var _valved_ev_ref: ValvedMissionEvaluator = null
var _stand_btn: CheckButton
var _vessel_opt: OptionButton
var _lid_opt: OptionButton
var _fuel_charge_slider: HSlider
var _fuel_charge_val_lbl: Label
var _throttle_slider: HSlider
var _throttle_val_lbl: Label
var _igniter_btn: CheckButton
var _cutaway_btn: CheckButton
var _lights_btn: CheckButton
var _hazard_lbl: Label
var _strobe_btn: CheckButton
var _strobe_slider: HSlider
var _strobe_val_lbl: Label
var _slow_opt: OptionButton
var _quality_opt: OptionButton
var _particle_opt: OptionButton
var _sdfgi_btn: CheckButton
var _vol_slider: HSlider

# Sandbox geometry sliders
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
var _utube_ev_ref: UTubeMissionEvaluator = null
var _l1_ev_ref: MissionEvaluator = null


func _ready() -> void:
	layer = 10
	_build_hud()
	_build_overlay()
	_build_summary_modal()
	_build_welcome_modal()
	_overlay.visible = false
	_summary_modal.visible = false
	_set_hud_chrome_visible(false)


func set_active_level(level_id: int) -> void:
	active_level = clampi(level_id, 1, 5)
	if _osc != null:
		_osc.is_utube_mode = (active_level == 2)
		_osc.is_valved_mode = (active_level == 3)
		_osc.is_turbine_mode = (active_level == 4)
		_osc.is_turbojet_mode = (active_level == 5)
	if _obj_eye_lbl != null:
		if active_level == 5:
			_obj_eye_lbl.text = "УРОВЕНЬ 5 · МАЛЫЙ ТРД (ФИНАЛ)"
		elif active_level == 4:
			_obj_eye_lbl.text = "УРОВЕНЬ 4 · ГАЗОВАЯ ТУРБИНА"
		elif active_level == 3:
			_obj_eye_lbl.text = "УРОВЕНЬ 3 · КЛАПАННЫЙ ПуВРД"
		elif active_level == 2:
			_obj_eye_lbl.text = "УРОВЕНЬ 2 · U-ТРУБА"
		else:
			_obj_eye_lbl.text = "УРОВЕНЬ 1 · БАНКА"
	if _m4_vbox != null:
		_m4_vbox.visible = (active_level >= 2)
	if _m5_vbox != null:
		_m5_vbox.visible = (active_level >= 4)
	if _compare_lbl != null:
		_compare_lbl.visible = (active_level == 3)
	if _l1_bench_box != null:
		_l1_bench_box.visible = (active_level == 1)
	if _l2_bench_box != null:
		_l2_bench_box.visible = (active_level == 2)
	if _l3_bench_box != null:
		_l3_bench_box.visible = (active_level == 3)
	if _l4_bench_box != null:
		_l4_bench_box.visible = (active_level == 4)
	if _l5_bench_box != null:
		_l5_bench_box.visible = (active_level == 5)
	if _kpi_press_lbl != null:
		if active_level == 5:
			_kpi_press_lbl.text = "PR / Mach"
		elif active_level == 4:
			_kpi_press_lbl.text = "PR / Масло"
		else:
			_kpi_press_lbl.text = "ΔP кл. / Утечка" if active_level == 3 else ("ΔP изгиб" if active_level == 2 else "Давление")
	if _kpi_wall_lbl != null:
		if active_level == 5:
			_kpi_wall_lbl.text = "TIT / EGT °C"
		elif active_level == 4:
			_kpi_wall_lbl.text = "TIT / EGT °C"
		else:
			_kpi_wall_lbl.text = "Клапан / Уст." if active_level == 3 else ("Изгиб T°" if active_level == 2 else "Стенка")
	if _osc_legend_lbl != null:
		if active_level == 5:
			_osc_legend_lbl.text = "● RPM %   ● PR   ● Тяга Н   ● TIT (780°/960°)"
		elif active_level == 4:
			_osc_legend_lbl.text = "● PR P2/P1   ● RPM   ● TIT (800°/950°)"
		elif active_level == 3:
			_osc_legend_lbl.text = "● ΔP клап.   ● u   ● ход кл.   ● тяга   ● кл. °C"
		elif active_level == 2:
			_osc_legend_lbl.text = "● ΔP изгиб   ● u выхлоп   ● тяга   ● изгиб °C"
		else:
			_osc_legend_lbl.text = "● ΔP   ● v   ● тяга   ● стенка °C"
	if _asm_vessel_lbl != null:
		_asm_vessel_lbl.text = "2–3. Компр./Кам." if active_level >= 4 else ("2. Клапан" if active_level == 3 else ("2. U-труба" if active_level == 2 else "2. Сосуд"))
	if _asm_lid_lbl != null:
		_asm_lid_lbl.text = "4–5. Турб./Сопло" if active_level == 5 else ("4–5. Турб./Масло" if active_level == 4 else ("3–4. Труба/Колл." if active_level == 3 else ("3. Колл." if active_level == 2 else "3. Крышка")))
	if _m1_title != null:
		if active_level == 5:
			_m1_title.text = "Запуск и малый газ"
			_m2_title.text = "Приёмистость и тяга (≥35 Н)"
			_m3_title.text = "Горячий пуск → рестарт"
			_m4_title.text = "Пределы ТРД (разбор)"
			if _m5_title != null:
				_m5_title.text = "Останов и повторный пуск"
		elif active_level == 4:
			_m1_title.text = "Чистый пуск (< 800 °C)"
			_m2_title.text = "Крейсер Брайтона (≥ 4 с)"
			_m3_title.text = "Нагрузка и инерция вала"
			_m4_title.text = "Диагностика помпажа"
			if _m5_title != null:
				_m5_title.text = "Урок темп. / смазки"
		elif active_level == 3:
			_m1_title.text = "Устойчивый пуск (> 5 с)"
			_m2_title.text = "До / после замены клапана"
			_m3_title.text = "Разрез + замедление + осмотр"
			_m4_title.text = "Отказ и отличие от L1/L2"
		elif active_level == 2:
			_m1_title.text = "Захват волны (> 5 с)"
			_m2_title.text = "Длина задаёт тон (≥ 25 %)"
			_m3_title.text = "Двойная тяга ≥ 35 гс (3 с)"
			_m4_title.text = "Разрез и предел металла"
		else:
			_m1_title.text = "Первый запуск (Al > 5 с)"
			_m2_title.text = "Стеклянный урок (термошок)"
			_m3_title.text = "Тяга ≥ 5 гс (3 с)"
	_cached_career_mastered = -1
	_debrief_dismissed_reason = 0
	_last_failure_shown = 0
	if _debrief_panel != null:
		_debrief_panel.visible = false
	if _inspect_modal != null:
		_inspect_modal.visible = false


func get_action_key_label(action_name: StringName) -> String:
	return CareerData.get_action_key_label(action_name)


func hide_welcome_screen() -> void:
	if not _welcome_open:
		return
	_welcome_open = false
	if _welcome_modal != null:
		_welcome_modal.visible = false
	_set_hud_chrome_visible(not _overlay.visible and not _summary_modal.visible)
	welcome_dismissed.emit()


func is_welcome_open() -> bool:
	return _welcome_open


func set_overlay_open(open: bool) -> void:
	_overlay.visible = open
	_set_hud_chrome_visible(not open and not _summary_modal.visible and not _welcome_open)


func is_overlay_open() -> bool:
	return _overlay.visible or _summary_modal.visible or _welcome_open


func _set_hud_chrome_visible(vis: bool) -> void:
	if _crosshair != null:
		_crosshair.visible = vis
	if _dock_bar != null:
		_dock_bar.visible = vis
	if _obj_card != null:
		_obj_card.visible = vis
	if _tele_card != null:
		_tele_card.visible = vis
	if _prompt_pill != null:
		_prompt_pill.visible = vis and _prompt_lbl.text != ""
	if _legend_pill != null and not vis:
		_legend_pill.visible = false


func show_mission_complete_screen(ev: MissionEvaluator) -> void:
	_welcome_open = false
	if _welcome_modal != null:
		_welcome_modal.visible = false
	_overlay.visible = false
	_set_hud_chrome_visible(false)
	if _summary_title != null:
		_summary_title.text = "Уровень 1 завершён"
	_summary_thrust.text = "%.1f гс" % ev.max_avg_thrust_gf
	_summary_freq.text = "%.0f–%.0f Гц" % [ev.min_freq_hz, ev.max_freq_hz]
	_summary_temp.text = "%.0f °C" % ev.max_wall_temp_c
	_summary_body.text = (
		"Все 3 задачи Уровня 1 выполнены. Пик запуска: %.1f гс · сдвиг частоты: %.1f %%.\n" % [ev.max_peak_thrust_gf, ev.max_freq_shift_pct]
		+ "Открыта песочница и Уровень 2 (U-труба Локвуда–Хиллера)!"
	)
	if _debrief_panel != null:
		_debrief_panel.visible = false
	_summary_modal.visible = true


func show_level2_complete_screen(ev2: UTubeMissionEvaluator) -> void:
	_welcome_open = false
	if _welcome_modal != null:
		_welcome_modal.visible = false
	_overlay.visible = false
	_set_hud_chrome_visible(false)
	if _summary_title != null:
		_summary_title.text = "Уровень 2 завершён"
	_summary_thrust.text = "%.1f гс" % ev2.max_avg_thrust_gf
	_summary_freq.text = "%.0f–%.0f Гц" % [ev2.min_freq_hz, ev2.max_freq_hz]
	_summary_temp.text = "%.0f °C" % ev2.max_bend_temp_c
	_summary_body.text = (
		"Все 4 задачи U-трубы Локвуда–Хиллера выполнены! Сдвиг частоты по длине: %.1f %%.\n" % ev2.max_freq_shift_pct
		+ "Уровень 3 (клапанный ПуВРД) разблокирован в карьере (модуль следующего этапа).\n"
		+ "Ограничение: учебная 1D-модель показывает физику λ/2, но не заменяет инженерный расчёт."
	)
	if _debrief_panel != null:
		_debrief_panel.visible = false
	_summary_modal.visible = true


func show_level4_complete_screen(ev4: TurbineMissionEvaluator) -> void:
	_summary_modal.visible = true
	_summary_title.text = "Уровень 4 завершён — Газовая турбина (цикл Брайтона)"
	_summary_thrust.text = "%.0f гс / %.1f кВт" % [ev4.best_thrust_gf, ev4.best_shaft_power_kw]
	_summary_freq.text = "%.0f об/мин" % ev4.best_rpm
	_summary_temp.text = "PR %.2f" % ev4.best_pr
	_summary_body.text = (
		"Вы выполнили все 5 миссий газовой турбины: чистый запуск (< 800 °C), крейсерский режим, "
		+ "отклик на нагрузку, диагностику помпажа и разбор температур/смазки.\n\n"
		+ "Уровень 5 — Малый турбореактивный двигатель (ТРД, финал карьеры) разблокирован!"
	)


func show_career_finale_screen(
	ev1: MissionEvaluator,
	ev2: UTubeMissionEvaluator,
	ev3: ValvedMissionEvaluator,
	ev4: TurbineMissionEvaluator,
	ev5: TurbojetMissionEvaluator,
	save_mgr: SaveManager
) -> void:
	_summary_modal.visible = true
	_summary_title.text = "КАРЬЕРА ЗАВЕРШЕНА — От банки к малому ТРД!"
	var total_missions: int = (
		ev1.completed_missions.size()
		+ ev2.completed_missions.size()
		+ ev3.completed_missions.size()
		+ ev4.completed_missions.size()
		+ ev5.completed_missions.size()
	)
	var total_ach: int = (
		ev1.achievements.size()
		+ ev2.achievements.size()
		+ ev3.achievements.size()
		+ ev4.unlocked_achievements.size()
		+ ev5.unlocked_achievements.size()
	)
	_summary_thrust.text = "%.1f Н (%.2f кгс)" % [ev5.best_thrust_n, ev5.best_thrust_n / 9.80665]
	_summary_freq.text = "%.0f об/мин" % ev5.best_rpm
	_summary_temp.text = "M %.2f · PR %.2f" % [ev5.best_mach, ev5.best_pr]
	_summary_body.text = (
		"Поздравляем — вы прошли весь инженерный путь JetPulse от стеклянной банки до настоящего малого ТРД!\n\n"
		+ "• Уровень 1 (Банка, Гельмгольц): %.1f гс | %.0f Гц | %.0f °C (%d/3 миссий)\n" % [ev1.best_thrust_gf, ev1.best_freq_hz, ev1.best_temp_c, ev1.completed_missions.size()]
		+ "• Уровень 2 (U-труба λ/2): %.1f гс | %.0f Гц | сдвиг %.0f %% (%d/4 миссий)\n" % [ev2.best_thrust_gf, ev2.best_freq_hz, ev2.max_freq_shift_pct, ev2.completed_missions.size()]
		+ "• Уровень 3 (Клапанный ПуВРД λ/4): %.1f гс | %.0f Гц (%d/4 миссий)\n" % [ev3.best_thrust_gf, ev3.best_freq_hz, ev3.completed_missions.size()]
		+ "• Уровень 4 (Турбина Брайтона ТКР): %.0f гс / %.1f кВт | PR %.2f (%d/5 миссий)\n" % [ev4.best_thrust_gf, ev4.best_shaft_power_kw, ev4.best_pr, ev4.completed_missions.size()]
		+ "• Уровень 5 (Малый ТРД): %.1f Н | %.0f об/мин | TIT пик %.0f °C | пусков: %d (%d/5 миссий)\n\n" % [ev5.best_thrust_n, ev5.best_rpm, ev5.best_tit_c, ev5.total_light_offs, ev5.completed_missions.size()]
		+ "Итого: миссий %d/21 · достижений %d · запусков в журнале %d.\n" % [total_missions, total_ach, save_mgr.total_runs]
		+ "Честная граница: редуцированные 0D/1D учебные модели без форсажа, фальшивых скачков Маха и неподдерживаемых отказов."
	)


func update_turbojet_hud(
	s: TurbojetState,
	p: TurbojetParams,
	ev1: MissionEvaluator,
	ev2: UTubeMissionEvaluator,
	ev3: ValvedMissionEvaluator,
	ev4: TurbineMissionEvaluator,
	ev5: TurbojetMissionEvaluator,
	tc: TimeControl,
	save_mgr: SaveManager,
	prompt_ru: String,
	cutaway_on: bool,
	lights_on: bool,
	inspect_lbl: String,
	cursor_free: bool
) -> void:
	_turbojet_ev_ref = ev5
	_turbine_ev_ref = ev4
	if _crosshair != null:
		_crosshair.visible = not cursor_free and not _overlay.visible and not _welcome_open
	if _prompt_pill != null:
		_prompt_pill.visible = (prompt_ru != "" and not _overlay.visible and not _welcome_open)
		_prompt_lbl.text = prompt_ru
	if _dock_capture_chip != null:
		_dock_capture_chip.visible = cursor_free
	if _dock_cut_lbl != null:
		_dock_cut_lbl.text = "%s · Разрез: %s" % [get_action_key_label(&"cutaway"), "ВКЛ" if cutaway_on else "ВЫКЛ"]
		_dock_cut_lbl.modulate = COL_MINT if cutaway_on else COL_TEXT
	if _dock_lights_lbl != null:
		_dock_lights_lbl.text = "%s · Свет: %s" % [get_action_key_label(&"toggle_lights"), "ВКЛ" if lights_on else "ВЫКЛ"]
		_dock_lights_lbl.modulate = COL_AMBER if not lights_on else COL_TEXT
	if _dock_slow_lbl != null:
		var sc: float = tc.get_time_scale()
		_dock_slow_lbl.text = "%s · Скорость: %s" % [get_action_key_label(&"slow_motion"), "1/100" if sc < 0.05 else ("1/10" if sc < 0.5 else "1×")]
	if _dock_strobe_lbl != null:
		_dock_strobe_lbl.text = "%s · Строб: %s" % [get_action_key_label(&"strobe"), "ВКЛ" if tc.strobe_enabled else "ВЫКЛ"]
		_dock_strobe_lbl.modulate = COL_CYAN if tc.strobe_enabled else COL_TEXT
	if _mode_pill != null:
		var show_mode: bool = cutaway_on or tc.strobe_enabled or inspect_lbl != "" or s.intake_crouch_factor > 0.25
		_mode_pill.visible = show_mode
		if s.intake_crouch_factor > 0.25:
			_mode_lbl.text = "Впуск (присед): Δпотока %+.3f кг/с" % s.intake_crouch_airflow_delta
		elif inspect_lbl != "":
			_mode_lbl.text = "Осмотр: " + inspect_lbl
		elif cutaway_on:
			_mode_lbl.text = "Разрез ТРД: 1 Впуск | 2 Компр. | 3 Камера | 4–5 Турб. | 8 Сопло"
		else:
			_mode_lbl.text = "Стробоскоп: %.0f°" % tc.strobe_phase_deg
	if _legend_pill != null:
		_legend_pill.visible = cutaway_on

	_asm_stand_lbl.modulate = COL_MINT if p.stand_installed else COL_MUTED
	_asm_vessel_lbl.modulate = COL_MINT if (p.compressor_installed and p.combustor_installed) else COL_MUTED
	_asm_lid_lbl.modulate = COL_MINT if (p.turbine_installed and p.nozzle_installed) else COL_MUTED

	var phase_ru: String = CareerData.get_turbojet_phase_label_ru(s.phase)
	if not p.is_assembled():
		_step_lbl.text = "Шаг 1: Соберите все 5 узлов ТРД в меню [%s]" % get_action_key_label(&"pause")
	elif s.failed and s.failure_reason == TurbojetState.FailureReason.HOT_START:
		if s.t4_tit_k < p.hot_start_cool_limit_k:
			_step_lbl.text = "Охлаждено (< 250 °C)! Откройте [%s] → «Снять блокировку» и запустите заново" % get_action_key_label(&"pause")
		else:
			_step_lbl.text = "ГОРЯЧИЙ ПУСК: держите отсечку ВКЛ и продувайте стартером (TIT %.0f → 250 °C)" % (s.t4_tit_k - 273.15)
	elif s.failed:
		_step_lbl.text = "Аварийный останов: изучите разбор или нажмите [%s] Сброс" % get_action_key_label(&"reset_experiment")
	elif s.in_surge:
		_step_lbl.text = "ПОМПАЖ (~12 Гц)! Откройте впуск или приберите РУД"
	elif not s.flame_lit:
		_step_lbl.text = "Пуск: стартер ВКЛ → снимите отсечку топлива → искра → РУД 0–10 %"
	elif s.rpm < 38000.0:
		_step_lbl.text = "Разгон: удерживайте стартер до 38k, держите TIT ≤ 780 °C"
	elif s.starter_active:
		_step_lbl.text = "Обороты > 38k — выключите стартер, стабилизируйте малый газ"
	else:
		_step_lbl.text = "%s · %.1f Н (%.2f кгс) · M=%.2f · запас SM %.0f %%" % [phase_ru, s.thrust_n, s.thrust_kgf, s.exhaust_mach, s.surge_margin * 100.0]

	_m1_bar.max_value = 2.5
	_m1_bar.value = 2.5 if ev5.completed_missions.has(TurbojetMissionEvaluator.M1_CLEAN_CYCLE) else clampf(s.idle_stable_s, 0.0, 2.5)
	_m1_txt.text = "✓" if ev5.completed_missions.has(TurbojetMissionEvaluator.M1_CLEAN_CYCLE) else "%.1f/2.5 с" % s.idle_stable_s
	_m2_bar.max_value = 40000.0
	_m2_bar.value = 40000.0 if ev5.completed_missions.has(TurbojetMissionEvaluator.M2_TRANSIENT_THRUST) else clampf(s.transient_max_delta_rpm, 0.0, 40000.0)
	_m2_txt.text = "✓" if ev5.completed_missions.has(TurbojetMissionEvaluator.M2_TRANSIENT_THRUST) else "%.0f Н" % s.peak_thrust_n
	_m3_bar.max_value = 1.0
	_m3_bar.value = 1.0 if ev5.completed_missions.has(TurbojetMissionEvaluator.M3_HOT_START_RECOVERY) else (0.65 if s.hot_start_cooled else (0.35 if s.hot_start_occurred else 0.0))
	_m3_txt.text = "✓" if ev5.completed_missions.has(TurbojetMissionEvaluator.M3_HOT_START_RECOVERY) else ("охл." if s.hot_start_cooled else ("пуск!" if s.hot_start_occurred else "—"))
	_m4_bar.max_value = 1.0
	_m4_bar.value = 1.0 if ev5.completed_missions.has(TurbojetMissionEvaluator.M4_LIMITS_DIAG) else 0.0
	_m4_txt.text = "✓" if ev5.completed_missions.has(TurbojetMissionEvaluator.M4_LIMITS_DIAG) else "—"
	if _m5_bar != null:
		_m5_bar.max_value = 1.0
		_m5_bar.value = 1.0 if ev5.completed_missions.has(TurbojetMissionEvaluator.M5_SHUTDOWN_RESTART) else (0.6 if s.shutdown_cooled_below_18k else (0.3 if s.saw_shutdown_from_run else 0.0))
		_m5_txt.text = "✓" if ev5.completed_missions.has(TurbojetMissionEvaluator.M5_SHUTDOWN_RESTART) else ("<18k" if s.shutdown_cooled_below_18k else "—")

	_status_lbl.text = phase_ru
	_status_dot.color = COL_CORAL if (s.failed or s.in_surge) else (COL_MINT if s.flame_lit else (COL_AMBER if s.starter_active else COL_MUTED))
	_vessel_chip_lbl.text = "%s · %s" % [CareerData.get_turbojet_preset_short_ru(p.preset), "ECU ВКЛ" if p.governor_enabled else "ECU ВЫКЛ"]
	_kpi_freq.text = "%.0f об/мин (%.0f%%)" % [s.rpm, s.n_norm * 100.0]
	_kpi_thrust.text = "%.1f Н (%.2f кгс)" % [s.thrust_n, s.thrust_kgf]
	_kpi_press.text = "PR %.2f · M %.2f" % [s.pressure_ratio, s.exhaust_mach]
	_kpi_wall.text = "%.0f / %.0f °C" % [s.t4_tit_k - 273.15, s.t5_egt_k - 273.15]
	_kpi_fuel.text = "%.0f г · %.2f г/с" % [s.fuel_remaining_kg * 1000.0, s.mdot_fuel_kg_s * 1000.0]
	_kpi_soot.text = "SM %.0f%% · %s" % [s.surge_margin * 100.0, "Узк.сопл" if s.exhaust_choked else "Дозв."]

	var phi_pos: float = clampf(s.equivalence_ratio / 1.2, 0.0, 1.0)
	_mix_marker.anchor_left = phi_pos
	_mix_marker.anchor_right = phi_pos
	_mix_val_lbl.text = "φ %.2f · %s" % [s.equivalence_ratio, "ГОРИТ" if s.flame_lit else ("ОТСЕЧКА" if s.fuel_cutoff else "НЕТ ПЛАМЕНИ")]

	if _osc != null:
		var rn: PackedFloat32Array = PackedFloat32Array(); rn.resize(s.rpm_trace.size())
		var pn: PackedFloat32Array = PackedFloat32Array(); pn.resize(s.pr_trace.size())
		var tn: PackedFloat32Array = PackedFloat32Array(); tn.resize(s.tit_trace.size())
		var fn_a: PackedFloat32Array = PackedFloat32Array(); fn_a.resize(s.thrust_trace.size())
		for i: int in range(s.rpm_trace.size()):
			rn[i] = s.rpm_trace[i] / maxf(1.0, p.max_rpm)
			pn[i] = (s.pr_trace[i] - 1.0) / 2.6
			tn[i] = s.tit_trace[i] / 1200.0
			fn_a[i] = s.thrust_trace[i] / 100.0
		_osc.update_turbojet_waveforms(rn, pn, tn, fn_a, s.in_surge)

	if s.failed and s.failure_reason != TurbojetState.FailureReason.NONE:
		if s.failure_reason != _debrief_dismissed_reason and not _debrief_panel.visible:
			_last_failure_shown = s.failure_reason
			var ft: Dictionary = CareerData.get_turbojet_failure_text(s.failure_reason)
			_debrief_title.text = str(ft.get("title", "Аварийный останов ТРД"))
			_debrief_body.text = str(ft.get("body", ""))
			_debrief_panel.visible = true
			debrief_visibility_changed.emit(true)

	if _overlay.visible:
		_syncing_ui = true
		_dev_level_opt.selected = 4
		_stand_btn.button_pressed = p.stand_installed
		_l5_preset_opt.selected = _l5_preset_opt.get_item_index(p.preset)
		_hazard_lbl.text = CareerData.get_turbojet_hazard_ru(p.preset)
		_hazard_lbl.visible = not _hazard_lbl.text.is_empty()
		_l5_starter_btn.button_pressed = p.starter_active
		_l5_cutoff_btn.button_pressed = p.fuel_cutoff
		_l5_gov_btn.button_pressed = p.governor_enabled
		_l5_thr_slider.value = p.throttle
		_l5_thr_lbl.text = "%.0f %%" % (p.throttle * 100.0)
		_l5_intake_slider.value = p.intake_throttle
		_l5_intake_lbl.text = "%.0f %%" % (p.intake_throttle * 100.0)
		var can_clear_hot: bool = (s.failed and s.failure_reason == TurbojetState.FailureReason.HOT_START and s.t4_tit_k < p.hot_start_cool_limit_k)
		_l5_clear_hot_btn.visible = (s.failed and s.failure_reason == TurbojetState.FailureReason.HOT_START)
		_l5_clear_hot_btn.disabled = not can_clear_hot
		_l5_clear_hot_btn.text = "Снять блокировку горячего пуска (готово!)" if can_clear_hot else "Охладите продувкой: TIT %.0f → <250 °C" % (s.t4_tit_k - 273.15)
		var sb_open: bool = ev5.is_sandbox_unlocked()
		_l5_sandbox_btn.disabled = not sb_open
		_l5_sandbox_btn.button_pressed = p.sandbox_active
		_l5_noz_slider.editable = sb_open and p.sandbox_active
		_l5_pr_slider.editable = sb_open and p.sandbox_active
		_l5_iner_slider.editable = sb_open and p.sandbox_active
		_l5_noz_slider.value = p.sandbox_nozzle_area_m2 * 10000.0
		_l5_noz_lbl.text = "%.1f см²" % (p.sandbox_nozzle_area_m2 * 10000.0)
		_l5_pr_slider.value = p.sandbox_pr_mult
		_l5_pr_lbl.text = "%.2f×" % p.sandbox_pr_mult
		_l5_iner_slider.value = p.sandbox_inertia_mult
		_l5_iner_lbl.text = "%.2f×" % p.sandbox_inertia_mult
		_igniter_btn.button_pressed = p.igniter_active
		_cutaway_btn.button_pressed = cutaway_on
		_lights_btn.button_pressed = lights_on
		_strobe_btn.button_pressed = tc.strobe_enabled
		_syncing_ui = false
		_rebuild_career_panel(ev1)
		_rebuild_journal(save_mgr)
		_rebuild_achievements(ev1)


func update_turbine_hud(
	s: TurbineState,
	p: TurbineParams,
	ev1: MissionEvaluator,
	ev2: UTubeMissionEvaluator,
	ev3: ValvedMissionEvaluator,
	ev4: TurbineMissionEvaluator,
	tc: TimeControl,
	save_mgr: SaveManager,
	prompt_ru: String,
	cutaway_on: bool,
	lights_on: bool,
	inspect_lbl: String,
	cursor_free: bool
) -> void:
	_turbine_ev_ref = ev4
	if _crosshair != null:
		_crosshair.visible = not cursor_free and not _overlay.visible and not _welcome_open
	if _prompt_pill != null:
		_prompt_pill.visible = (prompt_ru != "" and not _overlay.visible and not _welcome_open)
		_prompt_lbl.text = prompt_ru
	if _dock_capture_chip != null:
		_dock_capture_chip.visible = cursor_free
	if _dock_cut_lbl != null:
		_dock_cut_lbl.text = "%s · Разрез: %s" % [get_action_key_label(&"cutaway"), "ВКЛ" if cutaway_on else "ВЫКЛ"]
		_dock_cut_lbl.modulate = COL_MINT if cutaway_on else COL_TEXT
	if _dock_lights_lbl != null:
		_dock_lights_lbl.text = "%s · Свет: %s" % [get_action_key_label(&"toggle_lights"), "ВКЛ" if lights_on else "ВЫКЛ"]
		_dock_lights_lbl.modulate = COL_AMBER if not lights_on else COL_TEXT
	if _dock_slow_lbl != null:
		var sc: float = tc.get_time_scale()
		_dock_slow_lbl.text = "%s · Скорость: %s" % [get_action_key_label(&"slow_motion"), "1/100" if sc < 0.05 else ("1/10" if sc < 0.5 else "1×")]
	if _dock_strobe_lbl != null:
		_dock_strobe_lbl.text = "%s · Строб: %s" % [get_action_key_label(&"strobe"), "ВКЛ" if tc.strobe_enabled else "ВЫКЛ"]
		_dock_strobe_lbl.modulate = COL_CYAN if tc.strobe_enabled else COL_TEXT
	if _mode_pill != null:
		var show_mode: bool = cutaway_on or tc.strobe_enabled or inspect_lbl != "" or s.intake_crouch_factor > 0.25
		_mode_pill.visible = show_mode
		if s.intake_crouch_factor > 0.25:
			_mode_lbl.text = "Впуск (присед): Δпотока %+.3f кг/с" % s.intake_crouch_airflow_delta
		elif inspect_lbl != "":
			_mode_lbl.text = "Осмотр: " + inspect_lbl
		elif cutaway_on:
			_mode_lbl.text = "Разрез: Компрессор | Камера сгорания | Турбина"
		else:
			_mode_lbl.text = "Стробоскоп: %.0f°" % tc.strobe_phase_deg
	if _legend_pill != null:
		_legend_pill.visible = cutaway_on

	# Top-left assembly & mission strips
	_asm_stand_lbl.modulate = COL_MINT if p.stand_installed else COL_MUTED
	_asm_vessel_lbl.modulate = COL_MINT if (p.compressor_installed and p.combustor_installed) else COL_MUTED
	_asm_lid_lbl.modulate = COL_MINT if (p.turbine_installed and p.oil_system_installed) else COL_MUTED

	var phase_ru: String = CareerData.get_turbine_phase_label_ru(s.phase)
	if not p.is_assembled():
		_step_lbl.text = "Шаг 1: Соберите 5 узлов стенда в меню [%s]" % get_action_key_label(&"pause")
	elif s.failed:
		_step_lbl.text = "Аварийный останов: изучите разбор или [%s] Сброс" % get_action_key_label(&"reset_experiment")
	elif s.in_surge:
		_step_lbl.text = "ПОМПАЖ (~11.5 Гц)! Откройте впуск или снизьте нагрузку"
	elif not s.flame_lit:
		_step_lbl.text = "Запуск: масло ВКЛ → стартер → искра → топливо 14–18 %"
	elif s.rpm < 38000.0:
		_step_lbl.text = "Разгон: удерживайте стартер до 38k, следите за TIT ≤ 800 °C"
	elif s.starter_active:
		_step_lbl.text = "Обороты > 38k — выключите стартер и добавляйте топливо/нагрузку"
	else:
		_step_lbl.text = "Режим: %s · PR %.2f · запас помпажа %.0f %%" % [phase_ru, s.pressure_ratio, s.surge_margin * 100.0]

	_m1_bar.max_value = 1.0
	_m1_bar.value = 1.0 if ev4.completed_missions.has(TurbineMissionEvaluator.M1_CLEAN_START) else clampf(s.rpm / 40000.0, 0.0, 0.99)
	_m1_txt.text = "✓" if ev4.completed_missions.has(TurbineMissionEvaluator.M1_CLEAN_START) else "%.0f °C" % (s.start_peak_tit_k - 273.15)
	_m2_bar.max_value = 4.0
	_m2_bar.value = 4.0 if ev4.completed_missions.has(TurbineMissionEvaluator.M2_CRUISE_OUTPUT) else clampf(s.cruise_time_s, 0.0, 4.0)
	_m2_txt.text = "✓" if ev4.completed_missions.has(TurbineMissionEvaluator.M2_CRUISE_OUTPUT) else "%.1f с" % s.cruise_time_s
	_m3_bar.max_value = 2500.0
	_m3_bar.value = 2500.0 if ev4.completed_missions.has(TurbineMissionEvaluator.M3_LOAD_STEP) else clampf(s.load_step_max_delta_rpm, 0.0, 2500.0)
	_m3_txt.text = "✓" if ev4.completed_missions.has(TurbineMissionEvaluator.M3_LOAD_STEP) else "%.0f" % s.load_step_max_delta_rpm
	_m4_bar.max_value = 1.0
	_m4_bar.value = 1.0 if ev4.completed_missions.has(TurbineMissionEvaluator.M4_SURGE_DIAG) else (0.5 if s.ever_surged else 0.0)
	_m4_txt.text = "✓" if ev4.completed_missions.has(TurbineMissionEvaluator.M4_SURGE_DIAG) else ("помпаж!" if s.ever_surged else "—")
	if _m5_bar != null:
		_m5_bar.max_value = 1.0
		_m5_bar.value = 1.0 if ev4.completed_missions.has(TurbineMissionEvaluator.M5_SAFETY_LESSON) else 0.0
		_m5_txt.text = "✓" if ev4.completed_missions.has(TurbineMissionEvaluator.M5_SAFETY_LESSON) else "—"

	# Right-side telemetry KPI card (shaft speed, pressures, temps, fuel state, measured output)
	_status_lbl.text = phase_ru
	_status_dot.color = COL_CORAL if (s.failed or s.in_surge or s.oil_starved) else (COL_MINT if s.running else (COL_AMBER if s.starter_active else COL_MUTED))
	_vessel_chip_lbl.text = "%s · впуск %.0f %%" % [CareerData.get_turbine_preset_short_ru(s.preset), s.intake_throttle * 100.0]
	_kpi_freq.text = "%.0f об/мин" % s.rpm
	_kpi_thrust.text = "%.1f кВт / %.0f гс" % [s.shaft_power_kw, s.thrust_gf]
	_kpi_press.text = "PR %.2f · %d кПа" % [s.pressure_ratio, int(round(s.oil_pressure_kpa))]
	_kpi_wall.text = "%.0f / %.0f °C" % [s.t4_tit_k - 273.15, s.t5_egt_k - 273.15]
	_kpi_fuel.text = "%.0f г · %.2f г/с" % [s.fuel_remaining_kg * 1000.0, s.mdot_fuel_kg_s * 1000.0]
	_kpi_soot.text = "Подш %.0f °C · SM %.0f%%" % [s.bearing_temp_k - 273.15, s.surge_margin * 100.0]

	var phi_pos: float = clampf(s.equivalence_ratio / 1.2, 0.0, 1.0)
	_mix_marker.anchor_left = phi_pos
	_mix_marker.anchor_right = phi_pos
	_mix_val_lbl.text = "φ %.2f · %s" % [s.equivalence_ratio, "ГОРИТ" if s.flame_lit else ("ЗАЛИВ" if s.equivalence_ratio > 1.25 else "НЕТ ПЛАМЕНИ")]

	if _osc != null:
		_osc.update_turbine_waveforms(s.pr_trace, s.tit_trace, s.rpm_trace, s.in_surge, s.trace_cursor)

	# Show debrief modal automatically on causal failure
	if s.failed and s.failure_reason != TurbineState.FailureReason.NONE:
		if s.failure_reason != _debrief_dismissed_reason and not _debrief_panel.visible:
			_last_failure_shown = s.failure_reason
			var ft: Dictionary = CareerData.get_turbine_failure_text(s.failure_reason)
			_debrief_title.text = str(ft.get("title", "Аварийный останов турбины"))
			_debrief_body.text = str(ft.get("body", ""))
			_debrief_panel.visible = true
			debrief_visibility_changed.emit(true)

	# Sync drawer controls if open
	if _overlay.visible:
		_syncing_ui = true
		_dev_level_opt.selected = 3
		_stand_btn.button_pressed = p.stand_installed
		_l4_preset_opt.selected = _l4_preset_opt.get_item_index(p.preset)
		_hazard_lbl.text = CareerData.get_turbine_hazard_ru(p.preset)
		_hazard_lbl.visible = not _hazard_lbl.text.is_empty()
		_l4_oil_btn.button_pressed = p.oil_pump_on
		_l4_starter_btn.button_pressed = p.starter_active
		_l4_fuel_slider.value = p.fuel_valve
		_l4_fuel_lbl.text = "%.0f %%" % (p.fuel_valve * 100.0)
		_l4_intake_slider.value = p.intake_throttle
		_l4_intake_lbl.text = "%.0f %%" % (p.intake_throttle * 100.0)
		_l4_load_slider.value = p.load_demand
		_l4_load_lbl.text = "%.0f %%" % (p.load_demand * 100.0)
		_l4_surge_ack_btn.visible = s.ever_surged and not ev4.completed_missions.has(TurbineMissionEvaluator.M4_SURGE_DIAG)
		_igniter_btn.button_pressed = p.igniter_active
		_throttle_slider.value = p.fuel_valve
		_throttle_val_lbl.text = "%.0f %%" % (p.fuel_valve * 100.0)
		_cutaway_btn.button_pressed = cutaway_on
		_lights_btn.button_pressed = lights_on
		_strobe_btn.button_pressed = tc.strobe_enabled
		_strobe_slider.value = tc.strobe_phase_deg
		_strobe_val_lbl.text = "%.0f°" % tc.strobe_phase_deg
		_slow_opt.selected = tc.scale_index
		_quality_opt.selected = save_mgr.quality_preset
		_particle_opt.selected = save_mgr.particle_density
		_sdfgi_btn.button_pressed = save_mgr.sdfgi_enabled
		_vol_slider.value = save_mgr.master_volume
		_syncing_ui = false

		_records_lbl.text = "Турбина макс.: %.0f об/мин  ·  PR %.2f  ·  %.1f кВт / %.0f гс" % [
			ev4.best_rpm, ev4.best_pr, ev4.best_shaft_power_kw, ev4.best_thrust_gf
		]
		var j_sig4: int = save_mgr.journal.size()
		if j_sig4 != _cached_journal_sig:
			_cached_journal_sig = j_sig4
			_rebuild_journal(save_mgr)
		var a_sig4: int = ev1.achievements.size() + ev2.achievements.size() + ev3.achievements.size() + ev4.unlocked_achievements.size()
		if a_sig4 != _cached_ach_sig:
			_cached_ach_sig = a_sig4
			_rebuild_achievements(ev1)
		var m_sig4: int = ev1.completed_missions.size() * 1000 + ev2.completed_missions.size() * 100 + ev3.completed_missions.size() * 10 + ev4.completed_missions.size()
		if m_sig4 != _cached_career_mastered:
			_cached_career_mastered = m_sig4
			_rebuild_career_panel(ev1)


func show_level3_complete_screen(ev3: ValvedMissionEvaluator) -> void:
	_welcome_open = false
	if _welcome_modal != null:
		_welcome_modal.visible = false
	_overlay.visible = false
	if _inspect_modal != null:
		_inspect_modal.visible = false
	_set_hud_chrome_visible(false)
	if _summary_title != null:
		_summary_title.text = "Уровень 3 завершён"
	_summary_thrust.text = "%.1f гс" % ev3.max_avg_thrust_gf
	_summary_freq.text = "%.0f–%.0f Гц" % [ev3.min_freq_hz, ev3.max_freq_hz]
	_summary_temp.text = "%.0f °C" % ev3.max_valve_temp_c
	_summary_body.text = (
		"Все 4 задачи клапанного ПуВРД (λ/4) выполнены!\n"
		+ "До замены: %.1f гс (утечка %.1f %%) → После замены: %.1f гс (утечка %.1f %%).\n" % [
			ev3.before_thrust_gf, ev3.before_leak_pct, ev3.after_thrust_gf, ev3.after_leak_pct
		]
		+ "Уровень 4 (газовая турбина) разблокирован в карьере (модуль следующего этапа).\n"
		+ "Ограничение: учебная связанная 1D + 1-DOF модель без чертежей и рабочих инструкций."
	)
	if _debrief_panel != null:
		_debrief_panel.visible = false
	_summary_modal.visible = true


func show_valve_inspection_modal(s: ValvedState, p: ValvedParams) -> void:
	if _inspect_modal == null:
		return
	_inspect_title.text = "Осмотр клапана · %s" % CareerData.get_valved_preset_short_ru(s.valve_preset)
	var status_ru: String = "ЦЕЛЫЙ"
	if s.valve_broken:
		status_ru = "НАДЛОМЛЕН ЛЕПЕСТОК!"
	elif s.valve_warped:
		status_ru = "ПЕРЕГРЕТ / ПОКОРОБЛЕН!"
	elif s.valve_fatigue > 0.45 or s.valve_wear > 0.30:
		status_ru = "ИЗНОС / ТРЕЩИНЫ УСТАЛОСТИ"
	_inspect_body.text = (
		"Состояние: %s\n" % status_ru
		+ "Материал: %s  ·  Лимит T°: %.0f °C\n" % [p.valve_label_ru, p.seat_temp_limit_k - 273.15]
		+ "Температура: %.1f °C  ·  Износ посадки: %.0f %%  ·  Усталость: %.0f %%\n" % [
			s.valve_temp_k - 273.15, s.valve_wear * 100.0, s.valve_fatigue * 100.0
		]
		+ "Щель утечки: %.2f мм  ·  Обратный выброс: %.1f %%  ·  Удары: %d\n" % [
			s.valve_leak_gap_mm, s.reverse_leak_frac * 100.0, s.valve_impact_count
		]
		+ "Ход сейчас: %.2f / %.2f мм  ·  Флаттер: %.0f %%" % [
			maxf(0.0, s.valve_pos_m) * 1000.0, p.max_lift_m * 1000.0, s.valve_flutter_norm * 100.0
		]
	)
	_inspect_modal.visible = true


func hide_valve_inspection_modal() -> void:
	if _inspect_modal != null:
		_inspect_modal.visible = false


func is_valve_inspection_open() -> bool:
	return _inspect_modal != null and _inspect_modal.visible


func hide_summary_screen() -> void:
	_summary_modal.visible = false
	_set_hud_chrome_visible(not _overlay.visible and not _welcome_open)


func push_toast(msg: String) -> void:
	if _toast_lbl == null:
		return
	_toast_lbl.text = msg
	_toast_pill.visible = not _welcome_open
	_toast_timer = 3.8


func _process(delta: float) -> void:
	if _toast_pill != null:
		var leg_on: bool = _legend_pill != null and _legend_pill.visible
		var target_top: float = (132.0 if leg_on else 52.0)
		if _toast_pill.offset_top != target_top:
			_toast_pill.offset_top = target_top
			_toast_pill.offset_bottom = target_top + 30.0
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_pill.visible = false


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
	wall_c_hist: PackedFloat32Array,
	lights_on: bool = true
) -> void:
	if s.assembly_complete and _toast_lbl.text.begins_with("Соберите стенд"):
		_toast_pill.visible = false
		_toast_timer = 0.0

	# Dynamic contextual prompt pill right above the dock
	if inspect_on:
		_prompt_lbl.text = "Осмотр: %s  ·  Колесо — зум  ·  [%s] Выход" % [inspect_name, get_action_key_label(&"inspect")]
	elif prompt_ru != "":
		_prompt_lbl.text = "[ЛКМ / %s / %s]  %s" % [get_action_key_label(&"interact"), get_action_key_label(&"pickup"), prompt_ru]
	else:
		_prompt_lbl.text = ""
	_prompt_pill.visible = not is_overlay_open() and _prompt_lbl.text != ""

	# Capture hint chip inside bottom dock
	var needs_capture: bool = (DisplayServer.get_name() != "headless" and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not is_overlay_open())
	_dock_capture_chip.visible = needs_capture

	# Dock active highlights
	_dock_cut_lbl.modulate = COL_AMBER if cutaway_on else COL_TEXT
	if _dock_lights_lbl != null:
		_dock_lights_lbl.modulate = COL_AMBER if not lights_on else COL_TEXT
		_dock_lights_lbl.text = "[%s] Свет %s" % [get_action_key_label(&"toggle_lights"), "ВЫКЛ" if not lights_on else "ВКЛ"]
	var slow_txt: String = "1×"
	if tc.scale_index == 1:
		slow_txt = "1/10×"
	elif tc.scale_index == 2:
		slow_txt = "1/100×"
	_dock_slow_lbl.text = "[%s] %s" % [get_action_key_label(&"slow_motion"), slow_txt]
	_dock_slow_lbl.modulate = COL_AMBER if tc.scale_index > 0 else COL_TEXT
	_dock_strobe_lbl.modulate = COL_AMBER if tc.strobe_enabled else COL_TEXT

	# Active mode badge pill (top center)
	var badges: PackedStringArray = PackedStringArray()
	if cutaway_on:
		badges.append("РАЗРЕЗ")
	if tc.scale_index == 1:
		badges.append("1/10×")
	elif tc.scale_index == 2:
		badges.append("1/100×")
	if tc.strobe_enabled:
		badges.append("СТРОБ %.0f° (%s)" % [tc.strobe_phase_deg, _phase_name_ru(tc.strobe_phase_deg)])
	if inspect_on:
		badges.append("ОСМОТР")
	_mode_lbl.text = "  ·  ".join(badges)
	_mode_pill.visible = not badges.is_empty() and not _welcome_open

	# Russian overlay legends for Cutaway, Slow-Mo, and Strobe (always explain what colors & arrows mean!)
	var legend_parts: PackedStringArray = PackedStringArray()
	if cutaway_on:
		legend_parts.append("РАЗРЕЗ: голуб. −ΔP / красн. +ΔP (%.2f кПа) · частицы: холод. прозрачн. → оранж./бел. (%.0f K) · v=%.1f м/с · ṁ=%.2f г/с · c=%.0f м/с · M=%.2f (дозв.)" % [s.gauge_pressure_pa / 1000.0, s.gas_temp_k, s.exit_velocity_m_s, maxf(absf(s.mass_flow_kg_s), s.nozzle_mass_flow_kg_s) * 1000.0, s.acoustic_speed_m_s, s.exit_mach])
	if tc.strobe_enabled:
		legend_parts.append("СТРОБ %.0f° (%s) · [ / ] — сдвиг фазы ±15°" % [tc.strobe_phase_deg, _phase_name_ru(tc.strobe_phase_deg)])
	if tc.scale_index > 0:
		legend_parts.append("ЗАМЕДЛЕНИЕ %s — волна давления и выхлоп идут в реальной физике" % slow_txt)
	if _legend_pill != null:
		_legend_lbl.text = "\n".join(legend_parts)
		_legend_pill.visible = not legend_parts.is_empty() and not is_overlay_open()

	_asm_stand_lbl.modulate = COL_MINT if s.stand_installed else COL_MUTED
	_asm_vessel_lbl.modulate = COL_MINT if s.vessel_installed else COL_MUTED
	_asm_lid_lbl.modulate = COL_MINT if s.lid_installed else COL_MUTED

	# Guided step-by-step instruction (single crisp human sentence!)
	var m1_done: bool = ev.completed_missions.has(MissionEvaluator.M1_FIRST_RUN)
	var m2_done: bool = ev.completed_missions.has(MissionEvaluator.M2_GLASS_LESSON)
	var m3_done: bool = ev.completed_missions.has(MissionEvaluator.M3_THRUST)
	if not s.stand_installed:
		_step_lbl.text = "Подойдите к верстаку и установите крепление (ЛКМ / E)"
	elif not s.vessel_installed:
		_step_lbl.text = "Возьмите банку слева и поставьте на стенд (F или Esc)"
	elif not s.lid_installed:
		_step_lbl.text = "Наденьте крышку с горловиной справа (F или Esc)"
	elif s.shattered:
		_step_lbl.text = "Стекло разрушено! Прочтите карточку или нажмите F5"
	elif not s.ignited and s.throttle < 0.08:
		_step_lbl.text = "Откройте вентиль подачи топлива (ЛКМ по крану)"
	elif not s.ignited:
		_step_lbl.text = "Нажмите на блок искры слева от стенда для запуска"
	elif not m1_done:
		_step_lbl.text = "Удерживайте работу алюминиевой банки > 5 с (попробуйте [%s] Разрез или [%s] 1/10×)" % [get_action_key_label(&"cutaway"), get_action_key_label(&"slow_motion")]
	elif not m2_done:
		_step_lbl.text = "Поставьте стеклянную банку ([%s] Присед — ближе к пламени) и изучите термошок" % get_action_key_label(&"crouch")
	elif not m3_done:
		_step_lbl.text = "Удерживайте тягу ≥ 5 гс в течение 3 с ([%s] Строб — фаза цикла)" % get_action_key_label(&"strobe")
	else:
		_step_lbl.text = "Уровень 1 пройден! Песочница и экспорт CSV доступны в [%s]" % get_action_key_label(&"pause")

	# Mission progress bars
	_m1_bar.value = minf(s.aluminum_stable_run_s, 5.0)
	_m1_txt.text = "✓" if m1_done else "%.1f/5 с" % minf(s.aluminum_stable_run_s, 5.0)
	_m1_txt.modulate = COL_MINT if m1_done else COL_MUTED

	_m2_bar.value = 1.0 if m2_done else (0.6 if ev.saw_glass_crack else 0.0)
	_m2_txt.text = "✓" if m2_done else ("разбор!" if ev.saw_glass_crack else "ожид.")
	_m2_txt.modulate = COL_MINT if m2_done else (COL_AMBER if ev.saw_glass_crack else COL_MUTED)

	_m3_bar.value = minf(s.max_thrust_hold_5gf_s, 3.0)
	_m3_txt.text = "✓" if m3_done else "%.1f/3 с" % minf(s.max_thrust_hold_5gf_s, 3.0)
	_m3_txt.modulate = COL_MINT if m3_done else COL_MUTED

	# Right-side telemetry status & KPI tiles
	if s.shattered:
		_status_dot.color = COL_CORAL
		_status_lbl.text = "Термошок"
		_status_lbl.modulate = COL_CORAL
	elif s.overheated:
		_status_dot.color = COL_CORAL
		_status_lbl.text = "Перегрев"
		_status_lbl.modulate = COL_CORAL
	elif s.running:
		_status_dot.color = COL_MINT
		_status_lbl.text = "Работает"
		_status_lbl.modulate = COL_TEXT
	elif s.igniter_active:
		_status_dot.color = COL_AMBER
		_status_lbl.text = "Розжиг..."
		_status_lbl.modulate = COL_AMBER
	else:
		_status_dot.color = COL_MUTED
		_status_lbl.text = "Не запущен"
		_status_lbl.modulate = COL_TEXT

	_vessel_chip_lbl.text = "%s · %s" % [
		CareerData.get_vessel_short_ru(s.vessel_type),
		CareerData.get_lid_short_ru(s.lid_preset),
	]
	_kpi_freq.text = "%.0f Гц" % s.pulse_freq_hz
	_kpi_thrust.text = "%.1f гс" % s.avg_thrust_gf
	_kpi_press.text = "%+.2f кПа" % (s.gauge_pressure_pa / 1000.0)
	var wall_c: float = s.wall_inner_temp_k - 273.15
	_kpi_wall.text = "%.0f °C" % wall_c
	_kpi_wall.modulate = COL_CORAL if wall_c > 320.0 else (COL_AMBER if wall_c > 160.0 else COL_TEXT)
	_kpi_fuel.text = "%.0f %%" % (s.fuel_level_frac * 100.0)
	_kpi_soot.text = "%.0f %%" % (s.soot_level * 100.0)

	# Visual mixture gauge marker (φ mapped 0.0 -> 3.0 across 248 px bar)
	var phi_frac: float = clampf(s.equivalence_ratio / 3.0, 0.0, 1.0)
	_mix_marker.position.x = phi_frac * 252.0
	var mix_state_ru: String = CareerData.get_mixture_label_ru(s.mixture_state)
	_mix_val_lbl.text = "φ %.2f · %s" % [s.equivalence_ratio, mix_state_ru]
	_mix_val_lbl.modulate = COL_MINT if (s.equivalence_ratio >= 0.7 and s.equivalence_ratio <= 1.6) else COL_MUTED

	_osc.update_waveforms(dp_hist, v_hist, thrust_hist, wall_c_hist, tc.strobe_enabled, tc.strobe_phase_deg)

	# Failure debrief card (stays open until user clicks «Понятно» — unlocks cursor automatically!)
	var was_debrief: bool = _debrief_panel.visible
	if s.failed and s.failure_reason != JamJarState.FailureReason.NONE:
		if s.failure_reason != _debrief_dismissed_reason:
			if s.failure_reason != _last_failure_shown or not _debrief_panel.visible:
				_last_failure_shown = s.failure_reason
				var ftxt: Dictionary = CareerData.get_failure_text(s.failure_reason)
				_debrief_title.text = str(ftxt.get("title", "Отказ"))
				_debrief_body.text = str(ftxt.get("body", ""))
				_debrief_panel.visible = not _welcome_open
	else:
		_debrief_dismissed_reason = JamJarState.FailureReason.NONE
		_last_failure_shown = JamJarState.FailureReason.NONE
		_debrief_panel.visible = false
	if _debrief_panel.visible != was_debrief:
		debrief_visibility_changed.emit(_debrief_panel.visible)

	# Keep workbench drawer controls synced when visible
	if _overlay.visible:
		_syncing_ui = true
		_stand_btn.button_pressed = s.stand_installed
		for vi: int in range(_vessel_opt.item_count):
			var vid: int = _vessel_opt.get_item_id(vi)
			var ventry: Dictionary = JamJarParams.get_vessel_entry(vid)
			_vessel_opt.set_item_disabled(vi, bool(ventry.get("sandbox_only", false)) and not ev.sandbox_unlocked)
		_vessel_opt.selected = _vessel_opt.get_item_index(s.vessel_type)
		_hazard_lbl.text = CareerData.get_vessel_hazard_ru(s.vessel_type)
		_hazard_lbl.visible = not _hazard_lbl.text.is_empty()
		_lid_opt.selected = s.lid_preset
		_throttle_slider.value = s.throttle
		_throttle_val_lbl.text = "%.0f %%" % (s.throttle * 100.0)
		_igniter_btn.button_pressed = s.igniter_active
		_cutaway_btn.button_pressed = cutaway_on
		_lights_btn.button_pressed = lights_on
		_strobe_btn.button_pressed = tc.strobe_enabled
		_strobe_slider.value = tc.strobe_phase_deg
		_strobe_val_lbl.text = "%.0f°" % tc.strobe_phase_deg
		_slow_opt.selected = tc.scale_index
		_quality_opt.selected = save_mgr.quality_preset
		_particle_opt.selected = save_mgr.particle_density
		_sdfgi_btn.button_pressed = save_mgr.sdfgi_enabled
		_vol_slider.value = save_mgr.master_volume

		_sb_vol_slider.editable = ev.sandbox_unlocked
		_sb_diam_slider.editable = ev.sandbox_unlocked
		_sb_len_slider.editable = ev.sandbox_unlocked
		_sandbox_btn.disabled = not ev.sandbox_unlocked
		_sandbox_hint.text = "Песочница открыта — свободно меняйте геометрию камеры." if ev.sandbox_unlocked else "Выполните миссию «Первый запуск», чтобы открыть песочницу."
		_syncing_ui = false

		_records_lbl.text = "Тяга макс.: %.1f гс  ·  Частоты: %.0f–%.0f Гц  ·  Стенка макс.: %.0f °C" % [
			ev.max_avg_thrust_gf, ev.min_freq_hz, ev.max_freq_hz, ev.max_wall_temp_c
		]
		var j_sig: int = save_mgr.journal.size()
		if j_sig != _cached_journal_sig:
			_cached_journal_sig = j_sig
			_rebuild_journal(save_mgr)
		var a_sig: int = ev.achievements.size()
		if a_sig != _cached_ach_sig:
			_cached_ach_sig = a_sig
			_rebuild_achievements(ev)
		var m_cnt: int = ev.completed_missions.size()
		if m_cnt != _cached_career_mastered:
			_cached_career_mastered = m_cnt
			_rebuild_career_panel(ev)


func update_utube_hud(
	s: UTubeState,
	tc: TimeControl,
	ev2: UTubeMissionEvaluator,
	ev1: MissionEvaluator,
	save_mgr: SaveManager,
	prompt_ru: String,
	cutaway_on: bool,
	inspect_on: bool,
	inspect_name: String,
	dp_hist: PackedFloat32Array,
	u_hist: PackedFloat32Array,
	thrust_hist: PackedFloat32Array,
	bend_c_hist: PackedFloat32Array,
	lights_on: bool = true
) -> void:
	_utube_ev_ref = ev2
	_l1_ev_ref = ev1
	if inspect_on:
		_prompt_lbl.text = "Осмотр: %s  ·  Колесо — зум  ·  [%s] Выход" % [inspect_name, get_action_key_label(&"inspect")]
	elif prompt_ru != "":
		_prompt_lbl.text = "[ЛКМ / %s / %s]  %s" % [get_action_key_label(&"interact"), get_action_key_label(&"pickup"), prompt_ru]
	else:
		_prompt_lbl.text = ""
	_prompt_pill.visible = not is_overlay_open() and _prompt_lbl.text != ""

	var needs_capture: bool = (DisplayServer.get_name() != "headless" and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not is_overlay_open())
	_dock_capture_chip.visible = needs_capture
	_dock_cut_lbl.modulate = COL_AMBER if cutaway_on else COL_TEXT
	if _dock_lights_lbl != null:
		_dock_lights_lbl.modulate = COL_AMBER if not lights_on else COL_TEXT
		_dock_lights_lbl.text = "[%s] Свет %s" % [get_action_key_label(&"toggle_lights"), "ВЫКЛ" if not lights_on else "ВКЛ"]
	var slow_txt: String = "1×"
	if tc.scale_index == 1: slow_txt = "1/10×"
	elif tc.scale_index == 2: slow_txt = "1/100×"
	_dock_slow_lbl.text = "[%s] %s" % [get_action_key_label(&"slow_motion"), slow_txt]
	_dock_slow_lbl.modulate = COL_AMBER if tc.scale_index > 0 else COL_TEXT
	_dock_strobe_lbl.modulate = COL_AMBER if tc.strobe_enabled else COL_TEXT

	var badges: PackedStringArray = PackedStringArray()
	if cutaway_on: badges.append("РАЗРЕЗ λ/2")
	if tc.scale_index == 1: badges.append("1/10×")
	elif tc.scale_index == 2: badges.append("1/100×")
	if tc.strobe_enabled: badges.append("СТРОБ %.0f° (%s)" % [tc.strobe_phase_deg, _phase_name_ru(tc.strobe_phase_deg)])
	if inspect_on: badges.append("ОСМОТР")
	_mode_lbl.text = "  ·  ".join(badges)
	_mode_pill.visible = not badges.is_empty() and not _welcome_open

	var legend_parts: PackedStringArray = PackedStringArray()
	if cutaway_on:
		legend_parts.append("РАЗРЕЗ λ/2: голуб. −ΔP / красн. +ΔP (%.2f кПа) · частицы: холод. → оранж./бел. (%.0f K) · v=%.1f м/с · ṁ=%.2f г/с · c=%.0f м/с · M=%.2f (дозв.)" % [s.p_bend_pa / 1000.0, s.bend_temp_k, s.exit_velocity_m_s, s.mass_flow_kg_s * 1000.0, s.acoustic_speed_m_s, s.exit_mach])
	if tc.strobe_enabled:
		legend_parts.append("СТРОБ %.0f° (%s) · [ / ] — сдвиг фазы ±15°" % [tc.strobe_phase_deg, _phase_name_ru(tc.strobe_phase_deg)])
	if tc.scale_index > 0:
		legend_parts.append("ЗАМЕДЛЕНИЕ %s — 1D стоячая волна идёт в реальной физике" % slow_txt)
	if _legend_pill != null:
		_legend_lbl.text = "\n".join(legend_parts)
		_legend_pill.visible = not legend_parts.is_empty() and not is_overlay_open()

	_asm_stand_lbl.modulate = COL_MINT if s.stand_installed else COL_MUTED
	_asm_vessel_lbl.modulate = COL_MINT if s.tube_installed else COL_MUTED
	_asm_lid_lbl.modulate = COL_MINT if s.manifold_installed else COL_MUTED

	var m1_done: bool = ev2.completed_missions.has(UTubeMissionEvaluator.M1_LOCK_IN)
	var m2_done: bool = ev2.completed_missions.has(UTubeMissionEvaluator.M2_LENGTH_FREQ)
	var m3_done: bool = ev2.completed_missions.has(UTubeMissionEvaluator.M3_DUAL_THRUST)
	var m4_done: bool = ev2.completed_missions.has(UTubeMissionEvaluator.M4_WAVE_AND_LIMIT)
	if not s.stand_installed:
		_step_lbl.text = "Установите раму U-стенда (ЛКМ / E или Esc → Собрать всё)"
	elif not s.tube_installed:
		_step_lbl.text = "Возьмите U-трубу слева и поставьте на раму (F или Esc)"
	elif not s.manifold_installed:
		_step_lbl.text = "Установите топливно-искровой коллектор на изгибе (F или Esc)"
	elif s.overheated:
		_step_lbl.text = "Изгиб перегрелся! Прочтите сравнение или нажмите F5"
	elif not s.ignited and s.throttle < 0.18:
		_step_lbl.text = "Откройте вентиль топлива до ~45 % (ЛКМ по крану)"
	elif not s.ignited:
		_step_lbl.text = "Нажмите на блок искры для захвата стоячей волны λ/2"
	elif not m1_done:
		_step_lbl.text = "Удерживайте стоячую волну > 5 с (присядьте справа у сопел!)"
	elif not m2_done:
		_step_lbl.text = "Сравните короткую (0.85 м) и длинную (1.55 м) U-трубы в [%s]" % get_action_key_label(&"pause")
	elif not m3_done:
		_step_lbl.text = "Удерживайте тягу двух концов ≥ 35 гс в течение 3 с"
	elif not m4_done:
		_step_lbl.text = "Включите [%s] Разрез и изучите перегрев тонкого Al / срыв волны" % get_action_key_label(&"cutaway")
	else:
		_step_lbl.text = "Уровень 2 пройден! Уровень 3 открыт в Карьере"

	_m1_bar.value = minf(s.stable_run_s, 5.0)
	_m1_txt.text = "✓" if m1_done else "%.1f/5 с" % minf(s.stable_run_s, 5.0)
	_m1_txt.modulate = COL_MINT if m1_done else COL_MUTED

	_m2_bar.value = 1.0 if m2_done else minf(0.9, ev2.max_freq_shift_pct / 25.0)
	_m2_txt.text = "✓" if m2_done else "%.0f%%" % ev2.max_freq_shift_pct
	_m2_txt.modulate = COL_MINT if m2_done else (COL_AMBER if (ev2.measured_short_hz > 0.0 or ev2.measured_long_hz > 0.0) else COL_MUTED)

	_m3_bar.value = minf(s.thrust_hold_35gf_s, 3.0)
	_m3_txt.text = "✓" if m3_done else "%.1f/3 с" % minf(s.thrust_hold_35gf_s, 3.0)
	_m3_txt.modulate = COL_MINT if m3_done else COL_MUTED

	_m4_bar.value = 1.0 if m4_done else (0.5 if (ev2.saw_cutaway_running and ev2.saw_failure_lesson) else (0.25 if ev2.saw_cutaway_running else 0.0))
	_m4_txt.text = "✓" if m4_done else ("разбор!" if ev2.saw_failure_lesson else ("разрез ✓" if ev2.saw_cutaway_running else "ожид."))
	_m4_txt.modulate = COL_MINT if m4_done else (COL_AMBER if ev2.saw_cutaway_running else COL_MUTED)

	if s.overheated:
		_status_dot.color = COL_CORAL; _status_lbl.text = "Перегрев"; _status_lbl.modulate = COL_CORAL
	elif s.acoustic_stalled:
		_status_dot.color = COL_CORAL; _status_lbl.text = "Акуст. срыв"; _status_lbl.modulate = COL_CORAL
	elif s.running:
		_status_dot.color = COL_MINT; _status_lbl.text = "Волна λ/2"; _status_lbl.modulate = COL_TEXT
	elif s.igniter_active:
		_status_dot.color = COL_AMBER; _status_lbl.text = "Розжиг..."; _status_lbl.modulate = COL_AMBER
	else:
		_status_dot.color = COL_MUTED; _status_lbl.text = "Не запущен"; _status_lbl.modulate = COL_TEXT

	_vessel_chip_lbl.text = "%s · %.2f м" % [CareerData.get_utube_material_short_ru(s.material_type), s.total_length_m]
	_kpi_freq.text = "%.0f Гц" % s.pulse_freq_hz
	_kpi_thrust.text = "%.1f гс" % s.avg_thrust_gf
	_kpi_press.text = "%+.2f кПа" % (s.p_bend_pa / 1000.0)
	var bend_c: float = s.bend_temp_k - 273.15
	_kpi_wall.text = "%.0f °C" % bend_c
	_kpi_wall.modulate = COL_CORAL if bend_c > 480.0 else (COL_AMBER if bend_c > 240.0 else COL_TEXT)
	_kpi_fuel.text = "%.0f %%" % (s.fuel_level_frac * 100.0)
	_kpi_soot.text = "%.0f %%" % (s.soot_level * 100.0)

	_mix_marker.position.x = clampf(s.equivalence_ratio / 3.0, 0.0, 1.0) * 252.0
	_mix_val_lbl.text = "φ %.2f · %s" % [s.equivalence_ratio, CareerData.get_utube_mixture_label_ru(s.mixture_state)]
	_mix_val_lbl.modulate = COL_MINT if (s.equivalence_ratio >= 0.72 and s.equivalence_ratio <= 1.65) else COL_MUTED

	_osc.update_waveforms(dp_hist, u_hist, thrust_hist, bend_c_hist, tc.strobe_enabled, tc.strobe_phase_deg)

	var was_debrief: bool = _debrief_panel.visible
	if s.failed and s.failure_reason != UTubeState.FailureReason.NONE:
		if s.failure_reason != _debrief_dismissed_reason:
			if s.failure_reason != _last_failure_shown or not _debrief_panel.visible:
				_last_failure_shown = s.failure_reason
				var ftxt: Dictionary = CareerData.get_utube_failure_text(s.failure_reason)
				_debrief_title.text = str(ftxt.get("title", "Отказ"))
				_debrief_body.text = str(ftxt.get("body", ""))
				_debrief_panel.visible = not _welcome_open
	else:
		_debrief_dismissed_reason = 0
		_last_failure_shown = 0
		_debrief_panel.visible = false
	if _debrief_panel.visible != was_debrief:
		debrief_visibility_changed.emit(_debrief_panel.visible)

	if _overlay.visible:
		_syncing_ui = true
		_dev_level_opt.selected = 1
		_stand_btn.button_pressed = s.stand_installed
		for mi: int in range(_l2_mat_opt.item_count):
			var mid: int = _l2_mat_opt.get_item_id(mi)
			var mentry: Dictionary = UTubeParams.get_variant_entry(mid)
			_l2_mat_opt.set_item_disabled(mi, bool(mentry.get("sandbox_only", false)) and not ev2.sandbox_unlocked)
		_l2_mat_opt.selected = _l2_mat_opt.get_item_index(s.material_type)
		_hazard_lbl.text = CareerData.get_utube_hazard_ru(s.material_type)
		_hazard_lbl.visible = not _hazard_lbl.text.is_empty()
		_l2_len_opt.selected = s.length_preset
		_throttle_slider.value = s.throttle
		_throttle_val_lbl.text = "%.0f %%" % (s.throttle * 100.0)
		_igniter_btn.button_pressed = s.igniter_active
		_cutaway_btn.button_pressed = cutaway_on
		_lights_btn.button_pressed = lights_on
		_strobe_btn.button_pressed = tc.strobe_enabled
		_strobe_slider.value = tc.strobe_phase_deg
		_strobe_val_lbl.text = "%.0f°" % tc.strobe_phase_deg
		_slow_opt.selected = tc.scale_index
		_quality_opt.selected = save_mgr.quality_preset
		_particle_opt.selected = save_mgr.particle_density
		_sdfgi_btn.button_pressed = save_mgr.sdfgi_enabled
		_vol_slider.value = save_mgr.master_volume

		_l2_sb_len_slider.value = s.total_length_m
		_l2_sb_len_lbl.text = "%.2f м" % s.total_length_m
		_l2_sb_ratio_slider.value = s.area_ratio
		_l2_sb_ratio_lbl.text = "%.2f" % s.area_ratio
		_l2_sb_diam_slider.value = s.comb_diameter_m * 1000.0
		_l2_sb_diam_lbl.text = "%.0f мм" % (s.comb_diameter_m * 1000.0)
		_l2_sb_len_slider.editable = ev2.sandbox_unlocked
		_l2_sb_ratio_slider.editable = ev2.sandbox_unlocked
		_l2_sb_diam_slider.editable = ev2.sandbox_unlocked
		_l2_sb_hint.text = "Песочница U-трубы открыта — меняйте длину, асимметрию и камеру." if ev2.sandbox_unlocked else "Удержите пульсацию > 5 с (миссия 1), чтобы открыть ползунки."
		_syncing_ui = false

		_records_lbl.text = "U-труба макс.: %.1f гс  ·  Частоты: %.0f–%.0f Гц  ·  Изгиб макс.: %.0f °C" % [
			ev2.max_avg_thrust_gf, ev2.min_freq_hz, ev2.max_freq_hz, ev2.max_bend_temp_c
		]
		var j_sig2: int = save_mgr.journal.size()
		if j_sig2 != _cached_journal_sig:
			_cached_journal_sig = j_sig2
			_rebuild_journal(save_mgr)
		var a_sig2: int = ev2.achievements.size() + ev1.achievements.size()
		if a_sig2 != _cached_ach_sig:
			_cached_ach_sig = a_sig2
			_rebuild_achievements(ev1)
		var m_sig2: int = ev1.completed_missions.size() * 10 + ev2.completed_missions.size()
		if m_sig2 != _cached_career_mastered:
			_cached_career_mastered = m_sig2
			_rebuild_career_panel(ev1)


func update_valved_hud(
	s: ValvedState,
	p: ValvedParams,
	ev1: MissionEvaluator,
	ev2: UTubeMissionEvaluator,
	ev3: ValvedMissionEvaluator,
	tc: TimeControl,
	save_mgr: SaveManager,
	dp_hist: PackedFloat32Array,
	u_hist: PackedFloat32Array,
	valve_hist: PackedFloat32Array,
	thrust_hist: PackedFloat32Array,
	vtemp_hist: PackedFloat32Array,
	prompt_ru: String,
	cutaway_on: bool,
	lights_on: bool,
	inspect_label_ru: String,
	cursor_free: bool
) -> void:
	_l1_ev_ref = ev1
	_utube_ev_ref = ev2
	_valved_ev_ref = ev3

	var k_ign: String = get_action_key_label(&"interact")
	var k_cut: String = get_action_key_label(&"cutaway")
	var k_lgt: String = get_action_key_label(&"toggle_lights")
	var k_slw: String = get_action_key_label(&"slow_motion")
	var k_str: String = get_action_key_label(&"strobe")
	var k_int: String = get_action_key_label(&"interact")

	_dock_cut_lbl.text = "%s Разрез" % k_cut
	_dock_cut_lbl.modulate = COL_MINT if cutaway_on else COL_MUTED
	_dock_lights_lbl.text = "%s Свет" % k_lgt
	_dock_lights_lbl.modulate = COL_TEXT if lights_on else COL_AMBER
	_dock_slow_lbl.text = "%s %s" % [k_slw, ("1×" if tc.scale_index == 0 else ("1/10×" if tc.scale_index == 1 else "1/100×"))]
	_dock_slow_lbl.modulate = COL_CYAN if tc.scale_index > 0 else COL_MUTED
	_dock_strobe_lbl.text = "%s Строб" % k_str
	_dock_strobe_lbl.modulate = COL_AMBER if tc.strobe_enabled else COL_MUTED
	_dock_capture_chip.visible = cursor_free

	_prompt_pill.visible = (not prompt_ru.is_empty()) and (not _overlay.visible) and (not _welcome_open) and (not _summary_modal.visible)
	_prompt_lbl.text = prompt_ru
	_mode_pill.visible = inspect_label_ru != ""
	_mode_lbl.text = "Осмотр: %s" % inspect_label_ru
	_legend_pill.visible = cutaway_on and (not _overlay.visible) and (not _welcome_open)
	_legend_lbl.text = "λ/4 клапан: пучность ΔP у клапана · узел на сопле · cyan впуск · orange утечка"

	# 4-part assembly pills
	_asm_stand_lbl.modulate = COL_MINT if s.stand_installed else COL_MUTED
	_asm_vessel_lbl.modulate = COL_MINT if s.valve_installed else COL_MUTED
	_asm_lid_lbl.modulate = COL_MINT if (s.tube_installed and s.manifold_installed) else COL_MUTED

	var step_txt: String = ""
	if not s.assembly_complete:
		step_txt = "Соберите клапанный стенд (4 детали) или нажмите «Собрать всё сразу» в [%s]." % get_action_key_label(&"pause")
	elif s.valve_broken:
		step_txt = "Лепесток разрушен! Наведите на клапан [%s] или откройте [%s] → Заменить клапан." % [k_int, get_action_key_label(&"pause")]
	elif not s.running:
		step_txt = "Удерживайте [%s] для запуска (подача ~50–60 %%). Осмотр клапана: [%s]." % [k_ign, k_int]
	elif not ev3.completed_missions.has(ValvedMissionEvaluator.M2_COMPARE_VALVE):
		step_txt = "Поработайте на изношенном клапане ≥ 1,5 с, затем замените на новый для сравнения до/после!"
	elif not ev3.completed_missions.has(ValvedMissionEvaluator.M3_SLOWMO_INSPECT):
		step_txt = "Включите [%s] разрез, [%s] 1/10× и осмотрите клапан [%s]." % [k_cut, k_slw, k_int]
	else:
		step_txt = "Все системы работают! Сравните Spring Steel, Titanium и Thin Shim."
	_step_lbl.text = step_txt

	var m1_done: bool = ev3.completed_missions.has(ValvedMissionEvaluator.M1_VALVED_RUN)
	var m2_done: bool = ev3.completed_missions.has(ValvedMissionEvaluator.M2_COMPARE_VALVE)
	var m3_done: bool = ev3.completed_missions.has(ValvedMissionEvaluator.M3_SLOWMO_INSPECT)
	var m4_done: bool = ev3.completed_missions.has(ValvedMissionEvaluator.M4_FAILURE_THEORY)
	_m1_bar.max_value = 5.0; _m1_bar.value = 5.0 if m1_done else minf(5.0, ev3.current_valve_run_s)
	_m1_txt.text = "✓" if m1_done else ("%.1f/5 с" % minf(5.0, ev3.current_valve_run_s))
	_m2_bar.max_value = 1.0; _m2_bar.value = 1.0 if m2_done else (0.5 if ev3.before_captured else 0.0)
	_m2_txt.text = "✓" if m2_done else ("до ✓" if ev3.before_captured else "—")
	_m3_bar.max_value = 1.0; _m3_bar.value = 1.0 if m3_done else ((0.5 if ev3.saw_slowmo_cutaway else 0.0) + (0.5 if ev3.inspected_valve else 0.0))
	_m3_txt.text = "✓" if m3_done else ("разрез" if not ev3.saw_slowmo_cutaway else "осмотр")
	_m4_bar.max_value = 1.0; _m4_bar.value = 1.0 if m4_done else (0.5 if ev3.failure_observed else 0.0)
	_m4_txt.text = "✓" if m4_done else ("урок" if ev3.failure_observed else "—")

	if ev3.before_captured:
		if ev3.after_captured:
			_compare_lbl.text = "До: %.1f гс / утеч. %.1f %%  →  После: %.1f гс / утеч. %.1f %%" % [
				ev3.before_thrust_gf, ev3.before_leak_pct, ev3.after_thrust_gf, ev3.after_leak_pct
			]
		else:
			_compare_lbl.text = "До замены записано: %.1f гс · утечка %.1f %% — теперь замените клапан!" % [
				ev3.before_thrust_gf, ev3.before_leak_pct
			]
	else:
		_compare_lbl.text = "Сравнение: запустите изношенный клапан ≥ 1,5 с, чтобы снять базу «до»."

	_status_dot.color = COL_CORAL if s.failed else (COL_MINT if s.running else COL_AMBER)
	_status_lbl.text = "ОТКАЗ" if s.failed else ("РАБОТА λ/4" if s.running else "ГОТОВ")
	_vessel_chip_lbl.text = "%s · %.2f м" % [CareerData.get_valved_preset_short_ru(s.valve_preset), s.total_length_m]
	_kpi_freq.text = "%.0f Гц" % (s.pulse_freq_hz if s.pulse_freq_hz > 10.0 else s.theoretical_freq_hz)
	_kpi_thrust.text = "%.1f гс" % s.avg_thrust_gf
	_kpi_press.text = "%.1f кПа · %.0f%%" % [s.p_valve_pa / 1000.0, s.reverse_leak_frac * 100.0]
	_kpi_wall.text = "%.0f° · %.0f%%" % [s.valve_temp_k - 273.15, s.valve_fatigue * 100.0]
	_kpi_fuel.text = "%.0f %%" % (s.fuel_level_frac * 100.0)
	_kpi_soot.text = "%.0f %%" % (s.soot_level * 100.0)

	var phi_frac: float = clampf(s.equivalence_ratio / 3.0, 0.0, 1.0)
	_mix_marker.anchor_left = phi_frac; _mix_marker.anchor_right = phi_frac
	_mix_val_lbl.text = "φ %.2f · %s" % [s.equivalence_ratio, CareerData.get_valved_mixture_label_ru(s.mixture_state)]

	_osc.update_waveforms(dp_hist, u_hist, thrust_hist, vtemp_hist, tc.strobe_enabled, tc.strobe_phase_deg, valve_hist)

	if _inspect_modal != null and _inspect_modal.visible:
		show_valve_inspection_modal(s, p)

	var was_debrief: bool = _debrief_panel.visible
	if s.failed and s.failure_reason != ValvedState.FailureReason.NONE:
		if s.failure_reason != _debrief_dismissed_reason:
			if s.failure_reason != _last_failure_shown or not _debrief_panel.visible:
				_last_failure_shown = s.failure_reason
				var ftxt: Dictionary = CareerData.get_valved_failure_text(s.failure_reason)
				_debrief_title.text = str(ftxt.get("title", "Отказ"))
				_debrief_body.text = str(ftxt.get("body", ""))
				_debrief_panel.visible = not _welcome_open
	else:
		_debrief_dismissed_reason = 0
		_last_failure_shown = 0
		_debrief_panel.visible = false
	if _debrief_panel.visible != was_debrief:
		debrief_visibility_changed.emit(_debrief_panel.visible)

	if _overlay.visible:
		_syncing_ui = true
		_dev_level_opt.selected = 2
		_stand_btn.button_pressed = s.stand_installed
		_l3_preset_opt.selected = _l3_preset_opt.get_item_index(s.valve_preset)
		_hazard_lbl.text = CareerData.get_valved_hazard_ru(s.valve_preset)
		_hazard_lbl.visible = not _hazard_lbl.text.is_empty()
		_throttle_slider.value = s.throttle
		_throttle_val_lbl.text = "%.0f %%" % (s.throttle * 100.0)
		_igniter_btn.button_pressed = s.igniter_active
		_cutaway_btn.button_pressed = cutaway_on
		_lights_btn.button_pressed = lights_on
		_strobe_btn.button_pressed = tc.strobe_enabled
		_strobe_slider.value = tc.strobe_phase_deg
		_strobe_val_lbl.text = "%.0f°" % tc.strobe_phase_deg
		_slow_opt.selected = tc.scale_index
		_quality_opt.selected = save_mgr.quality_preset
		_particle_opt.selected = save_mgr.particle_density
		_sdfgi_btn.button_pressed = save_mgr.sdfgi_enabled
		_vol_slider.value = save_mgr.master_volume

		_l3_sb_len_slider.value = p.total_length_m
		_l3_sb_len_lbl.text = "%.2f м" % p.total_length_m
		_l3_sb_stiff_slider.value = p.stiffness_mult
		_l3_sb_stiff_lbl.text = "%.2f×" % p.stiffness_mult
		_l3_sb_area_slider.value = p.area_mult
		_l3_sb_area_lbl.text = "%.2f×" % p.area_mult
		_l3_sb_len_slider.editable = ev3.sandbox_unlocked
		_l3_sb_stiff_slider.editable = ev3.sandbox_unlocked
		_l3_sb_area_slider.editable = ev3.sandbox_unlocked
		_l3_sb_hint.text = "Песочница L3 открыта — меняйте длину трубы, жёсткость лепестков и окно клапана." if ev3.sandbox_unlocked else "Удержите устойчивый пуск > 5 с (миссия 1), чтобы открыть ползунки L3."
		_syncing_ui = false

		_records_lbl.text = "Клапанный макс.: %.1f гс  ·  Частоты: %.0f–%.0f Гц  ·  Клапан макс.: %.0f °C" % [
			ev3.max_avg_thrust_gf, ev3.min_freq_hz, ev3.max_freq_hz, ev3.max_valve_temp_c
		]
		var j_sig3: int = save_mgr.journal.size()
		if j_sig3 != _cached_journal_sig:
			_cached_journal_sig = j_sig3
			_rebuild_journal(save_mgr)
		var a_sig3: int = ev1.achievements.size() + ev2.achievements.size() + ev3.achievements.size()
		if a_sig3 != _cached_ach_sig:
			_cached_ach_sig = a_sig3
			_rebuild_achievements(ev1)
		var m_sig3: int = ev1.completed_missions.size() * 100 + ev2.completed_missions.size() * 10 + ev3.completed_missions.size()
		if m_sig3 != _cached_career_mastered:
			_cached_career_mastered = m_sig3
			_rebuild_career_panel(ev1)


# ------------------------------------------------------------------
# Style helpers (modern dark slate + hairline border + amber accents)
# ------------------------------------------------------------------

static func _make_style(bg: Color, border: Color, radius: float = 12.0, pad_x: float = 14.0, pad_y: float = 10.0, border_w: int = 1) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(int(radius))
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0.0, 2.0)
	return sb


static func _make_bar_style(bg: Color, radius: float = 3.0) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(int(radius))
	return sb


static func _style_button(btn: Button, primary: bool = false) -> void:
	if primary:
		btn.add_theme_stylebox_override("normal", _make_style(COL_AMBER, Color(1.0, 0.80, 0.45, 0.8), 9.0, 18.0, 10.0))
		btn.add_theme_stylebox_override("hover", _make_style(Color(1.0, 0.72, 0.30), Color(1.0, 0.88, 0.62, 0.9), 9.0, 18.0, 10.0))
		btn.add_theme_stylebox_override("pressed", _make_style(Color(0.84, 0.54, 0.14), Color(1.0, 0.72, 0.30), 9.0, 18.0, 10.0))
		btn.add_theme_color_override("font_color", Color(0.08, 0.06, 0.03))
		btn.add_theme_color_override("font_hover_color", Color(0.04, 0.03, 0.01))
	else:
		btn.add_theme_stylebox_override("normal", _make_style(COL_TILE, COL_BORDER, 9.0, 14.0, 9.0))
		btn.add_theme_stylebox_override("hover", _make_style(Color(0.14, 0.16, 0.19, 0.96), Color(1.0, 1.0, 1.0, 0.22), 9.0, 14.0, 9.0))
		btn.add_theme_stylebox_override("pressed", _make_style(Color(0.18, 0.20, 0.24, 0.98), COL_AMBER, 9.0, 14.0, 9.0))
		btn.add_theme_color_override("font_color", COL_TEXT)


func _make_kpi_tile(label_txt: String, init_val: String) -> Dictionary:
	var panel: PanelContainer = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _make_style(COL_TILE, Color(1.0, 1.0, 1.0, 0.06), 8.0, 10.0, 7.0))
	var vb: VBoxContainer = VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 1)
	var lbl: Label = Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = label_txt
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.modulate = COL_MUTED
	vb.add_child(lbl)
	var val: Label = Label.new()
	val.mouse_filter = Control.MOUSE_FILTER_IGNORE
	val.text = init_val
	val.add_theme_font_size_override("font_size", 16)
	val.modulate = COL_TEXT
	vb.add_child(val)
	panel.add_child(vb)
	return {"panel": panel, "val": val, "lbl": lbl}


func _make_mission_row(title_txt: String, max_v: float, fill_col: Color) -> Dictionary:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 3)
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t: Label = Label.new()
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.text = title_txt
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_theme_font_size_override("font_size", 11)
	t.modulate = COL_TEXT
	row.add_child(t)
	var st: Label = Label.new()
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st.add_theme_font_size_override("font_size", 10)
	st.modulate = COL_MUTED
	row.add_child(st)
	vb.add_child(row)
	var bar: ProgressBar = ProgressBar.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.custom_minimum_size = Vector2(0.0, 4.0)
	bar.max_value = max_v
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", _make_bar_style(Color(1.0, 1.0, 1.0, 0.08)))
	bar.add_theme_stylebox_override("fill", _make_bar_style(fill_col))
	vb.add_child(bar)
	return {"vbox": vb, "bar": bar, "txt": st, "title": t}


# ------------------------------------------------------------------
# Build Main HUD
# ------------------------------------------------------------------

func _build_hud() -> void:
	# Minimal dot crosshair
	_crosshair = Control.new()
	_crosshair.anchor_left = 0.5
	_crosshair.anchor_right = 0.5
	_crosshair.anchor_top = 0.5
	_crosshair.anchor_bottom = 0.5
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dot: ColorRect = ColorRect.new()
	dot.color = Color(1.0, 1.0, 1.0, 0.85)
	dot.size = Vector2(4.0, 4.0)
	dot.position = Vector2(-2.0, -2.0)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.add_child(dot)
	add_child(_crosshair)

	# --- Top-Left: Objective + 3 sleek mission progress rows ---
	var obj_card: PanelContainer = PanelContainer.new()
	obj_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	obj_card.add_theme_stylebox_override("panel", _make_style(COL_BG, COL_BORDER, 12.0, 14.0, 12.0))
	obj_card.position = Vector2(18.0, 16.0)
	obj_card.custom_minimum_size = Vector2(276.0, 0.0)
	var obj_vb: VBoxContainer = VBoxContainer.new()
	obj_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	obj_vb.add_theme_constant_override("separation", 8)

	var eye_lbl: Label = Label.new()
	eye_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	eye_lbl.text = "УРОВЕНЬ 1 · БАНКА"
	eye_lbl.add_theme_font_size_override("font_size", 10)
	eye_lbl.modulate = COL_AMBER
	_obj_eye_lbl = eye_lbl
	obj_vb.add_child(eye_lbl)

	_step_lbl = Label.new()
	_step_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_step_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_step_lbl.add_theme_font_size_override("font_size", 13)
	_step_lbl.modulate = COL_TEXT
	obj_vb.add_child(_step_lbl)

	# 3-part assembly status pills (Крепл. · Сосуд · Крышка)
	var asm_row: HBoxContainer = HBoxContainer.new()
	asm_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	asm_row.add_theme_constant_override("separation", 5)
	_asm_stand_lbl = _make_asm_pill(asm_row, "1. Крепл.")
	_asm_vessel_lbl = _make_asm_pill(asm_row, "2. Сосуд")
	_asm_lid_lbl = _make_asm_pill(asm_row, "3. Крышка")
	obj_vb.add_child(asm_row)

	var m1: Dictionary = _make_mission_row("Первый запуск (Al > 5 с)", 5.0, COL_MINT)
	var m2: Dictionary = _make_mission_row("Стеклянный урок (термошок)", 1.0, COL_AMBER)
	var m3: Dictionary = _make_mission_row("Тяга ≥ 5 гс (3 с)", 3.0, COL_CYAN)
	var m4: Dictionary = _make_mission_row("Разрез и предел металла", 1.0, COL_CORAL)
	_m1_bar = m1["bar"]; _m1_txt = m1["txt"]; _m1_title = m1["title"]
	_m2_bar = m2["bar"]; _m2_txt = m2["txt"]; _m2_title = m2["title"]
	_m3_bar = m3["bar"]; _m3_txt = m3["txt"]; _m3_title = m3["title"]
	_m4_vbox = m4["vbox"]; _m4_bar = m4["bar"]; _m4_txt = m4["txt"]; _m4_title = m4["title"]
	_m4_vbox.visible = false
	var m5: Dictionary = _make_mission_row("Урок темп. / смазки", 1.0, COL_AMBER)
	_m5_vbox = m5["vbox"]; _m5_bar = m5["bar"]; _m5_txt = m5["txt"]; _m5_title = m5["title"]
	_m5_vbox.visible = false
	obj_vb.add_child(m1["vbox"])
	obj_vb.add_child(m2["vbox"])
	obj_vb.add_child(m3["vbox"])
	obj_vb.add_child(m4["vbox"])
	obj_vb.add_child(m5["vbox"])

	_compare_lbl = Label.new()
	_compare_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_compare_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_compare_lbl.add_theme_font_size_override("font_size", 10)
	_compare_lbl.modulate = COL_CYAN
	_compare_lbl.visible = false
	obj_vb.add_child(_compare_lbl)
	obj_card.add_child(obj_vb)
	_obj_card = obj_card
	add_child(obj_card)

	# --- Top-Center: Active mode pill + toast ---
	_mode_pill = PanelContainer.new()
	_mode_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mode_pill.add_theme_stylebox_override("panel", _make_style(COL_BG_DEEP, COL_AMBER, 16.0, 14.0, 5.0))
	_mode_pill.anchor_left = 0.5
	_mode_pill.anchor_right = 0.5
	_mode_pill.offset_left = -190.0
	_mode_pill.offset_right = 190.0
	_mode_pill.offset_top = 16.0
	_mode_pill.visible = false
	_mode_lbl = Label.new()
	_mode_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mode_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mode_lbl.add_theme_font_size_override("font_size", 11)
	_mode_lbl.modulate = COL_AMBER
	_mode_pill.add_child(_mode_lbl)
	add_child(_mode_pill)

	# Russian overlay legend pill (shown directly under mode badge when Cutaway / Slow-Mo / Strobe active)
	_legend_pill = PanelContainer.new()
	_legend_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_legend_pill.add_theme_stylebox_override("panel", _make_style(Color(0.042, 0.052, 0.068, 0.90), Color(0.95, 0.65, 0.22, 0.45), 10.0, 12.0, 6.0))
	_legend_pill.anchor_left = 0.5
	_legend_pill.anchor_right = 0.5
	_legend_pill.offset_left = -320.0
	_legend_pill.offset_right = 320.0
	_legend_pill.offset_top = 46.0
	_legend_pill.visible = false
	_legend_lbl = Label.new()
	_legend_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_legend_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_legend_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_legend_lbl.add_theme_font_size_override("font_size", 10)
	_legend_lbl.modulate = COL_TEXT
	_legend_pill.add_child(_legend_lbl)
	add_child(_legend_pill)

	_toast_pill = PanelContainer.new()
	_toast_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_pill.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.08, 0.07, 0.92), COL_MINT, 14.0, 14.0, 6.0))
	_toast_pill.anchor_left = 0.5
	_toast_pill.anchor_right = 0.5
	_toast_pill.offset_left = -240.0
	_toast_pill.offset_right = 240.0
	_toast_pill.offset_top = 52.0
	_toast_pill.visible = false
	_toast_lbl = Label.new()
	_toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_lbl.add_theme_font_size_override("font_size", 12)
	_toast_lbl.modulate = COL_TEXT
	_toast_pill.add_child(_toast_lbl)
	add_child(_toast_pill)

	# --- Right-Side: Precision Instrument Card (matches reference!) ---
	var tele_card: PanelContainer = PanelContainer.new()
	tele_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tele_card.add_theme_stylebox_override("panel", _make_style(COL_BG, COL_BORDER, 12.0, 14.0, 12.0))
	tele_card.anchor_left = 1.0
	tele_card.anchor_right = 1.0
	tele_card.offset_left = -308.0
	tele_card.offset_right = -18.0
	tele_card.offset_top = 16.0
	var tele_vb: VBoxContainer = VBoxContainer.new()
	tele_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tele_vb.add_theme_constant_override("separation", 9)

	# Header: status dot + status + vessel chip
	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_theme_constant_override("separation", 7)
	_status_dot = ColorRect.new()
	_status_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_dot.color = COL_MUTED
	_status_dot.custom_minimum_size = Vector2(8.0, 8.0)
	_status_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr.add_child(_status_dot)
	_status_lbl = Label.new()
	_status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_lbl.text = "Не запущен"
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.add_theme_font_size_override("font_size", 13)
	hdr.add_child(_status_lbl)
	_vessel_chip_lbl = Label.new()
	_vessel_chip_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vessel_chip_lbl.add_theme_font_size_override("font_size", 10)
	_vessel_chip_lbl.modulate = COL_MUTED
	hdr.add_child(_vessel_chip_lbl)
	tele_vb.add_child(hdr)

	# 2x3 KPI metric tiles
	var kgrid: GridContainer = GridContainer.new()
	kgrid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kgrid.columns = 2
	kgrid.add_theme_constant_override("h_separation", 7)
	kgrid.add_theme_constant_override("v_separation", 7)
	var tf: Dictionary = _make_kpi_tile("Частота", "0 Гц")
	var tt: Dictionary = _make_kpi_tile("Тяга", "0.0 гс")
	var tp: Dictionary = _make_kpi_tile("Давление", "0.0 кПа")
	var tw: Dictionary = _make_kpi_tile("Стенка", "20 °C")
	var tfl: Dictionary = _make_kpi_tile("Топливо", "100 %")
	var ts: Dictionary = _make_kpi_tile("Сажа", "0 %")
	_kpi_freq = tf["val"]; _kpi_thrust = tt["val"]; _kpi_press = tp["val"]
	_kpi_wall = tw["val"]; _kpi_fuel = tfl["val"]; _kpi_soot = ts["val"]
	_kpi_press_lbl = tp["lbl"]; _kpi_wall_lbl = tw["lbl"]
	for t: Dictionary in [tf, tt, tp, tw, tfl, ts]:
		kgrid.add_child(t["panel"])
	tele_vb.add_child(kgrid)

	# Visual mixture flammability bar
	var mix_row: HBoxContainer = HBoxContainer.new()
	mix_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mix_lbl: Label = Label.new()
	mix_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mix_lbl.text = "Смесь"
	mix_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mix_lbl.add_theme_font_size_override("font_size", 10)
	mix_lbl.modulate = COL_MUTED
	mix_row.add_child(mix_lbl)
	_mix_val_lbl = Label.new()
	_mix_val_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mix_val_lbl.add_theme_font_size_override("font_size", 10)
	mix_row.add_child(_mix_val_lbl)
	tele_vb.add_child(mix_row)

	var mix_track: ColorRect = ColorRect.new()
	mix_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mix_track.color = Color(1.0, 1.0, 1.0, 0.08)
	mix_track.custom_minimum_size = Vector2(258.0, 6.0)
	var opt_zone: ColorRect = ColorRect.new()
	opt_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	opt_zone.color = Color(0.24, 0.89, 0.71, 0.50)
	opt_zone.position = Vector2(60.0, 0.0)
	opt_zone.size = Vector2(88.0, 6.0)
	mix_track.add_child(opt_zone)
	_mix_marker = ColorRect.new()
	_mix_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mix_marker.color = Color(1.0, 1.0, 1.0, 0.96)
	_mix_marker.position = Vector2(0.0, -2.0)
	_mix_marker.size = Vector2(3.0, 10.0)
	mix_track.add_child(_mix_marker)
	tele_vb.add_child(mix_track)

	# Embedded minimal oscilloscope
	_osc = OscilloscopeWidget.new()
	_osc.custom_minimum_size = Vector2(258.0, 134.0)
	tele_vb.add_child(_osc)

	var leg: Label = Label.new()
	leg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	leg.text = "● ΔP   ● v   ● тяга   ● стенка °C"
	leg.add_theme_font_size_override("font_size", 9)
	leg.modulate = COL_MUTED
	leg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_osc_legend_lbl = leg
	tele_vb.add_child(leg)

	tele_card.add_child(tele_vb)
	_tele_card = tele_card
	add_child(tele_card)

	# --- Debrief card (bottom-left when failure triggers, comfortably clear above bottom dock!) ---
	_debrief_panel = PanelContainer.new()
	_debrief_panel.add_theme_stylebox_override("panel", _make_style(Color(0.08, 0.055, 0.055, 0.96), COL_CORAL, 12.0, 16.0, 12.0))
	_debrief_panel.anchor_top = 1.0
	_debrief_panel.anchor_bottom = 1.0
	_debrief_panel.offset_left = 18.0
	_debrief_panel.offset_right = 490.0
	_debrief_panel.offset_top = -320.0
	_debrief_panel.offset_bottom = -74.0
	_debrief_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_debrief_panel.visible = false
	var dv: VBoxContainer = VBoxContainer.new()
	dv.add_theme_constant_override("separation", 8)
	_debrief_title = Label.new()
	_debrief_title.add_theme_font_size_override("font_size", 14)
	_debrief_title.modulate = COL_CORAL
	dv.add_child(_debrief_title)
	_debrief_body = Label.new()
	_debrief_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_debrief_body.add_theme_font_size_override("font_size", 12)
	_debrief_body.modulate = COL_TEXT
	dv.add_child(_debrief_body)
	_debrief_ack_btn = Button.new()
	_debrief_ack_btn.text = "Понятно"
	_style_button(_debrief_ack_btn, true)
	_debrief_ack_btn.pressed.connect(func() -> void:
		_debrief_dismissed_reason = _last_failure_shown
		_debrief_panel.visible = false
		debrief_visibility_changed.emit(false)
		if active_level == 1 and _last_failure_shown == JamJarState.FailureReason.THERMAL_SHOCK_SHATTER:
			glass_explanation_confirmed.emit()
		elif active_level == 2:
			utube_lesson_confirmed.emit()
		elif active_level == 3:
			valved_lesson_confirmed.emit()
		elif active_level == 4:
			turbine_lesson_confirmed.emit()
		elif active_level == 5:
			turbojet_lesson_confirmed.emit()
	)
	dv.add_child(_debrief_ack_btn)
	_debrief_panel.add_child(dv)
	add_child(_debrief_panel)

	# --- Compact Valve Inspection Modal (Level 3) ---
	_inspect_modal = PanelContainer.new()
	_inspect_modal.add_theme_stylebox_override("panel", _make_style(COL_BG_DEEP, COL_CYAN, 12.0, 16.0, 14.0, 2))
	_inspect_modal.anchor_left = 0.5
	_inspect_modal.anchor_right = 0.5
	_inspect_modal.anchor_top = 1.0
	_inspect_modal.anchor_bottom = 1.0
	_inspect_modal.offset_left = -255.0
	_inspect_modal.offset_right = 255.0
	_inspect_modal.offset_bottom = -96.0
	_inspect_modal.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_inspect_modal.visible = false
	var iv: VBoxContainer = VBoxContainer.new()
	iv.add_theme_constant_override("separation", 8)
	_inspect_title = Label.new()
	_inspect_title.add_theme_font_size_override("font_size", 14)
	_inspect_title.modulate = COL_CYAN
	iv.add_child(_inspect_title)
	_inspect_body = Label.new()
	_inspect_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inspect_body.add_theme_font_size_override("font_size", 12)
	_inspect_body.modulate = COL_TEXT
	iv.add_child(_inspect_body)
	var irow: HBoxContainer = HBoxContainer.new()
	irow.add_theme_constant_override("separation", 8)
	_inspect_replace_opt = OptionButton.new()
	for pe: Dictionary in ValvedParams.get_preset_catalog():
		_inspect_replace_opt.add_item(str(pe.get("short_ru", "Клапан")), int(pe.get("id", 0)))
	_inspect_replace_opt.selected = 0
	irow.add_child(_inspect_replace_opt)
	var rep_btn: Button = Button.new()
	rep_btn.text = "Заменить клапан"
	_style_button(rep_btn, true)
	rep_btn.pressed.connect(func() -> void:
		valved_replace_requested.emit(_inspect_replace_opt.get_item_id(_inspect_replace_opt.selected))
	)
	irow.add_child(rep_btn)
	var cls_btn: Button = Button.new()
	cls_btn.text = "Закрыть"
	_style_button(cls_btn, false)
	cls_btn.pressed.connect(func() -> void: hide_valve_inspection_modal())
	irow.add_child(cls_btn)
	iv.add_child(irow)
	_inspect_modal.add_child(iv)
	add_child(_inspect_modal)

	# --- Floating contextual prompt above bottom dock ---
	_prompt_pill = PanelContainer.new()
	_prompt_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_pill.add_theme_stylebox_override("panel", _make_style(COL_BG_DEEP, COL_AMBER, 14.0, 16.0, 6.0))
	_prompt_pill.anchor_left = 0.5
	_prompt_pill.anchor_right = 0.5
	_prompt_pill.anchor_top = 1.0
	_prompt_pill.anchor_bottom = 1.0
	_prompt_pill.offset_left = -220.0
	_prompt_pill.offset_right = 220.0
	_prompt_pill.offset_top = -94.0
	_prompt_pill.offset_bottom = -64.0
	_prompt_pill.visible = false
	_prompt_lbl = Label.new()
	_prompt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.add_theme_font_size_override("font_size", 12)
	_prompt_lbl.modulate = COL_AMBER
	_prompt_pill.add_child(_prompt_lbl)
	add_child(_prompt_pill)

	# --- Bottom Sleek Action Dock (matches reference image-1.png!) ---
	_dock_bar = PanelContainer.new()
	_dock_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dock_bar.add_theme_stylebox_override("panel", _make_style(COL_BG, COL_BORDER, 12.0, 12.0, 7.0))
	_dock_bar.anchor_left = 0.5
	_dock_bar.anchor_right = 0.5
	_dock_bar.anchor_top = 1.0
	_dock_bar.anchor_bottom = 1.0
	_dock_bar.offset_left = -520.0
	_dock_bar.offset_right = 520.0
	_dock_bar.offset_top = -52.0
	_dock_bar.offset_bottom = -14.0
	var dh: HBoxContainer = HBoxContainer.new()
	dh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dh.alignment = BoxContainer.ALIGNMENT_CENTER
	dh.add_theme_constant_override("separation", 11)

	_dock_capture_chip = PanelContainer.new()
	_dock_capture_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dock_capture_chip.add_theme_stylebox_override("panel", _make_style(COL_AMBER, COL_AMBER, 6.0, 9.0, 2.0))
	var cap_lbl: Label = Label.new()
	cap_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap_lbl.text = "ЛКМ — обзор"
	cap_lbl.add_theme_font_size_override("font_size", 10)
	cap_lbl.modulate = Color(0.08, 0.06, 0.03)
	_dock_capture_chip.add_child(cap_lbl)
	dh.add_child(_dock_capture_chip)

	dh.add_child(_make_dock_item("[%s] Меню" % get_action_key_label(&"pause")))
	dh.add_child(_make_dock_item("[%s] Присед" % get_action_key_label(&"crouch")))
	dh.add_child(_make_dock_item("[Q/E] Наклон"))
	dh.add_child(_make_dock_item("[%s] Осмотр" % get_action_key_label(&"inspect")))
	dh.add_child(_make_dock_item("[ПКМ] Зум"))
	dh.add_child(_make_dock_item("[%s] Курсор" % get_action_key_label(&"toggle_cursor")))
	_dock_cut_lbl = _make_dock_item("[%s] Разрез" % get_action_key_label(&"cutaway"))
	dh.add_child(_dock_cut_lbl)
	_dock_lights_lbl = _make_dock_item("[%s] Свет" % get_action_key_label(&"toggle_lights"))
	dh.add_child(_dock_lights_lbl)
	_dock_slow_lbl = _make_dock_item("[%s] 1×" % get_action_key_label(&"slow_motion"))
	dh.add_child(_dock_slow_lbl)
	_dock_strobe_lbl = _make_dock_item("[%s] Строб" % get_action_key_label(&"strobe"))
	dh.add_child(_dock_strobe_lbl)
	dh.add_child(_make_dock_item("[%s] Сброс" % get_action_key_label(&"reset_experiment")))

	_dock_bar.add_child(dh)
	add_child(_dock_bar)


func _make_asm_pill(parent: HBoxContainer, txt: String) -> Label:
	var pc: PanelContainer = PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.add_theme_stylebox_override("panel", _make_style(COL_TILE, Color(1.0, 1.0, 1.0, 0.08), 6.0, 6.0, 3.0))
	var l: Label = Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.text = txt
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 10)
	l.modulate = COL_MUTED
	pc.add_child(l)
	parent.add_child(pc)
	return l


func _make_dock_item(txt: String) -> Label:
	var l: Label = Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.text = txt
	l.add_theme_font_size_override("font_size", 10)
	l.modulate = COL_TEXT
	return l


static func _phase_name_ru(deg: float) -> String:
	var d: float = fposmod(deg, 360.0)
	if d < 90.0:
		return "импульс"
	if d < 180.0:
		return "выхлоп"
	if d < 270.0:
		return "впуск"
	return "сжатие"


# ------------------------------------------------------------------
# Welcoming Onboarding Screen (greets the player!)
# ------------------------------------------------------------------

func _build_welcome_modal() -> void:
	_welcome_modal = ColorRect.new()
	_welcome_modal.color = Color(0.025, 0.024, 0.028, 0.54)
	_welcome_modal.anchor_right = 1.0
	_welcome_modal.anchor_bottom = 1.0
	_welcome_modal.mouse_filter = Control.MOUSE_FILTER_STOP

	var center: CenterContainer = CenterContainer.new()
	center.anchor_right = 1.0
	center.anchor_bottom = 1.0
	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(640.0, 0.0)
	card.add_theme_stylebox_override("panel", _make_style(COL_BG_DEEP, Color(0.95, 0.65, 0.22, 0.42), 16.0, 32.0, 28.0))
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)

	var eye: Label = Label.new()
	eye.text = "ИНТЕРАКТИВНАЯ ЛАБОРАТОРИЯ · МАСТЕРСКАЯ"
	eye.add_theme_font_size_override("font_size", 10)
	eye.modulate = COL_AMBER
	vb.add_child(eye)

	var title: Label = Label.new()
	title.text = "ПульсДжет"
	title.add_theme_font_size_override("font_size", 32)
	title.modulate = COL_TEXT
	vb.add_child(title)

	var sub: Label = Label.new()
	sub.text = "От простой стеклянной банки до реактивной турбины — собирайте стенд, подавайте топливо и изучайте живую физику пульсирующего горения."
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 13)
	sub.modulate = COL_MUTED
	vb.add_child(sub)

	# 3 Stage Selector Chips (matches image-3.png!)
	var stages: HBoxContainer = HBoxContainer.new()
	stages.add_theme_constant_override("separation", 10)
	stages.add_child(_make_stage_chip("Банка", "Пульсирующий · открыт", true))
	stages.add_child(_make_stage_chip("Труба", "Локвуд–Хиллер · Ур.2–3", true))
	stages.add_child(_make_stage_chip("Турбина и ТРД", "Брайтон · Финал Ур.5", true))
	vb.add_child(stages)

	# 3 Visual Step Cards
	var steps: HBoxContainer = HBoxContainer.new()
	steps.add_theme_constant_override("separation", 10)
	steps.add_child(_make_step_tile("01", "Соберите стенд", "Крепление, банка и крышка"))
	steps.add_child(_make_step_tile("02", "Топливо и искра", "Откройте кран и зажгите"))
	steps.add_child(_make_step_tile("03", "Физика вживую", "Тяга, разрез и термошок"))
	vb.add_child(steps)

	var btns: HBoxContainer = HBoxContainer.new()
	btns.add_theme_constant_override("separation", 12)
	var start_btn: Button = Button.new()
	start_btn.text = "Начать эксперимент"
	start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(start_btn, true)
	start_btn.pressed.connect(hide_welcome_screen)
	btns.add_child(start_btn)

	var help_btn: Button = Button.new()
	help_btn.text = "Управление"
	_style_button(help_btn, false)
	help_btn.pressed.connect(func() -> void:
		hide_welcome_screen()
		set_overlay_open(true)
		_tab_container.current_tab = 3
	)
	btns.add_child(help_btn)
	vb.add_child(btns)

	card.add_child(vb)
	center.add_child(card)
	_welcome_modal.add_child(center)
	add_child(_welcome_modal)


func _make_stage_chip(name_txt: String, sub_txt: String, active: bool) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg: Color = Color(0.95, 0.65, 0.22, 0.14) if active else COL_TILE
	var brd: Color = COL_AMBER if active else COL_BORDER
	p.add_theme_stylebox_override("panel", _make_style(bg, brd, 10.0, 12.0, 9.0))
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	var l1: Label = Label.new()
	l1.text = name_txt
	l1.add_theme_font_size_override("font_size", 13)
	l1.modulate = COL_AMBER if active else COL_MUTED
	var l2: Label = Label.new()
	l2.text = sub_txt
	l2.add_theme_font_size_override("font_size", 10)
	l2.modulate = COL_TEXT if active else COL_MUTED
	v.add_child(l1)
	v.add_child(l2)
	p.add_child(v)
	return p


func _make_step_tile(num: String, title_txt: String, desc_txt: String) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", _make_style(COL_TILE, Color(1.0, 1.0, 1.0, 0.06), 10.0, 12.0, 10.0))
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	var n: Label = Label.new()
	n.text = num
	n.add_theme_font_size_override("font_size", 11)
	n.modulate = COL_AMBER
	var t: Label = Label.new()
	t.text = title_txt
	t.add_theme_font_size_override("font_size", 12)
	t.modulate = COL_TEXT
	var d: Label = Label.new()
	d.text = desc_txt
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.add_theme_font_size_override("font_size", 10)
	d.modulate = COL_MUTED
	v.add_child(n)
	v.add_child(t)
	v.add_child(d)
	p.add_child(v)
	return p


# ------------------------------------------------------------------
# Build Workbench / Career / Settings Overlay (Esc)
# ------------------------------------------------------------------

func _build_overlay() -> void:
	_overlay = ColorRect.new()
	_overlay.color = Color(0.025, 0.028, 0.036, 0.80)
	_overlay.anchor_right = 1.0
	_overlay.anchor_bottom = 1.0
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP

	var center: CenterContainer = CenterContainer.new()
	center.anchor_right = 1.0
	center.anchor_bottom = 1.0
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(780.0, 520.0)
	panel.add_theme_stylebox_override("panel", _make_style(COL_BG_DEEP, COL_BORDER, 14.0, 20.0, 16.0))
	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 12)

	var header: HBoxContainer = HBoxContainer.new()
	var title: Label = Label.new()
	title.text = "ПульсДжет · Стенд и настройки"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	title.modulate = COL_TEXT
	header.add_child(title)
	var btn_resume: Button = Button.new()
	btn_resume.text = "Вернуться"
	_style_button(btn_resume, true)
	btn_resume.pressed.connect(func() -> void: resume_requested.emit())
	header.add_child(btn_resume)
	root_v.add_child(header)

	_tab_container = TabContainer.new()
	_tab_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tab_container.add_child(_build_bench_tab())
	_tab_container.add_child(_build_career_tab())
	_tab_container.add_child(_build_glossary_tab())
	_tab_container.add_child(_build_settings_tab())
	root_v.add_child(_tab_container)

	var foot: HBoxContainer = HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	var btn_refuel: Button = Button.new()
	btn_refuel.text = "Дозаправить"
	_style_button(btn_refuel, false)
	btn_refuel.pressed.connect(func() -> void: refuel_requested.emit())
	foot.add_child(btn_refuel)
	var btn_reset: Button = Button.new()
	btn_reset.text = "Сбросить опыт"
	_style_button(btn_reset, false)
	btn_reset.pressed.connect(func() -> void: reset_requested.emit())
	foot.add_child(btn_reset)
	var btn_csv: Button = Button.new()
	btn_csv.text = "Экспорт CSV"
	_style_button(btn_csv, false)
	btn_csv.pressed.connect(func() -> void: csv_export_requested.emit())
	foot.add_child(btn_csv)
	var sp: Control = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(sp)
	var btn_quit: Button = Button.new()
	btn_quit.text = "Выход"
	_style_button(btn_quit, false)
	btn_quit.pressed.connect(func() -> void: quit_requested.emit())
	foot.add_child(btn_quit)
	root_v.add_child(foot)

	panel.add_child(root_v)
	center.add_child(panel)
	_overlay.add_child(center)
	add_child(_overlay)


func _build_bench_tab() -> Control:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "Стенд"
	var v: VBoxContainer = VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 9)

	# Developer level selector (locked levels strictly gated in release builds; [DEV] bypass only in debug builds)
	var dev_row: HBoxContainer = HBoxContainer.new()
	dev_row.add_child(_mk_lbl("[DEV] Выбор уровня:" if OS.is_debug_build() else "Выбор уровня:", 190.0))
	_dev_level_opt = OptionButton.new()
	_dev_level_opt.add_item("Уровень 1 — Банка (Гельмгольц)", 0)
	_dev_level_opt.add_item("Уровень 2 — U-труба Локвуда–Хиллера", 1)
	_dev_level_opt.add_item("Уровень 3 — Клапанный ПуВРД (λ/4)", 2)
	_dev_level_opt.add_item("Уровень 4 — Газовая турбина (Брайтон)", 3)
	_dev_level_opt.add_item("Уровень 5 — Малый ТРД (Финал карьеры)", 4)
	_dev_level_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_ui:
			level_switch_requested.emit(idx + 1)
	)
	dev_row.add_child(_dev_level_opt)
	v.add_child(dev_row)
	v.add_child(HSeparator.new())

	var asm_row_btn: HBoxContainer = HBoxContainer.new()
	asm_row_btn.add_theme_constant_override("separation", 10)
	_stand_btn = CheckButton.new()
	_stand_btn.text = "1. Крепление стенда установлено"
	_stand_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stand_btn.toggled.connect(func(on: bool) -> void:
		if not _syncing_ui: stand_toggled.emit(on)
	)
	asm_row_btn.add_child(_stand_btn)
	var btn_asm_all: Button = Button.new()
	btn_asm_all.text = "Собрать всё сразу"
	_style_button(btn_asm_all, true)
	btn_asm_all.pressed.connect(func() -> void: assemble_all_requested.emit())
	asm_row_btn.add_child(btn_asm_all)
	v.add_child(asm_row_btn)

	_l1_bench_box = VBoxContainer.new()
	_l1_bench_box.add_theme_constant_override("separation", 8)
	var vr: HBoxContainer = HBoxContainer.new()
	vr.add_child(_mk_lbl("Сосуд (камера):", 190.0))
	_vessel_opt = OptionButton.new()
	for ventry: Dictionary in JamJarParams.get_vessel_catalog():
		var vlbl: String = str(ventry.get("label_ru", "Сосуд"))
		if bool(ventry.get("sandbox_only", false)):
			vlbl += " [ПЕСОЧНИЦА]"
		_vessel_opt.add_item(vlbl, int(ventry.get("id", 0)))
	_vessel_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_ui: vessel_selected.emit(_vessel_opt.get_item_id(idx))
	)
	vr.add_child(_vessel_opt)
	_l1_bench_box.add_child(vr)

	var lr: HBoxContainer = HBoxContainer.new()
	lr.add_child(_mk_lbl("Крышка / горловина:", 190.0))
	_lid_opt = OptionButton.new()
	_lid_opt.add_item("Стандарт (18×36 мм)", JamJarParams.LidPreset.STANDARD)
	_lid_opt.add_item("Широкая (25×30 мм)", JamJarParams.LidPreset.WIDE_THROAT)
	_lid_opt.add_item("Длинная узкая (14×56 мм)", JamJarParams.LidPreset.LONG_NECK)
	_lid_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_ui: lid_selected.emit(idx)
	)
	lr.add_child(_lid_opt)
	_l1_bench_box.add_child(lr)
	v.add_child(_l1_bench_box)

	_l2_bench_box = VBoxContainer.new()
	_l2_bench_box.add_theme_constant_override("separation", 8)
	_l2_bench_box.visible = false
	var l2m_r: HBoxContainer = HBoxContainer.new()
	l2m_r.add_child(_mk_lbl("Материал U-трубы:", 190.0))
	_l2_mat_opt = OptionButton.new()
	for mentry: Dictionary in UTubeParams.get_variant_catalog():
		var mlbl: String = str(mentry.get("label_ru", "Вариант"))
		if bool(mentry.get("sandbox_only", false)):
			mlbl += " [ПЕСОЧНИЦА]"
		_l2_mat_opt.add_item(mlbl, int(mentry.get("id", 0)))
	_l2_mat_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_ui: utube_material_selected.emit(_l2_mat_opt.get_item_id(idx))
	)
	l2m_r.add_child(_l2_mat_opt)
	_l2_bench_box.add_child(l2m_r)

	var l2l_r: HBoxContainer = HBoxContainer.new()
	l2l_r.add_child(_mk_lbl("Длина U-трубы:", 190.0))
	_l2_len_opt = OptionButton.new()
	_l2_len_opt.add_item("Короткая (0.85 м · выше Гц)", UTubeParams.LengthPreset.SHORT)
	_l2_len_opt.add_item("Стандартная (1.15 м)", UTubeParams.LengthPreset.STANDARD)
	_l2_len_opt.add_item("Длинная (1.55 м · ниже Гц)", UTubeParams.LengthPreset.LONG)
	_l2_len_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_ui: utube_length_selected.emit(idx)
	)
	l2l_r.add_child(_l2_len_opt)
	_l2_bench_box.add_child(l2l_r)

	_l2_sb_hint = Label.new()
	_l2_sb_hint.add_theme_font_size_override("font_size", 11)
	_l2_sb_hint.modulate = COL_MUTED
	_l2_bench_box.add_child(_l2_sb_hint)

	_l2_sb_len_slider = HSlider.new()
	_l2_sb_len_slider.min_value = 0.75; _l2_sb_len_slider.max_value = 1.70; _l2_sb_len_slider.step = 0.05; _l2_sb_len_slider.value = 1.15
	_l2_sb_len_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_l2_sb_len_lbl = _mk_lbl("1.15 м", 64.0)
	var l2sr1: HBoxContainer = HBoxContainer.new()
	l2sr1.add_child(_mk_lbl("Длина осевой (L):", 190.0)); l2sr1.add_child(_l2_sb_len_slider); l2sr1.add_child(_l2_sb_len_lbl)
	_l2_bench_box.add_child(l2sr1)

	_l2_sb_ratio_slider = HSlider.new()
	_l2_sb_ratio_slider.min_value = 0.36; _l2_sb_ratio_slider.max_value = 1.04; _l2_sb_ratio_slider.step = 0.02; _l2_sb_ratio_slider.value = 0.62
	_l2_sb_ratio_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_l2_sb_ratio_lbl = _mk_lbl("0.62", 64.0)
	var l2sr2: HBoxContainer = HBoxContainer.new()
	l2sr2.add_child(_mk_lbl("A впуск / A выхлоп:", 190.0)); l2sr2.add_child(_l2_sb_ratio_slider); l2sr2.add_child(_l2_sb_ratio_lbl)
	_l2_bench_box.add_child(l2sr2)

	_l2_sb_diam_slider = HSlider.new()
	_l2_sb_diam_slider.min_value = 52.0; _l2_sb_diam_slider.max_value = 95.0; _l2_sb_diam_slider.step = 1.0; _l2_sb_diam_slider.value = 72.0
	_l2_sb_diam_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_l2_sb_diam_lbl = _mk_lbl("72 мм", 64.0)
	var l2sr3: HBoxContainer = HBoxContainer.new()
	l2sr3.add_child(_mk_lbl("Диаметр изгиба:", 190.0)); l2sr3.add_child(_l2_sb_diam_slider); l2sr3.add_child(_l2_sb_diam_lbl)
	_l2_bench_box.add_child(l2sr3)

	var emit_l2_sb: Callable = func(_val: float) -> void:
		_l2_sb_len_lbl.text = "%.2f м" % _l2_sb_len_slider.value
		_l2_sb_ratio_lbl.text = "%.2f" % _l2_sb_ratio_slider.value
		_l2_sb_diam_lbl.text = "%.0f мм" % _l2_sb_diam_slider.value
		if not _syncing_ui:
			utube_geometry_changed.emit(_l2_sb_len_slider.value, _l2_sb_ratio_slider.value, _l2_sb_diam_slider.value)
	_l2_sb_len_slider.value_changed.connect(emit_l2_sb)
	_l2_sb_ratio_slider.value_changed.connect(emit_l2_sb)
	_l2_sb_diam_slider.value_changed.connect(emit_l2_sb)
	v.add_child(_l2_bench_box)

	_l3_bench_box = VBoxContainer.new()
	_l3_bench_box.add_theme_constant_override("separation", 8)
	_l3_bench_box.visible = false
	var l3p_r: HBoxContainer = HBoxContainer.new()
	l3p_r.add_child(_mk_lbl("Кассета клапана:", 190.0))
	_l3_preset_opt = OptionButton.new()
	for p3: Dictionary in ValvedParams.get_preset_catalog():
		_l3_preset_opt.add_item(str(p3.get("label_ru", "Клапан")), int(p3.get("id", 0)))
	_l3_preset_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_ui: valved_preset_selected.emit(_l3_preset_opt.get_item_id(idx))
	)
	l3p_r.add_child(_l3_preset_opt)
	_l3_bench_box.add_child(l3p_r)

	var l3act_r: HBoxContainer = HBoxContainer.new()
	l3act_r.add_theme_constant_override("separation", 8)
	var b_insp: Button = Button.new()
	b_insp.text = "Осмотреть клапан"
	_style_button(b_insp, false)
	b_insp.pressed.connect(func() -> void: valved_inspect_requested.emit())
	l3act_r.add_child(b_insp)
	_l3_replace_opt = OptionButton.new()
	for p3r: Dictionary in ValvedParams.get_preset_catalog():
		_l3_replace_opt.add_item(str(p3r.get("short_ru", "Клапан")), int(p3r.get("id", 0)))
	l3act_r.add_child(_l3_replace_opt)
	var b_rep: Button = Button.new()
	b_rep.text = "Заменить клапан"
	_style_button(b_rep, true)
	b_rep.pressed.connect(func() -> void:
		valved_replace_requested.emit(_l3_replace_opt.get_item_id(_l3_replace_opt.selected))
	)
	l3act_r.add_child(b_rep)
	_l3_bench_box.add_child(l3act_r)

	_l3_sb_hint = Label.new()
	_l3_sb_hint.add_theme_font_size_override("font_size", 11)
	_l3_sb_hint.modulate = COL_MUTED
	_l3_bench_box.add_child(_l3_sb_hint)

	_l3_sb_len_slider = HSlider.new()
	_l3_sb_len_slider.min_value = 0.68; _l3_sb_len_slider.max_value = 1.25; _l3_sb_len_slider.step = 0.02; _l3_sb_len_slider.value = 0.86
	_l3_sb_len_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_l3_sb_len_lbl = _mk_lbl("0.86 м", 64.0)
	var l3sr1: HBoxContainer = HBoxContainer.new()
	l3sr1.add_child(_mk_lbl("Длина трубы (λ/4):", 190.0)); l3sr1.add_child(_l3_sb_len_slider); l3sr1.add_child(_l3_sb_len_lbl)
	_l3_bench_box.add_child(l3sr1)

	_l3_sb_stiff_slider = HSlider.new()
	_l3_sb_stiff_slider.min_value = 0.65; _l3_sb_stiff_slider.max_value = 1.55; _l3_sb_stiff_slider.step = 0.05; _l3_sb_stiff_slider.value = 1.0
	_l3_sb_stiff_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_l3_sb_stiff_lbl = _mk_lbl("1.00×", 64.0)
	var l3sr2: HBoxContainer = HBoxContainer.new()
	l3sr2.add_child(_mk_lbl("Жёсткость лепестков:", 190.0)); l3sr2.add_child(_l3_sb_stiff_slider); l3sr2.add_child(_l3_sb_stiff_lbl)
	_l3_bench_box.add_child(l3sr2)

	_l3_sb_area_slider = HSlider.new()
	_l3_sb_area_slider.min_value = 0.70; _l3_sb_area_slider.max_value = 1.40; _l3_sb_area_slider.step = 0.05; _l3_sb_area_slider.value = 1.0
	_l3_sb_area_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_l3_sb_area_lbl = _mk_lbl("1.00×", 64.0)
	var l3sr3: HBoxContainer = HBoxContainer.new()
	l3sr3.add_child(_mk_lbl("Сечение окна клапана:", 190.0)); l3sr3.add_child(_l3_sb_area_slider); l3sr3.add_child(_l3_sb_area_lbl)
	_l3_bench_box.add_child(l3sr3)

	var emit_l3_sb: Callable = func(_val: float) -> void:
		_l3_sb_len_lbl.text = "%.2f м" % _l3_sb_len_slider.value
		_l3_sb_stiff_lbl.text = "%.2f×" % _l3_sb_stiff_slider.value
		_l3_sb_area_lbl.text = "%.2f×" % _l3_sb_area_slider.value
		if not _syncing_ui:
			valved_geometry_changed.emit(_l3_sb_len_slider.value, _l3_sb_stiff_slider.value, _l3_sb_area_slider.value)
	_l3_sb_len_slider.value_changed.connect(emit_l3_sb)
	_l3_sb_stiff_slider.value_changed.connect(emit_l3_sb)
	_l3_sb_area_slider.value_changed.connect(emit_l3_sb)
	v.add_child(_l3_bench_box)

	# --- Level 4: Turbocharger-Based Gas Turbine Controls ---
	_l4_bench_box = VBoxContainer.new()
	_l4_bench_box.add_theme_constant_override("separation", 8)
	_l4_bench_box.visible = false
	var l4p_r: HBoxContainer = HBoxContainer.new()
	l4p_r.add_child(_mk_lbl("Конфигурация ТКР:", 190.0))
	_l4_preset_opt = OptionButton.new()
	TurbineParams.ensure_catalog_loaded()
	for idx4: int in range(TurbineParams.get_preset_count()):
		var pe4: Dictionary = TurbineParams.get_preset_entry(idx4)
		_l4_preset_opt.add_item(str(pe4.get("label_ru", "ТКР")), int(pe4.get("enum_id", idx4)))
	_l4_preset_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_ui: turbine_preset_selected.emit(_l4_preset_opt.get_item_id(idx))
	)
	l4p_r.add_child(_l4_preset_opt)
	_l4_bench_box.add_child(l4p_r)

	var l4_chk: HBoxContainer = HBoxContainer.new()
	l4_chk.add_theme_constant_override("separation", 12)
	_l4_oil_btn = CheckButton.new()
	_l4_oil_btn.text = "Маслонасос (CHRA)"
	_l4_oil_btn.button_pressed = true
	_l4_oil_btn.toggled.connect(func(on: bool) -> void:
		if not _syncing_ui: turbine_oil_pump_toggled.emit(on)
	)
	l4_chk.add_child(_l4_oil_btn)
	_l4_starter_btn = CheckButton.new()
	_l4_starter_btn.text = "Стартер"
	_l4_starter_btn.toggled.connect(func(on: bool) -> void:
		if not _syncing_ui: turbine_starter_toggled.emit(on)
	)
	l4_chk.add_child(_l4_starter_btn)
	_l4_bench_box.add_child(l4_chk)

	_l4_fuel_slider = HSlider.new()
	_l4_fuel_slider.min_value = 0.0; _l4_fuel_slider.max_value = 1.0; _l4_fuel_slider.step = 0.01; _l4_fuel_slider.value = 0.0
	_l4_fuel_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_l4_fuel_lbl = _mk_lbl("0 %", 64.0)
	_l4_fuel_slider.value_changed.connect(func(val: float) -> void:
		_l4_fuel_lbl.text = "%.0f %%" % (val * 100.0)
		if not _syncing_ui: turbine_fuel_changed.emit(val)
	)
	var l4f_r: HBoxContainer = HBoxContainer.new()
	l4f_r.add_child(_mk_lbl("Топливный кран L4:", 190.0)); l4f_r.add_child(_l4_fuel_slider); l4f_r.add_child(_l4_fuel_lbl)
	_l4_bench_box.add_child(l4f_r)

	_l4_intake_slider = HSlider.new()
	_l4_intake_slider.min_value = 0.25; _l4_intake_slider.max_value = 1.0; _l4_intake_slider.step = 0.02; _l4_intake_slider.value = 1.0
	_l4_intake_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_l4_intake_lbl = _mk_lbl("100 %", 64.0)
	_l4_intake_slider.value_changed.connect(func(val: float) -> void:
		_l4_intake_lbl.text = "%.0f %%" % (val * 100.0)
		if not _syncing_ui: turbine_intake_throttle_changed.emit(val)
	)
	var l4i_r: HBoxContainer = HBoxContainer.new()
	l4i_r.add_child(_mk_lbl("Заслонка впуска:", 190.0)); l4i_r.add_child(_l4_intake_slider); l4i_r.add_child(_l4_intake_lbl)
	_l4_bench_box.add_child(l4i_r)

	_l4_load_slider = HSlider.new()
	_l4_load_slider.min_value = 0.0; _l4_load_slider.max_value = 1.0; _l4_load_slider.step = 0.02; _l4_load_slider.value = 0.0
	_l4_load_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_l4_load_lbl = _mk_lbl("0 %", 64.0)
	_l4_load_slider.value_changed.connect(func(val: float) -> void:
		_l4_load_lbl.text = "%.0f %%" % (val * 100.0)
		if not _syncing_ui: turbine_load_demand_changed.emit(val)
	)
	var l4l_r: HBoxContainer = HBoxContainer.new()
	l4l_r.add_child(_mk_lbl("Нагрузка на валу:", 190.0)); l4l_r.add_child(_l4_load_slider); l4l_r.add_child(_l4_load_lbl)
	_l4_bench_box.add_child(l4l_r)

	_l4_surge_ack_btn = Button.new()
	_l4_surge_ack_btn.text = "Подтвердить наблюдение помпажа (Миссия L4-4)"
	_style_button(_l4_surge_ack_btn, false)
	_l4_surge_ack_btn.visible = false
	_l4_surge_ack_btn.pressed.connect(func() -> void: turbine_surge_acknowledged.emit())
	_l4_bench_box.add_child(_l4_surge_ack_btn)

	_l4_hint_lbl = Label.new()
	_l4_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_l4_hint_lbl.add_theme_font_size_override("font_size", 11)
	_l4_hint_lbl.modulate = COL_MUTED
	_l4_hint_lbl.text = "Порядок пуска: 1) Собрать 5 узлов и маслонасос  2) Стартер (~1.5 с)  3) Искра + топливо 14–18 %  4) После ~38 000 об/мин выключите стартер и плавно добавьте топливо/нагрузку."
	_l4_bench_box.add_child(_l4_hint_lbl)
	v.add_child(_l4_bench_box)

	# --- Level 5 Small Turbojet Bench + Sandbox Controls ---
	_l5_bench_box = VBoxContainer.new()
	_l5_bench_box.add_theme_constant_override("separation", 6)
	_l5_bench_box.visible = false
	_l5_preset_opt = OptionButton.new()
	TurbojetParams.ensure_catalog_loaded()
	for idx5: int in range(TurbojetParams.get_preset_count()):
		var pe5: Dictionary = TurbojetParams.get_preset_entry(idx5)
		_l5_preset_opt.add_item(str(pe5.get("label_ru", "ТРД")), int(pe5.get("enum_id", idx5)))
	_l5_preset_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_ui: turbojet_preset_selected.emit(_l5_preset_opt.get_item_id(idx))
	)
	var l5p_r: HBoxContainer = HBoxContainer.new()
	l5p_r.add_child(_mk_lbl("Конфигурация ТРД:", 190.0)); l5p_r.add_child(_l5_preset_opt)
	_l5_bench_box.add_child(l5p_r)

	var l5_sw_r: HBoxContainer = HBoxContainer.new()
	_l5_starter_btn = CheckButton.new(); _l5_starter_btn.text = "Стартер / продувка"
	_l5_starter_btn.toggled.connect(func(on: bool) -> void:
		if not _syncing_ui: turbojet_starter_toggled.emit(on)
	)
	_l5_cutoff_btn = CheckButton.new(); _l5_cutoff_btn.text = "Стоп-кран (отсечка)"
	_l5_cutoff_btn.toggled.connect(func(on: bool) -> void:
		if not _syncing_ui: turbojet_cutoff_toggled.emit(on)
	)
	_l5_gov_btn = CheckButton.new(); _l5_gov_btn.text = "Регулятор ECU"
	_l5_gov_btn.toggled.connect(func(on: bool) -> void:
		if not _syncing_ui: turbojet_governor_toggled.emit(on)
	)
	l5_sw_r.add_child(_l5_starter_btn); l5_sw_r.add_child(_l5_cutoff_btn); l5_sw_r.add_child(_l5_gov_btn)
	_l5_bench_box.add_child(l5_sw_r)

	_l5_thr_slider = HSlider.new(); _l5_thr_slider.min_value = 0.0; _l5_thr_slider.max_value = 1.0; _l5_thr_slider.step = 0.01
	_l5_thr_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_l5_thr_lbl = _mk_lbl("0 %", 64.0)
	_l5_thr_slider.value_changed.connect(func(val: float) -> void:
		_l5_thr_lbl.text = "%.0f %%" % (val * 100.0)
		if not _syncing_ui: turbojet_throttle_changed.emit(val)
	)
	var l5t_r: HBoxContainer = HBoxContainer.new()
	l5t_r.add_child(_mk_lbl("РУД (тяга):", 190.0)); l5t_r.add_child(_l5_thr_slider); l5t_r.add_child(_l5_thr_lbl)
	_l5_bench_box.add_child(l5t_r)

	_l5_intake_slider = HSlider.new(); _l5_intake_slider.min_value = 0.30; _l5_intake_slider.max_value = 1.0; _l5_intake_slider.step = 0.02
	_l5_intake_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_l5_intake_lbl = _mk_lbl("100 %", 64.0)
	_l5_intake_slider.value_changed.connect(func(val: float) -> void:
		_l5_intake_lbl.text = "%.0f %%" % (val * 100.0)
		if not _syncing_ui: turbojet_intake_throttle_changed.emit(val)
	)
	var l5i_r: HBoxContainer = HBoxContainer.new()
	l5i_r.add_child(_mk_lbl("Заслонка впуска:", 190.0)); l5i_r.add_child(_l5_intake_slider); l5i_r.add_child(_l5_intake_lbl)
	_l5_bench_box.add_child(l5i_r)

	_l5_clear_hot_btn = Button.new()
	_l5_clear_hot_btn.text = "Снять блокировку горячего пуска"
	_style_button(_l5_clear_hot_btn, true)
	_l5_clear_hot_btn.visible = false
	_l5_clear_hot_btn.pressed.connect(func() -> void: turbojet_hot_start_clear_requested.emit())
	_l5_bench_box.add_child(_l5_clear_hot_btn)

	_l5_sandbox_btn = CheckButton.new(); _l5_sandbox_btn.text = "Песочница ТРД (геометрия / инерция)"
	var _emit_l5_sb: Callable = func() -> void:
		if not _syncing_ui:
			turbojet_sandbox_changed.emit(_l5_sandbox_btn.button_pressed, _l5_noz_slider.value / 10000.0, _l5_pr_slider.value, _l5_iner_slider.value)
	_l5_sandbox_btn.toggled.connect(func(_on: bool) -> void: _emit_l5_sb.call())
	_l5_bench_box.add_child(_l5_sandbox_btn)

	_l5_noz_slider = HSlider.new(); _l5_noz_slider.min_value = 12.0; _l5_noz_slider.max_value = 36.0; _l5_noz_slider.step = 0.5
	_l5_noz_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _l5_noz_lbl = _mk_lbl("22.0 см²", 72.0)
	_l5_noz_slider.value_changed.connect(func(val: float) -> void: _l5_noz_lbl.text = "%.1f см²" % val; _emit_l5_sb.call())
	var l5n_r: HBoxContainer = HBoxContainer.new()
	l5n_r.add_child(_mk_lbl("Площадь сопла:", 190.0)); l5n_r.add_child(_l5_noz_slider); l5n_r.add_child(_l5_noz_lbl)
	_l5_bench_box.add_child(l5n_r)

	_l5_pr_slider = HSlider.new(); _l5_pr_slider.min_value = 0.72; _l5_pr_slider.max_value = 1.32; _l5_pr_slider.step = 0.02
	_l5_pr_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _l5_pr_lbl = _mk_lbl("1.00×", 72.0)
	_l5_pr_slider.value_changed.connect(func(val: float) -> void: _l5_pr_lbl.text = "%.2f×" % val; _emit_l5_sb.call())
	var l5pr_r: HBoxContainer = HBoxContainer.new()
	l5pr_r.add_child(_mk_lbl("Напор компрессора:", 190.0)); l5pr_r.add_child(_l5_pr_slider); l5pr_r.add_child(_l5_pr_lbl)
	_l5_bench_box.add_child(l5pr_r)

	_l5_iner_slider = HSlider.new(); _l5_iner_slider.min_value = 0.60; _l5_iner_slider.max_value = 2.20; _l5_iner_slider.step = 0.05
	_l5_iner_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _l5_iner_lbl = _mk_lbl("1.00×", 72.0)
	_l5_iner_slider.value_changed.connect(func(val: float) -> void: _l5_iner_lbl.text = "%.2f×" % val; _emit_l5_sb.call())
	var l5in_r: HBoxContainer = HBoxContainer.new()
	l5in_r.add_child(_mk_lbl("Инерция ротора:", 190.0)); l5in_r.add_child(_l5_iner_slider); l5in_r.add_child(_l5_iner_lbl)
	_l5_bench_box.add_child(l5in_r)

	_l5_tutorial_lbl = Label.new()
	_l5_tutorial_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_l5_tutorial_lbl.add_theme_font_size_override("font_size", 11)
	_l5_tutorial_lbl.modulate = COL_MUTED
	_l5_tutorial_lbl.text = "Цикл ТРД: 1) Собрать 5 модулей  2) Стартер (~1.6 с)  3) Снять стоп-кран + Искра + РУД ~5 %  4) После 38k выключить стартер (малый газ)  5) Плавно открыть РУД → наблюдать приёмистость и тягу на тензодатчике  6) Закрыть стоп-кран → выбег → перезапуск. При горячем пуске: отсечка ВКЛ → продувка стартером до <250 °C → снять блокировку."
	_l5_bench_box.add_child(_l5_tutorial_lbl)
	v.add_child(_l5_bench_box)

	var fr: HBoxContainer = HBoxContainer.new()
	fr.add_child(_mk_lbl("Объём топлива:", 190.0))
	_fuel_charge_slider = HSlider.new()
	_fuel_charge_slider.min_value = 0.004; _fuel_charge_slider.max_value = 0.040; _fuel_charge_slider.step = 0.001; _fuel_charge_slider.value = 0.015
	_fuel_charge_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fuel_charge_val_lbl = _mk_lbl("15 г", 64.0)
	_fuel_charge_slider.value_changed.connect(func(val: float) -> void:
		_fuel_charge_val_lbl.text = "%.0f г" % (val * 1000.0)
		if not _syncing_ui: fuel_charge_changed.emit(val)
	)
	fr.add_child(_fuel_charge_slider); fr.add_child(_fuel_charge_val_lbl)
	v.add_child(fr)

	var tr: HBoxContainer = HBoxContainer.new()
	tr.add_child(_mk_lbl("Подача топлива:", 190.0))
	_throttle_slider = HSlider.new()
	_throttle_slider.min_value = 0.0; _throttle_slider.max_value = 1.0; _throttle_slider.step = 0.01
	_throttle_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_throttle_val_lbl = _mk_lbl("0 %", 64.0)
	_throttle_slider.value_changed.connect(func(val: float) -> void:
		_throttle_val_lbl.text = "%.0f %%" % (val * 100.0)
		if not _syncing_ui: throttle_changed.emit(val)
	)
	tr.add_child(_throttle_slider); tr.add_child(_throttle_val_lbl)
	v.add_child(tr)

	_igniter_btn = CheckButton.new()
	_igniter_btn.text = "Искра зажигания"
	_igniter_btn.toggled.connect(func(on: bool) -> void:
		if not _syncing_ui: igniter_toggled.emit(on)
	)
	v.add_child(_igniter_btn)

	_cutaway_btn = CheckButton.new()
	_cutaway_btn.text = "Режим разреза (поля ΔP, T и потоков)"
	_cutaway_btn.toggled.connect(func(on: bool) -> void:
		if not _syncing_ui: cutaway_toggled.emit(on)
	)
	v.add_child(_cutaway_btn)

	_lights_btn = CheckButton.new()
	_lights_btn.text = "Свет в мастерской ([%s] — темнота для наблюдения пламени)" % get_action_key_label(&"toggle_lights")
	_lights_btn.button_pressed = true
	_lights_btn.toggled.connect(func(on: bool) -> void:
		if not _syncing_ui: lights_toggled.emit(on)
	)
	v.add_child(_lights_btn)

	_hazard_lbl = Label.new()
	_hazard_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hazard_lbl.modulate = COL_AMBER
	_hazard_lbl.add_theme_font_size_override("font_size", 11)
	_hazard_lbl.visible = false
	v.add_child(_hazard_lbl)

	var slr: HBoxContainer = HBoxContainer.new()
	slr.add_child(_mk_lbl("Скорость симуляции:", 190.0))
	_slow_opt = OptionButton.new()
	_slow_opt.add_item("1× (реальное время)", 0)
	_slow_opt.add_item("1/10 (замедление)", 1)
	_slow_opt.add_item("1/100 (по кадрам)", 2)
	_slow_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_ui: slow_motion_selected.emit(idx)
	)
	slr.add_child(_slow_opt)
	v.add_child(slr)

	_strobe_btn = CheckButton.new()
	_strobe_btn.text = "Стробоскоп (фазовая заморозка)"
	_strobe_btn.toggled.connect(func(on: bool) -> void:
		if not _syncing_ui: strobe_toggled.emit(on)
	)
	v.add_child(_strobe_btn)

	var str_r: HBoxContainer = HBoxContainer.new()
	str_r.add_child(_mk_lbl("Фаза стробоскопа:", 190.0))
	_strobe_slider = HSlider.new()
	_strobe_slider.min_value = 0.0; _strobe_slider.max_value = 359.0; _strobe_slider.step = 1.0; _strobe_slider.value = 90.0
	_strobe_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_strobe_val_lbl = _mk_lbl("90°", 64.0)
	_strobe_slider.value_changed.connect(func(val: float) -> void:
		_strobe_val_lbl.text = "%.0f°" % val
		if not _syncing_ui: strobe_phase_changed.emit(val)
	)
	str_r.add_child(_strobe_slider); str_r.add_child(_strobe_val_lbl)
	v.add_child(str_r)

	v.add_child(HSeparator.new())
	var sb_t: Label = Label.new()
	sb_t.text = "Песочница Уровня 1 (геометрия)"
	sb_t.modulate = COL_AMBER
	v.add_child(sb_t)
	_sandbox_hint = Label.new()
	_sandbox_hint.add_theme_font_size_override("font_size", 11)
	_sandbox_hint.modulate = COL_MUTED
	v.add_child(_sandbox_hint)

	_sb_vol_slider = HSlider.new()
	_sb_vol_slider.min_value = 0.4; _sb_vol_slider.max_value = 2.6; _sb_vol_slider.step = 0.1; _sb_vol_slider.value = 1.2
	_sb_vol_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sb_vol_lbl = _mk_lbl("1.2 л", 64.0)
	var sv_r: HBoxContainer = HBoxContainer.new()
	sv_r.add_child(_mk_lbl("Объём камеры:", 190.0)); sv_r.add_child(_sb_vol_slider); sv_r.add_child(_sb_vol_lbl)
	v.add_child(sv_r)

	_sb_diam_slider = HSlider.new()
	_sb_diam_slider.min_value = 10.0; _sb_diam_slider.max_value = 34.0; _sb_diam_slider.step = 1.0; _sb_diam_slider.value = 18.0
	_sb_diam_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sb_diam_lbl = _mk_lbl("18 мм", 64.0)
	var sd_r: HBoxContainer = HBoxContainer.new()
	sd_r.add_child(_mk_lbl("Диаметр горловины:", 190.0)); sd_r.add_child(_sb_diam_slider); sd_r.add_child(_sb_diam_lbl)
	v.add_child(sd_r)

	_sb_len_slider = HSlider.new()
	_sb_len_slider.min_value = 18.0; _sb_len_slider.max_value = 80.0; _sb_len_slider.step = 2.0; _sb_len_slider.value = 36.0
	_sb_len_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sb_len_lbl = _mk_lbl("36 мм", 64.0)
	var sl_r: HBoxContainer = HBoxContainer.new()
	sl_r.add_child(_mk_lbl("Длина горловины:", 190.0)); sl_r.add_child(_sb_len_slider); sl_r.add_child(_sb_len_lbl)
	v.add_child(sl_r)

	var emit_sb: Callable = func(_v: float) -> void:
		_sb_vol_lbl.text = "%.1f л" % _sb_vol_slider.value
		_sb_diam_lbl.text = "%.0f мм" % _sb_diam_slider.value
		_sb_len_lbl.text = "%.0f мм" % _sb_len_slider.value
		if not _syncing_ui:
			sandbox_geometry_changed.emit(_sb_vol_slider.value, _sb_diam_slider.value, _sb_len_slider.value)
	_sb_vol_slider.value_changed.connect(emit_sb)
	_sb_diam_slider.value_changed.connect(emit_sb)
	_sb_len_slider.value_changed.connect(emit_sb)

	_sandbox_btn = Button.new()
	_sandbox_btn.text = "Запустить песочницу"
	_style_button(_sandbox_btn, false)
	_sandbox_btn.pressed.connect(func() -> void: sandbox_start_requested.emit())
	v.add_child(_sandbox_btn)

	scroll.add_child(v)
	return scroll


func _build_career_tab() -> Control:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "Карьера"
	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_v.add_theme_constant_override("separation", 10)
	_records_lbl = Label.new()
	_records_lbl.modulate = COL_MINT
	root_v.add_child(_records_lbl)
	_career_vbox = VBoxContainer.new()
	_career_vbox.add_theme_constant_override("separation", 6)
	root_v.add_child(_career_vbox)
	var ach_t: Label = Label.new()
	ach_t.text = "Достижения"
	ach_t.modulate = COL_AMBER
	root_v.add_child(ach_t)
	_ach_text = RichTextLabel.new()
	_ach_text.fit_content = true; _ach_text.bbcode_enabled = true; _ach_text.scroll_active = false
	root_v.add_child(_ach_text)
	var jr_t: Label = Label.new()
	jr_t.text = "Журнал испытаний"
	jr_t.modulate = COL_CYAN
	root_v.add_child(jr_t)
	_journal_text = RichTextLabel.new()
	_journal_text.custom_minimum_size = Vector2(0.0, 120.0); _journal_text.bbcode_enabled = true
	root_v.add_child(_journal_text)
	scroll.add_child(root_v)
	return scroll


func _build_glossary_tab() -> Control:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "Справка"
	_glossary_text = RichTextLabel.new()
	_glossary_text.bbcode_enabled = true; _glossary_text.fit_content = true; _glossary_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var t: String = ""
	for entry: Dictionary in CareerData.get_glossary_entries():
		t += "[b][color=#f2a538]%s[/color][/b]\n%s\n\n" % [str(entry["term"]), str(entry["text"])]
	_glossary_text.text = t
	scroll.add_child(_glossary_text)
	return scroll


func _build_settings_tab() -> Control:
	var v: VBoxContainer = VBoxContainer.new()
	v.name = "Настройки"
	v.add_theme_constant_override("separation", 12)
	var qr: HBoxContainer = HBoxContainer.new()
	qr.add_child(_mk_lbl("Качество графики:", 190.0))
	_quality_opt = OptionButton.new()
	_quality_opt.add_item("Низкое", 0)
	_quality_opt.add_item("Среднее", 1)
	_quality_opt.add_item("Высокое (SSAO / туман / MSAA 4×)", 2)
	_quality_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_ui: quality_selected.emit(idx)
	)
	qr.add_child(_quality_opt)
	v.add_child(qr)
	var pr: HBoxContainer = HBoxContainer.new()
	pr.add_child(_mk_lbl("Плотность частиц (разрез):", 190.0))
	_particle_opt = OptionButton.new()
	_particle_opt.add_item("Низкая (180)", 0)
	_particle_opt.add_item("Средняя (360)", 1)
	_particle_opt.add_item("Высокая (640)", 2)
	_particle_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing_ui: particle_density_selected.emit(idx)
	)
	pr.add_child(_particle_opt)
	v.add_child(pr)
	_sdfgi_btn = CheckButton.new()
	_sdfgi_btn.text = "SDFGI (динамическое глобальное освещение, выше нагрузка на GPU)"
	_sdfgi_btn.toggled.connect(func(on: bool) -> void:
		if not _syncing_ui: sdfgi_toggled.emit(on)
	)
	v.add_child(_sdfgi_btn)
	var vr: HBoxContainer = HBoxContainer.new()
	vr.add_child(_mk_lbl("Громкость звука:", 190.0))
	_vol_slider = HSlider.new()
	_vol_slider.min_value = 0.0; _vol_slider.max_value = 1.0; _vol_slider.step = 0.02; _vol_slider.value = 0.55
	_vol_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vol_slider.value_changed.connect(func(val: float) -> void:
		if not _syncing_ui: volume_changed.emit(val)
	)
	vr.add_child(_vol_slider)
	v.add_child(vr)
	var ctrl_l: Label = Label.new()
	ctrl_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ctrl_l.modulate = COL_MUTED
	ctrl_l.text = "Управление:\nWASD — ходьба · ЛКМ — обзор и клик по стенду · ПКМ (зажать) — зум без захвата\nC — присед · Q/E — наклон · Пробел — прыжок · E — действие · F — взять/поставить · G — вернуть на стол · R — вращать деталь\nV — осмотр (колесо — зум) · X — разрез · %s — свет · T — замедление (1/10, 1/100) · B — стробоскоп · [ / ] — фаза строба · F5 — сброс · Esc — меню" % get_action_key_label(&"toggle_lights")
	v.add_child(ctrl_l)
	return v


func _build_summary_modal() -> void:
	_summary_modal = ColorRect.new()
	_summary_modal.color = Color(0.02, 0.024, 0.032, 0.94)
	_summary_modal.anchor_right = 1.0
	_summary_modal.anchor_bottom = 1.0
	_summary_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	var center: CenterContainer = CenterContainer.new()
	center.anchor_right = 1.0
	center.anchor_bottom = 1.0
	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(540.0, 0.0)
	card.add_theme_stylebox_override("panel", _make_style(COL_BG_DEEP, COL_MINT, 14.0, 28.0, 24.0))
	var v: VBoxContainer = VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	var t: Label = Label.new()
	t.text = "Уровень 1 завершён"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 24)
	t.modulate = COL_MINT
	_summary_title = t
	v.add_child(t)
	var krow: HBoxContainer = HBoxContainer.new()
	krow.add_theme_constant_override("separation", 10)
	var kt1: Dictionary = _make_kpi_tile("Макс. ср. тяга", "0.0 гс")
	var kt2: Dictionary = _make_kpi_tile("Диапазон частот", "0–0 Гц")
	var kt3: Dictionary = _make_kpi_tile("Макс. стенка", "20 °C")
	_summary_thrust = kt1["val"]; _summary_freq = kt2["val"]; _summary_temp = kt3["val"]
	krow.add_child(kt1["panel"]); krow.add_child(kt2["panel"]); krow.add_child(kt3["panel"])
	v.add_child(krow)
	_summary_body = Label.new()
	_summary_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_body.add_theme_font_size_override("font_size", 13)
	_summary_body.modulate = COL_TEXT
	v.add_child(_summary_body)
	var btn: Button = Button.new()
	btn.text = "Продолжить в песочнице"
	_style_button(btn, true)
	btn.pressed.connect(func() -> void:
		hide_summary_screen()
		resume_requested.emit()
	)
	v.add_child(btn)
	card.add_child(v)
	center.add_child(card)
	_summary_modal.add_child(center)
	add_child(_summary_modal)


func _rebuild_career_panel(ev: MissionEvaluator) -> void:
	for c: Node in _career_vbox.get_children():
		c.queue_free()
	var _ev_l1: bool = (ev.completed_missions.size() >= 3)
	var _ev_l2: bool = (_utube_ev_ref != null and _utube_ev_ref.is_level2_mastered())
	var _ev_l3: bool = (_valved_ev_ref != null and _valved_ev_ref.is_level3_mastered())
	var _ev_l4: bool = (_turbine_ev_ref != null and _turbine_ev_ref.is_level4_mastered())
	if _dev_level_opt != null and _dev_level_opt.item_count >= 5:
		var allow_all: bool = OS.is_debug_build()
		_dev_level_opt.set_item_disabled(0, false)
		_dev_level_opt.set_item_disabled(1, not (allow_all or _ev_l1))
		_dev_level_opt.set_item_disabled(2, not (allow_all or _ev_l2))
		_dev_level_opt.set_item_disabled(3, not (allow_all or _ev_l3))
		_dev_level_opt.set_item_disabled(4, not (allow_all or _ev_l4))
	var m_hdr: Label = Label.new()
	m_hdr.text = "Миссии Уровня 1"
	m_hdr.modulate = COL_AMBER
	_career_vbox.add_child(m_hdr)
	var m_defs: Array[Array] = [
		[MissionEvaluator.M1_FIRST_RUN, "«Первый запуск» — алюминиевая банка > 5 с"],
		[MissionEvaluator.M2_GLASS_LESSON, "«Стеклянный урок» — трещины стекла и разбор"],
		[MissionEvaluator.M3_THRUST, "«Тяга» — удержать ≥ 5 гс в течение 3 с"],
	]
	for md: Array in m_defs:
		var l: Label = Label.new()
		var done: bool = ev.completed_missions.has(str(md[0]))
		l.text = ("%s  %s" % ["✓" if done else "○", str(md[1])])
		l.modulate = COL_MINT if done else COL_TEXT
		_career_vbox.add_child(l)

	var road_hdr: Label = Label.new()
	road_hdr.text = "Миссии Уровня 2 — U-труба Локвуда–Хиллера"
	road_hdr.modulate = COL_AMBER
	_career_vbox.add_child(road_hdr)
	var m2_defs: Array[Array] = [
		[UTubeMissionEvaluator.M1_LOCK_IN, "«Захват стоячей волны» — устойчивая работа > 5 с"],
		[UTubeMissionEvaluator.M2_LENGTH_FREQ, "«Длина задаёт тон» — короткая vs длинная (≥ 25 %)"],
		[UTubeMissionEvaluator.M3_DUAL_THRUST, "«Двойная реактивная тяга» — ≥ 35 гс в течение 3 с"],
		[UTubeMissionEvaluator.M4_WAVE_AND_LIMIT, "«Стоячая волна и предел металла» — разрез + отказ + разбор"],
	]
	for md2: Array in m2_defs:
		var l2: Label = Label.new()
		var done2: bool = (_utube_ev_ref != null and _utube_ev_ref.completed_missions.has(str(md2[0])))
		l2.text = ("%s  %s" % ["✓" if done2 else "○", str(md2[1])])
		l2.modulate = COL_MINT if done2 else COL_TEXT
		_career_vbox.add_child(l2)

	var m3_hdr: Label = Label.new()
	m3_hdr.text = "Миссии Уровня 3 — Клапанный ПуВРД (λ/4)"
	m3_hdr.modulate = COL_AMBER
	_career_vbox.add_child(m3_hdr)
	var m3_defs: Array[Array] = [
		[ValvedMissionEvaluator.M1_VALVED_RUN, "«Устойчивый пуск» — работа > 5 с"],
		[ValvedMissionEvaluator.M2_COMPARE_VALVE, "«До и после замены» — сравнить изношенный и новый клапан"],
		[ValvedMissionEvaluator.M3_SLOWMO_INSPECT, "«Разрез и осмотр» — разрез + замедление 1/10× + осмотр [%s]" % get_action_key_label(&"interact")],
		[ValvedMissionEvaluator.M4_FAILURE_THEORY, "«Отказ и сравнение» — поломка/коробление + урок L1/L2/L3"],
	]
	for md3: Array in m3_defs:
		var l3: Label = Label.new()
		var done3: bool = (_valved_ev_ref != null and _valved_ev_ref.completed_missions.has(str(md3[0])))
		l3.text = ("%s  %s" % ["✓" if done3 else "○", str(md3[1])])
		l3.modulate = COL_MINT if done3 else COL_TEXT
		_career_vbox.add_child(l3)

	var m4_hdr: Label = Label.new()
	m4_hdr.text = "Миссии Уровня 4 — Газовая турбина (цикл Брайтона)"
	m4_hdr.modulate = COL_AMBER
	_career_vbox.add_child(m4_hdr)
	for md4: Dictionary in CareerData.get_turbine_missions():
		var l4: Label = Label.new()
		var done4: bool = (_turbine_ev_ref != null and _turbine_ev_ref.completed_missions.has(str(md4.get("id", ""))))
		l4.text = ("%s  «%s»" % ["✓" if done4 else "○", str(md4.get("title", ""))])
		l4.modulate = COL_MINT if done4 else COL_TEXT
		_career_vbox.add_child(l4)

	var m5_hdr: Label = Label.new()
	m5_hdr.text = "Миссии Уровня 5 — Малый ТРД (Финал карьеры)"
	m5_hdr.modulate = COL_AMBER
	_career_vbox.add_child(m5_hdr)
	for md5: Dictionary in CareerData.get_turbojet_missions():
		var l5: Label = Label.new()
		var done5: bool = (_turbojet_ev_ref != null and _turbojet_ev_ref.completed_missions.has(str(md5.get("id", ""))))
		l5.text = ("%s  «%s»" % ["✓" if done5 else "○", str(md5.get("title", ""))])
		l5.modulate = COL_MINT if done5 else COL_TEXT
		_career_vbox.add_child(l5)

	var map_hdr: Label = Label.new()
	map_hdr.text = "Дорожная карта карьеры"
	map_hdr.modulate = COL_AMBER
	_career_vbox.add_child(map_hdr)
	var mastered: bool = ev.completed_missions.size() >= 3
	var mastered2: bool = (_utube_ev_ref != null and _utube_ev_ref.is_level2_mastered())
	var mastered3: bool = (_valved_ev_ref != null and _valved_ev_ref.is_level3_mastered())
	var mastered4: bool = (_turbine_ev_ref != null and _turbine_ev_ref.is_level4_mastered())
	var mastered5: bool = (_turbojet_ev_ref != null and _turbojet_ev_ref.is_level5_mastered())
	for node_info: Dictionary in CareerData.get_career_nodes(mastered, mastered2, mastered3, mastered4, mastered5):
		var nid: int = int(node_info.get("id", 0))
		var is_open: bool = bool(node_info.get("unlocked", false))
		var card: PanelContainer = PanelContainer.new()
		var brd: Color = COL_MINT if (is_open and mastered) else (COL_AMBER if nid == 2 else COL_BORDER)
		card.add_theme_stylebox_override("panel", _make_style(COL_TILE, brd, 8.0, 12.0, 8.0))
		var cv: VBoxContainer = VBoxContainer.new()
		cv.add_theme_constant_override("separation", 2)
		var hr: HBoxContainer = HBoxContainer.new()
		var ttl: Label = Label.new()
		ttl.text = str(node_info.get("title", ""))
		ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ttl.add_theme_font_size_override("font_size", 12)
		ttl.modulate = COL_TEXT if is_open else (COL_AMBER if nid == 2 else COL_MUTED)
		hr.add_child(ttl)
		var st_lbl: Label = Label.new()
		st_lbl.text = str(node_info.get("status_ru", ""))
		st_lbl.add_theme_font_size_override("font_size", 10)
		st_lbl.modulate = COL_MINT if (is_open and mastered) else (COL_AMBER if is_open else COL_MUTED)
		hr.add_child(st_lbl)
		cv.add_child(hr)
		var sub: Label = Label.new()
		sub.text = str(node_info.get("subtitle", ""))
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.add_theme_font_size_override("font_size", 10)
		sub.modulate = COL_MUTED
		cv.add_child(sub)
		if not is_open:
			var req: Label = Label.new()
			req.text = str(node_info.get("requirement_ru", ""))
			req.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			req.add_theme_font_size_override("font_size", 10)
			req.modulate = Color(0.84, 0.72, 0.50) if nid == 2 else COL_MUTED
			cv.add_child(req)
		card.add_child(cv)
		_career_vbox.add_child(card)


func _rebuild_journal(save_mgr: SaveManager) -> void:
	var txt: String = ""
	for i: int in range(save_mgr.journal.size() - 1, -1, -1):
		var e: Dictionary = save_mgr.journal[i]
		var entry_txt: String = str(e.get("text", e.get("summary", "")))
		txt += "[color=#8a95a5][%.1f с][/color] %s\n" % [float(e.get("t", 0.0)), entry_txt]
	_journal_text.text = txt if txt != "" else "[i]Журнал пока пуст — запустите первый опыт.[/i]"


func _rebuild_achievements(ev: MissionEvaluator) -> void:
	var txt: String = ""
	for ad: Dictionary in CareerData.get_achievements_catalog():
		var got: bool = ev.achievements.has(str(ad["id"]))
		txt += ("%s [b]%s[/b] — %s\n" % ["[color=#3ce3b4]✓[/color]" if got else "○", str(ad["title"]), str(ad["desc"])])
	for ad2: Dictionary in CareerData.get_utube_achievements_catalog():
		var got2: bool = (_utube_ev_ref != null and _utube_ev_ref.achievements.has(str(ad2["id"])))
		txt += ("%s [b]%s[/b] — %s\n" % ["[color=#3ce3b4]✓[/color]" if got2 else "○", str(ad2["title"]), str(ad2["desc"])])
	for ad3: Dictionary in CareerData.get_valved_achievements_catalog():
		var got3: bool = (_valved_ev_ref != null and _valved_ev_ref.achievements.has(str(ad3["id"])))
		txt += ("%s [b]%s[/b] — %s\n" % ["[color=#3ce3b4]✓[/color]" if got3 else "○", str(ad3["title"]), str(ad3["desc"])])
	for ad4: Dictionary in CareerData.get_turbine_achievements_catalog():
		var got4: bool = (_turbine_ev_ref != null and _turbine_ev_ref.unlocked_achievements.has(str(ad4["id"])))
		txt += ("%s [b]%s[/b] — %s\n" % ["[color=#3ce3b4]✓[/color]" if got4 else "○", str(ad4["title"]), str(ad4["desc"])])
	for ad5: Dictionary in CareerData.get_turbojet_achievements_catalog():
		var got5: bool = (_turbojet_ev_ref != null and _turbojet_ev_ref.unlocked_achievements.has(str(ad5["id"])))
		txt += ("%s [b]%s[/b] — %s\n" % ["[color=#3ce3b4]✓[/color]" if got5 else "○", str(ad5["title"]), str(ad5["desc"])])
	_ach_text.text = txt


func _mk_lbl(txt: String, w: float) -> Label:
	var l: Label = Label.new()
	l.text = txt
	l.custom_minimum_size = Vector2(w, 0.0)
	l.modulate = COL_TEXT
	return l
