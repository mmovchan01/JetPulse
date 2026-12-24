class_name CareerData
extends RefCounted

## Static Russian educational content: 5 career nodes, 3 Level 1 missions, vessels/lids labels,
## failure explanations, achievements, and engineering glossary (no DIY fabrication instructions).


static func get_action_key_label(action_name: StringName) -> String:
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


static func get_career_nodes(
	level1_mastered: bool,
	level2_mastered: bool = false,
	level3_mastered: bool = false,
	level4_mastered: bool = false,
	level5_mastered: bool = false
) -> Array[Dictionary]:
	return [
		{
			"id": 1,
			"title": "1. Бесклапанный ПуВРД (банка)",
			"subtitle": "Сборка (крепление + сосуд + крышка), резонатор Гельмгольца, термошок стекла, перегрев металла",
			"unlocked": true,
			"implemented": true,
			"status_ru": "ВЫПОЛНЕНО" if level1_mastered else "ДОСТУПНО",
			"requirement_ru": "Открыт всегда — стартовый уровень карьеры.",
		},
		{
			"id": 2,
			"title": "2. Бесклапанный U-образный ПуВРД (тип Локвуда–Хиллера)",
			"subtitle": "1D-акустические моды труб (λ/2), фазировка волн давления, тяга из двух концов и предел металла",
			"unlocked": level1_mastered,
			"implemented": true,
			"status_ru": "ВЫПОЛНЕНО" if level2_mastered else ("ДОСТУПНО" if level1_mastered else "ЗАБЛОКИРОВАНО"),
			"requirement_ru": (
				"Открыт: завершите 4 миссии U-трубы, чтобы разблокировать Уровень 3."
				if level1_mastered
				else "Требуется завершить все 3 миссии Уровня 1 (для тестов доступен переключатель [DEV] в меню Стенд)."
			),
		},
		{
			"id": 3,
			"title": "3. Клапанный ПуВРД с лепестковым клапаном",
			"subtitle": "Динамический лепестковый клапан (FSI + λ/4), обратная утечка, нагрев, износ, усталость и замена",
			"unlocked": level2_mastered,
			"implemented": true,
			"status_ru": "ВЫПОЛНЕНО" if level3_mastered else ("ДОСТУПНО" if level2_mastered else "ЗАБЛОКИРОВАНО"),
			"requirement_ru": (
				"Открыт: завершите 4 миссии клапанного ПуВРД (вкл. сравнение до/после замены и осмотр), чтобы разблокировать Уровень 4."
				if level2_mastered
				else "Требуется завершить все 4 миссии Уровня 2 (для тестов доступен переключатель [DEV] в меню Стенд)."
			),
		},
		{
			"id": 4,
			"title": "4. Газовая турбина на базе турбокомпрессора",
			"subtitle": "Непрерывный цикл Брайтона, карты компрессора/турбины, инерция ротора, помпаж и смазка",
			"unlocked": level3_mastered,
			"implemented": true,
			"status_ru": "ВЫПОЛНЕНО" if level4_mastered else ("ДОСТУПНО" if level3_mastered else "ЗАБЛОКИРОВАНО"),
			"requirement_ru": (
				"Открыт: завершите 5 миссий газовой турбины (вкл. чистый пуск < 800 °C и диагностику помпажа)."
				if level3_mastered
				else "Требуется завершить все 4 миссии Уровня 3 (для тестов доступен переключатель [DEV] в меню Стенд)."
			),
		},
		{
			"id": 5,
			"title": "5. Малый турбореактивный двигатель (ТРД)",
			"subtitle": "Осевая схема с сужающимся соплом, полный цикл, восстановление горячего пуска, песочница и финал карьеры",
			"unlocked": level4_mastered,
			"implemented": true,
			"status_ru": "КАРЬЕРА ЗАВЕРШЕНА" if level5_mastered else ("ДОСТУПНО" if level4_mastered else "ЗАБЛОКИРОВАНО"),
			"requirement_ru": (
				"Финал карьеры открыт! Завершите все 5 миссий ТРД (включая восстановление после горячего пуска и штатный останов/перезапуск)."
				if level4_mastered
				else "Требуется завершить все 5 миссий Уровня 4 (для тестов доступен переключатель [DEV] в меню Стенд)."
			),
		},
	]


static func get_level1_missions() -> Array[Dictionary]:
	return [
		{
			"id": MissionEvaluator.M1_FIRST_RUN,
			"title": "Первый запуск",
			"desc": "Соберите двигатель с алюминиевой банкой (крепление + сосуд + крышка) и удерживайте устойчивую работу более 5 с. Открывает Песочницу Уровня 1.",
		},
		{
			"id": MissionEvaluator.M2_GLASS_LESSON,
			"title": "Стеклянный урок",
			"desc": "Установите стеклянную банку, запустите её до появления трещин (термошок) и подтвердите чтение объяснения причины отказа.",
		},
		{
			"id": MissionEvaluator.M3_THRUST,
			"title": "Тяга",
			"desc": "Получите среднюю тягу не менее 5 гс и удерживайте её непрерывно в течение 3 с.",
		},
	]


static func get_achievements_catalog() -> Array[Dictionary]:
	return [
		{"id": "ach_first_pulse", "title": "Первый импульс", "desc": "Выполнить первый устойчивый цикл сгорания."},
		{"id": "ach_grams_count", "title": "Грамм-сила — тоже тяга", "desc": "Получить среднюю тягу не менее 5 гс."},
		{"id": "ach_lean_mix", "title": "Тонкая смесь", "desc": "Зафиксировать отказ от бедной смеси."},
		{"id": "ach_black_smoke", "title": "Чёрный дым", "desc": "Зафиксировать залив или копоть богатой смеси."},
		{"id": "ach_overheat", "title": "Предел металла", "desc": "Довести металлический сосуд до перегрева."},
		{"id": "ach_resonance", "title": "Слышу резонанс", "desc": "Зафиксировать сдвиг частоты ≥ 10 % при смене геометрии."},
		{"id": "ach_thermal_lesson", "title": "Урок термошока", "desc": "Довести стекло до трещин или разрушения."},
		{"id": "ach_cutaway_engineer", "title": "Инженер разреза", "desc": "Включить режим разреза на работающем двигателе."},
	]


static func get_vessel_label_ru(v_type: int) -> String:
	return str(JamJarParams.get_vessel_entry(v_type).get("label_ru", "Неизвестный сосуд"))


static func get_vessel_short_ru(v_type: int) -> String:
	return str(JamJarParams.get_vessel_entry(v_type).get("short_ru", "—"))


static func get_vessel_hazard_ru(v_type: int) -> String:
	return str(JamJarParams.get_vessel_entry(v_type).get("hazard_note_ru", ""))


static func get_lid_label_ru(l_preset: int) -> String:
	match l_preset:
		JamJarParams.LidPreset.STANDARD:
			return "Крышка А: стандартная горловина"
		JamJarParams.LidPreset.WIDE_THROAT:
			return "Крышка Б: широкая горловина (выше Гц)"
		JamJarParams.LidPreset.LONG_NECK:
			return "Крышка В: длинная узкая горловина (ниже Гц)"
		_:
			return "Неизвестная крышка"


static func get_lid_short_ru(l_preset: int) -> String:
	match l_preset:
		JamJarParams.LidPreset.STANDARD:
			return "Стандарт"
		JamJarParams.LidPreset.WIDE_THROAT:
			return "Широкая"
		JamJarParams.LidPreset.LONG_NECK:
			return "Длинная"
		_:
			return "—"


static func get_failure_text(reason: int) -> Dictionary:
	match reason:
		JamJarState.FailureReason.NOT_ASSEMBLED:
			return {
				"title": "Стенд не собран",
				"body": "Перед зажиганием установите все три элемента: крепление стенда, сосуд и крышку с условной горловиной.",
			}
		JamJarState.FailureReason.NO_FUEL:
			return {
				"title": "Топливо закончилось",
				"body": "В виртуальном резервуаре нет топлива. Выполните дозаправку или увеличьте начальную заправку.",
			}
		JamJarState.FailureReason.NO_OXYGEN:
			return {
				"title": "Нехватка кислорода",
				"body": "В камере недостаточно свежего воздуха (O₂) для продолжения окисления топлива.",
			}
		JamJarState.FailureReason.LEAN_MISFIRE:
			return {
				"title": "Бедная смесь — нет воспламенения",
				"body": "Коэффициент избытка топлива φ ниже нижнего предела (0.55). Искра щёлкает впустую без устойчивого горения. Увеличьте подачу топлива.",
			}
		JamJarState.FailureReason.RICH_FLOOD:
			return {
				"title": "Богатая смесь — залив камеры",
				"body": "φ выше верхнего предела (2.65): паров топлива слишком много, кислорода мало. Возникают оранжевая копоть, сажа и глухое затухание.",
			}
		JamJarState.FailureReason.FLAMEOUT:
			return {
				"title": "Срыв пламени",
				"body": "Подача топлива, температура газа или запас радикалов упали ниже порога самоподдержания пульсации.",
			}
		JamJarState.FailureReason.THERMAL_SHOCK_SHATTER:
			return {
				"title": "Термошок и разрушение стекла",
				"body": "Внутренняя поверхность стекла нагрелась намного быстрее наружной. Растягивающие термические напряжения превысили предел прочности хрупкого материала — поэтому стекло служит учебным уроком отказа, а не материалом двигателя.",
			}
		JamJarState.FailureReason.OVERHEAT:
			return {
				"title": "Перегрев металлической стенки",
				"body": "Температура стенки достигла порога разупрочнения материала (для тонкой алюминиевой модели ~410 °C, для стали ~900 °C). В отличие от стекла, металл не растрескивается от термошока, но теряет прочность при перегреве.",
			}
		JamJarState.FailureReason.OVERPRESSURE:
			return {
				"title": "Избыточное давление — предел сосуда",
				"body": "Пиковый скачок давления превысил заданный в данных предел прочности оболочки. Крупные нагретые или находящиеся под давлением ёмкости (например, виртуальный сосуд 20 л) крайне опасны в реальности! Симулятор не содержит рабочих размеров или инструкций и используется только для изучения влияния объёма на частоту и давление.",
			}
		_:
			return {"title": "", "body": ""}


static func get_mixture_label_ru(mix_state: int) -> String:
	match mix_state:
		JamJarState.MixtureState.EMPTY:
			return "Пусто"
		JamJarState.MixtureState.TOO_LEAN:
			return "Слишком бедная"
		JamJarState.MixtureState.IGNITABLE:
			return "Воспламеняемая"
		JamJarState.MixtureState.OPTIMAL:
			return "Оптимальная"
		JamJarState.MixtureState.TOO_RICH:
			return "Слишком богатая"
		JamJarState.MixtureState.FLOODED:
			return "Залита"
		_:
			return "—"


static func get_glass_label_ru(glass_state: int) -> String:
	match glass_state:
		JamJarState.GlassState.INTACT:
			return "Целое"
		JamJarState.GlassState.STRESSED:
			return "Напряжено"
		JamJarState.GlassState.CRACKED:
			return "Трещины!"
		JamJarState.GlassState.SHATTERED:
			return "Разбито"
		_:
			return "—"


static func get_glossary_entries() -> Array[Dictionary]:
	return [
		{
			"term": "Резонатор Гельмгольца",
			"text": "Компактная полость с горловиной: столб газа в горловине играет роль «массы», сжимаемый воздух внутри — «пружины». Частота f = (c / 2π)·√(A / (V·L_eff)).",
		},
		{
			"term": "Почему алюминий, сталь и стекло ведут себя по-разному",
			"text": "Стекло прозрачно (видно пульсации), но плохо проводит тепло и хрупко — перепад температур быстро вызывает трещины и осколки. Алюминий лёгок и хорошо проводит тепло, но быстрее достигает предела разупрочнения (~410 °C). Сталь выдерживает существенно более высокую температуру (~900 °C).",
		},
		{
			"term": "Коэффициент эквивалентности φ",
			"text": "Отношение фактического отношения топливо/воздух к стехиометрическому. Вне диапазона воспламеняемости (0.55–2.65) искра не запускает устойчивое горение.",
		},
		{
			"term": "Тяга в грамм-силах (гс)",
			"text": "1 гс ≈ 9.807 мН. Небольшие модели ПуВРД выдают единицы–десятки грамм-сил, а не килограммы.",
		},
		{
			"term": "Режим разреза и стробоскоп",
			"text": "Металлические банки непрозрачны без режима разреза. Разрез и стробоскоп показывают живые поля давления, температуры, смеси и потока из симуляции.",
		},
		{
			"term": "Образовательная граница",
			"text": "Все размеры и объёмы являются абстрактными параметрами виртуальной модели для изучения физических принципов и опасностей, а не инструкцией по изготовлению.",
		},
		{
			"term": "Рентген-частицы и спектр чёрного тела",
			"text": "Частицы-трассеры рождаются пропорционально массовому расходу газа: холодный воздух почти прозрачен, горячие продукты меняют цвет по откалиброванной таблице излучения чёрного тела (тёмно-красный → оранжевый → жёлто-белый). Полосы давления движутся с расчётной скоростью звука c = √(γRT).",
		},
		{
			"term": "Дозвуковое сопло и отсутствие скачков Маха",
			"text": "Реактивные диски (ромбы Маха) возникают только в недорасширенной сверхзвуковой струе при критическом перепаде давления p0/pe ≥ ((γ+1)/2)^(γ/(γ−1)) ≈ 1.893 (γ=1.4; для воздуха симуляции γ=1.38 → 1.881). Бесклапанные банка и U-труба работают дозвуковым потоком, поэтому дисков Маха у них нет.",
		},
		{
			"term": "Крупный сосуд 20 л (только песочница)",
			"text": "ОПАСНОСТЬ: реальные крупные сосуды под давлением или при нагреве взрывоопасны. Виртуальная ёмкость 20 л даёт только учебное сравнение: частота падает как ~1/√V, тепловая инерция резко растёт, а пиковое давление при избытке топлива может превысить предел стенки.",
		},
		{
			"term": "U-труба Локвуда–Хиллера (λ/2) против банки (Гельмгольц)",
			"text": "В банке давление почти однородно по объёму, а частота задаётся «массой» газа в горле и «пружиной» полости. В U-образной бесклапанной трубе два открытых конца образуют узлы давления (ΔP≈0), а в изгибе формируется пучность ΔP — полуволновая стоячая волна (f ≈ c / (2·L_eff)). Обе струи направлены назад и складывают тягу. Модель является учебным 1D-приближением, а не точным инженерным расчётом.",
		},
		{
			"term": "Клапанный ПуВРД (λ/4) против обоих бесклапанных (банка и U-труба)",
			"text": "В отличие от банки (Гельмгольц, 1 горловина) и U-трубы (λ/2, два открытых конца, аэродинамический затвор), клапанный ПуВРД имеет механический лепестковый клапан. Он открывается при разрежении и захлопывается при вспышке, запирая передний торец. Образуется четвертьволновая труба (λ/4): пучность давления прямо у клапана, узел на сопле, выше давление и тяга. Плата за это — нагрев, износ посадки, обратная утечка газов, флаттер и усталостная поломка лепестков.",
		},
		{
			"term": "Газовая турбина (цикл Брайтона) против ПуВРД (Уровни 1–3)",
			"text": "ПуВРД работает импульсно (100–250 Гц) за счёт акустического резонанса (Гельмгольц, λ/2 или λ/4) и не имеет вращающегося компрессора: давление в нём скачет пиками, а поток пульсирует. Газовая турбина (Уровень 4) — это непрерывный поток (цикл Брайтона): компрессор на общем валу постоянно сжимает воздух (P2), в камере сгорания пламя горит без пауз при почти постоянном давлении, затем горячий газ расширяется в турбине, приводя компрессор и полезную нагрузку. Плюсы — ровная тяга, мощность на валу и отсутствие акустической настройки длины; плата — строгая процедура запуска (масло → раскрутка → розжиг → плавное топливо), инерция ротора, предел температуры перед турбиной (TIT), опасность помпажа компрессора и зависимость от масляной плёнки подшипников.",
		},
		{
			"term": "Малый ТРД (Уровень 5): чистая реактивная тяга без форсажа",
			"text": "В отличие от вальной турбины (Уровень 4), у малого ТРД нет генератора на валу: турбина отбирает ровно столько работы, сколько нужно компрессору и на трение, а остаточное давление газа расширяется в сужающемся сопле (станция 8) в скоростную струю (тяга измеряется в ньютонах и кгс на тензодатчике тележки). Без форсажной камеры и с сужающимся соплом (M ≤ 1) скачков Маха не возникает. На модели честно воспроизведены только отказы, которые следуют из уравнений: горячий пуск (с реальным охлаждением продувкой и перезапуском), срыв пламени, перегрев турбины, разнос ротора и помпаж компрессора.",
		},
	]


static func get_utube_material_short_ru(m_type: int) -> String:
	return str(UTubeParams.get_variant_entry(m_type).get("short_ru", "—"))


static func get_utube_material_label_ru(m_type: int) -> String:
	return str(UTubeParams.get_variant_entry(m_type).get("label_ru", "—"))


static func get_utube_hazard_ru(m_type: int) -> String:
	return str(UTubeParams.get_variant_entry(m_type).get("hazard_note_ru", ""))


static func get_utube_length_short_ru(l_preset: int) -> String:
	match l_preset:
		UTubeParams.LengthPreset.SHORT:
			return "Короткая (0.85 м)"
		UTubeParams.LengthPreset.STANDARD:
			return "Стандарт (1.15 м)"
		UTubeParams.LengthPreset.LONG:
			return "Длинная (1.55 м)"
		_:
			return "—"


static func get_utube_mixture_label_ru(mix_state: int) -> String:
	match mix_state:
		UTubeState.MixtureState.EMPTY: return "Пусто"
		UTubeState.MixtureState.TOO_LEAN: return "Слишком бедная"
		UTubeState.MixtureState.IGNITABLE: return "Воспламеняемая"
		UTubeState.MixtureState.OPTIMAL: return "Оптимальная"
		UTubeState.MixtureState.TOO_RICH: return "Слишком богатая"
		UTubeState.MixtureState.FLOODED: return "Залита"
		_: return "—"


static func get_utube_failure_text(reason: int) -> Dictionary:
	match reason:
		UTubeState.FailureReason.NOT_ASSEMBLED:
			return {
				"title": "U-стенд не собран",
				"body": "Перед запуском установите раму крепления, U-трубу и топливно-искровой коллектор на изгибе.",
			}
		UTubeState.FailureReason.NO_FUEL:
			return {
				"title": "Топливо закончилось",
				"body": "Резервуар пуст — выполните дозаправку в меню [%s]." % get_action_key_label(&"pause"),
			}
		UTubeState.FailureReason.LEAN_MISFIRE:
			return {
				"title": "Бедная смесь U-трубы (φ < 0.65)",
				"body": "Окно запуска U-трубы уже, чем у банки: слишком мало топлива не даёт начального импульса давления для захвата стоячей волны λ/2. Увеличьте подачу до ~40–55 %.",
			}
		UTubeState.FailureReason.RICH_FLOOD:
			return {
				"title": "Залив U-трубы (φ > 2.25)",
				"body": "Избыток топлива душит пламя и покрывает изгиб копотью. Уменьшите подачу до ~40–55 %.",
			}
		UTubeState.FailureReason.FLAMEOUT:
			return {
				"title": "Срыв пламени в U-трубе",
				"body": "Подача или амплитуда волны давления упали ниже порога самоподдержания полуволновой пульсации.",
			}
		UTubeState.FailureReason.OVERHEAT:
			return {
				"title": "Перегрев изгиба U-трубы (сравнение с банкой)",
				"body": "Максимум температуры возникает в изгибе камеры сгорания, пока впускная ветвь остаётся заметно холоднее. В отличие от хрупкого стекла банки (термошок), металл теряет прочность при перегреве (тонкий алюминий ~410 °C, конструкционная сталь ~590 °C, нержавейка ~920 °C).\n\nЧестное ограничение: это учебная 1D-модель с упрощённым тепловыделением, а не точный инженерный расчёт реального двигателя.",
			}
		UTubeState.FailureReason.ACOUSTIC_STALL:
			return {
				"title": "Акустический срыв стоячей волны",
				"body": "Дисбаланс сечений впуска/выхлопа или малая подача нарушили фазировку волн давления между двумя открытыми концами (узел ΔP ↔ пучность в изгибе). В отличие от банки, здесь критична полная длина и асимметрия каналов!\n\nЧестное ограничение: это качественная 1D-модель, а не точный расчёт.",
			}
		UTubeState.FailureReason.OVERPRESSURE:
			return {
				"title": "Избыточное давление в изгибе U-трубы",
				"body": "Амплитуда волны давления превысила конструктивный предел данной оболочки. ВНИМАНИЕ: крупные герметичные/нагреваемые сосуды (включая виртуальную модель 20 л) крайне опасны в реальности! Модель учебная, без чертежей и инструкций.",
			}
		_:
			return {"title": "", "body": ""}


static func get_utube_achievements_catalog() -> Array[Dictionary]:
	return [
		{"id": "ach_l2_standing_wave", "title": "Очевидец стоячей волны", "desc": "Увидеть пучность и узлы λ/2 в разрезе U-трубы."},
		{"id": "ach_l2_length_tuner", "title": "Акустический настройщик", "desc": "Получить сдвиг частоты ≥ 25 % сменой длины трубы."},
		{"id": "ach_l2_dual_thrust", "title": "Два реактивных сопла", "desc": "Удержать суммарную тягу обоих концов ≥ 35 гс в течение 3 с."},
	]


static func get_valved_preset_short_ru(v_preset: int) -> String:
	return str(ValvedParams.get_preset_entry(v_preset).get("short_ru", "—"))


static func get_valved_preset_label_ru(v_preset: int) -> String:
	return str(ValvedParams.get_preset_entry(v_preset).get("label_ru", "—"))


static func get_valved_hazard_ru(v_preset: int) -> String:
	return str(ValvedParams.get_preset_entry(v_preset).get("hazard_note_ru", ""))


static func get_valved_mixture_label_ru(mix_state: int) -> String:
	match mix_state:
		ValvedState.MixtureState.EMPTY: return "Пусто"
		ValvedState.MixtureState.TOO_LEAN: return "Слишком бедная"
		ValvedState.MixtureState.IGNITABLE: return "Воспламеняемая"
		ValvedState.MixtureState.OPTIMAL: return "Оптимальная"
		ValvedState.MixtureState.TOO_RICH: return "Слишком богатая"
		ValvedState.MixtureState.FLOODED: return "Залита"
		_: return "—"


static func get_valved_failure_text(reason: int) -> Dictionary:
	match reason:
		ValvedState.FailureReason.NOT_ASSEMBLED:
			return {
				"title": "Клапанный стенд не собран",
				"body": "Перед запуском установите все 4 элемента: силовой стенд, лепестковый клапан, камеру с соплом и топливно-искровой коллектор.",
			}
		ValvedState.FailureReason.NO_FUEL:
			return {
				"title": "Топливо закончилось",
				"body": "Резервуар пуст — выполните дозаправку в меню [%s]." % get_action_key_label(&"pause"),
			}
		ValvedState.FailureReason.LEAN_MISFIRE:
			return {
				"title": "Бедная смесь (φ < 0.60)",
				"body": "Топлива недостаточно для вспышки. Увеличьте подачу до ~48–62 %.",
			}
		ValvedState.FailureReason.RICH_FLOOD:
			return {
				"title": "Залив камеры (φ > 2.25)",
				"body": "Слишком богатая смесь душит горение и даёт копоть. Уменьшите подачу до ~48–62 %.",
			}
		ValvedState.FailureReason.FLAMEOUT:
			return {
				"title": "Срыв пламени / потеря захвата λ/4",
				"body": "Амплитуда пульсаций давления у клапана упала ниже порога самоподдержания: клапан перестал синхронно запирать вспышки.",
			}
		ValvedState.FailureReason.VALVE_FATIGUE_FRACTURE:
			return {
				"title": "Усталостное разрушение лепестка",
				"body": "Многократные удары и прогиб лепестков при высокой температуре превысили предел выносливости (кривая Басквина). Один из лепестков надломился и потерял посадку — возник сильный обратный выброс горячих газов во впуск. Осмотрите клапан [%s] и замените кассету на новую.\n\nСравнение с бесклапанными (Уровни 1 и 2): у банки и U-трубы нет движущихся деталей, поэтому они не страдают от усталости клапана, но проигрывают в запирании давления." % get_action_key_label(&"interact"),
			}
		ValvedState.FailureReason.VALVE_OVERHEAT_WARP:
			return {
				"title": "Термическая деформация лепесткового клапана",
				"body": "Обратная утечка горячих газов перегрела лепестки выше рабочей температуры материала — они покоробились и перестали герметично закрываться. В бесклапанных конструкциях (Уровни 1–2) греется только корпус/изгиб, здесь же самое уязвимое место — сам клапан!",
			}
		ValvedState.FailureReason.VALVE_STUCK_OR_BROKEN:
			return {
				"title": "Клапан повреждён или негерметичен",
				"body": "Двигатель не может создать и запереть импульс давления в камере из-за разрушенного или сильно изношенного лепестка. Выполните осмотр [%s] и замените кассету клапана." % get_action_key_label(&"interact"),
			}
		ValvedState.FailureReason.BODY_OVERHEAT:
			return {
				"title": "Перегрев камеры сгорания",
				"body": "Температура стенки камеры превысила конструктивный предел металла.",
			}
		ValvedState.FailureReason.OVERPRESSURE:
			return {
				"title": "Избыточное давление у клапана",
				"body": "Пиковый скачок давления у пучности λ/4 превысил заданный предел оболочки. Модель учебная, без чертежей и инструкций.",
			}
		_:
			return {"title": "", "body": ""}


static func get_valved_achievements_catalog() -> Array[Dictionary]:
	return [
		{"id": "ach_l3_first_valve", "title": "Механический затвор", "desc": "Удержать устойчивую работу клапанного ПуВРД > 5 с."},
		{"id": "ach_l3_swap_proof", "title": "Сравнение до и после", "desc": "Заменить изношенный клапан и подтвердить рост тяги и снижение утечки."},
		{"id": "ach_l3_slowmo_doctor", "title": "Диагност замедленного кадра", "desc": "Изучить работу и утечку клапана в разрезе при замедлении 1/10 или 1/100."},
		{"id": "ach_l3_fatigue_lesson", "title": "Урок усталости металла", "desc": "Зафиксировать отказ лепесткового клапана и изучить отличие от Уровней 1 и 2."},
	]


static func get_turbine_preset_short_ru(preset_id: int) -> String:
	return str(TurbineParams.get_preset_entry(preset_id).get("short_ru", "—"))


static func get_turbine_preset_label_ru(preset_id: int) -> String:
	return str(TurbineParams.get_preset_entry(preset_id).get("label_ru", "—"))


static func get_turbine_hazard_ru(preset_id: int) -> String:
	return str(TurbineParams.get_preset_entry(preset_id).get("hazard_note_ru", ""))


static func get_turbine_phase_label_ru(phase: int) -> String:
	match phase:
		TurbineState.Phase.OFF: return "ОСТАНОВ"
		TurbineState.Phase.CRANKING: return "ПРОКРУТКА СТАРТ."
		TurbineState.Phase.LIGHT_OFF: return "РОЗЖИГ"
		TurbineState.Phase.ACCELERATING: return "РАЗГОН"
		TurbineState.Phase.IDLE: return "МАЛЫЙ ГАЗ"
		TurbineState.Phase.RUNNING: return "РАБОТА (БРАЙТОН)"
		TurbineState.Phase.SURGING: return "ПОМПАЖ!"
		TurbineState.Phase.SHUTTING_DOWN: return "ВЫБЕГ РОТОРА"
		TurbineState.Phase.FAILED: return "АВАРИЙНЫЙ ОСТАНОВ"
		_: return "—"


static func get_turbine_missions() -> Array[Dictionary]:
	return [
		{
			"id": TurbineMissionEvaluator.M1_CLEAN_START,
			"title": "Чистый пуск (< 800 °C)",
			"desc": "Включите маслонасос, раскрутите ротор стартером, включите искру и плавно откройте топливо (~14–18 %). Доведите турбину выше 40 000 об/мин без превышения стартового предела TIT 800 °C.",
		},
		{
			"id": TurbineMissionEvaluator.M2_CRUISE_OUTPUT,
			"title": "Крейсерский режим Брайтона",
			"desc": "Плавно выйдите на ≥ 72 000 об/мин (PR ≥ 1.50) и удерживайте режим 4 с с мощностью на валу ≥ 1.5 кВт или тягой ≥ 100 гс.",
		},
		{
			"id": TurbineMissionEvaluator.M3_LOAD_STEP,
			"title": "Изменение нагрузки и инерция",
			"desc": "На рабочем режиме резко измените нагрузку на валу (≥ 22 %) и зафиксируйте инерционный отклик оборотов ΔRPM ≥ 2 500.",
		},
		{
			"id": TurbineMissionEvaluator.M4_SURGE_DIAG,
			"title": "Диагностика помпажа компрессора",
			"desc": "Вызовите неустойчивость компрессора (дросселирование впуска или стенд помпажа) и подтвердите чтение причины отказа/наблюдения помпажа.",
		},
		{
			"id": TurbineMissionEvaluator.M5_SAFETY_LESSON,
			"title": "Пределы температуры и смазки",
			"desc": "Изучите хотя бы один причинный отказ (горячий пуск, перегрев, потеря масла, износ подшипников или срыв пламени) и подтвердите разбор.",
		},
	]


static func get_turbine_failure_text(reason: int) -> Dictionary:
	match reason:
		TurbineState.FailureReason.NOT_ASSEMBLED:
			return {
				"title": "Турбинный стенд не собран",
				"body": "Перед запуском установите все 5 узлов: станину, компрессор, камеру сгорания, турбину с соплом и маслосистему (CHRA).",
			}
		TurbineState.FailureReason.NO_FUEL:
			return {
				"title": "Топливо закончилось",
				"body": "Виртуальный бак пуст. Нажмите [Сброс] для дозаправки и перезапуска цикла Брайтона.",
			}
		TurbineState.FailureReason.LEAN_FLAMEOUT:
			return {
				"title": "Бедный срыв пламени (φ < 0.045)",
				"body": "Подача топлива упала слишком низко относительно непрерывного воздушного потока от компрессора. Пламя погасло, а инерция ротора продолжает вращать вал на выбеге (в отличие от ПуВРД, который останавливает импульсы мгновенно).",
			}
		TurbineState.FailureReason.RICH_FLAMEOUT:
			return {
				"title": "Богатый срыв / залив камеры (φ > 1.50)",
				"body": "На малых оборотах компрессор ещё не даёт достаточного расхода воздуха. Резкое открытие топлива заливает камеру сгорания.",
			}
		TurbineState.FailureReason.HOT_START:
			return {
				"title": "Горячий пуск (TIT > 800 °C на малых оборотах)",
				"body": "Топливо подано слишком рано или слишком много до раскрутки ротора выше 32 000 об/мин. Малый расход воздуха не охлаждает газ — температура перед турбиной превысила стартовый предел 800 °C!\n\nКак исправить: включите масло → раскрутите стартером → искра → плавно 14–18 % топлива до ~38 000 об/мин → затем выключите стартер.",
			}
		TurbineState.FailureReason.OVERTEMP_TURBINE:
			return {
				"title": "Перегрев турбины (TIT > 950 °C / металл > 820 °C)",
				"body": "Длительное превышение температуры газа перед турбиной прогрело лопатки и корпус выше расчётного предела прочности. В отличие от банки/U-трубы, здесь ограничение диктует горячее вращающееся колесо турбины.",
			}
		TurbineState.FailureReason.COMPRESSOR_SURGE:
			return {
				"title": "Помпаж компрессора (неустойчивость карты)",
				"body": "Степень повышения давления P2/P1 превысила границу помпажа при недостаточном расходе воздуха (дросселирование впуска или высокое противодавление). Поток периодически срывается назад (~11.5 Гц) с обратными хлопками во впуск и скачками TIT.\n\nЧестное ограничение: используется редуцированная гистерезисная модель в духе Грейтцера, а не 3D CFD.",
			}
		TurbineState.FailureReason.LUBRICATION_FAILURE:
			return {
				"title": "Отказ смазки и перегрев подшипников",
				"body": "Давление масла упало ниже рабочего уровня при высоких оборотах. Без охлаждающей масляной плёнки температура подшипников CHRA превысила предел 222 °C.",
			}
		TurbineState.FailureReason.BEARING_SEIZURE:
			return {
				"title": "Заклинивание подшипников вала",
				"body": "Продолжительная работа без давления масла привела к критическому износу подшипникового узла. Маслосистема обязательна для роторных турбин (в отличие от бесклапанных ПуВРД).",
			}
		TurbineState.FailureReason.OVERSPEED:
			return {
				"title": "Разнос ротора (превышение оборотов)",
				"body": "Обороты вала превысили 110 % от максимальных 115 000 об/мин — центробежные нагрузки угрожают разрушением колёс.",
			}
		_:
			return {"title": "", "body": ""}


static func get_turbine_achievements_catalog() -> Array[Dictionary]:
	return [
		{"id": "ach_l4_clean_lightoff", "title": "Чистый розжиг турбины", "desc": "Выполнить пуск без превышения 800 °C."},
		{"id": "ach_l4_cruise_master", "title": "Поток без клапанов", "desc": "Удержать крейсерский режим Брайтона ≥ 4 с."},
		{"id": "ach_l4_surge_diag", "title": "Диагност помпажа", "desc": "Выявить и разобрать неустойчивость компрессора."},
		{"id": "ach_l4_oil_guard", "title": "Защита турбины и масла", "desc": "Разобрать отказ смазки, перегрева или горячего пуска."},
	]


static func get_turbojet_preset_short_ru(preset_id: int) -> String:
	return str(TurbojetParams.get_preset_entry(preset_id).get("short_ru", "—"))


static func get_turbojet_preset_label_ru(preset_id: int) -> String:
	return str(TurbojetParams.get_preset_entry(preset_id).get("label_ru", "—"))


static func get_turbojet_hazard_ru(preset_id: int) -> String:
	return str(TurbojetParams.get_preset_entry(preset_id).get("hazard_note_ru", ""))


static func get_turbojet_phase_label_ru(phase: int) -> String:
	match phase:
		TurbojetState.Phase.OFF: return "ОСТАНОВ"
		TurbojetState.Phase.CRANKING: return "ПРОКРУТКА СТАРТ."
		TurbojetState.Phase.LIGHT_OFF: return "РОЗЖИГ"
		TurbojetState.Phase.ACCELERATING: return "РАЗГОН"
		TurbojetState.Phase.IDLE: return "МАЛЫЙ ГАЗ"
		TurbojetState.Phase.RUNNING: return "РАБОЧИЙ РЕЖИМ"
		TurbojetState.Phase.SURGING: return "ПОМПАЖ!"
		TurbojetState.Phase.COOLDOWN_CRANK: return "ПРОДУВКА ОХЛ."
		TurbojetState.Phase.SHUTTING_DOWN: return "ВЫБЕГ РОТОРА"
		TurbojetState.Phase.FAILED: return "АВАРИЙНЫЙ ОСТАНОВ"
		_: return "—"


static func get_turbojet_missions() -> Array[Dictionary]:
	return [
		{
			"id": TurbojetMissionEvaluator.M1_CLEAN_CYCLE,
			"title": "Сборка, запуск и малый газ",
			"desc": "Соберите все 5 узлов ТРД, раскрутите стартером, снимите отсечку топлива, включите искру и выйдите на устойчивый малый газ (≥ 2.5 с, TIT < 780 °C). Открывает Песочницу ТРД.",
		},
		{
			"id": TurbojetMissionEvaluator.M2_TRANSIENT_THRUST,
			"title": "Приёмистость и измерение тяги",
			"desc": "С малого газа плавно переведите РУД на высокий режим: зафиксируйте приращение ΔRPM ≥ 40 000 и тягу ≥ 35 Н на тензодатчике тележки.",
		},
		{
			"id": TurbojetMissionEvaluator.M3_HOT_START_RECOVERY,
			"title": "Горячий пуск и восстановление",
			"desc": "Вызовите моделируемый горячий пуск (избыток топлива при малых оборотах), немедленно перекройте топливо, охладите турбину продувкой стартером ниже 250 °C и выполните чистый повторный запуск.",
		},
		{
			"id": TurbojetMissionEvaluator.M4_LIMITS_DIAG,
			"title": "Пределы ТРД: помпаж / перегрев / разнос",
			"desc": "Добейтесь срабатывания одного из реальных пределов (помпаж узкого сопла, перегрев или разнос без регулятора ECU) и подтвердите разбор.",
		},
		{
			"id": TurbojetMissionEvaluator.M5_SHUTDOWN_RESTART,
			"title": "Штатный останов и повторный пуск",
			"desc": "На рабочем режиме (> 60 000 об/мин) закройте стоп-кран топлива, дождитесь выбега ниже 18 000 об/мин и чисто перезапустите двигатель выше 55 000 об/мин.",
		},
	]


static func get_turbojet_failure_text(reason: int) -> Dictionary:
	match reason:
		TurbojetState.FailureReason.NOT_ASSEMBLED:
			return {
				"title": "Стенд ТРД не собран",
				"body": "Перед запуском установите все 5 модулей: станину с тележкой, компрессор, кольцевую камеру сгорания, турбину и сужающееся сопло.",
			}
		TurbojetState.FailureReason.NO_FUEL:
			return {
				"title": "Топливо закончилось",
				"body": "Виртуальный бак пуст. Выполните сброс [%s] для дозаправки." % get_action_key_label(&"reset_experiment"),
			}
		TurbojetState.FailureReason.HOT_START:
			return {
				"title": "Горячий пуск (TIT > 780 °C при малых оборотах)",
				"body": "Избыток топлива при низкой скорости ротора превысил стартовый предел температуры перед турбиной.\n\nВосстановление (без сброса!): удерживайте стоп-кран ЗАКРЫТЫМ, включите стартер для сухой продувки, дождитесь снижения TIT < 250 °C, нажмите «Снять блокировку после охлаждения» и выполните чистый повторный запуск.",
			}
		TurbojetState.FailureReason.LEAN_FLAMEOUT:
			return {
				"title": "Бедный срыв пламени (φ < 0.045)",
				"body": "Подача топлива упала ниже предела воспламеняемости при высоком воздушном потоке. Пламя погасло, вал свободно вращается на выбеге по инерции.",
			}
		TurbojetState.FailureReason.RICH_FLAMEOUT:
			return {
				"title": "Богатый срыв / залив камеры (φ > 1.48)",
				"body": "Чрезмерная подача топлива относительно текущего расхода воздуха залила кольцевую камеру сгорания.",
			}
		TurbojetState.FailureReason.OVERTEMP_TURBINE:
			return {
				"title": "Перегрев турбины (TIT > 960 °C / металл > 850 °C)",
				"body": "Длительное превышение температуры перед турбиной прогрело лопатки и корпус выше расчётного предела (например, при отключённом регуляторе ECU).",
			}
		TurbojetState.FailureReason.OVERSPEED:
			return {
				"title": "Разнос ротора (обороты > 110 %)",
				"body": "Частота вращения вала превысила 132 000 об/мин (110 % номинала) при выключенном регуляторе ECU — центробежные нагрузки угрожают разрушением дисков.",
			}
		TurbojetState.FailureReason.COMPRESSOR_SURGE:
			return {
				"title": "Помпаж компрессора (~12 Гц)",
				"body": "Высокое противодавление (зауженное сопло или прикрытый впуск) сместило рабочую точку за линию помпажа: наблюдаются периодические обратные хлопки во впуск и скачки TIT.\n\nМодель учебная (редуцированная гистерезисная в духе Грейтцера, без 3D CFD).",
			}
		_:
			return {"title": "", "body": ""}


static func get_turbojet_achievements_catalog() -> Array[Dictionary]:
	return [
		{"id": "ach_l5_first_idle", "title": "Чистый запуск ТРД", "desc": "Вывести малый ТРД на устойчивый малый газ."},
		{"id": "ach_l5_full_thrust", "title": "Мастер приёмистости", "desc": "Сделать переход с малого газа на тягу ≥ 35 Н."},
		{"id": "ach_l5_hot_recover", "title": "Хладнокровная продувка", "desc": "Охладить горячий пуск ниже 250 °C и успешно перезапустить ТРД."},
		{"id": "ach_l5_limit_analyst", "title": "Аналитик пределов", "desc": "Диагностировать помпаж, перегрев или разнос ротора."},
		{"id": "ach_l5_full_cycle", "title": "Полный цикл ТРД", "desc": "Выполнить штатный останов с выбегом и чистый повторный пуск."},
	]
