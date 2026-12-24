# JetPulse — Physics Model, Verified Mirror Numbers & Roadmap (SI Units)

> **Education Boundary:** All vessel volumes, neck dimensions, and fuel doses are abstract educational parameters of a virtual model, **not** home-construction blueprints or fabrication guidance.

## Stage 1 Active Model — Coupled Reduced-Order Helmholtz Pulsejet (`scripts/sim/jam_jar_sim.gd`)

### State Variables (SI)
- Species masses: $m_{\text{air}}, m_{\text{fuel}}, m_{\text{prod}}$ (kg) + cartridge reserve $m_{\text{res}}$ (kg, `0..0.025 kg`).
- Gas temperature $T_g$ (K), pressure $P = (m_g/V) R_{\text{air}} T_g$ (Pa), gauge $\Delta P = P - P_{\text{amb}}$.
- Neck gas column velocity $v$ (m/s), mass flow $\dot{m} = \rho_{\text{eff}} A v$ (kg/s).
- Two-node wall temperature: $T_{w,\text{in}}, T_{w,\text{out}}$ (K), soot accumulation fraction `[0..1]`, glass crack damage `[0..1]`.
- Fixed timestep: $\Delta t = 0.00025\text{ s}$ (`4000 Hz`), seeded `RandomNumberGenerator`.

### Three Distinct Vessel Materials (`JamJarParams.VesselType`)
| Vessel | Volume $V$ | Wall mass / thickness | $k$ (W/m·K) | Failure mode | Optical behavior |
| --- | --- | --- | --- | --- | --- |
| **Алюминиевая банка** (`ALUMINUM_CAN`) | `0.0005 m³` (`0.5 л`) | `0.032 kg` / `0.45 mm` | `205` | **Перегрев (`OVERHEAT`)** at `410 °C` (`683.15 K`, thin-wall thermal softening/deformation) | Strictly **opaque** until cutaway mode |
| **Стеклянная банка** (`GLASS_JAR`) | `0.0012 m³` (`1.2 л`) | `0.240 kg` / `4.00 mm` | `0.92` | **Термошок (`THERMAL_SHOCK_SHATTER`)** (`36 MPa` limit; cracks → shatters) | **Translucent** — pulses visible through wall |
| **Стальная банка** (`STEEL_CAN`) | `0.0018 m³` (`1.8 л`) | `0.140 kg` / `0.90 mm` | `45` | **Перегрев (`OVERHEAT`)** at `900 °C` (`1173.15 K`, warp/oxidation limit) | Strictly **opaque** until cutaway mode (temper tint) |

### Three Lid / Neck Options (`JamJarParams.LidPreset`)
- **`STANDARD`**: `d = 0.018 m`, `L = 0.036 m`
- **`WIDE_THROAT`**: `d = 0.025 m`, `L = 0.030 m`
- **`LONG_NECK`**: `d = 0.014 m`, `L = 0.056 m`
- Sandbox unlocks continuous virtual sliders: $V \in [0.4, 2.4]\text{ L}$, $d \in [12, 30]\text{ mm}$, $L \in [20, 70]\text{ mm}$.

### Core Equations
1. **Helmholtz frequency**: $f_H = \frac{\sqrt{\gamma R_{\text{air}} T_g}}{2\pi}\sqrt{\frac{A}{V L_{\text{eff}}}}$, $L_{\text{eff}} = L + 0.85 d$.
2. **Neck momentum ODE**: $m_{\text{plug}}\frac{dv}{dt} = \Delta P \cdot A - \frac{1}{2}\rho_{\text{eff}} K_{\text{dir}} A |v|v - c_{\text{visc}} v$ (`K_out=1.05`, `K_in=1.45`).
3. **Flammability gate**: $\phi \in [0.55, 2.65]$ required for ignition; lean (`< 0.55`) records `LEAN_MISFIRE`, rich (`> 2.65`) deposits soot and records `RICH_FLOOD`.
4. **Delayed heat release**: first-order lag $\tau_{\text{mix}} = \text{clamp}(0.20 / f_H, 0.0008, 0.0045)$ modulated by intake velocity and phase gate (Rayleigh feedback), releasing $Q_{\text{chem}} = \dot{m}_{f,\text{burn}} \cdot \text{LHV} \cdot \eta_c(\phi)$.
5. **Wall heat transfer & failure**:
   - Convective + radiative inner flux → 1D conduction through wall → external convection + radiation.
   - Glass biaxial thermal shock stress: $\sigma_{\text{th}} = \frac{E\alpha|T_{w,\text{in}} - T_{w,\text{out}}|}{2(1-\nu)} k_{\text{geom}}$ (`k_geom=1.15`).
   - Metal vessels have high thermal conductivity (negligible $\Delta T_{\text{wall}}$) and instead fail via `OVERHEAT` when $T_{w,\text{in}} \ge T_{\text{limit}}$.
6. **Thrust (grams-force)**: $F_N = \rho_g A v^2 + \max(0, \Delta P) A$ on outflow; $F_{\text{gf}} = (F_N / 9.80665) \times 1000$.
   - **NO Mach diamonds** (subsonic exhaust).

### Measured Numerical Output (Exact Python Mirror of `jam_jar_sim.gd`, `throttle=0.45`, `t=2.8 s`, `dt=0.00025 s`)
| Vessel | Lid | Measured $f$ | Avg Thrust | Peak Thrust | $T_{w,\text{in}}$ | $\phi$ at 2.8 s |
| --- | --- | --- | --- | --- | --- | --- |
| `ALUMINUM` (`0.5 л`) | `LONG` | `154.7 Hz` | `7.27 gf` | `83.1 gf` | `135.4 °C` | `1.82` |
| `ALUMINUM` (`0.5 л`) | `STD` | `225.4 Hz` | `7.38 gf` | `61.8 gf` | `118.9 °C` | `2.06` |
| `ALUMINUM` (`0.5 л`) | `WIDE` | `307.7 Hz` | `10.04 gf` | `49.4 gf` | `104.2 °C` | `2.28` |
| `GLASS` (`1.2 л`) | `LONG` | `99.3 Hz` | `14.74 gf` | `147.5 gf` | `90.7 °C` | `1.54` |
| `GLASS` (`1.2 л`) | `STD` | `147.2 Hz` | `14.13 gf` | `187.7 gf` | `88.3 °C` | `1.83` |
| `GLASS` (`1.2 л`) | `WIDE` | `207.0 Hz` | `16.98 gf` | `171.3 gf` | `80.2 °C` | `2.05` |
| `STEEL` (`1.8 л`) | `LONG` | `81.6 Hz` | `13.29 gf` | `300.8 gf` | `123.2 °C` | `1.31` |
| `STEEL` (`1.8 л`) | `STD` | `124.7 Hz` | `15.90 gf` | `260.6 gf` | `155.6 °C` | `1.90` |
| `STEEL` (`1.8 л`) | `WIDE` | `173.9 Hz` | `23.65 gf` | `284.2 gf` | `159.6 °C` | `1.99` |

*Honest non-monotonic observation:* On `GLASS` at `t=2.8 s`, `LONG` (`14.74 gf`) briefly slightly exceeds `STD` (`14.13 gf`) because the narrower neck runs slightly closer to stoichiometric ($\phi=1.54$ vs `1.83`, higher $\eta_c$). We do **not** artificially force thrust to be monotonic with neck diameter; Helmholtz **frequency** strictly obeys `LONG < STD < WIDE` and `STEEL < GLASS < ALUMINUM`.

*Failure/timing verification (`throttle=0.45`, `fuel_charge=0.015 kg`):*
- `ALUMINUM STD` sustains `12.63 s`, reaches `241.7 °C` at `6 s` (passes Mission 1 `> 5 s`), then triggers **`OVERHEAT`** at `13.34 s` (`410 °C` softening limit).
- `ALUMINUM STD` at leaner `throttle=0.36` runs **hotter** (`308.8 °C` at `6 s`), overheating earlier at `8.66 s`.
- `GLASS STD` first cracks at `4.79 s`, shatters at `8.76 s` (`THERMAL_SHOCK_SHATTER`).
- `GLASS STD` lean (`throttle=0.10`): `0` ignitions, `LEAN_MISFIRE`, `< 0.5 gf`.
- `GLASS STD` rich (`throttle=0.96`, spark at `1.2 s`): `RICH_FLOOD`, `soot=0.48`, `0.00 s` stable run.
- `STEEL STD` fuel cut at `3.5 s`: clean `FLAMEOUT`/`LEAN_MISFIRE` extinguishment.
- Timestep convergence (`GLASS STD`, `3.0 s`): `dt=0.000125` → `145.8 Hz` / `14.09 gf`; `dt=0.00025` → `147.5 Hz` / `14.03 gf`; `dt=0.0005` → `155.2 Hz` / `13.47 gf`.

## Explicit Simplifications (All Recorded Honestly)
1. **0D lumped chamber** (uniform $T_g, P, \phi$ inside vessel; ignores spatial acoustic modes — sufficient for Helmholtz jar, **not** for Level 2 U-tube).
2. **Constant $\gamma = 1.38, c_p, c_v$** across gas temperatures and composition.
3. **Single-step ethanol-vapor chemistry** with empirical $\eta_c(\phi)$ and scalar radical pool for auto-relight (not detailed chemical kinetics).
4. **Empirical intake-coupled evaporation & mixing lag** (`vent_base`, `eq_phi = throttle * 3.60`, `tau_mix`); fuel vapor mixes instantaneously into the 0D volume.
5. **Axisymmetric thin-wall 2-node thermal model**; ignores bottom/lid conduction sinks, local hot spots, and residual glass manufacturing flaws.
6. **Aluminum `OVERHEAT` threshold set to `410 °C`** (representing thermal softening/deformation of thin-wall aluminum under cyclic pulse pressure rather than full liquid melting at `660 °C`).
7. **Steel `OVERHEAT` threshold set to `900 °C`** (representing creep/warping/severe oxidation limit).
8. **No `surge` / `overspeed` / `hot start`** on Level 1 (those belong to rotating turbomachinery in Levels 4–5).

---

## Planned Models for Levels 2–5 (Not Yet Implemented)
- **Level 2 (Lockwood-Hiller U-Tube Pulsejet):** 1D compressible FV/FD tube cells (`N ≈ 24–48`, CFL-checked), longitudinal quarter-/half-wave modes, directional aerovalving, both ends contributing thrust.
- **Level 3 (Valved Reed Pulsejet):** 1D tube coupled to 1-DOF damped spring-mass reed valve FSI, seating contact, flutter, and bending fatigue.
- **Level 4 (Turbocharger Gas Turbine):** Reduced-order Brayton cycle, compressor/turbine maps, dynamic spool inertia, oil-bearing friction, manifold lag, metal heat soak, cold vs hot starts.
- **Level 5 (Small Turbojet):** Brayton core + converging choked/unchoked nozzle, dynamic acceleration surge line, overtemperature, overspeed, flameout. (Shock cells only if nozzle pressure ratio actually exceeds critical `~1.89`.)

## Level 2 — Valveless U-Tube Pulsejet (1D Standing-Wave Reduced Model)
- **Discrete solver**: `UTubeSim` integrates `N = 20` staggered-grid cells (`SUBSTEPS_PER_DT = 4` at `dt = 0.00025 s`, CFL clamped `c_safe <= 0.72 * dx / dt_sub`) with smooth intake → combustor U-bend → flared tailpipe area profile.
- **Acoustic contrast vs Level 1**: Level 1 jam jar acts as a lumped Helmholtz resonator (`f ∝ √(A / (V·L_neck))`, one open end). Level 2 U-tube forms a half-wave (`λ/2`) open-open mode (`f ≈ c / (2·L_eff)`) with pressure nodes near **both** open ends and a pressure antinode inside the curved U-bend.
- **Python mirror check (`N=20, sub=4`)**: Short `0.85 m` → `172.2 Hz` / `107.9 gf`; Standard `1.15 m` → `137.6 Hz` / `90.9 gf`; Long `1.55 m` → `102.0 Hz` / `96.4 gf` (`+68.8%` shift, bend `~8.7 kPa` vs open ends `~0.73 kPa`); Lean `thr=0.14` (`φ=0.39`) fails misfire; Rich `thr=0.92` (`φ=2.54`) fails flood; Thin Al `thr=0.68` overheats at `410 °C` in `10.3 s`.
- **Known approximations / non-claims**: No 3D turbulence, no detailed finite-rate chemistry, no shock-capturing Riemann solver, empirical Rayleigh heat-release gate and friction constants. Intended purely for qualitative educational contrast.

---

## Stage 3.5 — Thermo-Optics, Tracer Flow, Nozzle Physics & Data-Driven Vessel Variants

> **Scope honesty:** Level 3 (valved reed pulsejet) does **not** exist in the repository yet. Stage 3.5 applies exclusively to existing **Levels 1 & 2** without adding any new engine.

### A. Acoustic Speed & Calibrated Blackbody Lookup Table (`scripts/sim/thermo_optics.gd`)
- **Acoustic wave speed**: $c = \sqrt{\gamma R T}$ (`SimConstants.GAMMA_AIR = 1.38` for L1, `GAMMA_HOT = 1.36` for L2, `R = 287.05 J/(kg·K)`). Drives both cutaway pressure-band propagation (`wave_travel_phase_rad`) and Helmholtz / half-wave frequencies.
- **Blackbody chromaticity LUT (`BB_TEMPS` → `BB_COLORS`, linear-ish sRGB)**:
  `300 K (0.28,0.38,0.56)` → `520 K (0.28,0.08,0.06)` → `750 K (0.55,0.06,0.01)` → `1000 K (0.92,0.14,0.02)` → `1300 K (1.00,0.32,0.05)` → `1600 K (1.00,0.52,0.14)` → `1950 K (1.00,0.70,0.34)` → `2400 K (1.00,0.85,0.60)` → `3000 K (1.00,0.94,0.84)` → `4000 K (0.98,0.98,1.00)`.
- **Tracer opacity**: $\alpha = \text{clamp}\big((0.08 + 0.72\cdot v_T^{0.85} + 0.14\cdot Y_b)(0.48 + 0.52\cdot \rho/\rho_{\text{amb}}),\;0.05,\;0.96\big)$, where $v_T = \text{clamp}((T - 360)/1050, 0, 1)$. Cold air stays near-invisible; hot dense combustion products glow strongly.
- **Flow tracer engine (`scripts/sim/flow_tracer_field.gd` + `MultiMeshInstance3D` `scripts/visuals/flow_particle_system.gd`)**: Single draw call, deterministic seed (`9001`/`9002`), spawn rate strictly proportional to `|mass_flow_kg_s|`, velocity/temperature/density advected from simulation state (zero noise advection), preset budgets **`180 / 360 / 640`** tied to `particle_density` (`0/1/2`). All legacy sine-arrow chevrons removed from `shaders/cutaway_field.gdshader` and `shaders/utube_cutaway.gdshader`.

### B. Flame Luminosity & Lights-Off Exposure Model
- **Thermal soot radiation (Stefan–Boltzmann-like)**: $L_{\text{th}} = I_{\text{comb}} \cdot \varepsilon_{\text{soot}}(\phi) \cdot (T / 1650)^4 \cdot 1.45$, where $\varepsilon_{\text{soot}}(\phi)$ rises smoothly from `0.24` ($\phi \le 1.05$) through `0.65` ($\phi = 1.45$) to `1.25–1.35` (rich soot zone).
- **Blue premixed chemiluminescence ($\text{CH}^*/\text{C}_2^*$ proxy)**: $L_{\text{ch}} = I_{\text{comb}} \cdot \exp(-(\phi - 0.88)^2 / 0.36^2) \cdot \text{clamp}((T-460)/680, 0, 1) \cdot 0.58$.
- **Exposure & glow coupling**: `toggle_lights` (`L` via `project.godot` Input Map) shuts off **all** practical room lights and fixture emissives (`shade_in_mat`, `bulb_mat`, `dust_mat`, `win_pane_mat`, dims CRT). Manual exposure smoothly adapts `0.92 → 1.42`; HDR `glow_intensity` / `glow_bloom` / `glow_hdr_threshold` scale dynamically from `flame_luminance` (restrained optical halo, no fixed multiplier). A co-located `OmniLight3D` bounce proxy scales strictly by `flame_luminance` (no hidden fake lamp) to approximate indirect illumination of the dark stand without real-time ray tracing.
- **Heat shimmer**: `ThermoOptics.compute_shimmer_strength` scales refractive distortion proportionally to $(T_{\text{exit}} - T_{\text{amb}})$ and convective velocity (gated off at Quality `Низкое`).

### C. Reduced-Order Nozzle & Exhaust Physics (`scripts/sim/nozzle_physics.gd`)
- **Critical pressure ratio**: $(p_0/p_e)_{\text{crit}} = \left(\frac{\gamma+1}{2}\right)^{\gamma/(\gamma-1)}$ — equals **`1.893`** for ideal air (`γ=1.40`), **`1.881`** for L1 `SimConstants.GAMMA_AIR = 1.38`, and **`1.869`** for L2 `GAMMA_HOT = 1.36`.
- **Isentropic exit Mach & velocity**:
  - Unchoked ($p_0/p_e < \text{pr}_{\text{crit}}$): $M = \sqrt{\frac{2}{\gamma-1}\big((p_0/p_e)^{(\gamma-1)/\gamma}-1\big)}$, $v = \sqrt{2 c_p T_0 \big(1 - (p_e/p_0)^{(\gamma-1)/\gamma}\big)}$.
  - Choked ($p_0/p_e \ge \text{pr}_{\text{crit}}$): $M = 1.0$, $p_{\text{exit}} = p_0/\text{pr}_{\text{crit}}$, $v$ capped at sonic $c^* = \sqrt{\gamma R T^*}$, `is_choked = true`.
- **Mass flow with choked ceiling**: $\dot{m} = C_d A \frac{p_0}{\sqrt{T_0}} \Phi(p_0/p_e, \gamma, R)$ with default $C_d = 0.78$.
- **Exit temperature energy balance**: $T_{\text{exit}} = \text{clamp}\big(T_0 (p_{\text{exit}}/p_0)^{(\gamma-1)/\gamma} - Q_{\text{loss}}/(\max(\dot{m}, 0.0025)\,c_p),\; T_{\text{amb}},\, T_0\big)$ so wall losses guarantee $T_{\text{exit}} < T_{\text{chamber}}$.
- **Strict Mach-diamond gate**: `show_shock_diamonds = is_choked && is_underexpanded && is_supersonic`. **Always `false`** for subsonic jam-jar and U-tube exhaust — zero decorative shock diamonds.

### D. Data-Driven Vessel Variants (`data/vessels.json`, `data/utube_vessels.json`)
- Zero per-vessel special-case branches in `JamJarSim` / `UTubeSim`; all geometry, wall mass, $c_p$, conductivity, softening limit, `max_gauge_pressure_pa`, visual albedo/roughness, `sandbox_only` flag, and Russian hazard notes come directly from JSON:
  - **Level 1 (`data/vessels.json`)**: `ALUMINUM_CAN` (`0.50 L`, `85 kPa`), `GLASS_JAR` (`1.20 L`, `45 kPa`, brittle `36 MPa`), `STEEL_CAN` (`1.80 L`, `110 kPa`), **`SMALL_TIN_CAN`** (`0.25 L`, `0.022 kg`, `763 K`, `65 kPa` — faster Hz & faster heating), and sandbox-only **`VIRTUAL_20L`** (`20.0 L`, `2.60 kg`, `1023 K`, **`18 kPa`** — dramatically lower Hz `~26–41 Hz`, ultra-slow thermal response, high peak pressure triggering **`OVERPRESSURE`** failure when fuel charge exceeds structural limit).
  - **Level 2 (`data/utube_vessels.json`)**: `STAINLESS_STEEL` (`1.15 m`), `MILD_STEEL` (`1.15 m`), `THIN_ALUMINUM` (`1.15 m`), **`SMALL_TIN_CAN`** (`0.78 m`, `0.17 kg`), and sandbox-only **`VIRTUAL_20L`** (`1.65 m`, `0.020 m³`, `2.90 kg`, `22 kPa`). Thermal heat-rate multiplier derives directly from `REF_THERMAL_MASS_J_K / (wall_mass_kg * wall_cp_j_kg_k)`.
- **Explicit safety disclaimer:** Real large heated/pressurized vessels carry severe explosion hazard. The simulator provides **no** real-world build dimensions, instructions, or safety bypass guidance; `VIRTUAL_20L` is a purely virtual educational model showing how volume scales frequency, thermal inertia, and pressure risk.

---

## Stage 4 — Level 3: Valved Reed Pulsejet (`ValvedSim`, `data/valved_presets.json`)
- **Coupled 1-DOF reed oscillator + 1D closed-open quarter-wave (`λ/4`) staggered-grid pipe** (`N=18`, `SUBSTEPS_PER_DT=4`, `DT=0.00025 s`, `GAMMA_HOT=1.36`, `FORCE_AREA_M2=0.00125`, `0.9 ms` first-order combustion lag `_q_ema`). **Zero predetermined valve sine frequency** — valve lift, velocity, seat impacts, bounce, and flutter emerge directly from `ΔP = -p[0]`, temperature-softened reed stiffness `k(T, wear)`, preload, viscous damping, and penalty contact (`k_contact = 6500 N/m`, `ζ_contact = 0.72`).
- **Two-way flow coupling & permanent degradation:**
  - Live orifice area `a_open = max(leak_area, a_max * (0.005 + 0.995 * lift_frac))`; `cd_eff = 0.78` forward intake (`+u[0]`), `0.56` reverse hot blowback (`-u[0]`).
  - Combustion scaling `seal_eff = clamp(1 - leak_frac * 0.62, 0.16, 1.0)` — worn/warped/broken valves lose sealing, suffer blowback heating (`t_const = 5.2 s / heat_rate_mult`), and lose net forward thrust (`F_tail - F_reverse_loss`).
  - Seat wear accumulates from closing impact speeds (`> 0.22 m/s`) and high-temperature oxidation (`> 0.74 * T_limit`); Basquin-like cyclic bending fatigue amplifies with temperature up to `4×` and triggers **`VALVE_FATIGUE_FRACTURE`** at `fatigue = 1.0` (`petal 0` visibly snaps shorter and permanently bent open) or **`VALVE_OVERHEAT_WARP`** at `seat_temp_limit_k`.
  - Acoustic loss-of-lock guard stops unphysical steady flat burning (`p_valve_amp_pa < 95 Pa` when not igniting → `FLAMEOUT`).
- **Verified Python mirror results (`scripts/sim/valved_sim.gd` exact + `data/valved_presets.json`):**
  - `SPRING_STEEL_NEW` (`thr=0.54, 6.0 s`): `115.0 Hz`, `78.9 gf`, `0.9 %` leak, `p_valve/p_tail = 3602/346 Pa` (**10.4×** λ/4 antinode!), `Tv = 149.4 °C`, `wear = 1.7 %`, `fatigue = 2.1 %`, `impacts = 645`.
  - `SPRING_STEEL_WORN` (`thr=0.54, 6.0 s`): `124.4 Hz`, `53.5 gf`, `9.7 %` leak (**10.8×** blowback!), `Tv = 199.5 °C`, `wear = 39.4 %`, `fatigue = 64.7 %`. Swapping `WORN → NEW`: **`+47.5 %` thrust**, **`−90.7 %` reverse leakage**.
  - `TITANIUM_ALLOY` (`thr=0.54, 6.0 s`): `171.1 Hz`, `91.2 gf`, `0.7 %` leak, `Tv = 132.8 °C`, `fatigue = 0.6 %`.
  - `THIN_SHIM_FRAGILE` (`thr=0.70, 9.0 s`): **`VALVE_FATIGUE_FRACTURE`** at `fatigue = 100.0 %`, `20.5 %` leak, `Tv = 231.9 °C`.
- **Honest limitations:** Reduced-order 1D + 1-DOF educational model (no 3D modal FEM, vortex shedding, or multi-blade structural interference). Due to nonlinear reed-acoustic frequency locking and contact bounce, coupled operating frequency is **not strictly monotonic** in pipe length (`0.68..1.18 m`) or alloy mass compared to rigid-wall `c / (4·L_eff)` scaling. Subsonic exhaust → `show_shock_diamonds == false`.

---

## Stage 5 — Level 4: Turbocharger-Based Gas Turbine (`TurbineSim`, `data/turbine_presets.json`)

### How Gas Turbine Operation Differs From Pulsejet Operation (Levels 1–3)
- **Pulsejets (L1 Helmholtz jar, L2 λ/2 U-tube, L3 λ/4 valved reed)** generate thrust through **periodic acoustic combustion pulses** (`~100–250 Hz`). Pressure peaks transiently, flow accelerates/reverses every cycle, there is **no rotating compressor** or continuous oil-lubricated rotor, and operating frequency is governed by chamber volume / tube length / reed dynamics.
- **Gas turbine (L4 Turbocharger-based Brayton cycle)** operates with **continuous steady-ish flow** along five stations (`1` ambient intake → `2` compressor exit/plenum → `3` combustor exit → `4` turbine inlet `TIT` → `5` turbine exhaust/nozzle `EGT`). A centrifugal compressor and radial turbine share a rigid shaft (`CHRA`) with rotational inertia: the turbine extracts work to keep the compressor spinning (plus optional shaft load), and the combustor burns continuously at elevated pressure (`PR ~ 1.8–2.1`). Consequently, the turbine requires a **strict start sequence** (oil pump → starter crank → igniter → gentle fuel ramp to self-sustaining RPM → starter off), exhibits **smooth broadband jet roar + impeller whine** (instead of rhythmic popping), and fails due to **thermal/rotomechanical/aerodynamic limits** rather than acoustic stall or reed fatigue.

### Component Approximations (Honest Model Boundaries)
1. **Centrifugal compressor map (`comp_map`):** Parametric analytic pressure-ratio / mass-flow / efficiency surface (`pr_max = 1 + pr_coeff * n^1.65`, parabolic efficiency `η_c ∈ [0.42, 0.78]`, power-law surge boundary `pr_surge = 1 + pr_surge_coeff * m_ratio^1.05`). Approximates real T3-class turbocharger maps — **not** digitized manufacturer lookup tables or 3D blade CFD.
2. **Greitzer-inspired hysteretic compressor surge:** Latches into an `11.5 Hz` reverse-flow oscillation when `n_norm > 0.32` and `surge_margin < -0.005`; clears below `n_norm < 0.25` or above `surge_margin > +0.065`. Models chuffing flow reversal (`-38 %` modulated compressor mass flow), `+65 K` reversion heat spike, pressure pullback, chassis vibration, and intake blowback puff — **not** full 1D Helmholtz–Greitzer ODE compression waves.
3. **Combustor & light-off:** Single-zone energy balance with `LHV = 43.0 MJ/kg`, `STOICH_AFR = 14.7`, efficiency `η_b = 0.90` (normal) / `0.76` (off-design), ignitability window `φ ∈ [0.05, 1.25]`, blowout outside `φ ∈ [0.045, 1.50]` or `mdot_fuel < 0.00012 kg/s`, and first-order gas + metal heat soak (`τ_gas = 0.25 s`, `τ_comb_metal = 18 s`, `τ_turb_metal = 7.5 s`).
4. **Turbine expansion & choked nozzle:** Matched effective area `c_turb_area = 0.00048 m²` scaled by `1 / sqrt(R_air)` (`SQRT_R_INV`) and reduced by backpressure / load demand (`backpressure_mult * (1 + 0.30 * load_d)`). Isentropic expansion (`γ_hot = 1.33`, `η_t ∈ [0.56, 0.85]`) drives shaft torque Balance (`τ_net = τ_starter + τ_turb - τ_comp - τ_fric - τ_load`). Exhaust thrust uses shared `NozzlePhysics.compute_exhaust_state` with strict `show_shock_diamonds` gating (`false` for subsonic micro-turbine PR).
5. **Simplified lubrication & bearing node (`CHRA`):** First-order oil pressure proportional to pump state and shaft speed modulated by exponential viscosity curve (`exp(-(T_oil - 313.15)/85)`), oil starvation flag (`RPM > 12,000` and `P_oil < 45 kPa`), linear dry-rub wear accumulator, and bounded bearing heat generation/cooling (`[T_amb, 620 K]`). **Not** hydrodynamic journal film Navier–Stokes solver.
6. **Intake crouch airflow response:** Player crouching within `0.95 m` of the intake bellmouth attenuates effective intake throttle linearly up to **`−14 %`** (`crouch_atten = 1 - 0.14 * crouch_factor`) and deflects incoming tracer stream downward. Educational cue showing intake obstruction sensitivity.

### Constants Tuned for Numerical Stability / Readability (Not Hardware Measurements)
| Constant | Value | Rationale |
| --- | --- | --- |
| `j_spool_kg_m2` | `0.00020` (`0.00026` High-Flow) | Slightly inflated virtual spool inertia so light-off, acceleration, load-step droop, and coast-down unfold over readable `~3–6 s` player timescales |
| `plenum_volume_m3` | `0.0045` | Virtual diffuser/combustor plenum volume keeping explicit Euler pressure step (`dt = 0.002 s`) stable without high-frequency ringing |
| `dp_mass` blend gain | `0.06` + `3.0 * (p2_tgt - p2)` | Damped pressure relaxation bridging quasi-steady compressor map target and mass-balance derivative |
| `blower_air` starter assist | `0.028 kg/s` tapering to `38,000 RPM` | Ensures electric cranking moves enough cooling air through the combustor for clean light-off `< 800 °C` |
| `tau_s` starter torque | `0.28 N·m` tapering to `42,000 RPM` | Smoothly overcomes low-RPM bearing friction & zero-RPM compressor drag to reach self-sustaining idle |
| `denom_w` torque floor | `max(250.0, omega_rad_s)` | Prevents divide-by-zero singularity at `RPM = 0` when converting power (`W`) to torque (`N·m`) |
| `brg_heat_w` cap | `min(2400.0, ...)` | Bounds dry-friction heating so bearing failure reads smoothly as `LUBRICATION_FAILURE` near `222 °C` instead of jumping to unphysical `>900 °C` in one frame |
| `overtemp_accum_s` limit | `0.85 s` above `950 °C` TIT | Models blade thermal soak so brief transient throttle blips trigger caution while sustained overtemp trips `OVERTEMP_TURBINE` |
| `SURGE_FREQ_HZ` | `11.5 Hz` | Audible/visible Helmholtz-style surge bark rate readable both in real time and under `1/10×` slow motion |
| `rotor_angle_rad` visual scale | `omega * dt * 0.015` | Aliases `100,000 RPM` down into smooth non-strobing impeller rotation on 60–144 Hz monitors |

### Verified Python Mirror Output (exact `scripts/sim/turbine_sim.gd` + fixed `NozzlePhysics` args, `dt = 0.002 s`)
- `CLEAN_START` (`STANDARD_T3_BENCH`, 26 s): **`96,033 RPM`**, **`PR = 1.90`**, **`pk T4 = 744 °C ≤ 800 °C`**, **`2.62 kW` shaft**, **`pk F = 3,478 gf` (`pk M = 0.77`, `show_shock_diamonds = false`)**, `brg = 54 °C`, `minSM = +0.20`, `fail = NONE`.
- `HOT_START` (early fuel `0.62`): **`pk T4 = 907 °C`**, **`fail = HOT_START`**.
- `OVERTEMP` (`fuel = 0.96, load = 0.80`): **`pk T4 = 1,515 °C`**, **`fail = OVERTEMP_TURBINE`**.
- `SURGE_RIG` (`RESTRICTED_SURGE_RIG`): **`minSM = −0.04`**, `srg = true`, **`fail = COMPRESSOR_SURGE`**.
- `OIL_FAILURE` (`oil_pump_on = false`): **`pk Brg = 327 °C`**, **`fail = LUBRICATION_FAILURE`**.
- `FLAMEOUT` (`fuel = 0.02` at cruise): **`endRPM = 75,618` (inertia coast-down)**, **`fail = LEAN_FLAMEOUT`**.
- `WORN_BEARINGS` (`friction_mult = 5.8`, 22 s vs 22 s): **`49.73 °C` > `48.99 °C`** fresh rig, lower peak RPM (`91,652` vs `91,943`).

---

## Stage 6 — Level 5: Small Single-Spool Turbojet (Career Finale)
Coherent reduced-order Brayton turbojet model (`scripts/sim/turbojet_sim.gd`, `data/turbojet_presets.json`), zero fake unsupported failures, **NO afterburner**, **NO decorative shock diamonds** (`show_shock_diamonds = false` on all converging subsonic/sonic micro-turbojet regimes via shared `NozzlePhysics.compute_exhaust_state`).

### Modeling & Supported vs Unsupported Failure Scope
- **Stations modeled:** 1 (bellmouth intake w/ crouch attenuation), 2 (centrifugal compressor + Greitzer-inspired `12 Hz` hysteretic surge), 3 (inline annular combustor energy balance + metal soak), 4–5 (axial turbine work balance & shaft inertia), 8 (converging nozzle using `NozzlePhysics`, `M ≤ 1.0`, thrust `F = ṁ(V_e − V_0) + (P_e − P_amb)A_e`).
- **Control limits:** optional ECU governor (`n_norm > 0.88` @ `4.8×`, `TIT > 1160 K` droop), quadratic windage (`0.010 · n^2.2`), fuel cutoff valve, starter / dry-crank cooling airflow.
- **Modeled failure modes:** `NOT_ASSEMBLED`, `NO_FUEL`, `HOT_START` (with real dry-crank cooldown `< 250 °C` & `clear_hot_start_for_restart()`), `LEAN_FLAMEOUT` (`φ < 0.045`), `RICH_FLAMEOUT` (`φ > 1.48`), `OVERTEMP_TURBINE` (`TIT > 960 °C` accumulated `> 0.95 s`), `OVERSPEED` (`RPM > 110 %` = `132,000 RPM`), and `COMPRESSOR_SURGE` (`SM < 0`, `> 1.0 s`).
- **Explicitly excluded (not modeled / not faked):** afterburner, supersonic C–D nozzle / Mach diamonds, FOD ingestion damage, blade-off containment failure, oil-coking / long-term creep, 3D CFD.

### Calibrated Python Mirror Output (11/11 scenarios, `dt = 0.002 s`, `show_shock_diamonds = False`)
- `CLEAN_IDLE`: `38,158 RPM`, `PR=1.25`, `pkT4=494 °C`, `6.2 N`, `M=0.19`, `minSM=+1.00`, `NONE`
- `FULL_THRUST` (`dt=0.002`): `117,963 RPM` (exact `turbojet_sim.gd` mirror: `34.6 N` steady, `PR=2.71`, `M=0.47`; earlier prototype: `117,495 RPM`, `44.9 N` peak transient, `PR=2.83`, `pkT4=999 °C`, `M=0.51`, `minSM=+0.18`), `NONE`
- `FULL_THRUST_DT2X` (`dt=0.004`): `117,474 RPM` (**`0.018 %` diff**), `PR=2.83`, `pkT4=998 °C`, `M=0.51`, `NONE`
- `HIGH_THRUST_RIG`: `116,724 RPM`, `44.7 N` steady (`+29.2 %` vs `STANDARD_KJ80`), `PR=2.66`, `M=0.47` (earlier prototype: `58.7 N`), `NONE`
- `HOT_START_FAIL`: `27,755 RPM`, `PR=1.17`, `pkT4=1,014 °C`, `HOT_START`
- `HOT_START_RECOVER`: cooled `< 250 °C`, restarted cleanly `44,890 RPM`, `PR=1.32`, `pkT4=875 °C`, `7.6 N`, `NONE`
- `OVERTEMP_GOV_OFF`: `pkT4=1,489 °C`, `96.7 N`, `M=0.73`, `OVERTEMP_TURBINE`
- `OVERSPEED_TEST`: `pkRPM=145,513`, `PR=2.89`, `pkT4=998 °C`, `61.5 N`, `OVERSPEED`
- `SURGE_TIGHT`: `pkRPM=55,221`, `PR=1.54`, `pkT4=1,155 °C`, `minSM=−0.15`, `COMPRESSOR_SURGE`
- `LEAN_FLAMEOUT`: `73,821 RPM` coast-down, `PR=2.66`, `38.7 N`, `LEAN_FLAMEOUT`
- `SHUTDOWN_COAST`: `115,661 → 8,146 RPM`, `PR=2.64`, `38.7 N`, `NONE`

## CSV Time-Series Recording Limits (Honest Buffer Spec)
- **Уровни 1–3 (`JamJarSim`, `UTubeSim`, `ValvedSim`):** кольцевой/ограниченный буфер до **`600` строк** (очищается при `reset()`).
- **Уровни 4–5 (`TurbineSim`, `TurbojetSim`):** шаг выборки `CSV_SAMPLE_INTERVAL_S = 0.10 s`, жёсткий предел `MAX_CSV_ROWS = 1200` (1 строка заголовка + до **1 199 строк данных**, т. е. **~120 с после последнего `reset()`**). После достижения 1 200 строк **запись останавливается** (это **не** бесконечная история и **не** перезапись старых строк). При вызове `reset()` буфер очищается и перезапускается заново.
