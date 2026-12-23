# Запуск, проверка и экспорт JetPulse (Windows, Godot 4.8 Standard)

> **Статус проверки в Linux-песочнице:** бинарник Godot 4.8 и GPU Vulkan здесь отсутствуют. Статический аудит и Python-зеркала пройдены; импорт, автотесты, релизный экспорт и визуальная приёмка должны быть выполнены на целевом ПК с Windows.

## 1. Требования
- **Godot Engine 4.8-stable Standard** (не .NET) с поддержкой **Vulkan (Forward+)**.
- **Шаблоны экспорта (Export Templates) для Godot 4.8** — нужны только для сборки `.exe`.

## 2. Импорт и проверка без редактора
```powershell
git pull origin arena/ae342de1-jetpulse

# Свежий импорт ресурсов (headless)
godot4 --headless --import --path .

# Проверка, что игра запускается и завершается без SCRIPT ERROR / ERROR
godot4 --headless --path . --quit-after 120

# Все модульные и регрессионные тесты (Stage 0 + L1 + L2 + Stage 3.5 + L3 + L4 + L5)
# Ожидается exit code 0 (test_turbojet_sim использует временный файл, реальный сейв не затирает)
godot4 --headless --script res://tests/test_runner.gd --path .

# Контроль, что провал теста даёт ненулевой exit code (ожидается exit code 1)
godot4 --headless --script res://tests/test_intentional_fail.gd --path .
```

## 3. Захват скриншотов на реальном GPU (Forward+)
Скрипты намеренно отказываются запускаться с `--headless`:
```powershell
godot4 --path . --script res://scripts/tools/stage35_capture.gd
godot4 --path . --script res://scripts/tools/stage4_capture.gd
godot4 --path . --script res://scripts/tools/stage5_capture.gd
godot4 --path . --script res://scripts/tools/stage6_capture.gd
```

## 4. Экспорт и запуск под Windows (без редактора Godot)
В репозитории подготовлен `export_presets.cfg` (**Windows Desktop**, `x86_64`, включены `data/*.json` и `*.gdshader`, исключены `tests/`, `scripts/tools/`, `captures/`, `artifacts/`, `docs/`).

1. Установите шаблоны экспорта в Godot (`Редактор → Управление шаблонами экспорта`).
2. Выполните сборку (из редактора `Проект → Экспорт → Windows Desktop` или из консоли):
```powershell
mkdir -Force build\windows
godot4 --headless --path . --export-release "Windows Desktop" build/windows/JetPulse.exe
```
3. Проверьте автономный запуск **вне редактора Godot** (из папки `build\windows\`, где рядом лежат `JetPulse.exe` и `JetPulse.pck`):
```powershell
cd build\windows
.\JetPulse.exe
```
4. Минимальный чек-лист приёмки экспорта:
   - Окно `1280×720` открывается без консольных `SCRIPT ERROR` / `ERROR` (проверьте `%APPDATA%\Godot\app_userdata\JetPulse\logs\godot.log`).
   - Выпадающие списки сосудов и конфигураций заполнены (подтверждает, что `data/*.json` попали в `.pck`).
   - Заблокированные уровни 2–5 **недоступны** до выполнения миссий предыдущих уровней (в релизной сборке обход `[DEV]` отключён).
   - Сохранение пишется в `%APPDATA%\Godot\app_userdata\JetPulse\jetpulse_save.json` (v5), экспорт CSV — в `user://exports/`.
   - Звук, `[X]` Разрез, `[L]` Свет, `[T]` Замедление, `[B]` Строб, `[F]` Взаимодействие, `[F5]` Сброс и горячий пуск/охлаждение L5 работают без фризов.

> **Важно:** модели — учебные редуцированные 0D/1D, **не инженерного уровня**. Настоящая тяга, помпаж и температуры реальных двигателей зависят от 3D аэродинамики, допусков и материалов, которые здесь упрощены.
