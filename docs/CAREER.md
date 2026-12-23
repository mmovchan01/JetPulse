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
