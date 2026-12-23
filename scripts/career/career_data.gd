class_name CareerData
extends RefCounted

## Static Russian educational content: 5 career nodes, 3 Level 1 missions, vessels/lids labels,
## failure explanations, achievements, and engineering glossary (no DIY fabrication instructions).


static func get_career_nodes(level1_mastered: bool, level2_mastered: bool = false) -> Array[Dictionary]:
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
			"subtitle": "Механический обратный клапан, FSI-колебания и усталость лепестков",
			"unlocked": level2_mastered,
			"implemented": false,
			"status_ru": "ОТКРЫТО (СКОРО)" if level2_mastered else "ЗАБЛОКИРОВАНО",
			"requirement_ru": (
				"Разблокировано завершением Уровня 2! Модуль Уровня 3 относится к следующему этапу разработки."
				if level2_mastered
				else "Требуется завершить все 4 миссии Уровня 2."
			),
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
				"body": "Резервуар пуст — выполните дозаправку в меню [Esc].",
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
