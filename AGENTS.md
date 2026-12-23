# JetPulse — Engineering Guide

## Engine & Stack
- **Engine**: Godot **4.8-stable Standard** (not the .NET build). `config_version=5`, `Forward+` renderer.
- **Language**: **Typed GDScript only**. No C#, no GDExtension without a measured reason.
- **Assets**: Text-only editable project data (`.tscn`, `.gd`, `.gdshader`, `.tres`, `project.godot`, `icon.svg`). Geometry, textures, materials, shaders, and audio are generated in code. No paid or binary art assets.
- **Language policy**: All player-facing UI, menus, career, controls help, tooltips, failure debriefs, and user communication are in **Russian** with SI units (jam-jar thrust in grams-force `гс`). Code, identifiers, filenames, and internal docs may be English.
- **Education boundary**: Teach virtual operation, principles, and hazards only. Do not add real-world fabrication instructions, DIY construction dimensions, or safety-bypass guidance.

## Directory Layout
```text
project.godot                     Godot 4.8 project config & Input Map (17 actions)
icon.svg                          Vector app icon
scenes/main.tscn                  Stage 1 entry scene -> scripts/app/main.gd (Level 1)
scripts/sim/                      Pure RefCounted SI simulation:
  sim_constants.gd                Physical & flammability constants
  jam_jar_params.gd               3 vessels (Aluminum/Glass/Steel) & 3 lids/necks
  jam_jar_state.gd                Single-source-of-truth snapshot + shader norms
  jam_jar_sim.gd                  Helmholtz acoustic-combustion ODE + wall thermal/failure
  time_control.gd                 Fixed-dt accumulator (1x, 1/10, 1/100) & strobe
  mission_evaluator.gd            3 Stage 1 missions, sandbox unlock, records, achievements
  sim_shell.gd                    Stage 0 stub preserved for Stage 0 unit tests
scripts/career/                   CareerData (Russian copy/glossary/5 nodes) & SaveManager
scripts/visuals/                  ProceduralTextures & JamJarVisual (3 vessels, opaque metal/glass)
shaders/                          glass_vessel, metal_heat, pulse_flame, cutaway_field (.gdshader)
scripts/audio/engine_audio_synth.gd   Real-time procedural AudioStreamGenerator synth
scripts/workshop/                 WorkshopBuilder, LoosePart, PlayerController (+ Stage 0 preserved)
scripts/ui/                       OscilloscopeWidget (dual-strip graphs) & HudController (Russian)
scripts/app/main.gd               Stage 1 scene orchestrator (+ stage0_main.gd preserved)
scripts/tools/                    capture_screenshots.gd (Stage 0) & stage1_capture.gd (Stage 1)
tests/                            test_runner.gd (Stage 0 + Stage 1), test_stage0.gd,
                                  test_jam_jar_sim.gd, test_intentional_fail.gd
docs/                             PROJECT, ARCHITECTURE, PHYSICS, CAREER, STATE
```

## Naming & Code Rules
- Files: `snake_case.gd`, `snake_case.tscn`, `snake_case.gdshader`.
- Classes: `PascalCase` via `class_name` on every reusable script.
- Static typing everywhere: typed parameters, return types, member variables, `Array[T]`.
- Controls live **only** in Godot's Input Map (`project.godot`). Never hardcode keys in scripts.
- Required Input Map actions: `move_forward`, `move_back`, `move_left`, `move_right`, `jump`, `crouch`, `lean_left`, `lean_right`, `interact`, `pickup`, `rotate_part`, `inspect`, `cutaway`, `slow_motion`, `strobe`, `pause`, `reset_experiment`.
- Simulation classes extend `RefCounted`, use fixed timestep (`dt` in seconds), explicit SI units, and seeded `RandomNumberGenerator`.
- `.godot/` and `artifacts/` are gitignored. Keep `CLAUDE.md` and `AGENTS.md` identical and under 200 lines.

## Exact Commands (Godot 4.8 CLI flags verified against `4.8-stable` `main/main.cpp`)
- **Import project (headless)**:
  ```bash
  godot --headless --path . --import
  ```
- **Run unit tests (Stage 0 + Stage 1, exits 1 on failure)**:
  ```bash
  godot --headless --path . --script res://tests/test_runner.gd
  ```
- **Prove nonzero exit on intentional failure**:
  ```bash
  godot --headless --path . --script res://tests/test_intentional_fail.gd
  ```
- **Smoke boot (scan stdout/stderr for `SCRIPT ERROR` and `ERROR`)**:
  ```bash
  godot --headless --path . --quit-after 120
  ```
- **Automated Stage 1 representative run & screenshots (real display & Forward+ required)**:
  ```bash
  godot --path . --script res://scripts/tools/stage1_capture.gd
  ```
  Saves `stage1_01_ignition.png`, `stage1_02_stable_glass_pulses.png`, `stage1_03_metal_cutaway.png`, `stage1_04_glass_failure.png`, and `stage1_05_mission_complete.png` to `artifacts/screenshots/`.
- **Static syntax check (optional, NOT a substitute for Godot 4.8)**:
  ```bash
  find scripts tests -name '*.gd' -print0 | xargs -0 gdparse
  ```
- **Interactive run**:
  ```bash
  godot --path .
  ```

## Verification Rules
- Headless mode uses the dummy renderer and **cannot** capture screenshots.
- Capture screenshots only with a real display and renderer, save PNGs, then actually open and inspect them.
- Never claim to have run, seen, measured, or playtested anything you did not actually execute or inspect.
- Do not invent Godot CLI flags: unknown flags are silently ignored.
- Before ending a stage, update `docs/STATE.md`.
