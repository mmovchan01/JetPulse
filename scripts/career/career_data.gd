class_name CareerData
extends RefCounted

## Static Russian educational content: 5 career nodes, 3 Level 1 missions, vessels/lids labels,
## failure explanations, achievements, and engineering glossary (no DIY fabrication instructions).


static func get_career_nodes(level1_mastered: bool) -> Array[Dictionary]:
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
			"subtitle": "1D-акустические моды труб, фазировка волн давления и асимметрия каналов",
			"unlocked": false,
			"implemented": false,
			"status_ru": "ЗАБЛОКИРОВАНО",
			"requirement_ru": (
				"Требуется завершить все 3 миссии Уровня 1 (Уровень 2 ещё не реализован на этом этапе)."
				if not level1_mastered
				else "Уровень 1 завершён, но модуль Уровня 2 пока заблокирован — он относится к следующему этапу разработки."
			),
		},
		{
			"id": 3,
			"title": "3. Клапанный ПуВРД с лепестковым клапаном",
			"subtitle": "Механический обратный клапан, FSI-колебания и усталость лепестков",
			"unlocked": false,
			"implemented": false,
			"status_ru": "ЗАБЛОКИРОВАНО",
			"requirement_ru": "Требуется завершить Уровень 2 (следующие этапы разработки).",
		},
		{
			"id": 4,
			"title": "4. Газовая турбина на базе турбокомпрессора",
			"subtitle": "Редуцированный цикл Брайтона, карты компрессора/турбины, инерция ротора",
			"unlocked": false,
			"implemented": false,
			"status_ru": "ЗАБЛОКИРОВАНО",
			"requirement_ru": "Требуется завершить Уровень 3 (следующие этапы разработки).",
		},
		{
			"id": 5,
			"title": "5. Малый турбореактивный двигатель (ТРД)",
			"subtitle": "Сужающееся сопло, помпаж, горячий пуск, перегрев и разнос ротора",
			"unlocked": false,
			"implemented": false,
			"status_ru": "ЗАБЛОКИРОВАНО",
			"requirement_ru": "Требуется завершить Уровень 4 (следующие этапы разработки).",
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
	match v_type:
		JamJarParams.VesselType.ALUMINUM_CAN:
			return "Алюминиевая банка (0.5 л, предел ~410 °C)"
		JamJarParams.VesselType.GLASS_JAR:
			return "Стеклянная банка (1.2 л, термошок)"
		JamJarParams.VesselType.STEEL_CAN:
			return "Стальная банка (1.8 л, предел ~900 °C)"
		_:
			return "Неизвестный сосуд"


static func get_vessel_short_ru(v_type: int) -> String:
	match v_type:
		JamJarParams.VesselType.ALUMINUM_CAN:
			return "Алюминий 0.5 л"
		JamJarParams.VesselType.GLASS_JAR:
			return "Стекло 1.2 л"
		JamJarParams.VesselType.STEEL_CAN:
			return "Сталь 1.8 л"
		_:
			return "—"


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
	]
