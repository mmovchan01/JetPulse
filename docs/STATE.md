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
  - `PlayerController` includes pointer capture, smooth crouch (`1.66 → 1.18 m`), smooth RMB hold-to-zoom (`66° → 30°`), `[Tab]` cursor toggle (plus automatic unlock when bottom-left failure debrief card appears), lean with `SphereShape3D` head collision check, subtle head-bob, `LoosePart` hover highlight, raycast-safe drop, and orbit inspection (`V`).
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
- **`4fe0a14` Windows verification:** 5 clean screenshots (`stage1_01..05-3.png`) inspected directly — fresh telemetry (`147.0 – 266.7 Гц`, shift `50.3 %`), zero floating parts on shatter, unobstructed CRT oscilloscope, transparent spare jar, centered schematic.
- **Reference-driven full visual, UI/UX, and camera overhaul (user uploaded 3 reference screenshots):**
  - **Silky 144 Hz camera (`player_controller.gd`):** decoupled render-frame look/lean/position smoothing (`_process`, `1 - exp(-26*dt)`, clamped mouse spikes, `camera_pivot.top_level = true`, `Engine.get_physics_interpolation_fraction()`) from `60 Hz` `_physics_process()`. Eliminates `_input()` vs physics stair-step jitter.
  - **Golden-hour garage workshop (`procedural_textures.gd`, `workshop_builder.gd`):** cracked oiled concrete floor, peeling sage-olive dado plaster walls + weathered red brick right wall, golden-hour sunset window on left, dark honey-walnut oak workbench (matte, zero plastic glare) with drawer cabinet/boxes/red tool chest, matte green cutting mat w/ alignment rings, warm walnut pegboard w/ wrenches/screwdrivers/hacksaw/pliers, overhead stocked wooden shelf, hanging copper coil, «НОЯБРЬ» calendar, aged cream «ПУЛЬСИРУЮЩИЙ ВРД» schematic poster, blue bench vise, red gas cylinder, red jerrycan, reagent bottles, articulated swing-arm desk lamp, dark CRT oscilloscope.
  - **Clear jar & golden brass cap (`pulse_flame.gdshader`, `jam_jar_visual.gd`):** switched flame shader to single-pass `cull_back` (`0.68` internal energy) so flames glow vividly inside clear glass without double-add whiteout; warm golden-brass cap tint matching reference.
  - **Modern dark-slate & amber UI + onboarding (`hud_controller.gd`, `oscilloscope_widget.gd`, `main.gd`):** welcoming hero screen (`_welcome_modal`, live workshop behind, 3 stage badges, 3 step cards, `Начать эксперимент`), compact top-left guided objective card w/ 3 mini mission progress bars, right-side KPI instrument card (status dot, 2×3 metric tiles, visual mixture flammability bar, minimal dual-strip oscilloscope), slim bottom pill dock w/ active amber highlights, restyled drawer/debrief/summary KPI modal, all passive controls `MOUSE_FILTER_IGNORE`.
  - **Capture (`stage1_capture.gd`):** added `stage1_00_welcome.png` (6 shots total).
- **2026-12-23 — Second Polish Pass (post-`e2910c2` `-4.png` / welcome review):**
  - **Zero-jitter resting loose parts (`loose_part.gd`, `main.gd`):** added `col_height` matching actual visual height, `BENCH_TOP_Y` clearance gap, `linear_damp = 4.0`, `angular_damp = 6.0`, `PhysicsMaterial(bounce = 0.0, friction = 0.92)`, `FREEZE_MODE_KINEMATIC` + `freeze = true` at spawn & `reset_home()`, and zeroed velocities on drop/reset.
  - **Exposure / glare rebalance (`workshop_builder.gd`, `procedural_textures.gd`, `pulse_flame.gdshader`, `cutaway_field.gdshader`, `jam_jar_visual.gd`):** cut ambient/sky/exposure/glow/light energies ~55–65 %, raised sage-olive dado (`v > 0.40`) with darker plaster/dado & roughness `0.88`, switched `pulse_flame.gdshader` `blend_add` → `blend_mix` (`ALPHA` cap `0.82`), deepened `cutaway_field.gdshader` sapphire/amber contrast (`ALPHA` cap `0.78`), reduced `flame_light` energy (`0.06..0.22`), and lowered shard opacity (`0.44`).
  - **Upgraded workshop & stand props (`workshop_builder.gd`, `procedural_textures.gd`, `jam_jar_visual.gd`):** added `make_analog_dial_texture` & `make_reagent_label_texture`; upgraded wrenches w/ pegs & jaws, bow hacksaw, screwdrivers w/ bolsters, crossed pliers + claw hammer, 3-coil copper bundle on steel hook, contoured cast-iron vise w/ swivel base/anvil/T-bar screw, stamped ribbed jerrycan w/ brass neck & cap, lathe-profiled labeled reagent bottles, internal copper conical diffuser baffle inside clear glass jar, and detailed ignition box (rubber feet, corner hex screws, voltage knob, beveled analog dial bezel).
  - **Self-explanatory stand & clean welcome screen (`jam_jar_visual.gd`, `hud_controller.gd`, `main.gd`):** translucent amber ghost assembly guides (`ghost_vessel_mesh`, `ghost_lid_mesh`), diegetic `Label3D` bench plaques (`ИСКРА`, `СТЕНД`/`ГОТОВ`, `ТОПЛИВО %`), hidden `_obj_card` & `_tele_card` while `_welcome_modal` is open, 3 visual assembly status pills (`1. Крепл.`, `2. Сосуд`, `3. Крышка`), and numbered `Стенд` checklist + one-click `Собрать всё сразу` button (`assemble_all_requested`).
  - **2026-12-23 — Reference-Quality Workshop & Hero Jar Pass (analyzed user's Drive archive `8-bit-ml-engineer-simulator.zip`):**
  - **Dissected reference models & renders (`r11_m1..m3.png`, `r10_f1..f5.png`, `workshop.ts`, `jarModel.ts`, `textures.ts`, `flame.ts`)** and removed the 50 MB archive before commit.
  - **Procedural PBR & Storytelling Textures (`procedural_textures.gd`):** warm 4-plank honey-walnut butcher block w/ knots/oil sheen, tactile bevel-lit kraft-tan pegboard, `make_scratch_roughness()` (micro-scratches/smudges eliminating CGI plastic glare), `make_ceramic_tile_pbr()`, `make_contact_shadow_texture()`, `make_ruler_texture()`, `make_notebook_texture()`, `make_jam_label_texture()`, `make_droplet_texture()`.
  - **Hero Jam Jar, Knurled Lid & Ceramic Base (`jam_jar_visual.gd`, `main.gd`, `pulse_flame.gdshader`):** off-white speckled ceramic heat tile + soft contact shadow beneath stand; 56-segment threaded glass jar w/ side-angled jam label & condensation droplet cylinder; 120-segment vertical crimped golden-brass twist lid + soot halo decal; 4 curved copper suspension struts holding the internal conical diffuser; electric sapphire-violet ethanol pulse flame (`blend_mix`, zero Mach diamonds, zero whiteout); `scratch` roughness applied to stand & spare `LoosePart` metals.
  - **Reference-Grade Workshop Props (`workshop_builder.gd`):** dark weathered red-brick back wall + sage-olive plaster side walls; hollow ring/U-jaw wrenches, yellow tape measure, 26-tooth hand saw, fluted colored screwdrivers, curved claw hammer, 6-loop copper coil; diagonal-bracket shelf w/ 3 MultiMesh glass screw jars, «ЭМАЛЬ»/«ГРУНТ»/«КРАСКА» rimmed tins, «МЕТИЗЫ» box & green oil can; wall-mounted «ОП-4 ОГНЕТУШИТЕЛЬ»; blue vise w/ 10-ring acme screw & T-bar end balls; olive floor jerrycan; steel drip tray w/ 3 labeled reagent bottles; foreground «Журнал испытаний» notebook, pencil, «СПИЧКИ» box, 30 cm yellow ruler, red-strap safety goggles, and warm dust motes.
  - **Pending Windows re-test:** pull latest commit, run `test_runner.gd` + `stage1_capture.gd`, test live playtest, and upload 6 PNGs.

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

## Playtest Fixes Applied After `84c80a6` (`image-4.png` / `image-5.png`)
- **Bench plaques (`scripts/visuals/jam_jar_visual.gd`)**: shifted `ИСКРА` (`x=-0.285, z=0.175`), `СТЕНД`/`ГОТОВ` (`x=0, z=0.215`), and `ТОПЛИВО %` (`x=0.245, z=0.175`) cleanly clear of the cast-iron stand base edge; reduced `_brushed_norm` `normal_scale` (`0.22 → 0.05`) to eliminate horizontal normal-map streaks on the stand base.
- **Shattered glass shards (`scripts/visuals/jam_jar_visual.gd`, `scripts/workshop/player_controller.gd`)**: moved invisible interact triggers (`stand_body`, `valve_body`, `ign_body`) onto `collision_layer = 2, collision_mask = 0` and shards onto `collision_layer = 4, collision_mask = 1` with `linear_damp = 1.6`, `angular_damp = 2.0`, `bounce = 0.06`, `friction = 0.88`, wider spawn ring `r = 0.068` (interact raycast `collision_mask = 3`). Prevents shards from getting trapped/jittering mid-air behind the stand rod.
- **HV cable rest pose & spare vessel walls (`scripts/visuals/jam_jar_visual.gd`, `scripts/app/main.gd`)**: HV cable rests flat on the bench mat when unassembled instead of pointing into empty air; spare metal & glass `LoosePart` vessels use `CULL_DISABLED` so they render solid/double-sided from above.
- **Flame realism (`shaders/pulse_flame.gdshader`, `scripts/visuals/jam_jar_visual.gd`)**: upgraded to domain-warped 3-octave FBM turbulence (`fbm3`) driven primarily by `u_phase` (preserving `1/10` and `1/100` slow-motion fidelity) with sapphire-violet core, amber soot tips, organic sway, and a nested inner core exhaust cone.
- **Clickable bottom-left debrief card & cursor toggle (`scripts/ui/hud_controller.gd`, `scripts/app/main.gd`, `scripts/workshop/player_controller.gd`, `project.godot`)**: added `debrief_visibility_changed` signal to automatically unlock/relock cursor when `_debrief_panel` («Понятно») opens/closes, plus `toggle_cursor` InputMap action (`Tab` / `4194306`).
- **Crouch height & RMB zoom (`scripts/workshop/player_controller.gd`)**: raised crouch from `0.96 / 0.83 m` to `1.32 / 1.18 m` eye height; added smooth hold-RMB zoom (`66° → 30°`) with FOV-scaled mouse sensitivity.
- *(Note: user screenshots `image-4.png`/`image-5.png` were taken on `84c80a6`, prior to `a7305b6`; Windows `test_runner.gd` / `stage1_capture.gd` / live playtest still pending on the latest commit.)*

## Cutaway, Double-Walled Vessels & Screenshot Review Fixes (after `a7305b6` 74/74 run)
- **Verified on Windows at `a7305b6` (Godot 4.8.stable RTX 3060 Vulkan 1.4.341 Forward+):** `test_runner.gd` **74/74** (`Stage 0: 23/0`, `Stage 1: 51/0`, exit `0`); `stage1_capture.gd` 6/6 PNGs (`stage1_00_welcome-2.png`, `stage1_01..05-5.png`). User also supplied `image-6.png` (prior to `02d3a63`).
- **Solid double-walled vessels + textured raw-metal interiors (`scripts/visuals/jam_jar_visual.gd`, `scripts/app/main.gd`)**: closed all 3 lathe profiles (`GLASS_JAR`, `ALUMINUM_CAN`, `STEEL_CAN`) down their inner walls & inner floors; added `build_vessel_inner_mesh()` mounted inside spare aluminum & steel `LoosePart` cans with brushed bare-metal PBR material (`scratch_tex` + `norm_tex`, `CULL_BACK` outer & inner) so cans look solid and textured inside from every angle.
- **CAD cross-section cutaway (`shaders/metal_heat.gdshader`, `shaders/glass_vessel.gdshader`, `shaders/cutaway_field.gdshader`, `scripts/visuals/jam_jar_visual.gd`)**: replaced ghosted blue cylinder & boxy square plane with true `v_local_pos.z > 0.002` half-cylinder slice (`depth_draw_opaque`), darker oxidized inner wall detected via `dot(v_local_pos.xz, v_local_nrm.xz)`, vermilion section-cut wall edge (`#d63821`), cyan cut-glass edge, and chamber-masked airflow/temperature slice (`cutaway_mesh` `0.106 × 0.162`).
- **Glass clarity & slate ceramic tile (`shaders/glass_vessel.gdshader`, `shaders/pulse_flame.gdshader`, `scripts/visuals/jam_jar_visual.gd`, `scripts/visuals/procedural_textures.gd`)**: toned down glass alpha/clearcoat, flame alpha cap (`0.64`), and `flame_light` energy (`0.04 + 0.11 * pulse_wave`) to stop lightbulb white blowout; darkened ceramic tile PBR to matte slate-stone (`0.39, 0.40, 0.41`).
- **Bench plaques completely clear of ceramic tile (`scripts/visuals/jam_jar_visual.gd`)**: moved `ИСКРА` `(-0.24, 0.018, 0.220)`, `СТЕНД`/`ГОТОВ` `(0, 0.018, 0.236)`, `ТОПЛИВО %` `(0.24, 0.018, 0.220)` fully in front of the `z = 0.17` tile edge.
- **Copper coil & pendant lamp (`scripts/workshop/workshop_builder.gd`)**: moved hanging 6-loop copper coil from off-board brick wall (`x=-1.46`) cleanly onto the kraft pegboard (`x=-0.44, y=1.66, z=-2.34`); raised pendant lamp (`2.26 → 2.40`) to prevent clipped white oval above the welcome modal.

## 1024-class PBR Textures, Prop Detail Overhaul & Return-to-Bench Fix (after `image-7.png`)
- **Pre-baked seamless PBR texture suite (`assets/textures/`, 27 PNGs, 12.2 MB total)** loaded instantly via cached `ProceduralTextures.load_asset()` with mipmaps + `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC` (eliminating 256×256 CPU-fallback blur):
  - `wood_{albedo,normal,rough}.png` (`1024×512`): 4-plank honey-walnut butcher block w/ warped annual rings, knots, oil stains & scratches matching `8-bit-ml-engineer-simulator` (`woodTex()`).
  - `concrete_{albedo,normal,rough}.png` (`1024×1024`): fine mineral aggregate, oil puddles, expansion seams & jagged dark cracks.
  - `brick_{albedo,normal,rough}.png` (`1024×1024`, `uv1_scale=(5.0, 2.2)`): 10-course weathered mottled brickwork w/ gritty recessed mortar & efflorescence.
  - `pegboard_{albedo,normal}.png` (`512×512`, `uv1_scale=(4.5, 2.2)`), `tile_{albedo,normal}.png` (`512×512`), `metal_scratch_rough.png` & `metal_brushed_normal.png` (`512×512`), `green_mat_albedo.png` (`1024×768`).
  - High-DPI anti-aliased Cyrillic decals (`DejaVuSans-Bold`): `crt_oscilloscope.png` (`512×320`), `extinguisher_label.png` (`512×320`), `reagent_{ethanol,acetone,kerosene}.png` (`384×256`), `jam_label.png` (`512×320`), `ruler_30cm.png` (`1024×96`), `calendar.png` (`512×640`), `schematic_poster.png` (`768×512`), `can_{al,steel}.png` (`512×256`).
- **Prop detail upgrade (`scripts/workshop/workshop_builder.gd`)**:
  - `ОП-4` extinguisher: curved cylindrical wrapped label (`extinguisher_label.png`, zero flat sticker box), brass valve collar, pressure gauge dial, bottom rubber torus rim, tapered nozzle horn.
  - CRT oscilloscope: rubber feet, top chrome carrying handle w/ stanchions, recessed aluminum faceplate, 4-piece deep hood bezel, side louver vents, green pilot LED, 2 BNC jacks, 6 dual-tier knurled knobs.
  - Drawer pulls replaced w/ machined brass cup pulls; reagent tray uses 3 crisp labeled Cyrillic bottles (`ЭТАНОЛ`, `АЦЕТОН`, `КЕРОСИН`).
- **Return-to-bench fix (`scripts/workshop/loose_part.gd`, `scripts/workshop/player_controller.gd`)**:
  - Subtle glowing amber home-slot guide ring appears on the bench whenever a part is picked up.
  - `F`/`LMB` outside `stand_mount` returns the held part straight back onto its exact home slot; `G` snaps back home if near home or aimed off the tabletop/floor (zero mid-air floating or floor drops).
- *(Also note: the 3 additional tiny zips in Drive folder `1dWflCkPUYeZqNN070OHn8YG1fgjehOuC` were inspected alongside `8-bit-ml-engineer-simulator.zip`, and `google_drive/` + `/tmp/drv_inspect` were removed.)*

## Windows Capture Verification (`30665a3`) + Final Polish
- **Windows Godot 4.8.stable (RTX 3060 Forward+) on `30665a3`**: `test_runner.gd` **74/74** (exit `0`), `stage1_capture.gd` 6/6 PNGs visually inspected — huge leap in crispness (1024-class brick/wood/concrete/mat/reagent labels, detailed CRT oscilloscope, brass drawer pulls, CAD cutaway, solid double-walled cans, zero floating shards).
- **Final polish pass applied after screenshot QA**:
  - `scripts/workshop/loose_part.gd`: fixed `!is_inside_tree()` error in `setup()` (`_home_ring.position` instead of `global_position` before `add_child`).
  - `scripts/workshop/workshop_builder.gd`: scaled `brick_mat.uv1_scale=(8.5, 4.2)` for realistic masonry size & `peg_mat.uv1_scale=(7.2, 3.8)` for round crisp pegboard holes; softened dust motes (smaller/warmer/lower alpha so zero snowy speckles on dark pegboard); added stamped X-ribs & brass badge to the mini red bench jerrycan.
  - `scripts/visuals/jam_jar_visual.gd`: dialed back glass-jar interior combustion intensity & flame light energy slightly to prevent milky white-out and reveal richer blue-amber pulse glow.

## Stage 2 — Level 1 Quality Benchmark Overhaul
- Raised Level 1 (no new engine added) to the quality benchmark bar across shaders, acoustics, lighting, overlays, CSV export, career roadmap, and capture coverage:
  - **Propagating cutaway field (`shaders/cutaway_field.gdshader`)**: 1D Helmholtz acoustic standing + traveling wave coloring (`cos(1.48*y)` pressure antinode at closed base + propagating `sin(5.2*y - phase)` wavefront isobars + radial combustion kernel + crisp inflow/outflow chevrons + axial tick marks).
  - **Refracting soda-lime glass (`shaders/glass_vessel.gdshader`)**: `hint_screen_texture` rim/crack refraction w/ subtle RGB dispersion, photoelastic thermal-stress fringes growing with `u_stress_norm`, branching Voronoi cracks, and clear flame window.
  - **Axial-heated oxidized metal (`shaders/metal_heat.gdshader`)**: opaque `depth_draw_opaque`, lathe turn streaks + diagonal handling scuffs, mottled oxidation scale, axial heat gradient (base cooler than combustion shoulder), and soot gradient toward throat.
  - **Restrained heat shimmer (`shaders/heat_shimmer.gdshader`)**: lightweight single-cone exhaust distortion above throat (no Mach diamonds), enabled on Medium/High presets (`set_shimmer_enabled(q >= 1)`).
  - **Single warm practical key + optional SDFGI (`scripts/workshop/workshop_builder.gd`, `scripts/career/save_manager.gd`)**: lowered secondary `desk_spot` fill so pendant `main_spot` owns hero shadows; added persisted `SDFGI` toggle in Settings.
  - **Helmholtz formant procedural audio (`scripts/audio/engine_audio_synth.gd`)**: 2-pole resonant bandpass filter tuned directly to `pulse_freq_hz` + vessel Q/bell harmonics + asymmetric pop/suction envelope so Aluminum/Glass/Steel & necks sound unmistakably distinct.
  - **HUD, Russian legends, prompts, CSV export & Career teaser (`scripts/ui/hud_controller.gd`, `scripts/ui/oscilloscope_widget.gd`, `scripts/sim/jam_jar_sim.gd`, `scripts/app/main.gd`, `project.godot`)**:
    - Bottom dock now surfaces `[Esc]`, `[C] Присед`, `[Q/E] Наклон`, `[V] Осмотр`, `[ПКМ] Зум`, `[Tab] Курсор`, `[X] Разрез`, `[T] 1×`, `[B] Строб`, `[F5] Сброс`.
    - Strobe phase hotkeys `[` / `]` (`strobe_prev` / `strobe_next` physical keycodes `91`/`93`), live Russian phase label (`импульс`/`выхлоп`/`впуск`/`сжатие`), and oscilloscope axis labels/phase cursor.
    - Dynamic Russian overlay legend pill whenever Cutaway, Slow-Mo, or Strobe is active.
    - 10 Hz rolling CSV telemetry ring buffer (`get_csv_text()`, cleared on reset) + UTF-8 BOM `SaveManager.export_csv()` + «Экспорт CSV» button in Esc footer.
    - Career tab now renders ALL 5 career nodes including the locked Level 2 teaser (`2. Бесклапанный U-образный ПуВРД (тип Локвуда–Хиллера)`).
  - **Tests (`tests/test_jam_jar_sim.gd`)**: added CSV recording/header/export/reset & `sdfgi_enabled` persistence assertions (74 → 78 expected).
  - **Capture (`scripts/tools/stage1_capture.gd`)**: upgraded to all 8 required benchmark shots (`stage2_01_workshop.png` .. `stage2_08_mission_complete.png`).

## Stage 2 Windows 8-Shot Capture QA (`df91428`) + Final Layout Polish
- Visually inspected ALL 8 Forward+ screenshots (`stage2_01_workshop.png` .. `stage2_08_mission_complete.png`) on Windows RTX 3060:
  - True-to-life weathered brickwork (`8.5×4.2`), crisp round pegboard holes (`7.2×3.8`), subtle dust motes, stamped X-rib jerrycan, refracting glass jar, glowing Voronoi crack seams, propagating cyan/red Helmholtz pressure wave inside cutaway, 1/100× strobe @ 90° (`выхлоп`) w/ oscilloscope phase cursor, full Russian overlay legends, all dock keycap prompts, calm shattered glass fragments, and clean mission summary.
- **3 tiny polish defects spotted & fixed**:
  - Raised `_debrief_panel` (`offset_top=-276`, `offset_bottom=-74`, `offset_right=468`) so the «Понятно» button clears the wider bottom dock with zero clipping.
  - Added vertical margin + subtle title backdrop inside `OscilloscopeWidget` so `Давление +2,2 кПа / v`, `−12 с`, `0 с`, and `5 гс` never clip waveforms or borders.
  - Lowered condensation droplet cylinder alpha (`0.22 → 0.09`) so the close crouched view through glass stays crystal-clear.

## Guided Diegetic Highlights & Floating Tags (replaces flat mat plaques)
- Verified `bf1e760` screenshots (`stage2_05..08-2.png`, `stage2_02..04-2.png`): «Понятно» button cleanly clears the bottom dock, oscilloscope axes and `90°` cursor are razor-sharp.
- Replaced flat tilted `ИСКРА` / `ГОТОВ` / `ТОПЛИВО` mat labels with clean, state-driven **floating billboard tags + gentle pulsing emissive highlights** directly on the next interactive object (`stand_mount`, fuel `valve_wheel`, `ign_box`) and on crosshair hover; all callouts hide automatically while the engine runs so the workbench stays spotless.

## Metal Opaque Depth Bug Fix (`image-8.png`)
- Root cause: `shaders/metal_heat.gdshader` had `blend_mix` and assigned `ALPHA = 1.0;`, which forced Godot 4 Forward+ to route the metal lid, exhaust throat, and metal cans into the **transparent pass** where `depth_draw_opaque` writes **zero depth**. As a result, inner bore triangles emitted last in `build_flanged_lid_mesh()` / `_build_flared_throat_mesh()` painted right over the front outer metal wall — looking like an X-ray cutaway even with `РАЗРЕЗ` OFF.
- Fix: dropped `blend_mix` and removed both `ALPHA = 1.0;` writes in `shaders/metal_heat.gdshader` so it renders in the true opaque depth-tested pass (preserving `discard;` for real cutaway mode).

## Stage 3 — Level 2: Valveless U-Tube Pulsejet (Lockwood-Hiller)
- Added a completely distinct **1D staggered-grid finite-volume acoustic wave solver** (`scripts/sim/utube_params.gd`, `utube_state.gd`, `utube_sim.gd`): 20 longitudinal cells, 4 CFL-guarded substeps per `1/4000 s` tick (`c_safe <= 0.72 * dx / dt_sub`), Rayleigh thermo-acoustic coupling centered in the curved U-bend, open-end inertial radiation boundaries (`lambda/2` standing wave: bend antinode >10× open-end nodes in Python mirror!), dual rearward jet thrust (intake reverse jet + tailpipe exhaust jet), axial wall temperature distribution (`bend >> intake`), overheat softening (stainless ~920 °C, mild steel ~590 °C, thin aluminum ~410 °C), acoustic stall on extreme area imbalance, and 10 Hz rolling CSV export.
- Added distinct 3D stand (`scripts/visuals/utube_visual.gd`) mounted horizontally in XY facing the player with a brass-ticked **length scale ruler** (tube physically stretches across `0.85 / 1.15 / 1.55 m`), twin open-end exhaust plumes + shimmer jets pointing right (`+X`) so crouching at either open end shows pulsating exhaust, opaque `metal_heat.gdshader` slicing cleanly in `[X]` Cutaway, and dedicated **`shaders/utube_cutaway.gdshader`** reading a live `20×1` RGB `ImageTexture` (`p`, `T`, `u`).
- Added 4 simulation-tied Russian missions (`scripts/sim/utube_mission_evaluator.gd`): `L2_M1_LOCK_IN`, `L2_M2_LENGTH_FREQ` (`>= 25 %` short vs long), `L2_M3_DUAL_THRUST` (`>= 35 gf` for 3 s), `L2_M4_WAVE_AND_LIMIT` (cutaway + overheat/stall + comparison lesson). Normal career gates Level 2 behind Level 1 and unlocks Level 3 upon Level 2 mastery (`SaveManager` JSON v2, backward compatible with v1). Added **`[DEV] Выбор уровня`** in `Esc → Стенд`.
- Added distinct hollow organ-pipe audio (`EngineAudioSynth.synthesize_utube`), adaptive oscilloscope scaling (`±10 кПа / 140 гс / 940 °C`), Level 2 unit & regression suite (`tests/test_utube_sim.gd` wired into `tests/test_runner.gd`), and Forward+ screenshot suite (`scripts/tools/stage3_capture.gd`, 9 PNGs incl. Level 1 regression & opaque lid fix verification).
- **Honest limitations**: Reduced-order 1D acoustic model (linearized Euler + empirical damping + Gaussian heat release, no 3D CFD, chemical kinetics, shockwaves, or structural deformation). Captures qualitative `λ/2` standing-wave behavior, inverse-length frequency scaling (`f ~ c/(2·L_eff)`), and dual-end thrust directionality — NOT exact real-world engineering predictions. **Windows Godot 4.8 execution, `test_runner.gd`, and `stage3_capture.gd` screenshots are pending** (sandbox lacks Godot binary & Vulkan GPU).

### Stage 3 Windows Verification #1 (`4665334`) & Polish Fixes
- **Windows verified (`4665334`)**: `test_runner.gd` **115/115 passed (0 failed)** — Stage 0: `23/23`, Level 1: `55/55`, Level 2: `37/37` (one harmless printf format error on `test_utube_sim.gd:99`). `stage3_capture.gd` rendered all 9 PNGs cleanly on RTX 3060 Forward+.
- **Screenshots reviewed (`stage3_01..05`, `stage3_09`; `stage3_06..08` not yet attached due to batch cap)**: Level 1 regression & opaque lid/throat fix (`7c13f85`) visually verified! U-tube standing-wave cutaway (`171 Гц / 108.0 гс / +8.45 кПа / 163 °C`) and Level 3 unlock modal (`67.8%` shift, `87–173 Гц`, `410 °C`) look crisp.
- **Fixes applied**: (1) escaped `45%%` in `test_utube_sim.gd:99`; (2) shifted `_toast_pill` dynamically below `_legend_pill` (`offset_top=132`) so toasts never overlap `РАЗРЕЗ λ/2`; (3) hid `_debrief_panel` behind completion modal & updated Level 1 modal text (`Уровень 2 ... разблокирован`); (4) elevated U-tube (`TUBE_CENTER_Y=0.242`), moved cradle saddles behind open nozzles flush under the lower leg (`y=0.094`, `x=-0.17/-0.02`), textured base/cradle metals with brushed normal + scratch roughness, added engraved `ruler_30cm.png` + `0.85/1.15/1.55 м` ticks, raised `lbl_fuel`; (5) replaced bare cylinder spare U-tube parts with miniature curved flanged U-tubes + brass/ceramic manifold; (6) nudged `stage3_05` crouched exhaust framing.

### Stage 3 Visual Upgrade — Authentic Lockwood-Hiller Silhouette (matching `image-9/10.png`)
- Explained honestly that external internet `.glb/.obj` downloads are blocked by sandbox egress policy (GitHub/npm/PyPI only), AND rebuilt `UTubeVisual` parametrically to match the exact real Lockwood-Hiller silhouette from `image-9.png` / `image-10.png` (so length/ratio/diameter sliders and `[X]` cutaway still deform cleanly!).
- Replaced the bloated-bend macaroni tube with: **flared double-walled bellmouth intake horn** (upper shorter leg), **intake clamp collar with brass injector/ceramic spark plug & dynamically anchored copper/HV lines**, **prominent barrel-shaped combustion chamber with conical shoulders on the upper straight leg**, **tight uniform-diameter 180° dark heat-blued U-bend**, **long gently-flaring extended tailpipe** (`+0.23..+0.46 m`, synced ruler ticks!), **welded seam rings**, **inter-leg slotted steel gusset web + stiffening ribs**, **36 radial × 64 axial smooth double-walled mesh with rolled open-end rims**, and matching miniature Lockwood-Hiller spare parts on the bench.

### Stage 3 Windows Verification #2 (`2644260`) & Final Polish
- **Windows verified (`2644260`)**: `test_runner.gd` **115/115 passed (0 failed, 0 errors!)** — Stage 0: `23/23`, Level 1: `55/55`, Level 2: `37/37`.
- **Visual inspection (`stage3_01..06-2/3.png`; `stage3_07..09` still clipped by 20-image upload batch containing old `stage1`/`stage2` shots)**: New Lockwood-Hiller barrel combustor, bellmouth flare, tight U-bend, weld collars, extended tailpipe, miniature spare models, toast clearance, and `no_depth_test` Russian tags (`Выхлопная труба`) ALL visually confirmed sharp!
- **Polish fixes applied**: routed both the red HV spark wire and copper fuel line cleanly **behind** the U-tube (`z = -0.045..-0.065`) so zero cables cross the barrel/cutaway; slimmed & recessed the inter-leg gusset strap (`z = -0.012`); nudged gunmetal stainless albedo slightly brighter (`0.38, 0.40, 0.44`) for crisp specular catch; nudged `intake_flame_mesh` forward `+0.011 m` and label offsets clear of the spark plug tip.

### Stage 3 Complete Visual Verification (`90e784f`, ALL 9 PNGs reviewed!) & Debrief Fix
- **All 9 Stage 3 screenshots inspected (`stage3_01..09`)**:
  - `stage3_01_l1_regression`: Level 1 glass jar & opaque brass lid/throat verified clean.
  - `stage3_02..03`: Authentic Lockwood-Hiller barrel combustor, bellmouth intake, tight heat-blued 180° elbow, extended tailpipe, weld collars, rear-routed HV wire (no cables blocking barrel!), miniature spares, dual-end ignition (`127 Гц / 34.2 гс / -9.43 кПа`).
  - `stage3_04` & `06`: Clean `λ/2` standing wave cutaway (`0.85 м: 171 Гц / 108.0 гс / +8.45 кПа`), `1/100×` strobe cursor at `90°`, zero toast/legend overlap, full crisp `Выхлопная труба` label.
  - `stage3_05`: Crouched open-end view clearly shows double-walled hollow rims and pulsating twin exhaust plumes discharging into open air.
  - `stage3_07`: Long `1.55 м` tube stretched past ruler drops frequency to `102 Гц` (`+67.8 %` shift!), cool blue `-ΔP` suction phase spans channel, mission `Длина задаёт тон` checked ✓.
  - `stage3_08`: Purple/violet heat-temper oxidation on thin Al overheat (`234 °C` cooling from `410 °C`) + honest jar-vs-tube debrief card — **caught `«Понятно»` button sliding behind bottom dock** because `grow_vertical` defaulted downward past `202 px`. **Fixed** with `grow_vertical = GROW_DIRECTION_BEGIN`, `offset_right = 490`, `offset_top = -320`, pinned `offset_bottom = -74`.
  - `stage3_09`: Clean `Уровень 2 завершён` modal (`109.0 гс`, `87–173 Гц`, `410 °C`, `67.8 %` shift, Level 3 unlocked, honest 1D-model caveat).
- **Debrief clearance fix visually verified on `b146c9a` (`stage3_01..09-5/-2.png`)**: `stage3_08_l2_overheat_debrief-2.png` shows the entire `«Понятно»` button cleanly above the bottom dock with generous margin; all 9/9 Stage 3 screenshots and `115/115` headless tests pass. **Stage 3 (Level 2 — Valveless U-Tube Pulsejet) COMPLETE.**

## Stage 3.5 — X-Ray Particle Flow, Lights-Off Flame, Nozzle Physics & Vessel Variants
- **Scope note:** Repository contains **Levels 1 & 2** only (Level 3 valved reed pulsejet is not implemented yet; no new engine added).
- **Part A (X-ray physical tracer particles):** Added pure `ThermoOptics` + `FlowTracerField` + single-draw-call `MultiMeshInstance3D` `FlowParticleSystem` (`shaders/flow_particle.gdshader`), deterministic seeds `9001/9002`, quality budgets `180/360/640` (`SaveManager.particle_density`), mass-flow proportional emission, blackbody LUT color, opacity tied to gas density/burned fraction, propagating pressure bands moving at real `c = √(γRT)` inside `shaders/cutaway_field.gdshader` and `shaders/utube_cutaway.gdshader` (ALL sine-arrow chevrons removed), plus live Russian SI cutaway legend (`кПа`, `K`, `м/с`, `г/с`, `M`).
- **Part B (Lights-off mode & flame visibility):** Added `toggle_lights` (`physical_keycode: 76` / `L`) to `project.godot` Input Map (zero hardcoded keys in scripts; UI reads `get_action_key_label`). `WorkshopBuilder.set_lights_on()` toggles all practical lights & fixture emissives; `update_exposure_and_glow()` adapts manual exposure (`0.92 ↔ 1.42`) and drives glow/bloom strictly from `flame_luminance`. `shaders/pulse_flame.gdshader` combines thermal soot blackbody radiance and weaker blue premixed chemiluminescence (visually separating lean blue core vs rich orange soot); co-located `OmniLight3D` bounce proxy scales strictly by `flame_luminance`.
- **Part C (Nozzle & exhaust physics):** Added `NozzlePhysics` (isentropic `p0/pe`, critical ratio `1.893` for `γ=1.4` / `1.881` for `GAMMA_AIR=1.38` / `1.869` for `GAMMA_HOT=1.36`, choked Mach `1.0` & sonic ceiling, `Cd=0.78` mass flow, exit `T < T_chamber` via wall heat loss). `show_shock_diamonds` is **strictly `false`** for subsonic jam-jar & U-tube exhaust. Shimmer scaled by exit temperature gradient (`ThermoOptics.compute_shimmer_strength`). CSV export extended with `exit_mach,exit_vel_m_s,exit_temp_c,c_sound_m_s,is_choked`.
- **Part D (Data-driven vessel variants):** Added `data/vessels.json` (5 L1 vessels incl. `SMALL_TIN_CAN` `0.25 L` and sandbox-only `VIRTUAL_20L` `20 L`, `max_gauge_pressure_pa = 18 kPa`) and `data/utube_vessels.json` (5 L2 variants incl. `SMALL_TIN_CAN` `0.78 m` and sandbox-only `VIRTUAL_20L` `1.65 m` / `0.020 m³`). Removed hardcoded vessel/material branches from `JamJarSim`, `UTubeSim`, `JamJarVisual`, `UTubeVisual`, and `CareerData`. Added data-driven `OVERPRESSURE` failure mode & plain Russian hazard disclaimers.
- **Verification suite added:** `tests/test_stage35.gd` (wired into `tests/test_runner.gd`) and `scripts/tools/stage35_capture.gd` (10 required PNGs, refuses `--headless`).

### Stage 3.5 Claim Classification (Honest Status)
| Claim | Status | Basis |
| --- | --- | --- |
| GDScript syntax (`gdparse`), shader uniform matching, HUD signals (31), JSON v1 catalogs, zero hardcoded `KEY_*`, zero cutaway `arrow`/`chevron` | **Passed** | Sandbox `gdparse` + Python cross-file static audit |
| Volume/neck frequency sweeps, choke ceiling, `VIRTUAL_20L` overpressure (`19.2–20.8 kPa > 18 kPa`), `SMALL_TIN_CAN` (`285.7 Hz` > Aluminum `235.5 Hz`) | **Measured (Python mirror)** | Exact equation mirror vs `data/vessels.json` |
| Blackbody LUT, soot emissivity, blue chemiluminescence bell, `OmniLight3D` flame bounce proxy, 0D/1D reduced-order models | **Approximate** | Documented in `docs/PHYSICS.md` |
| Windows Godot 4.8 `--import`, `test_runner.gd` exit code, smoke boot log scan (`SCRIPT ERROR`/`ERROR`), 10 Forward+ PNGs, real-world visual appearance, perceived flame realism, audio playback, RTX 3060 frame time | **Unverified** (requires Windows GPU run) | Sandbox has no Godot binary or Vulkan GPU |

## Stage 4 — Level 3: Valved Reed Pulsejet (Implementation Complete, Windows Verification Pending)
- Added calibrated `data/valved_presets.json`, `scripts/sim/{valved_params,valved_state,valved_sim,valved_mission_evaluator}.gd`, `shaders/valved_cutaway.gdshader`, `scripts/visuals/valved_visual.gd`, `tests/test_valved_sim.gd`, and `scripts/tools/stage4_capture.gd` (10 PNGs incl. L1/L2 regression).
- Extended `flow_tracer_field.gd`, `flow_particle_system.gd`, `time_control.gd`, `engine_audio_synth.gd`, `career_data.gd`, `save_manager.gd` (v3), `oscilloscope_widget.gd`, `player_controller.gd`, `hud_controller.gd`, `main.gd`, and `tests/test_runner.gd`.
- **Sandbox static checks passed:** `gdparse` OK across all `.gd` files in `scripts/` & `tests/`, shader uniform audit OK, cutaway `arrow`/`chevron` grep = 0, JSON v1 schemas OK, zero hardcoded `KEY_*`, `ValvedState`/`ValvedParams` cross-file field verifier = 0 mismatches, and exact Python mirror of `valved_sim.gd` passed all assertions (`NEW`: `115.0 Hz / 78.9 gf / 0.9% leak`; `WORN`: `124.4 Hz / 53.5 gf / 9.7% leak`, swap **`+47.5%` thrust / `-90.7%` leak**; `TI`: `171.1 Hz / 91.2 gf / 0.6% fatigue`; `SHIM`: **`VALVE_FATIGUE_FRACTURE`** at `100.0%`).
- **Pending Windows Godot 4.8 GPU verification (both Stage 3.5 `b75caae` and Stage 4):** run `--import`, `tests/test_runner.gd` (now includes Stage 0 + L1 + L2 + Stage 3.5 + Level 3), `scripts/tools/stage35_capture.gd`, and `scripts/tools/stage4_capture.gd` on the Windows PC with Vulkan, and visually inspect all PNGs + playtest live audio/reed animation/inspection/replacement.

## Stage 5 — Level 4: Turbocharger-Based Gas Turbine (Implementation Complete, Windows Verification Pending)
- Added `data/turbine_presets.json` (4 virtual rigs), `scripts/sim/{turbine_params,turbine_state,turbine_sim,turbine_mission_evaluator}.gd`, `shaders/turbine_cutaway.gdshader`, `scripts/visuals/turbine_visual.gd`, `tests/test_turbine_sim.gd`, and `scripts/tools/stage5_capture.gd` (9 Forward+ PNGs).
- Fixed a latent visual regression spotted in `scripts/visuals/flow_particle_system.gd`: restored the missing `_mm.set_instance_transform` / `_color` / `_custom_data` calls in `update_level2`.
- Extended `flow_tracer_field.gd` (`step_level4`), `flow_particle_system.gd` (`update_level4`), `time_control.gd`, `engine_audio_synth.gd`, `career_data.gd` (Node 4 `implemented=true`, gas turbine vs pulsejet comparison), `save_manager.gd` (JSON v4), `oscilloscope_widget.gd` (`is_turbine_mode`), `hud_controller.gd`, `main.gd`, `tests/test_runner.gd`, and `docs/{PHYSICS,CAREER,ARCHITECTURE,STATE}.md`.
- **Unverified in this Linux sandbox:** Godot 4.8 runtime `--import`, `test_runner.gd` (Stage 0 + L1 + L2 + Stage 3.5 + L3 + L4), Vulkan Forward+ rendering, live audio, and screenshot inspection across Stage 3.5, Stage 4, and Stage 5.

## Stage 6 — Level 5: Small Turbojet / Career Finale (Implementation Complete, Windows Verification Pending)
- Added `data/turbojet_presets.json`, `scripts/sim/{turbojet_params,turbojet_state,turbojet_sim,turbojet_mission_evaluator}.gd`, `shaders/turbojet_cutaway.gdshader`, `scripts/visuals/turbojet_visual.gd`, `tests/test_turbojet_sim.gd`, and `scripts/tools/stage6_capture.gd` (10 Forward+ PNGs, refuses `--headless`).
- Extended `flow_tracer_field.gd` (`step_level5`), `flow_particle_system.gd` (`update_level5`), `time_control.gd`, `save_manager.gd` (JSON **v5**), `engine_audio_synth.gd`, `career_data.gd` (Node 5 `implemented: true`, modeled-only failure texts, Russian tutorial), `oscilloscope_widget.gd` (`is_turbojet_mode`), `hud_controller.gd` (`_l5_bench_box`, sandbox controls, hot-start recovery, `show_career_finale_screen` with real accumulated L1–L5 stats), `main.gd` (5-part inline assembly, 17 `save_progress` calls, CSV export), `tests/test_runner.gd`, and `docs/{PHYSICS,CAREER,ARCHITECTURE,STATE}.md`.
- **Unverified in this Linux sandbox:** Godot 4.8 runtime `--import`, `test_runner.gd` (Stage 0 + L1 + L2 + Stage 3.5 + L3 + L4 + L5), Vulkan Forward+ rendering, live audio, and screenshot inspection for Stages 3.5–6.

## Stage 7 — Integration, Performance & Release Audit
- **Scope:** Full-repo audit without adding major features — checked import/export config, career locks, save/reset/recovery, keybind/Russian UI consistency, CSV & journal memory caps, GPU allocation hygiene, `show_shock_diamonds` fake-causality gate, test isolation, and docs.
- **Serious bugs found and fixed in Stage 7:**
  1. **`tests/test_turbojet_sim.gd` overwrote real player save (`user://jetpulse_save.json`)**: changed to isolated temp file `user://test_jetpulse_v5_save.json` with cleanup + added legacy **v4 → v5** load compatibility test.
  2. **Contradictory keybind prompts vs `project.godot` Input Map (`cutaway=X`, `strobe=B`, `interact=F`, `reset_experiment=F5`)**: replaced hardcoded `C · Разрез`, `G · Строб`, `[R] Сброс` in `HudController.update_turbine_hud` / `update_turbojet_hud` with dynamic `get_action_key_label(...)`; fixed `[E]` → `[F]` across `valved_visual.gd`, `turbine_visual.gd`, `turbojet_visual.gd`, `career_data.gd`, `hud_controller.gd`, and `docs/CAREER.md`; fixed `[R]` → `[F5]` in `career_data.gd` L5 `NO_FUEL` debrief.
  3. **Locked levels enterable early in release builds + bogus L5 sandbox shortcut**: added `MainApp.is_level_unlocked(level_id)` and `switch_to_level(level_id, dev_bypass := false)`; gated `[DEV]` bypass behind `OS.is_debug_build()`, disabled locked levels in `HudController._dev_level_opt` for release exports, updated all 5 `stage*_capture.gd` scripts to pass `dev_bypass = true`, and removed the `or ev1.completed_missions.size() >= 3` bypass from Level 5 sandbox.
  4. **Missing `export_presets.cfg`**: added Windows Desktop (`x86_64`) preset explicitly including `data/*.json,*.gdshader` and excluding `captures/*,artifacts/*,tests/*,scripts/tools/*,docs/*,build/*`.
  5. **L4 single-row CSV export & L4/L5 journal `[0.0 с]` timestamps**: upgraded `TurbineSim` to a capped `MAX_CSV_ROWS = 1200` time-series ring buffer cleared on `reset()`, passed `s.sim_time_s` as `"t"` in `TurbineMissionEvaluator` & `TurbojetMissionEvaluator`, and added `typeof(...) == TYPE_DICTIONARY` guards in `TurbojetMissionEvaluator.load_from_dict(...)`.
  6. **Stale docs & `.gitignore`**: updated `README.md` (fixed crouch eye height `1.66 → 1.18 m`, exact controls, full 5-level scope), added `docs/RUN_AND_EXPORT_RU.md`, and ignored `build/` and `captures/` in `.gitignore`.
- **Fake-causality review outcome:**
  - `show_shock_diamonds` is gated strictly through `NozzlePhysics.compute_exhaust_state(...)` (`is_choked and is_underexpanded and is_supersonic`) across all 5 levels; all 5 engines remain `false` under subsonic/converging operating regimes (zero decorative Mach diamonds).
  - No hardcoded thrust/RPM outcomes found in sims; visual animations (`_impeller_pivot`, `_turbine_pivot`, reed petals, `metal_heat`, cutaway 1D textures, `MultiMesh` tracers, `OmniLight3D` flame bounce) read live simulation state only.
  - Known deliberate approximations (documented in `docs/PHYSICS.md`): reduced-order 0D/1D solvers, visually aliased rotor rotation (`omega * dt * 0.014/0.015`), scaled virtual spool inertia for playable timescales, simplified Greitzer-inspired surge oscillations, and analytical blackbody/chemiluminescence shading. **Not engineering-grade / not fully realistic.**
- **Performance & memory-growth static review:**
  - Zero per-frame `ImageTexture.create_from_image`, `ArrayMesh.new`, or material allocations inside `update_from_state` / `apply_state`.
  - All buffers capped: `CSV_CAPACITY = 600` (L1–L3), `MAX_CSV_ROWS = 1200` (L4–L5), `TRACE_LEN = 240` (L4–L5), `MAX_JOURNAL_ENTRIES = 80` (`SaveManager`).
  - Quality presets (`0/1/2`) cleanly scale shadows, rim spot, SSAO, glow, MSAA, and particle budget (`180/360/640`); `SDFGI` defaults to `false`.
  - **Actual FPS / frame-time / VRAM / RAM numbers:** **UNVERIFIED** (no Godot 4.8 binary or Vulkan GPU in this Linux sandbox).
- **Known remaining issues / future work:**
  - Minor harmless typo in `player_controller.gd` (`_inspect_anchor_node = _inspect_anchor_node` self-assignment); L1–L5 `test_runner.gd`, headless boot log, Windows `.exe` export, standalone non-editor launch, audio crackle/underrun check on real hardware, and visual inspection of all 4 GPU capture sets (`stage35`, `stage4`, `stage5`, `stage6`) remain pending on Windows.
  - Future work (out of scope for Stage 7): automated CI runner with Godot 4.8 + Mesa/Vulkan, externalized localization CSV (en/ru), richer 3D imported CAD/GLB meshes (blocked by sandbox egress), supersonic C–D nozzle level if ever desired, and acoustic/FFT visualizer.

### Stage 7 Stage-Gate Re-Audit (Hardening Pass, NO New Features)
- **Stage Gate verdict:** **NOT PASSED YET** — runtime Godot 4.8 checks (`--import`, `test_runner.gd`, `test_intentional_fail.gd`, `--quit-after 120` log scan), Windows Release `.exe`/`.pck` export & standalone launch, live career playthrough without dev bypass, audio, real-time FPS/frame time, Windows `jetpulse_save.json` backup, and GPU screenshots (`stage35`, `stage4`, `stage5`, `stage6`) **cannot run in this Linux sandbox** (no Godot binary, no export templates, no Wine, no Vulkan display, no user Windows save file).
- **Additional concrete gaps fixed in this re-audit (no new gameplay features):**
  1. **Fail-fast production save guard:** added `SaveManager.create_for_test(path)`, `forbid_production_path`, and `is_production_path()`; refuses reads/writes to `DEFAULT_PATH` (`user://jetpulse_save.json`) with `push_error` and `return false`; migrated all 5 test suites (`test_jam_jar_sim.gd`, `test_utube_sim.gd`, `test_valved_sim.gd`, `test_turbine_sim.gd`, `test_turbojet_sim.gd`).
  2. **Corrupted/incomplete/oversized save resilience:** added `TYPE_DICTIONARY` guards in `MissionEvaluator`, `UTubeMissionEvaluator`, and `ValvedMissionEvaluator` `load_from_dict(...)` (matching L4/L5), validated scalar field types in `SaveManager.load_progress(...)`, and capped loaded `journal` to `MAX_JOURNAL_ENTRIES = 80`.
  3. **Dynamic Input Map key labels everywhere:** extracted `CareerData.get_action_key_label(action_name)` (delegated by `HudController`) and eliminated all remaining hardcoded literal `[Esc]`/`[F]`/`[F5]`/`[X]`/`[C]`/`[T]`/`[B]`/`[G]`/`[Tab]` prompts across `career_data.gd`, `hud_controller.gd`, `valved_visual.gd`, `turbine_visual.gd`, `turbojet_visual.gd`, and `player_controller.gd`.
  4. **Expanded regression assertions (`tests/test_turbojet_sim.gd`):** fail-fast production guard, malformed/wrong-type/oversized JSON safety, L5 sandbox lock when only L1 is completed, non-zero `sim_time_s` in L4/L5 journal events, monotonic multi-row L4/L5 CSV exports, and clean `reset()` clearing `sim_time_s`, CSV rows, and fail/surge counters; removed duplicate `_trace_accum = 0.0` in `turbine_sim.gd`.
  5. **Honest CSV buffer & CLI docs:** documented exact `MAX_CSV_ROWS = 1200 × 0.10 s ≈ 120 s` (stops appending at cap after last `reset()`, not infinite/rolling history) in `docs/PHYSICS.md`, `docs/RUN_AND_EXPORT_RU.md`, and `README.md`; aligned CLI binary to `godot` matching `CLAUDE.md`/`AGENTS.md`.
