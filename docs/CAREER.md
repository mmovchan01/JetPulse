# JetPulse — Career, Missions & Progression (Stage 1)

All player-facing titles, descriptions, unlock requirements, and debriefs are in **Russian**. Competence (measured simulation outcomes), not button clicks or NPC story, drives progression.

## Five Career Nodes

| # | Узел карьеры | Статус на Этапе 1 | Условие разблокировки |
| --- | --- | --- | --- |
| 1 | **Бесклапанный ПуВРД (банка)** | **Доступно** | Всегда открыт |
| 2 | **Бесклапанный U-образный ПуВРД (тип Локвуда–Хиллера)** | **Заблокировано** | Завершить все 3 миссии Уровня 1 *(модуль Уровня 2 относится к следующему этапу)* |
| 3 | **Клапанный ПуВРД с лепестковым клапаном** | **Заблокировано** | Завершить Уровень 2 *(в разработке)* |
| 4 | **Газовая турбина на базе турбокомпрессора** | **Заблокировано** | Завершить Уровень 3 *(в разработке)* |
| 5 | **Малый турбореактивный двигатель (ТРД)** | **Заблокировано** | Завершить Уровень 4 *(в разработке)* |

## Stage 1 — Exact 3 Level 1 Missions (Simulation-State Tied)

1. **`M1_FIRST_RUN` — «Первый запуск»** *(открывает Песочницу Уровня 1)*
   - Собрать двигатель: крепление стенда + **алюминиевая банка (`0.5 л`)** + любая крышка/горловина.
   - Удержать устойчивую пульсирующую работу более **`5.0 с`** (`aluminum_stable_run_s > 5.0` при `pulse_freq_hz > 30 Гц`).
   - **Награда:** открывает **Песочницу Уровня 1** (свободные ползунки условного объёма камеры `0.4–2.4 л`, диаметра горловины `12–30 мм` и длины горловины `20–70 мм`).

2. **`M2_GLASS_LESSON` — «Стеклянный урок»**
   - Установить **стеклянную банку (`1.2 л`)**, запустить её до появления **трещин или разрушения** от термошока (`saw_glass_crack == true`).
   - Нажать кнопку **«Понятно (прочитано)»** на карточке объяснения (`glass_explanation_read == true`).
   - **Чему учит:** стекло позволяет увидеть пульсации изнутри, но разрушается от градиента температур.

3. **`M3_THRUST` — «Тяга»**
   - Получить сглаженную (среднюю) тягу **`avg_thrust_gf >= 5.0 гс`** и удерживать её непрерывно **`3.0 с`** (`max_thrust_hold_5gf_s >= 3.0`).
   - **Чему учит:** тяга компактной модели измеряется в **грамм-силах (`гс`)**, а не в килограммах.

## Unlock Rules & Summary Screen
- Выполнение `M1_FIRST_RUN` сразу открывает **Песочницу Уровня 1**.
- После выполнения всех 3 миссий открывается русский экран **«Уровень 1 завершён — Итоги»** с измеренными рекордами (`гс`, `Гц`, `°C`).
- **Уровень 2** остаётся строго **заблокированным** с русским пояснением.

## Journal, Records & Achievements
- Автоматический журнал событий (замеры частоты по парам «сосуд/крышка», бедный/богатый отказы, срыв пламени, трещины/термошок стекла, перегрев металла, выполнение миссий).
- Компактная лента последних 3 событий на HUD + полная история в меню паузы.
- 8 достижений на русском: «Первый импульс», «Грамм-сила — тоже тяга», «Тонкая смесь», «Чёрный дым», «Предел металла», «Слышу резонанс», «Урок термошока», «Инженер разреза».

## Stage 3.5 — Data-Driven Vessel Variants & Hazard Boundary
- **5 Level 1 vessels** (`data/vessels.json`) & **5 Level 2 variants** (`data/utube_vessels.json`) populate `[Esc] → Стенд` dropdowns dynamically.
- **`SMALL_TIN_CAN`** (`0.25 L` L1 / `0.78 m` L2) is selectable directly in normal play to observe higher resonance frequency and faster thin-wall heating.
- **`VIRTUAL_20L`** (`20.0 L` L1 / `1.65 m` `0.020 m³` L2) is locked with **`[ПЕСОЧНИЦА]`** until Sandbox is unlocked, and displays a plain Russian hazard warning in both the stand drawer and `OVERPRESSURE` failure debrief (real large heated/pressurized vessels are hazardous; no DIY dimensions or instructions; virtual model only).
- **Stage 3.5 controls**: `toggle_lights` (`L` in `project.godot` Input Map) toggles workshop lights for observing emission-driven flame; `particle_density` (`Низкая 180` / `Средняя 360` / `Высокая 640`) adjusts cutaway tracer budget under Settings.

---

## Stage 4 — Level 3 Missions (Valved Reed Pulsejet, unlocks Level 4)
Node 3 is now **implemented** (gated behind mastering Level 2; `[DEV] Выбор уровня` permits direct testing). Completing all 4 Russian missions unlocks **Node 4 (газовая турбина, next stage)** and persists in `SaveManager` JSON v3 (`valved_career`).
1. **`L3_M1_VALVED_RUN` — «Устойчивый пуск»**: собрать стенд из 4 деталей (силовой стенд + лепестковый клапан + труба + коллектор) и удержать устойчивую работу `> 5.0 с`. Открывает **Песочницу L3** (длина `0.68–1.25 м`, жёсткость лепестков `0.65–1.55×`, окно клапана `0.70–1.40×`).
2. **`L3_M2_COMPARE_VALVE` — «До и после замены»**: поработать на изношенном клапане `≥ 1.5 с` (зафиксировать базу тяги и утечки), заменить кассету на новую и снова поработать `≥ 1.5 с` с улучшением **`after_thrust > before_thrust * 1.18`** и **`after_leak < before_leak * 0.72`**.
3. **`L3_M3_SLOWMO_INSPECT` — «Разрез и осмотр»**: включить разрез `[X]`, замедление `1/10×` или `1/100×` `[T]` и осмотреть лепестковый клапан `[F]` вблизи.
4. **`L3_M4_FAILURE_THEORY` — «Отказ и отличие от L1/L2»**: довести клапан до реального отказа (`VALVE_FATIGUE_FRACTURE`, `VALVE_OVERHEAT_WARP` или `VALVE_STUCK_OR_BROKEN`) и нажать **«Понятно»** на карточке сравнения банки (Гельмгольц), U-трубы (λ/2) и клапанного ПуВРД (λ/4).
- **4 Level 3 achievements**: «Механический затвор», «Сравнение до и после», «Диагност замедленного кадра», «Урок усталости металла».

---

## Stage 5 — Level 4 Missions (Turbocharger-Based Gas Turbine, unlocks Node 5)
Node 4 is now **implemented** (`implemented=true`, gated behind mastering Level 3; `[DEV] Выбор уровня` permits direct testing). Persisted in `SaveManager` JSON v4 (`turbine_career`).
1. **`l4_clean_start` — «Чистый пуск (< 800 °C)»**: собрать все 5 узлов, включить маслонасос, раскрутить ротор стартером, дать искру и плавно открыть топливо (`~14–18 %`). Довести обороты `> 40 000 об/мин` без превышения стартового предела `TIT = 800 °C`.
2. **`l4_cruise_output` — «Крейсерский режим Брайтона»**: удерживать `≥ 72 000 об/мин` (`PR ≥ 1.50`, без помпажа) `≥ 4 с` с мощностью на валу `≥ 1.5 кВт` или тягой `≥ 100 гс`.
3. **`l4_load_step` — «Изменение нагрузки и инерция»**: на рабочем режиме резко изменить нагрузку на валу (`≥ 22 %`) и зафиксировать инерционный отклик `ΔRPM ≥ 2 500`.
4. **`l4_surge_diag` — «Диагностика помпажа компрессора»**: вызвать неустойчивость компрессора (`RESTRICTED_SURGE_RIG` или дросселирование впуска) и подтвердить разбор/наблюдение.
5. **`l4_safety_lesson` — «Пределы температуры и смазки»**: зафиксировать и разобрать хотя бы один причинный отказ (`HOT_START`, `OVERTEMP_TURBINE`, `LUBRICATION_FAILURE`, `BEARING_SEIZURE`, `LEAN_FLAMEOUT` или `RICH_FLAMEOUT`).
- **4 Level 4 achievements**: «Чистый розжиг турбины», «Поток без клапанов», «Диагност помпажа», «Защита турбины и масла».

---

## Stage 6 — Level 5 Missions (Small Turbojet, Career Finale)
Node 5 is now **implemented** (`implemented=true`, unlocked by mastering Level 4; `[DEV] Выбор уровня` permits direct testing). Persisted in `SaveManager` JSON **v5** (`turbojet_career`). Completing all 5 missions triggers the **Career Finale Summary Screen** (`show_career_finale_screen`) displaying real accumulated statistics across all 5 engines (21 total career missions, `SaveManager.total_runs`).
1. **`l5_clean_cycle` — «Сборка, запуск и малый газ»**: собрать 5 узлов ТРД, раскрутить стартером, снять стоп-кран, дать искру и удержать устойчивый малый газ (`≥ 2.5 с`, `TIT < 780 °C`). Открывает **Песочницу ТРД** (площадь сопла, напор компрессора, инерция ротора).
2. **`l5_transient_thrust` — «Приёмистость и измерение тяги»**: плавно перевести РУД с малого газа на высокий режим (`ΔRPM ≥ 40,000` и тяга `≥ 35 Н` на тензодатчике).
3. **`l5_hot_start_recovery` — «Горячий пуск и восстановление»**: довести двигатель до моделируемого `HOT_START`, перекрыть топливо, охладить турбину продувкой стартером ниже `250 °C`, снять блокировку и чисто перезапустить ТРД.
4. **`l5_limits_diag` — «Пределы ТРД: помпаж / перегрев / разнос»**: добиться реального срабатывания предела и подтвердить разбор.
5. **`l5_shutdown_restart` — «Штатный останов и повторный пуск»**: на рабочем режиме (`> 60,000 RPM`) закрыть стоп-кран, дождаться выбега ниже `18,000 RPM` и чисто перезапустить двигатель выше `55,000 RPM`.
- **5 Level 5 achievements**: «Чистый запуск ТРД», «Мастер приёмистости», «Хладнокровная продувка», «Аналитик пределов», «Полный цикл ТРД».
