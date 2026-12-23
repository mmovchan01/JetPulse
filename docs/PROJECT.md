# Project Contract

Build an educational first-person native PC simulator of jet propulsion in Godot 4.8, with a career from a jam jar to a small turbojet. The player walks around a workshop, crouches and looks closely at engines, assembles parts by hand, fuels and starts them, measures them, sees failures, and learns why they happened.

This is not a static test stand, a menu configurator, or a set of scripted animations. Assembly, instruments, visuals, audio, and failures must read the same simulation state.

## Career
1. Jam-jar valveless pulsejet — always available.
2. Lockwood-Hiller-style valveless U-tube pulsejet — unlocked by Level 1.
3. Valved pulsejet with reed valves — unlocked by Level 2.
4. Turbocharger-based gas turbine — unlocked by Level 3.
5. Small turbojet — unlocked by Level 4.

Depth beats breadth. Do not start the next engine before the current level is playable.

## Language
The entire player-facing interface is Russian: menus, HUD, career, missions, tutorials, tooltips, telemetry, failures, achievements, glossary, and debriefs. Use correct Russian engineering terms and SI units. Internal files may be English.

## Movement and Inspection
- First-person movement, mouse look, pointer capture.
- Crouch lowers the camera to about half standing height. The player must be able to crouch beside the bench and look into an open jar or intake from close range.
- Lean/free-look tilts the view without moving the body.
- Head and body collide with furniture and walls. No clipping through the bench.
- Smooth standing/crouching transitions.
- Inspection mode temporarily orbits a held or mounted part at close range. It supplements first person; it does not replace it.
- Controls live only in Godot's Input Map. Never hardcode keys.
- Required actions: `move_forward`, `move_back`, `move_left`, `move_right`, `jump`, `crouch`, `lean_left`, `lean_right`, `interact`, `pickup`, `rotate_part`, `inspect`, `cutaway`, `slow_motion`, `strobe`, `pause`, `reset_experiment`.

## Seeing the Inside
- Cutaway mode makes the casing semi-transparent and draws pressure, temperature, mixture, and flow from the live simulation. No baked animation.
- The jam-jar level has a glass vessel. Pulses must be visible through the wall. The glass heats, cracks, and shatters from thermal shock.
- Slow motion runs the simulation at 1/10 and 1/100 while rendering stays smooth.
- A phase-locked strobe lets the player inspect one point in the cycle.
- Looking into an open running engine shows the actual pulsating flame and exhaust, not a static glow.
- A metal can is not magically transparent. Seeing inside it requires cutaway mode.

## Career Rules
- Five nodes. Locked nodes stay inaccessible, with a Russian explanation of the requirement.
- Each level has 3–5 measurable missions tied to simulation results, not button presses.
- Required missions unlock the next level and its parts.
- Completing the tutorial mission unlocks that level's sandbox.
- Journal, records, and achievements.
- The career must teach new concepts. It must not become repetitive grinding.
- No NPC story. Competence is the progression.

## Stack
- Godot 4.8 Standard, not the .NET build. Typed GDScript only.
- Do not add C# or a GDExtension without a measured reason.
- Renderer: Forward+, with quality presets.
- All editable project data is text: `.tscn`, `.gd`, `.gdshader`, `.tres`, `project.godot`.
- No paid or binary art assets. Generate geometry, materials, textures, and sound in code.
- Godot physics is only for the player and loose objects. It never replaces the thermodynamic model.
- Simulation classes are plain `RefCounted` types with a fixed timestep and explicit SI units, so they can run headless.
- Seed randomness where tests need repeatability.
- `.godot/` and `artifacts/` are gitignored.
- Maintain `CLAUDE.md` and an identical `AGENTS.md`, under 200 lines, containing the engine version, layout, naming rules, and exact commands.
- Do not change engine version or language between stages without a written migration plan.

## Physics
- Combustion depends on fuel, oxygen, mixture, ignition, heat release, wall temperature, and gas state.
- A mixture outside its ignitable range does not ignite just because Start was pressed.
- Lean and rich failures are visibly and audibly different.
- Pulsejets use acoustics coupled to heat release. Helmholtz is appropriate for the jar; longer engines need tube modes.
- Geometry must affect the model causally. Do not force every parameter to have a convenient monotonic result.
- A jam jar produces grams-force, not kilograms. Do not inflate the numbers.
- Glass is a failure lesson, not a practical engine material.
- Turbines use a reduced-order Brayton model: approximate component behavior, spool inertia, fuel delivery, starter, ignition, and heat storage.
- Starts and throttle changes are dynamic, not fixed-duration animations.
- Include flameout, hot start, overtemperature, overspeed, and surge only when the model can support them. Otherwise omit them and say why.
- If this brief conflicts with physics, follow physics and record the correction.
- No decorative Mach diamonds. Subsonic pulsejet exhaust does not have them.

## Visuals and Audio
- Believable real-time materials, not a claim of unrestricted AAA photorealism.
- Metal roughness, scratches, soot, oxidation, and heat tint driven by temperature.
- Glass transmission, stress, cracks, and fragments.
- Flame, exhaust, cutaway colors, and sound driven by simulation state.
- Heat shimmer and volumetric exhaust only where the frame rate remains acceptable.
- One readable warm workshop light is better than flat universal brightness.
- Engine sound is synthesized from pulse frequency, combustion intensity, spool speed, and failures. Do not use looped recordings as fake simulation.

## Verification
- Import command: `godot --headless --path . --import`
- Unit tests through a runner that exits nonzero on failure. Godot's own exit code does not do this automatically. Prove the runner once with an intentional failure.
- Smoke boot may use `--headless` and `--quit-after`, but the log must be scanned for `SCRIPT ERROR` and `ERROR`. Exit code alone is not proof.
- Screenshots require a real display and renderer. Save PNGs, then open them.
- Do not claim a screenshot, frame rate, or playtest that was not actually inspected.
- The user is the final judge of feel, controls, and visuals. Every stage ends with a Russian personal-test checklist.
- Performance numbers need hardware and quality preset, or must be marked unverified.

## Education Boundary
Teach virtual operation, operating principles, and hazards. Do not add real-world fabrication instructions, dimensions intended for home construction, or safety-bypass guidance.
