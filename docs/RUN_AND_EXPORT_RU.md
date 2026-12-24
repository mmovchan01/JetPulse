# Запуск, проверка и экспорт JetPulse (Windows, Godot 4.8 Standard)

> **Статус проверки в Linux-песочнице:** бинарник Godot 4.8, шаблоны экспорта и GPU Vulkan здесь отсутствуют. Выполнены статический аудит, `gdparse`, hardening сохранения/ключей/CSV и Python-зеркала; **импорт, автотесты, дымовой прогон с проверкой логов, релизный экспорт и визуальная приёмка остаются НЕПРОВЕРЕННЫМИ до запуска на целевом ПК с Windows.**

## 1. Требования
- **Godot Engine 4.8-stable Standard** (не .NET) с поддержкой **Vulkan (Forward+)**.
- **Шаблоны экспорта (Export Templates) для Godot 4.8** — нужны для сборки релизного `.exe`.
- Команды ниже используют `godot`, как в `CLAUDE.md` / `AGENTS.md` (если на вашем ПК бинарник называется `godot4`, замените имя).

## 2. Импорт и проверка без редактора
```powershell
git pull origin arena/ae342de1-jetpulse

# Сначала сохраните резервную копию реального сейва вне папки app_userdata (если файл есть):
$save = "$env:APPDATA\Godot\app_userdata\JetPulse\jetpulse_save.json"
if (Test-Path $save) { Copy-Item $save "$env:USERPROFILE\Desktop\jetpulse_save_backup_$(Get-Date -Format 'yyyyMMdd_HHmmss').json" }

# 1. Свежий импорт ресурсов (headless)
godot --headless --path . --import

# 2. Дымовой запуск (проверьте вывод и логи на отсутствие SCRIPT ERROR / ERROR)
godot --headless --path . --quit-after 120

# 3. Все модульные и регрессионные тесты (Stage 0 + L1 + L2 + Stage 3.5 + L3 + L4 + L5)
# Все тесты используют SaveManager.create_for_test(...) с защитой от записи в jetpulse_save.json.
# Ожидается exit code 0 и 0 строк SCRIPT ERROR / ERROR в логах.
godot --headless --path . --script res://tests/test_runner.gd

# 4. Контроль, что провал теста даёт ненулевой exit code (ожидается exit code 1)
godot --headless --path . --script res://tests/test_intentional_fail.gd
```

## 3. Захват скриншотов на реальном GPU (Forward+)
Скрипты намеренно отказываются запускаться с `--headless` и используют `switch_to_level(n, true)` для обхода блокировки карьеры:
```powershell
godot --path . --script res://scripts/tools/stage1_capture.gd
godot --path . --script res://scripts/tools/stage3_capture.gd
godot --path . --script res://scripts/tools/stage35_capture.gd
godot --path . --script res://scripts/tools/stage4_capture.gd
godot --path . --script res://scripts/tools/stage5_capture.gd
godot --path . --script res://scripts/tools/stage6_capture.gd
```
*(Куда пишутся кадры: `stage1` и `stage3` → `artifacts/screenshots/`; `stage35`, `stage4`, `stage5`, `stage6` → `user://screenshots/`.)*

## 4. Релизный экспорт и автономный запуск под Windows
В репозитории подготовлен `export_presets.cfg` (**Windows Desktop**, `x86_64`, `embed_pck=false`, `include_filter="data/*.json,*.gdshader"`, исключены `tests/`, `scripts/tools/`, `captures/`, `artifacts/`, `docs/`, `build/`).

```powershell
mkdir -Force build\windows
godot --headless --path . --export-release "Windows Desktop" build/windows/JetPulse.exe

# Копируем в отдельную чистую папку без исходников/редактора и запускаем:
mkdir -Force "$env:TEMP\JetPulseReleaseCheck"
Copy-Item build\windows\* "$env:TEMP\JetPulseReleaseCheck\" -Force
cd "$env:TEMP\JetPulseReleaseCheck"
.\JetPulse.exe
```

## 5. Чек-лист приёмки экспорта и ограничения буферов
- **Логи:** `%APPDATA%\Godot\app_userdata\JetPulse\logs\godot.log` — без `SCRIPT ERROR`, `ERROR`, отсутствующих `.json` / `.gdshader` и розовых материалов.
- **Каталоги JSON:** списки сосудов и конфигураций заполнены на всех 5 уровнях (подтверждает упаковку 5 файлов `data/*.json`).
- **Карьера (без обхода):** на чистом сохранении открыт только Уровень 1; уровни 2–5 заблокированы, `[DEV]`-переключатель в релизном `.exe` скрыт; песочница L5 открывается только после `l5_clean_cycle`.
- **Клавиши:** все подсказки в интерфейсе и на объектах читаются динамически из Input Map (`[F]`, `[G]`, `[X]`, `[T]`, `[B]`, `[L]`, `[C]`, `[Tab]`, `[Esc]`, `[F5]`).
- **Сохранение и CSV:** прогресс пишется в `%APPDATA%\Godot\app_userdata\JetPulse\jetpulse_save.json` (JSON v5; повреждённые/неполные файлы не роняют игру). Экспорт CSV (`user://exports/`) на L4/L5 содержит **заголовок + до 1 199 строк данных** с шагом `0.10 с` (**первые ~120 с после последнего `reset()`, после чего запись останавливается** — не бесконечная история и не кольцевой буфер; `reset()`/`[F5]` очищает буфер).
- **Модели:** учебные редуцированные 0D/1D, **не инженерного уровня**. Реальные FPS/frame time нужно замерить вручную на целевом GPU (с указанием модели GPU/CPU и пресета качества `Низкое / Среднее / Высокое`).
