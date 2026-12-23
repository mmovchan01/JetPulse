# JetPulse — State Report (Stage 1)

**Active stage:** **Stage 1 — Playable Jam-Jar Slice (Level 1)** (`scenes/main.tscn` → `res://scripts/app/main.gd`).
*(Stage 0 modules `sim_shell.gd`, `stage0_*.gd`, `generic_part.gd`, `capture_screenshots.gd`, and `test_stage0.gd` remain preserved on disk; `test_runner.gd` runs both Stage 0 and Stage 1 suites.)*

## Implemented Work (Stage 1)
- **3-Part Assembly on Workbench (`MainApp`, `JamJarVisual`, `LoosePart`)**:
  - Starts ready to assemble (`stand_installed=false`, `vessel_installed=false`, `lid_installed=false`).
  - Pick up & install physical parts (`F`/`G`) OR assemble step-by-step in `Esc` → **Стенд** (`1. Крепление стенда`, `2. Сосуд`, `3. Крышка / горловина`).
- **3 Distinct Vessels (`JamJarParams.VesselType`)**:
  - **Алюминиевая банка (`0.5 л`)** — opaque metal (`u_cutaway=0`), higher Hz, `OVERHEAT` softening limit `~410 °C`.
  - **Стеклянная банка (`1.2 л`)** — translucent glass showing strong rhythmic combustion pulses (`pulse_flame.gdshader` `0.12..1.37` modulation), heating, stress, Voronoi cracks, shatter shards.
  - **Стальная банка (`1.8 л`)** — opaque metal showing temper oxidation colors & heat glow, lower Hz, `OVERHEAT` limit `~900 °C`.
- **3 Lids / Necks (`JamJarParams.LidPreset`) + Sandbox Geometry Sliders**:
  - `STANDARD` (`18/36 mm`), `WIDE_THROAT` (`25/30 mm`), `LONG_NECK` (`14/56 mm`).
  - Unlocked Level 1 Sandbox exposes continuous sliders (`0.4–2.4 л`, `12–30 мм`, `20–70 мм`).
- **Fuel Charge & Mixture Preparation**:
  - Initial fuel charge (`0–25 г`), live liquid bottle indicator, throttle/mixture preparation (`0–100%`), ignition switch box + electrodes + spark tick.
- **Coupled Helmholtz Simulation (`JamJarSim`)**:
  - No-start (unassembled / no fuel / lean / rich), sustained run, flameout (fuel cut), metal `OVERHEAT`, glass `THERMAL_SHOCK_SHATTER`, clean reset.
  - Realistic gram-force thrust (`~7–24 gf` avg across vessels/lids), NO Mach diamonds.
  - 4-channel history buffers (`ΔP`, `v`, `avg_thrust_gf`, `wall_inner_c`).
- **Graphs, Event History & Procedural Audio**:
  - `OscilloscopeWidget` upgraded to dual-strip graph (top: `ΔP` & `v`; bottom: 12 s trend of thrust `гс` with `5 гс` target line & wall temp `°C`).
  - Compact recent event history (3 entries) on HUD + full journal & 8 achievements in pause menu.
  - `EngineAudioSynth` synthesizes live pulse tone/noise, spark ticks, lean/rich misfires, glass crack ping, shatter burst, and metal overheat sizzle.
- **Cutaway, Slow Motion & Strobe**:
  - Metal vessels remain strictly opaque unless cutaway (`X`) is active; internal flame mesh is hidden behind opaque metal walls when cutaway is off (only small aperture glow shows inside the open mouth).
  - Slow motion `1×`, `1/10`, `1/100` (`T`); phase-locked strobe (`B`).
- **FP Controller (Preserved Stage 0 Features)**:
  - `PlayerController` includes pointer capture, smooth crouch (`1.66 → 0.83 m`), lean with `SphereShape3D` head collision check, subtle head-bob, `LoosePart` hover highlight, raycast-safe drop, and orbit inspection (`V`).
- **Exact 3 Stage 1 Career Missions (`MissionEvaluator`, `CareerData`)**:
  1. **«Первый запуск»** — Aluminum can assembled & sustained `> 5.0 s` → unlocks **Песочницу Уровня 1**.
  2. **«Стеклянный урок»** — Glass jar cracked/shattered AND player clicked **«Понятно (прочитано)»** on explanation card.
  3. **«Тяга»** — `avg_thrust_gf >= 5.0 gf` held continuously for `3.0 s`.
  - Level 1 mission-complete summary screen (**«Уровень 1 завершён — Итоги»**); **Level 2 remains locked** with Russian explanation.
- **Verification & Automated Capture**:
  - `tests/test_runner.gd` runs `TestStage0` + upgraded `TestJamJarSim` (exits `1` on failure).
  - `tests/test_intentional_fail.gd` proves nonzero exit (`1`).
  - `scripts/tools/stage1_capture.gd` runs an automated representative scenario saving 5 Forward+ PNGs (`ignition`, `stable_glass_pulses`, `metal_cutaway`, `glass_failure`, `mission_complete`).

## Exact Commands and Results

### Executed in this sandbox
1. **`gdparse` (`gdtoolkit 4.8.0`) on all 29 `.gd` files**: exit `0`.
2. **Hardcoded `KEY_*` grep in `scripts/`**: zero matches (17 Input Map actions in `project.godot`).
3. **Exact Python mirror of `JamJarSim` + `MissionEvaluator` + `stage1_capture.gd` sequence**: **`PASSED=16 FAILED=0`** (determinism, unassembled stand/lid, lean misfire, rich flood/soot, Aluminum > 5 s + overheat at `13.34 s`, Steel wide-throat ≥ 5 gf × 3 s, flameout on fuel cut, all 3 lids & all 3 vessel volumes causal Hz shift, glass crack `4.79 s` / shatter `8.76 s`, zero fuel `NO_FUEL`, no NaN/negative/runaway, `dt` sensitivity `< 6%`, capture sequence completes all 3 missions).
4. **`CLAUDE.md` vs `AGENTS.md`**: verified identical (`81` lines each, `< 200`).
5. **Cross-file contract checks**: all shader uniforms in `jam_jar_visual.gd` match `shaders/*.gdshader`; all `HudController` signals connected in `main.gd` exist; zero stale `GeometryPreset`/`M1_FIRST_IGNITION` references; all `set_assembly` calls pass 3 arguments; `update_waveforms` signature matches.

### Executed on user's Windows PC (Godot v4.8.stable.official.6b1d9928d, Vulkan 1.4.341 Forward+, NVIDIA GeForce RTX 3060 Laptop GPU)
- Before fix (`2946128`):
  - `--headless --path . --import`: exit `0`, zero errors/warnings.
  - `--headless --path . --script res://tests/test_runner.gd`: exit `1` (`Stage 0 -> Passed: 23 | Failed: 0`, `Stage 1 -> Passed: 32 | Failed: 19`). Root cause: `JamJarSim._init()` called `reset(true)`, preserving `JamJarState` defaults (`stand/vessel/lid = false`).
  - `--headless --path . --script res://tests/test_intentional_fail.gd`: exit `1` (`Passed: 0 | Failed: 1`).
  - `--headless --path . --quit-after 120`: exit `0`, zero `SCRIPT ERROR`/`ERROR`.
  - `--path . --script res://scripts/tools/stage1_capture.gd`: exit `0`, all 5 Forward+ PNGs saved to `artifacts/screenshots/`; `WARNING: 2 ObjectDB instances were leaked at exit`.
- Fix applied after Windows log:
  - `scripts/sim/jam_jar_sim.gd`: `JamJarSim._init()` changed `reset(true)` → `reset(false)` (`MainApp._ready()` still calls `sim.set_assembly(false, false, false)` so workshop opens unassembled).
  - `scripts/audio/engine_audio_synth.gd`: added `_exit_tree()` to stop `_player` and release `_playback`.
  - `scripts/tools/stage1_capture.gd`: calls `app.queue_free()` + 2 frames before `quit(0)`.
  - Re-checked in sandbox: `gdparse` OK on all 3 edited files; Python mirror re-checked all 19 previously failing assertions with exact `sim_constants.gd` ethanol values (**19/19 PASS**).
- **Pending re-run on user's Windows PC:** `test_runner.gd` (expected `Failed: 0`, exit `0`) and `stage1_capture.gd` (re-check ObjectDB leak warning + inspect updated visuals).

### Post-playtest overhaul (mouse fix + PBR workshop visual upgrade)
- **Mouse fix** (user reported «Мышка не работает»):
  - `scripts/ui/hud_controller.gd` & `scripts/ui/oscilloscope_widget.gd`: set `MOUSE_FILTER_IGNORE` on crosshair dot + all passive HUD panels/labels/graph (17 controls) so they stop swallowing mouse events.
  - `scripts/workshop/player_controller.gd`: moved mouse look/zoom/click to `_input()` (respects `input_locked` and skips hovered `BaseButton`/`HSlider`/`OptionButton`), added instant `camera_pivot.rotation.x` update, click-to-recapture + LMB interact, and RMB-drag fallback.
  - `scripts/app/main.gd`: deferred `request_mouse_capture()` after `_ready()`.
  - `scripts/ui/hud_controller.gd`: shows `"ЛКМ — захват мыши | "` whenever cursor is uncaptured during play.
- **Visual overhaul** (user reported «графика говно»):
  - `scripts/visuals/procedural_textures.gd`: fast `PackedByteArray` PBR sets (albedo + height-derived normal + roughness) for butcher-block oak bench, concrete floor, block walls w/ dado stripe, galvanized pegboard, alignment test mat, brushed metal normal, procedural equirectangular HDR workshop reflection sky, Helmholtz blueprint board, CRT oscilloscope screen, and printed can bands. Preserved legacy Stage 0 wrapper functions.
  - `scripts/workshop/workshop_builder.gd`: `PanoramaSkyMaterial` IBL + `ReflectionProbe` (`BOX_PROJECTION`), warm pendant key + cool ceiling fluorescent + grazing rim light + frosted night-blue window moonlight, steel pilasters, rafters, conduit pipes, baseboards, open steel shelving rack stocked with props, 3D pegboard wrenches/screwdrivers, framed blueprint board, benchtop CRT oscilloscope, under-bench jerrycan/crate, SSAO/SSIL/volumetric dust/4× MSAA on preset `2` (now default in `SaveManager`).
  - `scripts/visuals/jam_jar_visual.gd` & `scripts/app/main.gd`: 40-segment hero lathe silhouettes (double-walled threaded glass jar, necked rolled-chime aluminum can, corrugated ribbed steel can, stepped hollow flange lids, flared throat), beveled stand w/ feet/bolts/thumbscrew/rubber ring, porcelain spark insulators + HV cable, reagent fuel bottle w/ blue cap, machined needle-valve block w/ spoked wheel; workbench `LoosePart`s reuse the real hero meshes!
  - `shaders/{glass_vessel,metal_heat,pulse_flame,cutaway_field}.gdshader`: clearcoat Fresnel glass reflections, anisotropic brushed metal w/ temper oxidation + holographic cutaway rim, multi-core dynamic pulse flame, gridded engineering cutaway plane.
  - `scripts/ui/{hud_controller,oscilloscope_widget}.gd`: rounded obsidian/slate aerospace panels, CRT graticule with glowing trace halo, labeled axes, dashed `5 гс` target line.
  - Verified in sandbox: `gdparse` OK (29/29 files), zero hardcoded `KEY_*`, shader uniforms/ProceduralTextures/JamJarVisual contracts OK, and Godot `4.8-stable` XML API check passed for all newly used Environment/Sky/ReflectionProbe/Light3D/Material/Image/Viewport properties.

## Inspected Screenshots
**5 pre-`b010c49` Windows PNGs inspected directly by agent (`stage1_01..05.png`)** — confirmed real Godot 4.8 Forward+ execution and surfaced 10 concrete visual/sim bugs, all fixed in the follow-up commit below:
- **Sim bugs fixed (`scripts/sim/jam_jar_sim.gd`)**:
  - Stale `2.6 Гц` & `peak_thrust_gf` carry-over across vessel swap → `set_vessel_type()` now resets frequency, thrust, peak pressure, and cycle count.
  - Impossible `ΔP: +55.45 кПа` after glass shatter → `broken == true` equalizes pressure cleanly to ambient (`dp_new = 0.0`) and cools gas toward `t_amb`.
  - Spurious `400.0 Гц` startup spike (`period > 0.002`) → `60 Pa` hysteresis + `period > 0.0033 s` debounce (`max_f` now `153.8` Glass / `184.7` Steel-Wide / `235.3` Al).
- **Visual/rig/UI bugs fixed**:
  - Floating lid/throat after glass shatter (`jam_jar_visual.gd`) → dropped cleanly onto stand base when `s.shattered`.
  - Skewed copper tube & HV wire clipping wheel (`jam_jar_visual.gd`) → exact `_add_pipe_between()` routing (bottle → valve block → chamber collar; ignition box → ceramic insulator).
  - Inverted milky cone exhaust plume (`jam_jar_visual.gd`) → tapered jet cone (`top=0.005, bottom=0.015`).
  - Blown-out white glass jar & cutaway (`jam_jar_visual.gd`, `pulse_flame.gdshader`, `cutaway_field.gdshader`, `workshop_builder.gd`) → reduced flame HDR energy (`1.32`/`1.45`), `flame_light` (`0.18..1.03`), bloom threshold `1.45`, rich non-whiteout CFD colors.
  - Stretched diamond pegboard holes (`workshop_builder.gd`) → proportional `uv1_scale = Vector3(11.75, 5.4, 1.0)` for round `1:1` holes.
  - Clipped right-edge legend, unreadable `[X] Разрез` prompt, toast overlapping wall sign & lingering after assembly, translucent summary modal (`hud_controller.gd`, `stage1_capture.gd`) → wrapped 2-line legend, dark translucent pill backgrounds (`MOUSE_FILTER_IGNORE`), auto-clear `"Соберите стенд"` toast when assembled, `0.94` summary backdrop alpha, updated capture camera angles.
- **Pending re-run on Windows PC:** pull latest commit, run `test_runner.gd` + `stage1_capture.gd`, send updated 5 PNGs.

## Unverified Runtime / Player-Feel Claims
- Shader compilation under Godot 4.8 Forward+ (`glass_vessel`, `metal_heat`, `pulse_flame`, `cutaway_field`).
- Visual legibility of pulses through glass when crouched close, opaque metal cutaway transition, glass shards physics, dual-strip graph spacing, and Cyrillic text rendering at `1280×720`.
- Live `AudioStreamGenerator` quality & crackling/underrun behavior at `1×`, `1/10`, `1/100`.
- Mouse look, crouch comfort, lean head-collision clamping, head-bob subtlety, physical vessel/lid pickup & stand installation feel.
- Actual FPS numbers on target hardware.

## Known Simplifications & Bugs
- Simplifications recorded exhaustively in `docs/PHYSICS.md` (0D Helmholtz cavity, constant `γ`, single-step chemistry, aluminum softening threshold `410 °C`, steel limit `900 °C`, non-monotonic `GLASS` `LONG` vs `STD` thrust at `t=2.8 s`).
- `scripts/app/stage0_main.gd` and related Stage 0 files remain unreferenced on disk to preserve Stage 0 history.
- `MainApp` starts with `stand/vessel/lid` uninstalled (`false/false/false`); clicking the stand with empty hands installs the clamp mount, or selecting directly in `Esc` → `Стенд`.

## Recommended Next Action
1. Run all 5 Godot 4.8 commands in `CLAUDE.md` on a PC with Vulkan (`--import`, `test_runner.gd`, `test_intentional_fail.gd`, `--quit-after 120`, and `stage1_capture.gd`).
2. Open and visually inspect all 5 PNGs in `artifacts/screenshots/`.
3. Complete the Russian manual playtest checklist for Stage 1 (assembly, all 3 vessels, 3 lids, lean/rich/flameout/overheat/glass shatter, cutaway, `1/10`, crouch close to glass, all 3 missions & summary screen, Level 2 locked).
4. Report any `SCRIPT ERROR`/visual/feel tweaks; only after the Stage 1 gate passes, begin **Stage 2 (Lockwood-Hiller U-tube 1D pulsejet)**.
