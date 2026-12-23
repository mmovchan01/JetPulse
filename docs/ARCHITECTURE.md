# JetPulse — Architecture & Technical Risks

## Active Architecture (Stage 0 — Foundation)
At Stage 0 **no propulsion engines are connected**. The entry scene (`scenes/main.tscn`) boots `Stage0Main`, wiring a greybox workshop, first-person controller, one highlightable/snappable/inspectable generic module, a fixed-timestep simulation **stub** (`SimShell`), and a Russian HUD/debug/pause/career interface.

```text
InputMap (project.godot, 17 actions via physical_keycode)
   │
   ▼
Stage0Player (CharacterBody3D) ───► GenericPart (RigidBody3D: highlight, pickup, rotate, drop, socket snap, orbit inspect)
   │
   ▼
Stage0Main (scripts/app/stage0_main.gd)
   ├──► SimShell (RefCounted fixed-dt 240 Hz STUB, time scales 1x / 1/10 / 1/100, strobe lock)
   ├──► Stage0Workshop (greybox room, bench, test-stand area, bench socket, parts shelf, 1 warm lamp)
   └──► Stage0Hud (Russian HUD, controls help, debug overlay FPS/ms/sim_t/height, pause menu, 5-node career)
```

### Key Stage 0 Modules
- `scripts/sim/sim_shell.gd`: Headless-safe `RefCounted` fixed-timestep (`1/240 s`) stub with seeded RNG, pause, slow-motion scaling, and strobe phase lock.
- `scripts/workshop/stage0_workshop.gd`: Procedural greybox room, workbench with collision, test-stand zone plate, bench socket (`interact_id="bench_socket"`), parts shelf with collision, single warm pendant `SpotLight3D` + minimal cool fill, ACES tonemapper, quality presets (`Низкое` / `Среднее` / `Высокое`).
- `scripts/workshop/stage0_player.gd`: `CharacterBody3D` mouse look, WASD, jump, smooth crouch (`1.66 m → 0.83 m` eye height), body-independent lean clamped by `PhysicsShapeQueryParameters3D` sphere sweep (**head collision**), subtle velocity-scaled **head-bob**, raycast highlighting, safe raycast-pulled drop, socket snap/detach, and orbital inspection.
- `scripts/workshop/generic_part.gd`: Single Stage 0 greybox test cylinder with flange and orientation key stripe so rotation and orbit inspection read clearly.
- `scripts/ui/stage0_hud.gd`: Entirely Russian UI reading dynamic key names straight from `InputMap`. Debug overlay exposes FPS, frame time (ms), simulation time (s), step count, fixed Hz, eye height, capsule height, and world position.
- `scripts/tools/capture_screenshots.gd`: Displayed-window PNG capture script writing `01_standing_view.png`, `02_crouched_bench_view.png`, and `03_inspection_view.png` into `artifacts/screenshots/`, exiting nonzero if invoked with `--headless`.
- `tests/test_runner.gd`, `tests/test_stage0.gd`, `tests/test_intentional_fail.gd`: Headless test runner exiting `1` on failure.

### Parked Drafts (Unreferenced at Stage 0)
Before Stage 0 instructions arrived, initial Level 1 draft modules (`jam_jar_*.gd`, `mission_evaluator.gd`, `time_control.gd`, `sim_constants.gd`, `scripts/career/*`, `jam_jar_visual.gd`, `engine_audio_synth.gd`, `hud_controller.gd`, `oscilloscope_widget.gd`, `main.gd`, `workshop_builder.gd`, `player_controller.gd`, `loose_part.gd`, `shaders/*`, `tests/test_jam_jar_sim.gd`) were written on disk. They are **not** referenced by `scenes/main.tscn` or `tests/test_runner.gd`. They are intentionally kept intact pending explicit user instruction to keep for Stage 1 or delete.

---

## Largest Technical Risks (Explicit & Unhidden)

1. **Thermo-acoustic numerical stiffness and fake-vs-real coupling (High)**
   - Coupled Helmholtz/tube acoustics and fast chemical heat release form a stiff ODE/PDE system. Too coarse a timestep causes blow-up or dead damping; too heavy tuning tricks turn the model into a fake sine wave.
   - *Mitigation*: Dedicated fixed substeps (e.g. `0.00025 s` for Level 1, CFL-checked 1D FV/FD scheme for Levels 2–3), unit tests asserting causal non-monotonic geometry effects and real lean/rich extinction, and Python numerical sanity mirrors before visual polish.

2. **1D acoustic tube discretization performance in pure GDScript (High)**
   - Levels 2–3 (`Lockwood-Hiller` U-tube and valved pulsejet) need longitudinal tube wave propagation (`N ≈ 24–60` cells at `~4–12 kHz` CFL steps), especially at `1×` real time. Pure GDScript loops could consume significant CPU budget.
   - *Mitigation*: Measure frame time honestly on real target hardware first. Use `PackedFloat32Array`, avoid object allocations per step, and consider GDExtension **only** if a measured benchmark proves GDScript misses frame budget (respecting the contract rule).

3. **Reed-valve fluid-structure interaction (FSI) stability (Medium-High)**
   - Level 3's reed valve couples pressure differentials, flexible cantilevered blade inertia, seating impact restitution, and fatigue cracking. Poor contact damping causes violent high-frequency chatter or negative gas volumes.
   - *Mitigation*: Model reed as a clamped 1-DOF nonlinear oscillator with soft-wall contact penalty, explicit damping, and separate fatigue damage accumulator.

4. **Turbocharger/turbojet compressor map & low-RPM start physics (High)**
   - Level 4–5 reduced-order Brayton models break down near zero RPM where standard compressor pressure-ratio maps are undefined or divide by zero. Unphysical maps produce teleporting spool speeds, instant unrequested ignition, or fake surge.
   - *Mitigation*: Blend viscous cranking/windmilling torque regions smoothly at low RPM, keep mass flow signed/bounded, track metal heat soak separately from gas temperature, and omit surge/overspeed effects unless the map genuinely supports them.

5. **Real-time `AudioStreamGenerator` underruns and harsh aliasing (Medium)**
   - Generating continuous audio from live simulation frequency at 22–44 kHz in GDScript can crackle/pop when frames hitch or when switching between `1×`, `1/10`, and `1/100` slow motion.
   - *Mitigation*: Pre-size ring buffer carefully, smooth parameter transitions per sample, softly attenuate audio at `1/100`, and test on real audio hardware.

6. **Transparent glass, volumetric exhaust, and cutaway overdraw under Forward+ (Medium)**
   - Combining translucent Voronoi-cracked glass, additive pulsating flame, cutaway field quads, and dynamic lights can hurt FPS or cause depth-sorting glitches (especially when looking down into an open throat).
   - *Mitigation*: Use explicit `depth_draw_never` / `depth_prepass_alpha` ordering, keep quality presets scaling MSAA/SSAO/shadows, and test visually on real Vulkan GPUs.

7. **Cross-platform Vulkan / Godot 4.8 Forward+ & Input Map layout quirks (Medium)**
   - Linux vs Windows Vulkan drivers handle shader edge cases, `mouse_mode = MOUSE_MODE_CAPTURED`, and `OS.get_keycode_string` slightly differently; Cyrillic fonts and `Label3D` wrapping must be checked visually at 1280×720.

---

## Stage 3.5 Module Additions (Levels 1 & 2)
- `data/vessels.json` & `data/utube_vessels.json`: JSON v1 catalogs supplying geometry, wall thermal/structural limits, `max_gauge_pressure_pa`, `sandbox_only`, albedo/roughness, and Russian hazard disclaimers (zero hardcoded vessel branches in sim code).
- `scripts/sim/thermo_optics.gd`: Pure `RefCounted` acoustic speed `c(T)`, blackbody chromaticity LUT, thermal opacity, flame thermal + blue chemiluminescence decomposition, and heat shimmer gradient strength.
- `scripts/sim/nozzle_physics.gd`: Pure `RefCounted` reduced-order isentropic nozzle model (critical pressure ratio, exit Mach/velocity/mass flow w/ choke ceiling, energy-balance exit temperature, strict `show_shock_diamonds` gate).
- `scripts/sim/flow_tracer_field.gd`: Pure headless-testable SoA tracer particle advection engine (deterministic fixed seed, mass-flow spawn scaling, budgets `180/360/640`).
- `scripts/visuals/flow_particle_system.gd` + `shaders/flow_particle.gdshader`: Single-draw-call `MultiMeshInstance3D` renderer driven directly by `FlowTracerField` and `ThermoOptics`.
- `WorkshopBuilder.set_lights_on()` + `update_exposure_and_glow()`: Toggles all practical lights & emissive fixtures (`toggle_lights` action in `project.godot`), adapts manual exposure (`0.92 ↔ 1.42`), and drives glow/bloom strictly from `flame_luminance`.
- `tests/test_stage35.gd` (wired into `tests/test_runner.gd`) and `scripts/tools/stage35_capture.gd` (10 required Forward+ PNGs, refuses `--headless`).

## Stage 4 Module Additions (Level 3 — Valved Reed Pulsejet)
- `data/valved_presets.json`: JSON v1 catalog with 4 reed-valve cassettes (`SPRING_STEEL_NEW`, pre-damaged `SPRING_STEEL_WORN`, `TITANIUM_ALLOY`, fragile `THIN_SHIM_FRAGILE`).
- `scripts/sim/{valved_params,valved_state,valved_sim,valved_mission_evaluator}.gd`: Coupled 1-DOF reed oscillator + 18-cell `λ/4` staggered-grid solver, reverse flow/leakage/wear/fatigue/warp/fracture physics, 4-mission evaluator unlocking Level 4.
- `shaders/valved_cutaway.gdshader` (no `arrow`/`chevron` strings) + `scripts/visuals/valved_visual.gd` (horizontal Argus/Dynajet-style stand, 4 individually articulated 3D reed petals inside slotted intake shroud, hairline crack decals, reverse `-X` blowback flame puff, clickable `inspect_valve` `StaticBody3D` + `Area3D`).
- Minimal shared extensions: `FlowTracerField.step_level3`, `FlowParticleSystem.update_level3`, `TimeControl.advance_valved` / `get_display_valved_state`, `EngineAudioSynth.synthesize_valved` (metallic reed-seat clap + reverse-leak chuff + snap), `CareerData` (`Node 3 implemented=true`, `Node 4` unlocked by `level3_mastered`, L1 vs L2 vs L3 glossary), `SaveManager` JSON v3 (`valved_career`), `OscilloscopeWidget.is_valved_mode`, `PlayerController.focus_inspect_point`, `HudController` (Valve Inspection modal, Before/After compare strip, L3 bench controls), `MainApp` (4-part assembly + spare valve cassettes).
- Verification: `tests/test_valved_sim.gd` (wired into `tests/test_runner.gd`) and `scripts/tools/stage4_capture.gd` (10 Forward+ PNGs covering L1/L2 regression + L3 states; refuses `--headless`).

## Stage 5 Module Additions (Level 4 — Turbocharger-Based Gas Turbine)
- `data/turbine_presets.json`: JSON v1 catalog with 4 virtual turbocharger rigs (`STANDARD_T3_BENCH`, `HIGH_FLOW_COMPRESSOR`, `WORN_BEARINGS_DEMO`, `RESTRICTED_SURGE_RIG`).
- `scripts/sim/{turbine_params,turbine_state,turbine_sim,turbine_mission_evaluator}.gd`: Continuous-flow Brayton-cycle model (Stations 1–5), analytic compressor map + Greitzer-inspired hysteretic surge (`11.5 Hz`), combustor heat release & metal soak, turbine expansion & `NozzlePhysics` exhaust thrust, simplified lubrication/bearing wear (`CHRA`), intake crouch airflow attenuation (`−14 %`), and 5-mission evaluator.
- `shaders/turbine_cutaway.gdshader` (distinguishes **Compressor | Combustor | Turbine** zones, zero `arrow`/`chevron` strings) + `scripts/visuals/turbine_visual.gd` (5-part assembly, spinning 8-blade impeller & 9-blade turbine wheel on shared shaft, starter pod, oil pump/CHRA copper lines & warning LED, intake crouch ring, surge blowback puff, continuous exhaust plume & shimmer).
- Shared extensions: `FlowTracerField.step_level4`, `FlowParticleSystem.update_level4` (plus fix restoring dropped `_mm.set_instance_*` lines in `update_level2`), `TimeControl.advance_turbine` / `get_display_turbine_state`, `EngineAudioSynth.synthesize_turbine` (smooth broadband jet roar + impeller whine + starter hum + `11.5 Hz` surge bark), `CareerData` (`Node 4 implemented=true`, gas turbine vs pulsejet glossary, L4 missions/failures/achievements), `SaveManager` JSON v4 (`turbine_career`), `OscilloscopeWidget.is_turbine_mode` (`PR`, `RPM`, `TIT` w/ `800°/950°` lines), `HudController` (`_l4_bench_box`, 5th mission row, `[DEV]` L4 entry), and `MainApp` (5 loose bench parts, crouch-at-intake check, CSV export).

## Stage 6 Module Additions (Level 5 — Small Single-Spool Turbojet, Career Finale)
- `data/turbojet_presets.json`: JSON v1 catalog with 4 rigs (`STANDARD_KJ80`, `HIGH_THRUST_CLASS`, `TIGHT_NOZZLE_SURGE`, `GOVERNOR_OFF_TEST`).
- `scripts/sim/{turbojet_params,turbojet_state,turbojet_sim,turbojet_mission_evaluator}.gd`: inline single-spool Brayton turbojet solver (Stations 1–5 + converging nozzle Station 8 via `NozzlePhysics`), ECU governor toggle, dry-crank cooldown recovery (`clear_hot_start_for_restart()`), 5-mission evaluator + sandbox unlock.
- `shaders/turbojet_cutaway.gdshader` (inline Intake/Compressor/Annular Combustor/Turbine/Converging Nozzle, zero `arrow`/`chevron` strings, surge crimson flash) + `scripts/visuals/turbojet_visual.gd` (5-part inline rig on linear-rail thrust sled + load cell, 10-blade impeller & 11-blade turbine, `metal_heat` cutaway, `show_shock_diamonds`-gated plume, 4 layer-2 hotspots).
- Shared extensions: `FlowTracerField.step_level5`, `FlowParticleSystem.update_level5`, `TimeControl.advance_turbojet` / `get_display_turbojet_state`, `EngineAudioSynth.reset_turbojet_counters` / `synthesize_turbojet` (`360–4200 Hz` whine, nozzle roar, starter, `12 Hz` surge bark), `CareerData` (`Node 5 implemented=true`, L5 tutorial/glossary/modeled-only failures), `SaveManager` JSON **v5** (`turbojet_career`, backwards-compatible load), `OscilloscopeWidget.is_turbojet_mode` (`RPM/PR/Thrust` + `TIT` w/ `780°/960°` lines), `HudController` (`_l5_bench_box`, sandbox sliders, hot-start recovery button, `show_career_finale_screen`), `MainApp` (5 loose bench parts, 17 `save_progress` calls, CSV export, crouch-at-intake).
- Verification: `tests/test_turbojet_sim.gd` (wired into `tests/test_runner.gd`) and `scripts/tools/stage6_capture.gd` (10 Forward+ PNGs; refuses `--headless`).
- Verification: `tests/test_turbine_sim.gd` (wired into `tests/test_runner.gd`) and `scripts/tools/stage5_capture.gd` (9 Forward+ PNGs; refuses `--headless`).

   - *Mitigation*: Bind strictly via `physical_keycode`, keep `capture_screenshots.gd` runnable on target hardware, and never trust headless logs as proof of rendering.

8. **Sandbox blind spot (Current Immediate Risk — High)**
   - Godot 4.8 binary and Vulkan display are unavailable in this sandbox (`release-assets.githubusercontent.com` blocked, no GPU/DISPLAY). Therefore Godot import, shader compilation, runtime type-checks, audio playback, screenshots, and FP movement feel are **all unverified** until run on the user's PC.
