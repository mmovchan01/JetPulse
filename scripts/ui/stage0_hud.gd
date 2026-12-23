class_name Stage0Hud
extends CanvasLayer

## Stage 0 Russian HUD: crosshair, contextual prompt, mode badges, controls help,
## debug overlay (FPS, frame time, sim time, player height), pause menu,
## and career screen with five locked-looking nodes.

signal resume_requested
signal reset_requested
signal cutaway_toggled(active: bool)
signal slow_motion_selected(scale_idx: int)
signal strobe_toggled(active: bool)
signal quality_selected(preset: int)
signal quit_requested

var _crosshair: Control
var _prompt_lbl: Label
var _mode_lbl: Label
var _debug_lbl: Label
var _help_panel: PanelContainer
var _help_lbl: Label
var _toast_lbl: Label
var _toast_timer: float = 0.0

var _overlay: Control
var _tabs: TabContainer
var _cutaway_chk: CheckButton
var _strobe_chk: CheckButton
var _slow_opt: OptionButton
var _quality_opt: OptionButton
var _controls_table_lbl: Label
var _syncing: bool = false


func _ready() -> void:
	layer = 10
	_build_hud()
	_build_overlay()
	_overlay.visible = false


func get_action_key_label(action_name: StringName) -> String:
	if not InputMap.has_action(action_name):
		return "?"
	var events: Array[InputEvent] = InputMap.action_get_events(action_name)
	if events.is_empty():
		return "?"
	var ev: InputEvent = events[0]
	var result: String = ev.as_text()
	if ev is InputEventKey:
		var kev: InputEventKey = ev
		var code: int = kev.physical_keycode if kev.physical_keycode != 0 else kev.keycode
		var txt: String = OS.get_keycode_string(code)
		match txt:
			"Escape":
				result = "Esc"
			"Space":
				result = "Пробел"
			"Control":
				result = "Ctrl"
			_:
				result = txt
	return result


func set_overlay_open(open: bool) -> void:
	_overlay.visible = open
	_crosshair.visible = not open
	_prompt_lbl.visible = not open
	_help_panel.visible = not open


func is_overlay_open() -> bool:
	return _overlay.visible


func open_career_tab() -> void:
	set_overlay_open(true)
	_tabs.current_tab = 1


func push_toast(msg: String) -> void:
	_toast_lbl.text = msg
	_toast_lbl.visible = true
	_toast_timer = 3.8


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_lbl.visible = false


func update_hud(
	snap: Dictionary,
	fps: float,
	frame_ms: float,
	eye_h_m: float,
	cap_h_m: float,
	player_pos: Vector3,
	prompt_ru: String,
	cutaway_on: bool,
	inspect_on: bool,
	inspect_label: String,
	is_crouched: bool,
	quality_preset: int
) -> void:
	# Debug overlay (top-right): FPS, frame time, simulation time, player height
	var scale_val: float = float(snap.get("time_scale", 1.0))
	var scale_str: String = "1×"
	if scale_val < 0.05:
		scale_str = "1/100"
	elif scale_val < 0.5:
		scale_str = "1/10"
	_debug_lbl.text = (
		"ОТЛАДКА — ЭТАП 0 (ЗАГЛУШКА)\n"
		+ "FPS: %.0f | Кадр: %.2f мс\n" % [fps, frame_ms]
		+ "Симуляция: %.2f с (%d шагов, %d Гц)\n" % [
			float(snap.get("sim_time_s", 0.0)),
			int(snap.get("step_count", 0)),
			int(snap.get("fixed_hz", 240)),
		]
		+ "Скорость времени: %s | Фаза заглушки: %.0f°\n" % [
			scale_str,
			rad_to_deg(float(snap.get("stub_phase_rad", 0.0))),
		]
		+ "Рост (глаза / капсула): %.2f / %.2f м\n" % [eye_h_m, cap_h_m]
		+ "Позиция: (%.2f, %.2f, %.2f) м" % [player_pos.x, player_pos.y, player_pos.z]
	)

	# Mode badges
	var badges: PackedStringArray = PackedStringArray()
	badges.append("ЭТАП 0: ЗАГЛУШКА")
	if is_crouched:
		badges.append("ПРИСЕД")
	if cutaway_on:
		badges.append("РАЗРЕЗ")
	if scale_val < 0.05:
		badges.append("ЗАМЕДЛЕНИЕ 1/100")
	elif scale_val < 0.5:
		badges.append("ЗАМЕДЛЕНИЕ 1/10")
	if bool(snap.get("strobe_enabled", false)):
		badges.append("СТРОБОСКОП %.0f°" % float(snap.get("strobe_phase_deg", 90.0)))
	if inspect_on:
		badges.append("ОСМОТР: " + inspect_label)
	_mode_lbl.text = "  •  ".join(badges)

	# Bottom contextual prompt
	if inspect_on:
		_prompt_lbl.text = "Осмотр: %s | Мышь — орбита | Колесо — зум | [%s] Выход" % [
			inspect_label,
			get_action_key_label(&"inspect"),
		]
	elif prompt_ru != "":
		_prompt_lbl.text = "[%s / %s] %s | [%s] Поворот | [%s] Осмотр" % [
			get_action_key_label(&"interact"),
			get_action_key_label(&"pickup"),
			prompt_ru,
			get_action_key_label(&"rotate_part"),
			get_action_key_label(&"inspect"),
		]
	else:
		_prompt_lbl.text = "[%s] Пауза и карьера | Наведите на «Тестовый модуль» на верстаке" % [
			get_action_key_label(&"pause"),
		]

	if _overlay.visible:
		_syncing = true
		_cutaway_chk.button_pressed = cutaway_on
		_strobe_chk.button_pressed = bool(snap.get("strobe_enabled", false))
		var sc_idx: int = 0
		if scale_val < 0.05:
			sc_idx = 2
		elif scale_val < 0.5:
			sc_idx = 1
		_slow_opt.select(sc_idx)
		_quality_opt.select(quality_preset)
		_syncing = false


func _build_hud() -> void:
	_crosshair = Control.new()
	_crosshair.anchor_left = 0.5
	_crosshair.anchor_top = 0.5
	_crosshair.anchor_right = 0.5
	_crosshair.anchor_bottom = 0.5
	var dot: ColorRect = ColorRect.new()
	dot.color = Color(0.96, 0.92, 0.80, 0.88)
	dot.size = Vector2(4.0, 4.0)
	dot.position = Vector2(-2.0, -2.0)
	_crosshair.add_child(dot)
	add_child(_crosshair)

	# Controls help card (top-left)
	_help_panel = PanelContainer.new()
	_help_panel.position = Vector2(14.0, 14.0)
	_help_lbl = Label.new()
	_help_lbl.add_theme_font_size_override("font_size", 12)
	_help_lbl.text = _build_compact_controls_text()
	_help_panel.add_child(_help_lbl)
	add_child(_help_panel)

	# Debug overlay (top-right)
	var dbg_panel: PanelContainer = PanelContainer.new()
	dbg_panel.anchor_left = 1.0
	dbg_panel.anchor_right = 1.0
	dbg_panel.offset_left = -355.0
	dbg_panel.offset_right = -14.0
	dbg_panel.offset_top = 14.0
	_debug_lbl = Label.new()
	_debug_lbl.add_theme_font_size_override("font_size", 12)
	dbg_panel.add_child(_debug_lbl)
	add_child(dbg_panel)

	# Mode badges (top-center)
	_mode_lbl = Label.new()
	_mode_lbl.anchor_left = 0.5
	_mode_lbl.anchor_right = 0.5
	_mode_lbl.offset_left = -260.0
	_mode_lbl.offset_right = 260.0
	_mode_lbl.offset_top = 14.0
	_mode_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mode_lbl.modulate = Color(1.0, 0.84, 0.36)
	add_child(_mode_lbl)

	# Toast
	_toast_lbl = Label.new()
	_toast_lbl.anchor_left = 0.5
	_toast_lbl.anchor_right = 0.5
	_toast_lbl.offset_left = -280.0
	_toast_lbl.offset_right = 280.0
	_toast_lbl.offset_top = 48.0
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.modulate = Color(0.55, 0.96, 0.70)
	_toast_lbl.visible = false
	add_child(_toast_lbl)

	# Bottom prompt
	_prompt_lbl = Label.new()
	_prompt_lbl.anchor_left = 0.5
	_prompt_lbl.anchor_right = 0.5
	_prompt_lbl.anchor_top = 1.0
	_prompt_lbl.anchor_bottom = 1.0
	_prompt_lbl.offset_left = -480.0
	_prompt_lbl.offset_right = 480.0
	_prompt_lbl.offset_top = -34.0
	_prompt_lbl.offset_bottom = -8.0
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.add_theme_font_size_override("font_size", 13)
	add_child(_prompt_lbl)


func _build_compact_controls_text() -> String:
	return (
		"УПРАВЛЕНИЕ (Этап 0)\n"
		+ "%s/%s/%s/%s — ходьба | %s — прыжок\n" % [
			get_action_key_label(&"move_forward"),
			get_action_key_label(&"move_left"),
			get_action_key_label(&"move_back"),
			get_action_key_label(&"move_right"),
			get_action_key_label(&"jump"),
		]
		+ "%s — присед | %s/%s — наклон\n" % [
			get_action_key_label(&"crouch"),
			get_action_key_label(&"lean_left"),
			get_action_key_label(&"lean_right"),
		]
		+ "%s — взять/поставить | %s — поворот\n" % [
			get_action_key_label(&"pickup"),
			get_action_key_label(&"rotate_part"),
		]
		+ "%s — действие/гнездо | %s — осмотр\n" % [
			get_action_key_label(&"interact"),
			get_action_key_label(&"inspect"),
		]
		+ "%s — разрез | %s — замедл. | %s — строб\n" % [
			get_action_key_label(&"cutaway"),
			get_action_key_label(&"slow_motion"),
			get_action_key_label(&"strobe"),
		]
		+ "%s — меню/карьера | %s — сброс" % [
			get_action_key_label(&"pause"),
			get_action_key_label(&"reset_experiment"),
		]
	)


func _build_overlay() -> void:
	_overlay = ColorRect.new()
	_overlay.color = Color(0.03, 0.04, 0.05, 0.84)
	_overlay.anchor_right = 1.0
	_overlay.anchor_bottom = 1.0
	add_child(_overlay)

	var center: CenterContainer = CenterContainer.new()
	center.anchor_right = 1.0
	center.anchor_bottom = 1.0
	_overlay.add_child(center)

	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(760.0, 520.0)
	center.add_child(card)

	var main_v: VBoxContainer = VBoxContainer.new()
	card.add_child(main_v)

	var header: Label = Label.new()
	header.text = "JetPulse — Этап 0 (Каркас Godot 4.8)"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 20)
	main_v.add_child(header)

	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_v.add_child(_tabs)

	_build_tab_pause()
	_build_tab_career()
	_build_tab_about()

	var footer: HBoxContainer = HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	var btn_resume: Button = Button.new()
	btn_resume.text = "Продолжить"
	btn_resume.pressed.connect(func() -> void: resume_requested.emit())
	var btn_reset: Button = Button.new()
	btn_reset.text = "Сбросить сцену"
	btn_reset.pressed.connect(func() -> void: reset_requested.emit())
	var btn_quit: Button = Button.new()
	btn_quit.text = "Выход"
	btn_quit.pressed.connect(func() -> void: quit_requested.emit())
	footer.add_child(btn_resume)
	footer.add_child(btn_reset)
	footer.add_child(btn_quit)
	main_v.add_child(footer)


func _build_tab_pause() -> void:
	var v: VBoxContainer = VBoxContainer.new()
	v.name = "Пауза и управление"
	_tabs.add_child(v)

	_controls_table_lbl = Label.new()
	_controls_table_lbl.text = _build_compact_controls_text()
	_controls_table_lbl.add_theme_font_size_override("font_size", 13)
	v.add_child(_controls_table_lbl)

	var sep: HSeparator = HSeparator.new()
	v.add_child(sep)

	_cutaway_chk = CheckButton.new()
	_cutaway_chk.text = "Флаг режима разреза (заготовка для Этапа 1)"
	_cutaway_chk.toggled.connect(func(on: bool) -> void:
		if not _syncing:
			cutaway_toggled.emit(on)
	)
	v.add_child(_cutaway_chk)

	_strobe_chk = CheckButton.new()
	_strobe_chk.text = "Стробоскоп заглушки симуляции"
	_strobe_chk.toggled.connect(func(on: bool) -> void:
		if not _syncing:
			strobe_toggled.emit(on)
	)
	v.add_child(_strobe_chk)

	var s_row: HBoxContainer = HBoxContainer.new()
	var s_lbl: Label = Label.new()
	s_lbl.text = "Скорость времени заглушки: "
	_slow_opt = OptionButton.new()
	_slow_opt.add_item("1× (норма)", 0)
	_slow_opt.add_item("1/10 (замедление)", 1)
	_slow_opt.add_item("1/100 (сверхзамедление)", 2)
	_slow_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing:
			slow_motion_selected.emit(idx)
	)
	s_row.add_child(s_lbl)
	s_row.add_child(_slow_opt)
	v.add_child(s_row)

	var q_row: HBoxContainer = HBoxContainer.new()
	var q_lbl: Label = Label.new()
	q_lbl.text = "Пресет качества (Forward+): "
	_quality_opt = OptionButton.new()
	_quality_opt.add_item("Низкое", 0)
	_quality_opt.add_item("Среднее", 1)
	_quality_opt.add_item("Высокое", 2)
	_quality_opt.item_selected.connect(func(idx: int) -> void:
		if not _syncing:
			quality_selected.emit(idx)
	)
	q_row.add_child(q_lbl)
	q_row.add_child(_quality_opt)
	v.add_child(q_row)


func _build_tab_career() -> void:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.name = "Карьера"
	var list: VBoxContainer = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)

	var intro: Label = Label.new()
	intro.text = "Карьера: 5 узлов (на Этапе 0 двигатели ещё не реализованы — показаны как заблокированные)."
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.modulate = Color(0.95, 0.80, 0.44)
	list.add_child(intro)

	var nodes: Array[Dictionary] = [
		{
			"title": "🔒 1. Бесклапанный ПуВРД из стеклянной банки",
			"desc": "Резонатор Гельмгольца, пределы смеси, термошок стекла. Ожидает Этапа 1 (сейчас доступна мастерская Этапа 0).",
		},
		{
			"title": "🔒 2. Бесклапанный U-образный ПуВРД (Локвуда–Хиллера)",
			"desc": "Акустические моды труб и обратный поток. Требуется завершить Уровень 1.",
		},
		{
			"title": "🔒 3. Клапанный ПуВРД с лепестковым клапаном",
			"desc": "Обратный лепестковый клапан и усталость лепестков. Требуется завершить Уровень 2.",
		},
		{
			"title": "🔒 4. Газовая турбина на базе турбокомпрессора",
			"desc": "Редуцированный цикл Брайтона, инерция ротора и пуск. Требуется завершить Уровень 3.",
		},
		{
			"title": "🔒 5. Малый турбореактивный двигатель (ТРД)",
			"desc": "Сопло, помпаж, горячий пуск, перегрев и обороты. Требуется завершить Уровень 4.",
		},
	]
	for info: Dictionary in nodes:
		var box: PanelContainer = PanelContainer.new()
		var inner: VBoxContainer = VBoxContainer.new()
		var t: Label = Label.new()
		t.text = str(info["title"])
		t.modulate = Color(0.76, 0.78, 0.82)
		var d: Label = Label.new()
		d.text = str(info["desc"])
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.modulate = Color(0.60, 0.64, 0.68)
		d.add_theme_font_size_override("font_size", 12)
		inner.add_child(t)
		inner.add_child(d)
		box.add_child(inner)
		list.add_child(box)

	_tabs.add_child(scroll)


func _build_tab_about() -> void:
	var v: VBoxContainer = VBoxContainer.new()
	v.name = "Справка"
	var txt: Label = Label.new()
	txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt.text = (
		"Этап 0 — фундамент проекта JetPulse на Godot 4.8 Standard (Forward+, типизированный GDScript).\n\n"
		+ "• Симуляция работает в заглушке SimShell с фиксированным шагом 240 Гц независимо от FPS рендера.\n"
		+ "• Двигатели на этом этапе намеренно не подключены.\n"
		+ "• Проект носит исключительно образовательный характер: без инструкций по изготовлению реальных устройств, бытовых размеров и обхода безопасности."
	)
	v.add_child(txt)
	_tabs.add_child(v)
